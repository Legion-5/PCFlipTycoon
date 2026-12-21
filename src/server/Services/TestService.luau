--!strict
-- Power On at the bench (GDD 5.5). The server decides what the test shows
-- (PostTest) and when it ends; the client plays it on the test monitor. A
-- result only counts if the PC stayed on until the end: powering off, opening
-- the case or leaving the bench cancels the test.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Guard = require(Shared.Util.Guard)
local Signal = require(Shared.Util.Signal)
local PostTest = require(Shared.PostTest)

local NetServer = require(script.Parent.Parent.Util.NetServer)
local BuildService = require(script.Parent.BuildService)

local TestService = {}

-- (player, outcome, score) when a test runs to its end. M8 grants XP from this.
TestService.Finished = Signal.new() :: Signal.Signal<Player, Types.TestOutcome, number>

type Run = { plan: Types.TestPlan, blame: string? }

-- The PC that is switched on right now, per player (testing or idling after a test).
local runs: { [Player]: Run } = {}
local rng = Random.new()

local ACTIONS: { [string]: boolean } = { on = true, off = true }

local function powerOff(player: Player)
	if runs[player] then
		runs[player] = nil
		BuildService.setPowered(player, false)
	end
end

local function finish(player: Player, run: Run)
	if runs[player] ~= run then
		return
	end
	local plan = run.plan
	if plan.outcome ~= "Pass" and plan.outcome ~= "Artifacts" then
		powerOff(player) -- it died by itself
	end
	-- Only a full run gives a score.
	local score = if plan.outcome == "Pass" or plan.outcome == "Artifacts" then plan.score else 0
	local fault = BuildService.recordTest(player, plan.outcome, score, run.blame)
	NetServer.fire("TestFinished", player, plan.outcome, score, fault)
	TestService.Finished:Fire(player, plan.outcome, score)
end

local function powerOn(player: Player): Types.PowerResult
	powerOff(player)
	local parts = BuildService.getTestParts(player)
	if not parts then
		return { ok = false, message = "Put the PC together first." }
	end
	local plan, blame = PostTest.plan(parts, rng:NextNumber())
	local run: Run = { plan = plan, blame = blame }
	runs[player] = run
	BuildService.setPowered(player, true)
	task.delay(run.plan.seconds, finish, player, run)
	return { ok = true, message = "", plan = run.plan }
end

function TestService.init()
	-- Opening the panel or changing a part cuts the power, and so does leaving.
	BuildService.Changed:Connect(powerOff)
	BuildService.Exited:Connect(powerOff)

	NetServer.onInvoke("PowerAction", function(_: Player, ...: unknown): boolean
		local action = ...
		return select("#", ...) == 1 and Guard.oneOf(action, ACTIONS)
	end, function(player: Player, action: string): Types.PowerResult
		if action == "off" then
			powerOff(player)
			return { ok = true, message = "" }
		end
		local ok, reason = BuildService.canPowerOn(player)
		if not ok then
			return { ok = false, message = reason or "Can't power on yet." }
		end
		return powerOn(player)
	end)
end

-- Debug: powers on without sitting at the bench.
function TestService.debugPowerOn(player: Player): Types.PowerResult
	return powerOn(player)
end

return TestService
