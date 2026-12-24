--!strict
-- Pure helpers for painting and building on any grid of the golem, on top of Shared/Grid: strokes without gaps, where a
-- building goes when a thumb points roughly at a place, and what a stroke will cost. No Roblox services.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared.Config.CityConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local KingdomTypes = require(Shared.KingdomTypes)

type State = KingdomTypes.KingdomState
type GridId = KingdomTypes.GridId

-- Where a building would go. Not fitting, it says why, and which rock to dig away to make it fit, if that helps.
export type Spot = { Plot: number, Turn: number, Fits: boolean, Reason: string?, Dig: { number }? }
type Bounds = { Left: number, Right: number, Bottom: number, Top: number }

local CityMath = {}

local FAR = 60 -- cells outside the grid that a stroke may swing out to

local function isCave(id: GridId): boolean
	return Grid.Of(id).Kind == "Cave"
end

-- The cell under a point measured in cells from the outer corner of cell 1, or nil beside the grid.
function CityMath.CellAt(id: GridId, point: Vector2): number?
	local column, row = math.floor(point.X) + 1, math.floor(point.Y) + 1
	return if Grid.Within(id, column, row) then Grid.Cell(id, column, row) else nil
end

-- Every cell a straight stroke passes, in order. Each shares a side with the one before, so a slanting tunnel or road
-- has no gaps.
function CityMath.Line(id: GridId, from: Vector2, to: Vector2): { number }
	local x0, y0 = math.clamp(from.X, -FAR, FAR), math.clamp(from.Y, -FAR, FAR)
	local x1, y1 = math.clamp(to.X, -FAR, FAR), math.clamp(to.Y, -FAR, FAR)
	local column, row = math.floor(x0), math.floor(y0)
	local lastColumn, lastRow = math.floor(x1), math.floor(y1)
	local dx, dy = x1 - x0, y1 - y0
	local stepX, stepY = if dx > 0 then 1 else -1, if dy > 0 then 1 else -1
	-- How far along the stroke the next column and the next row begin
	local perX = if dx == 0 then math.huge else math.abs(1 / dx)
	local perY = if dy == 0 then math.huge else math.abs(1 / dy)
	local nextX = if dx == 0 then math.huge else (if dx > 0 then column + 1 - x0 else x0 - column) * perX
	local nextY = if dy == 0 then math.huge else (if dy > 0 then row + 1 - y0 else y0 - row) * perY
	local cells = {}
	for _ = 0, math.abs(lastColumn - column) + math.abs(lastRow - row) do
		if Grid.Within(id, column + 1, row + 1) then
			table.insert(cells, Grid.Cell(id, column + 1, row + 1))
		end
		if nextX < nextY then
			column += stepX
			nextX += perX
		else
			row += stepY
			nextY += perY
		end
	end
	return cells
end

-- First and last column, lowest and highest row that a building takes; may lie outside the grid.
function CityMath.Bounds(id: GridId, kind: string, plot: number, turn: number): Bounds
	local column, row = Grid.At(id, plot)
	local fit, hangs = CityConfig[kind].Fit, CityConfig[kind].Hangs
	if isCave(id) then
		local reach = (fit.W - 1) // 2
		local bottom = if hangs then row - fit.H + 1 else row
		return { Left = column - reach, Right = column + reach, Bottom = bottom, Top = bottom + fit.H - 1 }
	end
	local wide, deep = (fit.W - 1) // 2, (fit.D - 1) // 2
	if turn % 2 == 1 then
		wide, deep = deep, wide
	end
	return { Left = column - wide, Right = column + wide, Bottom = row - deep, Top = row + deep }
end

-- The state with other land in one grid.
function CityMath.With(state: State, id: GridId, cells: string): State
	local copy = table.clone(state)
	copy.Land = table.clone(state.Land)
	copy.Land[id] = { Cells = cells, Found = if state.Land[id] then state.Land[id].Found else cells }
	return copy
