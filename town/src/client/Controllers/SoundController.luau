--!strict
-- Every sound this player hears: keys, building, quakes, cheers, rain near the cloud, day and night music.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GridConfig = require(Shared.Config.GridConfig)
local Remotes = require(Shared.Remotes)
local SoundConfig = require(Shared.Config.SoundConfig)
local Types = require(Shared.Types)
local UiConfig = require(Shared.Config.UiConfig)
local WorldConfig = require(Shared.Config.WorldConfig)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local Kit = require(Ui.Kit)
local Settings = require(Ui.Settings)

local SoundController = { Priority = 70 }

local MUSIC_FADE = TweenInfo.new(3, Enum.EasingStyle.Sine)
local LOOP_TICK = 0.25

local player = Players.LocalPlayer :: Player
local folder: Folder = Instance.new("Folder")
local loops: { [string]: Sound } = {}
local lastPlayed: { [string]: number } = {}
local townStore: any = nil
local camera: any = nil
local hero: any = nil -- InsideController

local EVENT_SOUNDS: { [string]: string } = {
	Arrived = "Arrived",
	Left = "Left",
	Built = "Built",
	Broken = "Broken",
	Repaired = "Repaired",
	FloodStart = "Warning",
	Shortage = "Warning",
	RequestNew = "Request",
	RequestDone = "Cheer",
	Legend = "Request",
	Secret = "Secret",
	DistrictUnlocked = "BigCheer",
	TierUp = "BigCheer",
	Rose = "Cheer",
	RankUp = "BigCheer",
	CastleUp = "BigCheer",
	ExpeditionBack = "Cheer",
}

local function makeSound(name: string, layer: SoundConfig.Layer): Sound
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = `rbxassetid://{layer.Id}`
	sound.Volume = layer.Volume
	sound.PlaybackSpeed = layer.Speed
	sound.Parent = folder
	return sound
end

-- Plays a SoundConfig entry. `loudness` (0..1, default 1) scales its volume.
function SoundController.Play(name: string, loudness: number?)
	local def = SoundConfig[name]
	if def == nil or def.Looped then
		return
	end
	local time = os.clock()
	if def.Rest and time - (lastPlayed[name] or -math.huge) < def.Rest then
		return
	end
	lastPlayed[name] = time
	local vary = 1 + (math.random() * 2 - 1) * (def.Vary or 0)
	for _, layer in def.Layers do
		local sound = makeSound(name, layer)
		sound.PlaybackSpeed *= vary
		sound.Volume *= loudness or 1
		sound.Ended:Once(function()
			sound:Destroy()
		end)
		-- A sound that never loads never ends.
		task.delay(20, sound.Destroy, sound)
		if layer.Delay then
			task.delay(layer.Delay, function()
				if sound.Parent then
					sound:Play()
				end
			end)
		else
			sound:Play()
		end
	end
end

local function bodyPosition(host: Model?): Vector3?
	return if host then host:GetPivot().Position else nil
end

local fades: { [Sound]: Tween } = {}

local function fadeTo(sound: Sound, volume: number)
	if fades[sound] then
		fades[sound]:Cancel()
	end
	if volume > 0 and not sound.IsPlaying then
		sound.Volume = 0
		sound:Play()
	end
	local tween = TweenService:Create(sound, MUSIC_FADE, { Volume = volume })
	fades[sound] = tween
	tween.Completed:Once(function(result)
		if result == Enum.PlaybackState.Completed and volume == 0 then
			sound:Pause()
		end
	end)
	tween:Play()
end

local function updateMusic()
	local night = workspace:GetAttribute("IsNight") == true
	for name, atNight in { Music = false, NightMusic = true } :: { [string]: boolean } do
		local on = Settings.Get("Music") and night == atNight
		fadeTo(loops[name], if on then SoundConfig[name].Layers[1].Volume else 0)
	end
end

local function updateRain()
	local rain = loops.RainLoop
	local cloud = workspace:GetAttribute("RainCloudPosition")
	local here = bodyPosition(if townStore then townStore.Golem() else player.Character)
	local share = 0
	if typeof(cloud) == "Vector3" and here then
		local distance = Vector3.new(cloud.X - here.X, 0, cloud.Z - here.Z).Magnitude
		share = 1 - math.clamp((distance - WorldConfig.RainValley.CloudRadius) / UiConfig.RainFadeStuds, 0, 1)
	end
	local goal = SoundConfig.RainLoop.Layers[1].Volume * share * share
	local district = camera and camera.Focused()
	if townStore and townStore.IsHero() then
		district = district or hero.Grid()
	end
	if district and GridConfig.Grids[district].Kind ~= "Deck" then
		goal *= UiConfig.RainInsideShare -- it drums on the roof
	end
	rain.Volume += (goal - rain.Volume) * 0.3
	if goal > 0 and not rain.IsPlaying then
		rain:Play()
	elseif goal == 0 and rain.IsPlaying and rain.Volume < 0.005 then
		rain:Pause()
	end
end

local function onEvent(townId: number, event: Types.TownEvent)
	local mine = townId == player.UserId
	if event.Kind == "Quake" then
		local strength = 0.35 + 0.65 * math.clamp(event.Amount or 0.5, 0, 1)
		if mine then
			SoundController.Play("Quake", strength)
		else
			local there, here = bodyPosition(townStore.HostOf(townId)), bodyPosition(townStore.Golem())
			if there and here then
				local near = 1 - (there - here).Magnitude / UiConfig.QuakeHearStuds
				if near > 0 then
					SoundController.Play("Quake", strength * near * 0.6)
				end
			end
		end
	elseif mine and EVENT_SOUNDS[event.Kind] then
		SoundController.Play(EVENT_SOUNDS[event.Kind])
	end
end

function SoundController:Init(controllers: { [string]: any })
	townStore = controllers.TownStore
	camera = controllers.CameraController
	hero = controllers.InsideController
	folder.Name = "TownSounds"
	folder.Parent = SoundService
	for name, def in SoundConfig do
		if def.Looped then
			local sound = makeSound(name, def.Layers[1])
			sound.Looped = true
			sound.Volume = 0
			loops[name] = sound
		end
	end
	Kit.OnClick(function()
		SoundController.Play("Click")
	end)
end

function SoundController:Start()
	if townStore then
		townStore.Event:Connect(onEvent)
	end
	Remotes.OnClientEvent("Bridge", function(townA: number, townB: number, open: boolean)
		if open and (townA == player.UserId or townB == player.UserId) then
			SoundController.Play("Bridge")
		end
	end)
	workspace:GetAttributeChangedSignal("IsNight"):Connect(updateMusic)
	Settings.Changed:Connect(function(name: string)
		if name == "Music" then
			updateMusic()
		end
	end)
	updateMusic()
	while true do
		updateRain()
		task.wait(LOOP_TICK)
	end
end

return SoundController
