--!strict
-- Ordered pairs keep removal in lockstep with installation.
local Types = require(script.Parent.Types)
local Compatibility = require(script.Parent.Compatibility)
local Build = require(script.Parent.Config.Build)

type Pair = { string }
local recipes: { [string]: { Pair } } = {
	Case = { { "Place case", "Lift case" } },
	Motherboard = {
		{ "Align standoffs", "Lift board" },
		{ "Tighten screws", "Undo screws" },
	},
	CPU = {
		{ "Raise lever", "Lower lever" },
		{ "Align pin 1 and seat CPU", "Lift CPU" },
		{ "Lock lever", "Release lever" },
	},
	Cooler = {
		{ "Apply thermal paste", "Wipe off paste" },
		{ "Seat cooler", "Lift cooler" },
		{ "Tighten screws", "Undo screws" },
		{ "Plug in fan", "Unplug fan" },
	},
	RAM = {
		{ "Open clips", "Close clips" },
		{ "Press RAM into place", "Release clips and lift RAM" },
	},
	GPU = {
		{ "Take off slot cover", "Replace slot cover" },
		{ "Seat graphics card", "Lift graphics card" },
		{ "Secure bracket", "Unscrew bracket" },
	},
	Storage = {
		{ "Slide in drive", "Slide out drive" },
		{ "Tighten screws", "Undo screws" },
		{ "Connect SATA data", "Unplug SATA data" },
		{ "Attach power lead", "Unplug power lead" },
	},
	PSU = {
		{ "Mount power supply", "Lift power supply" },
		{ "Connect 24-pin", "Unplug 24-pin" },
		{ "Connect CPU 8-pin", "Unplug CPU 8-pin" },
	},
	Panel = {
		{ "Slide panel on", "Slide panel off" },
		{ "Tighten thumbscrews", "Undo thumbscrews" },
	},
	Cables = {
		{ "Route cables", "Unroute cables" },
		{ "Tie bundle", "Release ties" },
	},
}

local Assembly = {}

function Assembly.steps(key: string, reverse: boolean, view: Compatibility.BuildView, def: Types.PartDef?): { string }
	local pairs = table.clone(recipes[key])
	if key == "CPU" and def and def.includesCooler then
		for _, pair in recipes.Cooler do
			table.insert(pairs, pair)
		end
	end
	-- Whichever endpoint goes in last (or comes out first) handles GPU power.
	if (key == "PSU" and view.gpu) or (key == "GPU" and view.psu) then
		table.insert(pairs, { "Connect GPU power", "Unplug GPU power" })
	end
	local labels: { string } = {}
	for i = 1, #pairs do
		labels[i] = if reverse then pairs[#pairs + 1 - i][2] else pairs[i][1]
	end
	return labels
end

-- The SoundConfig.Build key for a finished step.
function Assembly.sound(label: string): string
	local lower = string.lower(label)
	for _, row in Build.StepSounds do
		if string.find(lower, row.Match, 1, true) then
			return row.Sound
		end
	end
	return Build.DefaultStepSound
end

return Assembly