end

-- The rock to dig so that `kind` fits at a plot, in an order that works. Empty when it fits already, nil when digging
-- alone does not help.
function CityMath.Plan(state: State, id: GridId, kind: string, plot: number): { number }?
	local area = CityMath.Bounds(id, kind, plot, 0)
	local columns, rows = Grid.Of(id).Columns, Grid.Of(id).Rows
	if area.Left < 1 or area.Bottom < 1 or area.Right > columns or area.Top > rows then
		return nil
	end
	local cells = state.Land[id].Cells
	local rock: { number } = {}
	for row = area.Bottom, area.Top do
		for column = area.Left, area.Right do
			local cell = Grid.Cell(id, column, row)
			if string.byte(cells, cell) == 48 then
				table.insert(rock, cell)
			end
		end
	end
	local plan = {}
	local trial = CityMath.With(state, id, cells)
	while #rock > 0 do
		local before = #rock
		for index = #rock, 1, -1 do
			if Grid.CanPaint(trial, id, rock[index], "Dig") then
				cells = Grid.Set(cells, rock[index], "1")
				trial.Land[id] = { Cells = cells, Found = cells }
				table.insert(plan, table.remove(rock, index) :: number)
			end
		end
		if #rock == before then
			return nil
		end
	end
	return if Grid.Fits(trial, id, kind, plot, 0) then plan else nil
end

local function snapInCave(state: State, id: GridId, kind: string, cell: number): Spot
	local config, land = CityConfig[kind], state.Land[id].Cells
	local fit = config.Fit
	local columns, rows = Grid.Of(id).Columns, Grid.Of(id).Rows
	local away = if config.Hangs then 1 else -1 -- from the plot to the solid rock that carries it
	local column, row = Grid.At(id, cell)
	local reach = (fit.W - 1) // 2
	local low, high = 1 + reach, columns - reach
	local function open(c: number, r: number): boolean
		return Grid.Within(id, c, r) and string.byte(land, Grid.Cell(id, c, r)) == 49
	end
	local tries: { { number } } = {} -- { row, how unlikely }
	for back = -1, fit.H do
		-- One cell off is still what a thumb may have meant
		local near = back < 0 or back == fit.H
		table.insert(tries, { row + away * back, if near then 2 else back * 0.3 })
	end
	local ground = row
	while open(column, ground) and open(column, ground + away) do
		ground += away
	end
	if math.abs(ground - row) >= fit.H then
		table.insert(tries, { ground, 1 })
	end

	local best: Spot?, bestCost = nil, math.huge
	local dig: Spot?, digCost = nil, math.huge
	for _, entry in tries do
		for aside = -reach - 1, reach + 1 do
			local c, r = math.clamp(column + aside, low, high), entry[1]
			local beside = math.abs(aside) > reach
			if Grid.Within(id, c, r) then
				local plot = Grid.Cell(id, c, r)
				local cost = entry[2] + math.abs(c - column) + (if beside then 1 else 0)
				local fits, reason = Grid.Fits(state, id, kind, plot, 0)
				if fits and cost < bestCost then
					local found: Spot = { Plot = plot, Turn = 0, Fits = true }
					best, bestCost = found, cost
				elseif not fits and best == nil and cost < 2 + reach and not beside then
					local plan = CityMath.Plan(state, id, kind, plot)
					if plan and #plan > 0 and #plan + cost < digCost then
						local found: Spot = { Plot = plot, Turn = 0, Fits = false, Reason = reason, Dig = plan }
						dig = found
						digCost = #plan + cost
					end
				end
			end
		end
	end
	local found = best or dig
	if found then
		return found
	end
	local r = if config.Hangs then math.max(row, fit.H) else math.min(row, rows - fit.H + 1)
	local plot = Grid.Cell(id, math.clamp(column, low, high), r)
	local _, reason = Grid.Fits(state, id, kind, plot, 0)
	local reached = false
	for _, part in Grid.Footprint(id, kind, plot, 0) do
		reached = reached or string.byte(land, part) == 49
	end
	if not reached then
		reason = "Dig a way there first."
	end
	return { Plot = plot, Turn = 0, Fits = false, Reason = reason or "That doesn't fit there." }
