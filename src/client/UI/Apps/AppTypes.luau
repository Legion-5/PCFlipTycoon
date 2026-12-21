--!strict
-- What a desktop app gets from the desktop, and what it gives back.
-- Each app module returns an AppDef.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared").Types)

export type AppContext = {
	content: Frame, -- the window's client area; the app fills it
	setTitle: (title: string) -> (),
	close: () -> (),
	-- A modal question inside the window. onAnswer(true) for the OK button.
	confirm: (title: string, body: string, okText: string, onAnswer: (boolean) -> ()) -> (),
	toast: (text: string, kind: Types.ToastKind?) -> (),
	playSound: (category: string, name: string) -> (),
	-- Registers a pop-up (inside the app) with the Back action; call the result when it closes.
	pushBack: (close: () -> ()) -> () -> (),
}

export type App = {
	-- Called when the window has its final size (and when that size changes).
	onResize: ((size: Vector2) -> ())?,
	-- Called once when the window closes; clean up connections here.
	destroy: () -> (),
	-- What gamepad selection should start on.
	firstSelection: (() -> GuiObject?)?,
}

export type AppDef = {
	id: string,
	title: string, -- window title
	iconLabel: string, -- text under the desktop icon
	iconCode: string, -- short text inside the placeholder icon tile
	size: Vector2, -- preferred window size (design units); shrinks to fit small screens
	create: (ctx: AppContext) -> App,
}

return {}
