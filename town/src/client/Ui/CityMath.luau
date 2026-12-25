--!strict
-- Pure helpers for painting and building on any grid of the golem, on top of Shared/Grid: strokes without gaps, where a
-- building goes when a thumb points roughly at a place, and what a stroke will cost. No Roblox services.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared.Config.CityConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local Inside = require(Shared.Inside)
local KingdomTypes = require(Shared.KingdomTypes)
local LandStyle = require(Shared.Config.LandStyle)

local CityFloors = require(script.Parent.CityFloors)
local CityLand = require(script.Parent.CityLand)
local CityUiConfig = require(Shared.Config.CityUiConfig)
local UiConfig = require(Shared.Config.UiConfig)
local ViewMath = require(script.Parent.ViewMath)

type State = KingdomTypes.KingdomState
type GridId = KingdomTypes.GridId

-- Where a building would go. Not fitting, it says why, and what helps: rock to dig away, or a floor to lay under it.
export type Spot = {
	Plot: number,
	Turn: number,
	Fits: boolean,
	Reason: string?,
	Dig: { number }?,
	Floor: { number }?,
}

local CityMath = {}

local ROCK = LandStyle.Rock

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

CityMath.Bounds = CityLand.Bounds
CityMath.With = CityLand.With

-- A stroke with a wider brush: around each cell `size` x `size`, every cell once, in the order of the stroke.
function CityMath.Brush(id: GridId, line: { number }, size: number): { number }
	if size <= 1 then
		return line
	end
	local cells: { number } = {}
	local seen: { [number]: boolean } = {}
	local low = -((size - 1) // 2)
	for _, cell in line do
		local column, row = Grid.At(id, cell)
		for up = low, low + size - 1 do
			for aside = low, low + size - 1 do
				if Grid.Within(id, column + aside, row + up) then
					local one = Grid.Cell(id, column + aside, row + up)
					if not seen[one] then
						seen[one] = true
						table.insert(cells, one)
					end
				end
			end
		end
	end
	return cells
end

export type Box = { Left: number, Right: number, Bottom: number, Top: number }

-- The rectangle between two points, in cells; nil when all of it lies beside the grid.
function CityMath.BoxOf(id: GridId, from: Vector2, to: Vector2): Box?
	local columns, rows = Grid.Of(id).Columns, Grid.Of(id).Rows
	local left, right = math.floor(math.min(from.X, to.X)) + 1, math.floor(math.max(from.X, to.X)) + 1
	local bottom, top = math.floor(math.min(from.Y, to.Y)) + 1, math.floor(math.max(from.Y, to.Y)) + 1
	if left > columns or right < 1 or bottom > rows or top < 1 then
		return nil
	end
	return {
		Left = math.max(1, left),
		Right = math.min(columns, right),
		Bottom = math.max(1, bottom),
		Top = math.min(rows, top),
	}
end

-- Its cells, row by row from the side where the stroke began: that is where people start to dig.
function CityMath.Fill(id: GridId, box: Box, from: Vector2): { number }
	local cells = {}
	local down = from.Y > (box.Bottom + box.Top) / 2
	local back = from.X > (box.Left + box.Right) / 2
	for up = 0, box.Top - box.Bottom do
		local row = if down then box.Top - up else box.Bottom + up
		for aside = 0, box.Right - box.Left do
			table.insert(cells, Grid.Cell(id, if back then box.Right - aside else box.Left + aside, row))
		end
	end
	return cells
end

local function around(id: GridId, cell: number): { number }
	local column, row = Grid.At(id, cell)
	local columns, rows = Grid.Of(id).Columns, Grid.Of(id).Rows
	local list = {}
	if column > 1 then
		table.insert(list, cell - 1)
	end
	if column < columns then
		table.insert(list, cell + 1)
	end
	if row > 1 then
		table.insert(list, cell - columns)
	end
	if row < rows then
		table.insert(list, cell + columns)
	end
	return list
end

-- The rock to dig so that `kind` fits at a plot, if need be with a floor laid afterwards; in an order that works. Empty
-- when there is none, nil when digging alone does not help.
function CityMath.Plan(state: State, id: GridId, kind: string, plot: number): { number }?
	local area = CityMath.Bounds(id, kind, plot, 0)
	local columns, rows = Grid.Of(id).Columns, Grid.Of(id).Rows
	if area.Left < 1 or area.Bottom < 1 or area.Right > columns or area.Top > rows then
		return nil
	end
	local cells = state.Land[id].Cells
	local after = cells
	local rock: { [number]: boolean } = {}
	local count = 0
	local plan: { number } = {}
	for row = area.Bottom, area.Top do
		for column = area.Left, area.Right do
			local cell = Grid.Cell(id, column, row)
			if not Grid.IsDug(cells, cell) then
				if not Grid.CanMark(state, id, cell) then
					return nil
				end
				rock[cell] = true
				count += 1
				after = Grid.Set(after, cell, "1")
			end
		end
	end
	-- From the edge of what is open
	for cell in rock do
		for _, beside in around(id, cell) do
			if Grid.IsDug(cells, beside) then
				table.insert(plan, cell)
				break
			end
		end
	end
	table.sort(plan)
	for _, cell in plan do
		rock[cell] = nil
	end
	local head = 1
	while head <= #plan do
		for _, beside in around(id, plan[head]) do
			if rock[beside] then
				rock[beside] = nil
				table.insert(plan, beside)
			end
		end
		head += 1
	end
	if #plan < count then
		return nil
	end
	local trial = CityMath.With(state, id, after)
	local fine = Grid.Fits(trial, id, kind, plot, 0) or CityLand.FloorFor(trial, id, kind, plot) ~= nil
	return if fine then plan else nil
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
		return Grid.Within(id, c, r) and Grid.IsDug(land, Grid.Cell(id, c, r))
	end
	local tries: { { number } } = {} -- { row, how unlikely }
	for back = -1, fit.H do
		-- One cell off is still what a thumb may have meant
		local near = back < 0 or back == fit.H
		table.insert(tries, { row + away * back, if near then 2 else back * 0.3 })
	end
	local ground = row
	local function carries(c: number, r: number): boolean -- a floor that is there already
		return not config.Hangs and string.byte(land, Grid.Cell(id, c, r)) == 50
	end
	while open(column, ground) and open(column, ground + away) and not carries(column, ground) do
		ground += away
	end
	-- Pointed at high up in a hall, it goes there on a floor of its own; else down to the ground
	local high_ = math.abs(ground - row) >= fit.H
	local aloft: { number }?, aloftPlot = nil, 0
	if high_ then
		for aside = 0, reach do
			for _, c in { math.clamp(column - aside, low, high), math.clamp(column + aside, low, high) } do
				local plot = Grid.Cell(id, c, row)
				aloft = aloft or CityLand.FloorFor(state, id, kind, plot)
				aloftPlot = if aloft and aloftPlot == 0 then plot else aloftPlot
			end
		end
	end
	if high_ and aloft == nil then
		table.insert(tries, { ground, 1 })
	end

	local best: Spot?, bestCost = nil, math.huge
	local dig: Spot?, digCost = nil, math.huge
	local floor: Spot?, floorCost = nil, math.huge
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
					local under = if cost < floorCost then CityLand.FloorFor(state, id, kind, plot) else nil
					if under then
						local found: Spot = { Plot = plot, Turn = 0, Fits = false, Reason = reason, Floor = under }
						floor, floorCost = found, cost
						continue
					end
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
	if best == nil and aloft then
		return { Plot = aloftPlot, Turn = 0, Fits = false, Reason = "There is no floor under it.", Floor = aloft }
	end
	local found = best or floor or dig
	if found then
		return found
	end
	local r = if config.Hangs then math.max(row, fit.H) else math.min(row, rows - fit.H + 1)
	local plot = Grid.Cell(id, math.clamp(column, low, high), r)
	local _, reason = Grid.Fits(state, id, kind, plot, 0)
	local reached = false
	for _, part in Grid.Footprint(id, kind, plot, 0) do
		reached = reached or Grid.IsDug(land, part)
	end
	if not reached then
		reason = "Dig a way there first."
	end
	return { Plot = plot, Turn = 0, Fits = false, Reason = reason or "That doesn't fit there." }
end

local function snapOnDeck(state: State, id: GridId, kind: string, cell: number, turn: number, turned: boolean): Spot
	local columns, rows = Grid.Of(id).Columns, Grid.Of(id).Rows
	local column, row = Grid.At(id, cell)
	-- Where rock is pointed at the player may want it dug away: only right beside it then
	local reach = if string.byte(state.Land[id].Cells, cell) == 48 then 1 else CityUiConfig.SnapCells
	local firstReason: string? = nil
	-- The cell itself first, then around it: a thumb is wider than a cell
	local best: Spot?, bestCost = nil, math.huge
	local ring = 0
	while ring <= reach and not (best and (best :: Spot).Fits) do
		for step = 0, if ring == 0 then 0 else ring * 8 - 1 do
			-- Around the square of cells that lie `ring` away
			local side, along = step // math.max(1, ring * 2), step % math.max(1, ring * 2) - ring
			local aside = if side == 0 then along elseif side == 1 then ring elseif side == 2 then -along else -ring
			local up = if side == 0 then -ring elseif side == 1 then along elseif side == 2 then ring else -along
			if not Grid.Within(id, column + aside, row + up) then
				continue
			end
			local cost = math.sqrt(up * up + aside * aside)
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
		ring += 1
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
-- right beside, its door to the road that touches it unless the player has `turned` it.
function CityMath.Snap(state: State, id: GridId, kind: string, cell: number, turn: number, turned: boolean): Spot
	return if isCave(id) then snapInCave(state, id, kind, cell) else snapOnDeck(state, id, kind, cell, turn, turned)
end

-- The rock beside what is open that is not marked yet: where digging begins.
function CityMath.Edge(state: State, id: GridId): { number }
	local cells, land = {}, state.Land[id].Cells
	local marked = CityLand.Set(state, id)
	for cell = 1, Grid.Count(id) do
		if string.byte(land, cell) == 48 and not marked[cell] then
			for _, beside in around(id, cell) do
				if Grid.IsDug(land, beside) then
					if Grid.CanMark(state, id, cell) then
						table.insert(cells, cell)
					end
					break
				end
			end
		end
	end
	return cells
end

-- A straight way from what is dug, or from the nearest road, to a cell, for the hand that shows what to do. The cells
-- that still have to be painted, starting where the way begins.
function CityMath.WayTo(state: State, id: GridId, goal: number): { number }
	local cave = isCave(id)
	local land = state.Land[id].Cells
	local marked = if cave then CityLand.Set(state, id) else {}
	local function open(cell: number): boolean -- what is marked will be
		return if cave then Grid.IsDug(land, cell) or marked[cell] == true else string.byte(land, cell) == 114
	end
	local columns, count = Grid.Of(id).Columns, Grid.Count(id)
	-- Outwards from the goal; what is open next to nothing but itself (the way's own cell) does not count
	local from: { [number]: number } = { [goal] = goal }
	local queue, head = { goal }, 1
	local reached = if cave then nil else Grid.Reached(state)[id]
	local last: number? = nil
	while head <= #queue do
		local cell = queue[head]
		head += 1
		if cell ~= goal and open(cell) then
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
				local free = if open(try)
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
		if not open(cell) then
			table.insert(way, cell)
		end
	end
	return way
end

-- Between the grids and the world ---------------------------------------------------------------------------------------

local CELL = GridConfig.Cell

-- A cavern's ground, or one of the floors above it: flat, around the middle of its own part of the stage
local function isDeep(id: GridId): boolean
	return GridConfig.Grids[id].Kind == "Cavern" or CityFloors.IsStorey(id)
end

-- Whether the grid can be looked at on this host: caverns lie on the hero's stage alone, not on the body (CAVERNS.md).
function CityMath.IsThere(host: Instance?, id: GridId): boolean
	return not isDeep(id) or (host ~= nil and host:GetAttribute("Stage") == true)
end

-- The body part that carries a grid, in the world; the places of Shared/Grid times the body's scale are measured from it.
-- nil while it is missing, and for a cavern anywhere but on the stage.
function CityMath.Base(host: Instance, id: GridId, scale: number): CFrame?
	if isDeep(id) then
		local ground = CityFloors.Ground(id)
		local floor = if CityMath.IsThere(host, id) then host:FindFirstChild(Inside.Carrier(ground)) else nil
		return if floor and floor:IsA("BasePart")
			then floor.CFrame * CFrame.new(0, CityFloors.High(id) * CELL * scale, 0)
			else nil
	end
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

-- Where the face of a cave's rock is, along Z: where City/CaveLand draws it, halfway up its lean. The rock lies back from
-- the front of the grid's box; a pointer that met the box would dig cells away from where it points.
function CityMath.Front(id: GridId): number
	local grid = GridConfig.Grids[id]
	local face = math.max(ROCK.Face, 0.03 - grid.Depth / 2) + ROCK.Lean / 2
	return grid.Center.Z + (if grid.Faces == "Back" then -face else face)
end

-- Points that have to be in view at zoom 1, relative to the grid's middle: its corners and the roofs over a deck, drawn
-- together a little, so that a big grid can be looked at from near and still be seen whole.
local wholeInView = false
function CityMath.SetWhole(whole: boolean)
	wholeInView = whole
end

function CityMath.Corners(id: GridId): { Vector3 }
	local middle, half = CityMath.Middle(id)
	local points = {}
	local share = if wholeInView
		then CityUiConfig.WholeShare
		elseif GridConfig.Grids[id].Shelf then CityUiConfig.ShelfShare
		else CityUiConfig.NearShare
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			if GridConfig.Grids[id].Kind == "Cave" then
				table.insert(points, Vector3.new(x * half.X, y * half.Y, 0) * share)
			else
				local columns = GridConfig.Grids[id].Columns
				local cell = if y < 0 then 1 else Grid.Count(id) - columns + 1
				local ground = Vector3.new(x * half.X, Grid.Place(id, cell).Y - middle.Y, y * half.Y)
				table.insert(points, ground * share)
				table.insert(points, ground * share + Vector3.new(0, CELL * 2, 0))
			end
		end
	end
	return points
end

-- Which terrace of a deck the view is over, `back` body units behind the grid's middle: 0 for the first, and between
-- two whole numbers near a brink, where the view glides from one to the next. And how fast that changes with `back`.
local function terrace(id: GridId, back: number): (number, number)
	local grid = GridConfig.Grids[id]
	local shelf = grid.Shelf
	if shelf == nil then
		return 0, 0
	end
	local _, half = CityMath.Middle(id)
	local along, long = back + half.Y, shelf.Rows * CELL + shelf.Out
	local reach = shelf.Out / 2 + CityUiConfig.ShelfRamp * CELL
	local level, change = 0, 0
	for brink = 1, math.ceil(grid.Rows / shelf.Rows) - 1 do
		local share = math.clamp((along - (brink * long - shelf.Out / 2 - reach)) / (reach * 2), 0, 1)
		level += share * share * (3 - 2 * share)
		change += 6 * share * (1 - share) / (reach * 2)
	end
	return level, change
end

-- How high a mountain is around a place, `across` and `back` body units from its grid's middle: the heights of the cells
-- around it run together, so that the view climbs evenly even where the slope bends.
local function swell(id: GridId, across: number, back: number): number
	local _, half = CityMath.Middle(id)
	local column, row = (across + half.X) / CELL + 0.5, (back + half.Y) / CELL + 0.5
	local reach = CityUiConfig.MountainRamp
	local sum = 0
	for c = -reach, reach do
		for r = -reach, reach do
			sum += Grid.Rise(id, column + c, row + r)
		end
	end
	return sum / (2 * reach + 1) ^ 2
end

-- How far above the middle of its grid the camera looks when the view has moved `back` body units over a deck. Over
-- terraces it stays on the ground of the one below it, so that each is seen from as far as the others, and near a
-- brink it glides to the next without a jump. On a mountain it stays on the ground too, which needs `across` as well.
-- Zero on level ground.
function CityMath.Rise(id: GridId, back: number, across: number?): number
	local shelf = GridConfig.Grids[id].Shelf
	if shelf == nil then
		return if GridConfig.Mountains[id] and across then swell(id, across, back) else 0
	end
	local middle = CityMath.Middle(id)
	return Grid.Place(id, 1).Y - middle.Y - shelf.Drop * (terrace(id, back))
end

-- How much Rise changes for each body unit further back.
function CityMath.Slope(id: GridId, back: number): number
	local shelf = GridConfig.Grids[id].Shelf
	return if shelf then -shelf.Drop * select(2, terrace(id, back)) else 0
end

-- A way over the screen, in pixels, as a way over the grid: along X, and up a cave or back over a deck. The view goes
-- the other way than the finger, so that what is under it stays there. `yaw` and `pitch` are the camera's. `back` is
-- how far behind the grid's middle the view is, which counts near the brink of a terrace: there the view climbs too
-- (Rise), so it needs less of a way. Without it the ground is taken as level.
function CityMath.Slide(id: GridId, delta: Vector2, yaw: number, pitch: number, back: number?): Vector2
	if GridConfig.Grids[id].Kind == "Cave" then
		return Vector2.new(if GridConfig.Grids[id].Faces == "Back" then -delta.X else delta.X, delta.Y)
	end
	local turn, steep = math.rad(yaw), math.max(0.3, math.sin(math.rad(pitch)))
	local slope = if back then CityMath.Slope(id, back) else 0
	if slope ~= 0 then
		-- What climbs moves over the screen as well
		local climb = slope * math.cos(math.rad(pitch))
		local size = math.max(0.3, steep + math.cos(turn) * climb)
		return Vector2.new(
			((steep * math.cos(turn) + climb) * delta.X - math.sin(turn) * delta.Y) / size,
			(steep * math.sin(turn) * delta.X + math.cos(turn) * delta.Y) / size
		)
	end
	local along, deep = delta.X, delta.Y / steep
	return Vector2.new(math.cos(turn) * along - math.sin(turn) * deep, math.sin(turn) * along + math.cos(turn) * deep)
end

-- The way of a finger, in pixels, that moves the view so far over the grid: Slide the other way round.
function CityMath.Unslide(id: GridId, way: Vector2, yaw: number, pitch: number, back: number?): Vector2
	local x = CityMath.Slide(id, Vector2.new(1, 0), yaw, pitch, back)
	local y = CityMath.Slide(id, Vector2.new(0, 1), yaw, pitch, back)
	local size = x.X * y.Y - x.Y * y.X
	return Vector2.new((way.X * y.Y - way.Y * y.X) / size, (way.Y * x.X - way.X * x.Y) / size)
end

-- How many body units a pixel is while the building camera shows a grid at zoom 1. `offset` is from the middle of the
-- screen to that of the free part, all in the camera's pixels.
function CityMath.UnitsPerPixel(id: GridId, viewHeight: number, offset: Vector2, free: Vector2): number
	local cave, view = isCave(id), CityUiConfig.Views[id]
	local fov = if cave then UiConfig.CaveFieldOfView else CityUiConfig.DeckFieldOfView
	local edge = if cave then UiConfig.CaveMargin else math.min(UiConfig.FitMargin, free.Y * UiConfig.FitMarginShare)
	local room = free - Vector2.new(edge, edge) * 2
	local far = ViewMath.FitOrbit(
		CityMath.Corners(id),
		view.Yaw,
		view.Pitch,
		fov,
		viewHeight,
		offset,
		room,
		UiConfig.CaveNearest
	)
	return far * math.tan(math.rad(fov) / 2) / (viewHeight / 2)
end

-- Where a cell lies from the middle of its grid, as the camera counts: X, and Y in a cave or Z on a deck.
function CityMath.FromMiddle(id: GridId, cell: number): Vector2
	local _, half = CityMath.Middle(id)
	local column, row = Grid.At(id, cell)
	return Vector2.new((column - 0.5) * CELL - half.X, (row - 0.5) * CELL - half.Y)
end

-- Which way the view should move for a finger near the edge of the picture; zero further in. Up to 1 each way.
function CityMath.EdgeWay(point: Vector2, area: { X: number, Y: number, W: number, H: number }, reach: number): Vector2
	local function along(at: number, low: number, size: number): number
		if at < low + reach then
			return math.max(-1, (at - low - reach) / reach)
		elseif at > low + size - reach then
			return math.min(1, (at - low - size + reach) / reach)
		end
		return 0
	end
	return Vector2.new(along(point.X, area.X, area.W), along(point.Y, area.Y, area.H))
end

-- The way into a grid from the one before it, on the way from the heart: nil for the heart's own.
function CityMath.Entrance(id: GridId): number?
	for _, way in GridConfig.Ways do
		if way.B == id then
			return Grid.Cell(id, way.ColumnB, way.RowB)
		end
	end
	return nil
end

-- Where to look first in a grid: at what is there already, else where the way into it is.
function CityMath.Home(state: State, id: GridId): number
	local grid = GridConfig.Grids[id]
	if id == GridConfig.Heart.Grid and CityLand.IsLearning(state) then
		local heart = GridConfig.Heart
		return Grid.Cell(id, (heart.Left + heart.Right) // 2, (heart.Bottom + heart.Top) // 2)
	end
	local x, y, count = 0, 0, 0
	for _, building in state.Buildings do
		if building.Grid == id then
			local column, row = Grid.At(id, building.Plot)
			x, y, count = x + column, y + row, count + 1
		end
	end
	if count > 0 then
		return Grid.Cell(id, x // count, y // count)
	end
	-- The ways that lead on from here are open from birth and lie at the far end: the skull's way up to the crown would
	-- pull the view to the middle of the rock, and the way in at the bottom would be off the screen. They don't count.
	local start = string.byte(if grid.Kind == "Cave" then "1" else "r")
	for cell = 1, Grid.Count(id) do
		if
			string.byte(state.Land[id].Cells, cell) == start
			and (not Grid.IsWay(id, cell) or cell == CityMath.Entrance(id))
		then
			local column, row = Grid.At(id, cell)
			x, y, count = x + column, y + row, count + 1
		end
	end
	return if count > 0
		then Grid.Cell(id, x // count, y // count)
		else CityMath.Entrance(id) or Grid.Cell(id, grid.Columns // 2, grid.Rows // 2)
end

-- Mountains -----------------------------------------------------------------------------------------------------------
-- The camera looks at the level ground under small hills, but goes up a mountain with the town on it. All of it from
-- Grid.Rise, looked up once for each deck: the land never changes its shape.
type Heights = { Smooth: { number }, Wide: number, Tallest: number }
local heights: { [GridId]: Heights } = {}

local function heightsOf(id: GridId): Heights
	local known = heights[id]
	if known then
		return known
	end
	local columns, rows = Grid.Of(id).Columns, Grid.Of(id).Rows
	local wide = columns + 1
	local reach = CityUiConfig.Orbit.SmoothCells
	local tallest = 0
	-- At the corners of the cells, blurred along the rows and then along the columns
	local raw: { number }, half: { number }, smooth: { number } = {}, {}, {}
	for row = 0, rows do
		for column = 0, columns do
			local high = Grid.Rise(id, column + 0.5, row + 0.5)
			tallest = math.max(tallest, high)
			table.insert(raw, high)
		end
	end
	local function blur(from: { number }, into: { number }, across: number, down: number)
		for row = 0, rows do
			for column = 0, columns do
				local sum, weight = 0, 0
				for off = -3 * reach, 3 * reach do
					local share = math.exp(-(off / reach) ^ 2)
					local x = math.clamp(column + off * across, 0, columns)
					local z = math.clamp(row + off * down, 0, rows)
					sum += from[z * wide + x + 1] * share
					weight += share
				end
				table.insert(into, sum / weight)
			end
		end
	end
	blur(raw, half, 1, 0)
	blur(half, smooth, 0, 1)
	local made: Heights = { Smooth = smooth, Wide = wide, Tallest = tallest }
	heights[id] = made
	return made
end

-- The highest ground of a deck over its level ground.
function CityMath.Tallest(id: GridId): number
	return if isCave(id) then 0 else heightsOf(id).Tallest
end

-- How far the camera climbs with the land at a place of a deck (body units, as Grid.Place): not at all over hills, and
-- up and down a mountain in one smooth line. Beside the grid as at its nearest edge.
function CityMath.Climb(id: GridId, x: number, z: number): number
	local grid = GridConfig.Grids[id]
	if grid.Kind == "Cave" or grid.Shelf then
		return 0
	end
	local rules, known = CityUiConfig.Orbit, heightsOf(id)
	if known.Tallest <= rules.HillMost then
		return 0
	end
	local column = math.clamp((x - grid.Center.X) / CELL + grid.Columns / 2, 0, grid.Columns)
	local row = math.clamp((z - grid.Center.Z) / CELL + grid.Rows / 2, 0, grid.Rows)
	local c, r = math.min(column // 1, grid.Columns - 1), math.min(row // 1, grid.Rows - 1)
	local aside, back = column - c, row - r
	local at, smooth = r * known.Wide + c + 1, known.Smooth
	local front = smooth[at] + (smooth[at + 1] - smooth[at]) * aside
	local behind = smooth[at + known.Wide] + (smooth[at + known.Wide + 1] - smooth[at + known.Wide]) * aside
	local over = front + (behind - front) * back - rules.HillFrom
	if over <= 0 then
		return 0
	end
	local soft = rules.HillSoft
	return if over < soft then over * over / (2 * soft) else over - soft / 2
end

-- Where a ray that runs nearly level, or up, meets a mountain: Grid.Meets looks down only. How far along, or nil.
local function meetsSlope(id: GridId, from: Vector3, along: Vector3): number?
	local grid = GridConfig.Grids[id]
	local high = grid.Center.Y + CityMath.Tallest(id)
	-- Where it is over the grid and under the peak
	local enter, leave = 0, math.huge
	local function between(at: number, way: number, low: number, most: number)
		if math.abs(way) < 1e-9 then
			if at < low or at > most then
				leave = -1
			end
			return
		end
		local a, b = (low - at) / way, (most - at) / way
		enter, leave = math.max(enter, math.min(a, b)), math.min(leave, math.max(a, b))
	end
	local wide, deep = grid.Columns * CELL / 2, grid.Rows * CELL / 2
	between(from.X, along.X, grid.Center.X - wide, grid.Center.X + wide)
	between(from.Z, along.Z, grid.Center.Z - deep, grid.Center.Z + deep)
	between(from.Y, along.Y, grid.Center.Y, high)
	if leave <= enter then
		return nil
	end
	local function over(far: number): number
		local at = from + along * far
		local column = (at.X - grid.Center.X) / CELL + grid.Columns / 2 + 0.5
		local row = (at.Z - grid.Center.Z) / CELL + grid.Rows / 2 + 0.5
		return at.Y - grid.Center.Y - Grid.Rise(id, column, row)
	end
	local count = math.clamp(math.ceil((leave - enter) * along.Magnitude / (CELL / 4)), 1, 400)
	local before = enter
	for index = 1, count do
		local far = enter + (leave - enter) * index / count
		if over(far) <= 0 then
			for _ = 1, 12 do
				local middle = (before + far) / 2
				if over(middle) <= 0 then
					far = middle
				else
					before = middle
				end
			end
			return far
		end
		before = far
	end
	return nil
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
	elseif isDeep(id) then
		if along.Y > -1e-3 then
			return nil
		end
		-- A flat floor around the middle of its own ground
		local far = -from.Y / along.Y
		local at = from + along * far
		return if far > 0 then Vector2.new(at.X / CELL + grid.Columns / 2, at.Z / CELL + grid.Rows / 2) else nil
	end
	local shelf = grid.Shelf
	if shelf == nil and along.Y > -0.25 * along.Magnitude and CityMath.Tallest(id) > CityUiConfig.Orbit.HillMost then
		local far = meetsSlope(id, from, along)
		if far then
			local at = from + along * far
			return Vector2.new((at.X - center.X) / CELL + grid.Columns / 2, (at.Z - center.Z) / CELL + grid.Rows / 2)
		end
	end
	if along.Y > -1e-3 then
		return nil
	end
	local steps = if shelf then math.ceil(grid.Rows / shelf.Rows) else 1
	local front = center.Z - grid.Rows * CELL / 2
	local beside: Vector2? = nil
	for step = 0, steps - 1 do
		local far = Grid.Meets(id, from, along, step) -- on a hill sooner than on level ground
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
	for _, cell in Grid.Doors(id, kind, plot, turn) do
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
