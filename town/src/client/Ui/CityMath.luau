--!strict
-- Pure helpers for painting and building on any grid of the golem, on top of Shared/Grid: strokes without gaps, where a
-- building goes when a thumb points roughly at a place, and what a stroke will cost. No Roblox services.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared.Config.CityConfig)
local Grid = require(Shared.Grid)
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
						best = { Plot = plot, Turn = face, Fits = false, Reason = reason }
					end
				end
				if fits and cost < bestCost then
					local found: Spot = { Plot = plot, Turn = face, Fits = true }
					best, bestCost = found, cost
				end
			end
		end
	end
	local found: Spot = best or { Plot = cell, Turn = turn, Fits = false }
	if not found.Fits then
		-- As pointed at, not as last tried
		local area = CityMath.Bounds(id, kind, cell, turn)
		local c = column + math.max(0, 1 - area.Left) - math.max(0, area.Right - columns)
		local r = row + math.max(0, 1 - area.Bottom) - math.max(0, area.Top - rows)
		found = {
			Plot = if Grid.Within(id, c, r) then Grid.Cell(id, c, r) else cell,
			Turn = turn,
			Fits = false,
			Reason = firstReason or "That doesn't fit there.",
		}
	end
	return found
end

-- What a thumb on `cell` means for the thing in hand. In a cave it covers that cell, or drops from it to the ground, or
-- rises to the ceiling; where it fits comes first, then where the least rock is in the way. On a deck it goes there or
-- right beside, its door to the nearest road unless the player has `turned` it.
function CityMath.Snap(state: State, id: GridId, kind: string, cell: number, turn: number, turned: boolean): Spot
	return if isCave(id)
		then snapInCave(state, id, kind, cell)
		else snapOnDeck(state, id, kind, cell, turn, turned)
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

return CityMath
