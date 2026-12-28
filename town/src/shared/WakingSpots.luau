--!strict
-- Where golems get up in the Waking Meadow, so that grown ones don't stand in each other.
local TravelConfig = require(script.Parent.Config.TravelConfig)
local WorldConfig = require(script.Parent.Config.WorldConfig)

export type Standing = { X: number, Z: number, Scale: number }

local WakingSpots = {}

-- How far apart two golems stand whose arms don't touch.
function WakingSpots.Apart(scale: number, other: number): number
	return (scale + other) * TravelConfig.Arms.Half + TravelConfig.Room
end

-- `x`, `z` if nobody stands there, or else the first of WorldConfig.WakingSpots that is free. In a full meadow golems
-- have to stand close.
function WakingSpots.Pick(x: number, z: number, scale: number, others: { Standing }): (number, number)
	local function isFree(atX: number, atZ: number): boolean
		for _, other in others do
			local apart = WakingSpots.Apart(scale, other.Scale)
			if (other.X - atX) ^ 2 + (other.Z - atZ) ^ 2 < apart * apart then
				return false
			end
		end
		return true
	end
	if isFree(x, z) then
		return x, z
	end
	for _, spot in WorldConfig.WakingSpots do
		if isFree(spot[1], spot[2]) then
			return spot[1], spot[2]
		end
	end
	return x, z
end

return table.freeze(WakingSpots)
