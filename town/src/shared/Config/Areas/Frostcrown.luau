--!strict
-- What the area Frostcrown adds to the shape of the land: a shelf in the foot of the mountain where the Snowed-in One lies on his
-- arm with the village under his hand, the way to the gem mine at his wrist, and the way along the river to the road house.
local Types = require(script.Parent.Types)

local Area: Types.Area = {
	Pads = {
		{ X = 735, Z = 137, Y = 14, Radius = 44, Blend = 45 }, -- Rimehollow
		{ X = 796, Z = 112, Y = 14, Radius = 38, Blend = 38 }, -- the hollow under his hand
		{ X = 778, Z = 28, Y = 14, Radius = 38, Blend = 46 }, -- under his arm
		{ X = 772, Z = -34, Y = 14, Radius = 44, Blend = 50 },
		{ X = 898, Z = 226, Y = 12, Radius = 38, Blend = 40 }, -- the road house
	},
	Peaks = {},
	Lakes = {},
	Roads = {
		-- From the highroad past Hoarhold's wall to the mine, and on to the old shafts
		{ { 703, 192 }, { 697, 150 }, { 699, 104 }, { 702, 60 }, { 714, 34 }, { 740, 26 } },
		{ { 702, 60 }, { 668, 26 }, { 656, -40 }, { 622, -96 } },
		-- Along the foot of the mountain to the ore and the road house
		{ { 703, 192 }, { 732, 216 }, { 800, 228 }, { 890, 228 } },
	},
}

return Area
