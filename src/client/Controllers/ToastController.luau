--!strict
-- Toast notifications, queued: at most Config.UI.ToastMaxVisible on screen;
-- the rest wait their turn. Server code sends them with NetServer.toast().

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Types = require(Shared.Types)
local Net = require(Shared.Net)
local TweenUtil = require(Shared.Util.TweenUtil)

local Components = require(script.Parent.Parent.UI.Components)
local UIController = require(script.Parent.UIController)
local SoundController = require(script.Parent.SoundController)

local ToastController = {}

type QueuedToast = { text: string, kind: Types.ToastKind }

local KIND_COLORS: { [Types.ToastKind]: Color3 } = {
	Info = Theme.Colors.Info,
	Success = Theme.Colors.Success,
	Warning = Theme.Colors.Warning,
	Error = Theme.Colors.Danger,
	Money = Theme.Colors.Accent,
}

local KIND_SOUNDS: { [Types.ToastKind]: string } = {
	Info = "Toast",
	Success = "Success",
	Warning = "Toast",
	Error = "Error",
	Money = "Toast",
}

local container: Frame
local queue: { QueuedToast } = {}
local visible = 0
local order = 0

local showNext: () -> ()

local function present(toast: QueuedToast)
	visible += 1
	order += 1

	local holder: Frame = Components.make("Frame", {
		Name = "Toast",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 60),
		LayoutOrder = order,
		Parent = container,
	})
	local canvas: CanvasGroup = Components.make("CanvasGroup", {
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, 24),
		BackgroundColor3 = Theme.Colors.Ink,
		GroupTransparency = 1,
		Parent = holder,
	}, { Components.corner(Theme.Radius.Medium), Components.stroke() })
	Components.make("Frame", {
		Name = "Accent",
		BackgroundColor3 = KIND_COLORS[toast.kind],
		BorderSizePixel = 0,
		Size = UDim2.new(0, 6, 1, 0),
		Parent = canvas,
	})
	local text = Components.label({
		text = toast.text,
		size = UDim2.new(1, -36, 1, 0),
		position = UDim2.fromOffset(22, 0),
		font = Theme.Fonts.Medium,
		textSize = Theme.TextSize.Body,
	})
	text.TextWrapped = true
	text.TextTruncate = Enum.TextTruncate.None
	text.Parent = canvas

	SoundController.playUi(KIND_SOUNDS[toast.kind])
	TweenUtil.play(canvas, Theme.Motion.Normal, { GroupTransparency = 0, Position = UDim2.new() })

	task.delay(Config.UI.ToastSeconds, function()
		local out = TweenUtil.play(canvas, Theme.Motion.Normal, { GroupTransparency = 1, Position = UDim2.fromOffset(0, -12) })
		out.Completed:Once(function()
			holder:Destroy()
			visible -= 1
			showNext()
		end)
	end)
end

showNext = function()
	while visible < Config.UI.ToastMaxVisible and #queue > 0 do
		present(table.remove(queue, 1) :: QueuedToast)
	end
end

local VALID_KINDS: { [string]: boolean } = { Info = true, Success = true, Warning = true, Error = true, Money = true }

function ToastController.show(text: string, kind: Types.ToastKind?)
	local trimmed = string.sub(text, 1, Config.UI.ToastMaxLength)
	local entry: QueuedToast = { text = trimmed, kind = kind or "Info" }
	table.insert(queue, entry)
	showNext()
end

-- Lifts the toasts above something at the bottom centre (the tutorial hint).
-- Pixels; 0 puts them back.
local BASE_BOTTOM = 24
local bottomInset = 0
function ToastController.setBottomInset(pixels: number)
	if math.abs(pixels - bottomInset) < 0.5 or not container then
		return
	end
	bottomInset = pixels
	container.Position = UDim2.new(0.5, 0, 1, -(BASE_BOTTOM + pixels))
end

function ToastController.init()
	container = Components.make("Frame", {
		Name = "Toasts",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(520, 220),
		Position = UDim2.new(0.5, 0, 1, -BASE_BOTTOM),
		AnchorPoint = Vector2.new(0.5, 1),
		Parent = UIController.getHud(),
	}, { Components.list(Enum.FillDirection.Vertical, Theme.Spacing.S, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom) })
	UIController.scaled(container)

	Net.event("Toast").OnClientEvent:Connect(function(text: unknown, kind: unknown)
		if type(text) ~= "string" then
			return
		end
		local safeKind: Types.ToastKind = if type(kind) == "string" and VALID_KINDS[kind] then kind :: Types.ToastKind else "Info"
		ToastController.show(text, safeKind)
	end)
end

return ToastController
