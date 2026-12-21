--!strict
-- The in-game computer (GDD 5.2, 8: screens 11–19).

return table.freeze({
	-- Server: how close (studs) the player must stand to their desk to use the
	-- PC (buying etc.). A little more than the prompt range, for lag.
	MaxUseDistance = 14,
	-- Client: the PC closes if the player ends up further than this from the desk.
	AutoCloseDistance = 16,

	CameraTweenSeconds = 0.7,
	DesktopFadeSeconds = 0.35,
	BootLineSeconds = 0.12, -- first boot each session, per BIOS line
	BootHoldSeconds = 0.4,

	ClockRefreshSeconds = 15,
	MarketTickSeconds = 1, -- refresh "posted 3m ago" and the refresh countdown

	-- Bank app
	BankLedgerRows = 50, -- transactions sent to the Bank app
	BankGraphPoints = 24, -- bars in the balance graph
})
