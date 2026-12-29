--!strict
-- The kingdom as a place to walk in (HERO.md, "The space"): the player's hero is as small as the tiny people, so the whole
-- kingdom stands around them on a stage, InsideConfig.Scale times as big as on the golem. This tells where everything is
-- there, what a body can't pass, where it climbs and where the doors between the districts are.
--
-- Pure: no CFrame and no Instance, so it runs in the tests. The stage's own space is studs from the middle of the root of a
-- golem that stands upright and looks to -Z, as a body's own space is. No body part is turned there, so the frame of a
-- part is only a place: CFrame.new(Inside.Frame(grid)) for whoever builds the stage.
--
-- With GridConfig.Caverns the six caves are caverns (CAVERNS.md): wide floors that are not on the golem at all. Each has
-- a flat ground of its own far under the decks, held by a part of its own on the stage's host (Inside.Carrier).
--
-- Over a cavern lie its storeys (STOREYS.md): timber floors in the same frame, Inside.Level tells how high. No door leads
-- up; one walks up the stairs.
local Carve = require(script.Parent.Carve)
local CarveConfig = require(script.Parent.Config.CarveConfig)
local CavernStyle = require(script.Parent.Config.CavernStyle)
local CityConfig = require(script.Parent.Config.CityConfig)
local CityPeopleConfig = require(script.Parent.Config.CityPeopleConfig)
local GolemShape = require(script.Parent.Config.GolemShape)
local Grid = require(script.Parent.Grid)
local GridConfig = require(script.Parent.Config.GridConfig)
local InsideConfig = require(script.Parent.Config.InsideConfig)
local KingdomTypes = require(script.Parent.KingdomTypes)
local StoreyShape = require(script.Parent.StoreyShape)
local StoreyStyle = require(script.Parent.Config.StoreyStyle)

type GridId = GridConfig.GridId
type State = KingdomTypes.KingdomState
type Building = KingdomTypes.Building

-- Something a body can't pass: a block that stands straight in the stage, or, of kind "Hill", a plate that lies on a slope:
-- Right and Up are then the ways its Size.X and Size.Y run, both one stud long. The same Key always means the same block, so
-- whoever builds them keeps those whose key is still there and makes only the new ones.
-- Caves: "Rock", "Platform" (a floor), "Building", "Back", "Side", "Bottom", "Roof", "Front" (unseen, at the open side).
-- Decks: "Ground", "Hill", "Water", "Wall" (of the kingdom), "Building", "Rim" (unseen, round the deck).
-- Caverns: "Ground", "Rock" (thin walls along the line round open ground, far higher than they are drawn), "Water", "Building".
-- Storeys: "Floor", "Rail" (unseen, round the floor and the stairs), "Stairs" (plates on a slope), "Post", "Building".
-- `Turn`: such a wall that lies aslant, turned round the upright axis as CFrame.Angles(0, Turn, 0) does it. `Right` and
-- `Up`: a plate on a slope lies along these.
export type Box = {
	Key: string,
	Center: Vector3,
	Size: Vector3,
	Kind: string,
	Turn: number?,
	Right: Vector3?,
	Up: Vector3?,
}
-- A ladder: fill the block with trusses. "Ladder" in a cave, as wide as its cell, from the ground of Cell up to the floor
-- of Top; one gets off onto every ledge beside it on the way. "Terrace" on a deck, where a road goes down a terrace.
export type Climb = {
	Key: string,
	Grid: GridId,
	Kind: "Ladder" | "Terrace",
	Cell: number, -- the ground it stands on
	Top: number, -- the cell whose floor it reaches
	Center: Vector3,
	Size: Vector3,
}
-- One end of a way of GridConfig.Ways. Whoever walks into the block (Center, Size) of an open door stands at Arrive next,
-- in the grid To.Grid. A door is shut while one of its two grids is not open; People is what the far one asks for.
export type Door = {
	Key: string,
	Grid: GridId,
	Cell: number,
	To: Grid.Spot,
	Name: string, -- of the district behind it
	Open: boolean,
	People: number,
	Center: Vector3,
	Size: Vector3,
	Arrive: Vector3,
	Face: Vector3?, -- the way one looks who arrives, where that matters: into a cavern, away from its mouth
}

local Inside = {
	Scale = InsideConfig.Scale,
}

local SCALE = InsideConfig.Scale
local CELL = InsideConfig.Cell
local WALL = InsideConfig.Wall
local GROUND = InsideConfig.Ground
local TRUSS = InsideConfig.Truss
local RIM = InsideConfig.Rim
local ROCK, FLOOR = string.byte("0"), string.byte("2")
local ROAD, FREE, WATER, KINGDOM_WALL, NOTHING =
	string.byte("r"), string.byte("."), string.byte("w"), string.byte("#"), string.byte("x")
local SHELVES = 8 -- more than any deck has
local NEAR = 1e-6 -- body units: a place on a floor belongs to the cell over it

-- Is the hero's game on? Its two switches belong together: in the caves without caverns a hero walks through the back wall
-- and is gone (seen in Studio), so InsideConfig.Enabled alone does nothing. Nobody else reads that line.
function Inside.On(): boolean
	return InsideConfig.Enabled and GridConfig.Caverns
end

-- Where things stand ------------------------------------------------------------------------------------------------

-- The body parts of a golem at rest: no joint is turned, so each is its parent's place and the joint's two ends. He stands
-- upright here and not hunched as outside, so that there is rock enough between the head and what lies under it
local FRAMES: { [string]: Vector3 } = {}
do
	local places: { [string]: Vector3 } = { Root = Vector3.zero }
	for _, joint in GolemShape.Joints do
		local place = places[joint.Parent] + joint.C0 - (GolemShape.Hunch[joint.Name] or Vector3.zero) - joint.C1
		places[joint.Part] = place
		FRAMES[joint.Part] = place * SCALE
	end
end

-- Caverns: MARGIN cells of rock are drawn round each, and a way out goes on into it for PASSAGE cells
local CAVERNS = GridConfig.Caverns
local MARGIN = CavernStyle.Margin
local PASSAGE = math.min(CavernStyle.Mouth.Long, MARGIN - 1)

local function isCavern(id: GridId): boolean
	return CAVERNS and GridConfig.Grids[id].Kind == "Cavern"
end

local isStorey = StoreyShape.Is

-- Caverns and their storeys lie on the stage alone: a golem's body has nothing of them.
function Inside.IsStaged(grid: GridId): boolean
	return isCavern(grid) or isStorey(grid)
end

-- The part of the stage's host that holds a grid: of a storey its cavern's
function Inside.Carrier(grid: GridId): string
	return if Inside.IsStaged(grid) then `Cavern{Grid.Storeys(grid)[1]}` else GridConfig.Grids[grid].BodyPart
end

-- The chest in the middle, an arm on each side of it; behind it the skull, where its stairs come up, and the legs at the
-- back corners, whose mouths look at the chest's. All rock lies apart from all other rock.
if CAVERNS then
	local function half(id: GridId): (number, number)
		local config = GridConfig.Grids[id]
		return (config.Columns / 2 + MARGIN) * CELL, (config.Rows / 2 + MARGIN) * CELL
	end
	local gap, level = InsideConfig.Cavern.Gap, InsideConfig.Cavern.Level
	local chestWide, chestLong = half("Chest")
	local skullWide, skullLong = half("Skull")
	local behind = chestLong + gap
	local function hold(id: GridId, x: number, z: number)
		FRAMES[Inside.Carrier(id)] = Vector3.new(x, level, z)
	end
	hold("Chest", 0, 0)
	hold("Skull", 0, behind + skullLong)
	for side, limbs in { [-1] = { "LeftArm", "LeftLeg" }, [1] = { "RightArm", "RightLeg" } } :: { [number]: { GridId } } do
		local armWide = half(limbs[1])
		local legWide, legLong = half(limbs[2])
		hold(limbs[1], side * (chestWide + gap + armWide), 0)
		hold(limbs[2], side * (skullWide + gap + legWide), behind + legLong)
	end
end

-- Where every R15 part of the stage's host stands, and with caverns the part that holds each (Inside.Carrier): anchored, unseen, not turned, with BodyScale = Inside.Scale on the host
function Inside.PartFrames(): { [string]: Vector3 }
	return table.clone(FRAMES)
end

-- Where the body part that holds a grid stands
function Inside.Frame(grid: GridId): Vector3
	return FRAMES[Inside.Carrier(grid)]
end

-- How high the flat floor of a cavern or a storey lies
local function levelOf(grid: GridId): number
	return Inside.Frame(grid).Y + Grid.HighOf(grid) * CELL
end
Inside.Level = levelOf

-- Where the stage of a player's slot has its origin in the world
function Inside.Origin(slot: number): Vector3
	return InsideConfig.Origin + InsideConfig.Apart * slot
end

