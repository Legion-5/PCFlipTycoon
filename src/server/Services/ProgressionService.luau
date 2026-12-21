--!strict
-- XP and levels (GDD 5.9). Listens to what the player really did and pays out
-- XP once per PC. Levels unlock better parts in KerbSide.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local PartCatalog = require(Shared.PartCatalog)
local Progression = require(Shared.Progression)

local NetServer = require(script.Parent.Parent.Util.NetServer)
local DataService = require(script.Parent.DataService)
local PlayerStateService = require(script.Parent.PlayerStateService)
local MarketService = require(script.Parent.MarketService)
local BuildService = require(script.Parent.BuildService)
local TestService = require(script.Parent.TestService)
local ListingService = require(script.Parent.ListingService)
local BuyerService = require(script.Parent.BuyerService)

local Rewards = Config.Progression.Rewards

local ProgressionService = {}

function ProgressionService.addXp(player: Player, amount: number)
	local data = DataService.getData(player)
	if not data or amount <= 0 then
		return
	end
	local before = Progression.levelForXp(data.xp)
	data.xp += math.floor(amount + 0.5)
	PlayerStateService.refresh(player)
	DataService.requestSave(player)
	local after = Progression.levelForXp(data.xp)
	if after > before then
		-- The best tier that opened on the way up, if any.
		local tier: number? = nil
		for t, needed in Config.Catalog.UnlockLevelByTier do
			if needed > before and needed <= after then
				tier = t
			end
		end
		NetServer.fire("LevelUp", player, after, tier)
		if tier then
			MarketService.restock(player) -- so the new parts show up right away
		end
	end
end

-- Pays once per PC and kind. The motherboard keeps the score: it's the one part
-- a PC can't swap without becoming a different PC.
function ProgressionService.claim(parts: { Types.PartInstance }, kind: string): boolean
	for _, part in parts do
		local def = PartCatalog.get(part.partId)
		if def and def.category == "Motherboard" then
			local earned = part.earned or {}
			if not earned[kind] then
				earned[kind] = true
				part.earned = earned
				return true
			end
			return false
		end
	end
	return false
end

local function once(player: Player, build: Types.Build, kind: string, amount: number)
	if ProgressionService.claim(build.parts, kind) then
		ProgressionService.addXp(player, amount)
	end
end

function ProgressionService.init()
	BuildService.PanelClosed:Connect(function(player: Player, build: Types.Build)
		once(player, build, "Build", Rewards.Build)
	end)
	TestService.Finished:Connect(function(player: Player, outcome: Types.TestOutcome)
		local build = BuildService.getFinished(player)
		if outcome == "Pass" and build then
			once(player, build, "Test", Rewards.TestPass)
		end
	end)
	ListingService.Listed:Connect(function(player: Player, listing: Types.PlayerListing)
		if listing.build then
			once(player, listing.build, "List", Rewards.ListPc)
		end
	end)
	BuyerService.Sold:Connect(function(player: Player, _: string, price: number)
		ProgressionService.addXp(player, price * Rewards.SalePerDollar)
	end)
end

return ProgressionService
