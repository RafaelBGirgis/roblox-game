--!strict
-- What the area Rest adds to the shape of the land: flat ground, peaks, lakes and its own roads
local Types = require(script.Parent.Types)

local Area: Types.Area = {
	Pads = {
		-- The floor of the valley: the avenue, the village under his shoulder, his head and his feet
		{ X = 384, Z = 1088, Y = 26, Radius = 52, Blend = 50 },
		{ X = 320, Z = 1222, Y = 26, Radius = 52, Blend = 40 },
		{ X = 268, Z = 1310, Y = 25, Radius = 34, Blend = 34 },
		{ X = 490, Z = 1268, Y = 25, Radius = 44, Blend = 40 },
		{ X = 560, Z = 1338, Y = 24.5, Radius = 34, Blend = 34 },
		-- Two broad steps by which the road comes down into the valley from the pass
		{ X = 186, Z = 1150, Y = 49, Radius = 16, Blend = 40 },
		{ X = 262, Z = 1106, Y = 36, Radius = 10, Blend = 44 },
		-- The beds of the Runner in the river meadow and of the Rain Caller
		{ X = -46, Z = 1090, Y = 2.5, Radius = 60, Blend = 40 },
		{ X = 124, Z = 1668, Y = 4, Radius = 66, Blend = 44 },
		-- The Digger's shaft, on the height at his side
		{ X = 410, Z = 1524, Y = 75, Radius = 44, Blend = 40 },
	},
	Peaks = {},
	Lakes = {},
	Roads = {
		-- Over the pass into the valley, down the avenue through the circle, and up to his folded arm
		{ { 76, 1190 }, { 186, 1150 }, { 262, 1106 }, { 322, 1080 }, { 372, 1070 } },
		{ { 372, 1070 }, { 390, 1112 }, { 397, 1194 }, { 396, 1240 }, { 392, 1280 } },
		-- Through the village and round the crown of his head back to the crossroads
		{ { 391, 1118 }, { 362, 1146 }, { 338, 1172 }, { 326, 1204 }, { 318, 1238 } },
		{ { 318, 1238 }, { 276, 1258 }, { 222, 1288 }, { 200, 1335 }, { 160, 1400 } },
		-- Past the herbs along his side to his feet, and out to the road east
		{ { 396, 1240 }, { 440, 1262 }, { 490, 1270 }, { 560, 1296 }, { 608, 1338 }, { 612, 1385 } },
		-- To the three who lay down beside him, and to the open hand
		{ { 13, 983 }, { 2, 1080 }, { -26, 1196 } },
		{ { 400, 1415 }, { 424, 1470 }, { 412, 1512 } },
		{ { 224, 1640 }, { 186, 1622 }, { 150, 1610 } },
		{ { 700, 1362 }, { 716, 1300 } },
	},
}

return Area
