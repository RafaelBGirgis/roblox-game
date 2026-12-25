--!strict
--!native
--!optimize 2
-- Digging a cavern freely, and its ceiling (CARVING.md). Pure, used by server and client: the ghost of a stroke, the
-- wall that is drawn and the wall a hero feels all come from here.
--
-- A cavern of C x R cells has 2C x 2R nooks, squares of half a cell, counted from 1 along X, then the next row. Its rock
-- is a string with one character for each: "0" rock, "1" to "4" open with the ceiling at that level. `Land[id].Cells`
-- follows from it. Always read the rock with Carve.Rock(id, land): it is there for land that has none, and right for
-- land whose cells were changed by hand. Places are in cells from the grid's corner: x to the right, y towards the back;
-- the first cell reaches from 0, 0 to 1, 1.
local CarveConfig = require(script.Parent.Config.CarveConfig)
local CityConfig = require(script.Parent.Config.CityConfig)
local Grid = require(script.Parent.Grid)
local GridConfig = require(script.Parent.Config.GridConfig)
local KingdomTypes = require(script.Parent.KingdomTypes)
local StoreyConfig = require(script.Parent.Config.StoreyConfig)

type GridId = GridConfig.GridId
type State = KingdomTypes.KingdomState
export type Land = { Cells: string, Found: string, Rock: string? }
-- A closed line, without the first point again at its end. Open ground lies on its right (x to the right, y down the
-- page). `Hole`: it runs round a pillar of rock inside an open area.
export type Line = { Points: { Vector2 }, Hole: boolean }

local Carve = {}

local ROCK = string.byte("0")
local FREE, ROAD, WATER = string.byte("."), string.byte("r"), string.byte("w")
local LINE = CarveConfig.Line
local MOST_LEVEL = #CarveConfig.Ceilings

-- Nooks ----------------------------------------------------------------------------------------------------------------

export type Shape = { Columns: number, Rows: number, Count: number }
local shapes: { [GridId]: Shape } = {}
for _, id in Grid.Ids do
	local shape = Grid.Shape(id)
	if shape.Cavern then
		local nooks: Shape = { Columns = shape.Columns * 2, Rows = shape.Rows * 2, Count = shape.Count * 4 }
		shapes[id] = table.freeze(nooks) :: any
	end
end

-- Whether a grid is a cavern, which is what all the rest asks for
function Carve.Is(id: GridId): boolean
	return shapes[id] ~= nil
end

-- How many nooks a cavern has
function Carve.Shape(id: GridId): Shape
	return shapes[id]
end

function Carve.Nook(id: GridId, column: number, row: number): number
	return (row - 1) * shapes[id].Columns + column
end

-- Column and row of a nook
function Carve.At(id: GridId, nook: number): (number, number)
	local columns = shapes[id].Columns
	return (nook - 1) % columns + 1, (nook - 1) // columns + 1
end

function Carve.IsNook(id: any, nook: any): boolean
	local shape = if type(id) == "string" then shapes[id :: GridId] else nil
	return shape ~= nil and type(nook) == "number" and nook % 1 == 0 and nook >= 1 and nook <= shape.Count
end

-- The middle of a nook
function Carve.Middle(id: GridId, nook: number): (number, number)
	local column, row = Carve.At(id, nook)
	return (column - 0.5) / 2, (row - 0.5) / 2
end

-- The nook at a place; nil outside the grid
function Carve.NookAt(id: GridId, x: number, y: number): number?
	local shape = shapes[id]
	local column, row = math.floor(x * 2) + 1, math.floor(y * 2) + 1
	if column >= 1 and column <= shape.Columns and row >= 1 and row <= shape.Rows then
		return (row - 1) * shape.Columns + column
	end
	return nil
end

