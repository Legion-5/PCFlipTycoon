--!strict
-- The neighbour's PC (GDD 5.12): the way out for a player who can't afford a
-- PC any more. While they're stuck the Jobs app appears. A neighbour describes
-- symptoms; the player picks the broken part. The server keeps the answers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local Guard = require(Shared.Util.Guard)
local PartCatalog = require(Shared.PartCatalog)
local PostTest = require(Shared.PostTest)
local Valuation = require(Shared.Valuation)

local NetServer = require(script.Parent.Parent.Util.NetServer)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local WalletService = require(script.Parent.WalletService)
local ProgressionService = require(script.Parent.ProgressionService)

local J = Config.Jobs

local JobService = {}

type Job = {
	neighbour: string,
	solved: number,
	symptom: PostTest.Symptom,
	choices: { string },
	readyAt: number, -- os.clock(); a wrong answer costs a moment
	last: string?, -- the symptom before this one
}

local jobs: { [Player]: Job } = {}

function JobService.cooldown(data: Types.ProfileData?, now: number): number
	return math.max(0, ((data and data.jobReadyAt) or 0) - now)
end

local rng = Random.new()

local function worth(part: Types.PartInstance): number
	local def = PartCatalog.get(part.partId)
	if not def then
		return 0
	end
	local value = Valuation.partValue(def, part.trueCondition)
	return if #part.faults > 0 then value * (1 - Config.Offers.FaultyDiscount) else value
end

-- Cash plus what the player could get for everything they own.
function JobService.means(data: Types.ProfileData): number
	local stuff = 0
	for _, part in data.inventory do
		stuff += worth(part)
	end
	for _, build in data.builds do
		for _, part in build.parts do
			stuff += worth(part)
		end
	end
	for _, listing in data.playerListings do
		for _, part in if listing.build then listing.build.parts else { listing.part :: Types.PartInstance } do
			stuff += worth(part)
		end
	end
	for _, order in data.orders do
		if order.status ~= "Opened" then
			for _, item in order.items do
				local def = PartCatalog.get(item.partId)
				stuff += if def then Valuation.partValue(def, item.trueCondition) else 0
			end
		end
	end
	return data.cash + stuff * J.SellShare
end

local function available(player: Player): boolean
	local data = DataService.getData(player)
	return jobs[player] ~= nil
		or (data ~= nil and data.tutorialStep == Config.Tutorial.Done and JobService.means(data) < J.StuckBelow)
end

local function ask(job: Job)
	local options = {}
	for _, symptom in PostTest.Symptoms do
		if symptom.outcome ~= job.last then
			table.insert(options, symptom)
		end
	end
	local symptom = options[rng:NextInteger(1, #options)]
	job.symptom = symptom
	job.last = symptom.outcome
	-- Exactly one of the choices can cause it.
	local wrong: { string } = {}
	for _, category in PartCatalog.Categories do
		if not table.find(symptom.suspects, category) then
			table.insert(wrong, category)
		end
	end
	rng:Shuffle(wrong)
	local choices = { symptom.suspects[rng:NextInteger(1, #symptom.suspects)] :: string }
	for i = 1, J.Choices - 1 do
		table.insert(choices, wrong[i])
	end
	rng:Shuffle(choices)
	job.choices = choices
end

local function view(player: Player, message: string?, right: boolean?): Types.JobView
	local job = jobs[player]
	return {
		active = job ~= nil,
		available = available(player),
		neighbour = if job then job.neighbour else nil,
		symptom = if job then job.symptom.seen else nil,
		choices = if job then table.clone(job.choices) else {},
		solved = if job then job.solved else 0,
		total = J.Questions,
		pay = J.Pay,
		waitSeconds = JobService.cooldown(DataService.getData(player), os.time()),
		message = message,
		right = right,
	}
end

local function act(player: Player, action: string, choice: string?): Types.JobView?
	local data = DataService.getData(player)
	if not data or not PlotService.isAtPc(player) then
		return nil
	end
	local now = os.clock()
	local job = jobs[player]
	if action == "look" then
		return view(player)
	elseif action == "start" then
		if job then
			return view(player)
		elseif not available(player) then
			return view(player, "Nobody needs help right now.")
		elseif JobService.cooldown(data, os.time()) > 0 then
			return view(player, "Nobody needs help yet. Try again in a moment.")
		end
		local created: Job = {
			neighbour = J.Neighbours[rng:NextInteger(1, #J.Neighbours)],
			solved = 0,
			symptom = PostTest.Symptoms[1],
			choices = {},
			readyAt = 0,
		}
		ask(created)
		jobs[player] = created
		return view(player)
	end
	-- answer
	if not job or not choice or not table.find(job.choices, choice) or now < job.readyAt then
		return view(player)
	end
	if not table.find(job.symptom.suspects, choice :: Types.Category) then
		job.readyAt = now + J.WrongPauseSeconds
		ask(job)
		return view(player, "No, that didn't help. Try another one.", false)
	end
	job.solved += 1
	if job.solved < J.Questions then
		ask(job)
		return view(player, "That's it! But now something else is wrong.", true)
	end
	jobs[player] = nil
	data.jobReadyAt = os.time() + J.CooldownSeconds
	WalletService.add(player, J.Pay, "Job", `Fixed {job.neighbour}'s PC`)
	ProgressionService.addXp(player, Config.Progression.Rewards.SideJob)
	return view(player, `It works! {job.neighbour} paid you ${J.Pay}.`, true)
end

function JobService.init()
	Players.PlayerRemoving:Connect(function(player: Player)
		jobs[player] = nil
	end)
	local ACTIONS: { [string]: boolean } = { look = true, start = true, answer = true }
	NetServer.onInvoke("JobAction", function(_: Player, ...: unknown): boolean
		local action, choice = ...
		return select("#", ...) <= 2 and Guard.oneOf(action, ACTIONS) and (choice == nil or Guard.id(choice))
	end, act)
end

function JobService.start()
	task.spawn(function()
		while true do
			task.wait(J.CheckSeconds)
			for _, player in Players:GetPlayers() do
				local open = available(player)
				if player:GetAttribute("JobAvailable") ~= open then
					player:SetAttribute("JobAvailable", open)
					if open then
						NetServer.toast(player, "Short on cash? A neighbour needs help. Open Jobs on your PC.", "Info")
					end
				end
			end
		end
	end)
end

return JobService
