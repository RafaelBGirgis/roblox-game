--!strict
-- What the city view of an open district needs to know about what is seen, as plain geometry: which building a finger
-- points at (its body counts, not only its ground), the lines of the grid around the thing in hand, which signs are worth
-- showing from this distance, and where a card goes so that its building stays in sight.
-- Rays and places are in body units, measured from the grid's body part (CityMath.Base); boxes are layout pixels.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared.Config.CityConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local KingdomTypes = require(Shared.KingdomTypes)

local CityLayout = require(script.Parent.CityLayout)
local CityMath = require(script.Parent.CityMath)
local Layout = require(script.Parent.Layout)

type State = KingdomTypes.KingdomState
type Building = KingdomTypes.Building
type GridId = KingdomTypes.GridId

export type Line = { From: Vector3, To: Vector3, Pale: number } -- `Pale` 0 in the middle .. 1 at the rim

local CitySight = {}

local CELL = GridConfig.Cell
local WALLS = 0.94 -- of a building's ground that its walls take
local BODY = 0.85 -- of its height that is body and not the tip of its roof
local BEHIND = 0.5 -- cells: what stands so little behind the ground that is met still counts

-- Pointing --------------------------------------------------------------------------------------------------------------

-- How far along a ray it enters a box; nil when it misses.
local function enter(from: Vector3, along: Vector3, low: Vector3, high: Vector3): number?
	local first: number, last: number = 0, math.huge
	local axes: { { From: number, Along: number, Low: number, High: number } } = {
		{ From = from.X, Along = along.X, Low = low.X, High = high.X },
		{ From = from.Y, Along = along.Y, Low = low.Y, High = high.Y },
		{ From = from.Z, Along = along.Z, Low = low.Z, High = high.Z },
	}
	for _, axis in axes do
		local start, pace, a, b = axis.From, axis.Along, axis.Low, axis.High
		if math.abs(pace) < 1e-6 then
			if start < a or start > b then
				return nil
			end
		else
			local one, two = (a - start) / pace, (b - start) / pace
			first = math.max(first, math.min(one, two))
			last = math.min(last, math.max(one, two))
		end
	end
	local met: boolean = first <= last
	return if met then first else nil
end

-- The body of a building on an open district, as a box.
function CitySight.Body(id: GridId, kind: string, plot: number, turn: number): (Vector3, Vector3)
	local area = CityMath.Bounds(id, kind, plot, turn)
	local first = Grid.Place(id, Grid.Cell(id, area.Left, area.Bottom))
	local last = Grid.Place(id, Grid.Cell(id, area.Right, area.Top))
	local ground = Grid.Place(id, plot).Y
	local half = Vector3.new(CELL / 2, 0, CELL / 2)
	local middle = Vector3.new((first.X + last.X) / 2, ground, (first.Z + last.Z) / 2)
	local reach = (Vector3.new(math.abs(last.X - first.X), 0, math.abs(last.Z - first.Z)) / 2 + half) * WALLS
	return middle - reach, middle + reach + Vector3.new(0, CityConfig[kind].Fit.H * CELL * BODY, 0)
end

-- How far away a ray meets a building's body; nil when it passes by.
function CitySight.Meets(id: GridId, kind: string, plot: number, turn: number, from: Vector3, along: Vector3): number?
	local low, high = CitySight.Body(id, kind, plot, turn)
	return enter(from, along, low, high)
end

-- The building of a district that a ray meets first. `along` is a unit vector. What lies behind the ground is not seen.
function CitySight.Building(state: State, id: GridId, from: Vector3, along: Vector3): Building?
	local ground = math.huge
	local on = CityMath.Hit(id, from, along, false)
	local cell = if on then CityMath.CellAt(id, on) else nil
	if cell and (Grid.Place(id, cell) - from):Cross(along).Magnitude > CELL * 1.5 then
		cell = nil -- between two terraces, or beside the district: that is only the nearest ground
	end
	if cell then
		ground = (Grid.Place(id, cell) - from):Dot(along)
		local there = Grid.BuildingAt(id, state.Buildings, cell)
		if there == nil then
			ground += CELL * BEHIND
		else
			ground += CELL * 4 -- its own ground: whatever is met before it stands in front
		end
	end
	local best: Building?, nearest: number = nil, ground
	for _, building in state.Buildings do
		if building.Grid == id and CityConfig[building.Kind] then
			local far = CitySight.Meets(id, building.Kind, building.Plot, building.Turn, from, along)
			if far and far < nearest then
				best, nearest = building, far
			end
		end
	end
	return best or (if cell then Grid.BuildingAt(id, state.Buildings, cell) else nil)
end

-- The grid -----------------------------------------------------------------------------------------------------------------

