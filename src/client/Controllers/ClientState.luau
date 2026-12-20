--!strict
-- The client's copy of player data it needs (settings, temporary flag).
-- Cash, XP, level and rating come from player attributes set by the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local Net = require(Shared.Net)
local Signal = require(Shared.Util.Signal)

local ClientState = {}

ClientState.settings = {
	musicVolume = Config.UI.DefaultMusicVolume,
	sfxVolume = Config.UI.DefaultSfxVolume,
	uiScale = Config.UI.DefaultUiScale,
} :: Types.Settings
ClientState.temporary = false
ClientState.SettingsChanged = Signal.new() :: Signal.Signal<Types.Settings>

local player = Players.LocalPlayer
local sendQueued = false

local function sanitize(raw: any): Types.Settings
	local defaults = ClientState.settings
	if type(raw) ~= "table" then
		return table.clone(defaults)
	end
	local function num(value: any, fallback: number, min: number, max: number): number
		return if type(value) == "number" and value == value then math.clamp(value, min, max) else fallback
	end
	return {
		musicVolume = num(raw.musicVolume, defaults.musicVolume, 0, 1),
		sfxVolume = num(raw.sfxVolume, defaults.sfxVolume, 0, 1),
		uiScale = num(raw.uiScale, defaults.uiScale, Config.UI.UserScaleMin, Config.UI.UserScaleMax),
	}
end

-- Waits for the server to finish loading this player's data, then fetches the
-- initial data. Returns false if that didn't happen within the timeout.
function ClientState.load(timeoutSeconds: number): boolean
	if player:GetAttribute("DataLoaded") ~= true then
		local thread = coroutine.running()
		local done = false
		local connection: RBXScriptConnection
		local function finish()
			if not done then
				done = true
				connection:Disconnect()
				task.spawn(thread)
			end
		end
		connection = player:GetAttributeChangedSignal("DataLoaded"):Connect(function()
			if player:GetAttribute("DataLoaded") == true then
				finish()
			end
		end)
		task.delay(timeoutSeconds, finish)
		coroutine.yield()
		if player:GetAttribute("DataLoaded") ~= true then
			return false
		end
	end

	local ok, result = pcall(function(): any
		return Net.func("GetInitialData"):InvokeServer()
	end)
	if not ok or type(result) ~= "table" then
		return false
	end
	ClientState.settings = sanitize(result.settings)
	ClientState.temporary = result.temporary == true
	ClientState.SettingsChanged:Fire(ClientState.settings)
	return true
end

-- Applies new settings locally right away and sends them to the server
-- (debounced, so dragging a slider sends one update).
function ClientState.setSettings(newSettings: Types.Settings)
	ClientState.settings = sanitize(newSettings)
	ClientState.SettingsChanged:Fire(ClientState.settings)
	if sendQueued then
		return
	end
	sendQueued = true
	task.delay(Config.UI.SettingsSendDebounceSeconds, function()
		sendQueued = false
		local s = ClientState.settings
		Net.event("UpdateSettings"):FireServer(s.musicVolume, s.sfxVolume, s.uiScale)
	end)
end

return ClientState
