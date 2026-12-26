--!strict
-- The mountains on the golem's shoulders and head (GridConfig.Mountains): one sculpted slope for each deck, with lanes,
-- streams and walls that follow it and knolls of meadow under the houses. DeckLand asks for each of them.
--
-- The shapes come from Blender's sister art/land/mountains.py as the set LandMountains. Until they are there, or if Roblox
-- refuses (View.Meshed is false), the ground is a few tilted slabs that follow the same slope (Grid.Rise), and the rest is
-- made of plain blocks. Body units around the grid's Center, as in DeckLand.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GridConfig = require(Shared.Config.GridConfig)
local Grid = require(Shared.Grid)
local LandMeshData = require(Shared.Config.LandMeshData)
local LandStyle = require(Shared.Config.LandStyle)
local Meshes = require(Shared.Meshes)

local Kit = require(script.Parent.Parent.Town.Kit)
local Hills = require(script.Parent.Hills)
local Land = require(script.Parent.Land)

type Field = Land.Field
type View = Land.View
type GridId = GridConfig.GridId
type Place = { C: number, R: number }
type Corner = { C: number, R: number, Must: boolean }

local Mountain = {}

local CELL = GridConfig.Cell
local LOOK = LandStyle.Mountain
local COLORS, WALL = LandStyle.Colors, LandStyle.Wall
local ON: Kit.Options = table.freeze({ Level = 1 }) :: any
local SHINE: Kit.Options = table.freeze({ Level = 1, Tag = "Water" }) :: any
local GROUND: Kit.Options = table.freeze({ Level = 1, Material = LOOK.Ground }) :: any
local WHITE = Color3.new(1, 1, 1)
local at = Kit.At
local TRIM = LOOK.Turn * math.tan(math.pi / 8) -- cells that a turn takes of the straight pieces beside it
local BULGE = LOOK.Turn * (1 / math.cos(math.pi / 8) - 1) -- from the corner to the middle of the turn

local OUT_X, OUT_Z = Land.OutX, Land.OutZ

function Mountain.Is(id: GridId): boolean
	return GridConfig.Mountains[id] ~= nil
end

function Mountain.Meshed(): boolean
	return Meshes.Find(LOOK.Set) ~= nil
end

function Mountain.Arrived(callback: () -> ())
	Meshes.When(LOOK.Set, function(_: Folder)
		callback()
	end)
end

