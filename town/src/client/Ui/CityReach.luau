--!strict
-- Which rock that is marked for digging nobody can get to: not now, and not when all the other marks are dug either
-- (KINGDOM.md, "Digging takes time"). The people dig a marked cell when Grid.CanPaint allows "Dig" there, which asks for
-- open space beside it; so from the marks that can be dug now the digging spreads through the marks beside them, and
-- what it never comes to stays rock. Pure, and kept until the land, the marks or the buildings change, so that the
-- screens may ask after every change. tests/ui_run compares it with what KingdomSim.Step digs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Carve = require(Shared.Carve)
local Carving = require(Shared.Sim.Kingdom.Carving)
local CityConfig = require(Shared.Config.CityConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local KingdomTypes = require(Shared.KingdomTypes)

type State = KingdomTypes.KingdomState
type GridId = KingdomTypes.GridId

-- Why a cell is out of reach. `Why` is Grid's own sentence when the rock may not go as things are: it holds something
-- up, or its district is closed. `Floor` names the building that stands on it when a floor under that would set it free.
export type Stuck = { Far: boolean, Why: string?, Floor: string? }
export type Reach = {
	Marks: number, -- in all caves
	Stuck: number, -- of them out of reach
	Cells: { [GridId]: { number } }, -- those, lowest first
	Of: { [GridId]: { [number]: Stuck } },
}
export type Count = {
	Marks: number,
	Stuck: number,
	Far: number, -- no way leads there, or only past rock that may not go
	Floor: string?, -- a floor under this building frees some of them
	Why: string?, -- Grid's reason for the first that may not go
}

local DUG = string.byte("1")

local CityReach = {}

local caves: { GridId } = {}
for _, id in Grid.Ids do
	if GridConfig.Grids[id].Kind ~= "Deck" then
		table.insert(caves, id)
	end
end

-- The building whose floor would free this rock, if the rules agree that it would
local function floorFor(state: State, id: GridId, cells: string, cell: number): string?
	local above = cell + GridConfig.Grids[id].Columns
	if above > #cells or string.byte(cells, above) ~= DUG or not Grid.CanPaint(state, id, above, "Floor") then
		return nil
	end
	local standing = Grid.BuildingAt(id, state.Buildings, above)
	if standing == nil then
		return nil
	end
	local with = table.clone(state)
	with.Land = table.clone(state.Land)
	with.Land[id] = {
		Cells = Grid.Set(cells, above, Grid.Leaves("Floor")),
		Found = state.Land[id].Found,
		Rock = state.Land[id].Rock,
	}
	return if Grid.CanMark(with, id, cell) then CityConfig[standing.Kind].Name else nil
end

-- A cavern is dug nook by nook (CARVING.md): the marked cells of which no nook is ever come to. What may not go is not
-- marked there in the first place.
local function lookInCavern(state: State, id: GridId, reach: Reach)
	local cells = if state.Marks then state.Marks[id] else nil
	if cells == nil then
		return
	end
	local shape = Carve.Shape(id)
	local rock = Carve.Rock(id, state.Land[id])
	local waits: { [number]: boolean } = {}
	for _, nook in if state.Carving then state.Carving[id] or {} else {} do
		waits[nook] = true
	end
	for _, cell in cells do
		local a, b, c, d = Carve.NooksOf(id, cell)
		if not (waits[a] or waits[b] or waits[c] or waits[d]) then
			-- One of a stroke by cells that is still on its way
			for _, nook in { a, b, c, d } do
				waits[nook] = Carve.LevelAt(rock, nook) == 0
			end
		end
	end
	local function beside(nook: number, visit: (near: number) -> boolean): boolean
		local column = (nook - 1) % shape.Columns
		return (column > 0 and visit(nook - 1))
			or (column < shape.Columns - 1 and visit(nook + 1))
			or (nook > shape.Columns and visit(nook - shape.Columns))
			or (nook + shape.Columns <= shape.Count and visit(nook + shape.Columns))
	end
	local queue: { number } = {}
	local come: { [number]: boolean } = {}
	for nook, is in waits do
		if
			is
			and beside(nook, function(near)
				return Carve.LevelAt(rock, near) > 0 and Carving.IsTrodden(state, id, near)
			end)
		then
			come[nook] = true
			table.insert(queue, nook)
		end
	end
	local at = 1
	while at <= #queue do
		beside(queue[at], function(near)
			if waits[near] and not come[near] then
				come[near] = true
				table.insert(queue, near)
			end
			return false
		end)
		at += 1
	end
	local stuck: { number } = {}
	local of: { [number]: Stuck } = {}
	for _, cell in cells do
		reach.Marks += 1
		local ever = false
		for _, nook in { Carve.NooksOf(id, cell) } do
			ever = ever or come[nook] == true
		end
		if not ever and of[cell] == nil then
			table.insert(stuck, cell)
			of[cell] = { Far = true }
		end
	end
	if #stuck > 0 then
		table.sort(stuck)
		reach.Stuck += #stuck
		reach.Cells[id], reach.Of[id] = stuck, of
	end
end

local function look(state: State): Reach
	local reach: Reach = { Marks = 0, Stuck = 0, Cells = {}, Of = {} }
	for _, id in caves do
		local list = if state.Marks then state.Marks[id] else nil
		local land = state.Land[id]
		if list == nil or #list == 0 or land == nil then
			continue
		elseif Carve.Is(id) then
			lookInCavern(state, id, reach)
			continue
		end
		local columns, count = GridConfig.Grids[id].Columns, #land.Cells
		-- On a storey the marks are floor to be laid, on from the stairs
		local tool: KingdomTypes.Tool = if GridConfig.Grids[id].Kind == "Storey" then "Floor" else "Dig"
		-- 1: marked and may go; 2: the digging gets there
		local kind: { [number]: number } = {}
		local queue: { number } = {}
		local whys: { [number]: string } = {}
		for _, cell in list do
			if kind[cell] then
				continue
			end
			reach.Marks += 1
			local may, why = Grid.CanMark(state, id, cell)
			if not may then
				kind[cell] = 0
				whys[cell] = why or ""
			elseif Grid.CanPaint(state, id, cell, tool) then
				kind[cell] = 2
				table.insert(queue, cell)
			else
				kind[cell] = 1
			end
		end
		local at = 1
		while at <= #queue do
			local cell = queue[at]
			at += 1
			local column = (cell - 1) % columns
			for index = 1, 4 do
				local near = if index == 1
					then (if column > 0 then cell - 1 else 0)
					elseif index == 2 then (if column < columns - 1 then cell + 1 else 0)
					elseif index == 3 then cell - columns
					else cell + columns
				if near >= 1 and near <= count and kind[near] == 1 then
					kind[near] = 2
					table.insert(queue, near)
				end
			end
		end
		local stuck: { number } = {}
		local of: { [number]: Stuck } = {}
		for cell, how in kind do
			if how ~= 2 then
				local why = whys[cell]
				table.insert(stuck, cell)
				of[cell] = {
					Far = how == 1,
					Why = if why and why ~= "" then why else nil,
					Floor = if how == 0 and tool == "Dig" then floorFor(state, id, land.Cells, cell) else nil,
				}
			end
		end
		if #stuck > 0 then
			table.sort(stuck)
			reach.Stuck += #stuck
			reach.Cells[id], reach.Of[id] = stuck, of
		end
	end
	return reach
end

-- What the last answer was worked out from: per cave its land and its marks, then every building in a cave
local kept: Reach? = nil
local key: { any } = {}

-- Walks over all that the answer depends on. With `write` it notes it down; without, it says whether it is as noted.
local function walk(state: State, write: boolean): boolean
	local at = 0
	local function step(value: any): boolean
		at += 1
		if write then
			key[at] = value
			return true
		end
		return key[at] == value
	end
	for _, id in caves do
		local land = state.Land[id]
		local list = if state.Marks then state.Marks[id] else nil
		local open = state.Open == nil or state.Open[id] == true
		if not (step(if land then land.Cells else "") and step(open) and step(if list then #list else 0)) then
			return false
		end
		for _, cell in list or {} do
			if not step(cell) then
				return false
			end
		end
		-- Nobody changes a list of nooks in place, nor the rock
		if Carve.Is(id) and not (step(land and land.Rock) and step(state.Carving and state.Carving[id])) then
			return false
		end
	end
	for _, building in state.Buildings do
		if GridConfig.Grids[building.Grid].Kind == "Cave" then
			if not (step(building.Kind) and step(building.Grid) and step(building.Plot)) then
				return false
			end
		end
	end
	if write then
		for index = #key, at + 1, -1 do
			key[index] = nil
		end
		return true
	end
	return key[at + 1] == nil
end

-- Everything that is marked and out of reach, in all caves.
function CityReach.Of(state: State): Reach
	local last = kept
	if last and walk(state, false) then
		return last
	end
	local reach = look(state)
	kept = reach
	walk(state, true)
	return reach
end

-- How many marks there are and how many of them are out of reach, and what would help. In one cave, or among some of
-- its cells (those of a stroke: only the marked ones count), or everywhere.
function CityReach.Count(state: State, id: GridId?, cells: { number }?): Count
	local reach = CityReach.Of(state)
	local count: Count = { Marks = 0, Stuck = 0, Far = 0 }
	local function add(stuck: Stuck)
		count.Stuck += 1
		count.Far += if stuck.Far then 1 else 0
		count.Floor = count.Floor or stuck.Floor
		count.Why = count.Why or (if stuck.Far then nil else stuck.Why)
	end
	if id and cells then
		local marked: { [number]: boolean } = {}
		for _, cell in (state.Marks and state.Marks[id]) or {} do
			marked[cell] = true
		end
		local of = reach.Of[id] or {}
		for _, cell in cells do
			if marked[cell] then
				marked[cell] = nil -- once
				count.Marks += 1
				if of[cell] then
					add(of[cell])
				end
			end
		end
		return count
	end
	for _, cave in caves do
		if id == nil or cave == id then
			local list = (state.Marks and state.Marks[cave]) or {}
			local seen: { [number]: boolean } = {}
			for _, cell in list do
				count.Marks += if seen[cell] then 0 else 1
				seen[cell] = true
			end
			local of = reach.Of[cave] or {}
			for _, cell in reach.Cells[cave] or {} do
				add(of[cell])
			end
		end
	end
	return count
end

-- Some of a cave's cells that are out of reach, `most` at most and spread evenly over all of them: where a sign goes.
function CityReach.Signs(state: State, id: GridId, most: number): { number }
	local all = CityReach.Of(state).Cells[id]
	if all == nil or #all <= most then
		return all or {}
	end
	local signs: { number } = {}
	for index = 1, most do
		signs[index] = all[math.floor((index - 0.5) * #all / most) + 1]
	end
	return signs
end

return CityReach
