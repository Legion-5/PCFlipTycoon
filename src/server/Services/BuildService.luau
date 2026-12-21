--!strict
-- Building PCs at the workbench (GDD 5.4). The "Build" prompt seats the owner
-- on the bench stool and starts build mode; the client then asks to install
-- or remove parts by uid. Every request is checked here: the player is in
-- build mode, sitting at their own bench, owns the part, and Compatibility
-- allows it. Installed parts leave the inventory and are saved in the build.
--
-- The server also builds the PC's 3D model in the bench (PartVisuals at
-- BuildLayout positions), so everyone can see it. Clients animate the snap.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local Guard = require(Shared.Util.Guard)
local PartCatalog = require(Shared.PartCatalog)
local Compatibility = require(Shared.Compatibility)
local BuildSteps = require(Shared.BuildSteps)
local BuildLayout = require(Shared.BuildLayout)
local PartVisuals = require(Shared.PartVisuals)

local ServerRoot = script.Parent.Parent
local NetServer = require(ServerRoot.Util.NetServer)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local InventoryService = require(script.Parent.InventoryService)

type Build = Types.Build
type PartInstance = Types.PartInstance

local B = Config.Build

local BuildService = {}

type Session = {
	seat: Seat,
	connections: { RBXScriptConnection },
}

local sessions: { [Player]: Session } = {}
local restored: { [Player]: boolean } = {}

local MODEL_NAME = "BuildModel"
local ACTIONS: { [string]: boolean } = { install = true, remove = true, closePanel = true, openPanel = true }

-- Data -----------------------------------------------------------------------

local function getBuild(player: Player): Build?
	local data = DataService.getData(player)
	if not data then
		return nil
	end
	for _, build in data.builds do
		if build.benchId == B.BenchId then
			build.parts = build.parts or {} -- older saves had an empty builds list only
			return build
		end
	end
	local build: Build = {
		id = B.BenchId,
		benchId = B.BenchId,
		parts = {},
		panelClosed = false,
		poweredOn = false,
		lastTestScore = nil,
		cableManaged = false,
		cleaned = false,
	}
	table.insert(data.builds, build)
	return build
end

local function installed(build: Build): { BuildSteps.Installed }
	local out = {}
	for _, part in build.parts do
		table.insert(out, { uid = part.uid, partId = part.partId })
	end
	return out
end

local function viewOf(build: Build): Compatibility.BuildView
	return BuildSteps.view(installed(build), build.panelClosed)
end

local function snapshot(build: Build): Types.BuildSnapshot
	local parts = {}
	for _, part in build.parts do
		table.insert(parts, InventoryService.toView(part))
	end
	return { benchId = build.benchId, parts = parts, panelClosed = build.panelClosed }
end

-- World ----------------------------------------------------------------------

local function benchOf(player: Player): Model?
	local bedroom = PlotService.getBedroom(player)
	local bench = bedroom and bedroom:FindFirstChild("Bench")
	return if bench and bench:IsA("Model") then bench else nil
end

local function mountCFrame(bench: Model): CFrame?
	local top = bench:FindFirstChild("Top")
	local mount = top and top:FindFirstChild("CaseMount")
	return if mount and mount:IsA("Attachment") then mount.WorldCFrame else nil
end

-- Rebuilds the PC model on the player's bench from their saved build.
local function render(player: Player)
	local bench = benchOf(player)
	local build = getBuild(player)
	if not bench or not build then
		return
	end
	local old = bench:FindFirstChild(MODEL_NAME)
	if old then
		old:Destroy()
	end
	local mount = mountCFrame(bench)
	if not mount or #build.parts == 0 then
		return
	end
	local view = viewOf(build)
	local holder = Instance.new("Model")
	holder.Name = MODEL_NAME
	local list = installed(build)
	for _, part in build.parts do
		local def = PartCatalog.get(part.partId)
		if def then
			local category, index = BuildSteps.slotOf(list, part.uid)
			local model = PartVisuals.build(def)
			model.Name = part.uid
			model:PivotTo(BuildLayout.caseFrame(mount) * BuildLayout.slotCFrame(category or def.category, index, view.case, view.motherboard, def))
			if def.category == "Case" then
				PartVisuals.setPanelClosed(model, build.panelClosed)
			end
			model.Parent = holder
		end
	end
	holder.Parent = bench
end

-- Session ---------------------------------------------------------------------

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end

