--!strict
-- What keeps a building from the roads (Building.Lacks == "Road"): the real gap on the shortest way from it to the
-- heart, wherever that is. A road that ends at the way into the chest is not what is missing when rock in the chest is in
-- the way. Pure. One search from the heart answers for every building, and it is kept until the land or the buildings
-- change, so it can be asked many times a second.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityUiConfig = require(Shared.Config.CityUiConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local KingdomTypes = require(Shared.KingdomTypes)

type State = KingdomTypes.KingdomState
type Building = KingdomTypes.Building
type GridId = KingdomTypes.GridId
type Tool = KingdomTypes.Tool

export type Gap = {
	-- "Door": no road touches it. "Short": a road or tunnel leaves it, and ends too early in its own district.
	-- "Far": all is well where it stands, and something is missing in another district.
	Kind: "Door" | "Short" | "Far",
	Grid: GridId, -- where the gap is
	Cells: { number }, -- what is missing there, from the building's side
	Tool: Tool, -- what closes it: "Dig" or "Road"
	Next: GridId?, -- the district the way goes on to after the gap
	More: number, -- squares missing further on, in other districts
}

local ROCK, ROAD, FREE, NOTHING = string.byte("0"), string.byte("r"), string.byte("."), string.byte("x")
local FAR = math.huge
local COSTS = CityUiConfig.Gap

local CityGap = {}

-- Every cell of every grid has a number: its grid's first one plus its own
local first: { [GridId]: number } = {}
local gridAt: { GridId } = {}
local total = 0
for _, id in Grid.Ids do
	first[id] = total
	for cell = 1, Grid.Count(id) do
		gridAt[total + cell] = id
	end
	total += Grid.Count(id)
end

-- The foot of every stairs to a storey, whose way the rules know from above alone → the cell where they come up
local up: { [number]: number } = {}
for _, id in Grid.Ids do
	for cell = 1, Grid.Count(id) do
		local way = Grid.WayTo(id, cell)
		if way and Grid.StairsAt(way.Grid, way.Cell) == id then
			up[first[way.Grid] + way.Cell] = first[id] + cell
		end
	end
end

type Search = {
	Lands: { [GridId]: string },
	Open: { [GridId]: boolean },
	Sign: number, -- of the buildings
	Cost: { number }, -- per cell: squares that are missing on the best way from the heart to it, itself counted
	Back: { number }, -- per cell: the next one towards the heart, 0 at the heart
	Missing: { boolean }, -- per cell: whether nobody can walk there as it is
}
local kept: Search? = nil
local before: Search? = nil -- the one asked for before: the town as it is and as it will be are asked for in turn

local function cellsOf(state: State, id: GridId): string
	local land = state.Land[id]
	return if land then land.Cells else Grid.Start(id)
end

local function signOf(state: State): number
	local sign = #state.Buildings
	for index, building in state.Buildings do
		sign = (sign * 31 + building.Id * 7 + building.Plot * 4 + building.Turn + index) % 2147483647
	end
	return sign
end

-- What it takes to walk into each cell: 0 where people walk now, a number where something has to be dug or laid first,
-- FAR where nothing can be done.
local function prices(state: State): ({ number }, { boolean })
	local price: { number } = table.create(total, FAR)
	local missing: { boolean } = table.create(total, false)
	for _, id in Grid.Ids do
		if not state.Open[id] then
			continue
		end
		local cells, from = cellsOf(state, id), first[id]
		if Grid.Of(id).Kind == "Cave" then
			for cell = 1, Grid.Count(id) do
				local rock = string.byte(cells, cell) == ROCK
				price[from + cell] = if rock then COSTS.Rock else 0
				missing[from + cell] = rock
			end
		else
			local owner = Grid.Owner(id, state.Buildings)
			for cell = 1, Grid.Count(id) do
				local ground = string.byte(cells, cell)
				if ground == ROAD then
					price[from + cell] = 0
				elseif ground ~= NOTHING and owner[cell] == nil then
					price[from + cell] = if ground == FREE
						then COSTS.Ground
						elseif ground == ROCK then COSTS.Ground + COSTS.Rock -- in a cavern: dug first, then a road
						else COSTS.Painted
					missing[from + cell] = true
				end
			end
		end
	end
	return price, missing
end

local function search(state: State): Search
	local price, missing = prices(state)
	local cost: { number } = table.create(total, FAR)
	local back: { number } = table.create(total, 0)
	-- Cells wait in a list for each cost, the cheapest first: all costs are small whole numbers
	local lists: { { number } } = { {} }
	local heart = GridConfig.Heart
	for row = heart.Bottom, heart.Top do
		for column = heart.Left, heart.Right do
			local node = first[heart.Grid] + Grid.Cell(heart.Grid, column, row)
			cost[node] = 0
			missing[node] = false -- where every way ends: nothing has to be laid there, although it is no road
			table.insert(lists[1], node)
		end
	end
	local at = 1
	while at <= #lists do
		local list = lists[at]
		local index = 1
		while index <= #list do
			local node = list[index]
			index += 1
			if cost[node] ~= at - 1 then
				continue -- reached more cheaply since
			end
			local id = gridAt[node]
			local cell = node - first[id]
			local shape = Grid.Of(id)
			local columns = shape.Columns
			local column = (cell - 1) % columns + 1
			local way = Grid.WayTo(id, cell)
			for side = 1, 6 do
				local beside = 0
				if side == 1 then
					beside = if column > 1 then node - 1 else 0
				elseif side == 2 then
					beside = if column < columns then node + 1 else 0
				elseif side == 3 then
					beside = if cell > columns then node - columns else 0
				elseif side == 4 then
					beside = if cell + columns <= columns * shape.Rows then node + columns else 0
				elseif side == 6 then
					beside = up[node] or 0
				elseif way then
					beside = first[way.Grid] + way.Cell
				end
				if beside > 0 and price[beside] < FAR then
					local sum = at - 1 + price[beside]
					if sum < cost[beside] then
						cost[beside], back[beside] = sum, node
						while #lists < sum + 1 do
							table.insert(lists, {} :: { number })
						end
						table.insert(lists[sum + 1], beside)
					end
				end
			end
		end
		at += 1
	end
	local lands: { [GridId]: string } = {}
	for _, id in Grid.Ids do
		lands[id] = cellsOf(state, id)
	end
	return {
		Lands = lands,
		Open = table.clone(state.Open),
		Sign = signOf(state),
		Cost = cost,
		Back = back,
		Missing = missing,
	}
end

local function known(state: State): Search
	local sign = signOf(state)
	for _, last in { kept or false, before or false } :: { any } do
		if last and last.Sign == sign then
			local same = true
			for _, id in Grid.Ids do
				same = same and last.Lands[id] == cellsOf(state, id) and last.Open[id] == (state.Open[id] == true)
			end
			if same then
				if last ~= kept then
					kept, before = last, kept
				end
				return last
			end
		end
	end
	local new = search(state)
	for _, id in Grid.Ids do
		new.Open[id] = state.Open[id] == true
	end
	kept, before = new, kept
	CityGap.Searches += 1
	return new
end

-- How often the land was searched: for tests of how little it takes.
CityGap.Searches = 0

-- In a cavern the rock on the way has to go before a road can lie there: then that is the gap.
local function rockFirst(state: State, gap: Gap): Gap
	if gap.Tool ~= "Road" then
		return gap
	end
	local cells, rock = cellsOf(state, gap.Grid), {} :: { number }
	for _, cell in gap.Cells do
		if string.byte(cells, cell) == ROCK then
			table.insert(rock, cell)
		end
	end
	if #rock > 0 then
		gap.Tool, gap.Cells = "Dig", rock
	end
	return gap
end

-- The gap on the shortest way from a building to the heart: nil when a way leads there as it is, or when none can be
-- made at all.
function CityGap.Find(state: State, building: Building): Gap?
	local found = known(state)
	local from, best = 0, FAR
	for _, cell in Grid.Doors(building.Grid, building.Kind, building.Plot, building.Turn) do
		local node = first[building.Grid] + cell
		if found.Cost[node] < best then
			from, best = node, found.Cost[node]
		end
	end
	if from == 0 or best == 0 then
		return nil
	end
	local gap: Gap? = nil
	local node, steps, left = from, 0, false
	while node > 0 do
		steps += 1
		local id = gridAt[node]
		local missing = found.Missing[node]
		if gap == nil then
			if missing then
				local cave = Grid.Of(id).Kind == "Cave"
				local new: Gap = {
					Kind = if id ~= building.Grid then "Far" elseif steps == 1 and not cave then "Door" else "Short",
					Grid = id,
					Cells = { node - first[id] },
					Tool = if cave then "Dig" else "Road",
					Next = nil,
					More = 0,
				}
				gap = new
			end
		elseif id ~= gap.Grid and not left then
			left = true
			gap.Next = id
			gap.More += if missing then 1 else 0
		elseif missing and not left then
			table.insert(gap.Cells, node - first[id])
		elseif missing then
			gap.More += 1
		end
		node = found.Back[node]
	end
	return if gap then rockFirst(state, gap) else nil
end

-- The squares of road that would join a building to the town, if they are few, all of them beside it in its own district, and
-- a road can be laid there: what the player is offered while it is still in hand.
function CityGap.Missing(state: State, building: Building, most: number): { number }?
	local gap = CityGap.Find(state, building)
	if
		gap == nil
		or gap.Grid ~= building.Grid
		or gap.Tool ~= "Road"
		or gap.More > 0
		or gap.Kind == "Far"
		or #gap.Cells > most
	then
		return nil
	end
	for _, cell in gap.Cells do
		if not Grid.CanPaint(state, gap.Grid, cell, "Road") then
			return nil
		end
	end
	return gap.Cells
end

-- What is missing for a way from the heart into a district, one step at a time: the gap that is nearest to the heart, so
-- that people can walk to it. nil when a way leads there, or when none can be made yet.
function CityGap.Way(state: State, id: GridId): Gap?
	local found = known(state)
	local node, best = 0, FAR
	for cell = first[id] + 1, first[id] + Grid.Count(id) do
		if found.Cost[cell] < best then
			node, best = cell, found.Cost[cell]
		end
	end
	if node == 0 or best == 0 then
		return nil
	end
	local gap: Gap? = nil
	local came: GridId? = nil -- the district the way goes on to from this one
	local all = 0
	while node > 0 do
		local on = gridAt[node]
		if found.Missing[node] then
			all += 1
			if gap == nil or gap.Grid ~= on then
				local new: Gap = {
					Kind = "Far",
					Grid = on,
					Cells = {},
					Tool = if Grid.Of(on).Kind == "Cave" then "Dig" else "Road",
					Next = came,
					More = 0,
				}
				gap = new
			end
			table.insert((gap :: Gap).Cells, node - first[on])
		end
		local back = found.Back[node]
		if back > 0 and gridAt[back] ~= on then
			came = on
		end
		node = back
	end
	if gap then
		gap.More = all - #gap.Cells
	end
	return if gap then rockFirst(state, gap) else nil
end

local function squares(count: number): string
	return if count == 1 then "1 square" else `{count} squares`
end

-- A sentence for the building's card and for the player who asked to be shown.
function CityGap.Words(building: Building, gap: Gap): string
	local count = squares(#gap.Cells)
	local are = if #gap.Cells == 1 then "is" else "are"
	local name = Grid.Of(gap.Grid).Name
	local cave = gap.Tool == "Dig"
	if gap.Kind == "Far" then
		local fine = if Grid.Of(building.Grid).Kind == "Cave" then "The tunnel is fine" else "The road is fine"
		return if cave
			then `{fine}, but {count} of rock in the {name} {are} in the way. Dig through!`
			else `{fine}, but {count} of road {are} missing on the {name}.`
	elseif cave then
		return `{count} of rock {are} in the way of its road. Dig through!`
	end
	local on = if gap.Next then ` to the way into the {Grid.Of(gap.Next).Name}` else ""
	return if gap.Kind == "Door"
		then `No road touches it. Draw {count} of road{on}.`
		else `Its road ends {count} short. Draw on{on}!`
end

-- What to do now for a way into a district. `left` squares are not marked yet; what is marked, people dig by themselves.
function CityGap.WayWords(gap: Gap, left: number): string
	local to = Grid.Of(gap.Next or gap.Grid).Name
	if gap.Tool ~= "Dig" then
		return `Draw {squares(left)} of road, towards the {to}.`
	end
	return if left == 0 then `Your people are digging towards the {to}.` else `Dig {squares(left)}, towards the {to}.`
end

-- The same in a few words, for a key.
function CityGap.Brief(gap: Gap): string
	if gap.Kind == "Far" then
		return if gap.Tool == "Dig"
			then `Rock in the {Grid.Of(gap.Grid).Name}`
			else `No road on the {Grid.Of(gap.Grid).Name}`
	elseif gap.Tool == "Dig" then
		return "Rock in the way"
	end
	return if gap.Kind == "Door" then "No road beside it" else "Road too short"
end

return CityGap
