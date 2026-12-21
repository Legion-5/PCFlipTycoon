--!strict
-- Makes running PCs look alive for everyone nearby: spinning fans, a soft glow
-- and fan noise. The server tags the bench model of a PC that is switched on
-- (Config.Testing.PoweredTag). The render loop only exists while a fan turns.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local PartVisuals = require(Shared.PartVisuals)
local Trove = require(Shared.Util.Trove)
local TweenUtil = require(Shared.Util.TweenUtil)

local SoundController = require(script.Parent.SoundController)

local PoweredPcController = {}

local T = Config.Testing

type Machine = {
	rotors: { Model },
	speed: number,
	on: boolean,
	trove: Trove.Trove, -- things that live until the fans have stopped
	light: PointLight?,
	sound: Sound?,
}

local machines: { [Instance]: Machine } = {}
local loop: RBXScriptConnection? = nil

local function drop(model: Instance)
	local machine = machines[model]
	if machine then
		machines[model] = nil
		machine.trove:Clean()
	end
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	local from = if camera then camera.CFrame.Position else Vector3.zero
	for model, machine in machines do
		local change = T.FanSpeed / T.FanSpinSeconds * dt
		machine.speed = math.clamp(machine.speed + (if machine.on then change else -change), 0, T.FanSpeed)
		if not model:IsDescendantOf(Workspace) or (not machine.on and machine.speed <= 0) then
			drop(model)
			continue
		end
		local turn = CFrame.Angles(machine.speed * dt, 0, 0)
		for _, rotor in machine.rotors do
			local pivot = rotor:GetPivot()
			if rotor.Parent and (pivot.Position - from).Magnitude <= T.FanMaxDistance then
				rotor:PivotTo(pivot * turn)
			end
		end
	end
	if next(machines) == nil and loop then
		loop:Disconnect()
		loop = nil
	end
end

local function powerUp(model: Instance)
	if not model:IsDescendantOf(Workspace) then
		return -- e.g. a tagged copy that isn't on a bench
	end
	local existing = machines[model]
	if existing then
		drop(model)
	end
	local machine: Machine = { rotors = {}, speed = if existing then existing.speed else 0, on = true, trove = Trove.new() }
	machines[model] = machine

	local function collect(instance: Instance)
		if not instance:IsA("Model") or instance.Name ~= PartVisuals.RotorName then
			return
		end
		table.insert(machine.rotors, instance)
		local hub = instance:FindFirstChild("Hub")
		if not machine.light and hub and hub:IsA("BasePart") then
			local light = Instance.new("PointLight")
			light.Color = Theme.Colors.Info
			light.Range = T.GlowRange
			light.Brightness = 0
			light.Parent = hub
			machine.light = light
			machine.trove:Add(light)
			TweenUtil.play(light, TweenInfo.new(T.FanSpinSeconds), { Brightness = T.GlowBrightness })
			local sound = SoundController.loopAt("PC", "Fan", hub)
			if sound then
				machine.sound = sound
				machine.trove:Add(sound)
			end
		end
	end
	for _, descendant in model:GetDescendants() do
		collect(descendant)
	end
	machine.trove:Connect(model.DescendantAdded, collect) -- parts still streaming in

	if not loop then
		loop = RunService.PreRender:Connect(step)
	end
end

local function powerDown(model: Instance)
	local machine = machines[model]
	if not machine then
		return
	end
	machine.on = false
	local info = TweenInfo.new(T.FanSpinSeconds)
	if machine.light then
		TweenUtil.play(machine.light, info, { Brightness = 0 })
	end
	if machine.sound then
		TweenUtil.play(machine.sound, info, { Volume = 0 })
	end
end

function PoweredPcController.init()
	CollectionService:GetInstanceAddedSignal(T.PoweredTag):Connect(powerUp)
	CollectionService:GetInstanceRemovedSignal(T.PoweredTag):Connect(powerDown)
	for _, model in CollectionService:GetTagged(T.PoweredTag) do
		powerUp(model)
	end
end

return PoweredPcController
