--!strict
-- Player saves: session-locked ProfileStore profiles, schema migrations,
-- autosave, save on leave and on shutdown (ProfileStore's BindToClose).
--
-- If a save can't be loaded (DataStore outage, session stuck, save from a
-- newer game version), the player gets a temporary in-memory profile so they
-- can still play, and nothing from that session is written over their save.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local Signal = require(Shared.Util.Signal)

local ServerRoot = script.Parent.Parent
local ProfileStore = require(ServerRoot.Vendor.ProfileStore)
local Template = require(ServerRoot.Data.ProfileTemplate)
local Migrations = require(ServerRoot.Data.Migrations)

type ProfileData = Types.ProfileData

-- The parts of a ProfileStore profile this service uses.
type Profile = {
	Data: any,
	IsActive: (self: Profile) -> boolean,
	EndSession: (self: Profile) -> (),
	Save: (self: Profile) -> (),
	Reconcile: (self: Profile) -> (),
	AddUserId: (self: Profile, userId: number) -> (),
	OnSessionEnd: { Connect: (self: any, listener: () -> ()) -> any },
	OnSave: { Connect: (self: any, listener: () -> ()) -> any },
}

export type SessionInfo = {
	previousLastSeen: number, -- lastSeen from the previous session (0 for a new player)
	joinedAt: number,
	temporary: boolean,
}

local DataService = {}

-- Fired once per player when their data is ready (real or temporary).
DataService.ProfileLoaded = Signal.new() :: Signal.Signal<Player, ProfileData>
-- Fired when a player leaves, before their profile is released.
DataService.ProfileReleasing = Signal.new() :: Signal.Signal<Player, ProfileData>

local store: any = nil
local profiles: { [Player]: Profile } = {}
local temporaryData: { [Player]: ProfileData } = {}
local sessions: { [Player]: SessionInfo } = {}
local saveQueued: { [Player]: boolean } = {}

local function deepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value :: any
	end
	local copy = {}
	for k, v in value :: any do
		copy[k] = deepCopy(v)
	end
	return copy :: any
end

local function keyFor(player: Player): string
	return Config.Save.KeyPrefix .. tostring(player.UserId)
end

local function markReady(player: Player, data: ProfileData, temporary: boolean)
	sessions[player] = {
		previousLastSeen = data.lastSeen,
		joinedAt = os.time(),
		temporary = temporary,
	}
	player:SetAttribute("DataTemporary", temporary)
	DataService.ProfileLoaded:Fire(player, data)
	-- Set last, so the client only asks for data once every service has it.
	player:SetAttribute("DataLoaded", true)
end

local function useTemporary(player: Player, reason: string)
	warn(`[DataService] {player.Name}: save unavailable ({reason}); using a temporary profile this session`)
	local data = deepCopy(Template)
	data.firstJoin = os.time()
	temporaryData[player] = data
	markReady(player, data, true)
end

local function onPlayerAdded(player: Player)
	local profile: Profile? = store:StartSessionAsync(keyFor(player), {
		Cancel = function(): boolean
			return player.Parent ~= Players
		end,
	})

	if player.Parent ~= Players then
		-- Left while loading.
		if profile then
			profile:EndSession()
		end
		return
	end
	if not profile then
		useTemporary(player, "session could not start")
		return
	end

	-- Migrate a copy, so a failed migration never changes the real save.
	local migrated = deepCopy(profile.Data)
	local ok, reason = Migrations.run(migrated)
	if not ok then
		profile:EndSession()
		useTemporary(player, reason or "migration failed")
		return
	end
	table.clear(profile.Data)
	for key, value in migrated do
		profile.Data[key] = value
	end

	profile:AddUserId(player.UserId)
	profile:Reconcile()

	local data = profile.Data :: ProfileData
	if data.firstJoin == 0 then
		data.firstJoin = os.time()
	end

	profile.OnSave:Connect(function()
		data.lastSeen = os.time()
	end)
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick("Your save was opened on another server. Please rejoin.")
		end
	end)

	profiles[player] = profile
	markReady(player, data, false)
end

local function onPlayerRemoving(player: Player)
	local data = DataService.getData(player)
	if data then
		DataService.ProfileReleasing:Fire(player, data)
	end

	local profile = profiles[player]
	if profile then
		data = profile.Data :: ProfileData
		data.lastSeen = os.time()
		profile:EndSession()
	end
	profiles[player] = nil
	temporaryData[player] = nil
	sessions[player] = nil
	saveQueued[player] = nil
end

function DataService.init()
	ProfileStore.SetConstant("AUTO_SAVE_PERIOD", Config.Save.AutosaveSeconds)
	-- ProfileStore's template type is a generic JSON-like table; our typed
	-- template is one, so the cast is safe.
	store = ProfileStore.New(Config.Save.StoreName, deepCopy(Template) :: any)
end

function DataService.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

-- The player's live data, or nil while it's loading / after they've left.
-- Change fields directly; the next save writes them.
function DataService.getData(player: Player): ProfileData?
	local profile = profiles[player]
	if profile and profile:IsActive() then
		return profile.Data :: ProfileData
	end
	return temporaryData[player]
end

function DataService.getSession(player: Player): SessionInfo?
	return sessions[player]
end

function DataService.isTemporary(player: Player): boolean
	return temporaryData[player] ~= nil
end

-- Yields until the player's data is ready, or returns nil after the timeout
-- (or if they leave first).
function DataService.waitForData(player: Player, timeoutSeconds: number?): ProfileData?
	local existing = DataService.getData(player)
	if existing then
		return existing
	end
	local thread = coroutine.running()
	local finished = false
	local connection: Signal.Connection
	local function finish(result: ProfileData?)
		if finished then
			return
		end
		finished = true
		connection:Disconnect()
		task.spawn(thread, result)
	end
	connection = DataService.ProfileLoaded:Connect(function(loadedPlayer: Player, data: ProfileData)
		if loadedPlayer == player then
			finish(data)
		end
	end)
	task.delay(timeoutSeconds or Config.Save.DataWaitTimeoutSeconds, finish, nil)
	return coroutine.yield()
end

-- Ask for a save soon after an important change (debounced per player).
function DataService.requestSave(player: Player)
	if saveQueued[player] then
		return
	end
	saveQueued[player] = true
	task.delay(Config.Save.ImportantSaveDebounceSeconds, function()
		saveQueued[player] = nil
		local profile = profiles[player]
		if profile and profile:IsActive() then
			profile:Save()
		end
	end)
end

-- Debug/tests only: read what is stored for this player right now, without a session.
function DataService.debugReadStored(player: Player): ProfileData?
	local view = store:GetAsync(keyFor(player))
	return if view then view.Data :: ProfileData else nil
end

-- Debug/tests only: save immediately.
function DataService.debugSaveNow(player: Player): boolean
	local profile = profiles[player]
	if profile and profile:IsActive() then
		profile:Save()
		return true
	end
	return false
end

function DataService.getDataStoreState(): string
	return ProfileStore.DataStoreState
end

return DataService
