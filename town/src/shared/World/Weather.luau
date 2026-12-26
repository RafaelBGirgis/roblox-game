--!strict
-- The weather of the overworld as numbers, the same for server and clients. `seconds` is the workspace attribute
-- WeatherClock, which WorldService moves on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IslandConfig = require(Shared.Config.IslandConfig)
local Land = require(script.Parent.Land)
local WorldConfig = require(Shared.Config.WorldConfig)

local HIGHEST = 1000 -- the Deep is above this, and has no weather
local WIND = 0.85 -- on the Windy Downs, and on high summits

local Weather = { Clouds = 1 + #WorldConfig.MoreClouds }

-- The middle of a cloud's belly.
function Weather.CloudAt(index: number, seconds: number): Vector3
	local cloud = if index == 1 then WorldConfig.RainValley else WorldConfig.MoreClouds[index - 1]
	local angle = seconds / cloud.DriftSeconds * math.pi * 2 + (index - 1) * 1.7
	return cloud.Center
		+ Vector3.new(
			math.cos(angle) * cloud.DriftRadius,
			WorldConfig.RainValley.CloudHeight,
			math.sin(angle) * cloud.DriftRadius
		)
end

-- 1 well under the cloud, thinning out to 0 at its rim.
function Weather.RainUnder(cloud: Vector3, position: Vector3): number
	if position.Y > cloud.Y then
		return 0
	end
	local x, z = position.X - cloud.X, position.Z - cloud.Z
	local inside = 1 - math.sqrt(x * x + z * z) / WorldConfig.RainValley.CloudRadius
	return math.clamp(inside / IslandConfig.RainFade, 0, 1)
end

-- 0 below the snow, 1 high up in it.
function Weather.ColdAt(position: Vector3): number
	if position.Y > HIGHEST or not Land.IsInside(position.X, position.Z) then
		return 0
	end
	return math.clamp((position.Y - WorldConfig.Mountain.ColdFrom) / IslandConfig.ColdFull, 0, 1)
end

-- How hard the wind blows on a body that stands still.
function Weather.WindAt(position: Vector3): number
	if position.Y > HIGHEST or not Land.IsInside(position.X, position.Z) then
		return 0
	elseif Land.RegionAt(position.X, position.Z) == "Downs" then
		return WIND * math.clamp(0.45 + position.Y / 160, 0, 1)
	end
	return WIND * math.clamp((position.Y - 230) / 150, 0, 1)
end

return table.freeze(Weather)
