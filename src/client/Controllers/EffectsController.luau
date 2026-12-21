--!strict
-- One-off world effects from Config.Effects: particle bursts and light flashes.
-- Everything here is client-only decoration and cleans itself up.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local TweenUtil = require(Shared.Util.TweenUtil)

local EffectsController = {}

local E = Config.Effects

-- Plays a burst (a key of Config.Effects.Bursts) at a world position.
function EffectsController.burst(name: string, position: Vector3)
	local def = E.Bursts[name]
	if not def then
		warn(`[Effects] unknown burst {name}`)
		return
	end
	-- An invisible part gives the emitters an area to come from.
	local source = Instance.new("Part")
	source.Name = "Effect_" .. name
	source.Anchored = true
	source.CanCollide = false
	source.CanTouch = false
	source.CanQuery = false
	source.CastShadow = false
	source.Transparency = 1
	source.Size = Vector3.one * math.max(def.Radius * 2, 0.05)
	source.CFrame = CFrame.new(position)
	source.Parent = Workspace
	local each = math.max(1, math.floor(def.Count / #def.Colors + 0.5))
	for _, color in def.Colors do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Texture = def.Texture
		emitter.Color = ColorSequence.new(color)
		emitter.Size = NumberSequence.new(def.Size, def.EndSize)
		emitter.Transparency = NumberSequence.new(def.Transparency, 1)
		emitter.Speed = NumberRange.new(def.SpeedMin, def.SpeedMax)
		emitter.Lifetime = NumberRange.new(def.LifeMin, def.LifeMax)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-120, 120)
		emitter.Acceleration = Vector3.new(0, -def.Gravity, 0)
		emitter.Drag = def.Drag
		emitter.LightEmission = def.Glow
		emitter.LightInfluence = 1 - def.Glow
		emitter.Parent = source
		emitter:Emit(each)
	end
	task.delay(def.LifeMax + 0.2, function()
		source:Destroy()
	end)
end

-- Lights a part up a few times (the doorbell when a parcel arrives).
function EffectsController.flash(part: BasePart, color: Color3, times: number, seconds: number)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 8
	light.Brightness = 0
	light.Parent = part
	local info = TweenInfo.new(seconds / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, times - 1, true)
	local tween = TweenUtil.play(light, info, { Brightness = 3 })
	tween.Completed:Once(function()
		light:Destroy()
	end)
end

return EffectsController
