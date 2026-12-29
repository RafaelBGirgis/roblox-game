--!strict
-- What the area RedSteps adds to the shape of the land: the ledge on which the Ember sits, three terraces for the clay
-- village at his feet, and a road that climbs from the gorge past him in easy bends (the steps themselves are too steep
-- to walk). The roads are flattened here, bit by bit, and painted by Shared/World/Land.
local Types = require(script.Parent.Types)

local Pads: { Types.Pad } = {
	{ X = -893, Z = 2432, Y = 42, Radius = 32, Blend = 22 }, -- a pit beside the road, filled up
	{ X = -1026, Z = 2392, Y = 42, Radius = 52, Blend = 20 }, -- under the Ember and before his feet
	{ X = -975, Z = 2445, Y = 42, Radius = 26, Blend = 16 },
	{ X = -1000, Z = 2546, Y = 6, Radius = 26, Blend = 18 }, -- the smelter's yard at the shore
	{ X = -1142, Z = 2538, Y = 8, Radius = 28, Blend = 24 }, -- where the great block of coal lies
	{ X = -846, Z = 2738, Y = 8, Radius = 34, Blend = 30 }, -- the brickyard
}

-- Terraces of the village, from the shore up: middle, height; each runs along the slope
for _, row in { { -896, 2525, 8 }, { -908, 2504, 24 }, { -921, 2482, 40.5 } } do
	for step = -2, 2 do
		table.insert(Pads, { X = row[1] - step * 11.5, Z = row[2] + step * 6.5, Y = row[3], Radius = 9, Blend = 9 })
	end
end

-- Ways: x, z and the height of the road there. A pad about every 7 studs makes the slope between two points even.
local function way(points: { { number } }, radius: number, blend: number)
	for index = 1, #points - 1 do
		local a, b = points[index], points[index + 1]
		local count = math.max(1, math.floor(math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) / 7 + 0.5))
		for step = 0, if index == #points - 1 then count else count - 1 do
			local share = step / count
			table.insert(Pads, {
				X = a[1] + (b[1] - a[1]) * share,
				Z = a[2] + (b[2] - a[2]) * share,
				Y = a[3] + (b[3] - a[3]) * share,
				Radius = radius,
				Blend = blend,
			})
		end
	end
end

local DOWN = { { -921, 2330, 76 }, { -906, 2362, 66 }, { -897, 2398, 49 }, { -897, 2418, 42 } }
local LANE = { { -960, 2470, 42 }, { -984, 2486, 36 }, { -986, 2508, 25 }, { -966, 2532, 13 }, { -940, 2546, 7 } }
local BANK = { { -866, 2604, 6 }, { -842, 2614, 16 }, { -818, 2628, 28 }, { -788, 2638, 40 } }
local WEST = { { -1070, 2452, 42 }, { -1102, 2440, 50 }, { -1134, 2422, 64 }, { -1162, 2408, 76 } }
local EAST = { { -712, 2636, 42 }, { -690, 2618, 52 }, { -672, 2592, 66 }, { -660, 2568, 76 } }
for _, line in { DOWN, LANE, BANK, WEST, EAST } do
	way(line, 9, 14)
end

local Area: Types.Area = {
	Pads = Pads,
	Peaks = {},
	Lakes = {},
	Roads = {
		-- From the end of the old road down past the Ember's shoulder to his feet, and by the lane to the shore and the bridge
		{
			{ -920, 2350 },
			{ -906, 2364 },
			{ -897, 2398 },
			{ -900, 2432 },
			{ -926, 2456 },
			{ -960, 2470 },
			{ -984, 2486 },
			{ -986, 2508 },
			{ -966, 2532 },
			{ -940, 2546 },
			{ -905, 2551 },
			{ -866, 2604 },
			{ -842, 2614 },
			{ -818, 2628 },
			{ -788, 2638 },
			{ -748, 2640 },
		},
		{ { -748, 2640 }, { -712, 2636 }, { -690, 2618 }, { -672, 2592 }, { -660, 2568 }, { -648, 2530 } }, -- to the giants' gate
		{ { -648, 2530 }, { -634, 2470 }, { -668, 2428 } }, -- and on to the ore
		{ { -960, 2470 }, { -1010, 2466 }, { -1070, 2452 }, { -1102, 2440 }, { -1134, 2422 }, { -1180, 2404 } }, -- to the giants' hearth
		{ { -966, 2532 }, { -1000, 2552 }, { -1052, 2556 } }, -- smelter and coal
		{ { -866, 2604 }, { -880, 2640 }, { -868, 2690 }, { -852, 2716 } }, -- clay pit and brickyard
	},
}

return Area
