--!strict
-- VIP Seller: a gold name over the player's head and on their plot's sign.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)

local GamePassService = require(script.Parent.GamePassService)
local PlotService = require(script.Parent.PlotService)

local VipTagService = {}

local KEY = "VipSeller"
local TAG = "VipTag"

local function tag(player: Player, character: Model)
	local head = character:WaitForChild("Head", 10)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not head or not humanoid or head:FindFirstChild(TAG) or not GamePassService.has(player, KEY) then
		return
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- ours replaces the white name
	local gui = Instance.new("BillboardGui")
	gui.Name = TAG
	gui.Size = UDim2.fromScale(6, 1.1)
	gui.StudsOffset = Vector3.new(0, 2.4, 0)
	gui.MaxDistance = 80
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Theme.Fonts.Heavy
	label.TextScaled = true
	label.TextColor3 = Theme.Colors.Star
	label.TextStrokeColor3 = Theme.Colors.Ink
	label.TextStrokeTransparency = 0.2
	label.Text = "★ " .. player.DisplayName
	label.Parent = gui
	gui.Parent = head
end

local function untag(character: Model)
	local head = character:FindFirstChild("Head")
	local gui = head and head:FindFirstChild(TAG)
	if gui then
		gui:Destroy()
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		end
	end
end

local function refresh(player: Player)
	local vip = GamePassService.has(player, KEY)
	PlotService.setOwnerColor(player, if vip then Theme.Colors.Star else nil)
	local character = player.Character
	if character then
		if vip then
			tag(player, character)
		else
			untag(character)
		end
	end
end

function VipTagService.init()
	GamePassService.Changed:Connect(function(player: Player, key: string)
		if key == KEY then
			refresh(player)
		end
	end)
	PlotService.PlotClaimed:Connect(refresh)
end

function VipTagService.start()
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			tag(player, character)
		end)
		if player.Character then
			tag(player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
end

return VipTagService
