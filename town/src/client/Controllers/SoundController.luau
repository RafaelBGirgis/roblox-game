--!strict
-- Plays every sound this player hears: SoundController.Play, rain near the cloud, day and night music. What a moment in the
-- game sounds like is in JuiceController and Config/JuiceConfig.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GridConfig = require(Shared.Config.GridConfig)
local Remotes = require(Shared.Remotes)
local SoundConfig = require(Shared.Config.SoundConfig)
local SoundTakes = require(Shared.Config.SoundTakes)
local Types = require(Shared.Types)
local UiConfig = require(Shared.Config.UiConfig)
local WorldConfig = require(Shared.Config.WorldConfig)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local Kit = require(Ui.Kit)
local Settings = require(Ui.Settings)

local SoundController = { Priority = 70 }

local MUSIC_FADE = TweenInfo.new(3, Enum.EasingStyle.Sine)
local LOOP_TICK = 0.25
local MOST_VOICES = 28 -- more at once is only noise, and phones pay for it
local CLIMB = { 0, 2, 4, 7, 9, 12, 14, 16 } -- semitones: any two of them sound well together
local RING_OUT = TweenInfo.new(0.25)
local DUCK_SHARE, DUCK_IN, DUCK_OUT = 0.3, TweenInfo.new(0.15), TweenInfo.new(1.4, Enum.EasingStyle.Sine)

local player = Players.LocalPlayer :: Player
local folder: Folder = Instance.new("Folder")
local loops: { [string]: Sound } = {}
local lastPlayed: { [string]: number } = {}
local climbs: { [string]: { Step: number, At: number } } = {}
local lastTake: { [SoundConfig.Layer]: number } = {}
local voices = 0
local musicGroup: SoundGroup = Instance.new("SoundGroup")
local duckedUntil = 0
local townStore: any = nil
local camera: any = nil
local hero: any = nil -- InsideController

local function makeSound(name: string, layer: SoundConfig.Layer): Sound
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = `rbxassetid://{layer.Id}`
	sound.Volume = layer.Volume
	sound.PlaybackSpeed = layer.Speed
	sound.Parent = folder
	return sound
end

-- One of the takes of a layer, another one than last time
local function takeOf(layer: SoundConfig.Layer): number
	local others = layer.Or
	if others == nil then
		return layer.Id
	end
	local pick = math.random(0, #others)
	if pick == lastTake[layer] then
		pick = (pick + 1) % (#others + 1)
	end
	lastTake[layer] = pick
	return if pick == 0 then layer.Id else others[pick]
end

-- How much higher this one is than the first in a row
local function climbOf(name: string, within: number, time: number): number
	local climb = climbs[name]
	if climb == nil or time - climb.At > within then
		climbs[name] = { Step = 1, At = time }
		return 1
	end
	climb.Step, climb.At = math.min(climb.Step + 1, #CLIMB), time
	return 2 ^ (CLIMB[climb.Step] / 12)
end

local function duck(seconds: number)
	duckedUntil = math.max(duckedUntil, os.clock() + seconds)
	TweenService:Create(musicGroup, DUCK_IN, { Volume = DUCK_SHARE }):Play()
	task.delay(seconds, function()
		if os.clock() >= duckedUntil - 0.05 then
			TweenService:Create(musicGroup, DUCK_OUT, { Volume = 1 }):Play()
		end
	end)
end

-- Starts a recording where it is first heard, not at the silence before it.
local function begin(sound: Sound, id: number, layer: SoundConfig.Layer)
	local take = SoundTakes[id]
	if take and take.From > 0 then
		sound.TimePosition = take.From
	end
	sound:Play()
	if layer.For then
		task.delay(layer.For, function()
			if sound.Parent then
				TweenService:Create(sound, RING_OUT, { Volume = 0 }):Play()
				task.delay(RING_OUT.Time, sound.Destroy, sound)
			end
		end)
	end
end

-- Plays a SoundConfig entry. `loudness` (0..1, default 1) scales its volume, `pitch` (default 1) its speed.
function SoundController.Play(name: string, loudness: number?, pitch: number?)
	local def = SoundConfig[name]
	if def == nil or def.Looped or voices >= MOST_VOICES then
		return
	end
	local time = os.clock()
	if def.Rest and time - (lastPlayed[name] or -math.huge) < def.Rest then
		return
	end
	lastPlayed[name] = time
	local vary = (1 + (math.random() * 2 - 1) * (def.Vary or 0)) * (pitch or 1)
	local climb = if def.Climb then climbOf(name, def.Climb, time) else 1
	if def.Duck then
		duck(def.Duck)
	end
	for _, layer in def.Layers do
		local sound = makeSound(name, layer)
		local id = takeOf(layer)
		sound.SoundId = `rbxassetid://{id}`
		-- Notes that climb stay in tune
		sound.PlaybackSpeed *= if layer.Climbs then climb else vary
		sound.Volume *= loudness or 1
		voices += 1
		sound.Destroying:Once(function()
			voices -= 1
		end)
		sound.Ended:Once(function()
			sound:Destroy()
		end)
		-- A sound that never loads never ends.
		task.delay(20, sound.Destroy, sound)
		if layer.Delay then
			task.delay(layer.Delay, function()
				if sound.Parent then
					begin(sound, id, layer)
				end
			end)
		else
			begin(sound, id, layer)
		end
	end
end

-- The first dig should be heard at once, not when its sound has come.
local function preload()
	local known: { [number]: boolean } = {}
	local wanted: { Instance } = {}
	for name, def in SoundConfig do
		for _, layer in def.Layers do
			for index = 0, if layer.Or then #layer.Or else 0 do
				local id = if index == 0 then layer.Id else (layer.Or :: { number })[index]
				if not known[id] then
					known[id] = true
					local sound = makeSound(name, layer)
					sound.SoundId = `rbxassetid://{id}`
					table.insert(wanted, sound)
				end
			end
		end
	end
	ContentProvider:PreloadAsync(wanted)
	for _, sound in wanted do
		sound:Destroy()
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

-- Other giants' landings; this player's own are JuiceController's.
local function onEvent(townId: number, event: Types.TownEvent)
	if event.Kind ~= "Quake" or townId == player.UserId then
		return
	end
	local there, here = bodyPosition(townStore.HostOf(townId)), bodyPosition(townStore.Golem())
	if there and here then
		local near = 1 - (there - here).Magnitude / UiConfig.QuakeHearStuds
		if near > 0 then
			SoundController.Play("Quake", (0.35 + 0.65 * math.clamp(event.Amount or 0.5, 0, 1)) * near * 0.6)
		end
	end
end

function SoundController:Init(controllers: { [string]: any })
	townStore = controllers.TownStore
	camera = controllers.CameraController
	hero = controllers.InsideController
	folder.Name = "TownSounds"
	folder.Parent = SoundService
	musicGroup.Name = "TownMusic"
	musicGroup.Parent = SoundService
	for name, def in SoundConfig do
		if def.Looped then
			local sound = makeSound(name, def.Layers[1])
			sound.Looped = true
			sound.Volume = 0
			if name ~= "RainLoop" then
				sound.SoundGroup = musicGroup
			end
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
	task.spawn(preload)
	while true do
		updateRain()
		task.wait(LOOP_TICK)
	end
end

return SoundController
