--!strict
-- Gives each player one plot (Workspace.Plots.Plot1..PlotN, built in Studio),
-- spawns them on it, and answers "does this player own this thing?" for every
-- other service. A plot model carries:
--   attribute PlotIndex (number, set in Studio)
--   attribute OwnerUserId (number, 0 = free; set here at runtime)
--   SpawnPoint (BasePart)     where the owner spawns
--   a TextLabel named "Owner"  on the plot sign
-- At server start every plot also gets a clone of the bedroom template
-- (ReplicatedStorage.Assets.Templates.Bedroom), so empty plots look lived-in
-- and the owner's room is ready the moment they join.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Signal = require(Shared.Util.Signal)

local PlotService = {}

-- (player, plot) after a plot is claimed / before it is released
PlotService.PlotClaimed = Signal.new() :: Signal.Signal<Player, Model>
PlotService.PlotReleasing = Signal.new() :: Signal.Signal<Player, Model>

local plots: { Model } = {}
local owned: { [Player]: Model } = {}

local function signLabel(plot: Model): TextLabel?
	local label = plot:FindFirstChild("Owner", true)
	return if label and label:IsA("TextLabel") then label else nil
end

local signColor: Color3? = nil -- the template's own colour

local function setSign(plot: Model, text: string)
	local label = signLabel(plot)
	if label then
		signColor = signColor or label.TextColor3
		label.Text = text
		label.TextColor3 = signColor :: Color3
	end
end

local function spawnCFrame(plot: Model): CFrame?
	local point = plot:FindFirstChild("SpawnPoint")
	if point and point:IsA("BasePart") then
		-- Facing the house, not the street.
		local position = point.Position + Vector3.new(0, Config.Plots.SpawnHeightOffset, 0)
		local home = plot:GetPivot().Position
		return CFrame.lookAt(position, Vector3.new(home.X, position.Y, home.Z))
	end
	return nil
end

local function moveToPlot(player: Player, character: Model)
	local plot = owned[player]
	if not plot then
		return
	end
	local target = spawnCFrame(plot)
	if not target then
		return
	end
	-- Defer one step so the default spawn placement has finished first.
	task.defer(function()
		if character.Parent and owned[player] == plot then
			character:PivotTo(target)
		end
	end)
end

local function claim(player: Player)
	for _, plot in plots do
		if plot:GetAttribute("OwnerUserId") == 0 then
			plot:SetAttribute("OwnerUserId", player.UserId)
			owned[player] = plot
			player:SetAttribute("PlotIndex", plot:GetAttribute("PlotIndex"))
			setSign(plot, player.DisplayName)
			PlotService.PlotClaimed:Fire(player, plot)
			return
		end
	end
	warn(`[PlotService] no free plot for {player.Name}; they will use the default spawn`)
end

local function release(player: Player)
	local plot = owned[player]
	if not plot then
		return
	end
	PlotService.PlotReleasing:Fire(player, plot)
	owned[player] = nil
	plot:SetAttribute("OwnerUserId", 0)
	setSign(plot, Config.Plots.FreeOwnerText)
end

local function onPlayerAdded(player: Player)
	claim(player)
	player.CharacterAdded:Connect(function(character: Model)
		moveToPlot(player, character)
	end)
	if player.Character then
		moveToPlot(player, player.Character)
	end
end

-- Clones the bedroom template onto a plot (once).
local function furnish(plot: Model)
	if plot:FindFirstChild(Config.Plots.BedroomName) then
		return
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local templates = assets and assets:FindFirstChild("Templates")
	local template = templates and templates:FindFirstChild(Config.Plots.BedroomTemplate)
	if not template or not template:IsA("Model") then
		warn(`[PlotService] bedroom template Assets.Templates.{Config.Plots.BedroomTemplate} is missing`)
		return
	end
	local bedroom = template:Clone()
	bedroom.Name = Config.Plots.BedroomName
	bedroom:PivotTo(plot:GetPivot())
	bedroom.Parent = plot
end

-- Colours the owner's name on their sign (VIP Seller); nil is the normal colour.
function PlotService.setOwnerColor(player: Player, color: Color3?)
	local plot = owned[player]
	local label = plot and signLabel(plot)
	if label and signColor then
		label.TextColor3 = color or signColor
	end
end

function PlotService.init()
	local folder = Workspace:FindFirstChild(Config.Plots.FolderName)
	if not folder then
		warn(`[PlotService] Workspace.{Config.Plots.FolderName} is missing; plots are disabled`)
		return
	end
	for _, child in folder:GetChildren() do
		if child:IsA("Model") and type(child:GetAttribute("PlotIndex")) == "number" then
			table.insert(plots, child)
		end
	end
	table.sort(plots, function(a: Model, b: Model): boolean
		return (a:GetAttribute("PlotIndex") :: number) < (b:GetAttribute("PlotIndex") :: number)
	end)
	while #plots > Config.Plots.MaxPlots do
		table.remove(plots)
	end
	for _, plot in plots do
		plot:SetAttribute("OwnerUserId", 0)
		setSign(plot, Config.Plots.FreeOwnerText)
		furnish(plot)
	end
end

function PlotService.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

function PlotService.getPlot(player: Player): Model?
	return owned[player]
end

-- The player's bedroom model, if they have a plot.
function PlotService.getBedroom(player: Player): Model?
	local plot = owned[player]
	local bedroom = plot and plot:FindFirstChild(Config.Plots.BedroomName)
	return if bedroom and bedroom:IsA("Model") then bedroom else nil
end

-- The part the "Use PC" prompt sits on, in the player's own bedroom. Used for
-- "is the player at their PC?" distance checks.
function PlotService.getPcAnchor(player: Player): BasePart?
	local bedroom = PlotService.getBedroom(player)
	local desk = bedroom and bedroom:FindFirstChild("Desk")
	local anchor = desk and desk:FindFirstChild("PromptAnchor")
	return if anchor and anchor:IsA("BasePart") then anchor else nil
end

-- Is the player standing at their own PC? Buying and selling need this.
function PlotService.isAtPc(player: Player): boolean
	local anchor = PlotService.getPcAnchor(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not anchor or not root or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - anchor.Position).Magnitude <= Config.PC.MaxUseDistance
end

-- The plot an instance belongs to, if any.
function PlotService.plotOf(instance: Instance): Model?
	for _, plot in plots do
		if instance == plot or instance:IsDescendantOf(plot) then
			return plot
		end
	end
	return nil
end

-- True when `instance` is on the player's own plot. Use this before letting a
-- player change anything in the world.
function PlotService.isOwner(player: Player, instance: Instance): boolean
	local plot = owned[player]
	return plot ~= nil and (instance == plot or instance:IsDescendantOf(plot))
end

return PlotService
