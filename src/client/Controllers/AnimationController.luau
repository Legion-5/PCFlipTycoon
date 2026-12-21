--!strict
-- The owning client drives one upper-body graph. Roblox's Animate script
-- continues to own locomotion and the seated pose underneath it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.AnimationConfig)
local Trove = require(Shared.Util.Trove)
local TweenUtil = require(Shared.Util.TweenUtil)

local AnimationController = {}
local player = Players.LocalPlayer
local params = Config.Params
local duration = Config.FadeSeconds

type Hold = "Carry" | "Type"
type Shot = "OpenBox" | "Install" | "Remove" | "PowerOn"

local lifetime = Trove.new()
local characterTrove = lifetime:Extend()
local fade = Trove.new()
local timer = Trove.new()
local track: AnimationTrack? = nil
local hold: Hold? = nil
local typing = false
local shooting = false
local layer = 0
local target = 0

local function refreshLayer()
	local current = track
	if not current then
		return
	end
	local goal = if hold or shooting then 1 else 0
	if target == goal then
		return
	end
	target = goal
	fade:Clean()

	-- The editor can still show a pose at Layer 0. Fade the track itself
	-- too, so that an idle graph cannot override the default arm swing.
	current:AdjustWeight(math.max(goal, Config.IdleWeight), duration)
	local start = layer
	local elapsed = 0
	fade:Connect(RunService.PreAnimation, function(dt: number)
		elapsed += dt
		local alpha = if duration > 0 then math.min(elapsed / duration, 1) else 1
		layer = start + (goal - start) * alpha
		current:SetParameter(params.Layer, layer)
		if alpha == 1 then
			fade:Clean()
		end
	end)
end

function AnimationController.setHold(name: Hold?)
	hold = name
	if track and name then
		track:SetParameter(params.Hold, name)
	end
	refreshLayer()
end

-- Using the PC is allowed with a parcel. Restore the carry pose on exit.
local function refreshHold()
	AnimationController.setHold(if typing then "Type" elseif player:GetAttribute("Carrying") == true then "Carry" else nil)
end

function AnimationController.setTyping(active: boolean)
	typing = active
	refreshHold()
end

-- Every viewer fits the carry clip to the replicated parcel. Targets move
-- with its body, so different box sizes need no extra clips or frame loop.
function AnimationController.grip(box: Model, cleanup: Trove.Trove)
	local userId = box:GetAttribute("OwnerUserId")
	if Config.GraphId == "" or typeof(userId) ~= "number" then
		return
	end
	local body = box.PrimaryPart
	local owner = Players:GetPlayerByUserId(userId)
	local character = owner and owner.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not body or not character or not humanoid then
		return
	end
	local grip = Config.Grip
	for side, sign in { Left = -1, Right = 1 } do
		local arm = character:FindFirstChild(side .. "UpperArm")
		local hand = character:FindFirstChild(side .. "Hand")
		if not arm or not hand then
			continue
		end
		local point = cleanup:Add(Instance.new("Attachment"))
		point.Name = side .. "BoxGrip"
		point.Position = Vector3.new(sign * (body.Size.X / 2 + grip.SideClearance), -grip.BelowCentre, body.Size.Z * grip.DepthFraction)
		point.Parent = body
		local ik = cleanup:Add(Instance.new("IKControl"))
		ik.Name = point.Name
		ik.Type = Enum.IKControlType.Position
		ik.ChainRoot = arm
		ik.EndEffector = hand
		ik.Target = point
		ik.SmoothTime = 0
		ik.Weight = 0
		ik.Parent = humanoid
		cleanup:Add(TweenUtil.play(ik, TweenInfo.new(duration), { Weight = 1 }))
	end
end

function AnimationController.shot(name: Shot)
	local current = track
	if not current then
		return
	end
	timer:Clean()
	shooting = true
	refreshLayer()
	current:SetParameter(params.Shot, name)
	current:SetParameter(params.Fire, true)
	timer:Add(task.delay(math.max(0, Config.ShotSeconds[name] - duration), function()
		shooting = false
		refreshLayer()
	end))
end

local function detach()
	timer:Clean()
	fade:Clean()
	characterTrove:Clean()
	track = nil
	hold = nil
	typing = false
	shooting = false
	layer = 0
	target = 0
end

local function attach(character: Model)
	detach()
	characterTrove:Add(task.defer(function()
		local humanoid = character:WaitForChild("Humanoid")
		local animator = humanoid:WaitForChild("Animator") :: Animator
		while not character:IsDescendantOf(workspace) do
			character.AncestryChanged:Wait()
		end
		-- On respawn the default Animate script stops and destroys every
		-- playing track before starting its own. Join it after that cleanup.
		if #animator:GetPlayingAnimationTracks() == 0 then
			animator.AnimationPlayed:Wait()
		end
		if character ~= player.Character then
			return
		end
		local animation = characterTrove:Add(Instance.new("Animation"))
		animation.AnimationId = Config.GraphId
		local current = characterTrove:Add(animator:LoadAnimation(animation))
		current.Priority = Enum.AnimationPriority.Action
		current:Play(0, Config.IdleWeight)
		current:SetParameter(params.Layer, 0)
		track = current
		refreshHold()
	end))
end

function AnimationController.init()
	if Config.GraphId == "" then
		return
	end
	lifetime:Connect(player.CharacterRemoving, detach)
	lifetime:Connect(player.CharacterAdded, attach)
	lifetime:Connect(player:GetAttributeChangedSignal("Carrying"), refreshHold)
	if player.Character then
		attach(player.Character)
	end
end

return AnimationController