local function exit(player: Player, standUp: boolean)
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player] = nil
	for _, connection in session.connections do
		connection:Disconnect()
	end
	player:SetAttribute("Building", false)
	local humanoid = humanoidOf(player)
	if humanoid and humanoid.SeatPart == session.seat then
		local weld = session.seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		humanoid.Sit = false
	end
	if standUp then
		local character = player.Character
		local bench = benchOf(player)
		local mount = bench and mountCFrame(bench)
		if character and mount then
			local seatPos = session.seat.Position
			local stand = mount.Rotation * CFrame.new(B.StandUpOffset)
			local position = seatPos + stand.Position + Vector3.new(0, 3, 0)
			task.defer(function()
				if character.Parent then
					character:PivotTo(CFrame.lookAt(position, Vector3.new(mount.Position.X, position.Y, mount.Position.Z)))
				end
			end)
		end
	end
	NetServer.fire("BuildState", player, "Exit", nil, nil)
end

local function enter(player: Player, prompt: ProximityPrompt)
	if sessions[player] or not PlotService.isOwner(player, prompt) then
		return
	end
	if player:GetAttribute("Carrying") == true then
		NetServer.toast(player, "Put the box down first.", "Warning")
		return
	end
	local humanoid = humanoidOf(player)
	local bench = benchOf(player)
	local seat = bench and bench:FindFirstChild("Stool")
	local build = getBuild(player)
	if not humanoid or not seat or not seat:IsA("Seat") or not build then
		return
	end
	if seat.Occupant and seat.Occupant ~= humanoid then
		NetServer.toast(player, "Someone is sitting there.", "Warning")
		return
	end
	seat:Sit(humanoid)
	local session: Session = { seat = seat, connections = {} }
	sessions[player] = session
	player:SetAttribute("Building", true)
	-- Leaving the stool by any route (jump, death, respawn) ends build mode.
	table.insert(session.connections, humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
		if humanoid.SeatPart ~= seat then
			exit(player, false)
		end
	end))
	table.insert(session.connections, humanoid.Died:Connect(function()
		exit(player, false)
	end))
	NetServer.fire("BuildState", player, "Enter", snapshot(build), nil)
end

-- True when the player is in build mode and still on their stool.
local function inSession(player: Player): boolean
	local session = sessions[player]
	local humanoid = humanoidOf(player)
	return session ~= nil and humanoid ~= nil and humanoid.SeatPart == session.seat
end

-- Actions ---------------------------------------------------------------------

local function result(ok: boolean, message: string, build: Build?): Types.BuildResult
	return { ok = ok, message = message, snapshot = if build then snapshot(build) else nil }
end

local function changed(player: Player, build: Build, info: { [string]: any })
	render(player)
	DataService.requestSave(player)
	NetServer.fire("BuildState", player, "Changed", snapshot(build), info)
end

-- Moves an inventory part into the build if the rules allow it.
local function install(player: Player, build: Build, uid: string): (boolean, string)
	local part = InventoryService.get(player, uid)
	local def = part and PartCatalog.get(part.partId)
	if not part or not def then
		return false, "You don't have that part."
	end
	local ok, reason = Compatibility.canInstall(viewOf(build), def)
	if not ok then
		return false, reason or "That part doesn't fit."
	end
	local taken = InventoryService.remove(player, uid)
	if not taken then
		return false, "You don't have that part."
	end
	table.insert(build.parts, taken)
	return true, `Installed {PartCatalog.displayName(def)}.`
end

local function handle(player: Player, action: string, uid: string?): Types.BuildResult
	local build = getBuild(player)
	if not build then
		return result(false, "Still loading.", nil)
	end
	if not inSession(player) then
		return result(false, "Sit at your workbench to build.", build)
	end

	if action == "install" and uid then
		local ok, message = install(player, build, uid)
		if ok then
			changed(player, build, { installed = uid })
		end
		return result(ok, message, build)
	elseif action == "remove" and uid then
		local ok, reason = BuildSteps.canRemove(installed(build), build.panelClosed, uid)
		if not ok then
			return result(false, reason or "That can't come out yet.", build)
		end
		if InventoryService.count(player) >= Config.Inventory.MaxItems then
			return result(false, "No room in your inventory.", build)
		end
		for i, part in build.parts do
			if part.uid == uid then
				table.remove(build.parts, i)
				InventoryService.restore(player, part)
				local def = PartCatalog.get(part.partId)
				changed(player, build, { removed = uid })
				return result(true, `Removed {if def then PartCatalog.displayName(def) else "the part"}.`, build)
			end
		end
		return result(false, "That part isn't in this PC.", build)
	elseif action == "closePanel" then
		local ok, reason = Compatibility.canClosePanel(viewOf(build))
		if not ok then
			return result(false, reason or "Not finished yet.", build)
		end
		build.panelClosed = true
		changed(player, build, { panel = true })
		return result(true, "Side panel closed. The PC is built!", build)
	elseif action == "openPanel" then
		if not build.panelClosed then
			return result(false, "The panel is already open.", build)
		end
		build.panelClosed = false
		build.poweredOn = false
		changed(player, build, { panel = false })
		return result(true, "Side panel opened.", build)
	end
	return result(false, "Unknown action.", build)
