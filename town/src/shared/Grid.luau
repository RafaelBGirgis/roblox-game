--!strict
--!native
--!optimize 2
-- The land of the golem (KINGDOM.md, "Land"): caves to dig and decks to lay out, all of them grids of small cells.
-- Pure, used by server and client; only Grid.Look touches the world.
--
-- Cells count from 1 along the first row (caves: the lowest; decks: the front), then the next row. A grid's state is a
-- string with one character per cell, see GridConfig. A building's Plot is the middle cell of its ground (deck) or of its
-- floor (cave); one that hangs has it under the ceiling.
--
-- People walk on roads and through everything that is dug, also up and down, and past the buildings in a cave: those stand
-- at the back of their room. For that all grids lie side by side in one flat buffer with a border around each, so that a
-- neighbour is always one addition away. What is found out about a state is kept until its land or buildings change.
--
-- With GridConfig.Caverns the six caves are caverns (CAVERNS.md): floors seen from above that behave as decks in all of
-- this, with rock "0" in them. What is said of decks here holds for them; where they differ it says "cavern".
--
-- Over them lie their storeys (STOREYS.md), timber floors that behave as decks as well; there "x", no floor, does change.
-- A storey counts for the cells below only once it is open, that is once state.Open says so.
local CityConfig = require(script.Parent.Config.CityConfig)
local CityUiConfig = require(script.Parent.Config.CityUiConfig)
local GridConfig = require(script.Parent.Config.GridConfig)
local KingdomTypes = require(script.Parent.KingdomTypes)
local StoreyConfig = require(script.Parent.Config.StoreyConfig)
local LinkConfig = require(script.Parent.Config.LinkConfig)
local MassConfig = require(script.Parent.Config.MassConfig)
local TownConfig = require(script.Parent.Config.TownConfig)

type GridId = GridConfig.GridId
type Building = KingdomTypes.Building
type State = KingdomTypes.KingdomState
type Tool = KingdomTypes.Tool
export type Spot = { Grid: GridId, Cell: number }
export type Picked = { Kind: string, Plot: number, Turn: number }
export type Secret = GridConfig.Secret

local CELL = GridConfig.Cell
local HEART = GridConfig.Heart
local START = GridConfig.Start

local ROCK, DUG, FLOOR = string.byte("0"), string.byte("1"), string.byte("2")
local FREE, ROAD, WATER, WALL, NOTHING =
	string.byte("."), string.byte("r"), string.byte("w"), string.byte("#"), string.byte("x")
local LEAVES: { [Tool]: string } =
	{ Dig = "1", Fill = "0", Floor = "2", Road = "r", Water = "w", Wall = "#", Clear = "." }
local IN_CAVES: { [Tool]: boolean } = { Dig = true, Fill = true, Floor = true, Clear = true }
local CAVERNS = GridConfig.Caverns

local WASTE = 7 -- cells more to dig that FindRoom accepts to save room for a house
local SHUT_OFF = 6 -- cells of rock that a house may cut off from all digging, if FindRoom has a choice
local GRAZE = 0.03 -- body units that a stone may reach into the rock at a room's edge
local AHEAD = 0.6 -- how far before the opening stones are in the way
local CRUMB = 0.05 -- pieces of stone thinner than this are not worth a part
local PILE = { 0.92, 0.7, 0.36 } -- where the blocks begin that stand for a cut cylinder, in radii from its middle
local TOUCH = 1e-6 -- body units over the ground at which a ray has met it: one aimed at a brow only touches it
local WIDE_LOOK = 16 -- how many places it tries for that
local ROCK_WAY = 10 -- FindRoom in a cavern: a cell of rock on the way to a door counts as so many cells of new road
local ROCK_ROOM = 4 -- and a cell of rock under the building itself as so many
local ROCK_VIEW = 1 -- and one that hides it from where the city view looks from at first
local GATE_BEFORE, GATE_ASIDE = 6, 2.5 -- a gate (LinkShapes.Gate) hides a house so many cells behind it, and to its sides
local GATE_VIEW = 8 -- a place behind one counts as so many cells of road further away
local VIEW_ROWS = 3 -- the rows in front of it that hide it: rock stands 3.6 cells high (CavernStyle.WallHigh)
local VIEW_ASIDE = 0.58 -- cells to the side per row: the view looks 30 degrees aslant (CityUiConfig, Turned)
local CAVERN_LOOK = 40 -- how many places it tries in a cavern for one that shuts nothing off

-- The shape of every grid ----------------------------------------------------------------------------------------

type Shape = {
	Id: GridId,
	Deck: boolean, -- seen from above: a deck, a cavern or a storey
	Cavern: boolean,
	Over: GridId?, -- of a storey: its cavern
	High: number, -- how many cells its floor lies over the cavern's; 0 for all but storeys
	Columns: number,
	Rows: number,
	Count: number,
	Base: number, -- node of a cell = Base + row * Stride + column
	Stride: number,
	Ways: { [number]: Spot }, -- cell → the cell it leads to; without the lower ends of stairs
	Stairs: { [number]: GridId }, -- cell → the storey whose stairs stand on it, once that is open
	Well: { [number]: boolean }, -- of a storey: where its own stairs come up, their way's cell among them
	Landing: { [number]: boolean }, -- of a storey: the floor that came with them
	Heart: { [number]: boolean },
	Start: string,
	Searched: string,
}

local IDS: { GridId } = {}
for id in GridConfig.Grids do
	table.insert(IDS, id)
end
table.sort(IDS, function(a: GridId, b: GridId): boolean
	return GridConfig.Grids[a].Order < GridConfig.Grids[b].Order
end)

local shapes: { [GridId]: Shape } = {}
local nodes = 0 -- how many there are, borders and all
for _, id in IDS do
	local config = GridConfig.Grids[id]
	shapes[id] = {
		Id = id,
		Deck = config.Kind ~= "Cave",
		Cavern = config.Kind == "Cavern",
		Over = config.Over,
		High = if config.Storey then StoreyConfig.High[config.Storey] else 0,
		Columns = config.Columns,
		Rows = config.Rows,
		Count = config.Columns * config.Rows,
		Base = nodes,
		Stride = config.Columns + 2,
		Ways = {},
		Stairs = {},
		Well = {},
		Landing = {},
		Heart = {},
		Start = "",
		Searched = "",
	}
	nodes += (config.Columns + 2) * (config.Rows + 2)
end

local jump = table.create(nodes, 0) -- node → node at the other end of a way; 0 for the others
local gridOf: { GridId } = {} -- node → grid; only for cells
local strideOf = table.create(nodes, 0) -- node → how far apart the rows of its grid are
local cellOf = table.create(nodes, 0) -- node → cell; 0 on a border

