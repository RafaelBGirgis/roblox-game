--!strict
-- SoundController: plays SoundConfig sounds. Respects the player's Music / Sfx settings.
-- The server requests sounds with the "Effect" remote; UI buttons click through UI.SetClickSound.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundConfig = require(Shared.Config.SoundConfig)
local Remotes = require(Shared.Remotes)
local UI = require(script.Parent.Parent:WaitForChild("UI"))

local SoundController = {}

local StateController: any
local sounds: { [string]: Sound } = {}
local folder: Folder

local function settings(): (boolean, boolean)
	local state = StateController.State
	if state == nil then
		return true, true
	end
	return state.Settings.Music, state.Settings.Sfx
end

local function volumes(): (number, number)
	local state = StateController.State
	if state == nil then
		return 1, 1
	end
	return state.Settings.MusicVolume or 1, state.Settings.SfxVolume or 1
end

function SoundController.Play(_self: any, name: string)
	local _, sfx = settings()
	local sound = sounds[name]
	if sfx and sound then
		if sound.Looped then
			if not sound.IsPlaying then
				sound:Play()
			end
		else
			-- Clone one-shots so rapid repeats overlap instead of restarting.
			local copy = sound:Clone()
			local _, sfxVolume = volumes()
			copy.Volume = SoundConfig[name].Volume * sfxVolume
			copy.Parent = folder
			copy:Play()
			copy.Ended:Once(function()
				copy:Destroy()
			end)
		end
	end
end

-- One-shot at a custom pitch (e.g. the Sky Race chime rising ring by ring).
function SoundController.PlayPitched(_self: any, name: string, speed: number)
	local _, sfx = settings()
	local sound = sounds[name]
	if not sfx or sound == nil then
		return
	end
	local copy = sound:Clone()
	local _, sfxVolume = volumes()
	copy.Volume = SoundConfig[name].Volume * sfxVolume
	copy.PlaybackSpeed = speed
	copy.Looped = false
	copy.Parent = folder
	copy:Play()
	copy.Ended:Once(function()
		copy:Destroy()
	end)
end

local FADE = TweenInfo.new(3, Enum.EasingStyle.Sine)
local fades: { [Sound]: Tween } = {}

-- Fades a music track to `volume` (stopping it at 0), cancelling any fade already running on it.
local function fadeTo(sound: Sound, volume: number)
	local running = fades[sound]
	if running then
		running:Cancel()
	end
	if volume > 0 and not sound.IsPlaying then
		sound.Volume = 0
		sound:Play()
	elseif volume == 0 and not sound.IsPlaying then
		return
	end
	local tween = TweenService:Create(sound, FADE, { Volume = volume })
	fades[sound] = tween
	tween.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed and volume == 0 then
			sound:Stop()
		end
	end)
	tween:Play()
end

local function updateLoops()
	local music, sfx = settings()
	local musicVolume, sfxVolume = volumes()
	if sounds.RainLoop then
		sounds.RainLoop.Volume = SoundConfig.RainLoop.Volume * sfxVolume
	end
	-- Day and night each have their own track; crossfade when IsNight flips.
	local night = workspace:GetAttribute("IsNight") == true
	for name, isNightTrack in { Music = false, NightMusic = true } do
		local sound = sounds[name]
		if sound then
			local active = music and night == isNightTrack
			fadeTo(sound, if active then SoundConfig[name].Volume * musicVolume else 0)
		end
	end
	local rain = sounds.RainLoop
	if rain then
		local raining = workspace:GetAttribute("Weather") == "Rain"
		if raining and sfx and not rain.IsPlaying then
			rain:Play()
		elseif (not raining or not sfx) and rain.IsPlaying then
			rain:Stop()
		end
	end
end

function SoundController.Init(self: any, controllers: any)
	StateController = controllers.StateController
	folder = Instance.new("Folder")
	folder.Name = "SkyOrchardSounds"
	folder.Parent = SoundService
	for name, def in SoundConfig do
		local sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = `rbxassetid://{def.Id}`
		sound.Volume = def.Volume
		sound.Looped = def.Looped == true
		sound.Parent = folder
		sounds[name] = sound
	end
	UI.SetClickSound(function()
		SoundController.Play(self, "Click")
	end)
end

function SoundController.Start(self: any)
	Remotes.OnClientEvent("Effect", function(name: string)
		SoundController.Play(self, name)
	end)
	StateController.Changed:Connect(updateLoops)
	workspace:GetAttributeChangedSignal("Weather"):Connect(updateLoops)
	workspace:GetAttributeChangedSignal("IsNight"):Connect(updateLoops)
	updateLoops()
end

return SoundController
