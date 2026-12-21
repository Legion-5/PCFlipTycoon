--!strict
-- The buyer's visit (GDD 5.6, 5.8): walks in from the street, picks the item
-- up and carries it away. Pure show, played on every nearby client; the
-- server settles the sale at the same moment (Selling.pickupSeconds).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Net = require(Shared.Net)
local Selling = require(Shared.Selling)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local TweenUtil = require(Shared.Util.TweenUtil)

local SoundController = require(script.Parent.SoundController)

local BuyerVisitController = {}

local O = Config.Offers
local WALK_ANIMATION = "rbxassetid://507777826" -- Roblox's default R15 walk
local WALK_ANIMATION_SPEED = 13 -- studs per second it was made for
local CARRY = CFrame.new(0, -1.4, -2.2)

local function bedroomOf(plotIndex: number): Model?
	local plots = Workspace:FindFirstChild(Config.Plots.FolderName)
	local plot = plots and plots:FindFirstChild(Config.Plots.ModelPrefix .. tostring(plotIndex))
	local bedroom = plot and plot:FindFirstChild(Config.Plots.BedroomName)
	return if bedroom and bedroom:IsA("Model") then bedroom else nil
end

local function makeBuyer(variant: number): (Model?, BasePart?, number)
	local rigs = ReplicatedStorage:FindFirstChild("BuyerRigs")
	local template = rigs and rigs:FindFirstChild(tostring(variant))
	if not template or not template:IsA("Model") then
		return nil, nil, 0
	end
	local buyer = template:Clone()
	buyer.Name = "Buyer"
	local root = buyer:FindFirstChild("HumanoidRootPart")
	local humanoid = buyer:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid then
		buyer:Destroy()
		return nil, nil, 0
	end
	humanoid.EvaluateStateMachine = false -- moved by tweens, no physics needed
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	root.Anchored = true
	for _, part in buyer:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
		end
	end
	return buyer, root, humanoid.HipHeight + root.Size.Y / 2
end

local function visit(item: Model, plotIndex: number, spot: number, variant: number)
	local bedroom = bedroomOf(plotIndex)
	local camera = Workspace.CurrentCamera
	if not bedroom or not camera then
		return
	end
	local pivot = bedroom:GetPivot()
	if (camera.CFrame.Position - pivot.Position).Magnitude > O.BuyerViewDistance then
		return
	end
	local buyer, root, height = makeBuyer(variant)
	if not buyer or not root then
		return
	end
	local trove = Trove.new()
	trove:Add(buyer)
	-- Our own copy: the server removes the original when the sale is settled.
	local carried = item:Clone()
	local tag = carried:FindFirstChild("PriceTag")
	if tag then
		tag:Destroy()
	end
	trove:Add(carried)

	local points = {}
	for _, point in Selling.buyerPath(spot) do
		table.insert(points, pivot * (point + Vector3.new(0, height, 0)))
	end
	root.CFrame = CFrame.lookAt(points[1], points[2])
	buyer.Parent = Workspace

	local animation = Instance.new("Animation")
	animation.AnimationId = WALK_ANIMATION
	trove:Add(animation)
	local animator = buyer:FindFirstChildWhichIsA("Animator", true)
	local walk: AnimationTrack? = nil
	if animator then
		local track = animator:LoadAnimation(animation)
		track.Looped = true
		walk = track
	end

	local function walkTo(target: Vector3)
		local from = root.Position
		local flat = Vector3.new(target.X, from.Y, target.Z)
		local distance = (flat - from).Magnitude
		if distance < 0.05 then
			return
		end
		local facing = CFrame.lookAt(from, flat).Rotation
		TweenUtil.play(root, TweenInfo.new(0.15), { CFrame = CFrame.new(from) * facing })
		local seconds = distance / O.BuyerWalkSpeed
		local tween = TweenService:Create(root, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { CFrame = CFrame.new(flat) * facing })
		tween:Play()
		task.wait(seconds)
	end

	-- In
	SoundController.playAt("Delivery", "Doorbell", root)
	if walk then
		walk:Play(0.1, 1, O.BuyerWalkSpeed / WALK_ANIMATION_SPEED)
	end
	for i = 2, #points do
		walkTo(points[i])
	end
	if walk then
		walk:Stop(0.15)
	end
	local itemAt = pivot * O.SaleSpots[spot].Position
	root.CFrame = CFrame.lookAt(root.Position, Vector3.new(itemAt.X, root.Position.Y, itemAt.Z))
	task.wait(O.BuyerGrabSeconds)

	-- Out, with the item in front of them
	if item.Parent then
		item:Destroy() -- only here; the server's copy goes at the same time
	end
	SoundController.playAt("Delivery", "BoxPickUp", root)
	carried.Parent = Workspace
	trove:Connect(RunService.PreRender, function()
		carried:PivotTo(root.CFrame * CARRY * CFrame.Angles(0, math.pi, 0))
	end)
	if walk then
		walk:Play(0.1, 1, O.BuyerWalkSpeed / WALK_ANIMATION_SPEED)
	end
	for i = #points - 1, 1, -1 do
		walkTo(points[i])
	end
	trove:Clean()
end

-- "+$72" rising from the spot, for the seller.
local function cashPop(plotIndex: number, spot: number, amount: number)
	local bedroom = bedroomOf(plotIndex)
	local frame = O.SaleSpots[spot]
	if not bedroom or not frame then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = bedroom:GetPivot() * (frame + Vector3.new(0, 3, 0))
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(5, 1.8)
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Theme.Fonts.Heavy
	label.TextScaled = true
	label.TextColor3 = Theme.Colors.Accent
	label.TextStrokeTransparency = 0.3
	label.Text = Format.signedMoney(amount)
	label.Parent = gui
	gui.Parent = anchor
	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(Theme.Colors.Accent)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.25, 0)
	sparks.Speed = NumberRange.new(5, 9)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Lifetime = NumberRange.new(0.4, 0.8)
	sparks.Rate = 0
	sparks.Parent = anchor
	anchor.Parent = Workspace
	sparks:Emit(24)
	local info = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenUtil.play(anchor, info, { CFrame = anchor.CFrame + Vector3.new(0, 2.5, 0) })
	local out = TweenUtil.play(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 })
	out.Completed:Once(function()
		anchor:Destroy()
	end)
end

function BuyerVisitController.init()
	Net.event("BuyerPickup").OnClientEvent:Connect(function(item: unknown, plotIndex: unknown, spot: unknown, variant: unknown)
		if typeof(item) == "Instance" and item:IsA("Model") and type(plotIndex) == "number" and type(spot) == "number" and type(variant) == "number" and O.SaleSpots[spot] then
			visit(item, plotIndex, spot, variant)
		end
	end)
	Net.event("SaleDone").OnClientEvent:Connect(function(info: unknown)
		if type(info) ~= "table" then
			return
		end
		local sale = info :: { [string]: any }
		local plotIndex = game:GetService("Players").LocalPlayer:GetAttribute("PlotIndex")
		-- The HUD plays the cash sound when the money arrives.
		if type(sale.amount) == "number" and sale.amount > 0 and type(sale.spot) == "number" and type(plotIndex) == "number" then
			cashPop(plotIndex, sale.spot, sale.amount)
		end
	end)
end

return BuyerVisitController
