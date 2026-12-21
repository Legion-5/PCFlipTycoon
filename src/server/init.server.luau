--!strict
-- Server entry point. Creates the remotes, then initialises and starts every
-- service in dependency order. init() wires up connections; start() begins
-- handling players, so every listener exists before the first player loads.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
Net.createAll()

local Services = script.Services
local DataService = require(Services.DataService)
local GamePassService = require(Services.GamePassService)
local WalletService = require(Services.WalletService)
local PlayerStateService = require(Services.PlayerStateService)
local SettingsService = require(Services.SettingsService)
local PlotService = require(Services.PlotService)
local VipTagService = require(Services.VipTagService)
local InventoryService = require(Services.InventoryService)
local MarketService = require(Services.MarketService)
local BuildService = require(Services.BuildService)
local TestService = require(Services.TestService)
local ListingService = require(Services.ListingService)
local BuyerService = require(Services.BuyerService)
local DeliveryService = require(Services.DeliveryService)
local AwayService = require(Services.AwayService)
local ProgressionService = require(Services.ProgressionService)
local TutorialService = require(Services.TutorialService)
local JobService = require(Services.JobService)
local DebugService = require(Services.DebugService)

type Service = { init: (() -> ())?, start: (() -> ())? }

-- Cast each module: they have more fields than Service, and only init/start matter here.
local ORDER: { Service } = {
	DataService :: any,
	GamePassService :: any,
	WalletService :: any,
	PlayerStateService :: any,
	SettingsService :: any,
	PlotService :: any,
	VipTagService :: any,
	InventoryService :: any,
	MarketService :: any,
	BuildService :: any,
	TestService :: any,
	ListingService :: any,
	BuyerService :: any,
	DeliveryService :: any,
	AwayService :: any,
	ProgressionService :: any,
	TutorialService :: any,
	JobService :: any,
	DebugService :: any,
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