-- The colour of the meadow at a height (share of the summit's)
local function green(share: number): Color3
	return if share < 0.5
		then LOOK.GreenFoot:Lerp(LOOK.Green, share * 2)
		else LOOK.Green:Lerp(LOOK.GreenTop, math.min(1, share * 2 - 1))
end

local function summit(id: GridId): number
	local tiers = GridConfig.Mountains[id].Tiers
	return tiers[#tiers].Up
end

local function spot(field: Field, column: number, row: number): Vector3
	return Vector3.new(
		(column - (field.Columns + 1) / 2) * CELL,
		field.Y,
		field.Z + (row - (field.Rows + 1) / 2) * CELL
	)
end

-- On the slope at a place, Y up out of it and Z the way of (dc, dr)
local function lean(field: Field, column: number, row: number, dc: number, dr: number): CFrame
	local rise = field.Rise
	local up = Vector3.new(
		(rise(column - 0.5, row) - rise(column + 0.5, row)) / CELL,
		1,
		(rise(column, row - 0.5) - rise(column, row + 0.5)) / CELL
	).Unit
	local right = up:Cross(Vector3.new(dc, 0, dr)).Unit
	return CFrame.fromMatrix(
		spot(field, column, row) + Vector3.new(0, rise(column, row), 0),
		right,
		up,
		right:Cross(up)
	)
end
Mountain.Lean = lean

-- The ground ---------------------------------------------------------------------------------------------------------

type Slab = { At: CFrame, Wide: number, Deep: number, Share: number }

-- The slope in as few tilted slabs as stay within `close` of it; none is anywhere over it. The same whatever is built.
local slabs: { [string]: { Slab } } = {}
local function slabsOf(field: Field, level: number): { Slab }
	local id = field.View.Id
	local close = LOOK.SlabClose[level]
	local key = `{id}{close}`
	local known = slabs[key]
	if known then
		return known
	end
	local most = summit(id)
	local list: { Slab } = {}
	local function cut(c1: number, r1: number, c2: number, r2: number)
		-- Only as large as the land in it
		local count, sum = 0, 0
		local a, b, c, d = c2 + 1, r2 + 1, c1 - 1, r1 - 1
		for row = r1, r2 do
			for column = c1, c2 do
				if field.Char(column, row) then
					a, b, c, d = math.min(a, column), math.min(b, row), math.max(c, column), math.max(d, row)
					count += 1
					sum += field.Rise(column, row)
				end
			end
		end
		if count == 0 then
			return
		end
		c1, r1, c2, r2 = a, b, c, d
		Land.Breathe(field.Memo, count // 4)
		local mc, mr, mean = (c1 + c2) / 2, (r1 + r2) / 2, sum / count
		local xx, zz, xh, zh = 0, 0, 0, 0
		for row = r1, r2 do
			for column = c1, c2 do
				local high = field.Rise(column, row)
				xx += (column - mc) ^ 2
				zz += (row - mr) ^ 2
				xh += (column - mc) * high
				zh += (row - mr) * high
			end
		end
		local sx, sz = xh / math.max(xx, 1), zh / math.max(zz, 1)
		local over, under = -math.huge, math.huge
		for row = r1, r2 do
			for column = c1, c2 do
				if field.Char(column, row) then
					local off = field.Rise(column, row) - mean - sx * (column - mc) - sz * (row - mr)
					over, under = math.max(over, off), math.min(under, off)
				end
			end
		end
		local wide, deep = c2 - c1 + 1, r2 - r1 + 1
		-- Tilted both ways a slab no longer lies along the cells: a long one would leave gaps to the next
		local askew = math.abs(sx * sz) / (CELL * CELL) * math.max(wide, deep) / 2 > LOOK.SlabAskew
		if (over - under > close or askew or count < wide * deep * 0.8) and wide * deep > 1 then
			if wide >= deep then
				local middle = (c1 + c2) // 2
				cut(c1, r1, middle, r2)
				cut(middle + 1, r1, c2, r2)
			else
				local middle = (r1 + r2) // 2
				cut(c1, r1, c2, middle)
				cut(c1, middle + 1, c2, r2)
			end
			return
		end
		local right = Vector3.new(CELL, sx, 0).Unit
		local up = Vector3.new(-sx, CELL, -sz).Unit
		table.insert(list, {
			At = CFrame.fromMatrix(spot(field, mc, mr) + Vector3.new(0, mean + under, 0), right, up, right:Cross(up)),
			Wide = (wide + LOOK.SlabMore) * math.sqrt(CELL * CELL + sx * sx),
			Deep = (deep + LOOK.SlabMore) * math.sqrt(CELL * CELL + sz * sz),
			Share = mean / most,
		})
	end
	cut(1, 1, field.Columns, field.Rows)
	slabs[key] = list
	return list
end

function Mountain.Ground(b: Kit.Sketch, field: Field)
	local view, memo = field.View, field.Memo
	if view.Meshed then
		if not Land.Again(b, memo, "land", "") then
			local data = LandMeshData[view.Id]
			b:Add(view.Id :: any, data.Size, CFrame.new(data.At), WHITE, GROUND)
		end
		return
	end
	local list = slabsOf(field, field.Level)
	if Land.Again(b, memo, "slabs", "") then
		return
	end
	for _, slab in list do
		b:Block(
			slab.Wide,
			LOOK.SlabThick,
			slab.Deep,
			slab.At * CFrame.new(0, -LOOK.SlabThick / 2, 0),
			green(slab.Share),
			ON
		)
	end
end

-- Lying on it --------------------------------------------------------------------------------------------------------

-- Along a line in cells, in as few straight pieces as stay close to the ground. From afar, where they are long, each lies
-- on the highest ground under it: nothing sinks in.
local function drape(field: Field, a: Place, z: Place, each: (frame: CFrame, long: number) -> ())
	local place = function(column: number, row: number): Vector3
		return spot(field, column, row)
	end
	local rise, half = field.Rise, (field.Columns + 1) / 2
	local middle = (field.Rows + 1) / 2 - field.Z / CELL
	Hills.Drape({ C1 = a.C, R1 = a.R, C2 = z.C, R2 = z.R }, place, rise, function(frame, long)
		if field.Level < 3 then
			local over = 0
			local looks = math.ceil(long / CELL * 2)
			for look = 0, looks do
				local at = frame.Position + frame.LookVector * ((look / math.max(looks, 1) - 0.5) * long)
				over = math.max(over, rise(at.X / CELL + half, at.Z / CELL + middle) + field.Y - at.Y)
			end
			frame += Vector3.new(0, over, 0)
		end
		each(frame, long)
	end, false, LOOK.Close[field.Level])
end

local function key(prefix: string, a: Place, z: Place): string
	return `{prefix}{a.C}.{a.R}.{z.C}.{z.R}`
end

-- A path as straight pieces and turns. `straight` gets both ends of a piece, `turn` a frame on the ground in the middle of a
-- turn: Z along it, turning towards +X. `past` are the cells that it goes on over an end, by the kind of end; without
-- `turn` the pieces meet at the corners, `wide` cells wide.
local function along(
	path: Hills.Path,
	past: (stop: Hills.Stop, place: Place, dc: number, dr: number) -> number,
	straight: (a: Place, z: Place) -> (),
	turn: ((place: Place, dc: number, dr: number) -> ())?,
	wide: number?
)
	local points = path.Points
	local count = #points
	if count == 1 then
		local only = points[1]
		local far = past("End", only, 0, 0)
		straight({ C = only.C, R = only.R - far }, { C = only.C, R = only.R + far })
		return
	end
	local mitre = -(wide or 0) / 2 * math.tan(math.pi / 8)
	local function way(index: number): (number, number, number)
		local a, z = points[index], points[index + 1]
		local dc, dr = z.C - a.C, z.R - a.R
		local long = math.sqrt(dc * dc + dr * dr)
		return dc / long, dr / long, long
	end
	for index = 1, count - 1 do
		local dc, dr, long = way(index)
		local a, z = points[index], points[index + 1]
		local cut = if turn then TRIM else mitre
		-- A ring without a turn does not exist; it begins at one
		local from = if index > 1 or path.Ring then cut else -past(path.From, a, -dc, -dr)
		local to = long - (if index < count - 1 or path.Ring then cut else -past(path.To, z, dc, dr))
		if to - from > 0.02 then
			straight({ C = a.C + dc * from, R = a.R + dr * from }, { C = a.C + dc * to, R = a.R + dr * to })
		end
		if turn and (index > 1 or path.Ring) then
			local bc, br = way(if index > 1 then index - 1 else count - 1)
			-- Towards the inside of the turn, and the way it goes in its middle
			local ic, ir = dc - bc, dr - br
			local inner = math.sqrt(ic * ic + ir * ir)
			ic, ir = ic / inner, ir / inner
			local mc, mr = bc + dc, br + dr
			local place = { C = a.C + ic * BULGE, R = a.R + ir * BULGE }
			-- With Y up and Z ahead, X is up x ahead: (mr, -mc) in columns and rows
			if ic * mr - ir * mc < 0 then
				mc, mr = -mc, -mr
			end
			turn(place, mc, mr)
		end
	end
end

-- Cells in squares of at least two by two, which are drawn as broad ground
local function squares(field: Field, has: Land.Has): { [number]: boolean }
	local columns = field.Columns
	local inside: { [number]: boolean } = {}
	for row = 1, field.Rows - 1 do
		for column = 1, columns - 1 do
			if has(column, row) and has(column + 1, row) and has(column, row + 1) and has(column + 1, row + 1) then
				local cell = (row - 1) * columns + column
				inside[cell], inside[cell + 1] = true, true
				inside[cell + columns], inside[cell + columns + 1] = true, true
			end
		end
	end
	Land.Breathe(field.Memo, 60)
	return inside
end

-- Broad ground: rows of cells laid on the slope, one piece where that is even. `from` and `to` are its corners in cells.
local function carpet(
	field: Field,
	c1: number,
	r1: number,
	c2: number,
	r2: number,
	each: (frame: CFrame, wide: number, deep: number) -> ()
)
	local rise = field.Rise
	local mc, mr = (c1 + c2) / 2, (r1 + r2) / 2
	local up = rise(mc, mr)
	local sx, sz =
		(rise(c2, mr) - rise(c1, mr)) / math.max(c2 - c1, 1e-6), (rise(mc, r2) - rise(mc, r1)) / math.max(r2 - r1, 1e-6)
	local close = LOOK.Close[field.Level]
	local even: boolean = true
	local most: number = 0 -- how far the ground looks out of the sheet at most: it lies on it
	local nc, nr = math.ceil(c2 - c1), math.ceil(r2 - r1)
	for i = 0, nc do
		for j = 0, nr do
			local c, r = c1 + (c2 - c1) * i / nc, r1 + (r2 - r1) * j / nr
			local over: number = rise(c, r) - up - sx * (c - mc) - sz * (r - mr)
			even = even and math.abs(over) < close
			most = math.max(most, over)
		end
	end
	if not even and (nc > 1 or nr > 1) then
		if c2 - c1 >= r2 - r1 then
			local middle = c1 + (c2 - c1) * (nc // 2) / nc
			carpet(field, c1, r1, middle, r2, each)
			carpet(field, middle, r1, c2, r2, each)
		else
			local middle = r1 + (r2 - r1) * (nr // 2) / nr
			carpet(field, c1, r1, c2, middle, each)
			carpet(field, c1, middle, c2, r2, each)
		end
		return
	end
	local right, normal = Vector3.new(CELL, sx, 0).Unit, Vector3.new(-sx, CELL, -sz).Unit
	each(
		CFrame.fromMatrix(spot(field, mc, mr) + Vector3.new(0, up + most, 0), right, normal, right:Cross(normal)),
		(c2 - c1) * math.sqrt(CELL * CELL + sx * sx),
		(r2 - r1) * math.sqrt(CELL * CELL + sz * sz)
	)
end

-- Broad ground of one colour over the cells of `inside`: a few even pieces, and half a cell at every corner that is cut
-- off (Land.Edge), so that its edge runs in slants and not in steps
local function sheet(
	b: Kit.Sketch,
	field: Field,
	inside: { [number]: boolean },
	cuts: { Land.Cut },
	keys: { string },
	top: number,
	thick: number,
	color: Color3,
	options: Kit.Options
)
	local columns = field.Columns
	local kinds: { [number]: number } = {}
	for cell in inside do
		kinds[cell] = 1
	end
	for _, cut in cuts do
		if cut.Size == 1 then
			kinds[(cut.R - 1) * columns + cut.C] = nil
		end
	end
	for _, rect in Land.Rects(columns, field.Rows, nil, kinds) do
		if Land.Again(b, field.Memo, `{keys[1]}{(rect.R1 - 1) * columns + rect.C1}`, `{rect.C2}.{rect.R2}`) then
			continue
		end
		carpet(field, rect.C1 - 0.5, rect.R1 - 0.5, rect.C2 + 0.5, rect.R2 + 0.5, function(frame, wide, deep)
			b:Block(wide + 0.002, thick, deep + 0.002, frame * at(0, top - thick / 2, 0), color, options)
		end)
	end
	for _, cut in cuts do
		if cut.Size < 1 or Land.Again(b, field.Memo, `{keys[2]}{(cut.R - 1) * columns + cut.C}`, `{cut.X}.{cut.Z}`) then
			continue
		end
		-- A wedge on its side, its square corner towards the rest: it is full at -Y and +Z
		local flat = lean(field, cut.C, cut.R, 0, 1)
		local right, back = flat.RightVector * -cut.X, flat.LookVector * cut.Z
		b:Wedge(
			thick,
			CELL,
			CELL,
			CFrame.fromMatrix(flat.Position + flat.UpVector * (top - thick / 2), -right:Cross(back), -right, back),
			color,
			options
		)
	end
end

-- A shape of the set, or a block in its place
local function lay(
	b: Kit.Sketch,
	field: Field,
	shape: string,
	frame: CFrame,
	size: Vector3,
	color: Color3,
	options: Kit.Options
)
	b:Add((if field.View.Meshed then shape else "Block") :: any, size, frame, color, options)
end

-- Lanes --------------------------------------------------------------------------------------------------------------

function Mountain.Lanes(b: Kit.Sketch, field: Field, road: Land.Has, top: Color3, edge: Color3)
	local level, memo = field.Level, field.Memo
	local lift, thick = LandStyle.RoadTop, LOOK.LaneThick
	local wide = LOOK.LaneWide * CELL
	local kerbs = level >= 4
	local inside = squares(field, road)
	if next(inside) then
		local _, cuts = Land.Edge(field.Columns, field.Rows, function(column, row)
			return column >= 1 and column <= field.Columns and inside[(row - 1) * field.Columns + column] == true
		end, function(column, row)
			return field.Char(column, row) ~= nil and not road(column, row)
		end, 1)
		Land.Breathe(memo, 160)
		sheet(b, field, inside, cuts, { "q", "qc" }, lift - 0.0005, thick, top, ON)
	end
	local paths = Hills.Paths(field.Columns, field.Rows, road, function(column, row)
		return inside[(row - 1) * field.Columns + column] == true
	end)
	Land.Breathe(memo, 150)
	local function past(stop: Hills.Stop): number
		return if stop == "Square" then 0.2 elseif stop == "Fork" then 0 else LOOK.LaneWide / 2
	end
	-- One layer of a lane, and a darker one under it that looks out at both sides
	local function strip(a: Place, z: Place)
		if Land.Again(b, memo, key("p", a, z), "") then
			return
		end
		drape(field, a, z, function(frame, long)
			local size = Vector3.new(wide, thick, long + LOOK.LaneMore)
			lay(b, field, "Lane", frame * at(0, lift - thick / 2, 0), size, top, ON)
			if kerbs then
				lay(
					b,
					field,
					"Lane",
					frame * at(0, lift - LOOK.KerbUnder - thick / 2, 0),
					size + Vector3.new(LOOK.Kerb * CELL, 0, 0),
					edge,
					ON
				)
			end
		end)
	end
	for _, rough in paths do
		local path = Hills.Smooth(rough, LOOK.LaneRound, LOOK.LaneSmooth)
		local points = path.Points
		local count = #points
		if count == 1 then
			local only = points[1]
			strip({ C = only.C, R = only.R - 0.4 }, { C = only.C, R = only.R + 0.4 })
			continue
		end
		for index = 1, count - 1 do
			local a, z = points[index], points[index + 1]
			local dc, dr = z.C - a.C, z.R - a.R
			local long = math.sqrt(dc * dc + dr * dr)
			local from = if index == 1 and not path.Ring then past(path.From) / long else 0
			local to = if index == count - 1 and not path.Ring then past(path.To) / long else 0
			strip({ C = a.C - dc * from, R = a.R - dr * from }, { C = z.C + dc * to, R = z.R + dr * to })
			-- A round piece where it turns
			if level >= 1 and (index > 1 or path.Ring) and not Land.Again(b, memo, `pb{a.C}.{a.R}`, "") then
				local frame = lean(field, a.C, a.R, 0, 1)
				b:Drum(wide, thick, frame * at(0, lift - 0.0004 - thick / 2, 0), top, ON)
				if kerbs then
					local under = lift - LOOK.KerbUnder - thick / 2
					b:Drum(wide + LOOK.Kerb * CELL, thick, frame * at(0, under, 0), edge, ON)
				end
			end
		end
	end
end

-- Water --------------------------------------------------------------------------------------------------------------

-- The shelves on the back lie one under the other, the upper ones further out. All their water comes down in one plane,
-- clear of every shelf, so that each fall runs into the next one and the last to the ground. In units of the body part.
type Shelf = { Out: number, Top: number, First: number, Last: number, Line: number, Rim: { number }, Next: GridId? }
local shelves: { [GridId]: Shelf } = {}
local plane = -math.huge
do
	local before: GridId? = nil
	for _, id in Grid.Ids do
		local grid = GridConfig.Grids[id]
		local stream = grid.Fall
		if stream == nil or grid.Pack == nil then
			continue
		end
		local data = LandMeshData[id]
		local turf = math.max(data.Size.X - grid.Columns * CELL, data.Size.Z - grid.Rows * CELL) / 2
		local out, line = -math.huge, grid.Rows
		local rim: { number } = {}
		for column = stream[1], stream[2] do
			for row = grid.Rows, 1, -1 do
				local cell = Grid.Cell(id, column, row)
				if string.sub(Grid.Start(id), cell, cell) ~= "x" then
					local place = Grid.Place(id, cell)
					out, line = math.max(out, place.Z + CELL / 2), math.min(line, row)
					table.insert(rim, cell)
					break
				end
			end
		end
		local top = grid.Center.Y + Grid.Rise(id, (stream[1] + stream[2]) / 2, line)
		shelves[id] = { Out = out, Top = top, First = stream[1], Last = stream[2], Line = line, Rim = rim, Next = nil }
		plane = math.max(plane, out + turf + LOOK.FallOut)
		if before then
			shelves[before].Next = id
		end
		before = id
	end
end

-- Whether the stream of a shelf still runs over its rim: a player may have filled it in
local function spillsOver(id: GridId, cells: string): boolean
	local shelf = shelves[id]
	for _, cell in if shelf then shelf.Rim else {} do
		if string.sub(cells, cell, cell) ~= "w" then
			return false
		end
	end
	return shelf ~= nil
end
Mountain.SpillsOver = spillsOver

-- The shelf that the water of this one falls onto, if it is there
function Mountain.NextShelf(id: GridId): GridId?
	local shelf = shelves[id]
	return if shelf then shelf.Next else nil
end

-- How far water runs out over the rim before it falls free, and how far it falls
local function fall(b: Kit.Sketch, field: Field, side: number, line: number, first: number, last: number, wide: number)
	local ox, oz = OUT_X[side], OUT_Z[side]
	local alongX = side % 2 == 1
	local middle = (first + last) / 2
	local c, r = if alongX then middle else line, if alongX then line else middle
	if Land.Again(b, field.Memo, `f{side}.{line}.{first}`, `{last}`) then
		return
	end
	local grid = GridConfig.Grids[field.View.Id]
	local data = LandMeshData[field.View.Id]
	local turf = (math.max(data.Size.X - grid.Columns * CELL, data.Size.Z - grid.Rows * CELL) / 2)
	local reach = (if field.View.Meshed then turf else 0.06) + LOOK.FallOut
	local shelf = if oz > 0 then shelves[field.View.Id] else nil
	local high = field.Rise(c, r)
	local out = CFrame.new(spot(field, c + ox / 2, r + oz / 2)) * CFrame.Angles(0, math.atan2(ox, oz), 0)
	if shelf then
		reach = plane - grid.Center.Z - out.Position.Z
	end
	-- Over the turf in an arc, then straight down
	local thick = LOOK.WaterThick
	local arc = {
		{ 0, high + LOOK.WaterTop },
		{ reach * 0.55, high - 0.012 },
		{ reach * 0.9, high - 0.06 },
		{ reach, high - 0.13 },
	}
	for index = 2, #arc do
		local a, z = arc[index - 1], arc[index]
		local dx, dy = z[1] - a[1], z[2] - a[2]
		b:Block(
			wide,
			thick,
			math.sqrt(dx * dx + dy * dy) + 0.012,
			out
				* at(0, (a[2] + z[2]) / 2, (a[1] + z[1]) / 2, math.deg(math.atan2(-dy, dx)), 0, 0)
				* at(0, -thick / 2, 0),
			COLORS.Water,
			SHINE
		)
	end
	local top = arc[#arc][2]
	local down = if grid.Pack then LOOK.FallShelf else LOOK.FallDown
	local ground = false
	if shelf then
		local lower = if field.View.Lower
				and shelf.Next
				and first >= shelf.First
				and last <= shelf.Last
			then shelves[shelf.Next]
			else nil
		ground = lower == nil
		-- Into the arc of the next fall, or a little way into the ground under a standing golem
		down = grid.Center.Y + top - (if lower then lower.Top + arc[#arc][2] - high else -LOOK.FallGround)
	end
	b:Block(wide, down, 0.024, out * at(0, top - down / 2, reach - 0.006), COLORS.Water, SHINE)
	if field.Level < 2 or ground then
		return
	end
	b:Blob(wide * 1.3, 0.07, 0.1, out * at(0, top - down, reach), COLORS.Foam, ON)
	if field.Level < 3 then
		return
	end
	for i = -1, 1, 2 do
		local long = down * Land.Between(line * 3 + first + i, 0.55, 0.85)
		b:Block(0.014, long, 0.026, out * at(i * wide * 0.27, top - long / 2, reach - 0.005), COLORS.Shallow, ON)
	end
end

function Mountain.Water(b: Kit.Sketch, field: Field)
	local level, memo, columns, rows = field.Level, field.Memo, field.Columns, field.Rows
	local meshed = field.View.Meshed
	local wet = field.Water
	local inside = squares(field, wet)
	-- Where three streams meet the banks of one would lie across the others: broad water too
	for row = 1, rows do
		for column = 1, columns do
			if wet(column, row) and not inside[(row - 1) * columns + column] then
				local count = 0
				for side = 1, 4 do
					count += if wet(column + OUT_X[side], row + OUT_Z[side]) then 1 else 0
				end
				if count > 2 then
					inside[(row - 1) * columns + column] = true
				end
			end
		end
	end
	local function broad(column: number, row: number): boolean
		return column >= 1 and column <= columns and inside[(row - 1) * columns + column] == true
	end
	-- Where a stream reaches the rim it falls. Never over the golem's eyes, nor where a moat runs along the rim
	local spills: { [number]: boolean } = {} -- by cell * 4 + side
	for side = 1, 4 do
		if field.Walled[side] or (level < 1 and GridConfig.Grids[field.View.Id].Pack == nil) then
			continue
		end
		local alongX = side % 2 == 1
		-- The stream of a shelf goes over its uneven rim as one fall
		local main = if side == 3 and spillsOver(field.View.Id, field.View.Cells) then shelves[field.View.Id] else nil
		if main then
			local wide = (main.Last - main.First + 0.9) * CELL
			fall(b, field, side, main.Line, main.First, main.Last, wide)
		end
		for line = 1, if alongX then rows else columns do
			local first: number? = nil
			for i = 1, (if alongX then columns else rows) + 1 do
				local c, r = if alongX then i else line, if alongX then line else i
				local ox, oz = OUT_X[side], OUT_Z[side]
				local place = spot(field, c, r)
				if
					wet(c, r)
					and not (main and c >= main.First and c <= main.Last)
					and field.Char(c + ox, r + oz) == nil
					and wet(c - ox, r - oz)
					and not (field.Round and place.Z < 0.2 and math.abs(place.X) < 0.66)
				then
					first = first or i
				elseif first then
					local before = if alongX then wet(first - 1, line) else wet(line, first - 1)
					if i - first <= 6 and not wet(c, r) and not before then
						local narrow = i - first == 1
							and not broad(if alongX then first else line, if alongX then line else first)
						local wide = (i - first - 1 + (if narrow then LOOK.StreamWide else 0.9)) * CELL
						fall(b, field, side, line, first, i - 1, wide)
						for k = first, i - 1 do
							local cc, rr = if alongX then k else line, if alongX then line else k
							spills[((rr - 1) * columns + cc) * 4 + side] = true
						end
					end
					first = nil
				end
			end
		end
	end
	Land.Breathe(memo, 100)

	-- Streams, and the moat
	local stream, bend = LandMeshData.Stream.Size, LandMeshData.StreamBend
	local tall = LOOK.StreamHigh
	local middle = LOOK.StreamOver - tall / 2
	local paths = Hills.Paths(columns, rows, wet, broad)
	Land.Breathe(memo, 150)
	local function past(stop: Hills.Stop, place: Place, dc: number, dr: number): number
		if stop == "Square" then
			return 0.12
		end
		local cell = (place.R - 1) * columns + place.C
		for side = 1, 4 do
			if dc == OUT_X[side] and dr == OUT_Z[side] and spills[cell * 4 + side] then
				return 0.56
			end
		end
		return 0.35
	end
	for _, path in paths do
		if level < 1 and #path.Points < 4 then
			local a, z = path.Points[1], path.Points[#path.Points]
			if math.abs(a.C - z.C) + math.abs(a.R - z.R) < LOOK.AfarCells then
				continue
			end
		end
		along(
			path,
			past,
			function(a, z)
				if Land.Again(b, memo, key("w", a, z), "") then
					return
				end
				drape(field, a, z, function(frame, long)
					if meshed and level >= 1 then
						b:Add(
							"Stream",
							Vector3.new(stream.X * CELL, tall, long + LOOK.StreamMore),
							frame * at(0, middle, 0),
							WHITE,
							SHINE
						)
					else
						local wide = LOOK.StreamWide * CELL
						local thick = LOOK.WaterThick
						b:Block(
							wide,
							thick,
							long + 0.004,
							frame * at(0, LOOK.WaterTop - thick / 2, 0),
							COLORS.Water,
							SHINE
						)
						if level >= 2 then
							b:Block(
								wide * 1.5,
								thick,
								long + 0.004,
								frame * at(0, LOOK.WaterTop - 0.002 - thick / 2, 0),
								COLORS.Sand,
								ON
							)
						end
					end
					if level >= 3 and math.abs(frame.LookVector.Y) > LOOK.FoamFrom and long > CELL then
						local seed = a.C * 7 + a.R * 13 + long * 100
						-- It breaks into a few pale streaks
						for index = -1, 1, 2 do
							local side = index * Land.Between(seed + index, 0.05, 0.2) * CELL
							local down = Land.Between(seed + index * 3, -0.2, 0.2) * long
							b:Blob(
								0.007,
								0.007,
								long * Land.Between(seed + index * 5, 0.25, 0.5),
								frame * at(side, LOOK.WaterTop - 0.0005, down),
								COLORS.Shallow:Lerp(COLORS.Foam, 0.6),
								ON
							)
						end
					end
				end)
			end,
			if meshed and level >= 1
				then function(place, dc, dr)
					if Land.Again(b, memo, key("wb", place, { C = dc, R = dr }), "") then
						return
					end
					b:Add(
						"StreamBend",
						Vector3.new(bend.Size.X * CELL, tall, bend.Size.Z * CELL + LOOK.StreamMore),
						lean(field, place.C, place.R, dc, dr) * CFrame.new(bend.At.X * CELL, middle, 0),
						WHITE,
						SHINE
					)
				end
				else nil,
			LOOK.StreamWide
		)
	end
	if next(inside) == nil then
		return
	end

	-- Broad water: as many cells as lie even in one sheet, cut off at the corners, with a bank all round
	local edges, cuts = Land.Edge(columns, rows, broad, function(column, row)
		return not wet(column, row) and field.Char(column, row) ~= nil
	end, if level < 1 then 0 else 1)
	Land.Breathe(memo, 160)
	sheet(b, field, inside, cuts, { "W", "T" }, LOOK.WaterTop, LOOK.WaterThick, COLORS.Water, SHINE)
	if level < 2 then
		return
	end
	local shape = LandMeshData.Bank
	local function shore(a: Place, z: Place, ox: number, oz: number)
		drape(field, a, z, function(frame, long)
			-- Turned so that X points to the water
			if frame.RightVector.X * ox + frame.RightVector.Z * oz > 0 then
				frame *= CFrame.Angles(0, math.pi, 0)
			end
			if meshed then
				b:Add(
					"Bank",
					Vector3.new(shape.Size.X * CELL, tall, long + 0.01),
					frame * CFrame.new(shape.At.X * CELL, middle, 0),
					WHITE,
					ON
				)
			else
				b:Block(0.02, 0.03, long + 0.012, frame * at(-0.004, LOOK.WaterTop + 0.003 - 0.015, 0), COLORS.Sand, ON)
			end
		end)
	end
	for _, one in edges do
		local alongX = one.Side % 2 == 1
		local ox, oz = OUT_X[one.Side], OUT_Z[one.Side]
		local a, z = one.A - 0.5 + math.max(one.TrimA, 0), one.B + 0.5 - math.max(one.TrimB, 0)
		if z - a < 0.05 or Land.Again(b, memo, `b{one.Side}.{one.Line}.{one.A}`, `{a}.{z}`) then
			continue
		end
		shore(
			{ C = if alongX then a else one.Line + ox / 2, R = if alongX then one.Line + oz / 2 else a },
			{ C = if alongX then z else one.Line + ox / 2, R = if alongX then one.Line + oz / 2 else z },
			ox,
			oz
		)
	end
	for _, cut in cuts do
		if cut.Size < 0.05 or Land.Again(b, memo, `c{(cut.R - 1) * columns + cut.C}.{cut.X}.{cut.Z}`, `{cut.Size}`) then
			continue
		end
		local c, r = cut.C + cut.X / 2, cut.R + cut.Z / 2
		shore({ C = c - cut.X * cut.Size, R = r }, { C = c, R = r - cut.Z * cut.Size }, cut.X, cut.Z)
	end
end

-- Walls --------------------------------------------------------------------------------------------------------------

-- `wall` says where one stands, `joins` where something stands that it runs up to, `gate` where a gatehouse with towers of its own is
function Mountain.Walls(b: Kit.Sketch, field: Field, wall: Land.Has, joins: Land.Has, gate: Land.Has)
	local level, memo, columns = field.Level, field.Memo, field.Columns
	local high, wide = WALL.Height * CELL, WALL.Width * CELL
	local inside = squares(field, wall)
	local function thick(column: number, row: number): boolean
		return inside[(row - 1) * columns + column] == true
	end
	for cell in inside do
		-- A wall two cells thick is one block to the cell
		local column, row = (cell - 1) % columns + 1, (cell - 1) // columns + 1
		if not Land.Again(b, memo, `mq{cell}`, "") then
			local place = spot(field, column, row) + Vector3.new(0, field.Rise(column, row) + high / 2 - 0.03, 0)
			b:Block(CELL, high + 0.06, CELL, CFrame.new(place), COLORS.WallTop, ON)
		end
	end
	local paths = Hills.Paths(columns, field.Rows, wall, thick)
	Land.Breathe(memo, 100)
	local corners: { Corner } = {}
	for _, path in paths do
		local function past(stop: Hills.Stop, place: Place, dc: number, dr: number): number
			if stop == "End" and #path.Points > 1 and joins(place.C + dc, place.R + dr) then
				return 0.5
			end
			return if stop == "End" then 0.3 else 0
		end
		for index, place in path.Points do
			local last = index == 1 or index == #path.Points
			local stop = if index == 1 then path.From else path.To
			if path.Ring and index == #path.Points then
				continue
			elseif last and not path.Ring then
				local other = path.Points[if index == 1 then math.min(2, #path.Points) else index - 1]
				local dc, dr = math.sign(place.C - other.C), math.sign(place.R - other.R)
				local free = stop == "End" and not (#path.Points > 1 and joins(place.C + dc, place.R + dr))
				if free or stop == "Fork" then
					-- Where a wall goes round a bend two cells thick, every bend is a fork
					table.insert(corners, { C = place.C, R = place.R, Must = free })
				end
			else
				table.insert(corners, { C = place.C, R = place.R, Must = false })
			end
		end
		if level < 1 and #path.Points < 3 then
			local a, z = path.Points[1], path.Points[#path.Points]
			if math.abs(a.C - z.C) + math.abs(a.R - z.R) < LOOK.AfarCells then
				continue
			end
		end
		along(path, past, function(a, z)
			if Land.Again(b, memo, key("m", a, z), "") then
				return
			end
			drape(field, a, z, function(frame, long)
				-- Standing straight: it climbs with the slope but does not lean with it
				local ahead = -frame.LookVector
				local right = Vector3.yAxis:Cross(ahead).Unit
				local piece = CFrame.fromMatrix(frame.Position, right, ahead:Cross(right), ahead)
				local foot = 0.05 -- goes down into the ground on the lower side
				b:Block(wide, high + foot, long + 0.006, piece * at(0, (high - foot) / 2, 0), COLORS.Wall, ON)
				if level < 2 then
					return
				end
				if level >= 3 then
					b:Block(wide * 1.3, 0.018, long + 0.004, piece * at(0, high - 0.004, 0), COLORS.WallTop, ON)
				end
				local step = CELL * (if level >= 4 then 1.7 elseif level == 3 then 2.6 else 4)
				local count = math.max(1, math.floor(long / step + 0.5))
				for i = 1, count do
					b:Block(
						wide * 1.32,
						0.03,
						math.min(step, long) * 0.55,
						piece * at(0, high + 0.016, ((i - 0.5) / count - 0.5) * long),
						COLORS.WallTop,
						ON
					)
				end
			end)
		end, nil, WALL.Width)
	end
	if level < 1 then
		return
	end
	-- Towers: where it ends, and now and then where it forks or turns
	table.sort(corners, function(a: Corner, z: Corner): boolean
		if a.Must ~= z.Must then
			return a.Must
		elseif a.R ~= z.R then
			return a.R < z.R
		end
		return a.C < z.C
	end)
	local built: { Place } = {}
	for _, corner in corners do
		local c, r = corner.C, corner.R
		local near = false
		for _, other in built do
			local far = (other.C - c) ^ 2 + (other.R - r) ^ 2
			near = near or far < (if corner.Must then 2 else LOOK.TowerEvery) ^ 2
		end
		-- A gatehouse has towers of its own
		for dc = -2, 2 do
			for dr = -2, 2 do
				near = near or gate(math.round(c) + dc, math.round(r) + dr)
			end
		end
		if near then
			continue
		end
		table.insert(built, corner)
		if Land.Again(b, memo, `t{c}.{r}`, "") then
			continue
		end
		local foot = spot(field, c, r) + Vector3.new(0, field.Rise(c, r), 0)
		local size, tall = WALL.Tower * CELL, WALL.TowerHeight * CELL
		local base = CFrame.new(foot)
		b:Drum(size, tall + 0.05, base * at(0, (tall - 0.05) / 2, 0), COLORS.Wall:Lerp(COLORS.WallDark, 0.25), ON)
		b:Blob(size * 1.06, size * 1.9, size * 1.06, base * at(0, tall + 0.02, 0), COLORS.TowerRoof, ON)
		if level < 2 then
			continue
		end
		b:Drum(size * 1.2, 0.026, base * at(0, tall, 0), COLORS.WallTop, ON)
		if level >= 3 then
			b:Ball(0.02, base * at(0, tall + 0.02 + size * 0.95, 0), COLORS.TowerTip, ON)
		end
		if level >= 4 then
			for i, angle in { 20, 140, 260 } do
				b:Block(
					0.012,
					0.032,
					0.008,
					base
						* at(0, tall * (if i % 2 == 0 then 0.5 else 0.68), 0, 0, angle, 0)
						* CFrame.new(0, 0, -size / 2),
					COLORS.Hole,
					ON
				)
			end
		end
	end
end

-- Houses -------------------------------------------------------------------------------------------------------------

-- What a building on the slope stands on: a knoll of meadow, level on top where it stands (Grid.Stand), wider downwards, as
-- deep as the ground falls under it (Grid.Foot). Downhill it runs out in a long foot, unless something lies there.
function Mountain.Knolls(b: Kit.Sketch, field: Field)
	local view, level, rise = field.View, field.Level, field.Rise
	if level < 1 then
		return
	end
	local most = summit(view.Id)
	-- Whether nothing is built or painted on the cells beside a building: the next `deep` rows on a side
	local function free(stand: Land.Stand, side: number, deep: number): boolean
		local alongX = side % 2 == 1
		for step = 1, deep do
			for i = if alongX then stand.C1 else stand.R1, if alongX then stand.C2 else stand.R2 do
				local c = if alongX then i elseif side == 2 then stand.C2 + step else stand.C1 - step
				local r = if not alongX then i elseif side == 3 then stand.R2 + step else stand.R1 - step
				local char = field.Char(c, r)
				if (char ~= nil and char ~= 46) or view.Taken[(r - 1) * field.Columns + c] then
					return false
				end
			end
		end
		return true
	end
	-- Where every building stands, by cell
	local tops: { [number]: number } = {}
	for _, stand in view.Stands or {} do
		local high = -math.huge
		for row = stand.R1, stand.R2 do
			for column = stand.C1, stand.C2 do
				high = math.max(high, rise(column, row))
			end
		end
		for row = stand.R1, stand.R2 do
			for column = stand.C1, stand.C2 do
				tops[(row - 1) * field.Columns + column] = high
			end
		end
	end
	for _, stand in view.Stands or {} do
		local high, low = -math.huge, math.huge
		for row = stand.R1, stand.R2 do
			for column = stand.C1, stand.C2 do
				local up = rise(column, row)
				high, low = math.max(high, up), math.min(low, up)
			end
		end
		if high - low < LOOK.KnollFrom then
			continue
		end
		local cells = { stand.C2 - stand.C1 + 1, stand.R2 - stand.R1 + 1 }
		local mc, mr = (stand.C1 + stand.C2) / 2, (stand.R1 + stand.R2) / 2
		-- The two sides it falls to
		local dx, dz = rise(stand.C1, mr) - rise(stand.C2, mr), rise(mc, stand.R1) - rise(mc, stand.R2)
		local sideX, sideZ = if dx > 0 then 2 else 4, if dz > 0 then 3 else 1
		local function runs(side: number, down: number, wide: number): boolean
			return math.abs(down) > (high - low) * 0.3 and free(stand, side, math.ceil(wide * LOOK.KnollFar - 0.3))
		end
		-- Side by side with a house that stands as high or higher the two knolls run together: a cell on that side
		local more = { 0, 0, 0, 0 }
		for side = 1, 4 do
			local alongX = side % 2 == 1
			local joined = true
			for i = if alongX then stand.C1 else stand.R1, if alongX then stand.C2 else stand.R2 do
				local c = if alongX then i elseif side == 2 then stand.C2 + 1 else stand.C1 - 1
				local r = if not alongX then i elseif side == 3 then stand.R2 + 1 else stand.R1 - 1
				joined = joined
					and field.Char(c, r) ~= nil
					and (tops[(r - 1) * field.Columns + c] or -1) >= high - 0.004
			end
			more[side] = if joined then 1 else 0
		end
		local farX, farZ = runs(sideX, dx, cells[1]), runs(sideZ, dz, cells[2])
		if
			Land.Again(
				b,
				field.Memo,
				`s{stand.Plot}`,
				`{stand.C1}.{stand.C2}.{stand.R1}.{stand.R2}.{farX}.{farZ}.{table.concat(more)}`
			)
		then
			continue
		end
		-- The shapes run out towards +Z, and towards +X and +Z. Turned by quarters: `turn` is where +Z looks then
		local shape = "Knoll"
		local turn = 0
		if view.Meshed and farX and farZ then
			shape = "KnollCorner"
			turn = if sideX == 2 then (if sideZ == 3 then 0 else 1) else (if sideZ == 1 then 2 else 3)
		elseif view.Meshed and (farX or farZ) then
			shape = "KnollSide"
			local side = if farX then sideX else sideZ
			turn = if side == 3 then 0 elseif side == 2 then 1 elseif side == 1 then 2 else 3
		end
		local data = LandMeshData[shape]
		local ground = low
		if farX or farZ then
			local c = mc + (if farX then OUT_X[sideX] * cells[1] * 0.8 else 0)
			local r = mr + (if farZ then OUT_Z[sideZ] * cells[2] * 0.8 else 0)
			ground = math.min(low, rise(c, r))
		end
		local tall = high - ground + LOOK.KnollOver + LOOK.KnollUnder
		local wide = (cells[1] * LOOK.KnollFit + more[2] + more[4]) * CELL
		local deep = (cells[2] * LOOK.KnollFit + more[1] + more[3]) * CELL
		local middle = spot(field, mc + (more[2] - more[4]) / 2, mr + (more[3] - more[1]) / 2)
		if turn % 2 == 1 then
			wide, deep = deep, wide
		end
		local stretch = Vector3.new(wide, tall, deep)
		local frame = CFrame.new(middle + Vector3.new(0, high + LOOK.KnollOver - tall / 2, 0))
			* CFrame.Angles(0, turn * math.pi / 2, 0)
		lay(
			b,
			field,
			shape,
			if view.Meshed then frame * CFrame.new(data.At * stretch) else frame,
			if view.Meshed then data.Size * stretch else stretch,
			if view.Meshed then WHITE else green((high + low) / 2 / most),
			GROUND
		)
	end
end

return table.freeze(Mountain)
