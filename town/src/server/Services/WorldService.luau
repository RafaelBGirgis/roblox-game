--!strict
-- Builds the overworld and Battle Isle, moves the sun and the rain clouds, and answers what the weather is like at any
-- place. The clouds themselves are drawn by each client (WeatherController) from the `WeatherClock` attribute, with the same rules
-- (Shared/World/Weather), so what players see is what they get.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Destinations = require(ReplicatedStorage.Shared.Destinations)
local DiscoveryConfig = require(ReplicatedStorage.Shared.Config.DiscoveryConfig)
local IslandConfig = require(ReplicatedStorage.Shared.Config.IslandConfig)
local Land = require(ReplicatedStorage.Shared.World.Land)
local MoodConfig = require(ReplicatedStorage.Shared.Config.MoodConfig)
local RegionConfig = require(ReplicatedStorage.Shared.Config.RegionConfig)
local Weather = require(ReplicatedStorage.Shared.World.Weather)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local World = script.Parent.Parent.World
local Discoveries = require(World.Discoveries)
local Ground = require(World.Ground)
local Isle = require(World.Isle)
local Kit = require(World.Kit)
local Layout = require(World.Layout)
local Outcrops = require(World.Outcrops)
local Realms = require(World.Realms)

local TICK = 0.2
local MORNING = 0.06 -- DayTime when a server starts
local DAY_SHARE = 1 - WorldConfig.NightShare

local WorldService = { Priority = 10 }

local dayTime = MORNING -- 0 is sunrise, DAY_SHARE is sunset, 1 is the next sunrise
local clouds: { Vector3 } = {}
local unfinished: { Ground.Square } = {}
local startedAt = os.clock()

-- 0 at night, 1 while the sun is well up
local function daylight(): number
	if dayTime >= DAY_SHARE then
		return 0
	end
	return math.clamp(math.sin(math.pi * dayTime / DAY_SHARE) * 4, 0, 1)
end

local function moveClouds(seconds: number)
	for index = 1, Weather.Clouds do
		clouds[index] = Weather.CloudAt(index, seconds)
	end
	workspace:SetAttribute("WeatherClock", seconds)
end

local function applySky()
	local clock = if dayTime < DAY_SHARE
		then 6 + 12 * dayTime / DAY_SHARE
		else 18 + 12 * (dayTime - DAY_SHARE) / WorldConfig.NightShare
	local light = daylight()
	Lighting.ClockTime = clock % 24
	-- Nights stay blue and readable, never black
	Lighting.OutdoorAmbient = Color3.fromRGB(130, 142, 198):Lerp(Color3.fromRGB(158, 154, 146), light)
	Lighting.Ambient = Color3.fromRGB(98, 106, 152):Lerp(Color3.fromRGB(122, 116, 108), light)
	Lighting.Brightness = 2 + light
	Lighting.ColorShift_Top = Color3.new():Lerp(Color3.fromRGB(52, 32, 6), light)
	workspace:SetAttribute("DayTime", dayTime)
	workspace:SetAttribute("IsNight", dayTime >= DAY_SHARE)
end

local function setUpLighting()
	Lighting.GeographicLatitude = 46 -- a lower sun: long shadows, and light along the ground
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.2
	-- Without a Sky the Atmosphere does nothing at all, and the sky is turquoise
	Instance.new("Sky").Parent = Lighting
	local air = Instance.new("Atmosphere")
	local neutral = MoodConfig.Neutral -- MoodController changes it for each player by area
	air.Density, air.Offset, air.Haze, air.Glare = neutral.Density, neutral.Offset, neutral.Haze, neutral.Glare
	air.Color, air.Decay = neutral.Color, neutral.Decay
	air.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.35
	bloom.Size = 18
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
end

function WorldService:Init(_services: { [string]: any })
	local island = Instance.new("Folder")
	island.Name = "Island"
	unfinished = Ground.Build(island, workspace.Terrain)
	local builders: { [string]: Discoveries.Builder } = {}
	for id, region in RegionConfig.Regions do
		local module = require((World.Regions :: any)[id]) :: any
		module.Build(Kit.Folder(island, id), Kit.Dice(IslandConfig.Seed + region.Order))
		Outcrops.Build(island:FindFirstChild(id) :: Instance, id, Kit.Dice(IslandConfig.Seed + region.Order + 500))
		for place, build in module.Discoveries do
			builders[place] = build
		end
	end
	local gathers = Kit.Folder(island, "Gathers")
	for index, gather in WorldConfig.Gathers do
		local build = require((World.Gather :: any)[gather.Good]) :: any
		build(Kit.Folder(gathers, gather.Good), gather.At, Kit.Dice(IslandConfig.Seed + 100 + index))
	end
	Discoveries.Build(island, builders)
	Realms.Build(Kit.Folder(island, "Realms"))
	Isle.Build(island)
	island.Parent = workspace

	setUpLighting()
	moveClouds(0)
	applySky()
end

function WorldService:Start()
	startedAt = os.clock()
	task.spawn(Ground.Finish, workspace.Terrain, unfinished)
	while true do
		task.wait(TICK)
		local seconds = os.clock() - startedAt
		dayTime = (MORNING + seconds / WorldConfig.DaySeconds) % 1
		moveClouds(seconds)
		applySky()
		Discoveries.Animate(seconds, WorldService:IsNight())
	end
end

-- 1 well under a cloud, thinning out to 0 at its rim.
function WorldService:RainAt(position: Vector3): number
	local rain = 0
	for _, cloud in clouds do
		rain = math.max(rain, Weather.RainUnder(cloud, position))
	end
	return rain
end

function WorldService:SunAt(position: Vector3): number
	return daylight() * (1 - WorldService:RainAt(position))
end

function WorldService:ColdAt(position: Vector3): number
	return Weather.ColdAt(position)
end

-- 0..1: how hard the wind blows on a body that stands still.
function WorldService:WindAt(position: Vector3): number
	return Weather.WindAt(position)
end

-- The good that can be picked up by hand here: a key of TownConfig.Kingdom.Gather.
function WorldService:GatheringAt(position: Vector3): string?
	for _, gather in WorldConfig.Gathers do
		if
			Layout.FlatDistance(position, gather.At) <= WorldConfig.GatherRadius
			and math.abs(position.Y - gather.At.Y) < IslandConfig.DiscoveryAbove
		then
			return gather.Good
		end
	end
	return nil
end

function WorldService:RegionAt(position: Vector3): RegionConfig.RegionId?
	return Land.RegionAt(position.X, position.Z)
end

-- Key of DiscoveryConfig for the place this position is at, if it can be found now, or else the site there (Destinations).
function WorldService:DiscoveryAt(position: Vector3): string?
	local id = Layout.DiscoveryAt(position)
	if id and DiscoveryConfig[id].NightOnly and not WorldService:IsNight() then
		return nil
	end
	return id or Destinations.SiteAt(position)
end

-- Where fighter `index` (1..8, counting round after that) starts on Battle Isle. The position is on the ground: give
-- the frame to BodyService:Teleport, which knows how tall the body is.
function WorldService:IsleSpawn(index: number): CFrame
	return Layout.IsleSpawn(index)
end

-- False for a body that is falling past the edge.
function WorldService:IsOnIsle(position: Vector3): boolean
	return Layout.IsOnIsle(position)
end

function WorldService:IsNight(): boolean
	return dayTime >= DAY_SHARE
end

-- nil where there is no water: on land, and everywhere around and under Battle Isle.
function WorldService:WaterSurfaceAt(position: Vector3): number?
	return Layout.WaterSurfaceAt(position)
end

return WorldService
