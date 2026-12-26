--!strict
-- What the Weeping Fen adds to the shape of the land: the ground the Weeping One kneels on, the Broads (still water south
-- of the road, so that the river has room beside it), the causeways that carry the roads over all that water, and the
-- lanes to his knee, to the clay bank, to the healers' garden, to the drowned tower and along the listening stones.
local Types = require(script.Parent.Types)

local DRY = 1 -- height of a causeway: seven studs over the water

local pads: { Types.Pad } = {
	{ X = -908, Z = 16, Y = 2, Radius = 66, Blend = 32 }, -- under the Weeping One; his knees reach into the lake
	{ X = -1052, Z = 214, Y = 3, Radius = 22, Blend = 40 }, -- behind the village
}

-- Narrow dry ground from { x, z } to { x, z }
local function causeway(points: { { number } })
	for index = 1, #points - 1 do
		local a, b = points[index], points[index + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local count = math.max(1, math.ceil(math.sqrt(dx * dx + dz * dz) / 15))
		for piece = 0, count - 1 do
			local share = piece / count
			table.insert(pads, { X = a[1] + dx * share, Z = a[2] + dz * share, Y = DRY, Radius = 12, Blend = 13 })
		end
	end
end

causeway({ { -1080, 330 }, { -1010, 334 }, { -950, 334 }, { -895, 328 }, { -850, 314 }, { -805, 298 }, { -780, 288 } })
causeway({ { -1200, 448 }, { -1222, 500 }, { -1246, 560 }, { -1266, 625 } })

local Area: Types.Area = {
	Pads = pads,
	Peaks = {},
	Lakes = {
		{ X = -918, Z = 236, Radius = 58, Depth = 11, Shore = 24 }, -- the pool grows south, between village and clay bank
		{ X = -760, Z = 338, Radius = 46, Depth = 10, Shore = 26 }, -- the Broads, from east to west
		{ X = -820, Z = 366, Radius = 54, Depth = 10, Shore = 28 },
		{ X = -892, Z = 392, Radius = 52, Depth = 10, Shore = 28 },
		{ X = -962, Z = 388, Radius = 50, Depth = 10, Shore = 28 },
		{ X = -1024, Z = 384, Radius = 50, Depth = 10, Shore = 28 },
		{ X = -1398, Z = 632, Radius = 52, Depth = 4.4, Shore = 34 }, -- round the drowned tower
	},
	Roads = {
		-- Round the village to the knee of the Weeping One
		{ { -1056, 333 }, { -1052, 250 }, { -1040, 150 }, { -1004, 76 }, { -984, 40 } },
		{ { -1052, 250 }, { -1030, 247 } },
		-- To the clay bank, and over the water to the healers' garden
		{ { -856, 316 }, { -848, 298 } },
		{ { -928, 333 }, { -932, 410 }, { -922, 478 } },
		-- West along the river: the listening stones, the upper garden, the stone foot by the sea
		{ { -1130, 330 }, { -1240, 292 }, { -1330, 268 }, { -1440, 248 }, { -1550, 226 }, { -1600, 130 } },
		{ { -1385, 258 }, { -1392, 200 } },
		-- From the road to the Downs to the drowned tower
		{ { -1284, 680 }, { -1330, 652 }, { -1366, 642 } },
	},
}

return Area
