--!strict
-- Giants' Rest, where four giants lay down together (THEME.md). The Eldest fills the south side of a wide valley; an avenue
-- of rune stones leads through the singing circle to his folded arm, and the keepers' village (client/Hamlets/Rest) lies
-- under his shoulder. The Digger lies on the height behind him, the Runner in the river meadow, the Rain Caller in the
-- low south. Old yews stand in groups at the edges; the floor of the valley is open grass with small white flowers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local RestSleepers = require(World.Places.RestSleepers)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local Sleepers = require(ReplicatedStorage.Shared.Config.Areas.RestSleepers)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local SET, FOLK, NATURE = "WorldRest", "WorldRestFolk", "WorldNature"
local v3, turn = Vector3.new, CFrame.Angles

type Spot = { X: number, Z: number, Radius: number }

-- What was put somewhere by hand and is not known to Layout; trees and flowers keep clear of it
local TAKEN: { Spot } = {
	{ X = 268, Z = 1190, Radius = 11 }, -- the quarrymen's house
	{ X = 446, Z = 1296, Radius = 11 }, -- the herb keepers' house
	{ X = 322, Z = 1152, Radius = 22 }, -- the yard
}
for _, one in Sleepers.List do
	local frame = Sleepers.Frame(one)
	for _, along in { 25, 90, 155, 215, 270 } do
		local at = frame * v3(along * one.Scale, 0, 0)
		table.insert(TAKEN, { X = at.X, Z = at.Z, Radius = 54 * one.Scale })
	end
end

-- Groves of old yews: x, z, radius, trees. They close the valley at its edges and stand at the heads of the sleepers.
local GROVES: { { number } } = {
	{ 318, 1024, 30, 6 }, -- both sides of the mouth of the valley
	{ 446, 1040, 34, 7 },
	{ 520, 1130, 34, 6 }, -- its east side
	{ 572, 1236, 26, 5 },
	{ 236, 1160, 20, 4 }, -- above the quarry
	{ 206, 1262, 16, 3 },
	{ 640, 1322, 22, 4 }, -- at his feet
	{ 120, 1140, 26, 5 }, -- on the pass
	{ 236, 1040, 34, 7 },
	{ 80, 1010, 30, 6 }, -- behind the Runner, up the slope
	{ -88, 1010, 16, 3 },
	{ 40, 1260, 26, 5 },
	{ -60, 1330, 24, 4 },
	{ 60, 1450, 30, 6 }, -- where the roads meet
	{ 130, 1500, 26, 5 },
	{ 336, 1536, 24, 4 }, -- the Digger's height
	{ 456, 1650, 30, 6 },
	{ 350, 1660, 22, 4 },
	{ 40, 1610, 22, 4 }, -- the Rain Caller
	{ 176, 1726, 26, 5 },
	{ 10, 1700, 20, 3 },
	{ 300, 1740, 34, 7 }, -- along the road south
	{ 520, 1690, 34, 7 },
	{ 716, 1200, 26, 4 }, -- at the open hand
	{ -330, 1240, 40, 8 }, -- over the river
	{ -300, 1080, 34, 6 },
	{ -300, 1500, 34, 6 },
	{ -90, 1640, 34, 6 },
	{ -120, 1820, 40, 7 },
}

-- Single old yews beside a road: x, z, size
local LONE: { { number } } = {
	{ 428, 1222, 1.0 },
	{ 262, 1226, 1.05 },
	{ 180, 1372, 1.1 },
	{ 470, 1390, 1.0 },
	{ -20, 1160, 0.9 },
	{ 250, 1610, 1.1 },
}

-- Small white flowers in the short grass: x, z, how many
local FLOWERS: { { number } } = {
	{ 366, 1040, 9 },
	{ 420, 1090, 9 },
	{ 352, 1090, 7 },
	{ 436, 1150, 9 },
	{ 366, 1184, 7 },
	{ 430, 1200, 7 },
	{ 364, 1262, 9 },
	{ 420, 1284, 7 },
	{ 470, 1200, 8 },
	{ 530, 1262, 7 },
	{ 270, 1144, 7 },
	{ 230, 1310, 7 },
	{ 590, 1310, 7 },
	{ 156, 1120, 7 },
	{ -10, 1130, 8 },
	{ -80, 1220, 9 },
	{ 10, 1350, 8 },
	{ 110, 1420, 7 },
	{ 450, 1510, 7 },
	{ 380, 1562, 7 },
	{ 150, 1590, 8 },
	{ 90, 1590, 8 },
	{ 690, 1300, 7 },
	{ 740, 1290, 6 },
}

