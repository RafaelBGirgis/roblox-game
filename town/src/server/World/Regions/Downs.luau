--!strict
-- The Windy Downs, the land of the Breathing One (THEME.md). He lies along the ridge; the village of Breathlee stands
-- below his hand (client/Hamlets/Downs) with its wheat, its fold and its threshing floor. From there the lanes lead to
-- the mill hill at his feet, the weavers in the north-east and the low pasture on the road to Giants' Rest. Everything
-- grown leans the way he breathes. Between it all is open grass.
local World = script.Parent.Parent
local DownsSleeper = require(World.Places.DownsSleeper)
local DownsThings = require(World.Places.DownsThings)
local Field = require(World.Field)
local Kit = require(World.Kit)
local Land = require(game:GetService("ReplicatedStorage").Shared.World.Land)
local Models = require(game:GetService("ReplicatedStorage").Shared.Models)

local SET = DownsThings.Set

type Spot = { X: number, Z: number, Radius: number }

-- What was put somewhere by hand; trees and grass keep clear of it
local TAKEN: { Spot } = {
	{ X = -1650, Z = 1254, Radius = 20 }, -- the miller's house
	{ X = -1064, Z = 1206, Radius = 22 }, -- the weavers' house
	{ X = -1010, Z = 1462, Radius = 20 }, -- the shepherds' house
	{ X = -1552, Z = 1396, Radius = 20 }, -- the farm on the lane
}

-- Wheat: x, z, pieces across the wind and along it
local FIELDS: { { number } } = {
	{ -1512, 1536, 5, 4 }, -- south of the village, round the field that is being reaped
	{ -1346, 1476, 3, 5 },
	{ -1476, 1436, 3, 2 },
	{ -1262, 1566, 4, 3 }, -- across the southern road
	{ -1262, 1452, 4, 2 },
	{ -1672, 1370, 4, 4 }, -- the miller's, on the western shoulder
	{ -1660, 1500, 4, 5 },
	{ -1010, 1156, 4, 5 }, -- in the north-east
	{ -930, 1570, 4, 6 }, -- on the road to Giants' Rest
	{ -1330, 1010, 4, 4 }, -- high up on the way from the fen
}

-- Poplars in rows along the lanes, as they are planted against the wind: from x, z to x, z
local ROWS: { { number } } = {
	{ -1458, 1384, -1532, 1354 },
	{ -1546, 1346, -1590, 1314 },
	{ -1112, 1346, -1112, 1262 },
	{ -1236, 1424, -1170, 1440 },
	{ -1108, 1488, -1010, 1484 },
	{ -1700, 1392, -1630, 1410 },
	{ -1060, 1120, -1010, 1104 },
	{ -968, 1540, -962, 1610 },
}

-- Small poplar woods in the hollows: x, z, radius, trees
local WOODS: { { number } } = {
	{ -1318, 1176, 40, 12 }, -- in the hollow behind his back
	{ -1398, 1150, 30, 8 },
	{ -1590, 1210, 34, 9 },
	{ -1180, 1262, 26, 7 }, -- above his head
	{ -1560, 1600, 36, 10 },
	{ -1420, 1622, 34, 9 },
	{ -1140, 1622, 32, 8 }, -- at the foot of the eastern cliff
	{ -930, 1430, 34, 9 },
	{ -940, 1250, 36, 9 },
	{ -1470, 950, 36, 9 },
	{ -1720, 1190, 34, 8 },
	{ -820, 1300, 32, 7 },
	{ -1160, 950, 34, 9 },
	{ -1740, 1480, 30, 7 },
	{ -800, 1540, 32, 7 },
}

-- Dry stone walls, from bend to bend
local WALLS: { { { number } } } = {
	{ { -1330, 1416 }, { -1322, 1446 }, { -1312, 1482 }, { -1300, 1516 } }, -- between the green and the wheat
	{ { -1306, 1426 }, { -1294, 1470 }, { -1282, 1512 }, { -1270, 1560 } }, -- along the southern road
	{ { -1470, 1410 }, { -1512, 1398 }, { -1534, 1388 } },
	{ { -1448, 1546 }, { -1500, 1566 }, { -1552, 1562 } },
	{ { -1140, 1240 }, { -1108, 1230 }, { -1070, 1236 } },
	{ { -1046, 1476 }, { -1020, 1476 }, { -986, 1470 } },
	{ { -1600, 1404 }, { -1660, 1412 }, { -1706, 1404 } },
	{ { -1378, 1040 }, { -1330, 1052 }, { -1280, 1046 } },
}