-- The lines between the cells around a place, `reach` cells far: as few and as long as the ground allows. None where both
-- sides are built on, or lie beside the district; they follow terraces and hills.
function CitySight.Lines(state: State, id: GridId, column: number, row: number, reach: number): { Line }
	local start = Grid.Start(id)
	local owner = Grid.Owner(id, state.Buildings)
	local lines: { Line } = {}
	local span = math.ceil(reach)
	local function open(x: number, y: number): boolean
		if not Grid.Within(id, x, y) or (x - column) ^ 2 + (y - row) ^ 2 > reach * reach then
			return false
		end
		local cell = Grid.Cell(id, x, y)
		return string.sub(start, cell, cell) ~= "x" and owner[cell] == nil
	end
	-- Along one line, cell by cell: `upright` runs over the rows between columns `at` and `at + 1`
	local function run(at: number, upright: boolean)
		local from: Vector3?, to: Vector3?, shelf, cells = nil, nil, -1, 0
		local pale = math.abs(at + 0.5 - (if upright then column else row)) / reach
		local function finish()
			if from and to then
				table.insert(lines, { From = from, To = to, Pale = math.clamp(pale, 0, 1) })
			end
			from, to = nil, nil
		end
		local middle = if upright then row else column
		for along = middle - span, middle + span do
			local ax, ay = if upright then at else along, if upright then along else at
			local bx, by = if upright then at + 1 else along, if upright then along else at + 1
			local first, second = open(ax, ay), open(bx, by)
			if not first and not second then
				finish()
				continue
			end
			local side = if first then -1 else 1 -- of the line, on which the cell lies that says how high the ground is
			local place = Grid.Place(id, Grid.Cell(id, if first then ax else bx, if first then ay else by))
			local step = Grid.Shelf(id, if first then ay else by)
			local half = CELL / 2
			local a = place
				+ (if upright then Vector3.new(-side * half, 0, -half) else Vector3.new(-half, 0, -side * half))
			local b = place
				+ (if upright then Vector3.new(-side * half, 0, half) else Vector3.new(half, 0, -side * half))
			if GridConfig.Mountains[id] then
				-- On the slope itself: one line for as far as it climbs evenly
				a = Vector3.new(a.X, Grid.Ground(id, a.X, a.Z), a.Z)
				b = Vector3.new(b.X, Grid.Ground(id, b.X, b.Z), b.Z)
				if from == nil or to == nil or cells == 0 then
					finish()
					from, cells = a, 1
				else
					local climbs = (to.Y - from.Y) / cells
					if math.abs(b.Y - to.Y - climbs) > CELL * 0.15 then
						finish()
						from, cells = a, 1
					else
						cells += 1
					end
				end
				to = b
				continue
			end
			if from == nil or shelf ~= step or math.abs((from :: Vector3).Y - b.Y) > CELL * 0.2 then
				finish()
				from, shelf = a, step
			end
			to = b
		end
		finish()
	end
	for offset = -span - 1, span do
		run(column + offset, true)
		run(row + offset, false)
	end
	return lines
end

-- Signs --------------------------------------------------------------------------------------------------------------------

-- How large a sign is, and how much it matters: from far away only those that tell of trouble are left, and small ones.
local WEIGHT: { [string]: number } = {
	Broken = 5,
	Stopped = 4,
	Road = 4,
	Focus = 3,
	Slow = 2,
	Waiting = 2,
	Rise = 1,
	Plan = 1,
	Site = 1,
	Fine = 0,
}

function CitySight.SignSize(look: string, cellPixels: number, far: boolean): number
	if far then
		return if WEIGHT[look] >= 2 then 16 else 13
	end
	return math.round(math.clamp(cellPixels * 0.62, 17, if WEIGHT[look] >= 2 then 24 else 20))
end

-- Whether a sign is shown at all. `asked`: the player asked for all of them (check mode).
function CitySight.ShowsSign(look: string, far: boolean, asked: boolean): boolean
	return asked or not far or WEIGHT[look] >= 3
end

-- A card and its building -----------------------------------------------------------------------------------------------------

local function box(low: Vector2, high: Vector2): Layout.Rect
	return { X = low.X, Y = low.Y, W = high.X - low.X, H = high.Y - low.Y }
end

-- Whether a card lies over a building that is seen between two corners.
function CitySight.Covers(card: Layout.Rect, low: Vector2, high: Vector2): boolean
	return CityLayout.Overlap(card, box(low, high))
end

-- How the view has to slide so that a building comes out from under its card and stays in the free part of the screen:
-- the shortest way there is, or the next longer ones for `other` 1, 2 .. (at the rim of a district the view slides no
-- further one way, but it does another). nil when there is no room for it at this size.
function CitySight.Away(card: Layout.Rect, free: Layout.Rect, low: Vector2, high: Vector2, other: number?): Vector2?
	local gap = 10
	local ways: { Vector2 } = {}
	local size = high - low
	local function try(x: number, y: number)
		if
			x < free.X
			or y < free.Y
			or x + size.X > free.X + free.W
			or y + size.Y > free.Y + free.H
			or CityLayout.Overlap(card, { X = x, Y = y, W = size.X, H = size.Y })
		then
			return
		end
		table.insert(ways, Vector2.new(x, y) - low)
	end
	local x = math.clamp(low.X, free.X, math.max(free.X, free.X + free.W - size.X))
	local y = math.clamp(low.Y, free.Y, math.max(free.Y, free.Y + free.H - size.Y))
	try(x, card.Y - gap - size.Y)
	try(x, card.Y + card.H + gap)
	try(card.X - gap - size.X, y)
	try(card.X + card.W + gap, y)
	table.sort(ways, function(a: Vector2, b: Vector2): boolean
		return a.Magnitude < b.Magnitude
	end)
	return ways[1 + (other or 0) % math.max(1, #ways)]
end

-- How many times too large a building is for the roomiest place beside its card.
function CitySight.TooLarge(card: Layout.Rect, free: Layout.Rect, low: Vector2, high: Vector2): number
	local gap = 10
	local size = high - low
	local least = math.huge
	local function try(width: number, height: number)
		if width > 0 and height > 0 then
			least = math.min(least, math.max(size.X / width, size.Y / height))
		end
	end
	try(free.W, card.Y - gap - free.Y)
	try(free.W, free.Y + free.H - card.Y - card.H - gap)
	try(card.X - gap - free.X, free.H)
	try(free.X + free.W - card.X - card.W - gap, free.H)
	return least
end

return CitySight
