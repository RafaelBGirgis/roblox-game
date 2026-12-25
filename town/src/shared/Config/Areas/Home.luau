--!strict
-- What the area Home adds to the shape of the land: flat ground, peaks, lakes and its own roads
local Types = require(script.Parent.Types)

local Area: Types.Area = {
	Pads = {},
	Peaks = {
		-- Two wooded shoulders in the north of the Waking Meadow. Old Moss sits before the gap between them.
		-- Low and wide, so that they stay green: steeper ground shows bare rock (RegionConfig.RockSlope).
		{ X = -300, Z = -740, Radius = 280, Height = 80, Ridge = 0.08 },
		{ X = 240, Z = -680, Radius = 280, Height = 80, Ridge = 0.08 },
	},
	Lakes = {},
	Roads = {
		-- The Waking Meadow. Straight to Old Moss's feet; from there past the farm and Firefly Hollow to the northern shore
		{ { 0, -30 }, { 0, -88 } },
		{ { 0, -72 }, { 92, -92 }, { 118, -190 }, { 128, -300 }, { 60, -470 }, { -30, -690 } },
		-- Little Yawn, and through it the path to the woodcutters and the one to the giants' table
		{ { 0, -80 }, { -58, -88 } },
		{ { -58, -88 }, { -100, -52 }, { -170, -96 } },
		{ { -170, -96 }, { -262, -200 }, { -252, -350 } },
		-- To the mine, to the ore and the stone hand, and to the landing stage at the lake
		{ { -18, 26 }, { -62, 28 } },
		{ { 250, 60 }, { 286, -70 }, { 320, -200 } },
		{ { 60, 330 }, { 150, 400 } },
		-- Up to the old keep
		{ { -330, 150 }, { -345, 194 } },
	},
}

return Area