end

local function snapOnDeck(state: State, id: GridId, kind: string, cell: number, turn: number, turned: boolean): Spot
	local columns, rows = Grid.Of(id).Columns, Grid.Of(id).Rows
	local column, row = Grid.At(id, cell)
	local firstReason: string? = nil
	-- The cell itself first, then around it: a thumb is wider than a cell
	local best: Spot?, bestCost = nil, math.huge
	for up = -1, 1 do
		for aside = -1, 1 do
			local cost = math.abs(up) + math.abs(aside)
			local face = turn
			local at = Grid.Cell(id, math.clamp(column + aside, 1, columns), math.clamp(row + up, 1, rows))
			if not turned then
				face = Grid.BestTurn(state, id, kind, at, turn)
			end
			local area = CityMath.Bounds(id, kind, at, face)
			local c = column + aside + math.max(0, 1 - area.Left) - math.max(0, area.Right - columns)
			local r = row + up + math.max(0, 1 - area.Bottom) - math.max(0, area.Top - rows)
			if Grid.Within(id, c, r) then
				local plot = Grid.Cell(id, c, r)
				local fits, reason = Grid.Fits(state, id, kind, plot, face)
				if cost == 0 then
					firstReason = reason
					if best == nil then
						local first: Spot = { Plot = plot, Turn = face, Fits = false, Reason = reason }
						best = first
					end
				end
				if fits and cost < bestCost then
					local found: Spot = { Plot = plot, Turn = face, Fits = true }
					best, bestCost = found, cost
				end
			end
		end
	end
	if best and (best :: Spot).Fits then
		return best :: Spot
	else
		-- As pointed at, not as last tried
		local area = CityMath.Bounds(id, kind, cell, turn)
		local c = column + math.max(0, 1 - area.Left) - math.max(0, area.Right - columns)
		local r = row + math.max(0, 1 - area.Bottom) - math.max(0, area.Top - rows)
		return {
			Plot = if Grid.Within(id, c, r) then Grid.Cell(id, c, r) else cell,
			Turn = turn,
			Fits = false,
			Reason = firstReason or "That doesn't fit there.",
		}
	end
end

-- What a thumb on `cell` means for the thing in hand. In a cave it covers that cell, or drops from it to the ground, or
-- rises to the ceiling; where it fits comes first, then where the least rock is in the way. On a deck it goes there or
-- right beside, its door to the nearest road unless the player has `turned` it.
function CityMath.Snap(state: State, id: GridId, kind: string, cell: number, turn: number, turned: boolean): Spot
	return if isCave(id) then snapInCave(state, id, kind, cell) else snapOnDeck(state, id, kind, cell, turn, turned)
end

-- The rock that can be dug right now.
function CityMath.Edge(state: State, id: GridId): { number }
	local cells, land = {}, state.Land[id].Cells
	for cell = 1, Grid.Count(id) do
		if string.byte(land, cell) == 48 and Grid.CanPaint(state, id, cell, "Dig") then
			table.insert(cells, cell)
		end
	end
	return cells
end

