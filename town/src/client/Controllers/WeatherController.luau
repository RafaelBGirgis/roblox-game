--!strict
-- Weather on this player's screen: the rain clouds, rain, snow, wind streaks, splashes and the colour of the night.
-- Everything is local. Clouds, rain, cold and wind follow the same rules as on the server (Shared/World/Weather), by the
-- workspace attribute WeatherClock. It sets `RainCloudPosition` on workspace: the middle of the cloud nearest to this player.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BodyConfig = require(Shared.Config.BodyConfig)
local IslandConfig = require(Shared.Config.IslandConfig)
local Weather = require(Shared.World.Weather)
local WeatherConfig = require(Shared.Config.WeatherConfig)
local WorldConfig = require(Shared.Config.WorldConfig)

local CloudModel = require(script.Parent.Parent.Weather.CloudModel)
local FieldSky = require(script.Parent.Parent:WaitForChild("War").FieldSky)
local Settings = require(script.Parent.Parent.Ui.Settings)

local player = Players.LocalPlayer
local SPARK = "rbxasset://textures/particles/sparkles_main.dds" -- ships with Roblox
local rgb = Color3.fromRGB

type Streak = { Part: Part, Offset: Vector3, Along: number, Pace: number }
type Ring = { Part: Part, Age: number }

local WeatherController = { Priority = 60 }

local folder: Folder
type Cloud = { Parts: { BasePart }, Offsets: { CFrame }, Frames: { CFrame }, At: Vector3 }

local clouds: { Cloud } = {}
local cloud: Vector3? = nil -- the nearest
local clock: number? = nil
local rainSource: Part
local rain: ParticleEmitter
local rainSplash: ParticleEmitter
local snow: ParticleEmitter
local fireflies: ParticleEmitter
local spray: ParticleEmitter
local feetSource: Part -- on the ground around the player
local skySource: Part -- above the player
local waterSource: Part -- on the water around the player
local streaks: { Streak } = {}
local rings: { Ring } = {}
local grade: ColorCorrectionEffect

local wetness, chill, gust, night = 0, 0, 0, 0
local wasInWater = false
local ringWait = 0
local share = 1
local townStore: any = nil
local resting = false -- the player walks inside as a hero