-- What broke off him: x, z, size
local BOULDERS: { { number } } = {
	{ -1548, 1322, 0.75 },
	{ -1520, 1334, 0.5 },
	{ -1470, 1342, 0.62 },
	{ -1434, 1336, 0.85 },
	{ -1412, 1346, 0.4 },
	{ -1378, 1338, 0.55 },
	{ -1246, 1318, 0.6 },
	{ -1226, 1300, 0.85 },
	{ -1236, 1268, 0.5 },
	{ -1290, 1236, 0.8 },
	{ -1400, 1236, 0.95 },
	{ -1560, 1262, 0.9 },
}

-- Where long grass waves: x, z, how far, how many
local MEADOWS: { { number } } = {
	{ -1500, 1340, 40, 7 },
	{ -1440, 1330, 34, 6 },
	{ -1370, 1346, 26, 5 },
	{ -1300, 1330, 30, 5 },
	{ -1250, 1398, 24, 4 },
	{ -1330, 1500, 24, 5 },
	{ -1324, 1570, 30, 6 },
	{ -1420, 1580, 44, 7 },
	{ -1590, 1440, 40, 7 },
	{ -1590, 1540, 40, 6 },
	{ -1150, 1380, 26, 5 },
	{ -1180, 1200, 40, 7 },
	{ -1240, 1130, 40, 7 },
	{ -1080, 1420, 34, 6 },
	{ -1050, 1600, 44, 7 },
	{ -1280, 960, 44, 7 },
	{ -1700, 1300, 50, 7 },
	{ -960, 1500, 34, 6 },
}

local PASTURES: { { number } } = { { -1640, 1430 }, { -1010, 1510 }, { -1250, 990 } }

local Downs = {}

local function isOpen(x: number, z: number, radius: number): boolean
	for _, spot in TAKEN do
		if (Vector3.new(spot.X, 0, spot.Z) - Vector3.new(x, 0, z)).Magnitude < spot.Radius + radius then
			return false
		end
	end
	-- He himself, from his feet to his elbow
	if x > -1566 and x < -1232 and z > 1238 and z < 1322 + radius * 0.5 then
		return false
	end
	return Field.IsFree(x, z, radius) and Land.HeightAt(x, z) > 2
end

local function fields(folder: Folder)
	local function free(x: number, z: number): boolean
		return isOpen(x, z, 9) and Land.SlopeAt(x, z) < 0.42
	end
	for _, field in FIELDS do
		DownsThings.Field(folder, field[1], field[2], field[3], field[4], free)
	end
	for _, line in WALLS do
		DownsThings.Wall(folder, line, function(x: number, z: number): boolean
			local road = Land.RoadAt(x, z)
			return road ~= nil and road < 1
		end)
	end
end

-- The houses that are always there, each at its lane
local function farms(folder: Folder, dice: Kit.Dice)
	DownsThings.House(folder, "LongHouse", -1650, 1254, -1616, 1300)
	DownsThings.House(folder, "LongHouse", -1064, 1206, -1090, 1184)
	DownsThings.House(folder, "Cottage", -1010, 1462, -1014, 1490)
	DownsThings.House(folder, "Farm", -1552, 1396, -1536, 1374)
	Models.Place(folder, SET, "Cart", DownsThings.Toward(-1530, 1392, -1500, 1392), 1, { Shadow = true })
	DownsThings.Stand(folder, "Miller", -1642, 1268, 2.4)
	DownsThings.Stand(folder, "Reaper", -1524, 1388, 1.2)
	for index = 1, 6 do -- stooks along the edge of the reaped strip
		local x, z = -1432 + index * 9, 1431 + (index % 2) * 7
		if isOpen(x, z, 2) then
			Models.Place(folder, SET, "Stook", CFrame.new(Field.At(x, z)) * CFrame.Angles(0, index, 0), 1)
		end
	end
	for _, spot in PASTURES do
		DownsThings.Flock(folder, spot[1], spot[2], 5, dice)
		DownsThings.Stand(folder, "Shepherd", spot[1] + 16, spot[2] + 5, 1.6)
		DownsThings.Stand(folder, "SheepDog", spot[1] + 13, spot[2] + 8, 1.2)
	end
end

