--!strict
-- Windy Downs. Build makes what stands all over the region, Discoveries what stands at its places in DiscoveryConfig.
local World = script.Parent.Parent
local DownsScenes = require(World.Places.DownsScenes)
local DownsFields = require(World.Places.DownsFields)
local DownsThings = require(World.Places.DownsThings)
local Field = require(World.Field)
local GiantThings = require(World.Places.GiantThings)
local Kit = require(World.Kit)
local Models = require(game:GetService("ReplicatedStorage").Shared.Models)

local SET = "WorldDowns"
local WALL_LONG = 20 -- of the models DryWall and WallGap
local WALL_TINTS = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 250, 238) }

local RIDGE_FROM = 58 -- how high a mill of the second skyline stands
local MILL = { X = -1562, Z = 1090 } -- the giant one
local CHALK_AT = { X = -1664, Z = 1584, Size = 1.12 } -- between the feet of the figure, on a slope that looks north

local FIELDS: { DownsFields.Patch } = {
	{ X = -1462, Z = 1478, Turn = 0.3, Rows = 5, Long = 78, Crop = 1 },
	{ X = -1392, Z = 1532, Turn = 0.36, Rows = 4, Long = 60, Crop = 2 },
	{ X = -1506, Z = 1556, Turn = 0.2, Rows = 5, Long = 66, Crop = 3, Poplars = true },
	{ X = -1130, Z = 1560, Turn = -0.5, Rows = 6, Long = 84, Crop = 2, Poplars = true },
	{ X = -910, Z = 1580, Turn = 0.9, Rows = 6, Long = 92, Crop = 1 },
	{ X = -1010, Z = 1130, Turn = -0.2, Rows = 5, Long = 80, Crop = 3, Poplars = true },
	-- Broad ones on the middle hills, to be seen from the mill
	{ X = -1262, Z = 1318, Turn = 0.75, Rows = 8, Long = 120, Crop = 1, Poplars = true },
	{ X = -1180, Z = 1470, Turn = -0.3, Rows = 7, Long = 100, Crop = 3 },
	{ X = -1560, Z = 1262, Turn = 0.1, Rows = 7, Long = 104, Crop = 2, Poplars = true },
	-- And where the land was empty
	{ X = -1300, Z = 1140, Turn = 0.5, Rows = 6, Long = 96, Crop = 1 },
	{ X = -1040, Z = 1420, Turn = 1.2, Rows = 5, Long = 84, Crop = 2, Poplars = true },
	{ X = -1330, Z = 1590, Turn = -0.15, Rows = 5, Long = 88, Crop = 3 },
}

-- Poplars in lines where no field is: along the old cart ways
local WINDBREAKS = {
	{ -1340, 1400, -1300, 1480 },
	{ -1080, 1280, -1000, 1262 },
	{ -1480, 1130, -1440, 1196 },
	{ -1250, 1640, -1170, 1650 },
	{ -820, 1400, -800, 1470 },
}

-- Dry-stone walls, from bend to bend
local WALLS = {
	{ { -1516, 1432 }, { -1470, 1428 }, { -1424, 1446 }, { -1376, 1486 }, { -1358, 1530 }, { -1372, 1566 } },
	{ { -1530, 1520 }, { -1490, 1514 }, { -1440, 1524 } },
	{ { -1420, 1180 }, { -1390, 1230 }, { -1380, 1290 }, { -1410, 1340 }, { -1470, 1370 } },
	{ { -1230, 1230 }, { -1190, 1290 }, { -1200, 1350 } },
	{ { -1050, 1220 }, { -990, 1200 }, { -930, 1180 }, { -890, 1130 } },
	{ { -1010, 1340 }, { -960, 1300 }, { -900, 1310 }, { -850, 1290 } },
	{ { -1450, 900 }, { -1400, 930 }, { -1370, 980 } },
}

local SMALL_MILLS = {
	{ -1396, 1000, 16 },
	{ -1448, 1296, 14 },
	{ -1352, 1248, 18 },
	{ -906, 1292, 19 },
	{ -872, 1326, 14 },
	{ -746, 1486, 18 },
	{ -1640, 1770, 19 },
	{ -1330, 1704, 15 },
}

local HAMLETS = { { -1372, 1262 }, { -896, 1258 }, { -1312, 1712 }, { -760, 1470 } }

-- Only a few stand still: the sheep that run from a golem are client/Life/Downs
local FLOCKS = { { -1530, 1392 } }
local SCARECROW = { -1432, 1500 }
local KITE_DAY = { -948, 1236 }
local SHEARING = { -1228, 1012 }

-- A frame on the ground halfway from one place to another that looks at the second, and how far they are apart.
local function between(ax: number, az: number, bx: number, bz: number): (CFrame, number)
	local a, b = Field.At(ax, az), Field.At(bx, bz)
	local up = Field.Frame((ax + bx) / 2, (az + bz) / 2, 0).UpVector
	return CFrame.lookAt((a + b) / 2, b, up), (b - a).Magnitude
end

