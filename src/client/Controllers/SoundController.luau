--!strict
-- SoundController: plays SoundConfig sounds. Respects the player's Music / Sfx settings.
-- The server requests sounds with the "Effect" remote; UI buttons click through UI.SetClickSound.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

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

local function updateLoops()
	local music, sfx = settings()
	local musicVolume, sfxVolume = volumes()
	if sounds.Music then
		sounds.Music.Volume = SoundConfig.Music.Volume * musicVolume
	end
	if sounds.RainLoop then
		sounds.RainLoop.Volume = SoundConfig.RainLoop.Volume * sfxVolume
	end
	local musicSound = sounds.Music
	if musicSound then
		if music and not musicSound.IsPlaying then
			musicSound:Play()
		elseif not music and musicSound.IsPlaying then
			musicSound:Stop()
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
	updateLoops()
end

return SoundController
