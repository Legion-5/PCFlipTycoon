--!strict
-- Every sound the game plays. Swap an id here and it changes everywhere.
--
-- Source column:
--   ProSoundEffects / APM / Roblox = libraries Roblox licenses for use in experiences.
--   Community = uploaded by a Creator Store user. All eight were listened to and
--   approved by the owner on 2026-12-21 (M11 sound check).
-- All ids were free on the Creator Store on 2026-12-20.

export type SoundDef = {
	id: string,
	volume: number,
	playbackSpeed: number?,
	looped: boolean?,
	region: NumberRange?, -- plays only this part of the clip (seconds)
	source: string,
	description: string,
}

local function rbx(id: number): string
	return "rbxassetid://" .. tostring(id)
end

local UI: { [string]: SoundDef } = {
	Click = { id = rbx(15675059323), volume = 0.5, source = "Roblox", description = "Roblox_UI_Bright_Click: button press" },
	Hover = { id = rbx(139719503904449), volume = 0.25, source = "Community (CoreCraft Studio)", description = "UI_3_Clicks_02_Hover: soft tick when the pointer enters a button" },
	Open = { id = rbx(15675059323), volume = 0.4, playbackSpeed = 1.25, source = "Roblox", description = "Bright click, pitched up: a panel or window opens" },
	Close = { id = rbx(15675059323), volume = 0.35, playbackSpeed = 0.8, source = "Roblox", description = "Bright click, pitched down: a panel or window closes" },
	Toast = { id = rbx(9113880475), volume = 0.35, source = "ProSoundEffects", description = "Computer Keyboard Beep 3: short notification blip" },
	Success = { id = rbx(99465753537158), volume = 0.5, source = "Community (LosPalmosLLC)", description = "Success_Chime: something worked (part fits, PC boots)" },
	Error = { id = rbx(9113880400), volume = 0.45, playbackSpeed = 0.55, source = "ProSoundEffects", description = "Computer Keyboard Beep 1, pitched down: not allowed / doesn't fit" },
	LevelUp = { id = rbx(112485797063762), volume = 0.6, source = "Community (SodaBreadle)", description = "UI - Level Up: level-up fanfare" },
	Cash = { id = rbx(9113728049), volume = 0.6, source = "ProSoundEffects", description = "Cash Register 2: drawer ching when money comes in (alt community 'Cha Ching' 101396758527961)" },
}

local PC: { [string]: SoundDef } = {
	Startup = { id = rbx(1848320980), volume = 0.5, source = "APM", description = "Outward Looking - Hit: desktop boot chime" },
	PostBeep = { id = rbx(9113880400), volume = 0.5, source = "ProSoundEffects", description = "Computer Keyboard Beep 1: single 'POST OK' beep" },
	PostBeepLong = { id = rbx(9113880400), volume = 0.5, playbackSpeed = 0.4, source = "ProSoundEffects", description = "Computer Keyboard Beep 1, slowed down: one long beep (RAM fault plays three)" },
	ErrorBeeps = { id = rbx(9126154209), volume = 0.5, source = "ProSoundEffects", description = "Computer Beeps Tuning 2: beep code when POST fails" },
	Fan = { id = rbx(98477065216088), volume = 0.35, looped = true, source = "Community (Puminha18)", description = "Old computer fan: loop while a PC is powered on" },
	HardDrive = { id = rbx(70499877868060), volume = 0.35, source = "Community (mineblock16745)", description = "Hard drive spin up: plays during boot" },
	PowerButton = { id = rbx(9119730203), volume = 0.5, source = "ProSoundEffects", description = "Switch, plastic radio button: power button press" },
	Typing = { id = rbx(9116158538), volume = 0.3, source = "ProSoundEffects", description = "Keyboard Typing 3: short key clicks when using the PC" },
	ShortCircuit = { id = rbx(90685318108666), volume = 0.5, source = "Community (re-upload)", description = "Electric current sparks: random shutdown fault" },
}

local Delivery: { [string]: SoundDef } = {
	Doorbell = { id = rbx(1840084286), volume = 0.6, source = "APM", description = "Musical Doorbell (d): a delivery arrived" },
	BoxPickUp = { id = rbx(9113578540), volume = 0.5, source = "ProSoundEffects", description = "Box Slide Cardboard Rub 10: pick up a box" },
	BoxDrop = { id = rbx(9113579415), volume = 0.5, source = "ProSoundEffects", description = "Box Slide Cardboard Rub 8 (impact): put a box down" },
	TapeRip = { id = rbx(78173353336114), volume = 0.6, source = "Community (zimglo)", description = "Duct Tape Rip: open a box (alt ProSoundEffects cloth rip 9113836270)" },
	Trash = { id = rbx(9120256662), volume = 0.4, source = "ProSoundEffects", description = "Trash Can Kick 8: empty box into the bin" },
}

local Build: { [string]: SoundDef } = {
	PartSnap = { id = rbx(9116158128), volume = 0.6, source = "ProSoundEffects", description = "Keyboard Typing 47 (single click): part seats in its slot" },
	-- One per kind of assembly step (Config.Build.StepSounds). The regions cut one
	-- clean sound out of a longer library clip.
	Handle = { id = rbx(9113578540), volume = 0.35, playbackSpeed = 1.3, source = "ProSoundEffects", description = "Box Slide Cardboard Rub 10, faster: move a part by hand" },
	Screw = { id = rbx(9126043734), volume = 0.9, playbackSpeed = 1.3, region = NumberRange.new(1.05, 1.75), source = "ProSoundEffects", description = "Synchronizer footage counter: two ratchet clicks, for screws" },
	Lever = { id = rbx(9113807856), volume = 0.5, region = NumberRange.new(0.08, 0.5), source = "ProSoundEffects", description = "Circuit Breaker 6: CPU lever" },
	Clip = { id = rbx(9119521780), volume = 0.7, region = NumberRange.new(0.15, 0.6), source = "ProSoundEffects", description = "Spray Can Cap 11: RAM clips and slot covers" },
	Plug = { id = rbx(9125921376), volume = 0.6, region = NumberRange.new(0.65, 1.3), source = "ProSoundEffects", description = "Seat Belt Latch 9: cables and connectors" },
	Paste = { id = rbx(9119054571), volume = 0.7, region = NumberRange.new(0, 0.62), source = "ProSoundEffects", description = "Shampoo Bottle 1: thermal paste" },
	Panel = { id = rbx(9125690244), volume = 0.8, playbackSpeed = 1.3, region = NumberRange.new(0.5, 1.8), source = "ProSoundEffects", description = "Metal Slide, metal box out of a slot: side panel" },
	PartRemove = { id = rbx(9116158128), volume = 0.5, playbackSpeed = 0.8, source = "ProSoundEffects", description = "Same click, lower: part pulled out" },
}

local Phone: { [string]: SoundDef } = {
	Vibrate = { id = rbx(121031853982816), volume = 0.6, source = "Community (DisBuilder)", description = "Phone vibrating on table: story messages (garage, supplier)" },
}

local Music: { [string]: SoundDef } = {
	Bedroom = { id = rbx(9046862941), volume = 0.35, looped = true, source = "APM", description = "Sunset Chill (Bed Version): calm background loop for Stage 1" },
	Garage = { id = rbx(9046863579), volume = 0.35, looped = true, source = "APM", description = "City Lights: background loop for the garage (Stage 2)" },
}

return table.freeze({
	UI = table.freeze(UI),
	PC = table.freeze(PC),
	Delivery = table.freeze(Delivery),
	Build = table.freeze(Build),
	Phone = table.freeze(Phone),
	Music = table.freeze(Music),
})
