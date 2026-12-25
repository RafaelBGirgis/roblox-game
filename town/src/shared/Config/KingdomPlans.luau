--!strict
-- Streets, tunnels and building ground made by hand, for golems without a player: Old Moss and the rivals of Battle Isle.
-- Sim/KingdomMaker lays them out. Cells are column, row as in GridConfig. A stage is only laid out when a kingdom needs its
-- ground, so that small ones have few streets and little is dug.
--
-- With GridConfig.Caverns the six caves are caverns (CAVERNS.md): their ground is laid out like a deck's, with rock dug
-- away first. Those plans stand below the caves' own.
local GridConfig = require(script.Parent.GridConfig)

export type Stroke = {
	Tool: "Dig" | "Road" | "Water" | "Wall",
	Left: number,
	Bottom: number,
	Right: number,
	Top: number,
	For: string?, -- only when this grid is open: the way there
}
export type Lot = {
	Column: number, -- the middle cell of a building on it: of the ground (deck) or the floor (cave)
	Row: number,
	W: number,
	D: number, -- on a deck, or how high it is in a cave
	Turn: number,
	Water: boolean?, -- lies at the shore
	Wall: boolean?, -- on a wall, where only a tower can stand
}
export type Stage = { Strokes: { Stroke }, Lots: { Lot } } -- lots of 1 x 1 are for lanterns, towers and trees

local function stroke(tool: any, left: number, bottom: number, right: number, top: number, to: string?): Stroke
	return { Tool = tool, Left = left, Bottom = bottom, Right = right, Top = top, For = to }
end

local function lot(column: number, row: number, w: number, d: number, turn: number?, water: boolean?): Lot
	return { Column = column, Row = row, W = w, D = d, Turn = turn or 0, Water = water }
end

local function tower(column: number, row: number): Lot
	return { Column = column, Row = row, W = 1, D = 1, Turn = 0, Wall = true }
end

-- Lots side by side are written as letters: h a house (3 x 3), W a workshop (5 x 3), F a field or a wonder (5 x 5), l a
-- lantern or a tree; a dot leaves one cell free.
local SIZES = { h = { 3, 3 }, W = { 5, 3 }, F = { 5, 5 }, l = { 1, 1 } }

-- Along a street in this row, on its far side (1) or its near side (-1), from the column `left` on
local function along(street: number, side: number, left: number, letters: string): { Lot }
	local lots: { Lot } = {}
	for letter in string.gmatch(letters, "%S") do
		local size = SIZES[letter]
		if size then
			local row = street + side * (size[2] + 1) / 2
			table.insert(lots, lot(left + (size[1] - 1) / 2, row, size[1], size[2], if side > 0 then 0 else 2))
		end
		left += if size then size[1] else 1
	end
	return lots
end

-- The same along a street that runs from front to back in this column, on its right (1) or left (-1) side
local function beside(street: number, side: number, bottom: number, letters: string): { Lot }
	local lots: { Lot } = {}
	for letter in string.gmatch(letters, "%S") do
		local size = SIZES[letter]
		if size then
			local column = street + side * (size[2] + 1) / 2
			table.insert(lots, lot(column, bottom + (size[1] - 1) / 2, size[1], size[2], if side > 0 then 1 else 3))
		end
		bottom += if size then size[1] else 1
	end
	return lots
end

-- On the floor of a hall in a cave, `high` cells up to its ceiling. Where nothing is below, KingdomMaker lays floors.
local function hall(floor: number, high: number, left: number, letters: string): { Lot }
	local lots: { Lot } = {}
	for letter in string.gmatch(letters, "%S") do
		local size = SIZES[letter]
		if size then
			table.insert(lots, lot(left + (size[1] - 1) / 2, floor, size[1], if size[1] == 1 then 3 else high))
		end
		left += if size then size[1] else 1
	end
	return lots
end