-- A golem running after its kite, 170 studs from toe to kite, drawn with chalk on the hillside.
local function chalkFigure(folder: Instance)
	local lines = {
		{ { -10, 88 }, { 10, 88 }, { 11, 106 }, { -9, 107 }, { -10, 88 } },
		{ { -15, 42 }, { 15, 42 }, { 22, 82 }, { -20, 83 }, { -15, 42 } },
		{ { -20, 80 }, { -42, 66 }, { -34, 48 } },
		{ { 22, 80 }, { 42, 92 }, { 50, 112 } },
		{ { -10, 42 }, { -20, 20 }, { -44, 12 }, { -48, 20 } },
		{ { 10, 42 }, { 26, 22 }, { 16, 0 }, { 28, -3 } },
		{ { 50, 112 }, { 62, 126 }, { 76, 128 } },
		{ { 76, 128 }, { 92, 118 }, { 100, 140 }, { 84, 148 }, { 76, 128 } },
	}
	local function place(point: { number }): (number, number)
		-- Whoever looks at the slope looks south, so left is east: that is where he runs
		return CHALK_AT.X + point[1] * CHALK_AT.Size, CHALK_AT.Z + point[2] * CHALK_AT.Size
	end
	for _, line in lines do
		for index = 1, #line - 1 do
			local ax, az = place(line[index])
			local bx, bz = place(line[index + 1])
			local pieces = math.max(1, math.floor(math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2) / 12 + 0.5))
			for piece = 0, pieces - 1 do
				local from, to = piece / pieces, (piece + 1) / pieces
				local frame, long =
					between(ax + (bx - ax) * from, az + (bz - az) * from, ax + (bx - ax) * to, az + (bz - az) * to)
				Models.Place(folder, SET, "ChalkStroke", frame, Vector3.new(1, 1, long / 12), { Name = "Chalk" })
			end
		end
	end
	-- Two eyes and a door in his belly: round enough when two strokes lie across each other
	for _, dot in { { -4, 98, 2.2 }, { 5, 98, 2.2 }, { 1, 64, 6 } } do
		local x, z = place(dot)
		for turn = 0, 1 do
			Models.Place(
				folder,
				SET,
				"ChalkStroke",
				Field.Frame(x, z, turn * math.pi / 4),
				Vector3.new(dot[3] / 2.9, 1 + turn * 0.1, dot[3] / 7.4),
				{ Name = "Chalk" }
			)
		end
	end
end

local function wall(folder: Instance, line: { { number } }, dice: Kit.Dice)
	for index = 1, #line - 1 do
		local a, b = line[index], line[index + 1]
		local long = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		local pieces = math.max(1, math.floor(long / WALL_LONG + 0.5))
		for piece = 0, pieces - 1 do
			local from, to = piece / pieces, (piece + 1) / pieces
			local ax, az = a[1] + (b[1] - a[1]) * from, a[2] + (b[2] - a[2]) * from
			local bx, bz = a[1] + (b[1] - a[1]) * to, a[2] + (b[2] - a[2]) * to
			-- Here and there it has fallen down, and roads go through
			local fallen = dice.Range(0, 1) < 0.18
			if Field.IsFree((ax + bx) / 2, (az + bz) / 2, 8) then
				local frame, far = between(ax, az, bx, bz)
				Models.Place(
					folder,
					SET,
					if fallen then "WallGap" else "DryWall",
					frame,
					Vector3.new(1.1, dice.Range(1, 1.25), far / WALL_LONG),
					{ Name = "Wall", Shadow = true, Tint = dice.Pick(WALL_TINTS) }
				)
			end
		end
	end
end

local function flock(folder: Instance, x: number, z: number, count: number, dice: Kit.Dice)
	local way = dice.Range(0, 6)
	for index = 1, count do
		local angle, out = index * 2.4, 4.6 * math.sqrt(index) * dice.Range(0.9, 1.3)
		local sx, sz = x + math.cos(angle) * out * 1.5, z + math.sin(angle) * out
		if Field.IsFree(sx, sz, 3) then
			DownsThings.Sheep(folder, Field.Frame(sx, sz, way + dice.Range(-0.7, 0.7)), dice.Range(0.85, 1.35), dice)
		end
	end
end

local function away(at: Vector3, spots: { { number } }, distance: number): boolean
	for _, spot in spots do
		if (at.X - spot[1]) ^ 2 + (at.Z - spot[2]) ^ 2 < distance * distance then
			return false
		end
	end
	return true
end

local Downs = {}