-- Field walls of the keepers along the lanes: from x, z to x, z
local WALLS: { { number } } = {
	{ 372, 1156, 356, 1172 },
	{ 262, 1276, 236, 1292 },
	{ 414, 1240, 442, 1252 },
	{ 278, 1166, 262, 1172 },
	{ 446, 1310, 474, 1306 },
}

local Rest = {}

local function isOpen(x: number, z: number, radius: number): boolean
	for _, spot in TAKEN do
		if (v3(spot.X, 0, spot.Z) - v3(x, 0, z)).Magnitude < spot.Radius + radius then
			return false
		end
	end
	return Field.IsFree(x, z, radius) and Land.HeightAt(x, z) > WorldConfig.WaterLevel + 3
end

local function facing(x: number, z: number, to: Vector3, sink: number): CFrame
	local at = Field.At(x, z) - v3(0, sink, 0)
	return CFrame.lookAt(at, v3(to.X, at.Y, to.Z))
end

local function nature(folder: Instance, name: string, x: number, z: number, size: number, dice: Kit.Dice)
	local frame = CFrame.new(Field.At(x, z) - v3(0, 0.3, 0)) * turn(0, dice.Range(0, math.pi * 2), 0)
	Models.Place(folder, NATURE, name, frame, size, { Shadow = size > 1.5 and name ~= "Bush" and name ~= "Fern" })
end

local function yew(folder: Instance, x: number, z: number, size: number, dice: Kit.Dice)
	local frame = CFrame.new(Field.At(x, z) - v3(0, 0.5, 0)) * turn(0, dice.Range(0, math.pi * 2), 0)
	local tall = v3(size, size * dice.Range(0.92, 1.12), size)
	Models.Place(folder, SET, "Yew", frame, tall, { Shadow = true })
end

-- The oldest in the middle, younger ones round it; at their feet ferns, a bush and here and there a stone
local function grove(folder: Instance, x: number, z: number, radius: number, trees: number, dice: Kit.Dice)
	local first = dice.Range(0, math.pi * 2)
	for tree = 1, trees do
		local out = math.sqrt((tree - 0.7) / trees)
		local angle = first + tree * 2.4
		local px, pz = x + math.cos(angle) * out * radius, z + math.sin(angle) * out * radius
		if isOpen(px, pz, 7) then
			yew(folder, px, pz, 1.35 - out * 0.5 + dice.Range(-0.08, 0.1), dice)
		end
	end
	for low = 1, math.ceil(trees * 0.7) do
		local angle = first + 1.2 + low * 2.4
		local px, pz = x + math.cos(angle) * (radius + 3), z + math.sin(angle) * (radius + 3)
		if isOpen(px, pz, 4) then
			local name = if low % 4 == 1 then "Boulder" elseif low % 2 == 0 then "Bush" else "Fern"
			nature(folder, name, px, pz, if name == "Boulder" then dice.Range(0.4, 0.6) else dice.Range(1, 1.5), dice)
		end
	end
end

local function flowers(folder: Instance, x: number, z: number, count: number, dice: Kit.Dice)
	local way = dice.Range(0, math.pi)
	for index = 1, count do
		local out = math.sqrt(index / count) * (6 + count * 0.9)
		local angle = index * 2.4 + way
		-- Longer than it is wide
		local a, b = math.cos(angle) * out * 1.3, math.sin(angle) * out * 0.7
		local px, pz = x + a * math.cos(way) - b * math.sin(way), z + a * math.sin(way) + b * math.cos(way)
		if isOpen(px, pz, 0) then
			local frame = Field.Frame(px, pz, dice.Range(0, 6), 0.6)
			Models.Place(folder, NATURE, if index % 3 == 0 then "Grass" else "Daisy", frame, dice.Range(1.2, 1.8))
		end
	end
end

local function house(folder: Instance, kind: string, x: number, z: number, to: Vector3)
	Models.Place(folder, FOLK, kind, facing(x, z, to, 0.3), 1, { Name = "House", Shadow = true })
end

