--!strict
-- The endless depths from the town's side (DEEP.md, "Endless depths"): how deep it has ever been, where a party may start,
-- and what the landmarks behind it are worth. Pure functions; the floors themselves are Config/Deep/Floors.
local Shared = script.Parent.Parent
local DeepConfig = require(Shared.Config.DeepConfig)
local EndlessConfig = require(Shared.Config.Deep.Endless)
local PartyConfig = require(Shared.Config.PartyConfig)

local LEVELS = #DeepConfig.Levels
local BLOCK = EndlessConfig.Block

local Endless = {
	First = LEVELS + 1,
}

function Endless.IsFloor(number: number): boolean
	return number > LEVELS
end

-- Whether it is the last of its block, with two guardians.
function Endless.IsLandmark(number: number): boolean
	return number > LEVELS and (number - LEVELS) % BLOCK == 0
end

-- The landmarks behind somebody whose record is `depth`.
function Endless.Marks(depth: number): number
	return math.max(0, depth - Endless.First) // BLOCK
end

-- The deepest floor a party may start on, or nil: the first one behind a landmark, once somebody has stood there.
function Endless.Start(depth: number): number?
	return if depth < Endless.First then nil else Endless.First + Endless.Marks(depth) * BLOCK
end

function Endless.MayStart(depth: number, number: number): boolean
	return number >= Endless.First and number <= depth and (number - Endless.First) % BLOCK == 0
end

-- How strong a party should be on a level or a floor, in the measure of PartyConfig.Depths.
function Endless.Need(number: number): number
	local depth = PartyConfig.Depths[math.min(number, LEVELS)]
	return depth.Need * EndlessConfig.Need ^ math.max(0, number - LEVELS)
end

return table.freeze(Endless)