function Downs.Build(folder: Folder, dice: Kit.Dice)
	DownsThings.GiantMill(Field.Landmark(folder, "GiantMill"), Field.At(MILL.X, MILL.Z))
	chalkFigure(Kit.Folder(folder, "ChalkFigure"))

	local farms = Kit.Folder(folder, "Farms")
	local grown: DownsFields.Taken = { Grain = {}, Hedges = {} }
	for _, field in FIELDS do
		DownsFields.Grain(farms, field, grown, dice)
	end
	for _, line in WALLS do
		wall(farms, line, dice)
	end
	for index, mill in SMALL_MILLS do
		DownsThings.SmallMill(farms, Field.At(mill[1], mill[2]), mill[3], index * 0.5, dice)
	end
	for _, line in WINDBREAKS do
		DownsFields.Windbreak(farms, line[1], line[2], line[3], line[4], dice)
	end
	for _, spot in HAMLETS do
		for house = 1, 4 do
			local angle, out = house * 1.9 + spot[1], 5 + house * 2.6
			local x, z = spot[1] + math.cos(angle) * out, spot[2] + math.sin(angle) * out
			DownsThings.House(farms, Field.Frame(x, z, dice.Range(0, 6), 0), dice.Range(4, 5.6), dice)
		end
	end
	for _, spot in FLOCKS do
		flock(farms, spot[1], spot[2], math.floor(dice.Range(4, 8)), dice)
	end

	-- What the wind plays with, along the roads
	local side = 1
	Field.AlongRoads("Downs", 118, function(at, way)
		side = -side
		local x, z = at.X - way.Z * 13 * side, at.Z + way.X * 13 * side
		if not Field.IsFree(x, z, 2) then
			return
		elseif side == 1 then
			DownsThings.Flag(farms, Field.At(x, z), dice.Range(14, 20), dice)
		else
			DownsThings.WindSock(farms, Field.At(x, z), dice.Range(15, 20))
		end
	end)

	local scenes = Kit.Folder(folder, "Scenes")
	DownsScenes.Scarecrow(scenes, Field.At(SCARECROW[1], SCARECROW[2]))
	DownsScenes.KiteDay(scenes, KITE_DAY[1], KITE_DAY[2], dice)
	DownsScenes.ShearingPen(scenes, SHEARING[1], SHEARING[2], dice)

	local wild = Kit.Folder(folder, "Wild")
	local taken = {
		{ MILL.X, MILL.Z },
		{ CHALK_AT.X, CHALK_AT.Z + 40 },
		{ CHALK_AT.X - 40, CHALK_AT.Z + 110 },
		SCARECROW,
		KITE_DAY,
		SHEARING,
	}
	for _, field in FIELDS do
		-- Long fields take two rounds
		local reach = math.max(0, field.Long / 2 - 30)
		for _, along in { -reach, reach } do
			table.insert(taken, { field.X + math.cos(field.Turn) * along, field.Z + math.sin(field.Turn) * along })
		end
	end
	-- A second skyline: mills of the tiny people on the high backs, taller than those by the hamlets
	local ridge: { { number } } = {}
	Field.Scatter("Downs", dice, { Apart = 96, Radius = 14, Slope = 0.3, From = RIDGE_FROM }, function(at)
		if #ridge < 7 and away(at, taken, 96) and away(at, ridge, 210) and away(at, SMALL_MILLS, 120) then
			DownsThings.SmallMill(farms, at, dice.Range(24, 32), #ridge * 0.4, dice)
			table.insert(taken, { at.X, at.Z })
			table.insert(ridge, { at.X, at.Z })
		end
	end)
	-- Wind harps of the giants, on high ground where the wind is best
	local harps: { { number } } = {}
	Field.Scatter("Downs", dice, { Apart = 170, Radius = 34, Slope = 0.2, From = 40 }, function(at)
		if #harps < 3 and away(at, taken, 110) and away(at, harps, 380) then
			DownsScenes.Harp(scenes, at, dice)
			table.insert(taken, { at.X, at.Z })
			table.insert(harps, { at.X, at.Z })
		end
	end)
	Field.Scatter("Downs", dice, { Apart = 185, Radius = 16, Slope = 0.45, From = 6, Most = 15 }, function(at)
		if away(at, taken, 62) then
			DownsThings.BentTree(wild, at, dice.Range(24, 50), dice)
			table.insert(taken, { at.X, at.Z })
		end
	end)
	-- Grass comes in long waves, one behind the other
	Field.Scatter("Downs", dice, { Apart = 126, Radius = 14, Slope = 0.6, From = 4, Most = 12 }, function(at)
		if not away(at, taken, 44) then
			return
		end
		local wind = DownsThings.Wind
		for wave = -1, 1 do
			local x, z = at.X + wind.X * wave * 13, at.Z + wind.Z * wave * 13
			if Field.IsFree(x, z, 13) then
				DownsThings.Swathe(wild, x, z, dice.Range(18, 30), dice.Range(8, 13), dice)
			end
		end
	end)
	local lavender = 0
	Field.Scatter("Downs", dice, { Apart = 150, Radius = 26, Slope = 0.22, From = 6, Most = 22 }, function(at)
		if not away(at, taken, 78) then
			return
		end
		table.insert(taken, { at.X, at.Z })
		lavender += 1
		if lavender % 3 == 0 then
			DownsFields.Lavender(wild, at, dice)
		else
			DownsFields.Drift(wild, at, dice)
		end
	end)
end

Downs.Discoveries = {
	MarbleRing = function(folder: Folder, base: CFrame)
		GiantThings.MarbleRing(folder, base)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	KiteTree = function(folder: Folder, base: CFrame, dice: Kit.Dice)
		DownsThings.KiteTree(folder, base, dice)
	end,
}

return table.freeze(Downs)
