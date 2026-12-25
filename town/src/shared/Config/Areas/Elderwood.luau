--!strict
-- What the area Elderwood adds to the shape of the land: flat ground, peaks, lakes and its own roads
local Types = require(script.Parent.Types)

local Area: Types.Area = {
	Pads = {
		{ X = 1425, Z = 1690, Y = 1.5, Radius = 41, Blend = 22 }, -- Rootfold, between his feet
		{ X = 1522, Z = 1696, Y = 1.5, Radius = 72, Blend = 44 }, -- the niche in the hill where the Rooted One sits
		{ X = 1460, Z = 1782, Y = 1.8, Radius = 30, Blend = 24 }, -- under his open hand
		{ X = 1402, Z = 1768, Y = 1.8, Radius = 34, Blend = 20 }, -- the saw pit
	},
	Peaks = {
		-- The hill he leans on goes on behind his back
		{ X = 1712, Z = 1700, Radius = 185, Height = 74, Ridge = 0.2 },
	},
	Lakes = {},
	Roads = {
		-- From the bridge through the village and between his feet, up to the stones before his lap
		{ { 1380, 1700 }, { 1424, 1691 }, { 1470, 1689 }, { 1500, 1689 } },
		-- To the saw pit and the woodcutters' grove
		{ { 1396, 1697 }, { 1399, 1730 }, { 1394, 1768 }, { 1404, 1812 } },
		-- On this side of the brook: the waystone, and the mushroom pickers' hollow
		{ { 1306, 1628 }, { 1292, 1668 }, { 1288, 1712 }, { 1254, 1762 } },
		-- Round the lake to the First Tree
		{ { 1262, 1582 }, { 1294, 1548 }, { 1340, 1510 }, { 1400, 1480 }, { 1460, 1466 }, { 1494, 1446 } },
		-- To the Pale Ring
		{ { 1238, 1950 }, { 1206, 1950 } },
	},
}

return Area