function Carve.CellOf(id: GridId, nook: number): number
	local columns = shapes[id].Columns
	return ((nook - 1) // columns // 2) * (columns // 2) + (nook - 1) % columns // 2 + 1
end

-- The four nooks of a cell
function Carve.NooksOf(id: GridId, cell: number): (number, number, number, number)
	local columns = shapes[id].Columns
	local wide = columns // 2
	local first = ((cell - 1) // wide) * 2 * columns + ((cell - 1) % wide) * 2 + 1
	return first, first + 1, first + columns, first + columns + 1
end

-- The cell of every nook, two bytes each
local owned: { [GridId]: buffer } = {}
local function ownersOf(id: GridId): buffer
	local known = owned[id]
	if known == nil then
		known = buffer.create((shapes[id].Count + 1) * 2)
		for nook = 1, shapes[id].Count do
			buffer.writeu16(known, nook * 2, Carve.CellOf(id, nook))
		end
		owned[id] = known
	end
	return known
end

-- The cells that have at least one of these nooks, in the order of the nooks
function Carve.CellsOf(id: GridId, nooks: { number }): { number }
	local cells: { number } = {}
	local owners = ownersOf(id)
	local seen = buffer.create(shapes[id].Count // 4 + 1)
	for _, nook in nooks do
		local cell = buffer.readu16(owners, nook * 2)
		if buffer.readu8(seen, cell) == 0 then
			buffer.writeu8(seen, cell, 1)
			table.insert(cells, cell)
		end
	end
	return cells
end

-- Strokes --------------------------------------------------------------------------------------------------------------

-- A point as it goes over the wire: rounded, so that both sides reckon with the same numbers
function Carve.Snap(point: Vector2): Vector2
	local snap = CarveConfig.Snap
	return Vector2.new(math.floor(point.X * snap + 0.5) / snap, math.floor(point.Y * snap + 0.5) / snap)
end

-- The nooks under a brush drawn along these points, in the order in which it comes to them: those whose middle is no
-- farther from the line than the radius. `radius` is a place in CarveConfig.Radius. Rock and open ones alike.
function Carve.Stroke(id: GridId, points: { Vector2 }, radius: number): { number }
	local shape = shapes[id]
	local reach = CarveConfig.Radius[radius]
	local nooks: { number } = {}
	if shape == nil or reach == nil or #points == 0 then
		return nooks
	end
	local columns, rows = shape.Columns, shape.Rows
	local seen = buffer.create(shape.Count + 1)
	local left = CarveConfig.MostLength
	local from = Carve.Snap(points[1])
	-- One point alone is a line without length
	for index = math.min(2, #points), math.min(#points, CarveConfig.MostPoints) do
		local to = Carve.Snap(points[index])
		local x1, y1, x2, y2 = from.X, from.Y, to.X, to.Y
		from = to
		local long = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
		if long > left then
			x2, y2 = x1 + (x2 - x1) * left / long, y1 + (y2 - y1) * left / long
			long = left
		end
		left -= long
		local alongX, alongY = if long > 0 then (x2 - x1) / long else 0, if long > 0 then (y2 - y1) / long else 0
		local ranks: { number } = {}
		local firstRow = math.max(1, math.ceil((math.min(y1, y2) - reach) * 2 + 0.5))
		local lastRow = math.min(rows, math.floor((math.max(y1, y2) + reach) * 2 + 0.5))
		local firstColumn = math.max(1, math.ceil((math.min(x1, x2) - reach) * 2 + 0.5))
		local lastColumn = math.min(columns, math.floor((math.max(x1, x2) + reach) * 2 + 0.5))
		for row = firstRow, lastRow do
			local y = (row - 0.5) / 2 - y1
			for column = firstColumn, lastColumn do
				local nook = (row - 1) * columns + column
				if buffer.readu8(seen, nook) == 1 then
					continue
				end
				local x = (column - 0.5) / 2 - x1
				local along = math.clamp(x * alongX + y * alongY, 0, long)
				local far = (x - along * alongX) ^ 2 + (y - along * alongY) ^ 2
				if far <= reach * reach + 1e-9 then
					buffer.writeu8(seen, nook, 1)
					-- By how far along the line, then by how far from it, then by number: one number to sort by
					local rank = math.floor(along * 64 + 0.5) * 4096 + math.floor(far * 256 + 0.5)
					table.insert(ranks, rank * 16384 + nook)
				end
			end
		end
		table.sort(ranks)
		for _, rank in ranks do
			table.insert(nooks, rank % 16384)
		end
		if left <= 0 then
			break
		end
	end
	return nooks
end

-- Rock and cells -------------------------------------------------------------------------------------------------------

local function isOpenByte(byte: number): boolean
	return byte == FREE or byte == ROAD or byte == WATER
end

-- The rock for cells that know of none: the four nooks of an open cell are open, all at one level
function Carve.FromCells(id: GridId, cells: string, level: number?): string
	local shape = shapes[id]
	local columns, wide = shape.Columns, shape.Columns // 2
	local open = ROCK + (level or CarveConfig.Born)
	local field = buffer.create(shape.Count)
	buffer.fill(field, 0, ROCK)
	for cell = 1, shape.Count // 4 do
		if isOpenByte(string.byte(cells, cell)) then
			local at = ((cell - 1) // wide) * 2 * columns + ((cell - 1) % wide) * 2
			buffer.writeu8(field, at, open)
			buffer.writeu8(field, at + 1, open)
			buffer.writeu8(field, at + columns, open)
			buffer.writeu8(field, at + columns + 1, open)
		end
	end
	return buffer.tostring(field)
end

local starts: { [GridId]: string } = {}
-- The rock of a new golem
function Carve.Start(id: GridId): string
	local known = starts[id]
	if known == nil then
		known = Carve.FromCells(id, Grid.Start(id))
		starts[id] = known
	end
	return known
end

-- The cells that follow from the rock: open where all four nooks are, with the road or the pool that `cells` has there.
function Carve.Cells(id: GridId, rock: string, cells: string): string
	local shape = shapes[id]
	local columns, wide = shape.Columns, shape.Columns // 2
	local field = buffer.fromstring(rock)
	local result = buffer.fromstring(cells)
	for cell = 1, shape.Count // 4 do
		local at = ((cell - 1) // wide) * 2 * columns + ((cell - 1) % wide) * 2
		local open = buffer.readu8(field, at) ~= ROCK
			and buffer.readu8(field, at + 1) ~= ROCK
			and buffer.readu8(field, at + columns) ~= ROCK
			and buffer.readu8(field, at + columns + 1) ~= ROCK
		local now = buffer.readu8(result, cell - 1)
		if not open then
			buffer.writeu8(result, cell - 1, ROCK)
		elseif not isOpenByte(now) then
			buffer.writeu8(result, cell - 1, FREE)
		end
	end
	return buffer.tostring(result)
end

-- Whether a string can be the rock of this cavern
function Carve.Valid(id: GridId, rock: any): boolean
	local shape = shapes[id]
	return shape ~= nil and type(rock) == "string" and #rock == shape.Count and not string.find(rock, "[^0-4]")
end

type Known = { Cells: string, Given: string?, Rock: string }
local knownRocks: { [any]: Known } = setmetatable({}, { __mode = "k" }) :: any

-- The rock of a cavern's land. Where its cells say something else than its nooks, the cells are right: they were laid
-- out by hand, or changed on the client ahead of the server. Quick to ask again; changes nothing.
function Carve.Rock(id: GridId, land: Land): string
	local cells, given = land.Cells, land.Rock
	local known = knownRocks[land]
	if known and known.Cells == cells and known.Given == given then
		return known.Rock
	end
	local whole: string? = given
	if whole and not Carve.Valid(id, whole) then
		whole = Carve.Unpack(id, whole)
	end
	local rock: string
	if whole == nil then
		rock = Carve.FromCells(id, cells)
	else
		rock = whole
		local shape = shapes[id]
		local columns, wide = shape.Columns, shape.Columns // 2
		local field: buffer? = nil
		local born = ROCK + CarveConfig.Born
		local bytes = buffer.fromstring(whole)
		for cell = 1, shape.Count // 4 do
			local at = ((cell - 1) // wide) * 2 * columns + ((cell - 1) % wide) * 2
			local a, b = buffer.readu8(bytes, at), buffer.readu8(bytes, at + 1)
			local c, d = buffer.readu8(bytes, at + columns), buffer.readu8(bytes, at + columns + 1)
			local open = a ~= ROCK and b ~= ROCK and c ~= ROCK and d ~= ROCK
			local wanted = isOpenByte(string.byte(cells, cell))
			if open ~= wanted then
				local changed: buffer = field or bytes
				field = changed
				buffer.writeu8(changed, at, if not wanted then ROCK elseif a == ROCK then born else a)
				buffer.writeu8(changed, at + 1, if not wanted then ROCK elseif b == ROCK then born else b)
				buffer.writeu8(changed, at + columns, if not wanted then ROCK elseif c == ROCK then born else c)
				buffer.writeu8(changed, at + columns + 1, if not wanted then ROCK elseif d == ROCK then born else d)
			end
		end
		if field then
			rock = buffer.tostring(field)
		end
	end
	knownRocks[land] = { Cells = cells, Given = given, Rock = rock }
	return rock
end

-- Gives a cavern's land another rock, and the cells that follow from it. `dug`: the only nooks that were rock and are open
-- now, if nothing else changed but ceilings; that is quicker.
function Carve.Put(id: GridId, land: Land, rock: string, dug: { number }?)
	if dug == nil then
		land.Cells = Carve.Cells(id, rock, land.Cells)
	elseif #dug > 0 then
		local cells = buffer.fromstring(land.Cells)
		for _, nook in dug do
			local cell = Carve.CellOf(id, nook)
			if Carve.CeilingAt(id, rock, cell) > 0 and not isOpenByte(buffer.readu8(cells, cell - 1)) then
				buffer.writeu8(cells, cell - 1, FREE)
			end
		end
		land.Cells = buffer.tostring(cells)
	end
	land.Rock = rock
	knownRocks[land] = { Cells = land.Cells, Given = rock, Rock = rock }
end

-- The same rock with these nooks at a level, 0 for rock
function Carve.Set(rock: string, nooks: { number }, level: number): string
	local field = buffer.fromstring(rock)
	for _, nook in nooks do
		buffer.writeu8(field, nook - 1, ROCK + level)
	end
	return buffer.tostring(field)
end

-- Ceilings -------------------------------------------------------------------------------------------------------------

-- The ceiling level of a nook, 0 for rock
function Carve.LevelAt(rock: string, nook: number): number
	return string.byte(rock, nook) - ROCK
end

-- The ceiling level of a cell: the lowest of its nooks, 0 while one of them is rock
function Carve.CeilingAt(id: GridId, rock: string, cell: number): number
	local a, b, c, d = Carve.NooksOf(id, cell)
	return math.min(string.byte(rock, a), string.byte(rock, b), string.byte(rock, c), string.byte(rock, d)) - ROCK
end

-- The lowest ceiling over some cells: what a building on them has
function Carve.Lowest(id: GridId, rock: string, cells: { number }): number
	local lowest = MOST_LEVEL
	for _, cell in cells do
		lowest = math.min(lowest, Carve.CeilingAt(id, rock, cell))
	end
	return lowest
end

-- The ceiling level that a building of this kind needs at this level of its own
function Carve.Tall(kind: string, level: number): number
	local needs = CarveConfig.Tall[kind]
	return if needs then needs[math.clamp(level, 1, #needs)] else 1
end

-- The rock with the ceiling over these cells raised to at least a level. Rock stays rock.
function Carve.Lift(id: GridId, rock: string, cells: { number }, level: number): string
	local field: buffer? = nil
	local least = ROCK + math.clamp(level, 1, MOST_LEVEL)
	for _, cell in cells do
		for _, nook in { Carve.NooksOf(id, cell) } do
			local now = string.byte(rock, nook)
			if now ~= ROCK and now < least then
				local changed: buffer = field or buffer.fromstring(rock)
				field = changed
				buffer.writeu8(changed, nook - 1, least)
			end
		end
	end
	return if field then buffer.tostring(field) else rock
end

-- What to say where the ceiling is at one level and another is wanted; nil when it is high enough
function Carve.RaiseFirst(now: number, wanted: number): string?
	if now >= wanted then
		return nil
	end
	local higher = CarveConfig.Ceilings[wanted] - CarveConfig.Ceilings[now]
	return `The ceiling must be {higher} higher here. Raise it first.`
end

-- The cavern whose ceiling hangs over a grid: a cavern itself, or the one that a storey lies over; nil for all others
function Carve.CavernOf(id: GridId): GridId?
	local over = GridConfig.Grids[id].Over
	if over then
		return over
	end
	return if shapes[id] then id else nil
end

-- The ceiling level of the cavern that a building of this kind and level needs on this floor, a cavern's or a storey's; nil
-- when no ceiling is high enough for it up there.
function Carve.LevelFor(id: GridId, kind: string, level: number): number?
	local needed = Carve.Tall(kind, level)
	local high = Grid.HighOf(id)
	if high == 0 then
		return needed
	end
	for ceiling, height in CarveConfig.Ceilings do
		if height >= high + CarveConfig.Ceilings[needed] then
			return ceiling
		end
	end
	return nil
end

-- Why a building of this kind and level can't stand there: the ceiling hangs too low over it, or the floor of the next
-- storey does. nil when it has room, and where there is rock, which is another matter. The second result is the ceiling level
-- that it needs. The floors above, and all that concerns a storey itself, are only known with the whole `state`.
function Carve.TooLow(
	id: GridId,
	land: Land?,
	kind: string,
	level: number,
	plot: number,
	turn: number,
	state: State?
): (string?, number)
	local needed = Carve.Tall(kind, level)
	local cavern = Carve.CavernOf(id)
	if needed <= 1 or cavern == nil then
		return nil, needed -- every floor there is has room for that
	end
	local ground: Land? = if cavern == id then land elseif state then state.Land[cavern] else nil
	if ground == nil then
		return nil, needed
	end
	local cells = Grid.Footprint(id, kind, plot, turn)
	local now = Carve.Lowest(cavern, Carve.Rock(cavern, ground), cells)
	if now < 1 then
		return nil, needed
	end
	if state then
		local top = Grid.HighOf(id) + CarveConfig.Ceilings[needed]
		for _, cell in cells do
			local over = Grid.FloorOver(state, id, cell)
			if over and Grid.HighOf(over) < top then
				return "The floor above is in the way.", needed
			end
		end
	end
	local wanted = Carve.LevelFor(id, kind, level)
	if wanted == nil then
		return "It is too tall for a floor this high up.", MOST_LEVEL
	end
	return Carve.RaiseFirst(now, wanted), wanted
end

-- Whether this cell of a storey can have a floor, wherever the floor ends now; if not, why. It needs the cavern open below
-- it, the ceiling level of StoreyConfig.Needs, and nothing below that is too tall for it.
function Carve.CanFloor(state: State, id: GridId, cell: number): (boolean, string?)
	local config = GridConfig.Grids[id]
	local cavern, storey = config.Over, config.Storey
	if cavern == nil or storey == nil then
		return false, nil
	elseif Grid.IsHeart(cavern, cell) then
		return false, "Your heart needs that space."
	elseif Grid.IsWell(id, cell) then
		return false, "The stairs come up there."
	end
	local now = Carve.CeilingAt(cavern, Carve.Rock(cavern, state.Land[cavern]), cell)
	local wanted = StoreyConfig.Needs[storey]
	if now < 1 then
		return false, "Dig out the cavern below first."
	elseif now < wanted then
		return false, Carve.RaiseFirst(now, wanted)
	end
	local tall = Carve.TooTall(state, id, cell)
	if tall then
		return false, `The {tall} is too tall for a floor there.`
	end
	return true, nil
end

-- The name of a building under this cell of a storey that would reach through its floor; nil when none does.
function Carve.TooTall(state: State, id: GridId, cell: number): string?
	local high = Grid.HighOf(id)
	for _, other in Grid.Storeys(id) do
		local from = Grid.HighOf(other)
		if from >= high then
			break
		end
		local building = Grid.BuildingAt(other, state.Buildings, cell)
		if building and from + CarveConfig.Ceilings[Carve.Tall(building.Kind, building.Level)] > high then
			return CityConfig[building.Kind].Name
		end
	end
	return nil
end

if GridConfig.Caverns then
	Grid.Roofs(function(state: State, id: GridId, kind: string, plot: number, turn: number): string?
		return (Carve.TooLow(id, state.Land[id], kind, 1, plot, turn, state))
	end)
	Grid.Planks(Carve.CanFloor)
end

-- As text --------------------------------------------------------------------------------------------------------------

-- Rock by run lengths, for saves and whole states: a letter for the level, "a" rock to "e" the highest, and how many
-- nooks in a row have it, unless it is one.
function Carve.Pack(rock: string): string
	local parts: { string } = {}
	local at, count = 1, #rock
	while at <= count do
		local byte = string.byte(rock, at)
		local last = at
		while last < count and string.byte(rock, last + 1) == byte do
			last += 1
		end
		local long = last - at + 1
		table.insert(parts, string.char(byte - ROCK + 97) .. (if long > 1 then tostring(long) else ""))
		at = last + 1
	end
	return table.concat(parts)
end

local function unpackTo(count: number, text: any): string?
	if type(text) ~= "string" or #text > count * 2 then
		return nil
	end
	local parts: { string } = {}
	local at, total = 1, 0
	while at <= #text do
		local level, digits = string.match(text, "^([a-e])(%d*)", at)
		if level == nil or digits == nil or #digits > 5 then
			return nil
		end
		local long = if digits == "" then 1 else tonumber(digits) :: number
		total += long
		if long < 1 or total > count then
			return nil
		end
		table.insert(parts, string.rep(string.char(string.byte(level) - 97 + ROCK), long))
		at += 1 + #digits
	end
	return if total == count then table.concat(parts) else nil
end

-- nil for anything that is not the rock of this cavern
function Carve.Unpack(id: GridId, text: any): string?
	local shape = shapes[id]
	return if shape then unpackTo(shape.Count, text) else nil
end

-- The cells of a cavern, or what has been looked at of them, in the same way. nil when they hold anything else.
local CELL_LETTERS: { [string]: string } = { ["."] = "2", r = "3", w = "4" }
local CELL_SIGNS: { [string]: string } = { ["2"] = ".", ["3"] = "r", ["4"] = "w" }
-- The cells of a storey have no rock but places without a floor
local FLOOR_SIGNS: { [string]: string } = { ["0"] = "x", ["2"] = ".", ["3"] = "r" }
function Carve.PackCells(cells: string): string?
	local digits = string.gsub(cells, "[.rw]", CELL_LETTERS)
	if not string.find(digits, "0", 1, true) then
		digits = string.gsub(digits, "x", "0") -- a storey's
	end
	return if string.find(digits, "[^0-4]") then nil else Carve.Pack(digits)
end

-- Cells that were not packed come back as they are
function Carve.UnpackCells(id: GridId, text: string): string
	if not string.find(text, "^[a-e]") then
		return text
	end
	local digits = unpackTo(Grid.Count(id), text)
	if digits and Grid.Shape(id).Storey then
		return (string.gsub(digits, "[023]", FLOOR_SIGNS))
	end
	return if digits then (string.gsub(digits, "[234]", CELL_SIGNS)) else text
end

-- Nooks as text, two characters for each: every sign that JSON leaves alone
local letters: { string } = {}
local values: { [number]: number } = {}
for byte = 32, 126 do
	if byte ~= 34 and byte ~= 92 then
		table.insert(letters, string.char(byte))
		values[byte] = #letters - 1
	end
end
local BASE = #letters -- 93: enough for 8649 nooks

-- From the `first` on
function Carve.Write(nooks: { number }, first: number?): string
	local parts: { string } = {}
	for index = first or 1, #nooks do
		table.insert(parts, letters[nooks[index] // BASE + 1])
		table.insert(parts, letters[nooks[index] % BASE + 1])
	end
	return table.concat(parts)
end

-- What makes no sense is left out
function Carve.Read(id: GridId, text: any): { number }
	local nooks: { number } = {}
	if type(text) ~= "string" then
		return nooks
	end
	for index = 1, #text - 1, 2 do
		local high, low = values[string.byte(text, index)], values[string.byte(text, index + 1)]
		local nook = if high and low then high * BASE + low else 0
		if Carve.IsNook(id, nook) then
			table.insert(nooks, nook)
		end
	end
	return nooks
end

-- The line round open ground -------------------------------------------------------------------------------------------

-- It is traced along the sides of the nooks, on a field with the passages out of the grid, and then made round: corners
-- of rock are cut off (never more than rock that is there on both sides of the corner), walls stand back a little from
-- the open nooks, so that a room's corners have the room to be round. Every step looks only at the corners beside it:
-- far from what was dug the line stays the same to the last digit.

type Field = { Wide: number, High: number, Margin: number, Open: buffer }

local function fieldOf(id: GridId, rock: string): Field
	local shape = shapes[id]
	local margin = LINE.Passage + 1
	local wide, high = shape.Columns + 2 * margin, shape.Rows + 2 * margin
	local open = buffer.create(wide * high)
	local at = 0
	for row = 0, shape.Rows - 1 do
		local base = (row + margin) * wide + margin
		for column = 0, shape.Columns - 1 do
			at += 1
			if string.byte(rock, at) ~= ROCK then
				buffer.writeu8(open, base + column, 1)
			end
		end
	end
	for cell = 1, shape.Count // 4 do
		if Grid.IsWay(id, cell) then
			local across, along = Carve.WayOut(id, cell)
			local column, row = Grid.At(id, cell)
			for step = 0, LINE.Passage // 2 do
				local x = (column + across * step - 1) * 2 + margin
				local y = (row + along * step - 1) * 2 + margin
				for _, spot in { y * wide + x, y * wide + x + 1, (y + 1) * wide + x, (y + 1) * wide + x + 1 } do
					buffer.writeu8(open, spot, 1)
				end
			end
		end
	end
	return { Wide = wide, High = high, Margin = margin, Open = open }
end

-- The way out of the grid at a cell on its edge, as steps of column and row: front, right, back, left, the first that
-- leaves it
function Carve.WayOut(id: GridId, cell: number): (number, number)
	local column, row = Grid.At(id, cell)
	local shape = Grid.Shape(id)
	if row == 1 then
		return 0, -1
	elseif column == shape.Columns then
		return 1, 0
	elseif row == shape.Rows then
		return 0, 1
	elseif column == 1 then
		return -1, 0
	end
	return 0, -1
end

-- Directions: 0 to the right, 1 down (+y), 2 to the left, 3 up
local STEP_X, STEP_Y = { [0] = 1, 0, -1, 0 }, { [0] = 0, 1, 0, -1 }

type Corner = {
	X: number,
	Y: number,
	In: number, -- the direction before it
	Room: boolean, -- it turns right: a corner of the room. Else a corner of the rock
	Touch: boolean, -- a corner that another open nook touches from across
	Long: number, -- of the side that begins here
	Cut: number, -- of the side that begins here, how much a corner of rock at its beginning takes away
	Back: number, -- and one at its end
	Out: number, -- how far that side stands back
}

local function trace(field: Field): { { Corner } }
	local wide, open = field.Wide, field.Open
	local seen = buffer.create(wide * field.High)
	local loops: { { Corner } } = {}
	for y0 = 1, field.High - 1 do
		for x0 = 1, wide - 2 do
			local here = y0 * wide + x0
			if
				buffer.readu8(open, here) == 0
				or buffer.readu8(open, here - wide) == 1
				or buffer.readu8(seen, here) == 1
			then
				continue
			end
			-- Along the upper side of an open nook to the right, with the open ground on the right hand
			local corners: { Corner } = {}
			local x, y, way, run = x0, y0, 0, 0
			local first = 0 -- as far as the first corner
			repeat
				if way == 0 then
					buffer.writeu8(seen, y * wide + x, 1)
				end
				x += STEP_X[way]
				y += STEP_Y[way]
				run += 1
				-- The two nooks ahead: on the right hand and on the left
				local right, left
				if way == 0 then
					right, left = y * wide + x, (y - 1) * wide + x
				elseif way == 1 then
					right, left = y * wide + x - 1, y * wide + x
				elseif way == 2 then
					right, left = (y - 1) * wide + x - 1, y * wide + x - 1
				else
					right, left = (y - 1) * wide + x, (y - 1) * wide + x - 1
				end
				local isRight, isLeft = buffer.readu8(open, right) == 1, buffer.readu8(open, left) == 1
				if isRight and not isLeft then
					continue
				end
				local last = corners[#corners]
				if last then
					last.Long = run
				else
					first = run
				end
				table.insert(corners, {
					X = x,
					Y = y,
					In = way,
					Room = not isRight,
					Touch = not isRight and isLeft,
					Long = 0,
					Cut = 0,
					Back = 0,
					Out = 0,
				})
				run = 0
				way = if isRight then (way + 3) % 4 else (way + 1) % 4
			until x == x0 and y == y0 and way == 0
			-- The last side goes on to the first corner
			corners[#corners].Long = run + first
			table.insert(loops, corners)
		end
	end
	return loops
end

-- How far a slope may run along a side from a corner of rock: as far as the row of nooks behind the first is rock too
local function slope(field: Field, corner: Corner, forward: boolean, most: number): number
	-- Along the side, away from the corner; and into the rock
	local way = if forward then (corner.In + 3) % 4 else (corner.In + 2) % 4
	local deep = if forward then (corner.In + 2) % 4 else (corner.In + 3) % 4
	-- The nook of the rock that has the corner: the first along both
	local x = corner.X + (if STEP_X[way] + STEP_X[deep] > 0 then 0 else -1)
	local y = corner.Y + (if STEP_Y[way] + STEP_Y[deep] > 0 then 0 else -1)
	x += STEP_X[deep]
	y += STEP_Y[deep]
	for step = 0, most - 1 do
		local column, row = x + STEP_X[way] * step, y + STEP_Y[way] * step
		if column < 0 or row < 0 or column >= field.Wide or row >= field.High then
			break
		elseif buffer.readu8(field.Open, row * field.Wide + column) == 1 then
			return math.max(LINE.Cut, step)
		end
	end
	return most
end

local function round(field: Field, corners: { Corner }): { number }
	local count = #corners
	-- How much each corner of rock takes off its two sides
	for index, corner in corners do
		if corner.Room then
			continue
		end
		local before, after = corners[(index - 2) % count + 1], corners[index % count + 1]
		local longIn, longOut = before.Long, corner.Long
		local mostIn, mostOut = LINE.Cut, LINE.Cut
		if longIn == 1 and longOut > 1 then
			mostOut = slope(field, corner, true, LINE.Slope)
		elseif longOut == 1 and longIn > 1 then
			mostIn = slope(field, corner, false, LINE.Slope)
		end
		-- Two corners of rock share the side between them, and leave a flat piece where there is one
		local function share(long: number, most: number, other: Corner): number
			if not other.Room then
				return if long == 1 then 0.5 else math.min(most, long * 0.4)
			end
			return math.min(most, long)
		end
		local back, cut = share(longIn, mostIn, before), share(longOut, mostOut, after)
		if back == 1 and cut == 1 and longIn == 1 and longOut == 1 and before.Touch and after.Touch then
			-- A nook of rock in a slanting row of them: something must stay between its two sides
			back, cut = 0.6, 0.6
		end
		before.Back, corner.Cut = back, cut
	end
	for index, corner in corners do
		local free = corner.Long - corner.Cut - corner.Back
		if free <= 1e-6 and (corner.Long == 1 or corner.Room or corners[index % count + 1].Room) then
			corner.Out = 0
		elseif corner.Long == 1 then
			corner.Out = if corner.Room and corners[index % count + 1].Room then LINE.Out * 0.75 else 0
		else
			corner.Out = LINE.Out
		end
	end

	local points: { number } = {}
	local function add(x: number, y: number)
		local size = #points
		if size >= 2 and math.abs(points[size - 1] - x) < 1e-6 and math.abs(points[size] - y) < 1e-6 then
			return
		end
		table.insert(points, x)
		table.insert(points, y)
	end
	for index, corner in corners do
		local before, after = corners[(index - 2) % count + 1], corners[index % count + 1]
		local inX, inY = STEP_X[corner.In], STEP_Y[corner.In]
		local way = if corner.Room then (corner.In + 1) % 4 else (corner.In + 3) % 4
		local outX, outY = STEP_X[way], STEP_Y[way]
		-- Into the rock: to the left of both sides
		local rockInX, rockInY, rockOutX, rockOutY = inY, -inX, outY, -outX
		local outIn, outOut = before.Out, corner.Out
		local x, y = corner.X, corner.Y
		if not corner.Room then
			local back, cut = before.Back, corner.Cut
			if back < before.Long or not before.Room then
				add(x - back * inX + outIn * rockInX, y - back * inY + outIn * rockInY)
			end
			if cut < corner.Long or not after.Room then
				add(x + cut * outX + outOut * rockOutX, y + cut * outY + outOut * rockOutY)
			end
			continue
		end
		-- What the other end of each side leaves for the bend; two corners of a room share a short one
		local freeIn = before.Long - before.Cut
		local freeOut = corner.Long - corner.Back
		local bendIn = math.min(LINE.Bend, if before.Room then freeIn / 2 else freeIn)
		local bendOut = math.min(LINE.Bend, if after.Room then freeOut / 2 else freeOut)
		if outIn > 0 then
			add(x - bendIn * inX + outIn * rockInX, y - bendIn * inY + outIn * rockInY)
		end
		if outIn > 0 and outOut > 0 and not corner.Touch then
			-- Two points of a round corner: 0.23 and 0.62 are of a circle that holds the corner itself
			add(x - 0.23 * bendIn * inX + 0.62 * outIn * rockInX, y - 0.23 * bendIn * inY + 0.62 * outIn * rockInY)
			add(
				x + 0.23 * bendOut * outX + 0.62 * outOut * rockOutX,
				y + 0.23 * bendOut * outY + 0.62 * outOut * rockOutY
			)
		else
			add(x, y)
		end
		if outOut > 0 then
			add(x + bendOut * outX + outOut * rockOutX, y + bendOut * outY + outOut * rockOutY)
		end
	end
	return points
end

-- Without points on a straight piece, in cells from the grid's corner
local function finish(points: { number }, margin: number): Line
	local count = #points // 2
	if
		count > 1
		and math.abs(points[1] - points[count * 2 - 1]) < 1e-6
		and math.abs(points[2] - points[count * 2]) < 1e-6
	then
		count -= 1
	end
	local kept: { Vector2 } = {}
	local area = 0
	for index = 0, count - 1 do
		local before, after = (index - 1) % count, (index + 1) % count
		local x, y = points[index * 2 + 1], points[index * 2 + 2]
		local ax, ay = x - points[before * 2 + 1], y - points[before * 2 + 2]
		local bx, by = points[after * 2 + 1] - x, points[after * 2 + 2] - y
		area += x * points[after * 2 + 2] - points[after * 2 + 1] * y
		if math.abs(ax * by - ay * bx) > 1e-6 then
			table.insert(kept, Vector2.new((x - margin) / 2, (y - margin) / 2))
		end
	end
	return table.freeze({ Points = kept, Hole = area < 0 }) :: any
end

type Drawn = { Rock: string, Lines: { Line } }
local drawn: { [GridId]: { Drawn } } = {}
local KEPT = 4 -- lines of the last few rocks of each cavern: the one that is drawn, the hero's, another town's

-- The walls of a cavern: smooth closed lines round its open nooks, those round pillars included. No open nook is ever
-- cut. Where a way leaves the grid the line goes out with it and closes at the end of the passage. The same rock always
-- gives the same lines, and far from a change nothing of them changes. Do not write into the result.
function Carve.Outline(id: GridId, rock: string): { Line }
	local list = drawn[id]
	if list == nil then
		list = {}
		drawn[id] = list
	end
	for index, known in list do
		if known.Rock == rock then
			if index > 1 then
				table.insert(list, 1, table.remove(list, index) :: Drawn)
			end
			return known.Lines
		end
	end
	local field = fieldOf(id, rock)
	local lines: { Line } = {}
	for _, corners in trace(field) do
		table.insert(lines, finish(round(field, corners), field.Margin))
	end
	table.insert(list, 1, { Rock = rock, Lines = lines })
	if #list > KEPT then
		table.remove(list)
	end
	return lines
end

-- Whether a place is on the open side of the walls
function Carve.Inside(id: GridId, rock: string, x: number, y: number): boolean
	local nook = Carve.NookAt(id, x, y)
	if nook and string.byte(rock, nook) ~= ROCK then
		return true
	end
	local inside = false
	for _, line in Carve.Outline(id, rock) do
		local points = line.Points
		local before = points[#points]
		for _, point in points do
			if
				(point.Y > y) ~= (before.Y > y)
				and x < (before.X - point.X) * (y - point.Y) / (before.Y - point.Y) + point.X
			then
				inside = not inside
			end
			before = point
		end
	end
	return inside
end

return table.freeze(Carve)