end

-- For other services ---------------------------------------------------------------

-- True when the bench holds no build at all.
function BuildService.isBenchEmpty(player: Player): boolean
	local build = getBuild(player)
	return build ~= nil and #build.parts == 0
end

-- Puts these inventory parts onto an empty bench in build order (a junk PC
-- unboxed straight onto the bench). A junk PC is a complete working machine
-- with one gap (Market/ListingGenerator), so with `wholeMachine` the step
-- order isn't enforced: the drive and PSU go in even when the RAM is the
-- missing part. Returns how many went in.
function BuildService.autoInstall(player: Player, uids: { string }, wholeMachine: boolean?): number
	local build = getBuild(player)
	if not build then
		return 0
	end
	local order: { [string]: number } = {}
	for i, category in PartCatalog.Categories do
		order[category] = i
	end
	local items = {}
	for _, uid in uids do
		local part = InventoryService.get(player, uid)
		local def = part and PartCatalog.get(part.partId)
		if def then
			table.insert(items, { uid = uid, rank = order[def.category] or 99 })
		end
	end
	table.sort(items, function(a, b)
		return a.rank < b.rank
	end)
	local count = 0
	for _, item in items do
		if wholeMachine then
			local taken = InventoryService.remove(player, item.uid)
			if taken then
				table.insert(build.parts, taken)
				count += 1
			end
		elseif install(player, build, item.uid) then
			count += 1
		end
	end
	if count > 0 then
		changed(player, build, { autoInstalled = count })
	end
	return count
end

function BuildService.getSnapshot(player: Player): Types.BuildSnapshot?
	local build = getBuild(player)
	return if build then snapshot(build) else nil
end

-- Lifecycle -----------------------------------------------------------------------

local function restore(player: Player)
	if restored[player] or not DataService.getData(player) or not PlotService.getPlot(player) then
		return
	end
	restored[player] = true
	local build = getBuild(player)
	if build then
		-- Drop saved parts whose catalog entry no longer exists.
		for i = #build.parts, 1, -1 do
			if not PartCatalog.get(build.parts[i].partId) then
				warn(`[BuildService] {player.Name}: dropping unknown part {build.parts[i].partId} from the bench`)
				table.remove(build.parts, i)
			end
		end
	end
	render(player)
end

function BuildService.init()
	DataService.ProfileLoaded:Connect(restore)
	PlotService.PlotClaimed:Connect(function(player: Player)
		task.defer(restore, player)
	end)
	PlotService.PlotReleasing:Connect(function(player: Player)
		exit(player, false)
		local bench = benchOf(player)
		local model = bench and bench:FindFirstChild(MODEL_NAME)
		if model then
			model:Destroy()
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		exit(player, false)
		restored[player] = nil
	end)

	NetServer.onInvoke("BuildAction", function(_: Player, ...: unknown): boolean
		local count = select("#", ...)
		local action, uid = ...
		if count < 1 or count > 2 or not Guard.oneOf(action, ACTIONS) then
			return false
		end
		return uid == nil or Guard.id(uid)
	end, function(player: Player, action: string, uid: string?): Types.BuildResult
		return handle(player, action, uid)
	end)
	NetServer.onEvent("ExitBuild", NetServer.noArgs, function(player: Player)
		exit(player, true)
	end)
end

function BuildService.start()
	local plots = workspace:FindFirstChild(Config.Plots.FolderName)
	if plots then
		for _, descendant in plots:GetDescendants() do
			if descendant:IsA("ProximityPrompt") and descendant.Name == "BuildPrompt" then
				descendant.Triggered:Connect(function(player: Player)
					enter(player, descendant)
				end)
			end
		end
	end
	for _, player in Players:GetPlayers() do
		task.spawn(restore, player)
	end
end

-- Debug: runs an action as if the player were seated (still checks the rules).
function BuildService.debugAction(player: Player, action: string, uid: string?): Types.BuildResult
	local build = getBuild(player)
	if not build then
		return result(false, "no data", nil)
	end
	if action == "install" and uid then
		local ok, message = install(player, build, uid)
		if ok then
			changed(player, build, { installed = uid })
		end
		return result(ok, message, build)
	end
	return handle(player, action, uid)
end

function BuildService.debugClear(player: Player): number
	local build = getBuild(player)
	if not build then
		return 0
	end
	local n = 0
	for i = #build.parts, 1, -1 do
		InventoryService.restore(player, build.parts[i])
		table.remove(build.parts, i)
		n += 1
	end
	build.panelClosed = false
	render(player)
	return n
end

return BuildService
