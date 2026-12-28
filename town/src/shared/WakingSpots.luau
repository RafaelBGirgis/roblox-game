--!strict
-- Where golems get up in the Waking Meadow, so that grown ones don't stand in each other.
local TownConfig = require(script.Parent.Config.TownConfig)
local TravelConfig = require(script.Parent.Config.TravelConfig)
local WorldConfig = require(script.Parent.Config.WorldConfig)

export type Standing = { X: number, Z: number, Scale: number }

local FULL = TownConfig.Tiers[#TownConfig.Tiers].Scale

local WakingSpots = {}

-- How far apart two golems stand whose arms don't touch.
function WakingSpots.Apart(scale: number, other: number): number
	return (scale + other) * TravelConfig.Arms.Half + TravelConfig.Room
end

-- `x`, `z` if nobody stands there, or else the first of WorldConfig.WakingSpots that is free. A golem often gets up before
-- its save has come and grows where it stands, so everybody counts as full-grown at first. Only when no such place is left,
-- the sizes of now count. In a full meadow golems have to stand close.
function WakingSpots.Pick(x: number, z: number, scale: number, others: { Standing }): (number, number)
	for _, least in { FULL, 0 } do
		local function isFree(atX: number, atZ: number): boolean
			for _, other in others do
				local apart = WakingSpots.Apart(math.max(scale, least), math.max(other.Scale, least))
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
	end
	return x, z
end

return table.freeze(WakingSpots)
