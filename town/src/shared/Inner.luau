--!strict
-- What the golem is made of inside (INNER.md): the rock of every cave cell, hidden places, and the heart that grows.
-- Pure. Everything about a town's rock follows from its TownId, so server and clients agree without sending it; only what
-- has been found, and the heart's level, are state (`KingdomState.Inner`).
local CityConfig = require(script.Parent.Config.CityConfig)
local Grid = require(script.Parent.Grid)
local GridConfig = require(script.Parent.Config.GridConfig)
local InnerConfig = require(script.Parent.Config.InnerConfig)
local KingdomTypes = require(script.Parent.KingdomTypes)

type GridId = GridConfig.GridId
type KingdomState = KingdomTypes.KingdomState
export type RockId = InnerConfig.RockId
export type PlaceId = InnerConfig.PlaceId

-- A hidden place of one town
export type Spot = {
	Key: string, -- "<grid>:<number>", the key in Inner.Found
	Id: PlaceId,
	Grid: GridId,
	Left: number,
	Bottom: number,
	Right: number,
	Top: number,
	Layer: number,
	Cells: { number },
	Text: string,
}

-- What digging a cell for the first time brings
export type Find = {
	Goods: { [string]: number },
	Coins: number,
	Mood: number,
	Spot: Spot?, -- a place found with this cell
	Opens: { number }?, -- cells of rock that are open at once: an old chamber
}

export type Inner = KingdomTypes.Inner

type Map = {
	Rocks: buffer, -- Rock.Order of every cell; 0 = not worked out yet
	Layers: buffer, -- 1..3
	Spots: { Spot },
	At: { [number]: Spot }, -- cell → the place it belongs to
}

local Inner = {}

-- What lasts is asked for in every step, and changes only when something is found or the heart grows
type Lasting = { Yields: { [string]: number }?, Cheer: number? }
local lasting: { [KingdomTypes.Inner]: Lasting } = setmetatable({}, { __mode = "k" }) :: any
local NOTHING: { [string]: number } = table.freeze({}) :: any

local function lastingOf(now: KingdomTypes.Inner): Lasting
	local known = lasting[now]
	if known == nil then
		local fresh: Lasting = {}
		lasting[now] = fresh
		return fresh
	end
	return known
end

local ROCKS: { InnerConfig.RockId } = {}
for id, rock in InnerConfig.Rocks do
	ROCKS[rock.Order] = id
end

local CAVES: { GridId } = {}
for _, id in Grid.Ids do
	local kind = GridConfig.Grids[id].Kind
	if kind == "Cave" or kind == "Cavern" then -- (CAVERNS.md)
		table.insert(CAVES, id)
	end
end
Inner.Caves = table.freeze(CAVES)

-- Numbers that follow from a town and a few whole numbers ---------------------------------------------------------------

local function mix(seed: number): number
	seed = bit32.bxor(seed, bit32.rshift(seed, 16))
	seed = bit32.band(seed * 0x45d9 + bit32.lshift(bit32.band(seed, 0xffff) * 0x3b, 16), 0xffffffff)
	seed = bit32.bxor(seed, bit32.rshift(seed, 13))
	seed = bit32.band(seed * 0x2c1b + bit32.lshift(bit32.band(seed, 0xffff) * 0x53, 16), 0xffffffff)
	return bit32.bxor(seed, bit32.rshift(seed, 15))
end

-- 0..1, the same for the same town and numbers
local function dice(townId: number, a: number, b: number, c: number): number
	local seed = mix(math.abs(townId) % 1000003 + 0x9e37)
	seed = mix(bit32.bxor(seed, bit32.band(a * 7919 + 17, 0xffffffff)))
	seed = mix(bit32.bxor(seed, bit32.band(b * 104729 + 31, 0xffffffff)))
	seed = mix(bit32.bxor(seed, bit32.band(c * 1299709 + 53, 0xffffffff)))
	return seed / 2 ^ 32
end

