--!strict
-- Streets, tunnels and building ground made by hand, for golems without a player: Old Moss and the rivals of Battle Isle.
-- Sim/KingdomMaker lays them out with KingdomSim. Cells are column, row as in GridConfig. A stage is only laid out when a
-- kingdom needs its ground, so that small ones have few streets and little is dug.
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

local LeftShoulder: { Stage } = {
	{ -- the high street, two big fields and a few houses
		Strokes = { stroke("Road", 2, 9, 13, 9) },
		Lots = {
			lot(10, 11, 3, 3, 0),
			lot(13, 11, 3, 3, 0),
			lot(12, 7, 5, 3, 2),
			lot(4, 6, 5, 5, 2),
			lot(4, 12, 5, 5, 0),
			lot(14, 9, 1, 1),
			lot(1, 9, 1, 1),
		},
	},
	{ -- a back street behind the houses, a pond with a dock
		Strokes = {
			stroke("Road", 8, 2, 8, 16),
			stroke("Road", 9, 13, 14, 13),
			stroke("Road", 9, 5, 14, 5),
			stroke("Water", 1, 15, 4, 17),
		},
		Lots = {
			lot(10, 15, 3, 3, 0),
			lot(13, 15, 3, 3, 0),
			lot(10, 3, 3, 3, 2),
			lot(13, 3, 3, 3, 2),
			lot(6, 2, 3, 3, 3),
			lot(6, 16, 3, 3, 3, true),
			lot(7, 8, 1, 1),
			lot(7, 10, 1, 1),
			lot(9, 8, 1, 1),
		},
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
				stroke(item.Tool, columns + 1 - item.Right, item.Bottom, columns + 1 - item.Left, item.Top)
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
	{ -- a row of houses on the upper terrace
		Strokes = { stroke("Road", 1, 1, 21, 1) },
		Lots = {
			lot(8, 3, 3, 3),
			lot(14, 3, 3, 3),
			lot(5, 3, 3, 3),
			lot(17, 3, 3, 3),
			lot(2, 3, 3, 3),
			lot(20, 3, 3, 3),
			lot(10, 2, 1, 1),
			lot(12, 2, 1, 1),
		},
	},
	{ -- workshops and houses on the middle one, workshops on the lowest
		Strokes = {
			stroke("Road", 11, 2, 11, 11),
			stroke("Road", 1, 6, 21, 6),
			stroke("Road", 1, 11, 21, 11),
		},
		Lots = {
			lot(8, 8, 3, 3),
			lot(14, 8, 5, 3),
			lot(4, 8, 5, 3),
			lot(19, 8, 3, 3),
			lot(8, 13, 5, 3),
			lot(14, 13, 5, 3),
			lot(3, 13, 5, 3),
			lot(19, 13, 5, 3),
			lot(10, 7, 1, 1),
			lot(17, 7, 1, 1),
		},
	},
}

local Chest: { Stage } = {
	{ -- one gallery right under the heart
		Strokes = {
			stroke("Dig", 10, 10, 10, 14),
			stroke("Dig", 4, 10, 17, 12),
			stroke("Dig", 2, 18, 8, 18, "LeftShoulder"),
			stroke("Dig", 13, 18, 19, 18, "RightShoulder"),
			stroke("Dig", 10, 6, 10, 9, "Back"),
			stroke("Dig", 10, 1, 10, 4, "LeftLeg"),
			stroke("Dig", 6, 1, 9, 1, "LeftLeg"),
			stroke("Dig", 11, 1, 15, 1, "RightLeg"),
			stroke("Dig", 10, 19, 10, 19, "Skull"),
		},
		Lots = { lot(8, 10, 3, 3), lot(12, 10, 3, 3), lot(5, 10, 3, 3), lot(15, 10, 3, 3), lot(11, 12, 1, 1) },
	},
	{ -- a hall under it
		Strokes = {
			stroke("Dig", 1, 10, 3, 12),
			stroke("Dig", 18, 10, 20, 12),
			stroke("Dig", 10, 5, 10, 9),
			stroke("Dig", 1, 6, 20, 8),
			stroke("Dig", 1, 18, 4, 20),
			stroke("Dig", 17, 18, 20, 20),
		},
		Lots = {
			lot(7, 6, 5, 3),
			lot(13, 6, 5, 3),
			lot(3, 6, 3, 3),
			lot(18, 6, 5, 3),
			lot(3, 18, 3, 3),
			lot(18, 18, 3, 3),
			lot(2, 10, 3, 3),
			lot(19, 10, 3, 3),
		},
	},
	{ -- the deep hall, high enough for a forge
		Strokes = {
			stroke("Dig", 10, 4, 10, 4),
			stroke("Dig", 1, 1, 20, 4),
		},
		Lots = { lot(8, 1, 5, 4), lot(13, 1, 5, 4), lot(2, 1, 3, 4), lot(19, 1, 3, 4) },
	},
}

local Arm: { Stage } = {
	{
		Strokes = { stroke("Dig", 5, 6, 5, 8), stroke("Dig", 2, 6, 8, 8) },
		Lots = { lot(3, 6, 3, 3), lot(7, 6, 3, 3) },
	},
	{
		Strokes = { stroke("Dig", 5, 5, 5, 5), stroke("Dig", 1, 1, 9, 4) },
		Lots = { lot(3, 1, 5, 4), lot(7, 1, 3, 4) },
	},
}

local Leg: { Stage } = {
	{
		Strokes = { stroke("Dig", 5, 5, 5, 7), stroke("Dig", 2, 5, 8, 7) },
		Lots = { lot(3, 5, 3, 3), lot(7, 5, 3, 3) },
	},
	{
		Strokes = { stroke("Dig", 5, 4, 5, 4), stroke("Dig", 1, 1, 9, 3) },
		Lots = { lot(3, 1, 5, 3), lot(7, 1, 3, 3) },
	},
}

local Skull: { Stage } = {
	{
		Strokes = { stroke("Dig", 6, 2, 6, 8), stroke("Dig", 1, 1, 11, 4) },
		Lots = { lot(3, 1, 5, 4), lot(9, 1, 5, 4) },
	},
	{
		Strokes = { stroke("Dig", 6, 5, 6, 8), stroke("Dig", 1, 6, 11, 8) },
		Lots = { lot(3, 6, 5, 3), lot(9, 6, 5, 3) },
	},
}

local Crown: { Stage } = {
	{ -- a castle: a lane around the Keep, a wall with a gate, and a moat
		Strokes = {
			stroke("Road", 5, 12, 13, 12),
			stroke("Road", 5, 4, 5, 11),
			stroke("Road", 13, 4, 13, 11),
			stroke("Road", 6, 4, 12, 4),
			stroke("Road", 9, 13, 9, 13),
			stroke("Wall", 4, 3, 14, 3),
			stroke("Wall", 4, 4, 4, 13),
			stroke("Wall", 14, 4, 14, 13),
			stroke("Wall", 5, 13, 8, 13),
			stroke("Wall", 10, 13, 13, 13),
			stroke("Water", 3, 2, 15, 2),
			stroke("Water", 3, 3, 3, 14),
			stroke("Water", 15, 3, 15, 14),
			stroke("Water", 4, 14, 8, 14),
			stroke("Water", 10, 14, 14, 14),
		},
		Lots = {
			lot(9, 8, 7, 7, 2),
			lot(9, 13, 3, 1, 0),
			tower(4, 12),
			tower(14, 12),
			tower(4, 4),
			tower(14, 4),
		},
	},
}

local Plans: { [string]: { Stage } } = {
	Chest = Chest,
	LeftShoulder = LeftShoulder,
	RightShoulder = mirrored(LeftShoulder, 15),
	LeftArm = Arm,
	RightArm = Arm,
	Back = Back,
	LeftLeg = Leg,
	RightLeg = Leg,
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
	"Storehouse",
	"Market",
	"Barracks",
	"WayfarersHall",
	"RainBarrel",
	"RainBarrel",
	"BridgeHouse",
	"HerbGarden",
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
	"DripWell",
	"Tavern",
	"Lantern",
	"Lantern",
	"Lantern",
	"Lantern",
}

return table.freeze({ Grids = table.freeze(Plans), OldMoss = table.freeze(OldMoss) })
