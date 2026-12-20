--!strict
-- Saves the player's audio and UI-scale settings. Values are checked against
-- the ranges in Config.UI before they are stored.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Guard = require(Shared.Util.Guard)

local NetServer = require(script.Parent.Parent.Util.NetServer)
local DataService = require(script.Parent.DataService)

local SettingsService = {}

local function validate(_: Player, music: unknown, sfx: unknown, uiScale: unknown, ...: unknown): boolean
	return select("#", ...) == 0
		and Guard.number(music, 0, 1)
		and Guard.number(sfx, 0, 1)
		and Guard.number(uiScale, Config.UI.UserScaleMin, Config.UI.UserScaleMax)
end

function SettingsService.init()
	NetServer.onEvent("UpdateSettings", validate, function(player: Player, music: number, sfx: number, uiScale: number)
		local data = DataService.getData(player)
		if not data then
			return
		end
		data.settings.musicVolume = music
		data.settings.sfxVolume = sfx
		data.settings.uiScale = uiScale
	end)
end

return SettingsService
