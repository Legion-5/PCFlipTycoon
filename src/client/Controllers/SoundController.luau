--!strict
-- Plays 2D UI sounds and background music from SoundConfig, with separate
-- Music and SFX volume groups driven by the player's settings.
-- (3D world sounds, like the doorbell, are parented to parts in later milestones
-- and use the same SFX group.)

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local SoundConfig = require(Shared.SoundConfig)
local TweenUtil = require(Shared.Util.TweenUtil)

local SoundController = {}

local container: Folder
local musicGroup: SoundGroup
local sfxGroup: SoundGroup
local sounds: { [string]: Sound } = {}
local failedAssets: { string } = {}
local lastHover = 0
local currentMusic: Sound? = nil

local function key(category: string, name: string): string
	return category .. "." .. name
end

local function createSound(category: string, name: string, def: SoundConfig.SoundDef, group: SoundGroup): Sound
	local sound = Instance.new("Sound")
	sound.Name = key(category, name)
	sound.SoundId = def.id
	sound.Volume = def.volume
	sound.PlaybackSpeed = def.playbackSpeed or 1
	sound.Looped = def.looped == true
	sound.SoundGroup = group
	if def.region then
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion = def.region
	end
	sound.Parent = container
	return sound
end

function SoundController.init()
	container = Instance.new("Folder")
	container.Name = "PCFlipAudio"
	musicGroup = Instance.new("SoundGroup")
	musicGroup.Name = "Music"
	musicGroup.Volume = Config.UI.DefaultMusicVolume
	musicGroup.Parent = container
	sfxGroup = Instance.new("SoundGroup")
	sfxGroup.Name = "SFX"
	sfxGroup.Volume = Config.UI.DefaultSfxVolume
	sfxGroup.Parent = container
	-- Not in PlayerGui: a respawn clears everything there but ScreenGuis, and
	-- with it every sound and the music.
	container.Parent = SoundService

	local toPreload: { Instance } = {}
	for category, defs in SoundConfig :: { [string]: { [string]: SoundConfig.SoundDef } } do
		local group = if category == "Music" then musicGroup else sfxGroup
		for name, def in defs do
			local sound = createSound(category, name, def, group)
			sounds[key(category, name)] = sound
			table.insert(toPreload, sound)
		end
	end

	task.spawn(function()
		ContentProvider:PreloadAsync(toPreload, function(assetId: string, status: Enum.AssetFetchStatus)
			if status ~= Enum.AssetFetchStatus.Success then
				table.insert(failedAssets, assetId)
			end
		end)
	end)
end

function SoundController.play(category: string, name: string)
	local sound = sounds[key(category, name)]
	if sound then
		sound.TimePosition = if sound.PlaybackRegionsEnabled then sound.PlaybackRegion.Min else 0
		sound:Play()
	end
end

-- Plays a sound from a part in the world (3D, uses the SFX volume).
function SoundController.playAt(category: string, name: string, part: BasePart)
	local source = sounds[key(category, name)]
	if not source then
		return
	end
	local sound = source:Clone()
	sound.Parent = part
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
end

-- Starts a looping sound on a part. The caller destroys it.
function SoundController.loopAt(category: string, name: string, part: BasePart): Sound?
	local source = sounds[key(category, name)]
	if not source then
		return nil
	end
	local sound = source:Clone()
	sound.Parent = part
	sound:Play()
	return sound
end

function SoundController.playUi(name: string)
	if name == "Hover" then
		local now = os.clock()
		if now - lastHover < Config.Audio.HoverSoundCooldownSeconds then
			return
		end
		lastHover = now
	end
	SoundController.play("UI", name)
end

function SoundController.playMusic(name: string)
	local sound = sounds[key("Music", name)]
	if not sound or sound == currentMusic then
		return
	end
	local fade = TweenInfo.new(Config.Audio.MusicFadeSeconds, Enum.EasingStyle.Sine)
	local previous = currentMusic
	if previous then
		local tween = TweenUtil.play(previous, fade, { Volume = 0 })
		tween.Completed:Once(function()
			previous:Stop()
		end)
	end
	local targetVolume = SoundConfig.Music[name].volume
	sound.Volume = 0
	sound:Play()
	TweenUtil.play(sound, fade, { Volume = targetVolume })
	currentMusic = sound
end

function SoundController.setVolumes(music: number, sfx: number)
	musicGroup.Volume = math.clamp(music, 0, 1)
	sfxGroup.Volume = math.clamp(sfx, 0, 1)
end

function SoundController.getSfxGroup(): SoundGroup
	return sfxGroup
end

-- For tests: asset ids that failed to load.
function SoundController.getFailedAssets(): { string }
	return table.clone(failedAssets)
end

return SoundController
