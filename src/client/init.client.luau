--!strict
-- Client entry point. Shows the loading screen first, builds the HUD while the
-- server loads the player's save, applies their settings, then fades in.

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local IconConfig = require(Shared.IconConfig)

local Controllers = script:WaitForChild("Controllers")
local LoadingController = require(Controllers.LoadingController)
LoadingController.show()

local Components = require(script.UI.Components)
local UIController = require(Controllers.UIController)
local SoundController = require(Controllers.SoundController)
local InputController = require(Controllers.InputController)
local ClientState = require(Controllers.ClientState)
local ToastController = require(Controllers.ToastController)
local HudController = require(Controllers.HudController)
local SettingsController = require(Controllers.SettingsController)
local MovementController = require(Controllers.MovementController)
local InventoryController = require(Controllers.InventoryController)
local MarketController = require(Controllers.MarketController)
local SellingController = require(Controllers.SellingController)
local BuyerVisitController = require(Controllers.BuyerVisitController)
local DesktopController = require(Controllers.DesktopController)
local PCController = require(Controllers.PCController)
local DeliveryController = require(Controllers.DeliveryController)
local PromptController = require(Controllers.PromptController)
local PoweredPcController = require(Controllers.PoweredPcController)
local TestController = require(Controllers.TestController)
local BuildController = require(Controllers.BuildController)

local TutorialController = require(Controllers.TutorialController)
local ObjectiveController = require(Controllers.ObjectiveController)
local LevelUpController = require(Controllers.LevelUpController)
local AnimationController = require(Controllers.AnimationController)
local AwayController = require(Controllers.AwayController)
local StoreController = require(Controllers.StoreController)

UIController.init()
SoundController.init()
Components.setSoundHooks(function()
	SoundController.playUi("Click")
end, function()
	SoundController.playUi("Hover")
end)
InputController.init()
ToastController.init()
HudController.init()
SettingsController.init()
MovementController.init()
InventoryController.init()
MarketController.init()
SellingController.init()
BuyerVisitController.init()
DesktopController.init()
SellingController.UnreadChanged:Connect(function(count: number)
	DesktopController.setBadge("Messages", count)
end)
PCController.init()
DeliveryController.init()
PromptController.init()
PoweredPcController.init()
TestController.init()
BuildController.init()
TutorialController.init()
ObjectiveController.init()
LevelUpController.init()
StoreController.init()
AnimationController.init()

-- Icons load now, so none pops in the first time a list shows it.
task.spawn(function()
	local icons: { any } = {}
	for _, set in { IconConfig.Parts, IconConfig.Hud } do
		for _, id in set do
			table.insert(icons, id)
		end
	end
	game:GetService("ContentProvider"):PreloadAsync(icons)
end)
HudController.setSettingsHandler(SettingsController.toggle)
MovementController.start()

local function applySettings(settings: Types.Settings)
	SoundController.setVolumes(settings.musicVolume, settings.sfxVolume)
	UIController.setUserScale(settings.uiScale)
end
ClientState.SettingsChanged:Connect(applySettings)

local loaded = ClientState.load(Config.UI.LoadingMaxSeconds)
applySettings(ClientState.settings)
if loaded then
	InventoryController.load()
	SellingController.load()
	ObjectiveController.fetchBench()
end

HudController.start()
SoundController.playMusic(Config.Audio.MusicKey)
local flyIn = TutorialController.intro()
LoadingController.finish()
flyIn()
TutorialController.start()

-- The neighbour's job only shows while the player needs it.
local localPlayer = game:GetService("Players").LocalPlayer
local function refreshJobs()
	DesktopController.setAppVisible("Jobs", localPlayer:GetAttribute("JobAvailable") == true)
end
localPlayer:GetAttributeChangedSignal("JobAvailable"):Connect(refreshJobs)
refreshJobs()

if not loaded then
	ToastController.show("Couldn't reach the server. Some things may not work. Try rejoining.", "Error")
elseif ClientState.temporary then
	ToastController.show("Your save couldn't load. Progress this session won't be saved.", "Warning")
end

if loaded then
	AwayController.start()
end
