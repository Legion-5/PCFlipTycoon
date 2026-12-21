--!strict
-- Collects what happened while a player was away, for the "While you were
-- away" window (GDD 5.11). Other services add to it when they catch up after a
-- join; the client fetches it once.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

local NetServer = require(script.Parent.Parent.Util.NetServer)
local DataService = require(script.Parent.DataService)

local AwayService = {}

local summaries: { [Player]: Types.AwaySummary } = {}

local function summaryOf(player: Player): Types.AwaySummary
	local existing = summaries[player]
	if existing then
		return existing
	end
	local created: Types.AwaySummary = { seconds = 0, parcels = 0, offers = {} }
	summaries[player] = created
	return created
end

function AwayService.addParcels(player: Player, count: number)
	summaryOf(player).parcels += count
end

-- `best` is the highest offer that came in for this item.
function AwayService.addOffers(player: Player, title: string, count: number, best: number)
	table.insert(summaryOf(player).offers, { title = title, count = count, best = best })
end

function AwayService.init()
	Players.PlayerRemoving:Connect(function(player: Player)
		summaries[player] = nil
	end)
	-- Handed out once; nil when nothing happened.
	NetServer.onInvoke("GetAway", NetServer.noArgs, function(player: Player): Types.AwaySummary?
		local summary = summaries[player]
		local session = DataService.getSession(player)
		summaries[player] = nil
		if not summary or not session or session.previousLastSeen <= 0 then
			return nil
		end
		summary.seconds = math.max(0, session.joinedAt - session.previousLastSeen)
		return summary
	end)
end

return AwayService
