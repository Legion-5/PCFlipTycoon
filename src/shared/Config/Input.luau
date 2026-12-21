--!strict
-- Input Action System layout. The client builds these InputContexts and
-- InputActions at runtime from this table (one binding per device).
-- Keys reserved by Roblox (Esc, F9, F11, F12, Tab, /, `) must not be used.
-- LeftShift is free because StarterPlayer.EnableMouseLockOption is off
-- (Shift Lock disabled in the place).

export type BindingDef = {
	Keyboard: Enum.KeyCode?,
	Gamepad: Enum.KeyCode?,
	-- true = a feature binds its own on-screen button at runtime
	-- (InputController.bindUiButton).
	Touch: boolean?,
}

export type ContextDef = {
	Priority: number,
	Sink: boolean,
	EnabledByDefault: boolean,
	Actions: { [string]: BindingDef },
}

local Contexts: { [string]: ContextDef } = {
	-- Active while any full-screen menu (settings, later the in-game PC) is open.
	Menu = {
		Priority = 2000,
		Sink = true,
		EnabledByDefault = false,
		Actions = {
			Back = { Keyboard = Enum.KeyCode.Backspace, Gamepad = Enum.KeyCode.ButtonB },
		},
	},
	-- Character actions during normal play. No Sink, so Roblox's default
	-- controls keep working alongside it.
	Gameplay = {
		Priority = 1000,
		Sink = false,
		EnabledByDefault = true,
		Actions = {
			-- Hold to sprint (keyboard).
			SprintHold = { Keyboard = Enum.KeyCode.LeftShift },
			-- Toggle sprint: click the left stick, or tap the on-screen button.
			SprintToggle = { Gamepad = Enum.KeyCode.ButtonL3, Touch = true },
		},
	},
}

return table.freeze({
	Contexts = Contexts,
})
