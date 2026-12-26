--!strict
-- Streets, tunnels and building ground made by hand, for golems without a player: Old Moss and the rivals of Battle Isle.
-- Sim/KingdomMaker lays them out. Cells are column, row as in GridConfig. A stage is only laid out when a kingdom needs its
-- ground, so that small ones have few streets and little is dug.
--
-- With GridConfig.Caverns the six caves are caverns (CAVERNS.md): their ground is laid out like a deck's, with rock dug
-- away first. Those plans stand below the caves' own.
local GridConfig = require(script.Parent.GridConfig)
local Grid = require(script.Parent.Parent.Grid)
local LinkConfig = require(script.Parent.LinkConfig)
local LotFinder = require(script.Parent.Parent.Sim.LotFinder)

export type Stroke = LotFinder.Stroke
export type Lot = LotFinder.Lot
export type Stage = LotFinder.Stage -- lots of 1 x 1 are for lanterns, towers and trees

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
local SIZES: { [string]: { number } } = { h = { 3, 3 }, W = { 5, 3 }, F = { 5, 5 }, l = { 1, 1 } }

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

local TASTE: { [string]: LotFinder.Taste } = {
	Shoulder = { Slope = 1.2, Door = 0.1, Touch = 6, Front = 1, Most = 2.8, Apart = 2 },
	Back = { Slope = 0.8, Door = 0.1, Touch = 5, Front = 1, Most = 2.8, Apart = 2 },
	Shelf = { Slope = 0.4, Door = 0.1, Touch = 5, Front = 1, Most = 3.4, Apart = 1 },
	Crown = { Slope = 0.5, Door = 0.15, Touch = 4, Front = 0.5, Most = 3.2, Apart = 2 },
}

