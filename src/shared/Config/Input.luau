--!strict
-- Input Action System layout. The client builds these InputContexts and
-- InputActions at runtime from this table (one binding per device).
-- Keys reserved by Roblox (Esc, F9, F11, F12, Tab, /, `) must not be used.

export type BindingDef = {
	Keyboard: Enum.KeyCode?,
	Gamepad: Enum.KeyCode?,
	-- Touch uses on-screen buttons that each feature creates; no key here.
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
}

return table.freeze({
	Contexts = Contexts,
})