local function ghost(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = folder
	return part
end

local function emitter(parent: Instance, name: string): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Name = name
	made.Texture = SPARK
	made.Rate = 0
	made.LightEmission = 0
	made.LightInfluence = 1
	made.Rotation = NumberRange.new(0)
	made.RotSpeed = NumberRange.new(0)
	made.Parent = parent
	return made
end

local function buildCloud()
	local valley = WorldConfig.RainValley
	for index = 1, Weather.Clouds do
		local model = Instance.new("Folder")
		model.Name = "RainCloud"
		local made: Cloud = { Parts = {}, Offsets = {}, Frames = {}, At = Weather.CloudAt(index, 0) }
		for _, entry in CloudModel.Build(model) do
			table.insert(made.Parts, entry.Part)
			table.insert(made.Offsets, entry.Offset)
		end
		model.Parent = folder
		clouds[index] = made
	end

	local wide = valley.CloudRadius * 2 * (1 - IslandConfig.RainFade / 2)
	rainSource = ghost("RainSource", Vector3.new(wide, 1, wide))
	rain = emitter(rainSource, "Rain")
	rain.Shape = Enum.ParticleEmitterShape.Disc
	rain.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Orientation = Enum.ParticleOrientation.VelocityParallel
	rain.Speed = NumberRange.new(WeatherConfig.RainSpeed * 0.9, WeatherConfig.RainSpeed)
	rain.Lifetime = NumberRange.new(valley.CloudHeight / WeatherConfig.RainSpeed)
	rain.Size = NumberSequence.new(1.1)
	rain.Squash = NumberSequence.new(-2.6) -- below 0 stretches a drop along the way it falls
	rain.Color = ColorSequence.new(rgb(178, 214, 246))
	rain.Transparency = NumberSequence.new(0.35)
	rain.Rate = WeatherConfig.RainRate * share
end

local function buildLocal()
	local around = WeatherConfig.SplashRadius * 2
	feetSource = ghost("Feet", Vector3.new(around, 0.4, around))
	rainSplash = emitter(feetSource, "RainSplash")
	rainSplash.Shape = Enum.ParticleEmitterShape.Disc
	rainSplash.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	rainSplash.EmissionDirection = Enum.NormalId.Top
	rainSplash.Speed = NumberRange.new(5, 9)
	rainSplash.SpreadAngle = Vector2.new(35, 35)
	rainSplash.Acceleration = Vector3.new(0, -50, 0)
	rainSplash.Lifetime = NumberRange.new(0.2, 0.32)
	rainSplash.Size = NumberSequence.new(0.7, 0.2)
	rainSplash.Color = ColorSequence.new(rgb(206, 230, 250))

	fireflies = emitter(feetSource, "Fireflies")
	fireflies.EmissionDirection = Enum.NormalId.Top
	fireflies.Speed = NumberRange.new(1, 3)
	fireflies.SpreadAngle = Vector2.new(70, 70)
	fireflies.Lifetime = NumberRange.new(3, 6)
	fireflies.Size = NumberSequence.new(0.7)
	fireflies.LightEmission = 1
	fireflies.LightInfluence = 0
	fireflies.Color = ColorSequence.new(rgb(255, 226, 120))
	fireflies.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.1),
		NumberSequenceKeypoint.new(0.5, 0.8),
		NumberSequenceKeypoint.new(0.75, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})

	skySource = ghost("Sky", Vector3.new(130, 1, 130))
	snow = emitter(skySource, "Snow")
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow.Speed = NumberRange.new(12, 18)
	snow.SpreadAngle = Vector2.new(18, 18)
	snow.Acceleration = Vector3.new(3, 0, 1)
	snow.Lifetime = NumberRange.new(4, 5)
	snow.Size = NumberSequence.new(0.9)
	snow.Color = ColorSequence.new(rgb(255, 255, 255))
	snow.Transparency = NumberSequence.new(0.1, 0.6)

	waterSource = ghost("Water", Vector3.new(12, 0.4, 12))
	spray = emitter(waterSource, "Spray")
	spray.EmissionDirection = Enum.NormalId.Top
	spray.Speed = NumberRange.new(14, 30)
	spray.SpreadAngle = Vector2.new(40, 40)
	spray.Acceleration = Vector3.new(0, -70, 0)
	spray.Lifetime = NumberRange.new(0.4, 0.8)
	spray.Size = NumberSequence.new(1.6, 0.3)
	spray.Color = ColorSequence.new(rgb(226, 244, 255))
	spray.Transparency = NumberSequence.new(0.15, 0.7)

	for index = 1, WeatherConfig.WindStreaks do
		local part = ghost("Wind", Vector3.new(0.12, 0.12, 9))
		part.Color = rgb(255, 255, 255)
		part.Material = Enum.Material.Neon
		table.insert(streaks, {
			Part = part,
			Offset = Vector3.zero,
			Along = index / WeatherConfig.WindStreaks,
			Pace = 1 + (index % 3) * 0.25,
		})
	end
	for index = 1, WeatherConfig.Rings do
		local part = ghost("Ring", Vector3.new(0.15, 1, 1))
		part.Shape = Enum.PartType.Cylinder
		part.Color = rgb(232, 248, 255)
		part.Material = Enum.Material.SmoothPlastic
		table.insert(rings, { Part = part, Age = 1 + index })
	end

	grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "TownWeather"
	grade.Parent = Lighting
end

local function toward(value: number, goal: number, dt: number, seconds: number): number
	return value + (goal - value) * (1 - math.exp(-dt / seconds))
end

-- The player's golem: while they walk inside as a hero, the one that sleeps in the world
local function golem(): Model?
	return if townStore then townStore.Golem() else player.Character
end