local function keepers(folder: Folder)
	house(folder, "HouseTurf", 268, 1190, v3(280, 0, 1250))
	house(folder, "HouseSlate", 446, 1296, v3(440, 0, 1262))
	for _, line in WALLS do
		local from, to = v3(line[1], 0, line[2]), v3(line[3], 0, line[4])
		local count = math.max(1, math.round((to - from).Magnitude / 10))
		for piece = 1, count do
			local at = from:Lerp(to, (piece - 0.5) / count)
			local along = (to - from).Unit
			local frame = facing(at.X, at.Z, at + v3(-along.Z, 0, along.X), 0.3)
			Models.Place(folder, FOLK, "FieldWall", frame, v3((to - from).Magnitude / count / 10, 1, 1))
		end
	end
	-- What they bring the Eldest every morning, where the avenue ends at his arm
	Models.Place(folder, SET, "Altar", facing(381, 1284, v3(381, 0, 1200), 0.2), 1)
end

function Rest.Build(folder: Folder, dice: Kit.Dice)
	local sleepers = Field.Landmark(folder, "Sleepers")
	local solids = Kit.Folder(folder, "Solids")
	for _, one in Sleepers.List do
		RestSleepers.Lie(sleepers, solids, one)
	end
	RestSleepers.Circle(sleepers, solids)
	RestSleepers.Avenue(sleepers, solids)

	-- Two gate stones on the pass, where one sees the valley for the first time
	local gate = Kit.Folder(folder, "Gate")
	for _, hand in { -1, 1 } do
		local at = v3(112, 0, 1177) + v3(0.34, 0, 0.94) * hand * 20
		RestSleepers.Stone(gate, gate, 2 + hand, at.X, at.Z, v3(-0.94, 0, 0.34), 0.95, 0)
	end
	keepers(Kit.Folder(folder, "Keepers"))

	local woods = Kit.Folder(folder, "Yews")
	for _, row in GROVES do
		grove(woods, row[1], row[2], row[3], row[4], dice)
	end
	for _, row in LONE do
		if isOpen(row[1], row[2], 6) then
			yew(woods, row[1], row[2], row[3], dice)
			nature(woods, "Fern", row[1] + 5, row[2] + 3, 1.2, dice)
		end
	end
	local grass = Kit.Folder(folder, "Flowers")
	for _, row in FLOWERS do
		flowers(grass, row[1], row[2], row[3], dice)
	end
end

Rest.Discoveries = {
	-- The circle itself is always loaded (RestSleepers.Circle); here lies what the keepers bring to it
	SingingStones = function(folder: Folder, base: CFrame)
		for index, spot in { v3(-24, 0, 15), v3(23, 0, -17) } do
			local at = base * spot
			Models.Place(folder, SET, "Altar", facing(at.X, at.Z, base.Position, 0.2), 0.7 + index * 0.1)
		end
	end,
	-- The Digger lies there (RestSleepers.Lie): his tools are stones now, and white flowers grow at his side
	FallenGiant = function(folder: Folder, base: CFrame, dice: Kit.Dice)
		local at = base.Position
		Models.Place(folder, SET, "Altar", facing(at.X - 6, at.Z - 36, at - v3(0, 0, 90), 0.2), 1)
		for index = 1, 9 do
			local x, z = at.X - 40 + index * 9, at.Z - 34 + math.sin(index * 2.1) * 5
			Models.Place(folder, NATURE, "Daisy", CFrame.new(Field.At(x, z)) * turn(0, index, 0), dice.Range(1.2, 1.7))
		end
	end,
	-- The hand lies on its back beside the road, white stones in its palm
	OpenHand = function(folder: Folder, base: CFrame, dice: Kit.Dice)
		local at = base.Position
		local hand = CFrame.new(at - v3(0, 0.8, 0)) * turn(0, 1.15, 0)
		Models.Place(folder, SET, "Palm", hand, 1.7, { Shadow = true })
		Kit.Box(folder, hand * CFrame.new(0, 3, 0), v3(34, 10, 36), Color3.new(), { Collide = true, Transparency = 1 })
		for index = 1, 7 do
			local spot = v3(math.cos(index * 2.4) * index * 0.9, 8.6, math.sin(index * 2.4) * index * 1.1)
			Models.Place(
				folder,
				NATURE,
				"Pebbles",
				hand * CFrame.new(spot) * turn(0, index, 0),
				dice.Range(0.8, 1.1),
				{ Tint = Color3.fromRGB(255, 250, 238) }
			)
		end
		Models.Place(folder, SET, "Altar", facing(at.X - 4, at.Z + 34, at + v3(0, 0, 90), 0.2), 1)
	end,
}

return table.freeze(Rest)
