--!strict
-- Feedback data (M12 phase 3): every assembly step has its sound, sound cuts
-- and particle bursts are valid.

local Shared = game:GetService("ReplicatedStorage").Shared
local Assembly = require(Shared.Assembly)
local Catalog = require(Shared.PartCatalog)
local Compatibility = require(Shared.Compatibility)
local Config = require(Shared.Config)
local SoundConfig = require(Shared.SoundConfig)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.Context)
	local expect = t.expect

	t.test("every assembly step plays a sound that exists", function()
		local view = Compatibility.emptyBuild()
		view.gpu = Catalog.byCategory("GPU")[1]
		view.psu = Catalog.byCategory("PSU")[1]
		for _, key in { "Case", "Motherboard", "CPU", "Cooler", "RAM", "GPU", "Storage", "PSU", "Panel", "Cables" } do
			for _, reverse in { false, true } do
				for _, label in Assembly.steps(key, reverse, view, nil) do
					expect.truthy(SoundConfig.Build[Assembly.sound(label)])
				end
			end
		end
	end)

	t.test("steps sound like what they do", function()
		local wanted = {
			["Lock lever"] = "Lever",
			["Tighten screws"] = "Screw",
			["Undo thumbscrews"] = "Screw",
			["Unscrew bracket"] = "Screw",
			["Apply thermal paste"] = "Paste",
			["Release clips and lift RAM"] = "Clip",
			["Take off slot cover"] = "Clip",
			["Unplug 24-pin"] = "Plug",
			["Connect SATA data"] = "Plug",
			["Tie bundle"] = "Plug",
			["Slide panel on"] = "Panel",
			["Place case"] = "Handle",
			["Seat graphics card"] = "Handle",
		}
		for label, sound in wanted do
			expect.equal(Assembly.sound(label), sound)
		end
	end)

	t.test("sound cuts and bursts are valid", function()
		for _, defs in SoundConfig :: { [string]: { [string]: SoundConfig.SoundDef } } do
			for _, def in defs do
				if def.region then
					expect.truthy(def.region.Min >= 0 and def.region.Max > def.region.Min)
				end
			end
		end
		for _, burst in Config.Effects.Bursts do
			expect.truthy(#burst.Colors > 0)
			expect.truthy(burst.Count > 0 and burst.Count <= 40) -- phones draw these too
			expect.truthy(burst.SpeedMax >= burst.SpeedMin)
			expect.truthy(burst.LifeMax >= burst.LifeMin and burst.LifeMax <= 2)
		end
	end)
end