local function grown(folder: Folder, dice: Kit.Dice)
	for _, row in ROWS do
		local long = math.sqrt((row[3] - row[1]) ^ 2 + (row[4] - row[2]) ^ 2)
		local count = math.max(2, math.round(long / 14))
		for index = 0, count do
			local x = row[1] + (row[3] - row[1]) * index / count + dice.Range(-1, 1)
			local z = row[2] + (row[4] - row[2]) * index / count + dice.Range(-1, 1)
			if isOpen(x, z, 3) then
				DownsThings.Poplar(folder, x, z, dice.Range(0.82, 1.05), dice)
			end
		end
	end
	for _, wood in WOODS do
		local turn = dice.Range(0, 6)
		for tree = 1, wood[4] do
			local out = math.sqrt((tree - 0.6) / wood[4]) * wood[3]
			local x, z = wood[1] + math.cos(turn + tree * 2.4) * out, wood[2] + math.sin(turn + tree * 2.4) * out
			if isOpen(x, z, 5) then
				DownsThings.Poplar(folder, x, z, 1.12 - out / wood[3] * 0.35 + dice.Range(-0.06, 0.06), dice)
			end
			if tree % 2 == 0 then
				local bx = wood[1] + math.cos(turn + 1 + tree * 2.4) * (wood[3] + 3)
				local bz = wood[2] + math.sin(turn + 1 + tree * 2.4) * (wood[3] + 3)
				if isOpen(bx, bz, 4) then
					DownsThings.Bush(folder, bx, bz, dice.Range(1.2, 1.8), dice)
				end
			end
		end
	end
	for _, spot in BOULDERS do
		DownsThings.Boulder(folder, spot[1], spot[2], spot[3], dice)
	end
	for _, meadow in MEADOWS do
		local turn = dice.Range(0, 6)
		for index = 1, meadow[4] do
			local out = math.sqrt((index - 0.5) / meadow[4]) * meadow[3]
			local x, z = meadow[1] + math.cos(turn + index * 2.4) * out, meadow[2] + math.sin(turn + index * 2.4) * out
			if isOpen(x, z, 6) then
				DownsThings.Grass(folder, x, z, dice.Range(1.7, 2.6), dice)
			end
		end
	end
end

function Downs.Build(folder: Folder, dice: Kit.Dice)
	DownsSleeper.Build(folder)
	fields(Kit.Folder(folder, "Fields"))
	farms(Kit.Folder(folder, "Farms"), dice)
	grown(Kit.Folder(folder, "Grown"), dice)
end

Downs.Discoveries = {
	-- Seven stones with a hole each, set in a ring by the first people here: when he breathes out, they sing
	MarbleRing = function(folder: Folder, base: CFrame, dice: Kit.Dice)
		for index = 1, 7 do
			local angle = index / 7 * math.pi * 2
			local at = base.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 33
			local frame = DownsThings.Toward(at.X, at.Z, base.Position.X, base.Position.Z)
			local size = dice.Range(0.9, 1.2)
			if index == 5 then
				-- One has fallen
				frame = frame * CFrame.new(0, 1.6, 0) * CFrame.Angles(-1.45, 0, 0.1)
			end
			Models.Place(folder, SET, "WindStone", frame, size, { Shadow = true })
			if index ~= 5 then
				Kit.Box(
					folder,
					frame * CFrame.new(0.8 * size, 10 * size, 0),
					Vector3.new(8.4, 21, 4.4) * size,
					Color3.fromRGB(190, 176, 146),
					{ Name = "Solid", Collide = true, Transparency = 1 }
				)
			end
		end
		DownsThings.Stand(folder, "Weaver", base.Position.X + 9, base.Position.Z + 5, 1.1)
	end,
	-- The old thorn that people tie threads of wool to, one for each lamb that lived
	KiteTree = function(folder: Folder, base: CFrame, dice: Kit.Dice)
		local at = base.Position
		local across = DownsThings.Breath:Cross(Vector3.yAxis)
		-- The model leans to its +X
		local frame = CFrame.lookAt(at, at + across)
		if frame.RightVector:Dot(DownsThings.Breath) < 0 then
			frame = CFrame.lookAt(at, at - across)
		end
		Models.Place(folder, SET, "ThreadThorn", frame, 1.5, { Shadow = true })
		Kit.Beam(folder, at - Vector3.yAxis, at + Vector3.new(0, 26, 0), 5, Color3.fromRGB(122, 102, 80), {
			Name = "Solid",
			Collide = true,
			Transparency = 1,
		})
		for index = 1, 5 do
			local angle = index * 1.3 + 0.4
			DownsThings.Boulder(
				folder,
				at.X + math.cos(angle) * 17,
				at.Z + math.sin(angle) * 17,
				dice.Range(0.16, 0.26),
				dice
			)
		end
		DownsThings.Stand(folder, "Shepherd", at.X - 9, at.Z + 8, 0.7)
		DownsThings.Flock(folder, at.X + 24, at.Z + 16, 4, dice)
	end,
}

return table.freeze(Downs)
