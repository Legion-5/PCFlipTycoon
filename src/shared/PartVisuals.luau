--!strict
-- Builds the 3D model of a part for the workbench, from catalog data.
-- Generate templates on demand so unused catalog items cost no instances.
-- Each template has a Mount attachment at the slot origin and faces -X.

local Types = require(script.Parent.Types)
local BuildLayout = require(script.Parent.BuildLayout)

type PartDef = Types.PartDef

local PartVisuals = {}

-- The spinning part of every fan: a Model whose pivot turns around its X axis.
PartVisuals.RotorName = "FanRotor"
PartVisuals.GlassTransparency = 0.45 -- the closed side panel

local METAL = Color3.fromHex("B8BEC6")
local DARK = Color3.fromHex("23262C")
local PCB = Color3.fromHex("1F5A3A")
local FAN = Color3.fromHex("15171A")

local function accent(def: PartDef): Color3
	return BuildLayout.BrandColor[def.brand] or DARK
end

-- The brand's second colour (the `index`th, round and round), or its main one.
local function trim(def: PartDef, index: number?): Color3
	local colors = BuildLayout.BrandTrim[def.brand]
	return if colors then colors[((index or 1) - 1) % #colors + 1] else accent(def)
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

local function badge(part: Part, def: PartDef, face: Enum.NormalId?)
	local surface = Instance.new("SurfaceGui")
	surface.Name = "Nameplate"
	surface.Face = face or Enum.NormalId.Left
	surface.CanvasSize = Vector2.new(420, 110)
	surface.LightInfluence = 0.25
	surface.MaxDistance = 24
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = DARK
	label.BorderSizePixel = 0
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = def.brand .. "\n" .. def.name
	label.Parent = surface
	surface.Parent = part
end

local function fan(model: Model, at: CFrame, diameter: number, color: Color3)
	add(model, "Fan", Vector3.new(0.04, diameter, diameter), at, FAN, nil, Enum.PartType.Cylinder)
	-- Hub and blades are one model with its pivot on the axis, so it can spin.
	local rotor = Instance.new("Model")
	rotor.Name = PartVisuals.RotorName
	for i = 1, 7 do
		local spoke = at * CFrame.Angles(i * 2 * math.pi / 7, 0, 0)
		add(rotor, "Blade", Vector3.new(0.022, diameter * 0.33, diameter * 0.14),
			spoke * CFrame.new(-0.026, diameter * 0.29, 0) * CFrame.Angles(0.46, 0, 0), Color3.fromHex("41454D"))
	end
	rotor.PrimaryPart = add(rotor, "Hub", Vector3.new(0.05, diameter * 0.31, diameter * 0.31), at * CFrame.new(-0.03, 0, 0), color, Enum.Material.Metal, Enum.PartType.Cylinder)
	rotor.Parent = model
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
	fan(m, CFrame.new(0, size.Y * 0.2, size.Z / 2 - 0.1) * CFrame.Angles(0, -math.pi / 2, 0), 0.8, trim(def))
	for i = 1, math.min(def.tier, 3) do
		fan(m, CFrame.new(0, size.Y / 2 - 0.49 - (i - 1) * 0.74, -size.Z / 2 + 0.12)
			* CFrame.Angles(0, math.pi / 2, 0), 0.68, trim(def))
	end
	for _, z in { -0.46, 0.46 } do
		add(m, "DriveRail", Vector3.new(0.7, 0.68, 0.035), CFrame.new(-size.X / 2 + 0.55, 0.43 - size.Y / 2, 0.6 - size.Z / 2 + z), DARK)
	end
	badge(add(m, "Trim", Vector3.new(0.035, 0.13, 0.65), CFrame.new(-size.X / 2, size.Y / 2 - 0.07, 0), trim(def)), def)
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
	for i = 0, 3 + def.tier do
		add(m, "VRMFin", Vector3.new(0.08, 0.31 * s, 0.025),
			CFrame.new(-0.15, 0.62 * s, (0.62 + i * 0.065) * s), if BuildLayout.BrandTrim[def.brand] then trim(def, i + 1) else METAL, Enum.Material.Metal)
	end
	badge(add(m, "BoardID", Vector3.new(0.025, 0.14 * s, 0.64 * s), CFrame.new(-0.05, 0.12 * s, 0.53 * s), DARK), def)
	add(m, "Chipset", Vector3.new(0.1, 0.35 * s, 0.35 * s), CFrame.new(-0.06, -0.75 * s, -0.4 * s), accent(def), Enum.Material.Metal)
	for i = 1, math.min(def.sataPorts or 2, 4) do
		add(m, "Sata", Vector3.new(0.08, 0.08, 0.14), CFrame.new(-0.06, (-0.6 - 0.12 * (i - 1)) * s, -0.95 * s), DARK)
	end
	return body
end

builders.CPU = function(m, def)
	local body = add(m, "Body", Vector3.new(0.06, 0.4, 0.4), CFrame.new(), PCB)
	add(m, "Spreader", Vector3.new(0.04, 0.3, 0.3), CFrame.new(-0.045, 0, 0), METAL, Enum.Material.Metal)
	for y = -2, 2 do
		for z = -2, 2 do
			add(m, "Pin", Vector3.new(0.035, 0.018, 0.018), CFrame.new(0.045, y * 0.07, z * 0.07), Color3.fromHex("DBAF52"), Enum.Material.Metal)
		end
	end
	if def.includesCooler then
		add(m, "StockCooler", Vector3.new(0.17, 0.43, 0.43), CFrame.new(-0.16, 0, 0), METAL, Enum.Material.Metal)
		fan(m, CFrame.new(-0.27, 0, 0), 0.46, trim(def))
	end
	badge(add(m, "Mark", Vector3.new(0.01, 0.1, 0.26), CFrame.new(if def.includesCooler then -0.33 else -0.07, 0, 0), accent(def)), def)
	return body
end

builders.Cooler = function(m, def)
	local tower = def.tier > 1
	local depth = if tower then 0.32 + 0.09 * def.tier else 0.28
	local width = if tower then 0.65 else 0.54
	local body = add(m, "Body", Vector3.new(depth, 0.26, 0.26), CFrame.new(0.15 - depth / 2, 0, 0), METAL, Enum.Material.Metal)
	local count = 4 + 2 * def.tier
	for i = 1, count do
		add(m, "Fin", Vector3.new(0.022, width, width), CFrame.new(0.15 - depth * (i - 0.5) / count, 0, 0), METAL, Enum.Material.Metal)
	end
	fan(m, CFrame.new(0.13 - depth, 0, 0), width, trim(def))
	badge(add(m, "Cap", Vector3.new(depth, 0.03, width), CFrame.new(0.15 - depth / 2, width / 2, 0), accent(def)), def, Enum.NormalId.Top)
	return body
end

builders.RAM = function(m, def)
	local body = add(m, "Body", Vector3.new(0.16, 0.94, 0.035), CFrame.new(-0.055, 0, 0), PCB)
	for _, y in { -0.25, 0.25 } do
		add(m, "Contacts", Vector3.new(0.04, 0.43, 0.035), CFrame.new(0.045, y, 0), Color3.fromHex("DBAF52"))
	end
	for i = 0, 7 do
		add(m, "Chip", Vector3.new(0.11, 0.085, 0.035), CFrame.new(-0.055, -0.385 + i * 0.11, 0.035), DARK)
	end
	local rail = add(m, "Spreader", Vector3.new(0.035, 0.9, 0.07 + def.tier * 0.01), CFrame.new(-0.14, 0, 0), accent(def), Enum.Material.Metal)
	badge(rail, def)
	local plate = rail:FindFirstChild("Nameplate") :: SurfaceGui
	plate.CanvasSize = Vector2.new(110, 880)
	local label = plate:FindFirstChildOfClass("TextLabel") :: TextLabel
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromOffset(880, 110)
	label.Rotation = 90
	return body
end

builders.GPU = function(m, def)
	local length = (def.lengthMm or 200) / 100
	local thick = if def.tier >= 3 then 0.4 else 0.28
	local body = add(m, "Body", Vector3.new(thick, 0.55, length), CFrame.new(), DARK)
	add(m, "Stripe", Vector3.new(thick + 0.01, 0.06, length * 0.9), CFrame.new(0, 0.2, 0), accent(def), Enum.Material.Neon)
	add(m, "Backplate", Vector3.new(0.035, 0.57, length), CFrame.new(thick / 2, 0, 0), METAL, Enum.Material.Metal)
	badge(add(m, "CardID", Vector3.new(0.025, 0.095, 0.63), CFrame.new(-thick / 2 - 0.015, 0.225, 0), DARK), def)
	local fans = math.clamp(def.tier, 1, 3)
	for i = 1, fans do
		local z = (i - (fans + 1) / 2) * (length / (fans + 0.5))
		fan(m, CFrame.new(-thick / 2 - 0.01, -0.045, z), math.min(0.42, length / (fans + 0.5)), accent(def))
	end
	add(m, "Bracket", Vector3.new(thick + 0.05, 0.7, 0.04), CFrame.new(0, 0.05, length / 2 + 0.02), METAL, Enum.Material.Metal)
	return body
end

builders.Storage = function(m, def)
	local ssd = string.find(def.name, "SSD", 1, true) ~= nil
	local size = if ssd then Vector3.new(0.5, 0.08, 0.7) else Vector3.new(0.6, 0.15, 0.85)
	local body = add(m, "Body", size, CFrame.new(), if ssd then DARK else METAL, Enum.Material.Metal)
	if not ssd then
		add(m, "Spindle", Vector3.new(0.02, 0.29, 0.29), CFrame.new(0, 0.08, 0.2) * CFrame.Angles(0, 0, math.pi / 2), DARK, nil, Enum.PartType.Cylinder)
	end
	for _, x in { -0.12, 0.12 } do
		add(m, "Connector", Vector3.new(0.18, 0.045, 0.035), CFrame.new(x, 0, size.Z / 2), FAN)
	end
	badge(add(m, "Label", Vector3.new(0.4, 0.012, 0.27), CFrame.new(0, size.Y / 2, -0.15), accent(def)), def, Enum.NormalId.Top)
	return body
end

builders.PSU = function(m, def)
	local body = add(m, "Body", Vector3.new(0.9, 0.55, 0.95), CFrame.new(), accent(def), Enum.Material.Metal)
	fan(m, CFrame.new(0, 0.29, 0) * CFrame.Angles(0, 0, -math.pi / 2), 0.72, trim(def))
	for i = -3, 3 do
		add(m, "Grille", Vector3.new(0.76, 0.02, 0.02), CFrame.new(0, 0.355, i * 0.1), DARK, Enum.Material.Metal)
	end
	for i = -2, 2 do
		add(m, "Cable", Vector3.new(0.045, 0.045, 0.32), CFrame.new(-0.24 + i * 0.055, 0.1, -0.58) * CFrame.Angles(0.42, 0, 0), FAN, Enum.Material.Fabric)
	end
	badge(body, def)
	return body
end

local function makeTemplate(def: PartDef): Model
	local model = Instance.new("Model")
	model.Name = def.modelName
	local builder = builders[def.category]
	local body = if builder then builder(model, def) else add(model, "Body", Vector3.new(0.4, 0.4, 0.4), CFrame.new(), accent(def))
	model.PrimaryPart = body
	-- Pivot at the model's origin (not the body's centre: the case body is its back panel).
	body.PivotOffset = body.CFrame:Inverse()
	local mount = Instance.new("Attachment")
	mount.Name = "Mount"
	mount.CFrame = body.PivotOffset
	mount.Parent = body
	model:SetAttribute("PartId", def.id)
	return model