-- The middle of a cell's floor. The same place as Grid.Look gives on the stage's host, but for a cavern: that one hangs
-- on its Carrier, not on the BodyPart that Grid.Look asks for.
function Inside.Place(grid: GridId, cell: number): Vector3
	return Inside.Frame(grid) + Grid.Place(grid, cell) * SCALE
end

-- The cell at a place: seen from the front in a cave, from above on a deck. Nil outside the grid, however near.
function Inside.CellAt(grid: GridId, position: Vector3): number?
	local place = (position - Inside.Frame(grid)) / SCALE
	if GridConfig.Grids[grid].Kind == "Cave" then
		place += Vector3.new(0, NEAR, 0)
	end
	return Grid.CellAt(grid, place)
end

-- The room of a cave, and the box a deck lies in: the lowest and the highest corner
function Inside.Room(grid: GridId): (Vector3, Vector3)
	local config, frame = GridConfig.Grids[grid], Inside.Frame(grid)
	if config.Kind == "Cave" then
		local low, high = Grid.Room(grid)
		return frame + low * SCALE, frame + high * SCALE
	end
	local first, last = Inside.Place(grid, 1), Inside.Place(grid, config.Columns * config.Rows)
	if Inside.IsStaged(grid) then
		local floor = levelOf(grid)
		return Vector3.new(first.X - CELL / 2, floor, first.Z - CELL / 2),
			Vector3.new(last.X + CELL / 2, floor + InsideConfig.Sky, last.Z + CELL / 2)
	end
	local highest = frame.Y + config.Center.Y * SCALE
	return Vector3.new(
		first.X - CELL / 2,
		last.Y - Grid.Rise(grid, config.Columns, config.Rows) * SCALE,
		first.Z - CELL / 2
	),
		Vector3.new(last.X + CELL / 2, highest + InsideConfig.Sky, last.Z + CELL / 2)
end

local function cellsOf(state: State, id: GridId): string
	local land = state.Land[id]
	return if land then land.Cells else Grid.Start(id)
end

type Room = {
	Columns: number,
	Rows: number,
	Left: number,
	Right: number,
	Bottom: number,
	Top: number,
	Middle: number, -- along Z
	Back: number,
	Front: number,
	Out: number, -- the way from the back to the open front along Z, -1 or 1
}
local rooms: { [GridId]: Room } = {}
for id, config in GridConfig.Grids do
	if config.Kind == "Cave" then
		local low, high = Inside.Room(id)
		local out = if config.Faces == "Back" then 1 else -1
		rooms[id] = {
			Columns = config.Columns,
			Rows = config.Rows,
			Left = low.X,
			Right = high.X,
			Bottom = low.Y,
			Top = high.Y,
			Middle = (low.Z + high.Z) / 2,
			Back = if out > 0 then low.Z else high.Z,
			Front = if out > 0 then high.Z else low.Z,
			Out = out,
		}
	end
end

-- The grid a place is in: inside a cave's room, or over a deck's ground, no higher than InsideConfig.Sky. The passages out
-- of a cavern belong to it. Of floors above each other it is the highest one under the place. With `state` only one that is
-- open and has a floor there: whoever stands under the hole of a floor is not on it. `now` is the grid it was before: on
-- the stairs one floor ends a little lower than it begins, so that nobody flickers between two.
function Inside.GridAt(position: Vector3, state: State?, now: GridId?): GridId?
	for _, id in Grid.Ids do
		local room = rooms[id]
		if
			room
			and position.X >= room.Left
			and position.X <= room.Right
			and position.Y >= room.Bottom - 0.5
			and position.Y <= room.Top
			and position.Z >= math.min(room.Back, room.Front)
			and position.Z <= math.max(room.Back, room.Front)
		then
			return id
		end
	end
	for _, id in Grid.Ids do
		if isStorey(id) then
			continue -- with its cavern
		elseif isCavern(id) then
			local low, high = Inside.Room(id)
			local cell = Inside.CellAt(id, position)
			local stack = Grid.Storeys(id)
			for index = #stack, 2, -1 do
				local storey = stack[index]
				local over = position.Y - levelOf(storey)
				if cell == nil or over > InsideConfig.Sky then
					continue
				elseif state == nil then
					if over >= -0.5 then
						return storey
					end
				elseif
					state.Open[storey]
					and over >= (if storey == now then -InsideConfig.Storey.Down else InsideConfig.Storey.Up)
					and (Grid.IsWell(storey, cell) or string.byte(cellsOf(state, storey), cell) ~= NOTHING)
				then
					return storey
				end
			end
			local around = PASSAGE * CELL
			if
				position.X >= low.X - around
				and position.X <= high.X + around
				and position.Z >= low.Z - around
				and position.Z <= high.Z + around
				and position.Y >= low.Y - 0.5
				and position.Y <= high.Y
			then
				return id
			end
		elseif rooms[id] == nil then
			local cell = Inside.CellAt(id, position)
			local floor = if cell then Inside.Place(id, cell).Y else 0
			if cell and position.Y >= floor - 0.5 and position.Y <= floor + InsideConfig.Sky then
				return id
			end
		end
	end
	return nil
end

-- Blocks -------------------------------------------------------------------------------------------------------------

