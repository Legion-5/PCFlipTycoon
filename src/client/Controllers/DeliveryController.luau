--!strict
-- The client side of parcels (GDD 5.3). The server does all the logic through
-- prompts on the boxes; this controller:
--   - hides box prompts (and the bench's "Put box down") on other people's
--     plots, and shows "Put box down" only while you carry a box,
--   - plays the doorbell, pick-up, drop, tape-rip and trash sounds and toasts,
--   - animates every box that opens (flaps swing open, tape vanishes) for
--     everyone who can see it, and pops the unboxed parts up for the owner.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Net = require(Shared.Net)
local PartCatalog = require(Shared.PartCatalog)
local PartVisuals = require(Shared.PartVisuals)
local TweenUtil = require(Shared.Util.TweenUtil)
local Trove = require(Shared.Util.Trove)

local AnimationController = require(script.Parent.AnimationController)
local EffectsController = require(script.Parent.EffectsController)
local SoundController = require(script.Parent.SoundController)
local ToastController = require(script.Parent.ToastController)

local DeliveryController = {}

local D = Config.Delivery
local player = Players.LocalPlayer
local PLACE_PROMPT = "PlaceBox"
local MAX_POPS = 4 -- parts shown popping out of one box (junk PCs hold more)
local POP_STAGGER = 0.15
local CONDITION_ORDER = { "Broken", "Poor", "Fair", "Good", "Mint" } -- worst to best

local plotsFolder: Instance? = nil

-- Prompt visibility ---------------------------------------------------------------

local function plotOf(instance: Instance): Model?
	local current: Instance? = instance
	while current and current.Parent ~= plotsFolder do
		current = current.Parent
	end
	return if current and current:IsA("Model") then current else nil
end

local function isMine(instance: Instance): boolean
	local plot = plotOf(instance)
	return plot ~= nil and plot:GetAttribute("OwnerUserId") == player.UserId
end

local function refreshPrompt(prompt: ProximityPrompt)
	if prompt:GetAttribute("OwnerOnly") ~= true and prompt.Name ~= PLACE_PROMPT then
		return
	end
	local show = isMine(prompt)
	-- e.g. the bench's Build prompt: not while your hands are full.
	if prompt:GetAttribute("HideWhileCarrying") == true and player:GetAttribute("Carrying") == true then
		show = false
	end
	if prompt.Name == PLACE_PROMPT then
		-- Only while carrying, and only when the bench is free (the server marks
		-- the anchor Busy); otherwise it would steal E from the box's own prompt.
		local anchor = prompt.Parent
		local busy = anchor ~= nil and anchor:GetAttribute("Busy") == true
		show = show and player:GetAttribute("Carrying") == true and not busy
	end
	prompt.Enabled = show
end

local function refreshAll()
	if not plotsFolder then
		return
	end
	for _, descendant in plotsFolder:GetDescendants() do
		if descendant:IsA("ProximityPrompt") then
			refreshPrompt(descendant)
		end
	end
end

-- Opening animation ------------------------------------------------------------------

local function swingFlap(flap: BasePart, direction: number)
	local hinge = flap:FindFirstChild("Hinge")
	if not hinge or not hinge:IsA("Attachment") then
		return
	end
	local pivot = hinge.WorldCFrame
	local offset = pivot:ToObjectSpace(flap.CFrame)
	local angle = Instance.new("NumberValue")
	angle.Value = 0
	angle.Changed:Connect(function(degrees: number)
		if flap.Parent then
			flap.CFrame = pivot * CFrame.Angles(0, 0, math.rad(degrees) * direction) * offset
		end
	end)
	local tween = TweenUtil.play(angle, TweenInfo.new(D.FlapSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = D.FlapOpenDegrees })
	tween.Completed:Once(function()
		angle:Destroy()
	end)
end

local function animateOpen(box: Model)
	if box:GetAttribute("AnimatedOpen") then
		return
	end
	box:SetAttribute("AnimatedOpen", true) -- local only, stops a second run
	local left = box:FindFirstChild("FlapL")
	local right = box:FindFirstChild("FlapR")
	-- The left flap's hinge is on its -X edge, so it swings the other way.
	if left and left:IsA("BasePart") then
		swingFlap(left, 1)
	end
	if right and right:IsA("BasePart") then
		swingFlap(right, -1)
	end
	local tape = box:FindFirstChild("Tape")
	if tape and tape:IsA("BasePart") then
		TweenUtil.play(tape, Theme.Motion.Fast, { Transparency = 1 })
	end
end

local function watchBox(box: Model)
	local connections = Trove.new()
	local grip = connections:Extend()
	local function check()
		grip:Clean()
		local state = box:GetAttribute("State")
		if state == "Carried" then
			AnimationController.grip(box, grip)
		elseif state == "Empty" then
			animateOpen(box)
		end
	end
	connections:Connect(box:GetAttributeChangedSignal("State"), check)
	connections:Connect(box.AncestryChanged, function()
		if not box:IsDescendantOf(Workspace) then
			connections:Clean()
		end
	end)
	check()
end

-- Where a box touches the ground, for dust.
local function under(body: BasePart): Vector3
	return body.Position - Vector3.new(0, body.Size.Y / 2, 0)
end

-- The unboxed part floats up out of the box with its name, spins and fades.
local function popPart(box: Model, partId: string, condition: string, index: number, count: number)
	local def = PartCatalog.get(partId)
	local body = box.PrimaryPart
	if not def or not body then
		return
	end
	local startCFrame = body.CFrame * CFrame.new(0, body.Size.Y / 2 + 0.4, 0)
	local item = PartVisuals.preview(def)
	item.Name = "UnboxPop"
	local pieces: { BasePart } = {}
	for _, piece in item:GetDescendants() do
		if piece:IsA("BasePart") then
			piece.Anchored = true
			piece.CanCollide = false
			piece.CanQuery = false
			piece.CanTouch = false
			piece.CastShadow = false
			table.insert(pieces, piece)
		elseif piece:IsA("SurfaceGui") then
			piece.Enabled = false -- the name is on the label; these can't fade
		end
	end
	local extents = item:GetExtentsSize()
	local fit = math.min(1, D.PopMaxSize / math.max(extents.X, extents.Y, extents.Z))
	item:ScaleTo(fit)
	item:PivotTo(startCFrame)

	local anchor = Instance.new("Part")
	anchor.Name = "Label"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.1
	anchor.CFrame = startCFrame
	anchor.Parent = item
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(220, 46)
	billboard.StudsOffset = Vector3.new(0, 1.4, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = `{PartCatalog.displayName(def)}\n{condition}`
	label.TextColor3 = Theme.Colors.Text
	label.TextStrokeTransparency = 0.3
	label.FontFace = Theme.Fonts.Bold
	label.TextScaled = true
	label.Parent = billboard
	item.Parent = Workspace

	local spread = (index - 1) * D.PopSpread - (math.min(count, MAX_POPS) - 1) * D.PopSpread / 2
	TweenUtil.number(0, 1, TweenInfo.new(D.PopRiseSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out), function(alpha: number)
		if item.Parent then
			item:PivotTo(startCFrame * CFrame.new(spread * alpha, D.PopHeight * alpha, 0) * CFrame.Angles(0, math.pi * alpha, 0))
		end
	end)
	task.delay(D.PopRiseSeconds, function()
		local info = TweenInfo.new(D.PopSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		for _, piece in pieces do
			TweenUtil.play(piece, info, { Transparency = 1 })
		end
		local fade = TweenUtil.play(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 })
		fade.Completed:Once(function()
			item:Destroy()
		end)
	end)
end

-- Server events ---------------------------------------------------------------------

local function doorbellPart(): BasePart?
	local plotIndex = player:GetAttribute("PlotIndex")
	local plot = plotsFolder and plotsFolder:FindFirstChild(Config.Plots.ModelPrefix .. tostring(plotIndex))
	local bedroom = plot and plot:FindFirstChild(Config.Plots.BedroomName)
	local door = bedroom and bedroom:FindFirstChild("Door")
	local bell = door and door:FindFirstChild("Doorbell")
	return if bell and bell:IsA("BasePart") then bell else nil
end

local function bodyOf(box: unknown): BasePart?
	if typeof(box) == "Instance" and (box :: Instance):IsA("Model") then
		return (box :: Model).PrimaryPart
	end
	return nil
end

local function onEvent(kind: unknown, box: unknown, info: unknown)
	local details: { [string]: any } = if type(info) == "table" then info :: any else {}
	local body = bodyOf(box)
	if kind == "Arrived" then
		local bell = doorbellPart()
		if bell then
			SoundController.playAt("Delivery", "Doorbell", bell)
		else
			SoundController.play("Delivery", "Doorbell")
		end
		if bell then
			EffectsController.flash(bell, Theme.Colors.Accent, Config.Effects.BellFlashes, Config.Effects.BellFlashSeconds)
		end
		if body then
			EffectsController.burst("Dust", under(body))
		end
		local title = if type(details.title) == "string" then details.title else "your order"
		ToastController.show(`Ding-dong! Parcel at the door: {title}`, "Info")
	elseif kind == "PickedUp" then
		SoundController.play("Delivery", "BoxPickUp")
		if body then
			EffectsController.burst("Dust", under(body))
		end
	elseif kind == "PutDown" then
		if body then
			SoundController.playAt("Delivery", "BoxDrop", body)
			EffectsController.burst("Dust", under(body))
		end
	elseif kind == "Opened" then
		AnimationController.shot("OpenBox")
		if body then
			SoundController.playAt("Delivery", "TapeRip", body)
			EffectsController.burst("Paper", body.Position + Vector3.new(0, body.Size.Y / 2, 0))
		end
		local model = if typeof(box) == "Instance" and (box :: Instance):IsA("Model") then box :: Model else nil
		if model then
			animateOpen(model)
		end
		local parts = if type(details.parts) == "table" then details.parts else {}
		for i, entry in parts do
			if type(entry) ~= "table" or type(entry.partId) ~= "string" or type(entry.condition) ~= "string" then
				continue
			end
			local def = PartCatalog.get(entry.partId)
			if model and i <= MAX_POPS then
				task.delay((i - 1) * POP_STAGGER, popPart, model, entry.partId, entry.condition, i, #parts)
			end
			if def and type(entry.listed) == "string" and entry.listed ~= entry.condition then
				local listedRank = table.find(CONDITION_ORDER, entry.listed) or 0
				local trueRank = table.find(CONDITION_ORDER, entry.condition) or 0
				if trueRank < listedRank then
					ToastController.show(`Not as described: {PartCatalog.displayName(def)} is {entry.condition}, not {entry.listed}.`, "Warning")
				else
					ToastController.show(`Lucky! {PartCatalog.displayName(def)} is better than listed: {entry.condition}.`, "Success")
				end
			end
		end
		local title = if type(details.title) == "string" then details.title else "the box"
		local count = #parts
		local onBench = if type(details.onBench) == "number" then details.onBench else 0
		if onBench > 0 then
			ToastController.show(`{title} is on your workbench. Press B there to finish it.`, "Success")
		else
			ToastController.show(if count == 1 then `Unboxed {title}.` else `Unboxed {title}: {count} parts.`, "Success")
		end
		SoundController.playUi("Success")
	elseif kind == "Trashed" then
		SoundController.play("Delivery", "Trash")
	elseif kind == "Refused" then
		SoundController.playUi("Error")
		if type(details.message) == "string" then
			ToastController.show(details.message, "Warning")
		end
	end
end

-- Lifecycle -----------------------------------------------------------------------------

function DeliveryController.init()
	Net.event("Delivery").OnClientEvent:Connect(onEvent)
	player:GetAttributeChangedSignal("Carrying"):Connect(refreshAll)

	task.spawn(function()
		local plots = Workspace:WaitForChild(Config.Plots.FolderName, 30)
		if not plots then
			return
		end
		plotsFolder = plots
		plots.DescendantAdded:Connect(function(descendant: Instance)
			if descendant:IsA("ProximityPrompt") then
				refreshPrompt(descendant)
				if descendant.Name == PLACE_PROMPT and descendant.Parent then
					descendant.Parent:GetAttributeChangedSignal("Busy"):Connect(function()
						refreshPrompt(descendant)
					end)
				end
			elseif descendant:IsA("Model") and descendant:GetAttribute("OrderId") ~= nil then
				watchBox(descendant)
			end
		end)
		for _, plot in plots:GetChildren() do
			plot:GetAttributeChangedSignal("OwnerUserId"):Connect(refreshAll)
		end
		for _, descendant in plots:GetDescendants() do
			if descendant:IsA("Model") and descendant:GetAttribute("OrderId") ~= nil then
				watchBox(descendant)
			elseif descendant:IsA("ProximityPrompt") and descendant.Name == PLACE_PROMPT and descendant.Parent then
				descendant.Parent:GetAttributeChangedSignal("Busy"):Connect(function()
					refreshPrompt(descendant)
				end)
			end
		end
		refreshAll()
	end)
end

return DeliveryController
