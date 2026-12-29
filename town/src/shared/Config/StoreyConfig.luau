--!strict
-- Floors above each other in a cavern (STOREYS.md): a storey is a grid of its own, right over its cavern. All lengths are
-- in cells. Only with GridConfig.Caverns on; GridConfig makes its grids and the stairs' ways from the lists here, so this
-- file may not ask GridConfig anything.
type Goods = { [string]: number }

-- Where the stairs to a storey stand, on the floor they start from and on the storey alike. `Column`, `Row`: the cell that
-- is the way (GridConfig.Ways): a road below and above. Left to Right, Front to Back: all cells the stairs take; above they
-- are the open stairwell. `Landing`: the floor beside it that comes with the stairs, a road.
export type Box = { Left: number, Right: number, Front: number, Back: number }
export type Stairs = {
	From: string, -- the grid they start on: the cavern, or the storey below
	Column: number,
	Row: number,
	Left: number,
	Right: number,
	Front: number,
	Back: number,
	Landing: Box,
}
export type Storey = {
	Over: string, -- its cavern
	Storey: number, -- 2 or 3: which floor it is, the cavern's own is 1
	Name: string,
	Order: number, -- after all other grids, a cavern's lower one first
	Stairs: Stairs,
}

-- Beside the mouth of a limb or the skull, whose cell (column `mouth`, row 1) is a road from birth: the stairs meet it
local function besideMouth(over: string, name: string, order: number, mouth: number): Storey
	return {
		Over = over,
		Storey = 2,
		Name = `{name}, Upper Floor`,
		Order = order,
		Stairs = {
			From = over,
			Column = mouth + 1,
			Row = 1,
			Left = mouth + 1,
			Right = mouth + 2,
			Front = 1,
			Back = 2,
			Landing = { Left = mouth, Right = mouth, Front = 1, Back = 2 },
		},
	}
end

local Storeys: { [string]: Storey } = {
	-- Where the road from the mouth comes into the first cavern (column 24), one on each side of it. All of this ground is
	-- open from birth; heart, hollow and road stay free. The landings of both lie over the road
	Chest2 = {
		Over = "Chest",
		Storey = 2,
		Name = "Chest, Second Floor",
		Order = 11,
		Stairs = {
			From = "Chest",
			Column = 25,
			Row = 18,
			Left = 25,
			Right = 26,
			Front = 17,
			Back = 18,
			Landing = { Left = 24, Right = 24, Front = 17, Back = 18 },
		},
	},
	Chest3 = {
		Over = "Chest",
		Storey = 3,
		Name = "Chest, Third Floor",
		Order = 12,
		Stairs = {
			From = "Chest2",
			Column = 23,
			Row = 18,
			Left = 22,
			Right = 23,
			Front = 17,
			Back = 18,
			Landing = { Left = 24, Right = 24, Front = 17, Back = 18 },
		},
	},
	LeftArm2 = besideMouth("LeftArm", "Left Arm", 13, 11),
	RightArm2 = besideMouth("RightArm", "Right Arm", 14, 11),
	LeftLeg2 = besideMouth("LeftLeg", "Left Leg", 15, 11),
	RightLeg2 = besideMouth("RightLeg", "Right Leg", 16, 11),
	Skull2 = besideMouth("Skull", "Skull", 17, 16),
}

local High: { [number]: number } = { [2] = 7, [3] = 12 }
local Needs: { [number]: number } = { [2] = 3, [3] = 4 }
-- For the stairs and their landing. A town of forty can pay the first
local Price: { [number]: { Goods: Goods, Coins: number } } = {
	[2] = { Goods = { Wood = 80, Stone = 40 }, Coins = 150 },
	[3] = { Goods = { Wood = 120, Planks = 40, Bricks = 30 }, Coins = 800 },
}

return table.freeze({
	Storeys = table.freeze(Storeys),
	High = table.freeze(High), -- of a storey's floor over the cavern's
	Needs = table.freeze(Needs), -- the ceiling level (CarveConfig.Ceilings) that must be over all of a storey's floor
	Price = table.freeze(Price),
	Cell = table.freeze({ Wood = 1 }) :: Goods, -- a cell of floor; all of it comes back when the cell is taken away
	Toil = 1, -- how long a cell of floor takes, in cells of plain rock beside the heart
	AskFrom = 25, -- people: from then on they ask for the first stairs themselves (KingdomRequestConfig.SecondFloor)
	MostMarks = 300, -- cells of floor marked and not yet laid, in all storeys
	-- For drawing: a floor's edge has a post at least every so many cells
	PostEvery = 5,
	-- They fit a cavern, but not a storey: they work in rock or ground, or need a spring
	Grounded = table.freeze({
		Quarry = true,
		CoalPit = true,
		OreMine = true,
		ClayPit = true,
		DripWell = true,
		Springs = true,
	}) :: {
		[string]: boolean,
	},
})