-- Smooth noise 0..1 with blobs about `size` cells wide
local function cloud(townId: number, channel: number, column: number, row: number, size: number): number
	local x, y = column / size, row / size
	local left, low = math.floor(x), math.floor(y)
	local across, up = x - left, y - low
	across, up = across * across * (3 - 2 * across), up * up * (3 - 2 * up)
	local a, b = dice(townId, channel, left, low), dice(townId, channel, left + 1, low)
	local c, d = dice(townId, channel, left, low + 1), dice(townId, channel, left + 1, low + 1)
	return (a + (b - a) * across) * (1 - up) + (c + (d - c) * across) * up
end

-- Smooth noise is seldom near 0 or 1: the level above which `share` of it lies
local function above(share: number): number
	return 0.5 + (0.5 - math.clamp(share, 0, 1)) * 0.62
end

-- Where a cave is entered: column and row -----------------------------------------------------------------------------

local entrances: { [GridId]: { number } } = {}
do
	local heart = GridConfig.Heart
	entrances[heart.Grid] = { (heart.Left + heart.Right) / 2, (heart.Bottom + heart.Top) / 2 }
	-- Everywhere else: the way that leads towards the heart, which is the first one listed for that cave
	for _, way in GridConfig.Ways do
		if way.Stairs then
			continue -- there is no rock to go into on a storey
		end
		if entrances[way.B] == nil and GridConfig.Grids[way.B].Kind ~= "Deck" then
			entrances[way.B] = { way.ColumnB, way.RowB }
		end
		if entrances[way.A] == nil and GridConfig.Grids[way.A].Kind ~= "Deck" then
			entrances[way.A] = { way.ColumnA, way.RowA }
		end
	end
end

-- The entrance of a cave: the middle of the heart, or the way towards it
function Inner.Entrance(grid: GridId): (number, number)
	local entrance = entrances[grid]
	return entrance[1], entrance[2]
end

local function layerAt(grid: GridId, column: number, row: number): number
	local entrance = entrances[grid]
	local far = InnerConfig.Strata[grid].Far
	local away = math.sqrt((column - entrance[1]) ^ 2 + (row - entrance[2]) ^ 2)
	return if away >= far[2] then 3 elseif away >= far[1] then 2 else 1
end

-- Maps ------------------------------------------------------------------------------------------------------------------

local function rockAt(townId: number, grid: GridId, order: number, column: number, row: number, layer: number): RockId
	local strata = InnerConfig.Strata[grid]
	for index, seam in strata.Seams do
		if layer >= (seam.From or 1) and layer <= (seam.To or 3) then
			local noise = cloud(townId, order * 16 + index, column, row, seam.Size or 4)
			if noise > above(seam.Share) then
				return seam.Rock
			end
		end
	end
	return strata.Ground[layer]
end

-- Cells that must stay plain rock: the heart, the ways, and what is open from birth, with a margin
local function taken(grid: GridId): { [number]: boolean }
	local config = GridConfig.Grids[grid]
	local start = Grid.Start(grid)
	local margin = InnerConfig.Margin
	local busy: { [number]: boolean } = {}
	for cell = 1, config.Columns * config.Rows do
		if string.byte(start, cell) ~= 48 or Grid.IsHeart(grid, cell) or Grid.IsWay(grid, cell) then
			local column, row = Grid.At(grid, cell)
			for r = row - margin, row + margin do
				for c = column - margin, column + margin do
					if Grid.Within(grid, c, r) then
						busy[Grid.Cell(grid, c, r)] = true
					end
				end
			end
		end
	end
	return busy
end