local function join(...: { Lot }): { Lot }
	local all: { Lot } = {}
	for _, lots in { ... } do
		table.move(lots, 1, #lots, #all + 1, all)
	end
	return all
end

-- Strokes and rings in the order in which they are painted
local function streets(...: any): { Stroke }
	local all: { Stroke } = {}
	for _, item in { ... } do
		if item.Tool then
			table.insert(all, item)
		else
			table.move(item, 1, #item, #all + 1, all)
		end
	end
	return all
end

local function wish(letter: string, count: number, water: boolean?): LotFinder.Wish
	local size = SIZES[letter]
	return { W = size[1], D = size[2], Count = count, Water = water }
end

-- The shoulders and the crown are mountains: their streets follow the outlines of the tiers (GridConfig.Mountains), and
-- LotFinder looks for ground beside them where houses stand along the slope and not across it.
-- A shoulder: a street round the summit and one round the foot, two rows of houses apart; lanes climb from one to
-- the other and over the top, and straight streets run past the mountain on the flat ground before and behind it.
local LeftShoulder: { Stage } = LotFinder.Stages("LeftShoulder", {
	{ -- the high street over the top, and the street round the summit
		Strokes = streets(LotFinder.Ring("LeftShoulder", "Road", 6, "In"), stroke("Road", 1, 18, 30, 18)),
		Wishes = { wish("F", 2), wish("W", 2), wish("h", 7), wish("l", 2) },
	},
	{ -- the street round the foot, a lane across, a brook that runs down the slope to the rim, with a dock
		Strokes = streets(
			stroke("Water", 12, 27, 12, 34),
			stroke("Road", 8, 31, 16, 31),
			LotFinder.Ring("LeftShoulder", "Road", 2, "Out"),
			stroke("Road", 16, 5, 16, 12),
			stroke("Road", 16, 24, 16, 31),
			stroke("Road", 4, 9, 5, 9, "LeftCliff1")
		),
		Wishes = { wish("h", 1, true), wish("W", 5), wish("h", 8), wish("l", 4) },
	},
	{ -- behind the mountain, with the ends of the stairs to the back and the bridge to the other shoulder (LinkConfig)
		Strokes = streets(stroke("Road", 1, 31, 7, 31), stroke("Road", 17, 31, 30, 31), stroke("Road", 28, 30, 28, 33)),
		Wishes = { wish("F", 2), wish("W", 2), wish("h", 12), wish("l", 6) },
	},
	{ -- and before it
		Strokes = streets(stroke("Road", 1, 5, 30, 5)),
		Wishes = { wish("W", 2), wish("h", 10), wish("l", 6) },
	},
}, TASTE.Shoulder)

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

-- The town that spills over from the shoulders: a street winds along his back, past the way out of the chest, and an
-- alley runs below it, where the houses thin out
local Back: { Stage } = LotFinder.Stages("Back", {
	{
		Strokes = streets(LotFinder.Ring("Back", "Road", 4, "Out"), stroke("Road", 22, 7, 22, 8)),
		Wishes = { wish("F", 1), wish("W", 3), wish("h", 9), wish("l", 4) },
	},
	{ -- up to the hollow behind his head, where the stairs from the shoulders end (LinkConfig)
		Strokes = streets(stroke("Road", 12, 1, 12, 7), stroke("Road", 31, 1, 31, 7), stroke("Road", 13, 1, 30, 1)),
		Wishes = { wish("W", 2), wish("h", 12), wish("l", 4) },
	},
	{ -- and down to where the rock begins
		Strokes = streets(
			stroke("Road", 22, 9, 22, 11),
			LotFinder.Ring("Back", "Road", 2, "Out"),
			stroke("Road", 14, 12, 14, 13, "BackCliff1")
		),
		Wishes = { wish("W", 1), wish("h", 8), wish("l", 5) },
	},
}, TASTE.Back)

-- A shelf in packed rock: a street along it from steps to steps, one row of houses behind the lip, and houses on both sides
-- as close as they get
local SHELF = { Front = 4.6, Turn = 0.012, Smooth = 12 } -- cells from the lip; radians from place to place; places to each side
local function shelf(id: GridConfig.GridId): { Stage }
	local axis, start = GridConfig.Mountains[id], Grid.Start(id)
	local strokes: { Stroke }, paved = {}, {} :: { { number } }
	local function isLand(column: number, row: number): boolean
		local cell = if Grid.Within(id, column, row) then Grid.Cell(id, column, row) else 0
		return cell > 0 and string.sub(start, cell, cell) ~= "x"
	end
	local function pave(column: number, row: number)
		if isLand(column, row) then
			table.insert(strokes, stroke("Road", column, row, column, row))
			table.insert(paved, { column, row })
		end
	end
	-- From cell to cell, never over a corner
	local function lead(from: { number }, to: { number })
		local column, row = from[1], from[2]
		pave(column, row)
		while column ~= to[1] or row ~= to[2] do
			if math.abs(to[1] - column) >= math.abs(to[2] - row) then
				column += math.sign(to[1] - column)
			else
				row += math.sign(to[2] - row)
			end
			pave(column, row)
		end
	end
	-- How far the lip is from the middle of the limb, all the way round it
	local lips: { { Turn: number, Far: number } } = {}
	local toLand = math.atan2(Grid.Of(id).Rows / 2 - axis.Row, Grid.Of(id).Columns / 2 - axis.Column)
	for index = -130, 130 do
		local turn = toLand + index * SHELF.Turn
		local far = 0
		for try = 1, 80 do
			if isLand(math.round(axis.Column + math.cos(turn) * try), math.round(axis.Row + math.sin(turn) * try)) then
				far = try
			end
		end
		if far > 0 then
			table.insert(lips, { Turn = turn, Far = far })
		end
	end
	local before: { number }? = nil
	for index, lip in lips do
		local sum, count = 0, 0
		for near = math.max(1, index - SHELF.Smooth), math.min(#lips, index + SHELF.Smooth) do
			sum += lips[near].Far
			count += 1
		end
		local far = sum / count - SHELF.Front
		local place =
			{ math.round(axis.Column + math.cos(lip.Turn) * far), math.round(axis.Row + math.sin(lip.Turn) * far) }
		if isLand(place[1], place[2]) then
			lead(before or place, place)
			before = place
		end
	end
	for _, config in LinkConfig.Links do
		local at = if config.A == id
			then { config.ColumnA, config.RowA }
			elseif config.B == id then { config.ColumnB, config.RowB }
			else nil
		if at then
			local best, least = at, math.huge
			for _, place in paved do
				local far = math.abs(place[1] - at[1]) + math.abs(place[2] - at[2])
				if far < least then
					best, least = place, far
				end
			end
			lead(at, best)
		end
	end
	return LotFinder.Stages(id, {
		{ Strokes = strokes, Wishes = { wish("W", 1), wish("h", 24), wish("l", 8) } },
	}, TASTE.Shelf)
end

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

-- The Keep on the summit, houses on the slope round it, and along the outer edge of the level fourth tier a moat with a wall
-- right behind it. The lane from the Keep is painted last: it makes the gate and the bridge, and between them
-- lies the way into the skull. Two streets end at the wall, where the towers stand.
local GATE, BRIDGE = 26, 27 -- rows
local MOAT = LotFinder.Ring("Crown", "Water", 4, "Out")
local Crown: { Stage } = LotFinder.Stages("Crown", {
	{
		Strokes = streets(
			MOAT,
			LotFinder.Behind("Crown", "Wall", 4, MOAT),
			stroke("Road", 13, 9, 13, GATE - 1),
			stroke("Road", 21, 13, 21, GATE - 1),
			stroke("Road", 20, 11, 20, 12),
			stroke("Road", 13, 13, 21, 13),
			stroke("Road", 13, 21, 21, 21),
			stroke("Road", 18, 22, 18, BRIDGE)
		),
		Lots = join(
			{ lot(17, 17, 7, 7, 2), lot(18, GATE, 3, 1, 0) },
			{ tower(13, GATE), tower(21, GATE), tower(13, 8), tower(20, 10) }
		),
		Wishes = { wish("W", 2), wish("h", 13), wish("l", 5) },
	},
	{ -- the town before the walls, along the quay all the way round, with the bridges to the shoulders on both sides
		Strokes = streets(
			LotFinder.Ring("Crown", "Road", 3, "Out"),
			stroke("Road", 18, BRIDGE + 1, 18, BRIDGE + 1),
			stroke("Road", 2, 21, 5, 21),
			stroke("Road", 32, 21, 33, 21)
		),
		Wishes = { wish("W", 4), wish("h", 18), wish("l", 10) },
	},
}, TASTE.Crown)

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

for _, side in { "LeftCliff", "RightCliff", "BackCliff" } do
	for index = 1, 3 do
		Plans[side .. index] = shelf((side .. index) :: GridConfig.GridId)
	end
end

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
