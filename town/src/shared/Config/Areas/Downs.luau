--!strict
-- What the Windy Downs add to the shape of the land: the long bank the Breathing One lies on, the shelf of the village
-- below his hand, and the lanes between them. The road from the fen comes down east of him, see RegionConfig.Roads.
local Types = require(script.Parent.Types)

local LIES = 68 -- height of the bank

local Area: Types.Area = {
	Pads = {
		-- Under the Breathing One, from his feet to the elbow under his head
		{ X = -1524, Z = 1278, Y = LIES, Radius = 44, Blend = 46 },
		{ X = -1458, Z = 1280, Y = LIES, Radius = 48, Blend = 42 },
		{ X = -1390, Z = 1280, Y = LIES, Radius = 48, Blend = 42 },
		{ X = -1324, Z = 1280, Y = LIES, Radius = 48, Blend = 42 },
		{ X = -1264, Z = 1280, Y = LIES, Radius = 46, Blend = 46 },
		-- Before his face, where one sits down with him
		{ X = -1270, Z = 1362, Y = 60, Radius = 26, Blend = 30 },
		-- The threshing floor
		{ X = -1398, Z = 1548, Y = 44, Radius = 28, Blend = 30 },
		-- The village
		{ X = -1398, Z = 1398, Y = 50, Radius = 40, Blend = 34 },
	},

	Peaks = {},
	Lakes = {},
	Roads = {
		-- Through the village, and on past his feet to the mill hill
		{ { -1330, 1400 }, { -1398, 1404 } },
		{ { -1398, 1404 }, { -1470, 1398 }, { -1540, 1372 }, { -1600, 1330 } },
		-- Up to his face
		{ { -1312, 1404 }, { -1280, 1386 } },
	},
}

return Area