end

function PartVisuals.build(def: PartDef): Model
	local assets = game:GetService("ReplicatedStorage"):WaitForChild("Assets")
	local parts = assets:FindFirstChild("Parts")
	if not parts then
		parts = Instance.new("Folder")
		parts.Name = "Parts"
		parts.Parent = assets
	end
	local template = parts:FindFirstChild(def.modelName)
	if not template then
		template = makeTemplate(def)
		template.Parent = parts
	end
	assert(template:IsA("Model"), "Expected a part model")
	local model = template:Clone()
	model.Name = def.id
	return model
end

-- Temporary client preview, independent of the replicated template cache.
function PartVisuals.preview(def: PartDef): Model
	return makeTemplate(def)
end

function PartVisuals.tieCables(model: Model)
	local body = model.PrimaryPart
	if not body then
		return
	end
	local index = 0
	for _, child in model:GetChildren() do
		if child.Name == "Cable" and child:IsA("BasePart") then
			child.CFrame = body.CFrame * CFrame.new(-0.24 + (index - 2) * 0.035, 0.1, -0.58)
			index += 1
		end
	end
	if index > 0 then
		add(model, "CableTie", Vector3.new(0.21, 0.065, 0.045), body.CFrame * CFrame.new(-0.24, 0.1, -0.62), Color3.fromHex("FFAE42"))
	end
end

-- Shows or hides a case model's glass side panel.
function PartVisuals.setPanelClosed(caseModel: Model, closed: boolean)
	local panel = caseModel:FindFirstChild("SidePanel")
	if panel and panel:IsA("BasePart") then
		panel.Transparency = if closed then PartVisuals.GlassTransparency else 1
	end
end

return PartVisuals
