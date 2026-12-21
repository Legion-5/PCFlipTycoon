--!strict
-- Mirrors the HUD stats (XP, level, rating) to player attributes, and answers
-- the client's one-time GetInitialData request.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local Progression = require(Shared.Progression)

local NetServer = require(script.Parent.Parent.Util.NetServer)
local DataService = require(script.Parent.DataService)

local PlayerStateService = {}

local function publish(player: Player, data: Types.ProfileData)
	player:SetAttribute("XP", data.xp)
	player:SetAttribute("Level", Progression.levelForXp(data.xp))
	player:SetAttribute("Rating", data.rating)
end

function PlayerStateService.init()
	DataService.ProfileLoaded:Connect(publish)

	NetServer.onInvoke("GetInitialData", NetServer.noArgs, function(player: Player): Types.InitialData?
		local data = DataService.getData(player)
		if not data then
			return nil
		end
		local plotIndex = player:GetAttribute("PlotIndex")
		return {
			settings = table.clone(data.settings),
			temporary = DataService.isTemporary(player),
			plotIndex = if type(plotIndex) == "number" then plotIndex else nil,
		}
	end)
end

-- Call after changing xp or rating so the HUD updates.
function PlayerStateService.refresh(player: Player)
	local data = DataService.getData(player)
	if data then
		publish(player, data)
	end
end

-- Changes the seller rating, kept within the allowed range.
function PlayerStateService.addRating(player: Player, change: number)
	local data = DataService.getData(player)
	if data then
		-- Two decimals: many small steps would pile up rounding noise.
		local rating = math.floor((data.rating + change) * 100 + 0.5) / 100
		data.rating = math.clamp(rating, Config.Economy.RatingMin, Config.Economy.RatingMax)
		publish(player, data)
	end
end

return PlayerStateService
