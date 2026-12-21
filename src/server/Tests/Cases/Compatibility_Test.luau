--!strict
-- Tests for Shared.Compatibility against GDD 5.4: install order, socket, cooler,
-- RAM type and slots, GPU length, SATA ports, form factor, PSU wattage with
-- 1.2 headroom, panel, and removal order. Reasons must name the mismatch.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Compatibility = require(ReplicatedStorage.Shared.Compatibility)
local PartCatalog = require(ReplicatedStorage.Shared.PartCatalog)
local TestParts = require(script.Parent.Parent.TestParts)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

type BuildView = Compatibility.BuildView

return function(t: RunUnitTest.Context)
	local expect = t.expect
	local P = TestParts

	-- A build with case, AX1/DDR2 ATX board (2 RAM slots, 1 SATA port), a stock-
	-- cooled CPU, one RAM stick: ready for GPU, storage and PSU.
	local function readyForStorage(): BuildView
		local view = Compatibility.emptyBuild()
		view.case = P.case("ATX", 240)
		view.motherboard = P.board("SKT-AX1", "DDR2", 2, 1, "ATX", 20)
		view.cpu = P.cpu("SKT-AX1", true, 65)
		table.insert(view.ram, P.ram("DDR2", 5))
		return view
	end

	-- Every part except the case needs a case on the bench first.
	t.test("nothing installs before a case", function()
		local ok, reason = Compatibility.canInstall(Compatibility.emptyBuild(), P.board("SKT-AX1", "DDR2", 2, 2, "ATX"))
		expect.falsy(ok)
		expect.contains(reason, "case")
	end)

	-- One case per bench.
	t.test("a second case is refused", function()
		local view = Compatibility.emptyBuild()
		expect.truthy((Compatibility.canInstall(view, P.case("ATX", 240))))
		view.case = P.case("ATX", 240)
		expect.falsy((Compatibility.canInstall(view, P.case("mATX", 200))))
	end)

	-- ATX case takes ATX/mATX/ITX; mATX case takes mATX/ITX; ITX case takes ITX.
	t.test("board size must fit the case", function()
		local function fits(caseSize: any, boardSize: any): boolean
			local view = Compatibility.emptyBuild()
			view.case = P.case(caseSize, 240)
			return (Compatibility.canInstall(view, P.board("SKT-AX1", "DDR2", 2, 2, boardSize)))
		end
		expect.truthy(fits("ATX", "ATX"))
		expect.truthy(fits("ATX", "mATX"))
		expect.truthy(fits("ATX", "ITX"))
		expect.falsy(fits("mATX", "ATX"))
		expect.truthy(fits("mATX", "ITX"))
		expect.falsy(fits("ITX", "mATX"))
		expect.truthy(fits("ITX", "ITX"))
	end)

	-- The reason for a board that's too big names both sizes.
	t.test("form factor reason names the sizes", function()
		local view = Compatibility.emptyBuild()
		view.case = P.case("mATX", 240)
		local _, reason = Compatibility.canInstall(view, P.board("SKT-AX1", "DDR2", 2, 2, "ATX"))
		expect.contains(reason, "ATX")
		expect.contains(reason, "mATX")
	end)

	-- GDD example: "This CPU uses SKT-BR2. Your board takes SKT-AX1."
	t.test("CPU socket must match the board", function()
		local view = Compatibility.emptyBuild()
		view.case = P.case("ATX", 240)
		view.motherboard = P.board("SKT-AX1", "DDR2", 2, 2, "ATX")
		local ok, reason = Compatibility.canInstall(view, P.cpu("SKT-BR2", true))
		expect.falsy(ok)
		expect.equal(reason, "This CPU uses SKT-BR2. Your board takes SKT-AX1.")
		expect.truthy((Compatibility.canInstall(view, P.cpu("SKT-AX1", true))))
	end)

	-- Install order: CPU needs a board.
	t.test("CPU needs a motherboard first", function()
		local view = Compatibility.emptyBuild()
		view.case = P.case("ATX", 240)
		local ok, reason = Compatibility.canInstall(view, P.cpu("SKT-AX1", true))
		expect.falsy(ok)
		expect.contains(reason, "motherboard")
	end)

	-- A cooler must list the CPU's socket; the reason names the socket.
	t.test("cooler must support the CPU socket", function()
		local view = Compatibility.emptyBuild()
		view.case = P.case("ATX", 240)
		view.motherboard = P.board("SKT-BR2", "DDR3", 2, 2, "ATX")
		view.cpu = P.cpu("SKT-BR2", false)
		local ok, reason = Compatibility.canInstall(view, P.cooler({ "SKT-AX1" }))
		expect.falsy(ok)
		expect.contains(reason, "SKT-BR2")
		expect.truthy((Compatibility.canInstall(view, P.cooler({ "SKT-AX1", "SKT-BR2" }))))
	end)

	-- A CPU with a stock cooler already counts as cooled.
	t.test("stock-cooled CPU needs no separate cooler", function()
		local view = Compatibility.emptyBuild()
		view.case = P.case("ATX", 240)
		view.motherboard = P.board("SKT-AX1", "DDR2", 2, 2, "ATX")
		view.cpu = P.cpu("SKT-AX1", true)
		expect.truthy(Compatibility.coolingSatisfied(view))
		expect.truthy((Compatibility.canInstall(view, P.ram("DDR2"))))
	end)

	-- Install order: RAM waits for cooling when the CPU has no stock cooler.
	t.test("RAM waits for a cooler on a bare CPU", function()
		local view = Compatibility.emptyBuild()
		view.case = P.case("ATX", 240)
		view.motherboard = P.board("SKT-AX1", "DDR2", 2, 2, "ATX")
		view.cpu = P.cpu("SKT-AX1", false)
		local ok, reason = Compatibility.canInstall(view, P.ram("DDR2"))
		expect.falsy(ok)
		expect.contains(reason, "cooler")
	end)

	-- RAM type must equal the board's; the reason names both types.
	t.test("RAM type must match the board", function()
		local view = readyForStorage()
		local ok, reason = Compatibility.canInstall(view, P.ram("DDR3"))
		expect.falsy(ok)
		expect.contains(reason, "DDR3")
		expect.contains(reason, "DDR2")
	end)

	-- No more sticks than slots (GDD: "Board has 2 slots and 2 are full.").
	t.test("RAM is refused when every slot is full", function()
		local view = readyForStorage()
		expect.truthy((Compatibility.canInstall(view, P.ram("DDR2"))))
		table.insert(view.ram, P.ram("DDR2"))
		local ok, reason = Compatibility.canInstall(view, P.ram("DDR2"))
		expect.falsy(ok)
		expect.contains(reason, "2")
		expect.contains(reason, "full")
	end)

	-- Install order: GPU and storage wait for RAM.
	t.test("GPU and storage need RAM first", function()
		local view = readyForStorage()
		table.clear(view.ram)
		expect.falsy((Compatibility.canInstall(view, P.gpu(200))))
		expect.falsy((Compatibility.canInstall(view, P.storage())))
	end)

	-- GDD example: "Card is 280 mm; this case takes 240 mm."
	t.test("GPU must fit the case length", function()
		local view = readyForStorage()
		local ok, reason = Compatibility.canInstall(view, P.gpu(280))
		expect.falsy(ok)
		expect.equal(reason, "Card is 280 mm; this case takes 240 mm.")
		expect.truthy((Compatibility.canInstall(view, P.gpu(240))))
	end)

	-- With built-in graphics the GPU is optional: storage can go in without it.
	t.test("storage does not need a GPU with built-in graphics", function()
		expect.truthy((Compatibility.canInstall(readyForStorage(), P.storage())))
	end)

	-- Without built-in graphics the PC needs a card, also to close the panel.
	t.test("a CPU without graphics needs a card", function()
		local view = readyForStorage()
		view.cpu = P.cpu("SKT-AX1", true, 65, 10, false)
		local ok, reason = Compatibility.canInstall(view, P.storage())
		expect.falsy(ok)
		expect.contains(reason, "graphics card")
		view.gpu = P.gpu(200)
		expect.truthy((Compatibility.canInstall(view, P.storage())))
		table.insert(view.storage, P.storage())
		view.psu = P.psu(400)
		expect.truthy((Compatibility.canClosePanel(view)))
		view.gpu = nil
		expect.falsy((Compatibility.canClosePanel(view)))
	end)

	-- Each drive takes a SATA port.
	t.test("storage is refused when SATA ports are full", function()
		local view = readyForStorage() -- board has 1 SATA port
		table.insert(view.storage, P.storage())
		local ok, reason = Compatibility.canInstall(view, P.storage())
		expect.falsy(ok)
		expect.contains(reason, "SATA")
	end)

	-- Install order: PSU waits for storage.
	t.test("PSU needs storage first", function()
		local ok, reason = Compatibility.canInstall(readyForStorage(), P.psu(500))
		expect.falsy(ok)
		expect.contains(reason, "storage")
	end)

	-- Required watts = total draw × 1.2, rounded up.
	t.test("required watts include 20 percent headroom", function()
		local view = readyForStorage() -- 20 + 65 + 5 = 90 W
		table.insert(view.storage, P.storage(11)) -- 101 W
		expect.equal(Compatibility.requiredWatts(view), 122) -- 121.2 rounded up
	end)

	-- GDD example: "Needs 412 W; this PSU gives 350 W." Exactly enough is fine.
	t.test("PSU must cover the draw with headroom", function()
		local view = readyForStorage() -- 90 W
		table.insert(view.storage, P.storage(10)) -- 100 W -> needs 120 W
		local ok, reason = Compatibility.canInstall(view, P.psu(119))
		expect.falsy(ok)
		expect.equal(reason, "Needs 120 W; this PSU gives 119 W.")
		expect.truthy((Compatibility.canInstall(view, P.psu(120))))
	end)

	-- Adding a hungry GPU after the PSU is re-checked against the PSU.
	t.test("a GPU that overloads the installed PSU is refused", function()
		local view = readyForStorage()
		table.insert(view.storage, P.storage(10)) -- 100 W
		view.psu = P.psu(150)
		local ok, reason = Compatibility.canInstall(view, P.gpu(200, 100)) -- 200 W x 1.2 = 240
		expect.falsy(ok)
		expect.contains(reason, "240")
		expect.contains(reason, "150")
	end)

	-- The panel closes only on a complete, powered build; then the build is sealed.
	t.test("panel closes only when the build is complete", function()
		local view = readyForStorage()
		expect.falsy((Compatibility.canClosePanel(view)))
		table.insert(view.storage, P.storage(5))
		expect.falsy((Compatibility.canClosePanel(view)))
		view.psu = P.psu(300)
		expect.truthy((Compatibility.canClosePanel(view)))
		view.panelClosed = true
		local ok, reason = Compatibility.canInstall(view, P.gpu(200))
		expect.falsy(ok)
		expect.contains(reason, "panel")
		expect.falsy((Compatibility.canRemove(view, "RAM")))
	end)

	-- Parts on the board come off before the board; a separate cooler before the CPU.
	t.test("removal follows the build in reverse", function()
		local view = Compatibility.emptyBuild()
		view.case = P.case("ATX", 240)
		view.motherboard = P.board("SKT-BR2", "DDR3", 2, 2, "ATX")
		view.cpu = P.cpu("SKT-BR2", false)
		view.cooler = P.cooler({ "SKT-BR2" })
		expect.falsy((Compatibility.canRemove(view, "Motherboard")))
		expect.falsy((Compatibility.canRemove(view, "CPU")))
		expect.falsy((Compatibility.canRemove(view, "Case")))
		expect.truthy((Compatibility.canRemove(view, "Cooler")))
		view.cooler = nil
		expect.truthy((Compatibility.canRemove(view, "CPU")))
		view.cpu = nil
		expect.truthy((Compatibility.canRemove(view, "Motherboard")))
	end)

	-- Removing something that isn't there fails with a reason.
	t.test("removing a missing part is refused", function()
		local ok, reason = Compatibility.canRemove(Compatibility.emptyBuild(), "GPU")
		expect.falsy(ok)
		expect.truthy(reason ~= nil)
	end)

	-- Integration with real data: the cheapest starter parts make a working PC.
	t.test("the catalog's starter parts build a complete PC", function()
		local ids = {
			"case_towerworks_beige",
			"mb_ostrava_harbor2",
			"cpu_quorin_duet_d210",
			"ram_dynamo_2g_ddr2",
			"sto_stackr_hdd_80",
			"psu_voltic_300",
		}
		local view = Compatibility.emptyBuild()
		for _, id in ids do
			local def = PartCatalog.get(id)
			expect.truthy(def)
			local ok, reason = Compatibility.canInstall(view, def :: any)
			if not ok then
				error(`{id} refused: {reason}`)
			end
			local d = def :: any
			if d.category == "Case" then
				view.case = d
			elseif d.category == "Motherboard" then
				view.motherboard = d
			elseif d.category == "CPU" then
				view.cpu = d
			elseif d.category == "RAM" then
				table.insert(view.ram, d)
			elseif d.category == "Storage" then
				table.insert(view.storage, d)
			elseif d.category == "PSU" then
				view.psu = d
			end
		end
		expect.truthy((Compatibility.canClosePanel(view)))
	end)
end
