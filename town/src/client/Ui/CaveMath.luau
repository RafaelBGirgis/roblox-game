--!strict
-- Pure helpers for digging and building in a cave, on top of Shared/Cave: strokes without gaps, and where a thing goes
-- when a thumb points roughly at a place. No Roblox services.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildingConfig = require(Shared.Config.BuildingConfig)
local Cave = require(Shared.Cave)
local Types = require(Shared.Types)

type Building = Types.Building
type DistrictId = Types.DistrictId
type Shape = Cave.Shape

-- Where a thing would go. Not fitting, it says why, and which rock to dig away to make it fit, if that helps.
export type Spot = { Plot: number, Fits: boolean, Reason: string?, Dig: { number }? }

local CaveMath = {}

local FAR = 60 -- cells outside the grid that a stroke may swing out to

-- The cell under a point measured in cells from the outer corner of cell 1, or nil beside the grid.
function CaveMath.CellAt(shape: Shape, point: Vector2): number?
	local column, row = math.floor(point.X) + 1, math.floor(point.Y) + 1
	return if Cave.Within(shape, column, row) then Cave.Cell(shape, column, row) else nil
end

-- Every cell a straight stroke passes, in order. Each shares a side with the one before, so a slanting tunnel has no
-- gaps that rock could be stuck in.
function CaveMath.Line(shape: Shape, from: Vector2, to: Vector2): { number }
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
		if Cave.Within(shape, column + 1, row + 1) then
			table.insert(cells, Cave.Cell(shape, column + 1, row + 1))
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

-- The rock to dig so that `kind` fits at a plot, in an order that works. Empty when it fits already, nil when digging
-- alone does not help.
function CaveMath.Plan(
	shape: Shape,
	dug: string,
	buildings: { Building },
	district: DistrictId,
	kind: string,
	plot: number
): { number }?
	local left, right, bottom, top = Cave.Footprint(shape, kind, plot)
	if left < 1 or bottom < 1 or right > shape.Columns or top > shape.Rows then
		return nil
	end
	local rock: { number } = {}
	for row = bottom, top do
		for column = left, right do
			if not Cave.IsOpen(shape, dug, column, row) then
				table.insert(rock, Cave.Cell(shape, column, row))
			end
		end
	end
	local plan = {}
	while #rock > 0 do
		local before = #rock
		for index = #rock, 1, -1 do
			if Cave.CanDig(shape, dug, buildings, district, rock[index]) then
				dug = Cave.Set(dug, rock[index], true)
				table.insert(plan, table.remove(rock, index) :: number)
			end
		end
		if #rock == before then
			return nil
		end
	end
	return if Cave.Fits(shape, dug, buildings, district, kind, plot) then plan else nil
end

-- What a thumb on `cell` means for the thing in hand: the thing covers that cell, or drops from it to the ground, or
-- rises to the ceiling. Where it fits comes first, then where the least rock is in the way.
function CaveMath.Snap(
	shape: Shape,
	dug: string,
	buildings: { Building },
	district: DistrictId,
	kind: string,
	cell: number
): Spot
	local config = BuildingConfig[kind]
	local fit = config.Fit or { W = 3, H = 3 }
	local away = if config.Hangs then 1 else -1 -- from the plot to the solid rock that carries it
	local column, row = Cave.At(shape, cell)
	local reach = (fit.W - 1) / 2
	local low, high = 1 + reach, shape.Columns - reach
	local rows: { { number } } = {} -- { row, how unlikely }
	for back = -1, fit.H do
		-- One cell off is still what a thumb may have meant
		local near = back < 0 or back == fit.H
		table.insert(rows, { row + away * back, if near then 2 else back * 0.3 })
	end
	local ground = row
	while Cave.IsOpen(shape, dug, column, ground) and Cave.IsOpen(shape, dug, column, ground + away) do
		ground += away
	end
	if math.abs(ground - row) >= fit.H then
		table.insert(rows, { ground, 1 })
	end

	local best: Spot?, bestCost = nil, math.huge
	local dig: Spot?, digCost = nil, math.huge
	for _, entry in rows do
		for aside = -reach - 1, reach + 1 do
			local c, r = math.clamp(column + aside, low, high), entry[1]
			local beside = math.abs(aside) > reach
			if Cave.Within(shape, c, r) then
				local plot = Cave.Cell(shape, c, r)
				local cost = entry[2] + math.abs(c - column) + (if beside then 1 else 0)
				local fits, reason = Cave.Fits(shape, dug, buildings, district, kind, plot)
				if fits and cost < bestCost then
					local found: Spot = { Plot = plot, Fits = true }
					best, bestCost = found, cost
				elseif not fits and best == nil and cost < 2 + reach and not beside then
					local plan = CaveMath.Plan(shape, dug, buildings, district, kind, plot)
					if plan and #plan > 0 and #plan + cost < digCost then
						local found: Spot = { Plot = plot, Fits = false, Reason = reason, Dig = plan }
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
	local r = if config.Hangs then math.max(row, fit.H) else math.min(row, shape.Rows - fit.H + 1)
	local plot = Cave.Cell(shape, math.clamp(column, low, high), r)
	local _, reason = Cave.Fits(shape, dug, buildings, district, kind, plot)
	local left, right, bottom, top = Cave.Footprint(shape, kind, plot)
	local reached = false
	for x = left, right do
		for y = bottom, top do
			reached = reached or Cave.IsOpen(shape, dug, x, y)
		end
	end
	if not reached then
		reason = "Dig a way there first."
	end
	return { Plot = plot, Fits = false, Reason = reason or "That doesn't fit there." }
end

-- Every plot where `kind` fits right now.
function CaveMath.Spots(
	shape: Shape,
	dug: string,
	buildings: { Building },
	district: DistrictId,
	kind: string
): { number }
	local spots = {}
	for plot = 1, shape.Columns * shape.Rows do
		if string.byte(dug, plot) == 49 and Cave.Fits(shape, dug, buildings, district, kind, plot) then
			table.insert(spots, plot)
		end
	end
	return spots
end

-- The rock that can be dug right now.
function CaveMath.Edge(shape: Shape, dug: string, buildings: { Building }, district: DistrictId): { number }
	local cells = {}
	for cell = 1, shape.Columns * shape.Rows do
		if string.byte(dug, cell) == 48 and Cave.CanDig(shape, dug, buildings, district, cell) then
			table.insert(cells, cell)
		end
	end
	return cells
end

-- A good place for a new room for `kind`: all of it still rock where there is such a place, level with the heart and
-- near it. The rock to dig for it, starting beside the cave, and its plot.
function CaveMath.Room(
	shape: Shape,
	dug: string,
	buildings: { Building },
	district: DistrictId,
	kind: string
): ({ number }?, number?)
	local best: { number }?, bestPlot: number?, bestCost = nil, nil, math.huge
	local fit = BuildingConfig[kind].Fit or { W = 3, H = 3 }
	local middle, level = (shape.Columns + 1) / 2, shape.Rows - 3
	for plot = 1, shape.Columns * shape.Rows do
		local plan = CaveMath.Plan(shape, dug, buildings, district, kind, plot)
		if plan and #plan > 0 then
			local column, row = Cave.At(shape, plot)
			-- Most of all a whole room. Low columns are on the right of the screen, where most thumbs are: they win a draw
			local cost = (fit.W * fit.H - #plan) * 10
				+ math.abs(column - middle)
				+ math.abs(row - level) * 2.5
				- (if column < middle then 0.1 else 0)
			if cost < bestCost then
				best, bestPlot, bestCost = plan, plot, cost
			end
		end
	end
	return best, bestPlot
end

return CaveMath
