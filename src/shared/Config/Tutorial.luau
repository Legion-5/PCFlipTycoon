--!strict
-- The first PC, step by step (GDD 5.10). Steps are saved as a number:
-- 1..#Steps while it runs, Done once finished or skipped.

return table.freeze({
	Steps = table.freeze({ "UsePc", "Buy", "Unpack", "Install", "Test", "List", "Sell" }),
	Done = 99,

	-- The junk PC every new player starts with: it always works, and its loose
	-- RAM is in the box. LoosePart must fit the board in Parts.
	Parts = table.freeze({
		"case_towerworks_beige",
		"mb_ostrava_harbor2",
		"cpu_quorin_duet_d210",
		"sto_stackr_hdd_80",
		"psu_voltic_300",
	}),
	LoosePart = "ram_dynamo_2g_ddr2",
	Condition = "Fair",
	Price = 45,
	SellerName = "Neighbour_Nell",
	SellerRating = 5,
	Blurb = "Works fine, but the RAM came loose. It's in the box.",

	DeliverySeconds = 8,
	FirstOfferSeconds = 8, -- after listing the first PC
	Buyer = "Fair", -- only this kind of buyer writes until the first sale

	-- Intro camera on the very first join
	IntroSeconds = 3,
	IntroOffset = Vector3.new(-14, 26, -44), -- from the bedroom, looking in
	IntroLookOffset = Vector3.new(0, 2, 2),

	RefreshSeconds = 0.2, -- how often the pointer checks what to do next
	SkipConfirmSeconds = 3,
})