local function block(
	key: string,
	kind: string,
	x1: number,
	x2: number,
	y1: number,
	y2: number,
	z1: number,
	z2: number
): Box
	return {
		Key = key,
		Kind = kind,
		Center = Vector3.new((x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2),
		Size = Vector3.new(math.abs(x2 - x1), math.abs(y2 - y1), math.abs(z2 - z1)),
	}
end

type Rect = { Left: number, Bottom: number, Right: number, Top: number, Value: number }

-- Covers the cells of a stretch of a grid with few rectangles, greedily: along the row as far as it goes, then up while the
-- whole row goes on. `value` tells what is in a cell; 0 is nothing, and only cells of one value go together. No rectangle
-- leaves its square of `chunk` cells, so what changes in one square never moves a rectangle in another.
local function cover(
	left: number,
	right: number,
	bottom: number,
	top: number,
	chunk: number,
	value: (column: number, row: number) -> number
): { Rect }
	local rects: { Rect } = {}
	local wide = right - left + 1
	local done: { [number]: boolean } = {}
	for chunkBottom = bottom, top, chunk do
		local chunkTop = math.min(top, chunkBottom + chunk - 1)
		for chunkLeft = left, right, chunk do
			local chunkRight = math.min(right, chunkLeft + chunk - 1)
			for row = chunkBottom, chunkTop do
				for column = chunkLeft, chunkRight do
					local index = (row - bottom) * wide + column - left
					local found = if done[index] then 0 else value(column, row)
					if found == 0 then
						continue
					end
					local last = column
					while last < chunkRight and not done[index + last + 1 - column] and value(last + 1, row) == found do
						last += 1
					end
					local high = row
					while high < chunkTop do
						local whole = true
						for across = column, last do
							if done[(high + 1 - bottom) * wide + across - left] or value(across, high + 1) ~= found then
								whole = false
								break
							end
						end
						if not whole then
							break
						end
						high += 1
					end
					for up = row, high do
						for across = column, last do
							done[(up - bottom) * wide + across - left] = true
						end
					end
					table.insert(rects, { Left = column, Bottom = row, Right = last, Top = high, Value = found })
				end
			end
		end
	end
	return rects
end

local function named(letter: string, rect: Rect): string
	return `{letter}{rect.Left}_{rect.Bottom}_{rect.Right}_{rect.Top}`
end

local function landOf(state: State, id: GridId): Carve.Land
	return state.Land[id] or { Cells = Grid.Start(id), Found = "" }
end

-- First and last column, first and last row of what a building stands on
local function bounds(building: Building): (number, number, number, number)
	local left, right, bottom, top = math.huge, 0, math.huge, 0
	for _, cell in Grid.Footprint(building.Grid, building.Kind, building.Plot, building.Turn) do
		local column, row = Grid.At(building.Grid, cell)
		left, right = math.min(left, column), math.max(right, column)
		bottom, top = math.min(bottom, row), math.max(top, row)
	end
	return left, right, bottom, top
end

-- Caves --------------------------------------------------------------------------------------------------------------

type Ladder = { Foot: number, Rise: number }
type Candidate = { Foot: number, Side: number, Rise: number, Rank: number }

-- Where the hero needs a ladder, found as the people's are (client/City/Walks, linkCave): every dug cell lies in a shaft
-- with ground at its foot; a floor ends a shaft. Ground beside ground is walked, one cell higher is hopped, and only as
-- many ladders are put up as it takes to join the rest, the shortest first and always in the same order. Unlike the people
-- the hero does not jump over the mouth of a shaft, so now and then there is a ladder more than theirs. Also tells the
-- floors that a ladder comes up through.
local function laddersIn(state: State, id: GridId): ({ Ladder }, { [number]: boolean })
	local room = rooms[id]
	local columns, rows = room.Columns, room.Rows
	local count = columns * rows
	local cells = cellsOf(state, id)
	local foot = table.create(count, 0)
	local ground: { number } = {}
	for cell = 1, count do
		local now = string.byte(cells, cell)
		if now ~= ROCK then
			local below = cell - columns
			if below >= 1 and foot[below] > 0 and now ~= FLOOR then
				foot[cell] = foot[below]
			else
				foot[cell] = cell
				table.insert(ground, cell)
			end
		end
	end

	-- A ladder before a house counts as longer, twice that before its door
	local crowded = table.create(count, 0)
	for _, building in state.Buildings do
		if building.Grid == id and CityConfig[building.Kind] then
			local middle = (building.Plot - 1) % columns + 1
			for _, cell in Grid.Footprint(id, building.Kind, building.Plot, building.Turn) do
				crowded[cell] = if (cell - 1) % columns + 1 == middle then 2 else 1
			end
		end
	end

	local parent: { [number]: number } = {}
	local function find(cell: number): number
		while parent[cell] do
			cell = parent[cell]
		end
		return cell
	end
	local function join(a: number, b: number): boolean
		a, b = find(a), find(b)
		if a == b then
			return false
		end
		parent[math.max(a, b)] = math.min(a, b)
		return true
	end

	local noisy = CityPeopleConfig.LadderNoise
	local candidates: { Candidate } = {}
	for _, cell in ground do
		local column, row = (cell - 1) % columns + 1, (cell - 1) // columns + 1
		local under = if row > 1 then foot[cell - columns] else 0
		if under > 0 then
			-- Up through a floor, where there is no other way
			local rise = row - ((under - 1) // columns + 1)
			table.insert(candidates, {
				Foot = under,
				Side = 0,
				Rise = rise,
				Rank = ((rise + 2 + (crowded[under] + crowded[cell]) * noisy) * count + under) * 2,
			})
		end
		for side = -1, 1, 2 do
			if column + side < 1 or column + side > columns or foot[cell + side] == 0 then
				continue
			end
			-- This ground is the higher one, or both are level
			local other = foot[cell + side]
			local rise = row - ((other - 1) // columns + 1)
			if rise <= 1 then
				join(cell, other)
			else
				local noise = 0
				for up = 0, rise do
					noise = math.max(noise, crowded[other + up * columns])
				end
				table.insert(candidates, {
					Foot = other,
					Side = -side, -- of the ladder on which the ledge is
					Rise = rise,
					Rank = ((rise + noise * noisy) * count + other) * 2 + (if side == 1 then 1 else 0),
				})
			end
		end
	end
	table.sort(candidates, function(a: Candidate, b: Candidate): boolean
		return a.Rank < b.Rank
	end)

	local rises: { [number]: number } = {}
	local hatches: { [number]: boolean } = {}
	for _, candidate in candidates do
		local top = candidate.Foot + candidate.Rise * columns
		if join(candidate.Foot, top + candidate.Side) then
			rises[candidate.Foot] = math.max(rises[candidate.Foot] or 0, candidate.Rise)
			if candidate.Side == 0 then
				hatches[top] = true
			end
		end
	end
	local ladders: { Ladder } = {}
	for _, cell in ground do
		if rises[cell] then
			table.insert(ladders, { Foot = cell, Rise = rises[cell] })
		end
	end
	return ladders, hatches
end

-- Where a ladder stands in the depth of a cave's room: its middle, and the side of it the hero climbs
local function ladderAt(room: Room): (number, number)
	local half = math.abs(room.Front - room.Middle)
	local middle = room.Middle + room.Out * math.min(InsideConfig.LadderOut, half - TRUSS)
	return middle, middle + room.Out * TRUSS / 2
end

local function caveSolids(state: State, id: GridId): { Box }
	local room = rooms[id]
	local columns, rows = room.Columns, room.Rows
	local cells = cellsOf(state, id)
	local low, high = math.min(room.Back, room.Front), math.max(room.Back, room.Front)
	local boxes: { Box } = {
		block(
			"Back",
			"Back",
			room.Left - WALL,
			room.Right + WALL,
			room.Bottom - WALL,
			room.Top + WALL,
			room.Back,
			room.Back - room.Out * WALL
		),
		block(
			"Front",
			"Front",
			room.Left - WALL,
			room.Right + WALL,
			room.Bottom - WALL,
			room.Top + WALL,
			room.Front,
			room.Front + room.Out * WALL
		),
		block("Left", "Side", room.Left - WALL, room.Left, room.Bottom - WALL, room.Top + WALL, low, high),
		block("Right", "Side", room.Right, room.Right + WALL, room.Bottom - WALL, room.Top + WALL, low, high),
		block("Bottom", "Bottom", room.Left, room.Right, room.Bottom - WALL, room.Bottom, low, high),
		block("Roof", "Roof", room.Left, room.Right, room.Top, room.Top + WALL, low, high),
	}
	local function x(column: number): number -- of its left edge
		return room.Left + (column - 1) * CELL
	end
	local function y(row: number): number -- of its floor
		return room.Bottom + (row - 1) * CELL
	end

	for _, rect in
		cover(1, columns, 1, rows, InsideConfig.Chunk, function(column: number, row: number): number
			return if string.byte(cells, (row - 1) * columns + column) == ROCK then 1 else 0
		end)
	do
		table.insert(
			boxes,
			block(named("R", rect), "Rock", x(rect.Left), x(rect.Right + 1), y(rect.Bottom), y(rect.Top + 1), low, high)
		)
	end

	-- Floors over open space; over rock the rock is the ground
	local _, hatches = laddersIn(state, id)
	local thick = InsideConfig.Platform
	for _, rect in
		cover(1, columns, 2, rows, InsideConfig.Chunk, function(column: number, row: number): number
			local cell = (row - 1) * columns + column
			return if string.byte(cells, cell) == FLOOR
					and string.byte(cells, cell - columns) ~= ROCK
					and not hatches[cell]
				then row
				else 0
		end)
	do
		local top = y(rect.Bottom)
		table.insert(
			boxes,
			block(named("P", rect), "Platform", x(rect.Left), x(rect.Right + 1), top - thick, top, low, high)
		)
	end
	local _, climbed = ladderAt(room)
	local hole = climbed + room.Out * InsideConfig.Hatch
	for cell in hatches do
		local column, row = (cell - 1) % columns + 1, (cell - 1) // columns + 1
		local top = y(row)
		local behind = climbed - room.Out * TRUSS
		table.insert(
			boxes,
			block(`Pa{column}_{row}`, "Platform", x(column), x(column + 1), top - thick, top, room.Back, behind)
		)
		if (room.Front - hole) * room.Out > 1 then
			table.insert(
				boxes,
				block(`Pb{column}_{row}`, "Platform", x(column), x(column + 1), top - thick, top, hole, room.Front)
			)
		end
	end

	local before = room.Back + (room.Front - room.Back) * InsideConfig.BuildingDepth
	for _, building in state.Buildings do
		if building.Grid == id and CityConfig[building.Kind] then
			local left, right, bottom, top = bounds(building)
			if right >= left then
				local key = `B{building.Id}:{left}_{bottom}_{right}_{top}`
				table.insert(
					boxes,
					block(key, "Building", x(left), x(right + 1), y(bottom), y(top + 1), room.Back, before)
				)
			end
		end
	end
	return boxes
end

local function caveClimbs(state: State, id: GridId): { Climb }
	local room = rooms[id]
	local climbs: { Climb } = {}
	local middle = ladderAt(room)
	for _, ladder in laddersIn(state, id) do
		local foot = Inside.Place(id, ladder.Foot)
		local tall = ladder.Rise * CELL
		table.insert(climbs, {
			Key = `L{ladder.Foot}_{ladder.Rise}`,
			Grid = id,
			Kind = "Ladder" :: "Ladder",
			Cell = ladder.Foot,
			Top = ladder.Foot + ladder.Rise * room.Columns,
			Center = Vector3.new(foot.X, foot.Y + tall / 2, middle),
			Size = Vector3.new(CELL, tall, TRUSS),
		})
	end
	return climbs
end

-- Decks --------------------------------------------------------------------------------------------------------------

type Deck = {
	Columns: number,
	Rows: number,
	Left: number, -- of the first column's edge
	Levels: { number }, -- by terrace, from 0: how high its flat ground lies
	Front: { number }, -- by row: its edge towards the golem's front
	Rise: { number }, -- by cell: how far the ground in its middle lies over its terrace, in studs
	Highest: number, -- of those
	Boxes: { Box }, -- ground, hills and rim: these never change
}
local decks: { [GridId]: Deck } = {}

-- Slopes: the ground as few plates, each a plane through the heights of the cells it lies on

-- Height in the middle of a rectangle, and studs up for each stud. WithX: the sides that run straight run with X, not Z
type Plane = { Up: number, AlongX: number, AlongZ: number, WithX: boolean }
local HILL = InsideConfig.Hill

-- A plate whose top is this plane over x1..x2, z1..z2. One pair of its sides runs with X or with Z. If it tilts both ways the
-- other two stand askew, seen from above, so it has to be `lean` studs longer to cover all four corners.
local function leanOf(plane: Plane, alongX: boolean, short: number): number
	local with = if alongX then plane.AlongX else plane.AlongZ
	return plane.AlongX * plane.AlongZ / (1 + with * with) * short
end
local function plate(key: string, x1: number, x2: number, z1: number, z2: number, plane: Plane): Box
	local a, b = plane.AlongX, plane.AlongZ
	local wide, deep = x2 - x1, z2 - z1
	local size = math.sqrt(1 + a * a + b * b)
	local up = Vector3.new(-a / size, 1 / size, -b / size)
	local right: Vector3
	local long: Vector3
	local lean = math.abs(leanOf(plane, plane.WithX, if plane.WithX then deep else wide))
	if plane.WithX then
		local run = math.sqrt(1 + a * a)
		right = Vector3.new(1 / run, a / run, 0)
		long = Vector3.new((wide + lean) * run, HILL.Thick, deep * size / run)
	else
		local run = math.sqrt(1 + b * b)
		right = Vector3.new(run / size, a / (run * size), -a * b / (run * size))
		long = Vector3.new(wide * size / run, HILL.Thick, (deep + lean) * run)
	end
	return {
		Key = key,
		Kind = "Hill",
		Center = Vector3.new((x1 + x2) / 2, plane.Up, (z1 + z2) / 2) - up * (HILL.Thick / 2),
		Size = long,
		Right = right,
		Up = up,
	}
end

-- Covers the rows first..last of a deck, one terrace, with plates: always the biggest rectangle next that a plane fits.
-- Between the middles of cells a mountain's ground is bilinear, so the rectangles go from middle to middle: there the slope
-- may bend, and a plane is furthest off at a corner. Where a single square is too crooked for a plane, as round the crown's
-- level ring, the same again with half cells.
local ALONG = { true, false }
type Best = { Column: number, Row: number, Wide: number, Deep: number, Plane: Plane? }
local function plates(id: GridId, deck: Deck, first: number, last: number)
	local columns = deck.Columns
	local level = deck.Levels[Grid.Shelf(id, first)]
	local start = Grid.Start(id)
	local wide2, deep2 = 2 * columns + 1, 2 * (last - first + 1) + 1 -- lines, half a cell apart, from edge to edge
	local heights: { number } = table.create(wide2 * deep2, 0)
	for row = 0, deep2 - 1 do
		for column = 0, wide2 - 1 do
			heights[row * wide2 + column + 1] = Grid.Rise(id, 0.5 + column / 2, first - 0.5 + row / 2) * SCALE
		end
	end
	-- Lines count from 0 at the deck's edge: line 1 is the middle of the first column, line 3 of the second. The outermost
	-- half cells go with their neighbours
	local function outer(from: number, to: number, most: number): (number, number)
		return if from <= 1 then 0 else from, if to >= most - 2 then most - 1 else to
	end
	-- The plane that is nearest to the ground between these lines, and how far off it is at most
	local function fit(c1: number, c2: number, r1: number, r2: number): (Plane, number)
		c1, c2 = outer(c1, c2, wide2)
		r1, r2 = outer(r1, r2, deep2)
		local count = (c2 - c1 + 1) * (r2 - r1 + 1)
		local middleX, middleZ = (c1 + c2) / 2, (r1 + r2) / 2
		local sum, alongX, alongZ, sizeX, sizeZ = 0, 0, 0, 0, 0
		for r = r1, r2 do
			local dz = r - middleZ
			for c = c1, c2 do
				local h, dx = heights[r * wide2 + c + 1], c - middleX
				sum += h
				alongX += h * dx
				alongZ += h * dz
				sizeX += dx * dx
				sizeZ += dz * dz
			end
		end
		local mean = sum / count
		alongX, alongZ = alongX / sizeX, alongZ / sizeZ
		local low, high = math.huge, -math.huge
		for r = r1, r2 do
			local base = mean + (r - middleZ) * alongZ
			for c = c1, c2 do
				local off = heights[r * wide2 + c + 1] - base - (c - middleX) * alongX
				low, high = math.min(low, off), math.max(high, off)
			end
		end
		local off = (high - low) / 2
		local plane: Plane = {
			Up = level + mean + (low + high) / 2,
			AlongX = alongX * 2 / CELL,
			AlongZ = alongZ * 2 / CELL,
			WithX = true,
		}
		if off > HILL.Off then
			return plane, off
		end
		-- What reaches out beyond two of the corners must not stand up from the ground either: the way that is better
		local best = math.huge
		for _, withX in ALONG do
			local lean = leanOf(plane, withX, if withX then r2 - r1 else c2 - c1)
			local most = off
			for side = -1, 1, 2 do
				local c, r = (c2 - c1) / 2 * side, (r2 - r1) / 2 * side
				if withX then
					r *= -math.sign(lean)
					c += math.abs(lean) * side
				else
					c *= -math.sign(lean)
					r += math.abs(lean) * side
				end
				local up = mean + (low + high) / 2 + c * alongX + r * alongZ
				c, r = middleX + c, middleZ + r
				-- Beside the deck nobody walks
				if c >= 0 and c <= wide2 - 1 and r >= 0 and r <= deep2 - 1 then
					most = math.max(most, up - Grid.Rise(id, 0.5 + c / 2, first - 0.5 + r / 2) * SCALE)
				end
			end
			if most < best then
				best, plane.WithX = most, withX
			end
		end
		return plane, best
	end
	-- Pieces, half a cell wide each, by their first lines. Not wanted: level ground, which is there already, and none at all
	local done: { boolean } = table.create(wide2 * deep2, false)
	for row = 1, deep2 - 4, 2 do
		for column = 1, wide2 - 4, 2 do
			local most, ground = 0, false
			for dz = 0, 2, 2 do
				for dx = 0, 2, 2 do
					most = math.max(most, heights[(row + dz) * wide2 + column + dx + 1])
					local cell = (first - 1 + (row + dz - 1) // 2) * columns + (column + dx - 1) // 2 + 1
					ground = ground or string.byte(start, cell) ~= NOTHING
				end
			end
			if most < HILL.Least or not ground then
				for dz = 0, 1 do
					for dx = 0, 1 do
						done[(row + dz) * wide2 + column + dx + 1] = true
					end
				end
			end
		end
	end
	local function free(c1: number, c2: number, r1: number, r2: number): boolean
		for r = r1, r2 - 1 do
			for c = c1, c2 - 1 do
				if done[r * wide2 + c + 1] then
					return false
				end
			end
		end
		return true
	end
	-- The biggest rectangle that a plane fits from here on, in steps of `pace` lines. No Plane: not even the smallest
	local function look(best: Best, pace: number)
		best.Wide, best.Deep, best.Plane = 0, 0, nil
		local column, row = best.Column, best.Row
		local deepest = math.min(HILL.Most * 2, deep2 - 2 - row)
		for wide = pace, math.min(HILL.Most * 2, wide2 - 2 - column), pace do
			local fits = 0
			for deep = pace, deepest, pace do
				if not free(column, column + wide, row + deep - pace, row + deep) then
					break
				end
				local plane, off = fit(column, column + wide, row, row + deep)
				if off > HILL.Off then
					break
				end
				fits = deep
				if wide * deep > best.Wide * best.Deep then
					best.Wide, best.Deep, best.Plane = wide, deep, plane
				end
			end
			if fits == 0 then
				break
			end
			deepest = fits
		end
	end
	local function lay(c1: number, r1: number, wide: number, deep: number, plane: Plane)
		for r = r1, r1 + deep - 1 do
			for c = c1, c1 + wide - 1 do
				done[r * wide2 + c + 1] = true
			end
		end
		local left, right = outer(c1, c1 + wide, wide2)
		local front, back = outer(r1, r1 + deep, deep2)
		local x, z, half = deck.Left, deck.Front[first], CELL / 2
		local key = `H{left}-{right}:{(first - 1) * 2 + front}-{(first - 1) * 2 + back}`
		table.insert(
			deck.Boxes,
			plate(key, x + left * half, x + right * half, z + front * half, z + back * half, plane)
		)
	end
	for pace = 2, 1, -1 do
		-- By size: the starts whose best rectangle covers so many pieces. What is laid only makes the others smaller, so each
		-- is looked at again when its turn comes
		local sizes: { { Best } } = {}
		local most = 0
		local function file(best: Best)
			local size = best.Wide * best.Deep
			if size > 0 then
				local list = sizes[size] or {}
				sizes[size] = list
				table.insert(list, best)
				most = math.max(most, size)
			end
		end
		for row = 1, deep2 - 2 - pace, pace do
			for column = 1, wide2 - 2 - pace, pace do
				if not done[row * wide2 + column + 1] then
					local best: Best = { Column = column, Row = row, Wide = 0, Deep = 0, Plane = nil }
					look(best, pace)
					file(best)
				end
			end
		end
		for size = most, 1, -1 do
			for _, best in sizes[size] or {} do
				local column, row = best.Column, best.Row
				if done[row * wide2 + column + 1] then
					continue
				elseif not free(column, column + best.Wide, row, row + best.Deep) then
					look(best, pace)
					if best.Wide * best.Deep < size then
						file(best)
						continue
					end
				end
				if best.Plane then
					lay(column, row, best.Wide, best.Deep, best.Plane)
				end
			end
		end
	end
	for row = 1, deep2 - 3 do
		for column = 1, wide2 - 3 do
			if not done[row * wide2 + column + 1] then
				lay(column, row, 1, 1, (fit(column, column + 1, row, row + 1))) -- as good as it gets
			end
		end
	end
end

local function deckOf(id: GridId): Deck
	local known = decks[id]
	if known then
		return known
	end
	local config, frame = GridConfig.Grids[id], Inside.Frame(id)
	local columns, rows = config.Columns, config.Rows
	local start = Grid.Start(id)
	local shelf = config.Shelf
	local deck: Deck = {
		Columns = columns,
		Rows = rows,
		Left = frame.X + (config.Center.X - columns * GridConfig.Cell / 2) * SCALE,
		Levels = {},
		Front = {},
		Rise = table.create(columns * rows, 0),
		Highest = 0,
		Boxes = {},
	}
	for row = 1, rows do
		local terrace = Grid.Shelf(id, row)
		deck.Levels[terrace] = frame.Y + (config.Center.Y - (if shelf then shelf.Drop * terrace else 0)) * SCALE
		deck.Front[row] = Inside.Place(id, (row - 1) * columns + 1).Z - CELL / 2
		for column = 1, columns do
			local cell = (row - 1) * columns + column
			if string.byte(start, cell) ~= NOTHING then
				deck.Rise[cell] = Grid.Rise(id, column, row) * SCALE
				deck.Highest = math.max(deck.Highest, deck.Rise[cell])
			end
		end
	end
	local last = Grid.Shelf(id, rows)
	local whole = math.max(columns, rows)
	local function x(column: number): number
		return deck.Left + (column - 1) * CELL
	end
	local function ground(column: number, row: number): number
		return if string.byte(start, (row - 1) * columns + column) == NOTHING then 0 else 1 + Grid.Shelf(id, row)
	end
	local boxes = deck.Boxes
	local railTop = deck.Highest + RIM.High

	-- A terrace's ground goes down to the next one, so its edge is a cliff. One block each, also under round corners, where
	-- the rail keeps everybody out
	for _, rect in
		cover(1, columns, 1, rows, whole, function(_, row: number): number
			return 1 + Grid.Shelf(id, row)
		end)
	do
		local terrace = rect.Value - 1
		local level = deck.Levels[terrace]
		local under = deck.Levels[math.min(last, terrace + 1)] - GROUND
		local front, back = deck.Front[rect.Bottom], deck.Front[rect.Top] + CELL
		table.insert(
			boxes,
			block(named("G", rect), "Ground", x(rect.Left), x(rect.Right + 1), under, level, front, back)
		)
	end
	-- Nobody falls off: a rail where there is no ground, and round the whole deck
	for _, rect in
		cover(1, columns, 1, rows, whole, function(column: number, row: number): number
			return if ground(column, row) == 0 then 1 + Grid.Shelf(id, row) else 0
		end)
	do
		local level = deck.Levels[rect.Value - 1]
		local front, back = deck.Front[rect.Bottom], deck.Front[rect.Top] + CELL
		table.insert(
			boxes,
			block(
				named("X", rect),
				"Rim",
				x(rect.Left),
				x(rect.Right + 1),
				level - GROUND,
				level + railTop,
				front,
				back
			)
		)
	end
	local first = 1
	for row = 1, rows do
		local terrace = Grid.Shelf(id, row)
		if row < rows and Grid.Shelf(id, row + 1) == terrace then
			continue
		end
		if deck.Highest > 0 then
			plates(id, deck, first, row)
		end
		local level = deck.Levels[terrace]
		local low, high = level - GROUND, level + railTop
		local front, back = deck.Front[first], deck.Front[row] + CELL
		local left, right = x(1), x(columns + 1)
		table.insert(boxes, block(`Rim{terrace}L`, "Rim", left - RIM.Thick, left, low, high, front, back))
		table.insert(boxes, block(`Rim{terrace}R`, "Rim", right, right + RIM.Thick, low, high, front, back))
		if terrace == 0 then
			table.insert(
				boxes,
				block("RimF", "Rim", left - RIM.Thick, right + RIM.Thick, low, high, front - RIM.Thick, front)
			)
		end
		if terrace == last then
			table.insert(
				boxes,
				block("RimB", "Rim", left - RIM.Thick, right + RIM.Thick, low, high, back, back + RIM.Thick)
			)
		end
		first = row + 1
	end
	decks[id] = deck
	return deck
end

local function deckSolids(state: State, id: GridId): { Box }
	local deck = deckOf(id)
	local columns, rows = deck.Columns, deck.Rows
	local cells = cellsOf(state, id)
	local boxes = table.clone(deck.Boxes)
	local function x(column: number): number
		return deck.Left + (column - 1) * CELL
	end
	-- What is painted follows the slope in bands: a block goes no further than the ground climbs within one. A rectangle's
	-- value is its terrace, from 1, and SHELVES times its band
	local function painted(byte: number): (column: number, row: number) -> number
		return function(column: number, row: number): number
			local cell = (row - 1) * columns + column
			return if string.byte(cells, cell) == byte
				then 1 + Grid.Shelf(id, row) + SHELVES * (deck.Rise[cell] // InsideConfig.Band)
				else 0
		end
	end
	-- From the terrace up to so far over the highest ground under it
	local function stand(key: string, kind: string, rect: Rect, high: number): Box
		local level, most = deck.Levels[(rect.Value - 1) % SHELVES], 0
		for row = rect.Bottom, rect.Top do
			for column = rect.Left, rect.Right do
				most = math.max(most, deck.Rise[(row - 1) * columns + column])
			end
		end
		local front, back = deck.Front[rect.Bottom], deck.Front[rect.Top] + CELL
		return block(named(key, rect), kind, x(rect.Left), x(rect.Right + 1), level, level + most + high, front, back)
	end
	for _, rect in cover(1, columns, 1, rows, InsideConfig.Chunk, painted(WATER)) do
		table.insert(boxes, stand("W", "Water", rect, InsideConfig.WaterHigh))
	end
	for _, rect in cover(1, columns, 1, rows, InsideConfig.Chunk, painted(KINGDOM_WALL)) do
		table.insert(boxes, stand("K", "Wall", rect, InsideConfig.KingdomWallHigh))
	end
	-- A building stands where Grid.Stand says, and goes down to the terrace. The road through a gatehouse stays free.
	for _, building in state.Buildings do
		local entry = CityConfig[building.Kind]
		if building.Grid ~= id or entry == nil then
			continue
		end
		local left, right, bottom, top = bounds(building)
		if right < left then
			continue
		end
		local level = deck.Levels[Grid.Shelf(id, bottom)]
		local floor = Inside.Frame(id).Y + Grid.Stand(id, building.Kind, building.Plot, building.Turn).Y * SCALE
		local roof = floor + entry.Fit.H * CELL
		for _, rect in
			cover(left, right, bottom, top, math.max(columns, rows), function(column: number, row: number): number
				return if string.byte(cells, (row - 1) * columns + column) == ROAD then 0 else 1
			end)
		do
			local front, back = deck.Front[rect.Bottom], deck.Front[rect.Top] + CELL
			table.insert(
				boxes,
				block(
					named(`B{building.Id}:`, rect),
					"Building",
					x(rect.Left),
					x(rect.Right + 1),
					level,
					roof,
					front,
					back
				)
			)
		end
	end
	return boxes
end

-- Where a road goes over the edge of a terrace and on below, the land has a ladder (client/City/DeckLand)
local function deckClimbs(state: State, id: GridId): { Climb }
	local deck = deckOf(id)
	local columns = deck.Columns
	local cells = cellsOf(state, id)
	local climbs: { Climb } = {}
	for row = 1, deck.Rows - 1 do
		local upper, lower = Grid.Shelf(id, row), Grid.Shelf(id, row + 1)
		if upper == lower then
			continue
		end
		local top, foot =
			math.max(deck.Levels[upper], deck.Levels[lower]), math.min(deck.Levels[upper], deck.Levels[lower])
		for column = 1, columns do
			local above, below = (row - 1) * columns + column, row * columns + column
			if string.byte(cells, above) ~= ROAD or string.byte(cells, below) ~= ROAD then
				continue
			end
			if deck.Levels[upper] < deck.Levels[lower] then
				above, below = below, above
			end
			-- It stands on the lower terrace, against the cliff
			local edge = deck.Front[row + 1]
			local out = if deck.Levels[upper] > deck.Levels[lower] then TRUSS / 2 else -TRUSS / 2
			table.insert(climbs, {
				Key = `T{below}`,
				Grid = id,
				Kind = "Terrace" :: "Terrace",
				Cell = below,
				Top = above,
				Center = Vector3.new(deck.Left + (column - 0.5) * CELL, (top + foot) / 2, edge + out),
				Size = Vector3.new(CELL, top - foot, TRUSS),
			})
		end
	end
	return climbs
end

-- Caverns ------------------------------------------------------------------------------------------------------------

-- The way out of the grid at a cell on its edge, as steps of column and row: the first side in the order in which
-- client/City/CavernLand opens the rock (front, right, back, left)
function Inside.WayOut(id: GridId, cell: number): (number, number)
	local column, row = Grid.At(id, cell)
	for _, step in { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } } do
		if not Grid.Within(id, column + step[1], row + step[2]) then
			return step[1], step[2]
		end
	end
	return 0, -1
end

local wayCells: { [GridId]: { number } } = {}
local function waysOf(id: GridId): { number }
	local known = wayCells[id]
	if known then
		return known
	end
	local list: { number } = {}
	for cell = 1, Grid.Count(id) do
		if Grid.IsWay(id, cell) then
			table.insert(list, cell)
		end
	end
	wayCells[id] = list
	return list
end

-- The line as walls follow it: a short piece in the bend of a room goes, and the two beside it meet farther out in the rock,
-- by less than half a stud. Nothing open is lost, and a room's corner takes two walls instead of three.
local function plainer(points: { Vector2 }): { Vector2 }
	local count = #points
	local kept: { Vector2 } = {}
	local skip: { [number]: Vector2 | boolean } = {}
	for index = 1, count do
		if skip[index] then
			continue
		end
		local second = index % count + 1
		local before, from = points[(index - 2) % count + 1], points[index]
		local to, after = points[second], points[second % count + 1]
		local x, y = to.X - from.X, to.Y - from.Y
		local inX, inY, outX, outY = from.X - before.X, from.Y - before.Y, after.X - to.X, after.Y - to.Y
		local turnIn, turnOut, whole = inX * y - inY * x, x * outY - y * outX, inX * outY - inY * outX
		local short = InsideConfig.Cavern.Short
		if count < 6 or x * x + y * y > short * short or turnIn <= 0 or turnOut <= 0 or whole <= 1e-6 then
			continue
		end
		local along = turnOut / whole -- how far the piece before goes on, in its own length
		local goes = along * math.sqrt(inX * inX + inY * inY)
		if goes < short and skip[second] == nil then
			skip[index], skip[second] = Vector2.new(from.X + inX * along, from.Y + inY * along), true
		end
	end
	for index, point in points do
		local now = skip[index]
		if now == nil then
			table.insert(kept, point)
		elseif now ~= true then
			table.insert(kept, now :: Vector2)
		end
	end
	return kept
end

-- Walls along the line round the open ground of a cavern that is drawn (Carve.Outline), on the side of the rock, from
-- `bottom` to `top`. Where the room turns a corner each wall goes on into the rock, so that none leaves a gap; round a corner
-- of rock they lie over each other anyway.
local function outlined(boxes: { Box }, state: State, id: GridId, bottom: number, top: number)
	local config, frame = GridConfig.Grids[id], Inside.Frame(id)
	local x0, z0 = frame.X - config.Columns / 2 * CELL, frame.Z - config.Rows / 2 * CELL
	local thick = InsideConfig.Cavern.WallThick
	local tall, middle = top - bottom, (top + bottom) / 2
	for _, line in Carve.Outline(id, Carve.Rock(id, landOf(state, id))) do
		local points = plainer(line.Points)
		local count = #points
		for index, from in points do
			local before, to = points[(index - 2) % count + 1], points[index % count + 1]
			local after = points[(index + 1) % count + 1]
			local alongX, alongZ = to.X - from.X, to.Y - from.Y
			local long = math.sqrt(alongX * alongX + alongZ * alongZ)
			alongX, alongZ = alongX / long, alongZ / long
			local early = (from.X - before.X) * alongZ - (from.Y - before.Y) * alongX > 0
			local late = alongX * (after.Y - to.Y) - alongZ * (after.X - to.X) > 0
			local first, last = if early then -thick else 0, long * CELL + (if late then thick else 0)
			local half = (first + last) / 2
			local box: Box = {
				Key = string.format(
					"R%.3f_%.3f_%.3f_%.3f%s%s",
					from.X,
					from.Y,
					to.X,
					to.Y,
					if early then "a" else "",
					if late then "b" else ""
				),
				Kind = "Rock",
				-- The rock is on the left hand
				Center = Vector3.new(
					x0 + from.X * CELL + alongX * half + alongZ * thick / 2,
					middle,
					z0 + from.Y * CELL + alongZ * half - alongX * thick / 2
				),
				Size = Vector3.new(last - first, tall, thick),
			}
			if math.abs(alongX) < 1e-6 then
				box.Size = Vector3.new(thick, tall, last - first)
			elseif math.abs(alongZ) > 1e-6 then
				box.Turn = math.atan2(-alongZ, alongX)
			end
			table.insert(boxes, box)
		end
	end
end

local function cavernSolids(state: State, id: GridId): { Box }
	local config, frame = GridConfig.Grids[id], Inside.Frame(id)
	local columns, rows = config.Columns, config.Rows
	local cells = cellsOf(state, id)
	local level = frame.Y
	local function x(column: number): number -- of its left edge
		return frame.X + (column - 1 - columns / 2) * CELL
	end
	local function z(row: number): number -- of its front edge
		return frame.Z + (row - 1 - rows / 2) * CELL
	end
	local boxes: { Box } = {
		block(
			"Ground",
			"Ground",
			x(1 - MARGIN),
			x(columns + MARGIN + 1),
			level - GROUND,
			level,
			z(1 - MARGIN),
			z(rows + MARGIN + 1)
		),
	}

	outlined(boxes, state, id, level - GROUND, level + InsideConfig.Cavern.WallHigh)

	for _, rect in
		cover(1, columns, 1, rows, InsideConfig.Chunk, function(column: number, row: number): number
			return if string.byte(cells, (row - 1) * columns + column) == WATER then 1 else 0
		end)
	do
		table.insert(
			boxes,
			block(
				named("W", rect),
				"Water",
				x(rect.Left),
				x(rect.Right + 1),
				level,
				level + InsideConfig.WaterHigh,
				z(rect.Bottom),
				z(rect.Top + 1)
			)
		)
	end

	for _, building in state.Buildings do
		local entry = CityConfig[building.Kind]
		if building.Grid ~= id or entry == nil then
			continue
		end
		local left, right, bottom, last = bounds(building)
		if right >= left then
			table.insert(
				boxes,
				block(
					`B{building.Id}:{left}_{bottom}_{right}_{last}`,
					"Building",
					x(left),
					x(right + 1),
					level,
					level + entry.Fit.H * CELL,
					z(bottom),
					z(last + 1)
				)
			)
		end
	end
	return boxes
end

-- Storeys ------------------------------------------------------------------------------------------------------------

-- The stairs: a plate for every step, tilted so that they join where one walks, and a rail all round them that is open
-- where one comes in below and steps off above. `x0`, `z0`: the corner of the grid
local function stairSolids(boxes: { Box }, id: GridId, x0: number, z0: number, level: number)
	local style = StoreyStyle.Stairs
	local stairs = StoreyShape.Stairs(id)
	local x, z, rise = x0 + stairs.X * CELL, z0 + stairs.Z * CELL, stairs.Rise * CELL
	local count = style.Plates
	local turn = (StoreyShape.Last - StoreyShape.First) / count
	-- Its slope along the way round, at the distance Walk from the middle
	local slope = rise / count / (2 * style.Walk * CELL * math.sin(turn / 2))
	local size = math.sqrt(1 + slope * slope)
	local thick = style.PlateThick * CELL
	for step = 1, count do
		local angle = StoreyShape.First + (step - 0.5) * turn
		local outX, outZ = StoreyShape.Around(stairs, angle)
		local aheadX, aheadZ = StoreyShape.Around(stairs, angle + math.pi / 2)
		local long = StoreyShape.Reach(angle) * CELL
		local up = Vector3.new(-aheadX * slope / size, 1 / size, -aheadZ * slope / size)
		local top = level - rise + rise * (step - 0.5) / count
		table.insert(boxes, {
			Key = `S{step}`,
			Kind = "Stairs",
			Center = Vector3.new(x + outX * long / 2, top, z + outZ * long / 2) - up * (thick / 2),
			Size = Vector3.new(long, thick, 2 * math.tan(turn / 2) * long * size),
			Right = Vector3.new(outX, 0, outZ),
			Up = up,
		})
	end
	-- As high as the floor before one steps onto it
	local last = (style.Turns * 2 * math.pi - StoreyShape.Last) / style.PlateEnds
	for step = 1, style.PlateEnds do
		local angle = StoreyShape.Last + (step - 0.5) * last
		local outX, outZ = StoreyShape.Around(stairs, angle)
		local long = StoreyShape.Reach(angle) * CELL
		table.insert(boxes, {
			Key = `T{step}`,
			Kind = "Stairs",
			Center = Vector3.new(x + outX * long / 2, level - thick / 2, z + outZ * long / 2),
			Size = Vector3.new(long, thick, 2 * math.tan(last / 2) * long),
			Right = Vector3.new(outX, 0, outZ),
			Up = Vector3.new(0, 1, 0),
		})
	end
	local wall = InsideConfig.Storey.Rail
	local bottom, top = level - rise, level + RIM.High
	local side, way = stairs.Side * CELL, stairs.Way * CELL
	local outside, beside = stairs.Side * (CELL + wall), stairs.Way * (CELL + wall)
	local function rail(key: string, x1: number, x2: number, y1: number, y2: number, z1: number, z2: number)
		table.insert(boxes, block(key, "Rail", x + x1, x + x2, y1, y2, z + z1, z + z2))
	end
	rail("SF", -side, -outside, bottom, top, -beside, beside)
	rail("SW", -side, side, bottom, top, way, beside)
	rail("SX", -side, side, bottom, top, -way, -beside)
	-- Towards the landing: over the way in, under the way out, and beside that
	local under = level - StoreyStyle.Thick * CELL
	rail("SI", side, outside, bottom + style.Door * CELL, top, 0, way)
	rail("SO", side, outside, bottom, under, 0, -way)
	rail("SB", side, outside, under, top, -way * style.Open, -way)
end

local function storeySolids(state: State, id: GridId): { Box }
	local shape = StoreyShape.Of(StoreyShape.Read(state, id))
	local config, frame = GridConfig.Grids[id], Inside.Frame(id)
	local columns, rows = config.Columns, config.Rows
	local x0, z0, level = frame.X - columns / 2 * CELL, frame.Z - rows / 2 * CELL, levelOf(id)
	local thick = StoreyStyle.Thick * CELL
	local boxes: { Box } = {}
	for _, rect in
		cover(1, columns, 1, rows, InsideConfig.Chunk, function(column: number, row: number): number
			return if shape.Floor[(row - 1) * columns + column] then 1 else 0
		end)
	do
		local x1, x2 = x0 + (rect.Left - 1) * CELL, x0 + rect.Right * CELL
		local z1, z2 = z0 + (rect.Bottom - 1) * CELL, z0 + rect.Top * CELL
		table.insert(boxes, block(named("F", rect), "Floor", x1, x2, level - thick, level, z1, z2))
	end
	-- Round all of it, also where rock is beside it: between a floor and the rock there may be a gap
	local wall = InsideConfig.Storey.Rail
	local low, high = level - thick, level + RIM.High
	for _, edge in shape.Edges do
		if edge.Kind == "Stairs" or edge.Kind == "Well" then
			continue -- the stairs have their own
		end
		local out = if edge.Side == 2 or edge.Side == 3 then wall else -wall
		local a, b, line = edge.From * CELL, edge.To * CELL, edge.Line * CELL
		local key = `E{edge.Side}.{edge.Line}.{edge.From}.{edge.To}`
		if edge.Side % 2 == 1 then
			table.insert(boxes, block(key, "Rail", x0 + a, x0 + b, low, high, z0 + line, z0 + line + out))
		else
			table.insert(boxes, block(key, "Rail", x0 + line, x0 + line + out, low, high, z0 + a, z0 + b))
		end
	end
	local half = StoreyStyle.Post.Wide * CELL / 2
	for _, post in shape.Posts do
		local x, z = x0 + post.X * CELL, z0 + post.Z * CELL
		local foot = level + post.Foot * CELL
		local key = `P{post.X}_{post.Z}_{post.Foot}`
		table.insert(boxes, block(key, "Post", x - half, x + half, foot, level - thick, z - half, z + half))
	end
	for _, building in state.Buildings do
		local entry = CityConfig[building.Kind]
		if building.Grid ~= id or entry == nil then
			continue
		end
		local left, right, bottom, last = bounds(building)
		if right >= left then
			local x1, x2 = x0 + (left - 1) * CELL, x0 + right * CELL
			local z1, z2 = z0 + (bottom - 1) * CELL, z0 + last * CELL
			local key = `B{building.Id}:{left}_{bottom}_{right}_{last}`
			table.insert(boxes, block(key, "Building", x1, x2, level, level + entry.Fit.H * CELL, z1, z2))
		end
	end
	stairSolids(boxes, id, x0, z0, level)
	-- Over the highest floor the walls of the cavern go on: nobody gets out from the roofs up there either
	local stack = Grid.Storeys(id)
	local highest = id
	for _, storey in stack do
		if state.Open[storey] and Grid.HighOf(storey) > Grid.HighOf(highest) then
			highest = storey
		end
	end
	if highest == id then
		local wallHigh = InsideConfig.Cavern.WallHigh
		outlined(boxes, state, stack[1], levelOf(stack[1]) + wallHigh, level + wallHigh)
	end
	return boxes
end

-- From the landing of the stairs over all floor without a building
local function storeyWalkable(state: State, id: GridId): { [number]: boolean }
	local floor = StoreyShape.Floor(id, cellsOf(state, id))
	local owner = Grid.Owner(id, state.Buildings)
	local columns = GridConfig.Grids[id].Columns
	local reached: { [number]: boolean } = {}
	local queue: { number } = {}
	local function visit(cell: number)
		if floor[cell] and owner[cell] == nil and not reached[cell] then
			reached[cell] = true
			table.insert(queue, cell)
		end
	end
	for cell = 1, Grid.Count(id) do
		if Grid.IsLanding(id, cell) then
			visit(cell)
		end
	end
	local index = 1
	while index <= #queue do
		local cell = queue[index]
		index += 1
		if cell % columns ~= 1 then
			visit(cell - 1)
		end
		if cell % columns ~= 0 then
			visit(cell + 1)
		end
		visit(cell - columns)
		visit(cell + columns)
	end
	return reached
end

-- The cells of a cavern or a storey that a hero can walk to: of a storey from its landing, of a cavern from
-- the heart's hollow (from its ways where there is no heart), over
-- floor, roads and pools and round the buildings. The way there may lead through cells that are open only in part; those
-- themselves are not named.
function Inside.Walkable(state: State, id: GridId): { [number]: boolean }
	if isStorey(id) then
		return storeyWalkable(state, id)
	end
	local rock = Carve.Rock(id, landOf(state, id))
	local shape = Carve.Shape(id)
	local columns, count = shape.Columns, shape.Count
	local heart = GridConfig.Heart
	-- 1: open and not reached yet
	local field = buffer.create(count + 1)
	for nook = 1, count do
		if string.byte(rock, nook) ~= ROCK then
			buffer.writeu8(field, nook, 1)
		end
	end
	for cell in Grid.Owner(id, state.Buildings) do
		for _, nook in { Carve.NooksOf(id, cell) } do
			buffer.writeu8(field, nook, 0)
		end
	end
	local reached: { [number]: boolean } = {}
	local queue: { number } = {}
	local function visit(nook: number)
		if buffer.readu8(field, nook) == 1 then
			buffer.writeu8(field, nook, 2)
			table.insert(queue, nook)
		end
	end
	local from = if heart.Grid == id then { Grid.Cell(id, heart.Left, heart.Bottom) } else waysOf(id)
	for _, cell in from do
		visit((Carve.NooksOf(id, cell)))
	end
	local index = 1
	while index <= #queue do
		local nook = queue[index]
		index += 1
		local column = (nook - 1) % columns + 1
		if column > 1 then
			visit(nook - 1)
		end
		if column < columns then
			visit(nook + 1)
		end
		if nook > columns then
			visit(nook - columns)
		end
		if nook + columns <= count then
			visit(nook + columns)
		end
	end
	for cell = 1, Grid.Count(id) do
		local a, b, c, d = Carve.NooksOf(id, cell)
		if
			buffer.readu8(field, a) == 2
			and buffer.readu8(field, b) == 2
			and buffer.readu8(field, c) == 2
			and buffer.readu8(field, d) == 2
		then
			reached[cell] = true
		end
	end
	return reached
end

-- How much air there is over the floor at a cell of a cavern or a storey, in cells: up to the next floor or the ceiling. 0
-- where there is no floor.
function Inside.Headroom(state: State, id: GridId, cell: number): number
	local stack = Grid.Storeys(id)
	local high = Grid.HighOf(id)
	for index = (table.find(stack, id) or 1) + 1, #stack do
		local storey = stack[index]
		if
			state.Open[storey]
			and not Grid.IsWell(storey, cell)
			and string.byte(cellsOf(state, storey), cell) ~= NOTHING
		then
			return Grid.HighOf(storey) - high
		end
	end
	local level = Carve.CeilingAt(stack[1], Carve.Rock(stack[1], landOf(state, stack[1])), cell)
	return if level > 0 then math.max(0, CarveConfig.Ceilings[level] - high) else 0
end

-- What the view from above shows first of a cavern: the middle of its open floor, and how wide a round floor of that size
-- is, in studs.
function Inside.Spread(state: State, id: GridId): (Vector3, number)
	local cells = cellsOf(state, id)
	local x, z, weight, count = 0, 0, 0, 0
	for cell in Inside.Walkable(state, id) do
		local place = Inside.Place(id, cell)
		-- A long road out through the rock hardly counts for where the middle is
		local heavy = if string.byte(cells, cell) == ROAD then 0.02 else 1
		x, z, weight, count = x + place.X * heavy, z + place.Z * heavy, weight + heavy, count + 1
	end
	if count == 0 then
		local low, high = Inside.Room(id)
		return Vector3.new((low.X + high.X) / 2, low.Y, (low.Z + high.Z) / 2), 0
	end
	return Vector3.new(x / weight, levelOf(id), z / weight), 2 * math.sqrt(count / math.pi) * CELL
end

-- The nearest dry cell of a cavern to a place that a hero can walk to
local function dryNear(state: State, id: GridId, position: Vector3): number?
	local cells = cellsOf(state, id)
	local best: number?, nearest = nil, math.huge
	for cell in Inside.Walkable(state, id) do
		local place = Inside.Place(id, cell)
		local far = (place.X - position.X) ^ 2 + (place.Z - position.Z) ^ 2
		if
			string.byte(cells, cell) ~= WATER and (far < nearest or (far == nearest and (best == nil or cell < best)))
		then
			best, nearest = cell, far
		end
	end
	return best
end

-- Where a hero is put who stands in what a cavern's rock or a new building has closed: nil while the place is open
function Inside.Unstick(state: State, id: GridId, position: Vector3): Vector3?
	if not Inside.IsStaged(id) then
		return nil
	end
	local cell = Inside.CellAt(id, position)
	if cell == nil then
		return nil
	end
	local owned = Grid.Owner(id, state.Buildings)[cell]
	local entry = if owned then CityConfig[owned.Kind] else nil
	local onRoof = entry ~= nil and position.Y > levelOf(id) + entry.Fit.H * CELL
	if isStorey(id) then
		-- A house begun where the hero stands. Whose floor was taken away falls onto the one below, which is no harm
		local free = if owned and not onRoof then dryNear(state, id, position) else nil
		return if free then Inside.Place(id, free) else nil
	end
	-- Behind the wall that a body feels, not only in a cell that is not open whole
	local config, frame = GridConfig.Grids[id], Inside.Frame(id)
	local x, y = (position.X - frame.X) / CELL + config.Columns / 2, (position.Z - frame.Z) / CELL + config.Rows / 2
	local rock = not Carve.Inside(id, Carve.Rock(id, landOf(state, id)), x, y)
	if not rock and (owned == nil or onRoof) then
		return nil
	end
	local free = dryNear(state, id, position)
	return if free then Inside.Place(id, free) else nil
end

-- What a body can't pass in a grid, as it is now
function Inside.Solids(state: State, grid: GridId): { Box }
	if isStorey(grid) then
		return storeySolids(state, grid)
	elseif isCavern(grid) then
		return cavernSolids(state, grid)
	end
	return if rooms[grid] then caveSolids(state, grid) else deckSolids(state, grid)
end

-- Where the hero climbs. A cavern is flat, and the stairs of a storey are walked.
function Inside.Climbs(state: State, grid: GridId): { Climb }
	if Inside.IsStaged(grid) then
		return {}
	end
	return if rooms[grid] then caveClimbs(state, grid) else deckClimbs(state, grid)
end

-- Doors and the start ------------------------------------------------------------------------------------------------

-- Where one stands who came through a way to this cell: before the doorway at the back of a cave, beside the hole on a
-- deck, on the cell itself in a cavern, whose doorway is in the passage behind it
local function arrival(state: State, id: GridId, cell: number): Vector3
	local place = Inside.Place(id, cell)
	if isCavern(id) then
		return place
	end
	local room = rooms[id]
	if room then
		local door = InsideConfig.Door
		return Vector3.new(place.X, place.Y, room.Back + room.Out * (door.Deep + door.Out))
	end
	local deck = deckOf(id)
	local cells = cellsOf(state, id)
	local owner = Grid.Owner(id, state.Buildings)
	local column, row = Grid.At(id, cell)
	local best, bestRank = cell, 0
	for index, step in { { 0, -1 }, { -1, 0 }, { 1, 0 }, { 0, 1 } } do
		local nextColumn, nextRow = column + step[1], row + step[2]
		if not Grid.Within(id, nextColumn, nextRow) or Grid.Shelf(id, nextRow) ~= Grid.Shelf(id, row) then
			continue
		end
		local near = (nextRow - 1) * deck.Columns + nextColumn
		local byte = string.byte(cells, near)
		local rank = if owner[near] or Grid.IsWay(id, near)
			then 0
			elseif byte == ROAD then 20 - index
			elseif byte == FREE then 10 - index
			else 0
		if rank > bestRank then
			best, bestRank = near, rank
		end
	end
	return Inside.Place(id, best)
end

-- The doors of a grid: one for each way that begins or ends in it
function Inside.Doors(state: State, grid: GridId): { Door }
	local doors: { Door } = {}
	local room = rooms[grid]
	for _, way in GridConfig.Ways do
		if (way.A ~= grid and way.B ~= grid) or way.Stairs then
			continue -- one walks up to a storey: no door (STOREYS.md)
		end
		local here = if way.A == grid
			then Grid.Cell(grid, way.ColumnA, way.RowA)
			else Grid.Cell(grid, way.ColumnB, way.RowB)
		local to = Grid.WayTo(grid, here)
		if to == nil then
			continue
		end
		local place = Inside.Place(grid, here)
		local deep = if room then InsideConfig.Door.Deep else CELL
		local middle = if room then room.Back + room.Out * deep / 2 else place.Z
		local far = GridConfig.Grids[to.Grid]
		local center, size = Vector3.new(place.X, place.Y + CELL / 2, middle), Vector3.new(CELL, CELL, deep)
		if isCavern(grid) then
			-- In the passage, one cell away from the grid, so that nobody who arrives stands in it
			local across, along = Inside.WayOut(grid, here)
			local long = (PASSAGE - 1) * CELL
			local out = CELL * 1.5 + long / 2
			local high = InsideConfig.Cavern.DoorHigh
			center = place + Vector3.new(across * out, high / 2, along * out)
			size = Vector3.new(if across ~= 0 then long else CELL, high, if along ~= 0 then long else CELL)
		end
		local face: Vector3? = nil
		if isCavern(to.Grid) then
			local across, along = Inside.WayOut(to.Grid, to.Cell)
			face = Vector3.new(-across, 0, -along)
		end
		table.insert(doors, {
			Key = `D{here}`,
			Grid = grid,
			Cell = here,
			To = to,
			Name = far.Name,
			Open = state.Open[grid] == true and state.Open[to.Grid] == true,
			People = far.People,
			Center = center,
			Size = size,
			Arrive = arrival(state, to.Grid, to.Cell),
			Face = face,
		})
	end
	return doors
end

-- Where a hero begins: on the ground under the heart, before it. If the rock under the heart is gone, on the highest ground
-- that is left under it. In a cavern: on free floor as near as can be to InsideConfig.StartOut before the heart; the third
-- result is the heart's middle on the floor, to look at.
function Inside.Start(state: State): (GridId, Vector3, Vector3?)
	local heart = GridConfig.Heart
	local id = heart.Grid
	if isCavern(id) then
		local first = Inside.Place(id, Grid.Cell(id, heart.Left, heart.Bottom))
		local last = Inside.Place(id, Grid.Cell(id, heart.Right, heart.Top))
		local middle = (first + last) / 2
		local free = dryNear(state, id, middle - Vector3.new(0, 0, InsideConfig.StartOut))
		return id, if free then Inside.Place(id, free) else first, middle
	end
	local room = rooms[id]
	local cells = cellsOf(state, id)
	local middle = (heart.Left + heart.Right) / 2
	local best, bestRank = 0, -math.huge
	for column = heart.Left, heart.Right do
		local row = heart.Bottom
		while
			row > 1
			and string.byte(cells, (row - 1) * room.Columns + column) ~= FLOOR
			and string.byte(cells, (row - 2) * room.Columns + column) ~= ROCK
		do
			row -= 1
		end
		local rank = row * 100 - math.abs(column - middle)
		if rank > bestRank then
			best, bestRank = (row - 1) * room.Columns + column, rank
		end
	end
	local place = Inside.Place(id, best)
	local half = math.abs(room.Front - room.Middle)
	return id,
		Vector3.new(place.X, place.Y, room.Middle + room.Out * math.min(InsideConfig.StartOut, half - TRUSS)),
		nil
end

return table.freeze(Inside)