-- Nothing falls or blows on the stage inside a golem, and the night's colours stay outside (Inside/InsideLight).
local function rest()
	rainSplash.Rate, snow.Rate, fireflies.Rate, spray.Rate = 0, 0, 0, 0
	if resting then
		return
	end
	resting = true
	wetness, chill, gust, wasInWater = 0, 0, 0, false
	for _, streak in streaks do
		streak.Part.Transparency = 1
	end
	for _, ring in rings do
		ring.Age = 1
		ring.Part.Transparency = 1
	end
	grade.TintColor = rgb(255, 255, 255)
	grade.Saturation, grade.Brightness, grade.Contrast = 0, 0, 0
end

local function moveClouds(dt: number)
	local told = workspace:GetAttribute("WeatherClock")
	if typeof(told) ~= "number" then
		return
	end
	-- The server tells the time a few times a second; run on by ourselves between
	local before = clock
	local now = if before and math.abs(told - before) < 2
		then before + dt + (told - before - dt) * math.min(1, dt)
		else told
	clock = now
	local character = golem()
	local here = if character then character:GetPivot().Position else Vector3.zero
	local nearest, best = clouds[1].At, math.huge
	local breath = 1.2 * math.sin(os.clock() * 0.6)
	for index, entry in clouds do
		local at = Weather.CloudAt(index, now)
		entry.At = at
		for part, offset in entry.Offsets do
			entry.Frames[part] = CFrame.new(at.X, at.Y + (if part % 2 == 0 then breath else 0), at.Z) * offset
		end
		workspace:BulkMoveTo(entry.Parts, entry.Frames, Enum.BulkMoveMode.FireCFrameChanged)
		local away = Vector3.new(at.X - here.X, 0, at.Z - here.Z).Magnitude
		if away < best then
			nearest, best = at, away
		end
	end
	cloud = nearest
	workspace:SetAttribute("RainCloudPosition", nearest)
	rainSource.CFrame = CFrame.new(nearest)
end

local function rainAt(position: Vector3): number
	return if cloud then Weather.RainUnder(cloud, position) else 0
end

local function moveStreaks(dt: number, root: BasePart, scale: number)
	local velocity = root.AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local top = WorldConfig.RunSpeed * WorldConfig.StrollShare * (scale / 4) ^ BodyConfig.SpeedPower
	local from = WeatherConfig.WindFrom
	local running = math.clamp((flat.Magnitude / top - from) / (1 - from), 0, 1)
	local wind = Weather.WindAt(root.Position)
	gust = toward(gust, math.max(running, wind), dt, 0.25)
	local direction = if running >= wind and flat.Magnitude > 1 then flat.Unit else -WeatherConfig.WindWay
	local heading = CFrame.lookAt(root.Position, root.Position + direction)
	for index, streak in streaks do
		if gust < 0.03 then
			streak.Part.Transparency = 1
			continue
		end
		streak.Along += dt * streak.Pace * 1.5
		if streak.Along >= 1 then
			streak.Along %= 1
			local angle = math.random() * math.pi * 2
			local out = scale * (2.4 + math.random() * 1.8)
			streak.Offset = Vector3.new(math.cos(angle) * out, math.abs(math.sin(angle)) * out * 0.8 - scale, 0)
		end
		local depth = (streak.Along - 0.5) * 14 * scale
		streak.Part.CFrame = heading * CFrame.new(streak.Offset + Vector3.new(0, 0, depth))
		streak.Part.Transparency = 1
			- gust * 0.45 * math.sin(streak.Along * math.pi) * (if index % 2 == 0 then 1 else 0.7)
	end
end

