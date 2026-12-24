--!strict
-- Builds the island and Battle Isle, moves the sun and the rain cloud, and answers what the weather is like at any place.
-- The cloud itself is drawn by each client (WeatherController) at the `RainCloudPosition` attribute, with the same
-- radius that RainAt uses, so what players see is what they get.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DiscoveryConfig = require(ReplicatedStorage.Shared.Config.DiscoveryConfig)
local IslandConfig = require(ReplicatedStorage.Shared.Config.IslandConfig)
local Types = require(ReplicatedStorage.Shared.Types)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local World = script.Parent.Parent.World
local Discoveries = require(World.Discoveries)
local Ground = require(World.Ground)
local Isle = require(World.Isle)
local Layout = require(World.Layout)
local Mountain = require(World.Mountain)
local Nature = require(World.Nature)
local Roads = require(World.Roads)
local Ruins = require(World.Ruins)

local TICK = 0.2
local MORNING = 0.06 -- DayTime when a server starts
local DAY_SHARE = 1 - WorldConfig.NightShare

local WorldService = { Priority = 10 }

local dayTime = MORNING -- 0 is sunrise, DAY_SHARE is sunset, 1 is the next sunrise
local cloud = Vector3.zero
local startedAt = os.clock()

-- 0 at night, 1 while the sun is well up
local function daylight(): number
	if dayTime >= DAY_SHARE then
		return 0
	end
	return math.clamp(math.sin(math.pi * dayTime / DAY_SHARE) * 4, 0, 1)
end

local function moveCloud(seconds: number)
	local valley = WorldConfig.RainValley
	local angle = seconds / valley.DriftSeconds * math.pi * 2
	cloud = valley.Center
		+ Vector3.new(math.cos(angle) * valley.DriftRadius, valley.CloudHeight, math.sin(angle) * valley.DriftRadius)
	workspace:SetAttribute("RainCloudPosition", cloud)
end

local function applySky()
	local clock = if dayTime < DAY_SHARE
		then 6 + 12 * dayTime / DAY_SHARE
		else 18 + 12 * (dayTime - DAY_SHARE) / WorldConfig.NightShare
	local light = daylight()
	Lighting.ClockTime = clock % 24
	-- Nights stay blue and readable, never black
	Lighting.OutdoorAmbient = Color3.fromRGB(116, 128, 188):Lerp(Color3.fromRGB(150, 146, 138), light)
	Lighting.Ambient = Color3.fromRGB(86, 92, 138):Lerp(Color3.fromRGB(104, 98, 92), light)
	Lighting.Brightness = 1.2 + 1.5 * light
	workspace:SetAttribute("DayTime", dayTime)
	workspace:SetAttribute("IsNight", dayTime >= DAY_SHARE)
end

local function setUpLighting()
	Lighting.GeographicLatitude = 28
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.4
	Lighting.EnvironmentSpecularScale = 0.2
	Lighting.ColorShift_Top = Color3.fromRGB(46, 34, 14)
	local air = Instance.new("Atmosphere")
	air.Density = 0.22
	air.Offset = 0.1
	air.Color = Color3.fromRGB(214, 232, 246)
	air.Decay = Color3.fromRGB(150, 176, 206)
	air.Glare = 0.1
	air.Haze = 1.2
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
	Ground.Build(island)
	Mountain.Build(island)
	Nature.Build(island)
	Roads.Build(island)
	Ruins.Build(island)
	Discoveries.Build(island)
	Isle.Build(island)
	island.Parent = workspace
	Ground.FillWater(workspace.Terrain)

	setUpLighting()
	moveCloud(0)
	applySky()
end

function WorldService:Start()
	startedAt = os.clock()
	while true do
		task.wait(TICK)
		local seconds = os.clock() - startedAt
		dayTime = (MORNING + seconds / WorldConfig.DaySeconds) % 1
		moveCloud(seconds)
		applySky()
		Discoveries.Animate(seconds, WorldService:IsNight())
	end
end

-- 1 well under the cloud, thinning out to 0 at its rim.
function WorldService:RainAt(position: Vector3): number
	if position.Y > cloud.Y then
		return 0
	end
	local radius = WorldConfig.RainValley.CloudRadius
	local inside = 1 - Layout.FlatDistance(position, cloud) / radius
	return math.clamp(inside / IslandConfig.RainFade, 0, 1)
end

function WorldService:SunAt(position: Vector3): number
	return daylight() * (1 - WorldService:RainAt(position))
end

function WorldService:ColdAt(position: Vector3): number
	local mountain = WorldConfig.Mountain
	if Layout.FlatDistance(position, mountain.Center) > mountain.Radius then
		return 0
	end
	return math.clamp((position.Y - mountain.ColdFrom) / IslandConfig.Mountain.ColdFull, 0, 1)
end

function WorldService:GatheringAt(position: Vector3): Types.ResourceId?
	for _, center in WorldConfig.Groves do
		if Layout.FlatDistance(position, center) <= WorldConfig.GatherRadius then
			return "Wood"
		end
	end
	for _, center in WorldConfig.Outcrops do
		if Layout.FlatDistance(position, center) <= WorldConfig.GatherRadius then
			return "Ore"
		end
	end
	return nil
end

-- Key of DiscoveryConfig for the place this position is at, if it can be found now.
function WorldService:DiscoveryAt(position: Vector3): string?
	local id = Layout.DiscoveryAt(position)
	if id and DiscoveryConfig[id].NightOnly and not WorldService:IsNight() then
		return nil
	end
	return id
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