-- A straight way from what is dug, or from the nearest road, to a cell, for the hand that shows what to do. The cells
-- that still have to be painted, starting where the way begins.
function CityMath.WayTo(state: State, id: GridId, goal: number): { number }
	local cave = isCave(id)
	local land = state.Land[id].Cells
	local passable = string.byte(if cave then "1" else "r")
	local columns, count = Grid.Of(id).Columns, Grid.Count(id)
	-- Outwards from the goal; what is open next to nothing but itself (the way's own cell) does not count
	local from: { [number]: number } = { [goal] = goal }
	local queue, head = { goal }, 1
	local reached = if cave then nil else Grid.Reached(state)[id]
	local last: number? = nil
	while head <= #queue do
		local cell = queue[head]
		head += 1
		if cell ~= goal and string.byte(land, cell) == passable then
			last = cell
			break
		end
		local column = (cell - 1) % columns
		for _, try in
			{
				if column > 0 then cell - 1 else 0,
				if column < columns - 1 then cell + 1 else 0,
				cell - columns,
				cell + columns,
			}
		do
			if try >= 1 and try <= count and from[try] == nil then
				local free = if string.byte(land, try) == passable
					then true
					elseif cave then Grid.BuildingAt(id, state.Buildings, try) == nil
					else (Grid.CanPaint(state, id, try, "Road"))
				if free then
					from[try] = cell
					table.insert(queue, try)
				end
			end
		end
	end
	if last == nil or (reached and #queue <= 1) then
		return {}
	end
	local way = {}
	local cell = last :: number
	while cell ~= goal do
		cell = from[cell]
		if string.byte(land, cell) ~= passable then
			table.insert(way, cell)
		end
	end
	return way
end

-- Between the grids and the world ---------------------------------------------------------------------------------------

local CELL = GridConfig.Cell

-- The body part that carries a grid, in the world; the places of Shared/Grid times the body's scale are measured from it.
function CityMath.Base(host: Instance, id: GridId, scale: number): CFrame?
	local at, facing = Grid.Look(host, id, 1, 0), Grid.Facing(id, 0)
	return if at
		then at * (CFrame.new(Grid.Place(id, 1) * scale) * CFrame.Angles(0, math.atan2(-facing.X, -facing.Z), 0)):Inverse()
		else nil
end

-- The middle of a grid in body units: of the rock's face for a cave, of the ground for a deck. And half its size, along
-- X and along Y or Z.
function CityMath.Middle(id: GridId): (Vector3, Vector2)
	local grid = GridConfig.Grids[id]
	local half = Vector2.new(grid.Columns, grid.Rows) * CELL / 2
	if grid.Kind == "Cave" then
		return grid.Center + Vector3.new(0, half.Y, CityMath.Front(id) - grid.Center.Z), half
	end
	local first, last = Grid.Place(id, 1), Grid.Place(id, Grid.Count(id))
	return (first + last) / 2, Vector2.new(half.X, math.abs(last.Z - first.Z) / 2 + CELL / 2)
end

-- Where the face of a cave's rock is, along Z.
function CityMath.Front(id: GridId): number
	local grid = GridConfig.Grids[id]
	return grid.Center.Z + (if grid.Faces == "Back" then 1 else -1) * grid.Depth / 2
end

-- Points that have to be in view for a grid to be in view, relative to its middle: corners, and the roofs over a deck.
function CityMath.Corners(id: GridId): { Vector3 }
	local middle, half = CityMath.Middle(id)
	local points = {}
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			if GridConfig.Grids[id].Kind == "Cave" then
				table.insert(points, Vector3.new(x * half.X, y * half.Y, 0))
			else
				local columns = GridConfig.Grids[id].Columns
				local cell = if y < 0 then 1 else Grid.Count(id) - columns + 1
				local ground = Vector3.new(x * half.X, Grid.Place(id, cell).Y - middle.Y, y * half.Y)
				table.insert(points, ground)
				table.insert(points, ground + Vector3.new(0, CELL * 2, 0))
			end
		end
	end
	return points
end

-- A way over the screen, in pixels, as a way over the grid: along X, and up a cave or back over a deck. The view goes
-- the other way than the finger, so that what is under it stays there. `yaw` and `pitch` are the camera's.
function CityMath.Slide(id: GridId, delta: Vector2, yaw: number, pitch: number): Vector2
	if GridConfig.Grids[id].Kind == "Cave" then
		return Vector2.new(if GridConfig.Grids[id].Faces == "Back" then -delta.X else delta.X, delta.Y)
	end
	local turn, steep = math.rad(yaw), math.max(0.3, math.sin(math.rad(pitch)))
	local along, deep = delta.X, delta.Y / steep
	return Vector2.new(math.cos(turn) * along - math.sin(turn) * deep, math.sin(turn) * along + math.cos(turn) * deep)
end

-- What a ray in body units, measured from the grid's body part, meets: cells from the outer corner of cell 1, also beside
-- the grid, so that strokes can leave it and come back. In a cave at the face of the rock, or with `inside` in the middle
-- of the room. nil when it meets nothing.
function CityMath.Hit(id: GridId, from: Vector3, along: Vector3, inside: boolean): Vector2?
	local grid = GridConfig.Grids[id]
	local center = grid.Center
	if grid.Kind == "Cave" then
		if math.abs(along.Z) < 1e-4 then
			return nil
		end
		local far = ((if inside then center.Z else CityMath.Front(id)) - from.Z) / along.Z
		if far <= 0 then
			return nil
		end
		local at = from + along * far
		return Vector2.new((at.X - center.X) / CELL + grid.Columns / 2, (at.Y - center.Y) / CELL)
	elseif along.Y > -1e-3 then
		return nil
	end
	local shelf = grid.Shelf
	local steps = if shelf then math.ceil(grid.Rows / shelf.Rows) else 1
	local front = center.Z - grid.Rows * CELL / 2
	local beside: Vector2? = nil
	for step = 0, steps - 1 do
		local far = (center.Y - (if shelf then shelf.Drop * step else 0) - from.Y) / along.Y
		local at = from + along * far
		local column = (at.X - center.X) / CELL + grid.Columns / 2
		if shelf == nil then
			return if far > 0 then Vector2.new(column, (at.Z - front) / CELL) else nil
		end
		local row = (at.Z - front - step * (shelf.Rows * CELL + shelf.Out)) / CELL
		if far > 0 and row >= 0 and row < shelf.Rows then
			return Vector2.new(column, step * shelf.Rows + row)
		elseif far > 0 and (beside == nil or row >= shelf.Rows) then
			-- Between two steps, or off the last one
			beside =
				Vector2.new(column, step * shelf.Rows + (if row < 0 then math.min(row, -0.01) else shelf.Rows - 0.01))
		end
	end
	return beside
end

-- The cells of this grid that a service reaches along roads and tunnels, itself left out, nearest first.
function CityMath.Range(state: State, id: GridId, kind: string, plot: number, turn: number, range: number): { number }
	local cells: { number } = {}
	local steps: { [number]: number } = {}
	for _, cell in Grid.Front(id, kind, plot, turn) do
		if Grid.Walkable(state, id, cell) then
			steps[cell] = 0
			table.insert(cells, cell)
		end
	end
	local head = 1
	while head <= #cells do
		local cell = cells[head]
		head += 1
		if steps[cell] < range then
			for _, spot in Grid.Neighbours(state, id, cell) do
				if spot.Grid == id and steps[spot.Cell] == nil then
					steps[spot.Cell] = steps[cell] + 1
					table.insert(cells, spot.Cell)
				end
			end
		end
	end
	return cells
end

-- One cell further for a key or stick pushed `direction` (Y down, as on the screen), seen with this yaw.
function CityMath.StepCell(id: GridId, cell: number, direction: Vector2, yaw: number): number?
	local way = CityMath.Slide(id, -direction, yaw, 90)
	local column, row = Grid.At(id, cell)
	if math.abs(way.X) >= math.abs(way.Y) then
		column += math.sign(way.X)
	else
		row += math.sign(way.Y)
	end
	return if Grid.Within(id, column, row) then Grid.Cell(id, column, row) else nil
end

return CityMath