local function moveWater(dt: number, root: BasePart, scale: number)
	local at = root.Position
	local surface = WorldConfig.WaterLevel
	-- Below the surface at all means in the lake or the sea: every floor on land is above it
	local feet = at.Y - BodyConfig.StandUnits * scale
	local inWater = feet < surface - 0.5 and at.Y + 2 * scale > surface
	local speed = root.AssemblyLinearVelocity
	local flat = Vector3.new(speed.X, 0, speed.Z).Magnitude
	waterSource.CFrame = CFrame.new(at.X, surface + 0.3, at.Z)
	spray.Rate = if inWater then WeatherConfig.SwimSprayRate * share * math.clamp(flat / 40, 0, 1) else 0
	if inWater and not wasInWater then
		local plunge = math.clamp(-speed.Y / 60, 0.2, 1)
		spray:Emit(math.floor(WeatherConfig.EntrySplash * plunge * share))
		ringWait = 0
	end
	wasInWater = inWater

	ringWait -= dt
	local fresh = inWater and ringWait <= 0
	if fresh then
		ringWait = if flat > 4 then 0.45 else 1.3
	end
	for _, ring in rings do
		ring.Age += dt / 1.8
		if ring.Age >= 1 and fresh then
			fresh = false
			ring.Age = 0
			ring.Part.CFrame = CFrame.new(at.X, surface + 0.1, at.Z) * CFrame.Angles(0, 0, math.pi / 2)
		end
		if ring.Age < 1 then
			local wide = scale * (3 + 7 * ring.Age)
			ring.Part.Size = Vector3.new(0.15, wide, wide)
			-- It comes and goes softly: seen all at once it is a pale plate under the feet
			ring.Part.Transparency = 1 - WeatherConfig.RingStrength * math.sin(math.pi * ring.Age)
		else
			ring.Part.Transparency = 1
		end
	end
end

local function step(dt: number)
	moveClouds(dt)
	night = toward(night, if FieldSky.IsNight() then 1 else 0, dt, 5)
	if townStore and townStore.IsHero() then
		rest()
		return
	end
	resting = false

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character == nil or root == nil or not root:IsA("BasePart") then
		rainSplash.Rate, snow.Rate, fireflies.Rate, spray.Rate = 0, 0, 0, 0
		return
	end
	local stated = character:GetAttribute("BodyScale")
	local scale = if typeof(stated) == "number" then stated else 4
	local at = root.Position
	-- The first flakes fall a little below where it gets cold
	local high = Weather.ColdAt(at + Vector3.new(0, WeatherConfig.SnowBelow, 0))

	wetness = toward(wetness, rainAt(at), dt, 0.6)
	chill = toward(chill, high, dt, 1)
	local ground = at.Y - BodyConfig.StandUnits * scale
	feetSource.CFrame = CFrame.new(at.X, math.max(ground, WorldConfig.WaterLevel) + 0.4, at.Z)
	skySource.CFrame = CFrame.new(at.X, at.Y + 46, at.Z)
	rainSplash.Rate = if wetness > 0.05 then WeatherConfig.RainSplashRate * share * wetness else 0
	snow.Rate = if chill > 0.05 then WeatherConfig.SnowRate * share * chill else 0
	fireflies.Rate = if night > 0.6 and wetness < 0.1 and chill < 0.1 then WeatherConfig.FireflyRate * share else 0
	moveStreaks(dt, root, scale)
	moveWater(dt, root, scale)

	grade.TintColor = rgb(255, 255, 255):Lerp(rgb(204, 216, 255), night):Lerp(rgb(222, 232, 246), wetness * 0.6)
	grade.Saturation = 0.08 - 0.1 * night - 0.12 * wetness - 0.06 * chill
	grade.Brightness = 0.02 * night - 0.02 * wetness + 0.02 * chill
	grade.Contrast = 0.04
end

function WeatherController:Init(controllers: { [string]: any })
	townStore = controllers.TownStore
	share = Settings.Particles()
	Settings.Changed:Connect(function(name: string)
		if name == "Level" then
			share = Settings.Particles()
			rain.Rate = WeatherConfig.RainRate * share
		end
	end)
	folder = Instance.new("Folder")
	folder.Name = "Weather"
	buildCloud()
	buildLocal()
	folder.Parent = workspace
end

function WeatherController:Start()
	RunService.RenderStepped:Connect(step)
end

return WeatherController
