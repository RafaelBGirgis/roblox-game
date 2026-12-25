--!strict
-- Streets and building ground of a town on a mountain (GridConfig.Mountains), found rather than written down: streets run
-- round it along the outlines of its tiers, and lots are laid beside them one by one, always the one that lies best: along
-- the slope, so that the ground under it hardly rises, its front at the street, close to what is there already. Pure and without dice: the same every time.
-- Config/KingdomPlans tells what to lay out, once when it loads.
local Grid = require(script.Parent.Parent.Grid)
local GridConfig = require(script.Parent.Parent.Config.GridConfig)

type GridId = GridConfig.GridId
export type Tool = "Dig" | "Road" | "Water" | "Wall" | "Clear"
export type Stroke = {
	Tool: Tool,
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
-- Up to Count lots of one size, as many as there is good ground for
export type Wish = { W: number, D: number, Count: number, Water: boolean? }
export type Outline = { Strokes: { Stroke }, Lots: { Lot }?, Wishes: { Wish } } -- Lots: what stands there for certain
-- What makes ground good. Heights count in cells: as much rise under a lot as a cell is wide costs Slope, as much between
-- its floor, which is as high as its highest cell, and the street before its front costs Door. Touch is for sides
-- that lie wholly at streets, other lots or the rim, so that no scraps are left over, Front for a front wholly at a street.
-- No lot has ground under it that rises by more than Most. Apart: cells between two small lots.
export type Taste = { Slope: number, Door: number, Touch: number, Front: number, Most: number, Apart: number }

type Place = { Column: number, Row: number, Turn: number, Score: number }

local LotFinder = {}

local NEAR = 6 -- a lot changes how good ground is up to here: two middles of the biggest, side by side, and a cell

-- A street, wall or moat round a mountain: the cells of a tier that touch a higher one ("In") or lower ground ("Out"),
-- corners included, so that it is closed and one can walk along it. Written as strokes of one row each.
function LotFinder.Ring(id: GridId, tool: Tool, tier: number, side: "In" | "Out"): { Stroke }
	local config, start = GridConfig.Grids[id], Grid.Start(id)
	local function height(column: number, row: number): number
		if not Grid.Within(id, column, row) then
			return -1
		end
		local cell = Grid.Cell(id, column, row)
		return if string.sub(start, cell, cell) == "x" then -1 else Grid.Tier(id, cell)
	end
	local strokes: { Stroke } = {}
	for row = 1, config.Rows do
		local last: Stroke? = nil
		for column = 1, config.Columns do
			local touches = false
			if height(column, row) == tier then
				for x = -1, 1 do
					for z = -1, 1 do
						local other = height(column + x, row + z)
						touches = touches or (if side == "In" then other > tier else other < tier)
					end
				end
			end
			if not touches then
				last = nil
			elseif last then
				last.Right = column
			else
				local fresh: Stroke = { Tool = tool, Left = column, Bottom = row, Right = column, Top = row }
				table.insert(strokes, fresh)
				last = fresh
			end
		end
	end
	return strokes
end

-- The wall right behind a moat that Ring has made round a tier: every cell inside it that touches the water, corners
-- included, so that the wall has no gap either. Strokes of one cell each.
function LotFinder.Behind(id: GridId, tool: Tool, tier: number, moat: { Stroke }): { Stroke }
	local wet: { [number]: boolean } = {}
	for _, stroke in moat do
		for column = stroke.Left, stroke.Right do
			wet[Grid.Cell(id, column, stroke.Bottom)] = true
		end
	end
	local strokes: { Stroke } = {}
	for cell = 1, Grid.Count(id) do
		if wet[cell] or Grid.Tier(id, cell) < tier then
			continue
		end
		local column, row = Grid.At(id, cell)
		local touches = false
		for x = -1, 1 do
			for z = -1, 1 do
				touches = touches
					or (Grid.Within(id, column + x, row + z) and wet[Grid.Cell(id, column + x, row + z)] == true)
			end
		end
		if touches then
			table.insert(strokes, { Tool = tool, Left = column, Bottom = row, Right = column, Top = row })
		end
	end
	return strokes
end

-- The lots of every stage of a deck. They keep off the streets of later stages, but need one of their own or an earlier one.
function LotFinder.Stages(id: GridId, outlines: { Outline }, taste: Taste): { Stage }
	local config, start = GridConfig.Grids[id], Grid.Start(id)
	local columns, rows = config.Columns, config.Rows
	local ground: { string } = string.split(start, "")
	local since: { number } = table.create(#start, 0) -- the stage that paints it
	local heights: { number } = table.create(#start, 0)
	for cell = 1, #start do
		local column, row = Grid.At(id, cell)
		heights[cell] = Grid.Rise(id, column, row) / GridConfig.Cell
		if Grid.IsWay(id, cell) then
			ground[cell] = "r"
		end
	end
	for stage, outline in outlines do
		for _, stroke in outline.Strokes do
			local leaves = Grid.Leaves(stroke.Tool :: any)
			for row = stroke.Bottom, stroke.Top do
				for column = stroke.Left, stroke.Right do
					local cell = Grid.Cell(id, column, row)
					if ground[cell] ~= "x" and not Grid.IsWay(id, cell) then
						ground[cell], since[cell] = leaves, stage
					end
				end
			end
		end
	end

	local stages: { Stage } = {}
	local taken: { [number]: boolean } = {}
	local function take(lot: Lot)
		local wide, deep = (lot.W - 1) // 2, (lot.D - 1) // 2
		if lot.Turn % 2 == 1 then
			wide, deep = deep, wide
		end
		for row = lot.Row - deep, lot.Row + deep do
			for column = lot.Column - wide, lot.Column + wide do
				taken[(row - 1) * columns + column] = true
			end
		end
	end
	for _, outline in outlines do
		for _, lot in outline.Lots or {} do
			take(lot)
		end
	end

	-- How good this ground is; nil when nothing can stand there
	local function rate(wish: Wish, stage: number, column: number, row: number, turn: number): number?
		local wide, deep = (wish.W - 1) // 2, (wish.D - 1) // 2
		if turn % 2 == 1 then
			wide, deep = deep, wide
		end
		local left, right, bottom, top = column - wide, column + wide, row - deep, row + deep
		if left < 1 or right > columns or bottom < 1 or top > rows then
			return nil
		end
		local low: number = math.huge
		local high: number = 0
		for z = bottom, top do
			for x = left, right do
				local cell = (z - 1) * columns + x
				if ground[cell] ~= "." or taken[cell] then
					return nil
				end
				local height = heights[cell]
				low = math.min(low, height)
				high = math.max(high, height)
			end
		end
		if high - low > taste.Most then
			return nil
		end
		local touches, front, wet, door = 0, 0, false, 0
		local function look(x: number, z: number, before: boolean)
			if x < 1 or x > columns or z < 1 or z > rows then
				touches += 1
				return
			end
			local cell = (z - 1) * columns + x
			touches += if taken[cell] or ground[cell] ~= "." then 1 else 0
			wet = wet or ground[cell] == "w"
			if before and ground[cell] == "r" and since[cell] <= stage then
				front += 1
				door = math.max(door, math.abs(heights[cell] - high))
			end
		end
		for x = left, right do
			look(x, bottom - 1, turn == 0)
			look(x, top + 1, turn == 2)
		end
		for z = bottom, top do
			look(left - 1, z, turn == 1)
			look(right + 1, z, turn == 3)
		end
		if front * 2 <= wish.W or (wish.Water and not wet) then
			return nil
		end
		return taste.Touch * touches / (2 * (wish.W + wish.D))
			+ taste.Front * front / wish.W
			- taste.Slope * (high - low)
			- taste.Door * door
	end

	for stage, outline in outlines do
		local lots: { Lot } = table.clone(outline.Lots or {})
		for _, wish in outline.Wishes do
			local small = wish.W == 1
			local places: { Place } = {}
			for row = 1, rows do
				for column = 1, columns do
					if ground[(row - 1) * columns + column] == "." then
						for turn = 0, 3 do
							local score = rate(wish, stage, column, row, turn)
							if score then
								table.insert(places, { Column = column, Row = row, Turn = turn, Score = score })
							end
						end
					end
				end
			end
			for _ = 1, wish.Count do
				local best: Place? = nil
				for _, place in places do
					if best == nil or place.Score > best.Score + 1e-9 then
						best = place
					end
				end
				if best == nil then
					break
				end
				local lot: Lot = {
					Column = best.Column,
					Row = best.Row,
					W = wish.W,
					D = wish.D,
					Turn = if small then 0 else best.Turn,
					Water = wish.Water,
				}
				table.insert(lots, lot)
				take(lot)
				local still: { Place } = {}
				for _, place in places do
					local far = math.max(math.abs(place.Column - lot.Column), math.abs(place.Row - lot.Row))
					if far <= NEAR then
						local score = rate(wish, stage, place.Column, place.Row, place.Turn)
						if score == nil or (small and far <= taste.Apart) then
							continue
						end
						place.Score = score
					end
					table.insert(still, place)
				end
				places = still
			end
		end
		stages[stage] = { Strokes = outline.Strokes, Lots = lots }
	end
	return stages
end

return table.freeze(LotFinder)