local function lay(townId: number, grid: GridId, order: number, map: Map)
	local config = GridConfig.Grids[grid]
	local margin = InnerConfig.Edge
	local busy = taken(grid)
	local number = 0
	for _, hidden in InnerConfig.Hides[grid] or {} :: { InnerConfig.Hidden } do
		local place = InnerConfig.Places[hidden.Id]
		for _ = 1, hidden.Count do
			number += 1
			for try = 1, InnerConfig.Tries do
				local left = margin
					+ 1
					+ math.floor(
						dice(townId, order * 64 + number, try, 1) * (config.Columns - 2 * margin - place.Wide + 1)
					)
				local bottom = margin
					+ 1
					+ math.floor(
						dice(townId, order * 64 + number, try, 2) * (config.Rows - 2 * margin - place.High + 1)
					)
				local right, top = left + place.Wide - 1, bottom + place.High - 1
				local layer = layerAt(grid, (left + right) / 2, (bottom + top) / 2)
				local free = layer >= (hidden.From or 1) and layer <= (hidden.To or 3)
				for row = bottom, top do
					for column = left, right do
						free = free and not busy[Grid.Cell(grid, column, row)]
					end
				end
				if free then
					local cells: { number } = {}
					for row = bottom, top do
						for column = left, right do
							table.insert(cells, Grid.Cell(grid, column, row))
						end
					end
					local texts = place.Texts
					local spot: Spot = {
						Key = `{grid}:{number}`,
						Id = hidden.Id,
						Grid = grid,
						Left = left,
						Bottom = bottom,
						Right = right,
						Top = top,
						Layer = layer,
						Cells = cells,
						Text = texts[math.floor(dice(townId, order, number, 7) * #texts) + 1],
					}
					table.insert(map.Spots, spot)
					for _, cell in cells do
						map.At[cell] = spot
					end
					local gap = InnerConfig.Gap
					for row = bottom - gap, top + gap do
						for column = left - gap, right + gap do
							if Grid.Within(grid, column, row) then
								busy[Grid.Cell(grid, column, row)] = true
							end
						end
					end
					break
				end
			end
		end
	end
end

local function make(townId: number, grid: GridId): Map
	local config = GridConfig.Grids[grid]
	local count = config.Columns * config.Rows
	local map: Map = { Rocks = buffer.create(count), Layers = buffer.create(count), Spots = {}, At = {} }
	for cell = 1, count do
		local column, row = Grid.At(grid, cell)
		local layer = layerAt(grid, column, row)
		buffer.writeu8(map.Layers, cell - 1, layer)
	end
	lay(townId, grid, config.Order, map)
	return map
end

local maps: { [number]: { [GridId]: Map } } = {}
local kept = 0

local function mapOf(townId: number, grid: GridId): Map?
	if InnerConfig.Strata[grid] == nil then
		return nil
	end
	local town = maps[townId]
	if town == nil then
		if kept >= InnerConfig.Towns then
			table.clear(maps)
			kept = 0
		end
		town = {}
		maps[townId] = town
		kept += 1
	end
	local map = town[grid]
	if map == nil then
		map = make(townId, grid)
		town[grid] = map
	end
	return map
end

-- Rock ------------------------------------------------------------------------------------------------------------------

-- The rock of a cave cell and its layer (1..3). Nil on decks.
function Inner.Rock(townId: number, grid: GridId, cell: number): (RockId?, number)
	local map = mapOf(townId, grid)
	if map == nil or cell < 1 or cell > buffer.len(map.Rocks) then
		return nil, 1
	end
	-- Worked out when first asked for: a whole chest at once is a hitch when a golem comes into view
	local layer = buffer.readu8(map.Layers, cell - 1)
	local order = buffer.readu8(map.Rocks, cell - 1)
	if order == 0 then
		local column, row = Grid.At(grid, cell)
		order = InnerConfig.Rocks[rockAt(townId, grid, GridConfig.Grids[grid].Order, column, row, layer)].Order
		buffer.writeu8(map.Rocks, cell - 1, order)
	end
	return ROCKS[order], layer
end

function Inner.Layer(grid: GridId, cell: number): number
	if InnerConfig.Strata[grid] == nil then
		return 1
	end
	local column, row = Grid.At(grid, cell)
	return layerAt(grid, column, row)
end

-- How much longer this cell takes to dig than plain rock beside the entrance
function Inner.Toil(townId: number, grid: GridId, cell: number): number
	local rock, layer = Inner.Rock(townId, grid, cell)
	if rock == nil then
		return 1
	end
	return InnerConfig.Rocks[rock].Toil * InnerConfig.Layers[layer].Toil
end

-- What the rock of this cell gives when it is dug for the first time
function Inner.Gives(townId: number, grid: GridId, cell: number): { [string]: number }
	local rock, layer = Inner.Rock(townId, grid, cell)
	local gives: { [string]: number } = {}
	if rock then
		gives.Stone = InnerConfig.Stone
		for good, amount in InnerConfig.Rocks[rock].Gives do
			gives[good] = (gives[good] or 0) + amount * InnerConfig.Layers[layer].Gives
		end
	end
	return gives
end

-- Places ----------------------------------------------------------------------------------------------------------------

local NONE: { Spot } = table.freeze({} :: { Spot })

-- Every hidden place of this town's cave, found or not. Do not write into it.
function Inner.Spots(townId: number, grid: GridId): { Spot }
	local map = mapOf(townId, grid)
	return if map then map.Spots else NONE
end

-- The place this cell belongs to, found or not
function Inner.SpotAt(townId: number, grid: GridId, cell: number): Spot?
	local map = mapOf(townId, grid)
	return if map then map.At[cell] else nil
end

local function inner(state: KingdomState): Inner
	local now = state.Inner
	if now == nil then
		now = { Found = {}, Heart = 0, Shards = 0 }
		state.Inner = now
	end
	return now :: Inner
end

-- What a state knows of its inside; made if it is missing
function Inner.Of(state: KingdomState): Inner
	return inner(state)
end

function Inner.IsFound(state: KingdomState, spot: Spot): boolean
	local now = state.Inner
	return now ~= nil and now.Found[spot.Key] == true
end

-- The found place at this cell, for the screens
function Inner.PlaceAt(state: KingdomState, grid: GridId, cell: number): Spot?
	local spot = Inner.SpotAt(state.TownId, grid, cell)
	return if spot and Inner.IsFound(state, spot) then spot else nil
end

-- The found places of a cave
function Inner.Found(state: KingdomState, grid: GridId): { Spot }
	local found: { Spot } = {}
	for _, spot in Inner.Spots(state.TownId, grid) do
		if Inner.IsFound(state, spot) then
			table.insert(found, spot)
		end
	end
	return found
end

-- Whether any cell of a place is open, so that there is something of it to see. What was found stays found when its cells
-- are filled again (undo), but then plain rock hides it. `isOpen`: of a cell of its grid.
function Inner.IsBare(spot: Spot, isOpen: (cell: number) -> boolean): boolean
	for _, cell in spot.Cells do
		if isOpen(cell) then
			return true
		end
	end
	return false
end

-- Rock cells of places not found yet that lie beside open ground: there the wall shows a hint (Place.Hint). cell → PlaceId
function Inner.Hints(state: KingdomState, grid: GridId): { [number]: PlaceId }
	local hints: { [number]: PlaceId } = {}
	local land = state.Land[grid]
	local config = GridConfig.Grids[grid]
	if land == nil or config.Kind == "Deck" then
		return hints
	end
	local cells = land.Cells
	for _, spot in Inner.Spots(state.TownId, grid) do
		if not Inner.IsFound(state, spot) then
			for _, cell in spot.Cells do
				local column, row = Grid.At(grid, cell)
				local beside = (column > 1 and Grid.IsDug(cells, cell - 1))
					or (column < config.Columns and Grid.IsDug(cells, cell + 1))
					or (row > 1 and Grid.IsDug(cells, cell - config.Columns))
					or (row < config.Rows and Grid.IsDug(cells, cell + config.Columns))
				if beside then
					hints[cell] = spot.Id
				end
			end
		end
	end
	return hints
end

-- A found place with a pool keeps water in its cells of a cavern (CAVERNS.md): Grid asks here
if GridConfig.Caverns then
	Grid.Springs(function(state: KingdomState, grid: GridId, cell: number): boolean
		local spot = Inner.SpotAt(state.TownId, grid, cell)
		return spot ~= nil and InnerConfig.Places[spot.Id].Pool == true and Inner.IsFound(state, spot)
	end)
end

-- Digging ---------------------------------------------------------------------------------------------------------------

-- Call when a cell is dug for the first time. Marks a place as found and says what the cell brings; the caller puts the
-- goods and coins into the town, tells the people `Spot.Text`, and opens `Opens`. `glimpse`: only a part of the cell is
-- open (CARVING.md): the place is found, but the rock of the cell itself gives nothing yet.
function Inner.Unearth(state: KingdomState, grid: GridId, cell: number, glimpse: boolean?): Find
	local townId = state.TownId
	local find: Find = { Goods = if glimpse then {} else Inner.Gives(townId, grid, cell), Coins = 0, Mood = 0 }
	local spot = Inner.SpotAt(townId, grid, cell)
	if spot == nil or Inner.IsFound(state, spot) then
		return find
	end
	local now = inner(state)
	now.Found[spot.Key] = true
	lasting[now] = nil
	local place = InnerConfig.Places[spot.Id]
	local rich = InnerConfig.Layers[spot.Layer].Gives
	for good, amount in place.Gives or {} :: { [string]: number } do
		find.Goods[good] = (find.Goods[good] or 0) + amount * rich
	end
	find.Coins = math.floor((place.Coins or 0) * rich)
	find.Mood = place.Mood or 0
	now.Shards += place.Shards or 0
	find.Spot = spot
	if place.Opens then
		local opens: { number } = {}
		local cells = state.Land[grid].Cells
		for _, other in spot.Cells do
			if other ~= cell and not Grid.IsDug(cells, other) then
				table.insert(opens, other)
			end
		end
		find.Opens = opens
	end
	return find
end

-- What lasts -----------------------------------------------------------------------------------------------------------

-- Goods per minute from the places found. Do not write into it.
function Inner.Yields(state: KingdomState): { [string]: number }
	local now = state.Inner
	if now == nil or next(now.Found) == nil then
		return NOTHING
	end
	local known = lastingOf(now)
	if known.Yields then
		return known.Yields
	end
	local yields: { [string]: number } = {}
	known.Yields = yields
	for _, grid in CAVES do
		for _, spot in Inner.Spots(state.TownId, grid) do
			local gives = InnerConfig.Places[spot.Id].Yields
			if gives and now.Found[spot.Key] then
				for good, amount in gives do
					yields[good] = (yields[good] or 0) + amount
				end
			end
		end
	end
	return yields
end

-- Lasting mood from the places found and the heart, 0..InnerConfig.MostCheer
function Inner.Cheer(state: KingdomState): number
	local now = state.Inner
	if now == nil then
		return 0
	end
	local known = lastingOf(now)
	if known.Cheer then
		return known.Cheer
	end
	local cheer = now.Heart * InnerConfig.Heart.Cheer
	for _, grid in CAVES do
		for _, spot in Inner.Spots(state.TownId, grid) do
			if now.Found[spot.Key] then
				cheer += InnerConfig.Places[spot.Id].Cheer or 0
			end
		end
	end
	cheer = math.min(InnerConfig.MostCheer, cheer)
	known.Cheer = cheer
	return cheer
end

-- Whether a kind of building works with fire: it makes with the heart, or burns coal
function Inner.IsFiery(kind: string): boolean
	local config = CityConfig[kind]
	if config == nil then
		return false
	end
	local makes = config.Makes
	local uses = config.Uses
	return (makes ~= nil and makes.From == "Heart") or (uses ~= nil and uses.Coal ~= nil)
end

-- The found place whose warmth reaches a cell, if any, and how much more a fiery building makes there (1 = no more)
function Inner.WarmthAt(state: KingdomState, grid: GridId, cell: number): (number, Spot?)
	local now = state.Inner
	if now == nil or InnerConfig.Strata[grid] == nil then
		return 1, nil
	end
	local column, row = Grid.At(grid, cell)
	local best, from = 1, nil :: Spot?
	for _, spot in Inner.Spots(state.TownId, grid) do
		local warmth = InnerConfig.Places[spot.Id].Warmth
		if warmth and now.Found[spot.Key] then
			local across = math.max(spot.Left - column, 0, column - spot.Right)
			local up = math.max(spot.Bottom - row, 0, row - spot.Top)
			if math.max(across, up) <= warmth.Range and warmth.Work > best then
				best, from = warmth.Work, spot
			end
		end
	end
	return best, from
end

-- How much more a building of this kind makes on this plot, from warmth and the heart: a factor of 1 or more
function Inner.WorkAt(state: KingdomState, kind: string, grid: GridId, plot: number): number
	local config = CityConfig[kind]
	local now = state.Inner
	if config == nil or now == nil then
		return 1
	end
	local work = 1
	local makes = config.Makes
	if makes and makes.From == "Heart" then
		work += now.Heart * InnerConfig.Heart.Work
	end
	if Inner.IsFiery(kind) then
		work *= (Inner.WarmthAt(state, grid, plot))
	end
	return work
end

-- The heart --------------------------------------------------------------------------------------------------------------

function Inner.Heart(state: KingdomState): number
	local now = state.Inner
	return if now then now.Heart else 0
end

function Inner.Shards(state: KingdomState): number
	local now = state.Inner
	return if now then now.Shards else 0
end

-- The next level of the heart, or nil when it is full grown
function Inner.NextHeart(state: KingdomState): InnerConfig.HeartLevel?
	return InnerConfig.Heart.Levels[Inner.Heart(state) + 1]
end

function Inner.CanGrowHeart(state: KingdomState): (boolean, string?)
	local level = Inner.NextHeart(state)
	if level == nil then
		return false, "Your heart is as big as a heart can be."
	end
	local shards = Inner.Shards(state)
	if shards < level.Shards then
		local missing = level.Shards - shards
		return false,
			if missing == 1
				then "Your heart needs one more shard. Dig far from the door to find it."
				else `Your heart needs {missing} more shards. They lie far from the door, in every part of you.`
	end
	for good, amount in level.Cost do
		if (state.Goods[good] or 0) < amount then
			return false, `Your heart needs {amount} {string.lower(good)}.`
		end
	end
	return true, nil
end

-- Pays and grows the heart by one level
function Inner.GrowHeart(state: KingdomState): (boolean, string?)
	local allowed, reason = Inner.CanGrowHeart(state)
	if not allowed then
		return false, reason
	end
	local level = Inner.NextHeart(state) :: InnerConfig.HeartLevel
	for good, amount in level.Cost do
		state.Goods[good] -= amount
	end
	local now = inner(state)
	now.Heart += 1
	lasting[now] = nil
	return true, nil
end

-- A factor on how fast the people dig
function Inner.DigBoost(state: KingdomState): number
	return 1 + Inner.Heart(state) * InnerConfig.Heart.Dig
end

-- A factor on the golem's health in fights and in the Deep
function Inner.HealthBoost(state: KingdomState): number
	return 1 + Inner.Heart(state) * InnerConfig.Heart.Health
end

-- Saving -----------------------------------------------------------------------------------------------------------------

-- What to store: plain tables only
function Inner.Export(state: KingdomState): { Found: { string }, Heart: number }?
	local now = state.Inner
	if now == nil or (now.Heart == 0 and next(now.Found) == nil) then
		return nil
	end
	local found: { string } = {}
	for key in now.Found do
		table.insert(found, key)
	end
	table.sort(found)
	return { Found = found, Heart = now.Heart }
end

-- Reads what Export gave into a state whose land is there already, trusting nothing: unknown places are dropped, shards are
-- counted again from the places. A place with an open cell counts as found, whatever was saved: towns from before there
-- were places, and towns that were laid out rather than dug.
function Inner.Import(state: KingdomState, saved: any)
	local now: Inner = { Found = {}, Heart = 0, Shards = 0 }
	state.Inner = now
	if type(saved) ~= "table" then
		saved = {}
	end
	local wanted: { [string]: boolean } = {}
	if type(saved.Found) == "table" then
		for _, key in saved.Found do
			if type(key) == "string" then
				wanted[key] = true
			end
		end
	end
	for _, grid in CAVES do
		local land = state.Land[grid]
		for _, spot in Inner.Spots(state.TownId, grid) do
			local open = wanted[spot.Key]
			if not open and land then
				for _, cell in spot.Cells do
					if Grid.IsDug(land.Cells, cell) then
						open = true
						break
					end
				end
			end
			if open then
				now.Found[spot.Key] = true
				now.Shards += InnerConfig.Places[spot.Id].Shards or 0
			end
		end
	end
	local heart = if type(saved.Heart) == "number" and saved.Heart == saved.Heart then math.floor(saved.Heart) else 0
	heart = math.clamp(heart, 0, #InnerConfig.Heart.Levels)
	-- Never more than the shards allow
	while heart > 0 and InnerConfig.Heart.Levels[heart].Shards > now.Shards do
		heart -= 1
	end
	now.Heart = heart
end

return table.freeze(Inner)
