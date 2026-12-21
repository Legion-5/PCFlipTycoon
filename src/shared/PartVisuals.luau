--!strict
-- Builds the 3D model of a part for the workbench, from catalog data.
-- M5.2: recognisable placeholder shapes (a board with a socket and slots, a
-- fan, a card with fans...). M5.3 replaces these with detailed models from
-- ReplicatedStorage.Assets.Parts; callers don't change.
--
-- Every model is centred on its PrimaryPart ("Body"), faces -X (towards the
-- open side of the case), is anchored and doesn't collide.

local Types = require(script.Parent.Types)
local BuildLayout = require(script.Parent.BuildLayout)

type PartDef = Types.PartDef

local PartVisuals = {}

local METAL = Color3.fromHex("B8BEC6")
local DARK = Color3.fromHex("23262C")
local PCB = Color3.fromHex("1F5A3A")
local FAN = Color3.fromHex("15171A")

local function accent(def: PartDef): Color3
	return BuildLayout.BrandColor[def.brand] or DARK
end

local function add(model: Model, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = offset
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CastShadow = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		part.Shape = shape
	end
	part.Parent = model
	return part
end

-- A fan seen from -X: a dark disc with a hub.
local function fan(model: Model, at: CFrame, diameter: number)
	add(model, "Fan", Vector3.new(0.06, diameter, diameter), at * CFrame.Angles(0, 0, 0), FAN, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	add(model, "Hub", Vector3.new(0.08, diameter * 0.3, diameter * 0.3), at * CFrame.new(-0.02, 0, 0), METAL, Enum.Material.Metal, Enum.PartType.Cylinder)
end

local builders: { [string]: (Model, PartDef) -> Part } = {}

builders.Case = function(m, def)
	local size = BuildLayout.caseSize(def)
	local color = accent(def)
	local body = add(m, "Body", Vector3.new(0.08, size.Y, size.Z), CFrame.new(size.X / 2 - 0.04, 0, 0), color, Enum.Material.Metal)
	add(m, "Top", Vector3.new(size.X, 0.08, size.Z), CFrame.new(0, size.Y / 2 - 0.04, 0), color, Enum.Material.Metal)
	add(m, "Bottom", Vector3.new(size.X, 0.08, size.Z), CFrame.new(0, -size.Y / 2 + 0.04, 0), color, Enum.Material.Metal)
	add(m, "Front", Vector3.new(size.X, size.Y, 0.08), CFrame.new(0, 0, -size.Z / 2 + 0.04), color, Enum.Material.Metal)
	add(m, "Rear", Vector3.new(size.X, size.Y, 0.08), CFrame.new(0, 0, size.Z / 2 - 0.04), color, Enum.Material.Metal)
	add(m, "Interior", Vector3.new(0.02, size.Y - 0.2, size.Z - 0.2), CFrame.new(size.X / 2 - 0.09, 0, 0), DARK)
	fan(m, CFrame.new(0, size.Y * 0.2, size.Z / 2 - 0.1) * CFrame.Angles(0, math.rad(90), 0), 0.8)
	-- The glass side panel; only visible when the panel is closed.
	local panel = add(m, "SidePanel", Vector3.new(0.06, size.Y - 0.1, size.Z - 0.1), CFrame.new(-size.X / 2 + 0.03, 0, 0), Color3.fromHex("9FC4D8"), Enum.Material.Glass)
	panel.Transparency = 1
	return body
end

builders.Motherboard = function(m, def)
	local size = BuildLayout.boardSize(def)
	local s = size.X / BuildLayout.BoardSize.ATX.X
	local body = add(m, "Body", Vector3.new(0.06, size.X, size.Y), CFrame.new(), PCB)
	add(m, "Socket", Vector3.new(0.05, 0.45 * s, 0.45 * s), CFrame.new(-0.04, 0.62 * s, 0.3 * s), METAL, Enum.Material.Metal)
	for i = 1, def.ramSlots or 2 do
		add(m, "RamSlot", Vector3.new(0.05, 0.95 * s, 0.05), CFrame.new(-0.04, 0.55 * s, (-0.32 - 0.14 * (i - 1)) * s), DARK)
	end
	add(m, "PcieSlot", Vector3.new(0.05, 0.06, 1.3 * s), CFrame.new(-0.04, -0.25 * s, 0.1 * s), DARK)
	add(m, "Heatsink", Vector3.new(0.12, 0.3 * s, 0.55 * s), CFrame.new(-0.07, 0.62 * s, 0.85 * s), accent(def), Enum.Material.Metal)
	add(m, "Chipset", Vector3.new(0.1, 0.35 * s, 0.35 * s), CFrame.new(-0.06, -0.75 * s, -0.4 * s), accent(def), Enum.Material.Metal)
	for i = 1, math.min(def.sataPorts or 2, 4) do
		add(m, "Sata", Vector3.new(0.08, 0.08, 0.14), CFrame.new(-0.06, (-0.6 - 0.12 * (i - 1)) * s, -0.95 * s), DARK)
	end
	return body
end

builders.CPU = function(m, def)
	local body = add(m, "Body", Vector3.new(0.06, 0.4, 0.4), CFrame.new(), PCB)
	add(m, "Spreader", Vector3.new(0.04, 0.3, 0.3), CFrame.new(-0.045, 0, 0), METAL, Enum.Material.Metal)
	add(m, "Mark", Vector3.new(0.01, 0.12, 0.12), CFrame.new(-0.07, 0.08, 0.08), accent(def), Enum.Material.SmoothPlastic)
	return body
end

builders.Cooler = function(m, def)
	if def.tier <= 1 then
		local body = add(m, "Body", Vector3.new(0.3, 0.6, 0.6), CFrame.new(), METAL, Enum.Material.Metal)
		fan(m, CFrame.new(-0.18, 0, 0), 0.55)
		return body
	end
	local height = 0.9 + 0.15 * def.tier
	local body = add(m, "Body", Vector3.new(0.45 + 0.05 * def.tier, height, 0.55), CFrame.new(-0.05, 0, 0), METAL, Enum.Material.DiamondPlate)
	add(m, "Cap", Vector3.new(0.5, 0.06, 0.6), CFrame.new(-0.05, height / 2, 0), accent(def), Enum.Material.Metal)
	fan(m, CFrame.new(-0.05, 0, -0.32) * CFrame.Angles(0, math.rad(90), 0), 0.7)
	return body
end

builders.RAM = function(m, def)
	local body = add(m, "Body", Vector3.new(0.05, 0.95, 0.06), CFrame.new(), PCB)
	add(m, "Spreader", Vector3.new(0.1, 0.9, 0.09), CFrame.new(-0.02, 0.04, 0), accent(def), Enum.Material.Metal)
	return body
end

builders.GPU = function(m, def)
	local length = (def.lengthMm or 200) / 100
	local thick = if def.tier >= 3 then 0.4 else 0.28
	local body = add(m, "Body", Vector3.new(thick, 0.55, length), CFrame.new(), DARK)
	add(m, "Stripe", Vector3.new(thick + 0.01, 0.06, length * 0.9), CFrame.new(0, 0.2, 0), accent(def), Enum.Material.Neon)
	local fans = math.clamp(def.tier, 1, 3)
	for i = 1, fans do
		local z = (i - (fans + 1) / 2) * (length / (fans + 0.5))
		add(m, "FanHole", Vector3.new(0.02, 0.42, 0.42), CFrame.new(-thick / 2 - 0.005, -0.03, z), FAN, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	end
	add(m, "Bracket", Vector3.new(thick + 0.05, 0.7, 0.04), CFrame.new(0, 0.05, length / 2 + 0.02), METAL, Enum.Material.Metal)
	return body
end

builders.Storage = function(m, def)
	local ssd = string.find(def.name, "SSD", 1, true) ~= nil
	if ssd then
		local body = add(m, "Body", Vector3.new(0.5, 0.08, 0.7), CFrame.new(), DARK)
		add(m, "Label", Vector3.new(0.4, 0.01, 0.4), CFrame.new(0, 0.045, 0), accent(def), Enum.Material.SmoothPlastic)
		return body
	end
	local body = add(m, "Body", Vector3.new(0.6, 0.15, 0.85), CFrame.new(), METAL, Enum.Material.Metal)
	add(m, "Label", Vector3.new(0.45, 0.01, 0.5), CFrame.new(0, 0.08, 0.1), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	return body
end

builders.PSU = function(m, def)
	local body = add(m, "Body", Vector3.new(0.9, 0.55, 0.95), CFrame.new(), accent(def), Enum.Material.Metal)
	add(m, "Grille", Vector3.new(0.03, 0.42, 0.42), CFrame.new(0, 0.29, 0) * CFrame.Angles(0, 0, math.rad(90)), FAN, Enum.Material.DiamondPlate, Enum.PartType.Cylinder)
	add(m, "Cables", Vector3.new(0.2, 0.3, 0.15), CFrame.new(-0.3, 0.1, -0.5), DARK, Enum.Material.Fabric)
	return body
end

-- A fresh model for one part, centred at the origin. Caller positions it.
function PartVisuals.build(def: PartDef): Model
	local model = Instance.new("Model")
	model.Name = def.id
	local builder = builders[def.category]
	local body = if builder then builder(model, def) else add(model, "Body", Vector3.new(0.4, 0.4, 0.4), CFrame.new(), accent(def))
	model.PrimaryPart = body
	-- Pivot at the model's origin (not the body's centre: the case body is its back panel).
	body.PivotOffset = body.CFrame:Inverse()
	model:SetAttribute("PartId", def.id)
	return model
end

-- Shows or hides a case model's glass side panel.
function PartVisuals.setPanelClosed(caseModel: Model, closed: boolean)
	local panel = caseModel:FindFirstChild("SidePanel")
	if panel and panel:IsA("BasePart") then
		panel.Transparency = if closed then 0.45 else 1
	end
end

return PartVisuals
