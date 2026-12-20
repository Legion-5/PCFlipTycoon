--!strict
-- Server entry point. Creates the remotes, then initialises and starts every
-- service in dependency order. init() wires up connections; start() begins
-- handling players, so every listener exists before the first player loads.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
Net.createAll()

local Services = script.Services
local DataService = require(Services.DataService)
local WalletService = require(Services.WalletService)
local PlayerStateService = require(Services.PlayerStateService)
local SettingsService = require(Services.SettingsService)
local PlotService = require(Services.PlotService)
local DebugService = require(Services.DebugService)

type Service = { init: (() -> ())?, start: (() -> ())? }

local ORDER: { Service } = {
	DataService,
	WalletService,
	PlayerStateService,
	SettingsService,
	PlotService,
	DebugService,
}

for _, service in ORDER do
	if service.init then
		service.init()
	end
end

for _, service in ORDER do
	if service.start then
		service.start()
	end
end
