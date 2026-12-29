--!strict
-- What one of CavePaths' ladders looks like: wood for a short climb, rope with a peg at the top for a long one.
-- The origin is the ground at its foot, in body units; the wall is towards +Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StyleConfig = require(Shared.Config.StyleConfig)

local CavePaths = require(script.Parent.CavePaths)
local Kit = require(script.Parent.Kit)

local CaveLadders = {}

local at = Kit.At
local LAND = StyleConfig.Land
local HALF = 0.046 -- from the middle to a side
local RUNG_EVERY = 0.052

function CaveLadders.Sketch(ladder: CavePaths.Ladder, level: number): Kit.Sketch
	local b = Kit.Sketch()
	local rope = ladder.Kind == "Rope"
	local tall = ladder.Height + 0.045 -- something to hold on to when stepping off
	local rail = if rope then StyleConfig.Straw:Lerp(LAND.Wood, 0.45) else LAND.WoodLight
	-- From afar one narrow board
	b:Block(HALF * 1.7, tall, 0.012, at(0, tall / 2, 0), rail:Lerp(LAND.Wood, 0.3), { Level = 1, Until = 2 })
	local thick = if rope then 0.012 else 0.018
	for _, side in { -1, 1 } do
		b:Block(thick, tall, thick, at(side * HALF, tall / 2, 0), rail, { Level = 3 })
	end
	local rungs = math.floor(ladder.Height / RUNG_EVERY)
	for i = 1, rungs do
		-- Seen from further away every second one will do; a little crooked, as somebody made them in a hurry
		local tilt = (Kit.Hash(ladder.Key + i) - 0.5) * 9
		b:Block(
			HALF * 2 + 0.012,
			0.013,
			0.016,
			at(0, (i - 0.4) * RUNG_EVERY, -0.003, 0, 0, tilt),
			LAND.Path,
			{ Level = if i % 2 == 1 then 3 else 4 }
		)
	end
	if rope then
		b:Block(HALF * 2 + 0.05, 0.022, 0.024, at(0, tall, 0.004), LAND.Wood, { Level = 3 })
	end
	Kit.Reduce(b, level)
	return b
end

return table.freeze(CaveLadders)