local function nodeAt(shape: Shape, cell: number): number
	return shape.Base + ((cell - 1) // shape.Columns + 1) * shape.Stride + (cell - 1) % shape.Columns + 1
end

for _, id in IDS do
	local shape = shapes[id]
	for cell = 1, shape.Count do
		local node = nodeAt(shape, cell)
		gridOf[node] = id
		strideOf[node] = shape.Stride
		cellOf[node] = cell
	end
end
for _, way in GridConfig.Ways do
	local a, b = shapes[way.A], shapes[way.B]
	local cellA = (way.RowA - 1) * a.Columns + way.ColumnA
	local cellB = (way.RowB - 1) * b.Columns + way.ColumnB
	if not way.Stairs then
		a.Ways[cellA] = { Grid = way.B, Cell = cellB }
	end
	b.Ways[cellB] = { Grid = way.A, Cell = cellA }
	jump[nodeAt(a, cellA)] = nodeAt(b, cellB)
	jump[nodeAt(b, cellB)] = nodeAt(a, cellA)
end
if CAVERNS then
	for id, storey in StoreyConfig.Storeys do
		local at = storey.Stairs
		local shape, below = shapes[id :: GridId], shapes[at.From :: GridId]
		for row = 1, shape.Rows do
			for column = 1, shape.Columns do
				local cell = (row - 1) * shape.Columns + column
				if column >= at.Left and column <= at.Right and row >= at.Front and row <= at.Back then
					shape.Well[cell] = true
					below.Stairs[cell] = id :: GridId
				end
				local by = at.Landing
				if column >= by.Left and column <= by.Right and row >= by.Front and row <= by.Back then
					shape.Landing[cell] = true
				end
			end
		end
	end
end
-- Bridges and stairs (LinkConfig) join two nodes as ways do, but only for a state that has built them: `joinLinks` sets
-- `jump` for the state that is asked about
type End = { Link: string, Grid: GridId, Cell: number, Node: number }
local linkEnds: { [string]: { End } } = {}
local endAt: { [number]: string } = {} -- node → the link that may end there
for id, link in LinkConfig.Links do
	local a, b = shapes[link.A], shapes[link.B]
	local cellA = (link.RowA - 1) * a.Columns + link.ColumnA
	local cellB = (link.RowB - 1) * b.Columns + link.ColumnB
	linkEnds[id] = {
		{ Link = id, Grid = link.A, Cell = cellA, Node = nodeAt(a, cellA) },
		{ Link = id, Grid = link.B, Cell = cellB, Node = nodeAt(b, cellB) },
	}
	endAt[nodeAt(a, cellA)], endAt[nodeAt(b, cellB)] = id, id
end
local function joinLinks(built: { [string]: number }?)
	for id, ends in linkEnds do
		local is = built ~= nil and (built[id] or 0) > 0
		jump[ends[1].Node] = if is then ends[2].Node else 0
		jump[ends[2].Node] = if is then ends[1].Node else 0
	end
end
do
	local shape = shapes[HEART.Grid]
	for row = HEART.Bottom, HEART.Top do
		for column = HEART.Left, HEART.Right do
			shape.Heart[(row - 1) * shape.Columns + column] = true
		end
	end
end

for _, shape in shapes do
	local config = GridConfig.Grids[shape.Id]
	local cells =
		table.create(shape.Count, if shape.Over then "x" elseif shape.Deck and not shape.Cavern then "." else "0")
	for cell in cells do
		local column, row = (cell - 1) % shape.Columns + 1, (cell - 1) // shape.Columns + 1
		if config.Round then
			local x, y = (column - (shape.Columns + 1) / 2) / shape.Columns, (row - (shape.Rows + 1) / 2) / shape.Rows
			if x * x + y * y > 0.25 then
				cells[cell] = "x"
			end
		end
		local span = if config.Land then config.Land[row] else nil
		if span and (column < span[1] or column > span[2]) then
			cells[cell] = "x"
		end
		if shape.Id == HEART.Grid then
			-- A small round cave with the heart in it
			local x = (column - (HEART.Left + HEART.Right) / 2) / START.Across
			local y = (row - START.Row) / START.Up
			if shape.Heart[cell] or x * x + y * y <= 1 then
				cells[cell] = if shape.Cavern then "." else "1"
			end
		end
		local begun = shape.Ways[cell] ~= nil or shape.Landing[cell] == true
		for _, path in GridConfig.Paths do
			begun = begun
				or path.Grid == shape.Id
					and column >= path.Left
					and column <= path.Right
					and row >= path.Bottom
					and row <= path.Top
		end
		local fall = config.Fall
		if fall and column >= fall[1] and column <= fall[2] and cells[cell] == "." then
			cells[cell] = "w"
		end
		if begun then
			cells[cell] = if shape.Deck then "r" else "1"
		end
	end
	shape.Start = table.concat(cells)
	shape.Searched = if shape.Cavern then (string.gsub(shape.Start, "[^0]", "1")) else shape.Start
end

local Grid = {
	Ids = table.freeze(IDS), -- in the order they open
}

function Grid.Of(id: GridId): GridConfig.Grid
	return GridConfig.Grids[id]
end

-- What kind of grid it is, for code that must tell them apart. Deck: seen from above, with buildings on W x D cells of
-- ground and turns; true for decks and for caverns. Cavern: with rock "0" that is dug into open floor ".".
-- Storey: a timber floor over a cavern, with "x" where there is no floor yet.
export type Outline = {
	Deck: boolean,
	Cavern: boolean,
	Storey: boolean,
	Columns: number,
	Rows: number,
	Count: number,
}
local outlines: { [GridId]: Outline } = {}
for id, shape in shapes do
	local outline: Outline = {
		Deck = shape.Deck,
		Cavern = shape.Cavern,
		Storey = shape.Over ~= nil,
		Columns = shape.Columns,
		Rows = shape.Rows,
		Count = shape.Count,
	}
	outlines[id] = table.freeze(outline) :: any
end
function Grid.Shape(id: GridId): Outline
	return outlines[id]
end

-- The floors above each other (STOREYS.md), from below: a cavern and its storeys, open or not, for any of them. Of every
-- other grid itself alone. Do not write into it.
local stacks: { [GridId]: { GridId } } = {}
for _, id in IDS do -- in their order a cavern comes before its storeys, and the lower storey before the higher
	local over = shapes[id].Over
	if over == nil then
		stacks[id] = { id }
	else
		table.insert(stacks[over], id)
		stacks[id] = stacks[over]
	end
end
for _, id in IDS do
	if shapes[id].Over == nil then
		table.freeze(stacks[id])
	end
end
function Grid.Storeys(id: GridId): { GridId }
	return stacks[id]
end

-- How high a floor lies over its cavern's, in cells; 0 for everything that is no storey
function Grid.HighOf(id: GridId): number
	return shapes[id].High
end

-- The storey whose stairs start on this cell, open or not: until it is open the cell is ground like any other.
function Grid.StairsAt(id: GridId, cell: number): GridId?
	return shapes[id].Stairs[cell]
end

-- Whether this cell of a storey is where its own stairs come up (their way's cell among them), or the landing beside it
function Grid.IsWell(id: GridId, cell: number): boolean
	return shapes[id].Well[cell] == true
end

function Grid.IsLanding(id: GridId, cell: number): boolean
	return shapes[id].Landing[cell] == true
end

function Grid.Count(id: GridId): number
	return shapes[id].Count
end

-- For places inside the grid; see Grid.Within
function Grid.Cell(id: GridId, column: number, row: number): number
	return (row - 1) * shapes[id].Columns + column
end

function Grid.At(id: GridId, cell: number): (number, number)
	local columns = shapes[id].Columns
	return (cell - 1) % columns + 1, (cell - 1) // columns + 1
end

function Grid.Within(id: GridId, column: number, row: number): boolean
	local shape = shapes[id]
	return column >= 1 and column <= shape.Columns and row >= 1 and row <= shape.Rows
end

-- Whether a client's words name a grid and one of its cells
function Grid.IsCell(id: any, cell: any): boolean
	local shape = if type(id) == "string" then shapes[id :: GridId] else nil
	return shape ~= nil and type(cell) == "number" and cell % 1 == 0 and cell >= 1 and cell <= shape.Count
end

function Grid.Start(id: GridId): string
	return shapes[id].Start
end

-- The land of a new golem
function Grid.NewLand(): { [GridId]: { Cells: string, Found: string, Rock: string? } }
	local land: { [GridId]: { Cells: string, Found: string, Rock: string? } } = {}
	for _, id in IDS do
		land[id] = { Cells = shapes[id].Start, Found = shapes[id].Searched }
	end
	return land
end

-- `Found` of a new golem's land: in caves and caverns "1" for every cell that is open from birth, "0" for rock that
-- nobody has looked into yet. On a deck or a storey it means nothing and is the start itself.
function Grid.Searched(id: GridId): string
	return shapes[id].Searched
end

function Grid.IsHeart(id: GridId, cell: number): boolean
	return shapes[id].Heart[cell] == true
end

function Grid.IsWay(id: GridId, cell: number): boolean
	return shapes[id].Ways[cell] ~= nil
end

-- Where a way leads
function Grid.WayTo(id: GridId, cell: number): Spot?
	return shapes[id].Ways[cell]
end

-- The two ends of a bridge or stairs, whether it is built or not
function Grid.LinkEnds(link: string): (Spot, Spot)
	local ends = linkEnds[link]
	return { Grid = ends[1].Grid, Cell = ends[1].Cell }, { Grid = ends[2].Grid, Cell = ends[2].Cell }
end

-- The link that ends in a cell, if the state has built it
function Grid.LinkAt(state: State, id: GridId, cell: number): string?
	local link = endAt[nodeAt(shapes[id], cell)]
	return if link and state.Links and (state.Links[link] or 0) > 0 then link else nil
end

function Grid.Set(cells: string, cell: number, character: string): string
	return string.sub(cells, 1, cell - 1) .. character .. string.sub(cells, cell + 1)
end

-- The character a tool leaves in a cell. Clear leaves free ground on a deck, but a dug cell in a cave: name the grid for that.
-- In a cavern Dig, Floor and Clear leave open floor; where a spring feeds a pool, and for Clear on a storey, ask Grid.Paints.
function Grid.Leaves(tool: Tool, id: GridId?): string
	if id and (shapes[id].Cavern or shapes[id].Over) and (tool == "Dig" or tool == "Floor") then
		return "."
	end
	return if tool == "Clear" and id and not shapes[id].Deck then "1" else LEAVES[tool]
end

-- Where a found spring keeps a pool in a cavern (INNER.md): Shared/Inner tells, because it knows the places.
local feeds: ((state: State, id: GridId, cell: number) -> boolean)? = nil
function Grid.Springs(ask: (state: State, id: GridId, cell: number) -> boolean)
	feeds = ask
end

-- Why a building of this kind has too little room under the ceiling of a cavern or the next floor; nil when it has enough.
-- Shared/Carve tells, because it knows the ceilings (CARVING.md).
local roofs: ((state: State, id: GridId, kind: string, plot: number, turn: number) -> string?)? = nil
function Grid.Roofs(ask: (state: State, id: GridId, kind: string, plot: number, turn: number) -> string?)
	roofs = ask
end

-- Whether a storey can have a floor in this cell, by the ceiling and by what stands below; if not, why. Shared/Carve tells.
local planks: ((state: State, id: GridId, cell: number) -> (boolean, string?))? = nil
function Grid.Planks(ask: (state: State, id: GridId, cell: number) -> (boolean, string?))
	planks = ask
end
local function mayFloor(state: State, id: GridId, cell: number): (boolean, string?)
	local ask = planks
	if ask then
		return ask(state, id, cell)
	end
	return false, nil
end

-- Whether a spring feeds this cell of a cavern: dug, it is a pool; with a timber floor over it, Clear gives the pool back.
function Grid.IsFed(state: State, id: GridId, cell: number): boolean
	return shapes[id].Cavern and feeds ~= nil and feeds(state, id, cell)
end

-- The character a stroke that Grid.CanPaint allows leaves in this very cell: as Grid.Leaves, but in a cavern a pool
-- where a spring feeds the cell that is dug or cleared, and on a storey nothing where floor is cleared.
function Grid.Paints(state: State, id: GridId, cell: number, tool: Tool): string
	if shapes[id].Over and tool == "Clear" then
		-- A road back to floor, and floor away again
		local land = state.Land[id]
		return if string.byte(if land then land.Cells else shapes[id].Start, cell) == ROAD then "." else "x"
	elseif (tool == "Dig" or tool == "Clear") and Grid.IsFed(state, id, cell) then
		local land = state.Land[id]
		local now = string.byte(if land then land.Cells else shapes[id].Start, cell)
		if now == ROCK or now == FREE then
			return "w"
		end
	end
	return Grid.Leaves(tool, id)
end

-- Whether a cell of a cave is open, with a floor or without. Of a cavern's cells: whether it is not rock.
function Grid.IsDug(cells: string, cell: number): boolean
	local now = string.byte(cells, cell)
	return now == DUG or now == FLOOR or (CAVERNS and (now == FREE or now == ROAD or now == WATER))
end

-- Whether saved cells can be this grid: length, characters, ways, heart and missing ground
function Grid.Valid(id: GridId, cells: any): boolean
	local shape = shapes[id]
	if type(cells) ~= "string" or #cells ~= shape.Count then
		return false
	end
	local pattern = if shape.Over
		then "^[%.rx]+$"
		elseif shape.Cavern then "^[0%.rwx]+$"
		elseif shape.Deck then "^[%.rw#x]+$"
		else "^[012]+$"
	if string.match(cells, pattern) == nil then
		return false
	end
	for cell in shape.Ways do
		if string.byte(cells, cell) ~= (if shape.Deck then ROAD else DUG) then
			return false
		end
	end
	for cell in shape.Heart do
		if string.byte(cells, cell) ~= (if shape.Cavern then FREE else DUG) then
			return false
		end
	end
	if shape.Over then
		local heart = shapes[shape.Over].Heart
		for cell in shape.Landing do
			if string.byte(cells, cell) == NOTHING then
				return false
			end
		end
		for _, none in { heart, shape.Well } do
			for cell in none do
				if string.byte(cells, cell) ~= NOTHING and not shape.Ways[cell] then
					return false
				end
			end
		end
	elseif shape.Deck then
		for cell = 1, shape.Count do
			if (string.byte(cells, cell) == NOTHING) ~= (string.byte(shape.Start, cell) == NOTHING) then
				return false
			end
		end
	end
	return true
end

-- Places in body units -------------------------------------------------------------------------------------------

-- Which step of a terraced deck a row is on, from 0
function Grid.Shelf(id: GridId, row: number): number
	local shelf = GridConfig.Grids[id].Shelf
	return if shelf then (row - 1) // shelf.Rows else 0
end

-- Hills are the caps of flattened balls, a little wider than what shows of them: one part draws one of them.
-- Middle: its height over the ground. Index: which of GridConfig.Hills.
export type Mound = { Column: number, Row: number, Size: Vector3, Middle: number, Rocky: boolean, Index: number }
type Cap = { Wider: number, Taller: number } -- Taller: half the ball's height, in heights of what shows
local function cap(wider: number): Cap
	return { Wider = wider, Taller = 1 / (1 - math.sqrt(1 - 1 / wider ^ 2)) }
end
local GENTLE, ROCKY = cap(GridConfig.HillWider.Gentle), cap(GridConfig.HillWider.Rocky)

function Grid.Mounds(id: GridId): { Mound }
	local mounds: { Mound } = {}
	for index, hill in GridConfig.Hills[id] or {} do
		local shape = if hill.Rocky then ROCKY else GENTLE
		local half = hill.Up * shape.Taller
		table.insert(mounds, {
			Column = hill.Column,
			Row = hill.Row,
			Size = Vector3.new(hill.Wide * 2 * shape.Wider * CELL, half * 2, hill.Deep * 2 * shape.Wider * CELL),
			Middle = hill.Up - half,
			Rocky = hill.Rocky == true,
			Index = index,
		})
	end
	return mounds
end

-- Mountains (GridConfig.Mountains): smooth slopes. A tier says between which two outlines a cell's middle lies, for planning
-- (Sim/LotFinder); the ground itself has no steps. Found out once per grid.
local POWER = GridConfig.MountainPower
local tiers: { [GridId]: { number } } = {} -- cell → tier, 0 for the flat ground
local ups: { [GridId]: { number } } = {} -- cell → height of its middle over the flat ground
local FOOT = 2 -- cells in which a mountain's foot runs out, and its summit rounds off
local PAD = 2 -- how often the slopes are rounded, a cell further each time

-- How far, in cells, a mountain's outlines reach beyond their ellipse at an angle (math.atan2(z, x) from the tier's own
-- middle), for a tier that swings fully. Higher tiers see the spurs turned a little: `index` counts from the foot.
function Grid.Spur(id: GridId, angle: number, index: number): number
	local mountain = GridConfig.Mountains[id]
	if mountain == nil then
		return 0
	end
	if mountain.Mirror then
		angle = math.pi - angle
	end
	local far = 0
	for _, wave in mountain.Waves do
		far += wave.Size * math.sin(wave.Count * angle + wave.Turn + mountain.Twist * index)
	end
	return far
end

-- How far a place (cells from the mountain's middle) lies inside a tier's outline, in cells; below 0 outside
local function inside(id: GridId, mountain: GridConfig.Mountain, index: number, x: number, z: number): number
	local tier = mountain.Tiers[index]
	x -= if mountain.Mirror then -tier.X else tier.X
	z -= tier.Z
	local spur = Grid.Spur(id, math.atan2(z, x), index) * tier.Swing
	local far = (math.abs(x) / (tier.Wide + spur)) ^ POWER + (math.abs(z) / (tier.Deep + spur)) ^ POWER
	return (1 - far ^ (1 / POWER)) * (math.min(tier.Wide, tier.Deep) + spur)
end

-- The slope before it is rounded: half way between two tiers' heights on the outline between them, straight in between
local function slope(id: GridId, mountain: GridConfig.Mountain, x: number, z: number): (number, number)
	local list = mountain.Tiers
	local index = 0
	while index < #list and inside(id, mountain, index + 1, x, z) >= 0 do
		index += 1
	end
	local function up(tier: number): number
		return if tier < 1 then 0 else list[math.min(tier, #list)].Up
	end
	-- The height on the outline of a tier: level ground reaches right up to both of its outlines
	local function brim(tier: number): number
		local below, here = list[tier - 1], list[tier]
		if here and here.Level then
			return here.Up
		elseif below and below.Level then
			return below.Up
		end
		return (up(tier - 1) + up(tier)) / 2
	end
	local low, high = brim(index), if index == #list then up(index) else brim(index + 1)
	-- From the outline behind to the one ahead. The foot runs out, and the summit rounds off, over FOOT cells.
	local behind = if index > 0 then inside(id, mountain, index, x, z) else FOOT
	local ahead = if index < #list then -inside(id, mountain, index + 1, x, z) else FOOT
	if index == 0 then
		behind = math.max(0, FOOT - ahead)
	elseif index == #list then
		ahead = math.max(0, FOOT - behind)
	end
	return index, low + (high - low) * behind / math.max(behind + ahead, 1e-6)
end

local function tiersOf(id: GridId): ({ number }, { number })
	local known = tiers[id]
	if known == nil then
		local shape, mountain = shapes[id], GridConfig.Mountains[id]
		local fresh, high = table.create(shape.Count, 0), table.create(shape.Count, 0)
		if mountain and shape.Deck then
			-- With PAD cells more on every side, so that rounding needs no special case at the rim
			local wide, deep = shape.Columns + 2 * PAD, shape.Rows + 2 * PAD
			local rough = table.create(wide * deep, 0)
			local held = table.create(wide * deep, false) -- level ground stays as it is, the slopes run up to it
			for index = 1, wide * deep do
				local column, row = (index - 1) % wide + 1 - PAD, (index - 1) // wide + 1 - PAD
				local tier, up = slope(id, mountain, column - mountain.Column, row - mountain.Row)
				local at = mountain.Tiers[tier]
				held[index] = at ~= nil and at.Level == true
				rough[index] = if held[index] then at.Up else up
				if column >= 1 and column <= shape.Columns and row >= 1 and row <= shape.Rows then
					local cell = (row - 1) * shape.Columns + column
					fresh[cell] = if string.byte(shape.Start, cell) == NOTHING then 0 else tier
				end
			end
			for _ = 1, PAD do
				local round = table.clone(rough)
				for row = 1, deep - 2 do
					for column = 2, wide - 1 do
						local at = row * wide + column
						if held[at] then
							continue
						end
						local sides = rough[at - 1] + rough[at + 1] + rough[at - wide] + rough[at + wide]
						local corners = rough[at - wide - 1]
							+ rough[at - wide + 1]
							+ rough[at + wide - 1]
							+ rough[at + wide + 1]
						round[at] = (4 * rough[at] + 2 * sides + corners) / 16
					end
				end
				rough = round
			end
			for cell = 1, shape.Count do
				local column, row = (cell - 1) % shape.Columns, (cell - 1) // shape.Columns
				high[cell] = rough[(row + PAD) * wide + column + PAD + 1]
			end
		end
		tiers[id], ups[id], known = fresh, high, fresh
	end
	return known :: { number }, ups[id]
end

-- Between which outlines of its mountain a cell lies: 0 for the flat ground, also in caves and on decks without a mountain
function Grid.Tier(id: GridId, cell: number): number
	return (tiersOf(id))[cell] or 0
end

-- How high a place on a deck lies over its flat ground, in body units; also between the middles of cells. 0 in caves.
-- Between the middles of cells a mountain's ground runs straight, across and along (bilinear): its mesh has a corner there.
function Grid.Rise(id: GridId, column: number, row: number): number
	if GridConfig.Mountains[id] then
		local shape = shapes[id]
		local columns = shape.Columns
		local _, high = tiersOf(id)
		column = math.clamp(column, 1, columns)
		row = math.clamp(row, 1, shape.Rows)
		local c, r = math.min(math.floor(column), columns - 1), math.min(math.floor(row), shape.Rows - 1)
		local x, z = column - c, row - r
		local at = (r - 1) * columns + c
		return (high[at] * (1 - x) + high[at + 1] * x) * (1 - z)
			+ (high[at + columns] * (1 - x) + high[at + columns + 1] * x) * z
	end
	return math.max(0, Grid.Skin(id, column, row))
end

-- The same for the smooth hills alone, but goes on below the flat ground, where a hill's foot would fill a river bed.
-- Far from any hill, and everywhere on a mountain: -1.
function Grid.Skin(id: GridId, column: number, row: number): number
	local most = -1
	for _, hill in GridConfig.Hills[id] or {} do
		local shape = if hill.Rocky then ROCKY else GENTLE
		local x, z = (column - hill.Column) / hill.Wide, (row - hill.Row) / hill.Deep
		local far = (x * x + z * z) / shape.Wider ^ 2
		if far < 1 then
			most = math.max(most, hill.Up * (1 - shape.Taller * (1 - math.sqrt(1 - far))))
		end
	end
	return most
end

-- Whether a cell of a deck lies on one of the Back's hills, or on the foot of one: water can't be painted there, and what
-- was painted before that rule runs down the slope. Asked anywhere in the cell, not only in its middle. Never on a
-- mountain, where water may lie anywhere: down the slope it is a slanting stream, along the crown's level ring a moat.
local onHill: { [GridId]: { [number]: boolean } } = {}
function Grid.OnHill(id: GridId, cell: number): boolean
	local known = onHill[id]
	if known == nil then
		local fresh: { [number]: boolean } = {}
		local config = GridConfig.Grids[id]
		if GridConfig.Hills[id] then
			for row = 1, config.Rows do
				for column = 1, config.Columns do
					local highest = -1
					for x = -0.5, 0.5, 0.5 do
						for z = -0.5, 0.5, 0.5 do
							highest = math.max(highest, Grid.Skin(id, column + x, row + z))
						end
					end
					if highest > GridConfig.HillFoot then
						fresh[(row - 1) * config.Columns + column] = true
					end
				end
			end
		end
		onHill[id], known = fresh, fresh
	end
	return (known :: { [number]: boolean })[cell] == true
end

-- The same as Grid.Meets on a mountain, and exact. Between two lines through the middles of cells its ground is bilinear, so
-- over a straight way its height is a parabola there: three looks at it tell where the ray comes through. Beside the deck
-- the ground goes on as high as its rim, so that a stroke can leave the grid and come back without a jump.
local function meetsMountain(id: GridId, from: Vector3, along: Vector3, first: number, last: number): number
	local config = GridConfig.Grids[id]
	local column = (from.X - config.Center.X) / CELL + (config.Columns + 1) / 2
	local row = (from.Z - config.Center.Z) / CELL + (config.Rows + 1) / 2
	local across, back = along.X / CELL, along.Z / CELL -- cells for each unit of the way
	-- How high the ray is over the ground after `far`
	local function over(far: number): number
		return from.Y + along.Y * far - config.Center.Y - Grid.Rise(id, column + across * far, row + back * far)
	end
	-- The line that the ray crosses next in one direction, and how far on; none beside the deck
	local function crossing(at: number, speed: number, most: number): (number, number)
		if speed == 0 then
			return 0, math.huge
		end
		local now = at + speed * first
		local line = if speed > 0 then math.max(1, math.floor(now) + 1) else math.min(most, math.ceil(now) - 1)
		return line, if line < 1 or line > most then math.huge else (line - at) / speed
	end
	local lineX, nextX = crossing(column, across, config.Columns)
	local lineZ, nextZ = crossing(row, back, config.Rows)
	local before, high = first, over(first)
	if high <= TOUCH then
		return first
	end
	while before < last do
		local far = math.min(nextX, nextZ, last)
		local low = over(far)
		local middle = over((before + far) / 2)
		-- high + b * t + a * t * t, with t = 0..1 on this stretch. It may also dip into a brow and come out again
		local a, b = 2 * (high - 2 * middle + low), 4 * middle - 3 * high - low
		local inner = b * b - 4 * a * high
		if low <= TOUCH or (b < 0 and b > -2 * a and inner >= 0) then
			local root = math.sqrt(math.max(0, inner))
			local t = if b < 0 then 2 * high / (root - b) else (-b - root) / (2 * a)
			return before + (far - before) * math.clamp(t, 0, 1)
		end
		if nextX <= far then
			lineX += math.sign(across)
			nextX = if lineX < 1 or lineX > config.Columns then math.huge else (lineX - column) / across
		end
		if nextZ <= far then
			lineZ += math.sign(back)
			nextZ = if lineZ < 1 or lineZ > config.Rows then math.huge else (lineZ - row) / back
		end
		before, high = far, low
	end
	return last
end

-- How far along a ray that points down it meets the ground of a deck, hills included: on level ground where it meets the
-- plane. The ray is given from the centre of the deck's BodyPart, in body units; `terrace` counts from 0 at the top. What
-- comes back is not above 0 when the ground lies behind the ray, or when the ray begins under it.
local tallest: { [GridId]: number } = {}
function Grid.Meets(id: GridId, from: Vector3, along: Vector3, terrace: number): number
	local config = GridConfig.Grids[id]
	local shelf = config.Shelf
	local ground = config.Center.Y - (if shelf then shelf.Drop * terrace else 0)
	local flat = (ground - from.Y) / along.Y
	local hills, mountain = GridConfig.Hills[id], GridConfig.Mountains[id]
	if (hills == nil and mountain == nil) or flat <= 0 or along.Y >= 0 then
		return flat
	end
	local high = tallest[id]
	if high == nil then
		high = if mountain then mountain.Tiers[#mountain.Tiers].Up else 0
		for _, hill in hills or {} do
			high = math.max(high, hill.Up)
		end
		tallest[id] = high
	end
	-- From where it comes as low as the highest ground
	local first = math.max(0, flat + high / along.Y)
	if mountain then
		return meetsMountain(id, from, along, first, flat)
	end
	local rows = if shelf then math.min(shelf.Rows, config.Rows - terrace * shelf.Rows) else config.Rows
	local firstRow = if shelf then terrace * shelf.Rows else 0
	local front = config.Center.Z
		- config.Rows * CELL / 2
		+ (if shelf then terrace * (shelf.Rows * CELL + shelf.Out) else 0)
	local function over(far: number): number
		local row = (from.Z + along.Z * far - front) / CELL + 0.5
		if row < 0.5 or row > rows + 0.5 then
			return from.Y + along.Y * far - ground -- another terrace's hills are not here
		end
		local column = (from.X + along.X * far - config.Center.X) / CELL + config.Columns / 2 + 0.5
		return from.Y + along.Y * far - ground - Grid.Rise(id, column, firstRow + row)
	end
	-- In steps of a quarter of a cell
	local pace = math.sqrt(along.X * along.X + along.Y * along.Y + along.Z * along.Z)
	local count = math.clamp(math.ceil((flat - first) * pace / (CELL / 4)), 1, 96)
	local before = first
	for index = 1, count do
		local far = first + (flat - first) * index / count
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
	return flat
end

-- The middle of a cell's floor, on its hill if there is one, from the centre of the grid's BodyPart.
-- A cavern is not on the body: its cells lie on a flat floor around the cavern's own middle, Y = 0, in body units, row 1
-- at the front (-Z). Whoever draws it puts that floor where the cavern is (CAVERNS.md). A storey's cells lie straight over
-- those of its cavern, Grid.HighOf cells higher.
function Grid.Place(id: GridId, cell: number): Vector3
	local config, shape = GridConfig.Grids[id], shapes[id]
	local column, row = (cell - 1) % shape.Columns + 1, (cell - 1) // shape.Columns + 1
	if shape.Cavern or shape.Over then
		return Vector3.new(
			(column - (shape.Columns + 1) / 2) * CELL,
			shape.High * CELL,
			(row - (shape.Rows + 1) / 2) * CELL
		)
	end
	local x = config.Center.X + (column - (shape.Columns + 1) / 2) * CELL
	if not shape.Deck then
		return Vector3.new(x, config.Center.Y + (row - 1) * CELL, config.Center.Z)
	end
	local step, shelf = Grid.Shelf(id, row), config.Shelf
	return Vector3.new(
		x,
		config.Center.Y - (if shelf then shelf.Drop * step else 0) + Grid.Rise(id, column, row),
		config.Center.Z + (row - (shape.Rows + 1) / 2) * CELL + (if shelf then shelf.Out * step else 0)
	)
end

-- How high the ground of a deck lies at any place on it, X and Z given as for Grid.Place; beside the deck as at its rim.
-- Feet, markers and planks that are not in the middle of a cell ask this.
function Grid.Ground(id: GridId, x: number, z: number): number
	local config = GridConfig.Grids[id]
	if shapes[id].Over then
		return shapes[id].High * CELL
	end
	local column = (x - config.Center.X) / CELL + (config.Columns + 1) / 2
	local row = (z - config.Center.Z) / CELL + (config.Rows + 1) / 2
	local shelf = config.Shelf
	if shelf == nil then
		return config.Center.Y + Grid.Rise(id, column, row)
	end
	local along, long = (row - 0.5) * CELL, shelf.Rows * CELL + shelf.Out
	local step = math.clamp(along // long, 0, math.ceil(config.Rows / shelf.Rows) - 1)
	row = step * shelf.Rows + math.clamp((along - step * long) / CELL + 0.5, 0.5, shelf.Rows + 0.5)
	return config.Center.Y - shelf.Drop * step + Grid.Rise(id, column, row)
end

-- The highest and the lowest cell under a building on a mountain, over the deck's flat ground: the heights of their middles
local function under(id: GridId, kind: string, plot: number, turn: number): (number, number)
	local _, high = tiersOf(id)
	local most, least = 0, math.huge
	for _, cell in Grid.Footprint(id, kind, plot, turn) do
		local rise: number = high[cell]
		most = math.max(most, rise)
		least = math.min(least, rise)
	end
	if least > most then
		most = high[plot] or 0 -- no ground there at all
		least = most
	end
	return most, least
end

-- Where a building stands, as Grid.Place tells it for its plot: on a mountain at the height of the HIGHEST cell under
-- it, over a slope on a base down to the lowest (Grid.Foot); elsewhere at the height of its middle cell. Use it wherever a
-- building is placed, drawn, hit, entered or ghosted.
function Grid.Stand(id: GridId, kind: string, plot: number, turn: number): Vector3
	local place = Grid.Place(id, plot)
	if GridConfig.Mountains[id] == nil or CityConfig[kind] == nil then
		return place
	end
	return Vector3.new(place.X, GridConfig.Grids[id].Center.Y + (under(id, kind, plot, turn)), place.Z)
end

-- How far the ground under a building falls below where it stands (Grid.Stand): the height its base needs. 0 on level
-- ground, and on ground that is as good as level (GridConfig.LevelWithin): there nobody would see a base.
function Grid.Foot(id: GridId, kind: string, plot: number, turn: number): number
	if GridConfig.Mountains[id] == nil or CityConfig[kind] == nil then
		return 0
	end
	local most, least = under(id, kind, plot, turn)
	return if most - least < GridConfig.LevelWithin then 0 else most - least
end

-- The cell at a place given as for Grid.Place: seen from the front for a cave, from above for a deck.
function Grid.CellAt(id: GridId, place: Vector3): number?
	local config, shape = GridConfig.Grids[id], shapes[id]
	if shape.Cavern or shape.Over then
		-- Seen from above, on the floor of Grid.Place; how high does not matter
		local across = math.floor(place.X / CELL + shape.Columns / 2) + 1
		local along = math.floor(place.Z / CELL + shape.Rows / 2) + 1
		if across < 1 or across > shape.Columns or along < 1 or along > shape.Rows then
			return nil
		end
		return (along - 1) * shape.Columns + across
	end
	local column = math.floor((place.X - config.Center.X) / CELL + shape.Columns / 2) + 1
	local row: number
	if shape.Deck then
		local along, shelf = place.Z - config.Center.Z + shape.Rows * CELL / 2, config.Shelf
		if shelf and shelf.Out > 0 then
			local long = shelf.Rows * CELL + shelf.Out
			local step = math.clamp(along // long, 0, math.ceil(shape.Rows / shelf.Rows) - 1)
			row = step * shelf.Rows + math.clamp(math.floor((along - step * long) / CELL) + 1, 1, shelf.Rows)
			if along < 0 or along > shape.Rows * CELL + shelf.Out * (math.ceil(shape.Rows / shelf.Rows) - 1) then
				return nil
			end
		else
			row = math.floor(along / CELL) + 1
		end
	else
		row = math.floor((place.Y - config.Center.Y) / CELL) + 1
	end
	if column < 1 or column > shape.Columns or row < 1 or row > shape.Rows then
		return nil
	end
	local cell = (row - 1) * shape.Columns + column
	return if string.byte(shape.Start, cell) == NOTHING then nil else cell
end

-- The room of a cave, from the centre of the BodyPart: its lowest and its highest corner.
-- Of a cavern: the room of its mouth on the body, which is the cave's.
function Grid.Room(id: GridId): (Vector3, Vector3)
	local config = GridConfig.Caves[id] or GridConfig.Grids[id]
	local center, wide = config.Center, config.Columns * CELL / 2
	return Vector3.new(center.X - wide, center.Y, center.Z - config.Depth / 2),
		Vector3.new(center.X + wide, center.Y + config.Rows * CELL, center.Z + config.Depth / 2)
end

-- Whether a stone of the golem that hangs on the cave's BodyPart must go when the cave opens: it is in the room or before
-- its opening. `at` from the BodyPart's centre, all in body units; see GridConfig.Shells.
function Grid.Hides(id: GridId, at: CFrame, size: Vector3): boolean
	local low, high = Grid.Room(id)
	local graze, ahead = Vector3.new(GRAZE, GRAZE, GRAZE), Vector3.new(0, 0, AHEAD)
	low += graze
	high -= graze
	if GridConfig.Grids[id].Faces == "Back" then
		high += ahead
	else
		low -= ahead
	end
	-- Two boxes are apart if they are so along the sides of one of them
	local half, room = size / 2, (high - low) / 2
	local off = at.Position - (low + high) / 2
	local x, y, z = at.RightVector, at.UpVector, at.LookVector
	local reach = Vector3.new(
		math.abs(x.X) * half.X + math.abs(y.X) * half.Y + math.abs(z.X) * half.Z,
		math.abs(x.Y) * half.X + math.abs(y.Y) * half.Y + math.abs(z.Y) * half.Z,
		math.abs(x.Z) * half.X + math.abs(y.Z) * half.Y + math.abs(z.Z) * half.Z
	)
	if
		math.abs(off.X) >= room.X + reach.X
		or math.abs(off.Y) >= room.Y + reach.Y
		or math.abs(off.Z) >= room.Z + reach.Z
	then
		return false
	end
	for _, side in { { x, half.X }, { y, half.Y }, { z, half.Z } } do
		local axis, long = side[1] :: Vector3, side[2] :: number
		local across = math.abs(axis.X) * room.X + math.abs(axis.Y) * room.Y + math.abs(axis.Z) * room.Z
		if math.abs(off:Dot(axis)) >= long + across then
			return false
		end
	end
	return true
end

export type Piece = { At: CFrame, Size: Vector3 }

-- What is left of a stone that Grid.Hides takes away: blocks behind the room (before it in the skull), so that the limb looks
-- the same from the other side. `shape` as in GolemShape. An upright cylinder leaves an edged pile, small round things nothing.
function Grid.Cut(id: GridId, at: CFrame, size: Vector3, shape: string): { Piece }
	local low, high = Grid.Room(id)
	-- `into` points along Z from what stays to the room, `edge` is the room's far wall along it
	local into = if GridConfig.Grids[id].Faces == "Back" then 1 else -1
	local edge = if into > 0 then low.Z else -high.Z
	local pieces: { Piece } = {}
	if shape == "Cylinder" and math.abs(at.RightVector.Y) > 0.95 then
		local radius = math.min(size.Y, size.Z) / 2
		for _, share in PILE do
			local far = into * at.Position.Z - radius * share
			local long = edge - far
			if long > CRUMB then
				local wide = 2 * radius * math.sqrt(1 - share * share)
				local middle = Vector3.new(at.Position.X, at.Position.Y, into * (far + long / 2))
				table.insert(pieces, { At = CFrame.new(middle), Size = Vector3.new(wide, size.X, long) })
			end
		end
	elseif shape == "Block" and math.abs(at.LookVector.Z) > 0.85 then
		local toRoom = at.LookVector * (if at.LookVector.Z * into > 0 then 1 else -1)
		local far = at.Position - toRoom * (size.Z / 2)
		local tilt = (math.abs(at.RightVector.Z) * size.X + math.abs(at.UpVector.Z) * size.Y) / 2
		local long = math.min(size.Z, (edge - into * far.Z - tilt) / math.abs(toRoom.Z))
		if long > CRUMB then
			table.insert(pieces, {
				At = at.Rotation + (far + toRoom * (long / 2)),
				Size = Vector3.new(size.X, size.Y, long),
			})
		end
	end
	return pieces
end

-- Which way a front door looks. On a deck turn 0 looks to the golem's front and each turn is a quarter to the left, as
-- CFrame.Angles(0, math.rad(90) * turn, 0) does it.
function Grid.Facing(id: GridId, turn: number): Vector3
	local config = GridConfig.Grids[id]
	if config.Kind == "Cave" then
		return Vector3.new(0, 0, if config.Faces == "Back" then 1 else -1)
	end
	local quarter = turn % 4
	return Vector3.new(
		if quarter == 1 then -1 elseif quarter == 3 then 1 else 0,
		0,
		if quarter == 0 then -1 elseif quarter == 2 then 1 else 0
	)
end

-- Where a cell's floor is in the world right now, looking as Grid.Facing does; nil while the body part is missing.
-- With a `kind`: where a building of that kind with its plot in that cell stands (Grid.Stand).
function Grid.Look(host: Instance, id: GridId, cell: number, turn: number?, kind: string?): CFrame?
	local held = GridConfig.Grids[id].BodyPart
	local attribute = host:GetAttribute("BodyScale")
	local scale = if type(attribute) == "number" and attribute > 0 then attribute else 1
	local facing = Grid.Facing(id, turn or 0)
	local place = if kind then Grid.Stand(id, kind, cell, turn or 0) else Grid.Place(id, cell)
	local spot = CFrame.new(place * scale) * CFrame.Angles(0, math.atan2(-facing.X, -facing.Z), 0)
	local part = host:FindFirstChild(held)
	if part and part:IsA("BasePart") then
		return part.CFrame * spot
	end
	-- Rivals have one part for a whole limb. Loaded only here, because everything else must run without Roblox
	local side = if string.sub(held, 1, 4) == "Left" then "Left" else "Right"
	local limb = if string.find(held, "Arm")
		then side .. "Arm"
		elseif string.find(held, "Leg") then side .. "Leg"
		else nil
	local whole = if limb then host:FindFirstChild(limb) else nil
	if limb and whole and whole:IsA("BasePart") then
		local offset = require(script.Parent.Golem).InLimb(limb, held)
		return whole.CFrame * (offset.Rotation + offset.Position * scale) * spot
	end
	return nil
end

-- Buildings ------------------------------------------------------------------------------------------------------

-- First and last column, first and last row; may lie outside the grid.
local function bounds(shape: Shape, kind: string, plot: number, turn: number): (number, number, number, number)
	local column, row = (plot - 1) % shape.Columns + 1, (plot - 1) // shape.Columns + 1
	local config = CityConfig[kind]
	local fit = config.Fit
	if shape.Deck then
		local wide, deep = (fit.W - 1) // 2, (fit.D - 1) // 2
		if turn % 2 == 1 then
			wide, deep = deep, wide
		end
		return column - wide, column + wide, row - deep, row + deep
	end
	local reach = (fit.W - 1) // 2
	if config.Hangs then
		return column - reach, column + reach, row - fit.H + 1, row
	end
	return column - reach, column + reach, row, row + fit.H - 1
end

local function list(shape: Shape, left: number, right: number, bottom: number, top: number): { number }
	local cells: { number } = {}
	for row = math.max(1, bottom), math.min(shape.Rows, top) do
		for column = math.max(1, left), math.min(shape.Columns, right) do
			table.insert(cells, (row - 1) * shape.Columns + column)
		end
	end
	return cells
end

-- The cells a building takes; those outside the grid are left out.
function Grid.Footprint(id: GridId, kind: string, plot: number, turn: number): { number }
	local shape = shapes[id]
	return list(shape, bounds(shape, kind, plot, turn))
end

-- The row of cells before a building's front door. In a cave people stand before its lowest row, so that row itself.
function Grid.Front(id: GridId, kind: string, plot: number, turn: number): { number }
	local shape = shapes[id]
	local left, right, bottom, top = bounds(shape, kind, plot, turn)
	if not shape.Deck then
		return list(shape, left, right, bottom, bottom)
	end
	local quarter = turn % 4
	if quarter == 0 then
		return list(shape, left, right, bottom - 1, bottom - 1)
	elseif quarter == 1 then
		return list(shape, left - 1, left - 1, bottom, top)
	elseif quarter == 2 then
		return list(shape, left, right, top + 1, top + 1)
	end
	return list(shape, right + 1, right + 1, bottom, top)
end

-- Where a building meets the road: any cell that touches it, at its corners too, whichever way its door faces. Those before
-- its door come first. In a cave its own cells, and a gate also has the road that runs through it.
function Grid.Doors(id: GridId, kind: string, plot: number, turn: number): { number }
	local shape = shapes[id]
	local left, right, bottom, top = bounds(shape, kind, plot, turn)
	if not shape.Deck then
		return list(shape, left, right, bottom, top)
	end
	local cells = Grid.Front(id, kind, plot, turn)
	local function add(more: { number })
		table.move(more, 1, #more, #cells + 1, cells)
	end
	local quarter = turn % 4
	if quarter ~= 0 then
		add(list(shape, left, right, bottom - 1, bottom - 1))
	end
	if quarter ~= 1 then
		add(list(shape, left - 1, left - 1, bottom, top))
	end
	if quarter ~= 2 then
		add(list(shape, left, right, top + 1, top + 1))
	end
	if quarter ~= 3 then
		add(list(shape, right + 1, right + 1, bottom, top))
	end
	for _, row in { bottom - 1, top + 1 } do
		add(list(shape, left - 1, left - 1, row, row))
		add(list(shape, right + 1, right + 1, row, row))
	end
	if kind == "Gatehouse" then
		add(list(shape, left, right, bottom, top))
	end
	return cells
end

-- Who stands on which cell
function Grid.Owner(id: GridId, buildings: { Building }): { [number]: Building }
	local owner: { [number]: Building } = {}
	local shape = shapes[id]
	for _, building in buildings do
		if building.Grid == id then
			for _, cell in list(shape, bounds(shape, building.Kind, building.Plot, building.Turn)) do
				owner[cell] = building
			end
		end
	end
	return owner
end

-- The building on a cell, if any. For many cells ask Grid.Owner.
function Grid.BuildingAt(id: GridId, buildings: { Building }, cell: number): Building?
	local shape = shapes[id]
	local column, row = (cell - 1) % shape.Columns + 1, (cell - 1) // shape.Columns + 1
	for _, building in buildings do
		if building.Grid == id then
			local left, right, bottom, top = bounds(shape, building.Kind, building.Plot, building.Turn)
			if column >= left and column <= right and row >= bottom and row <= top then
				return building
			end
		end
	end
	return nil
end

local function cellsOf(state: State, id: GridId): string
	local land = state.Land[id]
	return if land then land.Cells else shapes[id].Start
end

local function isOpen(state: State, id: GridId): boolean
	if state.Open == nil then
		return shapes[id].Over == nil
	end
	return state.Open[id] == true
end

-- Whether a district is there for a golem on which so many people have lived at most, with so much rock packed on (key of
-- MassConfig.Parts → level). Storeys never are: their stairs open them.
-- The land from which steps lead to the first shelf of a part opens with that shelf: nobody could get there otherwise
local shelfFrom: { [GridId]: GridId } = {}
for _, link in LinkConfig.Links do
	if link.Own and GridConfig.Grids[link.A].Pack == nil then
		shelfFrom[link.A] = link.B
	end
end

function Grid.Earned(id: GridId, people: number, mass: { [string]: number }?): boolean
	local config = GridConfig.Grids[id]
	if config.Pack then
		return mass ~= nil and (mass[config.Pack.Part] or 0) >= config.Pack.Level
	end
	if config.Storey then
		return false
	end
	local shelf = shelfFrom[id]
	return people >= config.People or (shelf ~= nil and Grid.Earned(shelf, people, mass))
end

local function closed(id: GridId): string
	local config = GridConfig.Grids[id]
	if config.Over then
		return "Build the stairs up there first."
	elseif config.Pack then
		local part = MassConfig.Parts[config.Pack.Part]
		return `The {config.Name} opens when your {string.lower(part.Name)} has rock of level {config.Pack.Level}.`
	end
	return `The {config.Name} opens when {config.People} people live here.`
end

Grid.Closed = closed

-- The lowest open storey that has a floor right over this cell of a cavern or of a storey below it; nil when there is none
function Grid.FloorOver(state: State, id: GridId, cell: number): GridId?
	if not CAVERNS then
		return nil
	end
	local high = shapes[id].High
	for _, other in stacks[id] do
		if
			shapes[other].High > high
			and isOpen(state, other)
			and string.byte(cellsOf(state, other), cell) ~= NOTHING
		then
			return other
		end
	end
	return nil
end

-- Whether stairs stand on this cell: those of a storey that is open
local function hasStairs(state: State, shape: Shape, cell: number): boolean
	local up = shape.Stairs[cell]
	return up ~= nil and isOpen(state, up)
end
local STAIRS = "The stairs stand there."

-- Whether a link can be built: both its towns are open and nothing stands where it ends; if not, why.
function Grid.CanLink(state: State, link: string): (boolean, string?)
	local ends = linkEnds[link]
	if ends == nil then
		return false, nil
	end
	for _, place in ends do
		if not isOpen(state, place.Grid) then
			return false, closed(place.Grid)
		end
		local standing = Grid.BuildingAt(place.Grid, state.Buildings, place.Cell)
		if standing then
			return false, `The {CityConfig[standing.Kind].Name} is in the way.`
		end
		local ground = string.byte(state.Land[place.Grid].Cells, place.Cell)
		if ground == WATER then
			return false, "It would end in the water."
		elseif ground == WALL then
			return false, "A wall stands where it would end."
		end
	end
	return true, nil
end

-- How many cells beside a building (not at its corners) hold this character: "w" for a dock, "r" for streets
function Grid.Beside(state: State, id: GridId, kind: string, plot: number, turn: number, character: string): number
	local shape, cells = shapes[id], cellsOf(state, id)
	local left, right, bottom, top = bounds(shape, kind, plot, turn)
	local wanted, count = string.byte(character), 0
	for _, side in
		{
			list(shape, left, right, bottom - 1, bottom - 1),
			list(shape, left, right, top + 1, top + 1),
			list(shape, left - 1, left - 1, bottom, top),
			list(shape, right + 1, right + 1, bottom, top),
		}
	do
		for _, cell in side do
			count += if string.byte(cells, cell) == wanted then 1 else 0
		end
	end
	return count
end

local function needsWater(kind: string): boolean
	local makes = CityConfig[kind].Makes
	return makes ~= nil and makes.From == "Water"
end

local function fitsDeck(shape: Shape, cells: string, kind: string, plot: number, turn: number): (boolean, string?)
	local left, right, bottom, top = bounds(shape, kind, plot, turn)
	if left < 1 or right > shape.Columns or bottom < 1 or top > shape.Rows then
		return false, "There is no ground there."
	elseif Grid.Shelf(shape.Id, bottom) ~= Grid.Shelf(shape.Id, top) then
		return false, "The ground is not level there."
	end
	local cavern = shape.Cavern
	for row = bottom, top do
		for column = left, right do
			local cell = (row - 1) * shape.Columns + column
			local ground = string.byte(cells, cell)
			if ground == NOTHING then
				return false, "There is no ground there."
			elseif ground == ROCK then
				return false, "Dig a bigger space for that."
			elseif shape.Ways[cell] then
				return false, "People need that way."
			elseif cavern and shape.Heart[cell] then
				return false, "Your heart needs that space."
			elseif kind == "Gatehouse" then
				if cell == plot then
					if ground ~= ROAD then
						return false, "A gate needs a road through its middle."
					end
				elseif ground ~= WALL and ground ~= FREE then
					return false, "Both sides of a gate stand on ground or wall."
				end
			elseif ground == WALL and kind == "Watchtower" then
				continue -- a tower may stand on the wall
			elseif ground == ROAD then
				return false, "A road runs there."
			elseif ground == WATER then
				return false, "Too wet to build."
			elseif ground == WALL then
				return false, "A wall stands there."
			end
		end
	end
	return true, nil
end

-- Whether one column of a building in a cave has something that holds it. A floor lies at the bottom of its cell, so it
-- holds what stands in that cell, and what hangs in the cell below. The edge of the grid is rock.
local function isHeld(shape: Shape, cells: string, column: number, bottom: number, top: number, hangs: boolean): boolean
	if hangs then
		return top >= shape.Rows or string.byte(cells, top * shape.Columns + column) ~= DUG
	end
	return bottom <= 1
		or string.byte(cells, (bottom - 2) * shape.Columns + column) == ROCK
		or string.byte(cells, (bottom - 1) * shape.Columns + column) == FLOOR
end

local function fitsCave(shape: Shape, cells: string, kind: string, plot: number): (boolean, string?)
	local left, right, bottom, top = bounds(shape, kind, plot, 0)
	if left < 1 or right > shape.Columns or bottom < 1 or top > shape.Rows then
		return false, "Dig a bigger space for that."
	end
	local hangs = CityConfig[kind].Hangs == true
	for row = bottom, top do
		for column = left, right do
			local cell = (row - 1) * shape.Columns + column
			local now = string.byte(cells, cell)
			if now == ROCK then
				return false, "Dig a bigger space for that."
			elseif now == FLOOR and row > bottom then
				return false, "A floor runs through there."
			elseif shape.Heart[cell] then
				return false, "Your heart needs that space."
			elseif shape.Ways[cell] then
				return false, "People need that way."
			end
		end
	end
	for column = left, right do
		if not isHeld(shape, cells, column, bottom, top, hangs) then
			return false, if hangs then "That has to hang from rock or a floor." else "It needs rock or a floor below."
		end
	end
	return true, nil
end

-- Whether a building fits with its middle in `plot`; if not, why. A road beside it is not asked for here: Grid.Reach
-- tells whether it is part of the town.
function Grid.Fits(state: State, id: GridId, kind: string, plot: number, turn: number): (boolean, string?)
	local shape, config = shapes[id], CityConfig[kind]
	if shape == nil or config == nil or not Grid.IsCell(id, plot) then
		return false, nil
	elseif not isOpen(state, id) then
		return false, closed(id)
	elseif config.Place == "Deck" and (shape.Cavern or shape.Over or not shape.Deck) then
		return false, "It needs the open sky."
	elseif shape.Over and StoreyConfig.Grounded[kind] then
		return false, "It needs solid ground. Build it on the cavern's own floor."
	elseif config.Place == "Cave" and shape.Deck and not shape.Cavern and not shape.Over then
		return false, "It needs rock around it."
	elseif GridConfig.Grids[id].Roof and GridConfig.TooTall[kind] then
		return false, "It is too tall to stand under the shelf above."
	end
	local cells = cellsOf(state, id)
	local fits, reason
	if shape.Deck then
		fits, reason = fitsDeck(shape, cells, kind, plot, turn)
	else
		fits, reason = fitsCave(shape, cells, kind, plot)
	end
	if not fits then
		return false, reason
	end
	if kind == "Gatehouse" and Grid.LinkAt(state, id, plot) then
		return false, "People need that way."
	end
	local left, right, bottom, top = bounds(shape, kind, plot, turn)
	if next(shape.Stairs) then
		for _, cell in list(shape, left, right, bottom, top) do
			if hasStairs(state, shape, cell) then
				return false, STAIRS
			end
		end
	end
	for _, building in state.Buildings do
		if building.Grid == id then
			local l, r, b, t = bounds(shape, building.Kind, building.Plot, building.Turn)
			if l <= right and r >= left and b <= top and t >= bottom then
				return false, "Something already stands there."
			end
		end
	end
	if shape.Deck and needsWater(kind) and Grid.Beside(state, id, kind, plot, turn, "w") == 0 then
		return false, "It needs water beside it."
	end
	local low = if (shape.Cavern or shape.Over) and roofs then roofs(state, id, kind, plot, turn) else nil
	return low == nil, low
end

-- The turn that puts the front door at a road, the given one if it does or if none does. Always 0 in a cave.
function Grid.BestTurn(state: State, id: GridId, kind: string, plot: number, turn: number): number
	if not shapes[id].Deck then
		return 0
	end
	local cells = cellsOf(state, id)
	local best, most = turn % 4, 0
	for more = 0, 3 do
		local try, count = (turn + more) % 4, 0
		for _, cell in Grid.Front(id, kind, plot, try) do
			count += if string.byte(cells, cell) == ROAD then 1 else 0
		end
		if count > most and (more == 0 or Grid.Fits(state, id, kind, plot, try)) then
			best, most = try, count
			if more == 0 then
				break
			end
		end
	end
	return best
end

-- Painting -------------------------------------------------------------------------------------------------------

local function holdsUp(building: Building): string
	return `That holds up the {CityConfig[building.Kind].Name}.`
end

-- Whether a cell is rock that may go. Whether people can get at it is a question of its own.
local function canGo(shape: Shape, cells: string, buildings: { Building }, cell: number): (boolean, string?)
	local columns = shape.Columns
	if string.byte(cells, cell) ~= ROCK then
		return false, nil
	end
	-- Not the ground under a house, unless it has a floor, nor the ceiling a lamp hangs from
	local above, below = cell + columns, cell - columns
	if above <= shape.Count and string.byte(cells, above) == DUG then
		local standing = Grid.BuildingAt(shape.Id, buildings, above)
		if standing and not CityConfig[standing.Kind].Hangs then
			return false, holdsUp(standing)
		end
	end
	if below >= 1 and string.byte(cells, below) ~= ROCK then
		local hanging = Grid.BuildingAt(shape.Id, buildings, below)
		if hanging and CityConfig[hanging.Kind].Hangs then
			return false, holdsUp(hanging)
		end
	end
	return true, nil
end

local function touchesDug(shape: Shape, cells: string, cell: number): boolean
	local columns = shape.Columns
	local column = (cell - 1) % columns + 1
	return (column > 1 and Grid.IsDug(cells, cell - 1))
		or (column < columns and Grid.IsDug(cells, cell + 1))
		or (cell > columns and Grid.IsDug(cells, cell - columns))
		or (cell + columns <= shape.Count and Grid.IsDug(cells, cell + columns))
end

-- Whether a floor may go into a dug cell: not through the middle of a building
local function canFloor(state: State, shape: Shape, cell: number): (boolean, string?)
	local standing = Grid.BuildingAt(shape.Id, state.Buildings, cell)
	if standing then
		local _, _, bottom = bounds(shape, standing.Kind, standing.Plot, standing.Turn)
		if (cell - 1) // shape.Columns + 1 > bottom then
			return false, `The {CityConfig[standing.Kind].Name} is in the way.`
		end
	end
	return true, nil
end

-- Whether a floor may be taken out: not while something needs it to stand on or to hang from
local function canUnfloor(state: State, shape: Shape, cells: string, cell: number): (boolean, string?)
	local column = (cell - 1) % shape.Columns + 1
	local without = Grid.Set(cells, cell, "1")
	for _, near in { cell, cell - shape.Columns } do
		local building = if near >= 1 then Grid.BuildingAt(shape.Id, state.Buildings, near) else nil
		if building then
			local _, _, bottom, top = bounds(shape, building.Kind, building.Plot, building.Turn)
			if not isHeld(shape, without, column, bottom, top, CityConfig[building.Kind].Hangs == true) then
				return false, holdsUp(building)
			end
		end
	end
	return true, nil
end

-- Why rock may not come back into a dug cell: it would wall in what lies behind. Filled in further down, where the roads
-- and tunnels are known.
local buries: (state: State, shape: Shape, cells: string, cell: number) -> string?

-- Caverns: the floor that diggers can walk to. They walk on floor, roads and through pools, from the cavern's ways and
-- from the heart; a pocket that was shut off by filling is out of reach. Kept until the cavern's cells change. On a storey
-- it is all floor that hangs together with the stairs.
type Trodden = { Cells: string, Reach: buffer } -- one byte per cell, 1 = they get there
local trodden: { [State]: { [GridId]: Trodden } } = setmetatable({}, { __mode = "k" }) :: any
local tread: { number } = {}

local function treadOn(shape: Shape, cells: string, reach: buffer)
	buffer.fill(reach, 0, 0)
	local columns, count = shape.Columns, shape.Count
	local tail = 0
	local function step(cell: number)
		local ground = string.byte(cells, cell)
		if buffer.readu8(reach, cell) == 0 and ground ~= ROCK and ground ~= NOTHING then
			buffer.writeu8(reach, cell, 1)
			tail += 1
			tread[tail] = cell
		end
	end
	for cell in shape.Ways do
		step(cell)
	end
	for cell in shape.Heart do
		step(cell)
	end
	local head = 0
	while head < tail do
		head += 1
		local cell = tread[head]
		local column = (cell - 1) % columns
		if column > 0 then
			step(cell - 1)
		end
		if column < columns - 1 then
			step(cell + 1)
		end
		if cell > columns then
			step(cell - columns)
		end
		if cell + columns <= count then
			step(cell + columns)
		end
	end
end

local function troddenOf(state: State, shape: Shape, cells: string): buffer
	local all = trodden[state]
	if all == nil then
		all = {}
		trodden[state] = all
	end
	local known = all[shape.Id]
	if known and known.Cells == cells then
		return known.Reach
	end
	local reach = if known then known.Reach else buffer.create(shape.Count + 1)
	treadOn(shape, cells, reach)
	all[shape.Id] = { Cells = cells, Reach = reach }
	return reach
end

-- Whether a cell of a cavern touches floor that diggers can walk to
local function touchesTrodden(state: State, shape: Shape, cells: string, cell: number): boolean
	local reach = troddenOf(state, shape, cells)
	local columns = shape.Columns
	local column = (cell - 1) % columns
	return (column > 0 and buffer.readu8(reach, cell - 1) == 1)
		or (column < columns - 1 and buffer.readu8(reach, cell + 1) == 1)
		or (cell > columns and buffer.readu8(reach, cell - columns) == 1)
		or (cell + columns <= shape.Count and buffer.readu8(reach, cell + columns) == 1)
end

-- Whether diggers can walk to this cell of a cavern: floor, road or pool that is joined to a way or to the heart. Of a
-- storey: whether its floor there hangs together with the stairs.
-- Always false in caves and on decks.
function Grid.IsTrodden(state: State, id: GridId, cell: number): boolean
	local shape = shapes[id]
	return (shape.Cavern or shape.Over ~= nil)
		and Grid.IsCell(id, cell)
		and buffer.readu8(troddenOf(state, shape, cellsOf(state, id)), cell) == 1
end

-- A stroke in a cavern: Dig, Fill, Road, Clear, and Floor over a pool (CAVERNS.md)
local function canPaintCavern(state: State, shape: Shape, cell: number, tool: Tool): (boolean, string?)
	local id = shape.Id
	if tool == "Water" or tool == "Wall" then
		return false, nil
	end
	local cells = cellsOf(state, id)
	local now = string.byte(cells, cell)
	if tool == "Dig" then
		if now ~= ROCK then
			return false, nil
		elseif not touchesTrodden(state, shape, cells, cell) then
			return false, "Dig from the edge of a cave."
		end
		return true, nil
	elseif now == NOTHING then
		return false, nil
	elseif tool == "Floor" then
		if now == ROCK then
			return false, "Dig there first."
		end
		return now == WATER, nil
	elseif tool == "Road" then
		if now == ROAD then
			return false, nil
		elseif now == ROCK then
			return false, "Dig there first."
		elseif now == WATER then
			return false, "Lay a floor over the pool first."
		end
	elseif tool == "Clear" then
		-- A road back to floor, and a timber floor off the pool it covers
		if now ~= ROAD and not (now == FREE and Grid.IsFed(state, id, cell)) then
			return false, nil
		end
	elseif tool == "Fill" then
		if now == ROCK then
			return false, nil
		elseif now == ROAD and not shape.Ways[cell] then
			return false, "Clear the road first."
		elseif now == WATER then
			return false, "Lay a floor over the pool first."
		end
	end
	if shape.Heart[cell] then
		return false, "Your heart needs that space."
	elseif shape.Ways[cell] then
		return false, "People need that way."
	elseif hasStairs(state, shape, cell) then
		return false, STAIRS
	elseif tool == "Fill" and Grid.FloorOver(state, id, cell) then
		return false, "That holds up the floor above."
	end
	local standing = Grid.BuildingAt(id, state.Buildings, cell)
	if standing then
		return false, `The {CityConfig[standing.Kind].Name} is in the way.`
	end
	return true, nil
end

-- Whether floor would hang in the air, with nobody getting to it, if this cell of a storey went. Most cells are answered by
-- the eight around them.
local function strands(state: State, shape: Shape, cells: string, cell: number): boolean
	local columns = shape.Columns
	local column = (cell - 1) % columns + 1
	local reach = troddenOf(state, shape, cells)
	local function isFloor(across: number, along: number): boolean
		local at = cell + across + along * columns
		return column + across >= 1
			and column + across <= columns
			and at >= 1
			and at <= shape.Count
			and buffer.readu8(reach, at) == 1
	end
	local groups = 0
	-- Round the cell: each side that has floor, less those that hang together round a corner
	local sides = { { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } }
	for index, side in sides do
		if isFloor(side[1], side[2]) then
			local turned = sides[index % 4 + 1]
			local joined = isFloor(turned[1], turned[2]) and isFloor(side[1] + turned[1], side[2] + turned[2])
			groups += if joined then 0 else 1
		end
	end
	if groups <= 1 or buffer.readu8(reach, cell) == 0 then
		return false
	end
	local after = buffer.create(shape.Count + 1)
	treadOn(shape, Grid.Set(cells, cell, "x"), after)
	for _, side in sides do
		if isFloor(side[1], side[2]) and buffer.readu8(after, cell + side[1] + side[2] * columns) == 0 then
			return true
		end
	end
	return false
end

-- A stroke on a storey: Floor, one cell beside floor that hangs together with the stairs; Road on it; Clear, a road back to
-- floor and an empty cell of floor away again (STOREYS.md)
local function canPaintStorey(state: State, shape: Shape, cell: number, tool: Tool): (boolean, string?)
	local id = shape.Id
	local cells = cellsOf(state, id)
	local now = string.byte(cells, cell)
	if tool == "Floor" then
		if now ~= NOTHING then
			return false, nil
		elseif not touchesTrodden(state, shape, cells, cell) then
			return false, "Lay the floor on from the stairs."
		end
		return mayFloor(state, id, cell)
	elseif tool == "Road" then
		if now == NOTHING then
			return false, "Lay a floor there first."
		elseif now == ROAD then
			return false, nil
		end
	elseif tool == "Water" or tool == "Wall" then
		return false, "That is too heavy for a timber floor."
	elseif tool ~= "Clear" or now == NOTHING then
		return false, nil
	end
	if shape.Ways[cell] then
		return false, "People need that way."
	elseif hasStairs(state, shape, cell) then
		return false, STAIRS
	end
	local standing = Grid.BuildingAt(id, state.Buildings, cell)
	if standing then
		return false, `The {CityConfig[standing.Kind].Name} is in the way.`
	elseif tool == "Clear" and now == FREE then
		if shape.Landing[cell] then
			return false, "The stairs end there."
		elseif strands(state, shape, cells, cell) then
			return false, "That is the only way in there."
		end
	end
	return true, nil
end

-- Whether a cell of rock may be marked for digging: as CanPaint with Dig, but it need not touch open ground yet. It does not
-- look at the marks there are. Of a storey: whether the cell may be marked for the Floor tool.
function Grid.CanMark(state: State, id: GridId, cell: number): (boolean, string?)
	local shape = shapes[id]
	if shape == nil or (shape.Deck and not shape.Cavern and not shape.Over) or not Grid.IsCell(id, cell) then
		return false, nil
	elseif not isOpen(state, id) then
		return false, closed(id)
	elseif shape.Over then
		if string.byte(cellsOf(state, id), cell) ~= NOTHING then
			return false, nil
		end
		return mayFloor(state, id, cell)
	elseif shape.Cavern then
		return string.byte(cellsOf(state, id), cell) == ROCK, nil
	end
	return canGo(shape, cellsOf(state, id), state.Buildings, cell)
end

-- Whether a stroke may change a cell; if not, why. No reason when there is nothing to change.
function Grid.CanPaint(state: State, id: GridId, cell: number, tool: Tool): (boolean, string?)
	local shape = shapes[id]
	if shape == nil or not Grid.IsCell(id, cell) or LEAVES[tool] == nil then
		return false, nil
	elseif shape.Over then
		if not isOpen(state, id) then
			return false, closed(id)
		end
		return canPaintStorey(state, shape, cell, tool)
	elseif
		not shape.Cavern
		and (not shape.Deck and not IN_CAVES[tool] or shape.Deck and tool ~= "Clear" and IN_CAVES[tool])
	then
		return false, nil
	elseif not isOpen(state, id) then
		return false, closed(id)
	elseif shape.Cavern then
		return canPaintCavern(state, shape, cell, tool)
	end
	local cells = cellsOf(state, id)
	if tool == "Dig" then
		if string.byte(cells, cell) == ROCK and not touchesDug(shape, cells, cell) then
			return false, "Dig from the edge of a cave."
		end
		return canGo(shape, cells, state.Buildings, cell)
	end
	local now = string.byte(cells, cell)
	if now == NOTHING or now == string.byte(Grid.Leaves(tool, id)) then
		return false, nil
	elseif tool == "Clear" and now == ROCK then
		return false, nil
	elseif tool == "Floor" and now == ROCK then
		return false, "Dig there first."
	elseif shape.Heart[cell] then
		return false, "Your heart needs that space."
	elseif shape.Ways[cell] or Grid.LinkAt(state, id, cell) then
		return false, "People need that way."
	end
	if tool == "Floor" then
		return canFloor(state, shape, cell)
	elseif tool == "Clear" and not shape.Deck then
		return canUnfloor(state, shape, cells, cell)
	end
	local standing = Grid.BuildingAt(id, state.Buildings, cell)
	if standing then
		return false, `The {CityConfig[standing.Kind].Name} is in the way.`
	elseif tool == "Water" and Grid.OnHill(id, cell) then
		return false, "Water stays in the valleys."
	elseif tool == "Fill" then
		local why = buries(state, shape, cells, cell)
		if why then
			return false, why
		end
	end
	return true, nil
end

-- Roads and tunnels ----------------------------------------------------------------------------------------------

type Memory = {
	Links: { [string]: boolean }, -- that are built
	Cells: { [GridId]: string },
	Open: { [GridId]: boolean },
	Ground: buffer, -- per node UNSEEN where people can walk, else BLOCKED: what `steps` looks like before a flood
	Marks: { any }, -- what the buildings looked like, five entries each
	Access: { { number } }, -- per building, the nodes where it meets the road
	Meets: { { number } }, -- those of them that are road or tunnel now
	Doors: { [number]: { number } }?, -- node → the buildings (places in the list) that meet the road there; made when asked for
	Index: { [number]: number }, -- building's Id → its place in the list; goes with Doors
	Reach: { [number]: number },
	Reached: { [GridId]: boolean },
	Joined: buffer, -- per node the steps to the heart or a storehouse, below 0 where no road leads: `steps` after recompute
	Near: { [number]: { [number]: { [number]: number } } }, -- building → range → what Grid.Near gives
}
local memories: { [State]: Memory } = setmetatable({}, { __mode = "k" }) :: any

-- Scratch space of flood: nothing in here yields
local UNSEEN, BLOCKED = -1, -2
local queue = buffer.create(nodes * 2)
local steps = buffer.create(nodes * 2) -- steps from the start, per node; below 0 where it did not get

local function canWalk(memory: Memory, node: number): boolean
	return buffer.readi16(memory.Ground, node * 2) == UNSEEN
end

-- Spreads from some nodes over everything walkable, until `far` steps or until the node `stop` is reached. Gives how many
-- nodes it got to: they lie in `queue`, the nearest first.
local function flood(memory: Memory, from: { number }, far: number, stop: number): number
	buffer.copy(steps, 0, memory.Ground)
	local head, tail = 0, 0
	for _, node in from do
		if buffer.readi16(steps, node * 2) == UNSEEN then
			buffer.writei16(steps, node * 2, 0)
			buffer.writeu16(queue, tail, node)
			tail += 2
		end
	end
	while head < tail do
		local node = buffer.readu16(queue, head)
		head += 2
		local at = node * 2
		local count = buffer.readi16(steps, at)
		if node == stop or count >= far then
			break
		end
		count += 1
		-- Written out four times, because nearly all the time goes here
		if buffer.readi16(steps, at - 2) == UNSEEN then
			buffer.writei16(steps, at - 2, count)
			buffer.writeu16(queue, tail, node - 1)
			tail += 2
		end
		if buffer.readi16(steps, at + 2) == UNSEEN then
			buffer.writei16(steps, at + 2, count)
			buffer.writeu16(queue, tail, node + 1)
			tail += 2
		end
		local stride = strideOf[node]
		local beside = at - stride * 2
		if buffer.readi16(steps, beside) == UNSEEN then
			buffer.writei16(steps, beside, count)
			buffer.writeu16(queue, tail, node - stride)
			tail += 2
		end
		beside = at + stride * 2
		if buffer.readi16(steps, beside) == UNSEEN then
			buffer.writei16(steps, beside, count)
			buffer.writeu16(queue, tail, node + stride)
			tail += 2
		end
		local other = jump[node]
		if other > 0 and buffer.readi16(steps, other * 2) == UNSEEN then
			buffer.writei16(steps, other * 2, count)
			buffer.writeu16(queue, tail, other)
			tail += 2
		end
	end
	return tail // 2
end

-- After a flood: more places to start from. Only what lies nearer to them than to the old ones changes.
local function floodAlso(from: { number })
	local head, tail = 0, 0
	for _, node in from do
		if buffer.readi16(steps, node * 2) > 0 then
			buffer.writei16(steps, node * 2, 0)
			buffer.writeu16(queue, tail, node)
			tail += 2
		end
	end
	while head < tail do
		local node = buffer.readu16(queue, head)
		head += 2
		local count = buffer.readi16(steps, node * 2) + 1
		local stride = strideOf[node]
		for side = 1, 5 do
			local beside = if side == 1
				then node - 1
				elseif side == 2 then node + 1
				elseif side == 3 then node - stride
				elseif side == 4 then node + stride
				else jump[node]
			if buffer.readi16(steps, beside * 2) > count then
				buffer.writei16(steps, beside * 2, count)
				buffer.writeu16(queue, tail, beside)
				tail += 2
			end
		end
	end
end

-- Where a building meets the road (Grid.Doors), as nodes
local function accessOf(building: Building): { number }
	local shape = shapes[building.Grid]
	local found = Grid.Doors(building.Grid, building.Kind, building.Plot, building.Turn)
	for index, cell in found do
		found[index] = nodeAt(shape, cell)
	end
	return found
end

local function isStore(building: Building): boolean
	return building.Kind == "Storehouse" and building.Progress >= 1 and building.Health >= TownConfig.BrokenBelow
end

local heartNodes: { number } = {}
for cell in shapes[HEART.Grid].Heart do
	table.insert(heartNodes, nodeAt(shapes[HEART.Grid], cell))
end
table.sort(heartNodes)

local function fewest(access: { number }): number
	local best = -1
	for _, node in access do
		local count = buffer.readi16(steps, node * 2)
		if count >= 0 and (best < 0 or count < best) then
			best = count
		end
	end
	return best
end

local function recompute(memory: Memory, buildings: { Building })
	table.clear(memory.Near)
	-- Most of what surrounds a building is no road: only the cells that are get looked at again and again
	local meets: { { number } } = {}
	for index in buildings do
		local open: { number } = {}
		for _, node in memory.Access[index] do
			if canWalk(memory, node) then
				table.insert(open, node)
			end
		end
		meets[index] = open
	end
	memory.Meets, memory.Doors = meets, nil
	flood(memory, heartNodes, math.huge, -1)
	local reached: { [GridId]: boolean } = { [HEART.Grid] = true }
	for _, id in IDS do
		for cell in shapes[id].Ways do
			if buffer.readi16(steps, nodeAt(shapes[id], cell) * 2) >= 0 then
				reached[id] = true
			end
		end
	end
	for _, ends in linkEnds do
		for _, place in ends do
			if jump[place.Node] > 0 and buffer.readi16(steps, place.Node * 2) >= 0 then
				reached[place.Grid] = true
			end
		end
	end
	local sources: { number } = {}
	for index, building in buildings do
		if isStore(building) and fewest(memory.Meets[index]) >= 0 then
			table.move(memory.Meets[index], 1, #memory.Meets[index], #sources + 1, sources)
		end
	end
	floodAlso(sources)
	buffer.copy(memory.Joined, 0, steps)
	local reach: { [number]: number } = {}
	for index, building in buildings do
		local count = fewest(memory.Meets[index])
		if count >= 0 then
			reach[building.Id] = count
		end
	end
	memory.Reach, memory.Reached = table.freeze(reach), table.freeze(reached)
end

local function blank(): buffer
	local ground = buffer.create(nodes * 2)
	for node = 0, nodes - 1 do
		buffer.writei16(ground, node * 2, BLOCKED)
	end
	return ground
end

-- What is known about a state, brought up to date
local function known(state: State): Memory
	local memory = memories[state]
	local changed = false
	if memory == nil then
		local new: Memory = {
			Cells = {},
			Open = {},
			Links = {},
			Ground = blank(),
			Marks = {},
			Access = {},
			Meets = {},
			Doors = nil,
			Index = {},
			Reach = {},
			Reached = {},
			Joined = buffer.create(nodes * 2),
			Near = {},
		}
		memory = new
		memories[state] = memory
		changed = true
	end
	local links = state.Links
	joinLinks(links)
	for id in linkEnds do
		local built = links ~= nil and (links[id] or 0) > 0
		if (memory.Links[id] == true) ~= built then
			memory.Links[id] = built
			changed = true
		end
	end
	for _, id in IDS do
		local cells, open = cellsOf(state, id), isOpen(state, id)
		if memory.Cells[id] ~= cells or memory.Open[id] ~= open then
			memory.Cells[id], memory.Open[id] = cells, open
			changed = true
			local shape = shapes[id]
			local deck, cavern, cell = shape.Deck, shape.Cavern, 0
			for row = 1, shape.Rows do
				local node = shape.Base + row * shape.Stride
				for column = 1, shape.Columns do
					cell += 1
					local ground = string.byte(cells, cell)
					-- In a cavern as on a deck, and the heart's hollow is where all roads begin
					local walks = open and (if deck then ground == ROAD else ground ~= ROCK)
					if cavern and open and ground == FREE and shape.Heart[cell] then
						walks = true
					end
					buffer.writei16(memory.Ground, (node + column) * 2, if walks then UNSEEN else BLOCKED)
				end
			end
		end
	end
	local marks, at = memory.Marks, 0
	for index, building in state.Buildings do
		local place = building.Plot * 4 + building.Turn % 4
		if
			marks[at + 1] ~= building.Id
			or marks[at + 2] ~= place
			or marks[at + 3] ~= building.Kind
			or marks[at + 4] ~= building.Grid
		then
			marks[at + 1], marks[at + 2], marks[at + 3], marks[at + 4] =
				building.Id, place, building.Kind, building.Grid
			memory.Access[index] = accessOf(building)
			memory.Doors = nil
			changed = true
		end
		local store = isStore(building)
		if marks[at + 5] ~= store then
			marks[at + 5] = store
			changed = true
		end
		at += 5
	end
	if #marks > at then
		for last = #marks, at + 1, -1 do
			marks[last] = nil
		end
		for last = #memory.Access, #state.Buildings + 1, -1 do
			table.remove(memory.Access, last)
		end
		memory.Doors = nil
		changed = true
	end
	if changed then
		recompute(memory, state.Buildings)
	end
	return memory
end

-- The eight cells around one, clockwise from above: a step along the row, a step along the column
local AROUND = { { 0, 1 }, { 1, 1 }, { 1, 0 }, { 1, -1 }, { 0, -1 }, { -1, -1 }, { -1, 0 }, { -1, 1 } }

-- Nobody is buried: a dug cell may only be filled if everything that could be walked to from the heart still can be
-- without it: the buildings and plans in the caves, the ways on, and every place where people stand, walk and climb. Most
-- cells are answered by their eight neighbours alone, so a stroke of hundreds of cells costs next to nothing; only a cell
-- that is the one link between two of its neighbours asks the whole land. The server and the screens ask the same.
function buries(state: State, shape: Shape, cells: string, cell: number): string?
	local columns = shape.Columns
	local column = (cell - 1) % columns + 1
	local open: { boolean } = table.create(8, false)
	for index, step in AROUND do
		local beside, at = column + step[1], cell + step[1] + step[2] * columns
		open[index] = beside >= 1
			and beside <= columns
			and at >= 1
			and at <= shape.Count
			and string.byte(cells, at) ~= ROCK
	end
	-- How many groups its open neighbours fall into once it is rock: two of them stay together round the corner
	local groups = 0
	for side = 1, 7, 2 do
		if open[side] then
			groups += 1
			if open[side + 1] and open[(side + 1) % 8 + 1] then
				groups -= 1
			end
		end
	end
	if groups <= 1 then
		return nil
	end
	local memory = known(state)
	local node = nodeAt(shape, cell)
	if buffer.readi16(memory.Joined, node * 2) < 0 then
		return nil -- nobody gets here as it is
	end
	buffer.writei16(memory.Ground, node * 2, BLOCKED)
	flood(memory, heartNodes, math.huge, -1)
	buffer.writei16(memory.Ground, node * 2, UNSEEN)
	local cut = false
	for _, beside in { node - 1, node + 1, node - shape.Stride, node + shape.Stride } do
		cut = cut or buffer.readi16(memory.Joined, beside * 2) >= 0 and buffer.readi16(steps, beside * 2) < 0
	end
	if not cut then
		return nil
	end
	for index, building in state.Buildings do
		if memory.Reach[building.Id] and fewest(memory.Meets[index]) < 0 then
			return if CityConfig[building.Kind].Group == "Homes"
				then "People live behind there."
				else `That is the only way to the {CityConfig[building.Kind].Name}.`
		end
	end
	return "That is the only way in there."
end

-- Steps from each building (by its Id) to the nearest storehouse or the heart; none for one that is cut off. A storehouse
-- counts once it is itself joined to the heart. Quick to ask again while nothing changed; do not write into it.
function Grid.Reach(state: State): { [number]: number }
	return known(state).Reach
end

-- The grids that a road or tunnel joins to the heart
function Grid.Reached(state: State): { [GridId]: boolean }
	return known(state).Reached
end

-- Which buildings meet the road at each node, and where each stands in the list
local function doorsIn(memory: Memory, buildings: { Building }): { [number]: { number } }
	local doors = memory.Doors
	if doors then
		return doors
	end
	local made: { [number]: { number } } = {}
	table.clear(memory.Index)
	for index, access in memory.Meets do
		memory.Index[buildings[index].Id] = index
		for _, node in access do
			local there = made[node]
			if there then
				table.insert(there, index)
			else
				made[node] = { index }
			end
		end
	end
	memory.Doors = made
	return made
end

local function nearOf(memory: Memory, buildings: { Building }, buildingId: number, range: number): { [number]: number }
	local kept = memory.Near[buildingId]
	if kept and kept[range] then
		return kept[range]
	end
	local near: { [number]: number } = {}
	local doors = doorsIn(memory, buildings)
	local index = memory.Index[buildingId]
	if index then
		-- The nearest nodes come first, so the first door of a building that is met is its nearest
		for at = 0, flood(memory, memory.Meets[index], range, -1) - 1 do
			local node = buffer.readu16(queue, at * 2)
			local there = doors[node]
			if there then
				for _, other in there do
					local id = buildings[other].Id
					if near[id] == nil then
						near[id] = buffer.readi16(steps, node * 2)
					end
				end
			end
		end
		near[buildingId] = 0
	end
	table.freeze(near)
	if kept then
		kept[range] = near
	else
		memory.Near[buildingId] = { [range] = near }
	end
	return near
end

-- The buildings within `range` steps along roads of the one with this Id, itself with 0. Kept like Grid.Reach.
function Grid.Near(state: State, buildingId: number, range: number): { [number]: number }
	return nearOf(known(state), state.Buildings, buildingId, range)
end

-- Grid.Near for many buildings: Id → range in, Id → what is near out. Much quicker than one by one, because it looks only
-- once whether something changed.
function Grid.NearAll(state: State, ranges: { [number]: number }): { [number]: { [number]: number } }
	local memory = known(state)
	local all: { [number]: { [number]: number } } = {}
	for id, range in ranges do
		all[id] = nearOf(memory, state.Buildings, id, range)
	end
	return all
end

-- The buildings whose doors lie within `range` steps of these nodes, by Id, with the steps to the nearest of the nodes.
-- As nearOf finds them, but from the buildings' side: a look that takes in most of the town has fewer doors than cells.
local function gather(memory: Memory, buildings: { Building }, from: { number }, range: number): { [number]: number }
	local near: { [number]: number } = {}
	flood(memory, from, range, -1)
	for index, building in buildings do
		local count = fewest(memory.Meets[index])
		if count >= 0 then
			near[building.Id] = count
		end
	end
	return near
end

-- Grid.Near for a building that does not stand yet: what one of this kind would have within `range` steps if it stood
-- there, by Id. Nothing at all where no road or tunnel would join it to the town. Changes nothing, and takes one look
-- along the roads, so it may be asked for every place a finger passes over.
function Grid.NearFrom(
	state: State,
	id: GridId,
	kind: string,
	plot: number,
	turn: number,
	range: number
): { [number]: number }
	local memory = known(state)
	local access = accessOf({ Kind = kind, Grid = id, Plot = plot, Turn = turn } :: any)
	for _, node in access do
		if buffer.readi16(memory.Joined, node * 2) >= 0 then
			return gather(memory, state.Buildings, access, range)
		end
	end
	return {}
end

-- The road for a building that does not stand yet: the cells of road or tunnel that would touch it, and whether one of them
-- leads to the heart. Quick enough for every place a finger passes over.
function Grid.Access(state: State, id: GridId, kind: string, plot: number, turn: number): ({ number }, boolean)
	local memory, shape = known(state), shapes[id]
	local touching: { number }, joined = {}, false
	for _, cell in Grid.Doors(id, kind, plot, turn) do
		local node = nodeAt(shape, cell)
		if canWalk(memory, node) then
			table.insert(touching, cell)
			joined = joined or buffer.readi16(memory.Joined, node * 2) >= 0
		end
	end
	return touching, joined
end

-- Grid.Near for several buildings at once: everything within `range` steps of any of them, with the steps to the
-- nearest. One look along the roads however many they are. Those that no road joins to the town reach nothing.
function Grid.NearSome(state: State, ids: { number }, range: number): { [number]: number }
	local memory = known(state)
	local wanted: { [number]: boolean } = {}
	for _, id in ids do
		wanted[id] = memory.Reach[id] ~= nil
	end
	local from: { number } = {}
	for index, building in state.Buildings do
		if wanted[building.Id] then
			table.move(memory.Meets[index], 1, #memory.Meets[index], #from + 1, from)
		end
	end
	return if #from > 0 then gather(memory, state.Buildings, from, range) else {}
end

function Grid.Walkable(state: State, id: GridId, cell: number): boolean
	return canWalk(known(state), nodeAt(shapes[id], cell))
end

-- The cells one step away where people can walk, a way's other end among them
function Grid.Neighbours(state: State, id: GridId, cell: number): { Spot }
	local memory, shape = known(state), shapes[id]
	local node = nodeAt(shape, cell)
	local found: { Spot } = {}
	for _, beside in { node - 1, node + 1, node - shape.Stride, node + shape.Stride, jump[node] } do
		if canWalk(memory, beside) then
			table.insert(found, { Grid = gridOf[beside], Cell = cellOf[beside] })
		end
	end
	return found
end

-- The nodes that stand for a cell: itself where one can walk, or where the building on it meets the road, or the roads
-- beside it.
local function doorsOf(state: State, memory: Memory, id: GridId, cell: number): { number }
	local shape = shapes[id]
	local node = nodeAt(shape, cell)
	if canWalk(memory, node) then
		return { node }
	end
	local standing = Grid.BuildingAt(id, state.Buildings, cell)
	if standing then
		local index = table.find(state.Buildings, standing)
		return if index then memory.Meets[index] else {}
	end
	return { node - 1, node + 1, node - shape.Stride, node + shape.Stride }
end

-- The shortest way along roads, tunnels and ways, first and last cell included; nil when there is none. Every cell on it
-- can be walked: a building on a deck stands for the road at its door, other ground for the roads beside it.
function Grid.Path(state: State, id: GridId, fromCell: number, toGrid: GridId, toCell: number): { Spot }?
	if not (Grid.IsCell(id, fromCell) and Grid.IsCell(toGrid, toCell)) then
		return nil
	end
	local memory = known(state)
	-- Spread from the goal, then walk down the steps
	local starts = doorsOf(state, memory, id, fromCell)
	flood(memory, doorsOf(state, memory, toGrid, toCell), math.huge, if #starts == 1 then starts[1] else -1)
	local node, left = -1, math.huge
	for _, start in starts do
		local count = buffer.readi16(steps, start * 2)
		if count >= 0 and count < left then
			node, left = start, count
		end
	end
	if node < 0 then
		return nil
	end
	local path: { Spot } = { { Grid = gridOf[node], Cell = cellOf[node] } }
	local heading = 0
	while left > 0 do
		left -= 1
		local stride = shapes[gridOf[node]].Stride
		local next = -1
		-- Straight on if that is as short
		for _, step in { heading, -1, 1, -stride, stride } do
			if step ~= 0 and buffer.readi16(steps, (node + step) * 2) == left then
				next = node + step
				heading = step
				break
			end
		end
		if next < 0 then
			next = jump[node]
			heading = 0
		end
		node = next
		table.insert(path, { Grid = gridOf[node], Cell = cellOf[node] })
	end
	return path
end

-- A place for a building --------------------------------------------------------------------------------------------

local function beside(shape: Shape, cell: number): { number }
	local columns = shape.Columns
	local column = (cell - 1) % columns + 1
	local found: { number } = {}
	if column > 1 then
		table.insert(found, cell - 1)
	end
	if column < columns then
		table.insert(found, cell + 1)
	end
	if cell > columns then
		table.insert(found, cell - columns)
	end
	if cell + columns <= shape.Count then
		table.insert(found, cell + columns)
	end
	return found
end

-- How many cells must be painted to get from the town's roads or tunnels to each cell (nil: no way), and the cell before it
type Survey = {
	Steps: { [number]: number },
	From: { [number]: number },
	Taken: { [number]: boolean },
	Fixed: { [number]: boolean },
}

-- `avoid` are cells that the way may not take
local function survey(
	shape: Shape,
	cells: string,
	buildings: { Building },
	walks: ((cell: number) -> boolean)?,
	avoid: { [number]: boolean }?
): Survey
	local taken: { [number]: boolean } = {}
	local fixed: { [number]: boolean } = {} -- rock that must stay
	for _, building in buildings do
		if building.Grid ~= shape.Id then
			continue
		end
		local left, right, bottom, top = bounds(shape, building.Kind, building.Plot, building.Turn)
		for _, cell in list(shape, left, right, bottom, top) do
			taken[cell] = true
		end
		if not shape.Deck then
			local hold = if CityConfig[building.Kind].Hangs then top + 1 else bottom - 1
			for _, cell in list(shape, left, right, hold, hold) do
				-- What stands on a floor of its own needs no rock
				fixed[cell] = hold > top or string.byte(cells, cell + shape.Columns) ~= FLOOR
			end
		end
	end
	local diggable = if shape.Deck then FREE else ROCK
	local counts: { [number]: number } = {}
	local from: { [number]: number } = {}
	local line: { number } = {}
	for cell = 1, shape.Count do
		local ground = string.byte(cells, cell)
		if (if shape.Deck then ground == ROAD else ground ~= ROCK) and (walks == nil or walks(cell)) then
			counts[cell], from[cell] = 0, 0
			table.insert(line, cell)
		end
		if shape.Heart[cell] or shape.Ways[cell] then
			taken[cell] = true
		end
	end
	local index = 1
	while index <= #line do
		local cell = line[index]
		index += 1
		for _, next in beside(shape, cell) do
			if
				counts[next] == nil
				and not fixed[next]
				and not (avoid and avoid[next])
				and not (shape.Deck and taken[next])
				and (string.byte(cells, next) == diggable or not shape.Deck)
			then
				counts[next], from[next] = counts[cell] + 1, cell
				table.insert(line, next)
			end
		end
	end
	return { Steps = counts, From = from, Taken = taken, Fixed = fixed }
end

type Candidate = { Plot: number, Turn: number, Cost: number, Near: number, Door: number }

local function byCost(a: Candidate, b: Candidate): boolean
	if a.Cost ~= b.Cost then
		return a.Cost < b.Cost
	elseif a.Plot ~= b.Plot then
		return a.Plot > b.Plot -- high up is near the heart
	end
	return a.Turn < b.Turn
end

-- Whether a building on a deck would stand behind one of the stone gates there, as the city view opens
local function behindGate(shape: Shape, left: number, right: number, bottom: number, top: number): boolean
	local yaw = math.rad(CityUiConfig.Orbit.First[shape.Id] or CityUiConfig.Orbit.Turned)
	local x, z = math.sin(yaw), -math.cos(yaw) -- towards the camera, in columns and rows
	for cell in shape.Ways do
		local columns = (cell - 1) % shape.Columns + 1 - (left + right) / 2
		local rows = (cell - 1) // shape.Columns + 1 - (bottom + top) / 2
		local along, aside = columns * x + rows * z, math.abs(columns * z - rows * x)
		if along > 0 and along < GATE_BEFORE and aside < GATE_ASIDE then
			return true
		end
	end
	return false
end

local function roomOnDeck(
	state: State,
	shape: Shape,
	kind: string,
	walks: ((cell: number) -> boolean)?
): (number?, number, { number })
	local cells = cellsOf(state, shape.Id)
	local land = survey(shape, cells, state.Buildings, walks)
	local found: { Candidate } = {}
	local fit = CityConfig[kind].Fit
	local anySide = fit.W == 1 and fit.D == 1
	for plot = 1, shape.Count do
		if land.Taken[plot] and kind ~= "Gatehouse" then
			continue
		end
		for turn = 0, if anySide then 0 else 3 do
			if not fitsDeck(shape, cells, kind, plot, turn) then
				continue
			end
			local free = true
			for _, cell in Grid.Footprint(shape.Id, kind, plot, turn) do
				free = free and not land.Taken[cell]
			end
			if not free or (needsWater(kind) and Grid.Beside(state, shape.Id, kind, plot, turn, "w") == 0) then
				continue
			elseif shape.Over and not Grid.Fits(state, shape.Id, kind, plot, turn) then
				continue -- stairs, the next floor, the ceiling
			end
			local near, door = math.huge, 0
			local doors = if kind == "Gatehouse" then { plot } else Grid.Front(shape.Id, kind, plot, turn)
			for _, cell in doors do
				local count = land.Steps[cell]
				if count and count < near then
					near, door = count, cell
				end
			end
			if door > 0 then
				local cost = near
				if not shape.Over and behindGate(shape, bounds(shape, kind, plot, turn)) then
					cost += GATE_VIEW
				end
				table.insert(found, { Plot = plot, Turn = turn, Cost = cost, Near = near, Door = door })
			end
		end
	end
	table.sort(found, byCost)
	for _, place in found do
		local avoid: { [number]: boolean } = {}
		for _, cell in Grid.Footprint(shape.Id, kind, place.Plot, place.Turn) do
			avoid[cell] = true
		end
		local around = if place.Near == 0 then land else survey(shape, cells, state.Buildings, walks, avoid)
		if around.Steps[place.Door] then
			local paint: { number } = {}
			local cell = place.Door
			while around.From[cell] ~= 0 do
				table.insert(paint, 1, cell)
				cell = around.From[cell]
			end
			return place.Plot, place.Turn, paint
		end
	end
	return nil, 0, {}
end

local function roomInCave(
	state: State,
	shape: Shape,
	kind: string,
	walks: ((cell: number) -> boolean)?
): (number?, number, { number })
	local dug, buildings = cellsOf(state, shape.Id), state.Buildings
	local land = survey(shape, dug, buildings, walks)
	local counts = land.Steps
	local hangs = CityConfig[kind].Hangs == true
	local found: { Candidate } = {}
	for plot = 1, shape.Count do
		local left, right, bottom, top = bounds(shape, kind, plot, 0)
		if left < 1 or right > shape.Columns or bottom < 1 or top > shape.Rows then
			continue
		end
		local fits, rock, near = true, 0, math.huge
		for column = left, right do
			fits = fits and isHeld(shape, dug, column, bottom, top, hangs)
			for row = bottom, top do
				local cell = (row - 1) * shape.Columns + column
				fits = fits and not land.Taken[cell] and not land.Fixed[cell]
				local ground = string.byte(dug, cell)
				fits = fits and (ground ~= FLOOR or row == bottom)
				rock += if ground == ROCK then 1 else 0
				near = math.min(near, counts[cell] or math.huge)
			end
		end
		if fits and near < math.huge then
			-- A house should leave no strip along the wall that is too narrow for another
			local waste = 0
			for _, gap in { left - 1, shape.Columns - right } do
				waste += if right > left and gap >= 1 and gap <= right - left then WASTE else 0
			end
			local cost = rock + math.max(0, near - 1) + waste
			table.insert(found, { Plot = plot, Turn = 0, Cost = cost, Near = near, Door = 0 })
		end
	end
	table.sort(found, byCost)

	local before = 0
	for _ in counts do
		before += 1
	end
	local spare: number? = nil
	local spareCells: { number } = {}
	for index, place in found do
		if spare and index > WIDE_LOOK then
			break
		end
		local left, right, bottom, top = bounds(shape, kind, place.Plot, 0)
		local hold = if hangs then top + 1 else bottom - 1
		local own = list(shape, left, right, bottom, top)
		-- A way there that does not dig away its own ground
		local avoid: { [number]: boolean } = {}
		for _, cell in list(shape, left, right, hold, hold) do
			avoid[cell] = true
		end
		local around = survey(shape, dug, buildings, walks, avoid)
		local door, near = 0, math.huge
		for _, cell in own do
			local count = around.Steps[cell]
			if count and count < near then
				door, near = cell, count
			end
		end
		if door == 0 then
			continue
		end
		local paint: { number } = {}
		local listed: { [number]: boolean } = {}
		local cell = door
		while around.From[cell] ~= 0 do
			if string.byte(dug, cell) == ROCK then
				table.insert(paint, 1, cell)
				listed[cell] = true
			end
			cell = around.From[cell]
		end
		-- Then the room, always from the edge of what is open
		local line, head = { door }, 1
		local seen: { [number]: boolean } = { [door] = true }
		local mine: { [number]: boolean } = {}
		for _, one in own do
			mine[one] = true
		end
		while head <= #line do
			local at = line[head]
			head += 1
			if string.byte(dug, at) == ROCK and not listed[at] then
				table.insert(paint, at)
			end
			for _, next in beside(shape, at) do
				if mine[next] and not seen[next] then
					seen[next] = true
					table.insert(line, next)
				end
			end
		end
		-- Rather not where its ground would shut off the rock beyond
		local after = dug
		for _, one in paint do
			after = Grid.Set(after, one, "1")
		end
		local with = table.clone(buildings)
		table.insert(with, {
			Id = 0,
			Kind = kind,
			Grid = shape.Id,
			Plot = place.Plot,
			Turn = 0,
			Level = 1,
			Health = 1,
			Progress = 0,
			Work = 0,
		})
		local still = 0
		for _ in survey(shape, after, with, nil).Steps do
			still += 1
		end
		if before - still <= (right - left + 1) + SHUT_OFF then
			return place.Plot, 0, paint
		elseif spare == nil then
			spare, spareCells = place.Plot, paint
		end
	end
	return spare, 0, spareCells
end

-- In a cavern: free floor or rock for all of the building, and a way for a road from the town's roads or the heart to
-- its door, over floor or through rock. Gives the plot, the turn, the cells to paint as road and the rock to dig first.
local function roomInCavern(
	state: State,
	shape: Shape,
	kind: string,
	walks: ((cell: number) -> boolean)?
): (number?, number, { number }, { number })
	local cells, columns, count = cellsOf(state, shape.Id), shape.Columns, shape.Count
	if kind == "Gatehouse" then
		return nil, 0, {}, {}
	end
	local taken: { [number]: boolean } = {}
	for _, building in state.Buildings do
		if building.Grid == shape.Id then
			for _, cell in list(shape, bounds(shape, building.Kind, building.Plot, building.Turn)) do
				taken[cell] = true
			end
		end
	end
	for cell in shape.Heart do
		taken[cell] = true
	end
	for cell in shape.Ways do
		taken[cell] = true
	end
	for cell in shape.Stairs do
		if hasStairs(state, shape, cell) then
			taken[cell] = true
		end
	end
	local joins: (cell: number) -> boolean = walks or function(_: number): boolean
		return true
	end
	-- What a road to each cell costs, and the cell before it on the cheapest way; `avoid` are cells it may not take
	local function costs(avoid: { [number]: boolean }?): ({ [number]: number }, { [number]: number })
		local cost: { [number]: number } = {}
		local from: { [number]: number } = {}
		local levels: { { number } } = { {} }
		for cell = 1, count do
			local ground = string.byte(cells, cell)
			if
				(ground == ROAD or (ground == FREE and shape.Heart[cell]))
				and joins(cell)
				and not (avoid and avoid[cell])
			then
				cost[cell], from[cell] = 0, 0
				table.insert(levels[1], cell)
			end
		end
		local level = 1
		while level <= #levels do
			local line = levels[level]
			local index = 1
			while index <= #line do
				local cell = line[index]
				index += 1
				if cost[cell] ~= level - 1 then
					continue -- a cheaper way was found since
				end
				for _, next in beside(shape, cell) do
					local ground = string.byte(cells, next)
					local more = if ground == ROAD
						then 0
						elseif ground == FREE then 1
						elseif ground == ROCK then ROCK_WAY
						else -1
					if more < 0 or taken[next] or (avoid and avoid[next]) then
						continue
					end
					local total = level - 1 + more
					if cost[next] == nil or cost[next] > total then
						cost[next], from[next] = total, cell
						for at = #levels + 1, total + 1 do
							levels[at] = {}
						end
						table.insert(levels[total + 1], next)
					end
				end
			end
			level += 1
		end
		return cost, from
	end
	local cost = costs(nil)
	local before = 0
	for _ in cost do
		before += 1
	end
	local fit = CityConfig[kind].Fit
	local anySide = fit.W == 1 and fit.D == 1
	local found: { Candidate } = {}
	for plot = 1, count do
		if taken[plot] then
			continue
		end
		for turn = 0, if anySide then 0 else 3 do
			local left, right, bottom, top = bounds(shape, kind, plot, turn)
			if left < 1 or right > columns or bottom < 1 or top > shape.Rows then
				continue
			end
			local free, rock = true, 0
			for row = bottom, top do
				for column = left, right do
					local cell = (row - 1) * columns + column
					local ground = string.byte(cells, cell)
					if taken[cell] or (ground ~= FREE and ground ~= ROCK) then
						free = false
						break
					end
					rock += if ground == ROCK then 1 else 0
				end
				if not free then
					break
				end
			end
			if not free or (needsWater(kind) and Grid.Beside(state, shape.Id, kind, plot, turn, "w") == 0) then
				continue
			end
			local near, door = math.huge, 0
			for side = turn, if anySide then 3 else turn do
				for _, cell in Grid.Front(shape.Id, kind, plot, side) do
					local there = cost[cell]
					if there and there < near then
						near, door = there, cell
					end
				end
			end
			if door > 0 then
				local hides = 0
				for step = 1, math.min(VIEW_ROWS, bottom - 1) do
					local aside = math.floor(step * VIEW_ASIDE + 0.5)
					for column = left + aside, math.min(columns, right + aside) do
						hides += if string.byte(cells, (bottom - step - 1) * columns + column) == ROCK then 1 else 0
					end
				end
				-- And beside it, on the side the view looks from
				for row = bottom, if right < columns then top else 0 do
					hides += if string.byte(cells, (row - 1) * columns + right + 1) == ROCK then 1 else 0
				end
				table.insert(found, {
					Plot = plot,
					Turn = turn,
					Cost = near + rock * ROCK_ROOM + hides * ROCK_VIEW,
					Near = near,
					Door = door,
				})
			end
		end
	end
	table.sort(found, byCost)
	local spare: number?, spareTurn: number, spareRoads: { number }, spareDig: { number } = nil, 0, {}, {}
	for index, place in found do
		if index > (if spare then WIDE_LOOK else CAVERN_LOOK) then
			break
		end
		local own = Grid.Footprint(shape.Id, kind, place.Plot, place.Turn)
		local avoid: { [number]: boolean } = {}
		for _, cell in own do
			avoid[cell] = true
		end
		local around, from = costs(avoid)
		if around[place.Door] == nil then
			continue
		end
		local roads: { number }, dig: { number } = {}, {}
		local cell = place.Door
		while cell ~= 0 do
			local ground = string.byte(cells, cell)
			if ground ~= ROAD and not shape.Heart[cell] then
				table.insert(roads, 1, cell)
			end
			if ground == ROCK then
				table.insert(dig, 1, cell)
			end
			cell = from[cell]
		end
		-- Then its own ground, from the door inwards
		local doorColumn, doorRow = (place.Door - 1) % columns, (place.Door - 1) // columns
		local rock: { number } = {}
		for _, one in own do
			if string.byte(cells, one) == ROCK then
				table.insert(rock, one)
			end
		end
		table.sort(rock, function(a: number, b: number): boolean
			local farA = math.abs((a - 1) % columns - doorColumn) + math.abs((a - 1) // columns - doorRow)
			local farB = math.abs((b - 1) % columns - doorColumn) + math.abs((b - 1) // columns - doorRow)
			if farA ~= farB then
				return farA < farB
			end
			return a < b
		end)
		table.move(rock, 1, #rock, #dig + 1, dig)
		-- Rather not where it would shut off a door, or the rock beyond
		local still = 0
		for _ in around do
			still += 1
		end
		if before - still <= #own + SHUT_OFF then
			return place.Plot, place.Turn, roads, dig
		elseif spare == nil then
			spare, spareTurn, spareRoads, spareDig = place.Plot, place.Turn, roads, dig
		end
	end
	return spare, spareTurn, spareRoads, spareDig
end

-- Where a building can stand after little work: its plot and turn, and the cells to dig (cave) or to paint as road (deck)
-- first, in an order that works. nil when there is no such place without filling in or taking something down.
-- In a cavern both are needed: the third result is the road, as on a deck, and a fourth one the rock to dig before that,
-- the way to the door first. On decks and in caves there is no fourth.
function Grid.FindRoom(state: State, id: GridId, kind: string): (number?, number, { number }, { number }?)
	local shape, config = shapes[id], CityConfig[kind]
	local wrong = if shape.Cavern or shape.Over then "Deck" elseif shape.Deck then "Cave" else "Deck"
	if not isOpen(state, id) or config.Place == wrong or (shape.Over and StoreyConfig.Grounded[kind]) then
		return nil, 0, {}, nil
	end
	-- From what is joined to the heart, if anything here is
	local memory = known(state)
	local walks: ((cell: number) -> boolean)? = nil
	if memory.Reached[id] then
		flood(memory, heartNodes, math.huge, -1)
		local joined: { [number]: boolean } = {}
		for cell = 1, shape.Count do
			joined[cell] = buffer.readi16(steps, nodeAt(shape, cell) * 2) >= 0
		end
		walks = function(cell: number): boolean
			return joined[cell]
		end
	elseif shape.Deck and not shape.Over then
		-- No way leads here yet: from the gate one will come through, not from one that leads further out
		local line: { number } = {}
		local leads: { [number]: boolean } = {}
		local cells = cellsOf(state, id)
		for cell, spot in shape.Ways do
			if memory.Reached[spot.Grid] and string.byte(cells, cell) == ROAD then
				leads[cell] = true
				table.insert(line, cell)
			end
		end
		local index = 1
		while index <= #line do
			for _, next in beside(shape, line[index]) do
				if not leads[next] and string.byte(cells, next) == ROAD then
					leads[next] = true
					table.insert(line, next)
				end
			end
			index += 1
		end
		if #line > 0 then
			walks = function(cell: number): boolean
				return leads[cell] == true
			end
		end
	end
	if shape.Cavern then
		return roomInCavern(state, shape, kind, walks)
	end
	local plot, turn, cells
	if shape.Deck then
		plot, turn, cells = roomOnDeck(state, shape, kind, walks)
	else
		plot, turn, cells = roomInCave(state, shape, kind, walks)
	end
	return plot, turn, cells, nil
end

-- Kingdoms made by hand -----------------------------------------------------------------------------------------------

-- Reads a grid drawn as text. A cave: top row first, "." or a space is dug, "=" dug with a floor, anything else rock. A deck: seen from above, front
-- row first, with the characters of GridConfig and a space for free ground. Heart, ways and missing ground come by themselves.
function Grid.Read(id: GridId, picture: { string }): string
	return (Grid.ReadPlaces(id, picture, {}))
end

-- The same with buildings: a letter that `legend` names stands on the plot of such a building. Its ground is dug (cave) or
-- cleared (deck; a gate gets its road). A legend entry is a kind, or a kind with a turn: "House", "House 2".
function Grid.ReadPlaces(id: GridId, picture: { string }, legend: { [string]: string }): (string, { Picked })
	local shape = shapes[id]
	assert(#picture == shape.Rows, `the picture of {id} needs {shape.Rows} rows`)
	local cells: { string } = {}
	local places: { Picked } = {}
	for row = 1, shape.Rows do
		local line = picture[if shape.Deck then row else shape.Rows + 1 - row]
		assert(#line == shape.Columns, `row {row} of {id} needs {shape.Columns} characters`)
		for column = 1, shape.Columns do
			local letter = string.sub(line, column, column)
			local named = legend[letter]
			if named then
				local words = string.split(named, " ")
				assert(CityConfig[words[1]], `no building {named}`)
				table.insert(places, { Kind = words[1], Plot = #cells + 1, Turn = tonumber(words[2]) or 0 })
			end
			if shape.Over then
				table.insert(cells, if letter == "r" or letter == "x" then letter else ".")
			elseif shape.Deck then
				table.insert(cells, if letter == "r" or letter == "w" or letter == "#" then letter else ".")
			else
				local dug = named or letter == "." or letter == " "
				table.insert(cells, if dug then "1" elseif letter == "=" then "2" else "0")
			end
		end
	end
	for _, place in places do
		for _, cell in Grid.Footprint(id, place.Kind, place.Plot, place.Turn) do
			if not shape.Deck then
				cells[cell] = if cells[cell] == "2" then "2" else "1"
			elseif place.Kind == "Gatehouse" then
				cells[cell] = if cell == place.Plot then "r" else "#"
			end
		end
	end
	for cell = 1, shape.Count do
		local start = string.sub(shape.Start, cell, cell)
		if shape.Over then
			if start ~= "x" or shape.Well[cell] or shapes[shape.Over].Heart[cell] then
				cells[cell] = start
			end
		elseif start == "x" or shape.Heart[cell] or shape.Ways[cell] then
			cells[cell] = start
		end
	end
	return table.concat(cells), places
end

-- What is buried --------------------------------------------------------------------------------------------------------

-- What is buried in a cell of this town's rock. It pays once, however often the cell is dug. Nothing on decks.
function Grid.Secret(townId: number, id: GridId, cell: number): Secret?
	local config = GridConfig.Grids[id]
	if config.Kind == "Deck" or config.Kind == "Storey" then
		return nil
	end
	local seed = ((math.abs(townId) % 1000003) * 31 + cell * 7919 + config.Order * 104729) % 2 ^ 32
	-- Neighbours in the rock must not have neighbouring luck
	for _ = 1, 4 do
		seed = bit32.bxor(seed, bit32.rshift(seed, 15)) * 1103515 % 2 ^ 32
	end
	local dice = bit32.bxor(seed, bit32.rshift(seed, 13)) / 2 ^ 32
	for _, chance in GridConfig.Secrets[id] or GridConfig.Secrets.Chest do
		dice -= chance.Share
		if dice < 0 then
			return chance.Id
		end
	end
	return nil
end

-- Caverns are not on the body: where what comes out of one is seen there, at the middle of its mouth, in the world right
-- now. The same for a storey, whose people use its cavern's mouth. nil for every other grid, and while the body part is
-- missing.
function Grid.Mouth(host: Instance, id: GridId): CFrame?
	local over = GridConfig.Grids[id].Over
	if over then
		id = over
	end
	if GridConfig.Grids[id].Kind ~= "Cavern" then
		return nil
	end
	local corner = Grid.Look(host, id, 1, 0)
	if corner == nil then
		return nil
	end
	local attribute = host:GetAttribute("BodyScale")
	local scale = if type(attribute) == "number" and attribute > 0 then attribute else 1
	return corner * CFrame.new((GridConfig.Caves[id].Center - Grid.Place(id, 1)) * scale)
end

return table.freeze(Grid)