local function join(...: { Lot }): { Lot }
	local all: { Lot } = {}
	for _, lots in { ... } do
		table.move(lots, 1, #lots, #all + 1, all)
	end
	return all
end

local LeftShoulder: { Stage } = {
	{ -- the high street, two big fields and a few houses
		Strokes = { stroke("Road", 1, 18, 30, 18) },
		Lots = join(along(18, 1, 1, "F F h l"), along(18, 1, 16, "W h h h l"), along(18, -1, 1, "h h h W")),
	},
	{ -- a cross street, a second street behind the houses, a pond with a dock
		Strokes = {
			stroke("Road", 15, 1, 15, 34),
			stroke("Road", 1, 25, 30, 25),
			stroke("Water", 1, 27, 3, 30),
		},
		Lots = join(
			along(18, -1, 16, "W W h . l"),
			along(25, -1, 11, "h l"),
			along(25, -1, 16, "h h h W l"),
			along(25, 1, 7, "h W"),
			along(25, 1, 16, "W h W . l"),
			{ lot(5, 27, 3, 3, 0, true) }
		),
	},
	{ -- streets to the front and to the back
		Strokes = { stroke("Road", 1, 11, 30, 11), stroke("Road", 4, 32, 30, 32) },
		Lots = join(
			along(11, 1, 1, "W h h h"),
			along(11, 1, 16, "h h h W l"),
			along(11, -1, 1, "F F h l"),
			along(11, -1, 16, "F F F"),
			along(32, -1, 6, "h h h"),
			along(32, -1, 16, "h W h h l"),
			along(32, 1, 5, "l . . l . . l"),
			along(32, 1, 17, "l . . l . . l")
		),
	},
	{ -- the last one, at the very front
		Strokes = { stroke("Road", 1, 4, 30, 4) },
		Lots = join(along(4, -1, 1, "h h h W"), along(4, -1, 16, "W h W l l"), along(4, 1, 11, "l . l")),
	},
}

-- The other shoulder is the same, the other way round.
local function mirrored(stages: { Stage }, columns: number): { Stage }
	local result: { Stage } = {}
	for index, stage in stages do
		local strokes: { Stroke }, lots: { Lot } = {}, {}
		for _, item in stage.Strokes do
			table.insert(
				strokes,
				stroke(item.Tool, columns + 1 - item.Right, item.Bottom, columns + 1 - item.Left, item.Top, item.For)
			)
		end
		for _, item in stage.Lots do
			local turn = if item.Turn % 2 == 1 then (item.Turn + 2) % 4 else item.Turn
			table.insert(lots, lot(columns + 1 - item.Column, item.Row, item.W, item.D, turn, item.Water))
		end
		result[index] = { Strokes = strokes, Lots = lots }
	end
	return result
end

local Back: { Stage } = {
	{ -- houses and workshops on the middle terrace
		Strokes = { stroke("Road", 22, 11, 22, 20), stroke("Road", 1, 14, 42, 14) },
		Lots = join(
			along(14, -1, 1, "h h h h h h h"),
			along(14, -1, 23, "h h h h h h l"),
			along(14, 1, 1, "W W W W l"),
			along(14, 1, 23, "W h h h h l")
		),
	},
	{ -- fields on the upper one
		Strokes = { stroke("Road", 22, 1, 22, 10), stroke("Road", 1, 4, 42, 4) },
		Lots = join(
			along(4, -1, 1, "W W W h h"),
			along(4, -1, 23, "W W h h h l"),
			along(4, 1, 1, "F F h h h l"),
			along(4, 1, 23, "h F F F l")
		),
	},
	{ -- alleys on the lowest one
		Strokes = {
			stroke("Road", 1, 21, 42, 21),
			stroke("Road", 4, 22, 4, 30),
			stroke("Road", 11, 22, 11, 30),
			stroke("Road", 18, 22, 18, 30),
			stroke("Road", 25, 22, 25, 30),
			stroke("Road", 32, 22, 32, 30),
			stroke("Road", 39, 22, 39, 30),
		},
		Lots = join(
			beside(4, -1, 22, "h h h"),
			beside(4, 1, 22, "W h l"),
			beside(11, -1, 22, "h h h"),
			beside(11, 1, 22, "h W l"),
			beside(18, -1, 22, "h h h"),
			beside(18, 1, 22, "W h l"),
			beside(25, -1, 22, "h h h"),
			beside(25, 1, 22, "h W l"),
			beside(32, -1, 22, "W h l"),
			beside(32, 1, 22, "h h h"),
			beside(39, -1, 22, "h W l"),
			beside(39, 1, 22, "h h h")
		),
	},
}

local Chest: { Stage } = {
	{ -- one gallery under the heart, and the ways to what is open
		Strokes = {
			stroke("Dig", 20, 21, 20, 27),
			stroke("Dig", 8, 17, 33, 20),
			stroke("Dig", 2, 36, 16, 36, "LeftShoulder"),
			stroke("Dig", 25, 36, 39, 36, "RightShoulder"),
			stroke("Dig", 10, 1, 10, 16, "LeftLeg"),
			stroke("Dig", 31, 1, 31, 16, "RightLeg"),
			stroke("Dig", 20, 37, 20, 39, "Skull"),
		},
		Lots = hall(17, 3, 8, "h W h h l W h h"),
	},
	{ -- rooms on both sides of the heart, and the ends of the gallery
		Strokes = {
			stroke("Dig", 1, 17, 7, 20),
			stroke("Dig", 34, 17, 40, 20),
			stroke("Dig", 1, 27, 14, 30),
			stroke("Dig", 27, 27, 40, 30),
		},
		Lots = join(
			hall(17, 3, 1, ". h h"),
			hall(17, 3, 34, "h h"),
			hall(27, 3, 1, "W h h l"),
			hall(27, 3, 29, "l h h W")
		),
	},
	{ -- a second storey on them, and the attic
		Strokes = {
			stroke("Dig", 1, 31, 10, 34),
			stroke("Dig", 31, 31, 40, 34),
			stroke("Dig", 2, 36, 16, 40),
			stroke("Dig", 25, 36, 39, 40),
		},
		Lots = join(
			hall(31, 3, 2, "W h"),
			hall(31, 3, 32, "h W"),
			hall(37, 4, 2, "h W h h"),
			hall(37, 4, 26, "h h W h")
		),
	},
	{ -- the lower gallery
		Strokes = { stroke("Dig", 1, 22, 40, 25), stroke("Dig", 10, 16, 10, 16), stroke("Dig", 1, 11, 40, 15) },
		Lots = join(hall(22, 3, 1, "h h W h W l h h W W h l"), hall(11, 4, 1, "W W h h W h W h h W")),
	},
	{ -- the great cavern, three storeys high
		Strokes = { stroke("Dig", 31, 10, 31, 10), stroke("Dig", 10, 10, 10, 10), stroke("Dig", 1, 1, 40, 9) },
		Lots = join(
			hall(1, 4, 1, "W h l"),
			hall(1, 4, 11, "W W W W"),
			hall(1, 4, 32, "l h W"),
			hall(6, 3, 1, "W h h W h W h h W W")
		),
	},
}

local LeftArm: { Stage } = {
	{ -- one hall, high enough for a mine
		Strokes = { stroke("Dig", 1, 9, 18, 13) },
		Lots = hall(9, 4, 1, "W W h W"),
	},
	{ -- two storeys under it
		Strokes = { stroke("Dig", 9, 8, 10, 8), stroke("Dig", 1, 1, 18, 7) },
		Lots = join(hall(1, 4, 1, "W h W W"), hall(5, 3, 1, "h W h h h l")),
	},
}

local Leg: { Stage } = {
	{
		Strokes = { stroke("Dig", 1, 7, 18, 11) },
		Lots = hall(7, 4, 1, "W h W W"),
	},
	{
		Strokes = { stroke("Dig", 9, 6, 10, 6), stroke("Dig", 1, 1, 18, 5) },
		Lots = hall(1, 4, 1, "W W h W"),
	},
}

local Skull: { Stage } = {
	{ -- at the lower way
		Strokes = { stroke("Dig", 12, 2, 12, 19), stroke("Dig", 1, 1, 22, 4) },
		Lots = join(hall(1, 4, 1, "W h h"), hall(1, 4, 13, "h W . l")),
	},
	{
		Strokes = { stroke("Dig", 1, 6, 22, 9), stroke("Dig", 1, 11, 22, 14) },
		Lots = join(hall(6, 3, 1, "W h h W h h"), hall(11, 4, 1, "W W . W W")),
	},
	{
		Strokes = { stroke("Dig", 1, 16, 22, 19) },
		Lots = hall(16, 3, 1, "h h h h h h l"),
	},
}

local Crown: { Stage } = {
	{ -- a castle: streets round the Keep, a wall with a gate, a moat, and the lane down from the gate
		Strokes = {
			stroke("Road", 9, 20, 26, 20),
			stroke("Road", 13, 8, 13, 19),
			stroke("Road", 23, 8, 23, 19),
			stroke("Road", 14, 11, 22, 11),
			stroke("Road", 18, 21, 18, 28),
			stroke("Wall", 8, 7, 27, 7),
			stroke("Wall", 8, 8, 8, 24),
			stroke("Wall", 27, 8, 27, 24),
			stroke("Wall", 9, 24, 17, 24),
			stroke("Wall", 19, 24, 26, 24),
			stroke("Water", 7, 6, 28, 6),
			stroke("Water", 6, 6, 7, 26),
			stroke("Water", 28, 6, 29, 26),
			stroke("Water", 8, 25, 17, 26),
			stroke("Water", 19, 25, 27, 26),
		},
		Lots = join(
			{ lot(18, 16, 7, 7, 2), lot(18, 24, 3, 1, 0) },
			{ tower(8, 20), tower(27, 20), tower(13, 7), tower(23, 7) },
			along(20, 1, 9, "h h h"),
			along(20, 1, 19, "h W"),
			beside(13, -1, 8, "h h h h"),
			beside(23, 1, 8, "h h h h"),
			along(11, -1, 14, "l h W")
		),
	},
	{ -- the town before the walls, all the way round
		Strokes = {
			stroke("Road", 5, 28, 30, 28),
			stroke("Road", 5, 6, 5, 27),
			stroke("Road", 30, 6, 30, 27),
			stroke("Road", 6, 5, 29, 5),
			stroke("Road", 6, 6, 6, 6),
			stroke("Road", 29, 6, 29, 6),
		},
		Lots = join(
			along(28, 1, 8, "h h h l W h l"),
			along(28, -1, 10, "l . . l . . l"),
			along(28, -1, 20, "l . . l"),
			beside(5, -1, 11, "h W h h"),
			beside(30, 1, 11, "h h W h"),
			along(5, -1, 11, "h h W h")
		),
	},
}

-- Caverns. A Dig stroke only takes rock, so roads laid by an earlier stage stay.
-- The chest: the road from the mouth is there from birth (column 24), the heart's hollow is columns 21..28, rows 19..26.
local function dugRoad(left: number, bottom: number, right: number, top: number, to: string?): { Stroke }
	return { stroke("Dig", left, bottom, right, top, to), stroke("Road", left, bottom, right, top, to) }
end
local function strokes(...: { Stroke }): { Stroke }
	local all: { Stroke } = {}
	for _, some in { ... } do
		table.move(some, 1, #some, #all + 1, all)
	end
	return all
end
local CavernChest: { Stage } = {
	{ -- a hall before the heart with a street across the first road, and a road to every door that leads somewhere
		Strokes = strokes(
			{ stroke("Dig", 12, 2, 37, 18) },
			dugRoad(12, 9, 37, 9),
			dugRoad(29, 22, 47, 22, "RightShoulder"),
			dugRoad(2, 22, 20, 22, "Back"),
			dugRoad(24, 27, 24, 43, "Skull"),
			dugRoad(2, 22, 20, 22, "LeftLeg"),
			dugRoad(2, 23, 2, 43, "LeftLeg"),
			dugRoad(29, 22, 47, 22, "RightLeg"),
			dugRoad(47, 23, 47, 43, "RightLeg")
		),
		Lots = join(
			along(9, 1, 12, "F h h l"),
			along(9, 1, 25, "h F W"),
			along(9, -1, 12, "h W h l"),
			along(9, -1, 25, "W h W")
		),
	},
	{ -- left and right of the heart, along the roads to the side doors
		Strokes = strokes(
			{ stroke("Dig", 2, 16, 18, 28), stroke("Dig", 31, 16, 47, 28) },
			dugRoad(2, 22, 20, 22),
			dugRoad(29, 22, 47, 22)
		),
		Lots = join(
			along(22, 1, 3, "W h W h"),
			along(22, -1, 3, "h W h W"),
			along(22, 1, 31, "h W h W"),
			along(22, -1, 31, "W h W h")
		),
	},
	{ -- the hall behind the heart, with the stairs to the skull and the doors to the legs
		Strokes = strokes(
			{ stroke("Dig", 2, 29, 47, 43) },
			dugRoad(24, 27, 24, 43),
			dugRoad(2, 36, 47, 36),
			dugRoad(2, 37, 2, 43),
			dugRoad(47, 37, 47, 43)
		),
		Lots = join(
			along(36, 1, 3, "W W h h W"),
			along(36, 1, 25, "W h h W W l"),
			along(36, -1, 3, "F . . . . . . F W"),
			along(36, -1, 25, "W F . . . . . . F l")
		),
	},
}
-- Arms and legs: 22 x 36, the mouth in the middle of the front edge (column 11)
local CavernLimb: { Stage } = {
	{
		Strokes = strokes(
			{ stroke("Dig", 2, 2, 21, 17) },
			dugRoad(11, 2, 11, 17),
			dugRoad(2, 6, 21, 6),
			dugRoad(2, 13, 21, 13)
		),
		Lots = join(
			along(6, 1, 2, "h W l"),
			along(6, 1, 12, "W W"),
			along(6, -1, 2, "W h l"),
			along(6, -1, 12, "h h h l"),
			along(13, 1, 2, "W h l"),
			along(13, 1, 12, "W W")
		),
	},
	{
		Strokes = strokes(
			{ stroke("Dig", 2, 18, 21, 35) },
			dugRoad(11, 18, 11, 35),
			dugRoad(2, 22, 21, 22),
			dugRoad(2, 31, 21, 31)
		),
		Lots = join(
			along(22, 1, 2, "W h l"),
			along(22, 1, 12, "h W ."),
			along(31, -1, 2, "F h l"),
			along(31, -1, 12, "h F .")
		),
	},
}
-- The skull: 32 x 30, the stairs from the chest at the front (column 16), the way up to the crown at the back
local CavernSkull: { Stage } = {
	{
		Strokes = strokes(
			{ stroke("Dig", 2, 2, 31, 15) },
			dugRoad(16, 2, 16, 15),
			dugRoad(2, 8, 31, 8),
			dugRoad(16, 16, 16, 29, "Crown")
		),
		Lots = join(
			along(8, 1, 2, "W W h l"),
			along(8, 1, 17, "h W W l"),
			along(8, -1, 2, "h h W h"),
			along(8, -1, 17, "W h h h")
		),
	},
	{
		Strokes = strokes({ stroke("Dig", 2, 16, 31, 29) }, dugRoad(16, 16, 16, 29), dugRoad(2, 22, 31, 22)),
		Lots = join(
			along(22, 1, 2, "F F h l"),
			along(22, 1, 17, "h F F"),
			along(22, -1, 2, "W . . . W"),
			along(22, -1, 17, "h W . . . l")
		),
	},
}

local Plans: { [string]: { Stage } } = if GridConfig.Caverns
	then {
		Chest = CavernChest,
		LeftShoulder = LeftShoulder,
		RightShoulder = mirrored(LeftShoulder, 30),
		LeftArm = CavernLimb,
		RightArm = CavernLimb,
		Back = Back,
		LeftLeg = CavernLimb,
		RightLeg = CavernLimb,
		Skull = CavernSkull,
		Crown = Crown,
	}
	else {
		Chest = Chest,
		LeftShoulder = LeftShoulder,
		RightShoulder = mirrored(LeftShoulder, 30),
		LeftArm = LeftArm,
		RightArm = mirrored(LeftArm, 18),
		Back = Back,
		LeftLeg = Leg,
		RightLeg = mirrored(Leg, 18),
		Skull = Skull,
		Crown = Crown,
	}

-- Everything that stands on Old Moss, in the order in which it finds its place
local OldMoss: { string } = {
	"Keep",
	"Gatehouse",
	"Watchtower",
	"Watchtower",
	"Watchtower",
	"Watchtower",
	"RainOrgan",
	"GrainFarm",
	"TreeNursery",
	"Sheepfold",
	"FishingDock",
	"HeartForge",
	"OreMine",
	"EchoHall",
	"MushroomCellar",
	"Quarry",
	"CoalPit",
	"ClayPit",
	"Storehouse",
	"Market",
	"Brickworks",
	"Sawmill",
	"Brewery",
	"Armory",
	"School",
	"Bathhouse",
	"Springs",
	"Barracks",
	"WayfarersHall",
	"RainBarrel",
	"BridgeHouse",
	"HerbGarden",
	"Windmill",
	"Bakery",
	"Tavern",
	"Weaver",
	"SoapMaker",
	"Cookhouse",
	"Toolsmith",
	"Jeweller",
	"DripWell",
	"Lantern",
	"Lantern",
	"Lantern",
	"Lantern",
}

-- What fills the rest of its ground, over and over in this order; what finds no place is left out
local Rest: { string } = {
	"House",
	"House",
	"GrainFarm",
	"House",
	"Market",
	"House",
	"House",
	"Bakery",
	"House",
	"Sawmill",
	"House",
	"Tavern",
	"House",
	"Sheepfold",
	"House",
	"Brewery",
	"House",
	"Weaver",
	"House",
	"School",
	"House",
	"MushroomCellar",
	"House",
	"TreeNursery",
	"House",
	"Quarry",
	"House",
	"Bathhouse",
	"House",
	"SoapMaker",
	"House",
	"Storehouse",
	"House",
	"HerbGarden",
	"House",
	"Cookhouse",
	"House",
	"Brickworks",
}

local stages = 0 -- of the grid with the most
for _, plan in Plans do
	stages = math.max(stages, #plan)
end

return table.freeze({
	Grids = table.freeze(Plans),
	Stages = stages,
	OldMoss = table.freeze(OldMoss),
	Rest = table.freeze(Rest),
})
