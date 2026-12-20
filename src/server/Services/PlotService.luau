--!strict
-- Gives each player one plot (Workspace.Plots.Plot1..PlotN, built in Studio),
-- spawns them on it, and answers "does this player own this thing?" for every
-- other service. A plot model carries:
--   attribute PlotIndex (number, set in Studio)
--   attribute OwnerUserId (number, 0 = free; set here at runtime)
--   SpawnPoint (BasePart)     where the owner spawns
--   a TextLabel named "Owner"  on the plot sign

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

local function setSign(plot: Model, text: string)
	local label = plot:FindFirstChild("Owner", true)
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
end

local function spawnCFrame(plot: Model): CFrame?
	local point = plot:FindFirstChild("SpawnPoint")
	if point and point:IsA("BasePart") then
		return point.CFrame + Vector3.new(0, Config.Plots.SpawnHeightOffset, 0)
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
