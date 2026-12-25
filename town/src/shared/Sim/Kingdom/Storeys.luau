--!strict
-- The floors above each other in a cavern (STOREYS.md): building the stairs to one, and laying its floor cell by cell. A cell
-- marked for floor waits in state.Marks of the storey, in the order it was marked; Kingdom/Digging calls Work with what the
-- diggers can do. What a floor may lie over is Carve.CanFloor's to say. Pure.
local Carve = require(script.Parent.Parent.Parent.Carve)
local CityConfig = require(script.Parent.Parent.Parent.Config.CityConfig)
local Core = require(script.Parent.Core)
local Grid = require(script.Parent.Parent.Parent.Grid)
local GridConfig = require(script.Parent.Parent.Parent.Config.GridConfig)
local KingdomTypes = require(script.Parent.Parent.Parent.KingdomTypes)
local StoreyConfig = require(script.Parent.Parent.Parent.Config.StoreyConfig)

type KingdomState = KingdomTypes.KingdomState
type KingdomEvent = KingdomTypes.KingdomEvent
type GridId = KingdomTypes.GridId
type Goods = KingdomTypes.Goods

local Storeys = {}

-- Every storey, a cavern's lower one before its higher one; none with the caverns off
local IDS: { GridId } = {}
for _, id in Grid.Ids do
	if Grid.Shape(id).Storey then
		table.insert(IDS, id)
	end
end
Storeys.Ids = table.freeze(IDS)

local function isStorey(id: any): boolean
	return type(id) == "string" and table.find(IDS, id :: GridId) ~= nil
end

local PLENTY = `That's plenty of floor! We'll lay these {StoreyConfig.MostMarks} first.`

type Ground = { Well: { number }, Landing: { number }, Way: number } -- cells, the same numbers below and above
local grounds: { [GridId]: Ground } = {}
for _, id in IDS do
	local at = StoreyConfig.Storeys[id].Stairs
	local ground: Ground = { Well = {}, Landing = {}, Way = Grid.Cell(id, at.Column, at.Row) }
	for cell = 1, Grid.Count(id) do
		if Grid.IsWell(id, cell) then
			table.insert(ground.Well, cell)
		elseif Grid.IsLanding(id, cell) then
			table.insert(ground.Landing, cell)
		end
	end
	grounds[id] = ground
end

-- Stairs ---------------------------------------------------------------------------------------------------------------

function Storeys.Cost(id: GridId): (Goods, number)
	local price = StoreyConfig.Price[GridConfig.Grids[id].Storey :: number]
	return price.Goods, price.Coins
end

-- What is on the ground where the stairs go; nil when it is free
local function taken(state: KingdomState, id: GridId): string?
	local from = StoreyConfig.Storeys[id].Stairs.From :: GridId
	local ground, below = grounds[id], state.Land[from].Cells
	for _, cell in ground.Well do
		local letter = string.sub(below, cell, cell)
		local standing = Grid.BuildingAt(from, state.Buildings, cell)
		if standing then
			return `The {CityConfig[standing.Kind].Name} stands where the stairs go. Move it first.`
		elseif letter == "0" then
			return "Dig out the place for the stairs first."
		elseif letter == "x" then
			return "Lay a floor for the stairs first."
		elseif letter == "w" then
			return "Lay a floor over the pool first."
		elseif letter == "r" and cell ~= ground.Way then
			return "Clear the road where the stairs go first."
		end
	end
	return nil
end

-- Why the place itself has no room for the stairs and their landing; nil when it has
local function blocked(state: KingdomState, id: GridId): string?
	local why = taken(state, id)
	if why then
		return why
	end
	local cavern = GridConfig.Grids[id].Over :: GridId
	local ground = grounds[id]
	local rock = Carve.Rock(cavern, state.Land[cavern])
	local lowest = math.min(Carve.Lowest(cavern, rock, ground.Well), Carve.Lowest(cavern, rock, ground.Landing))
	if lowest < 1 then
		return "Dig out the place for the stairs first."
	end
	local low = Carve.RaiseFirst(lowest, StoreyConfig.Needs[GridConfig.Grids[id].Storey :: number])
	if low then
		return low
	end
	for _, cells in { ground.Well, ground.Landing } do
		for _, cell in cells do
			local tall = Carve.TooTall(state, id, cell)
			if tall then
				return `The {tall} is too tall for a floor there.`
			end
		end
	end
	return nil
end

-- The cells of the stairs and their landing whose ceiling is too low for them, on the floor they start from; empty as well
-- while more than that is wrong with the place
function Storeys.Low(state: KingdomState, id: GridId): { number }
	local from = StoreyConfig.Storeys[id].Stairs.From :: GridId
	local list: { number } = {}
	if state.Open[id] or not state.Open[from] then
		return list
	end
	local cavern = GridConfig.Grids[id].Over :: GridId
	local rock, needed =
		Carve.Rock(cavern, state.Land[cavern]), StoreyConfig.Needs[GridConfig.Grids[id].Storey :: number]
	for _, cells in { grounds[id].Well, grounds[id].Landing } do
		for _, cell in cells do
			local now = Carve.CeilingAt(cavern, rock, cell)
			if now < 1 then
				return {}
			elseif now < needed then
				table.insert(list, cell)
			end
		end
	end
	return list
end

-- Whether nothing is in the way of the stairs but, at most, a low ceiling
function Storeys.HasPlace(state: KingdomState, id: GridId): boolean
	return state.Open[StoreyConfig.Storeys[id].Stairs.From :: GridId] == true
		and taken(state, id) == nil
		and (#Storeys.Low(state, id) > 0 or blocked(state, id) == nil)
end

-- The way's cell on the floor they start from, and above: where to look for them
function Storeys.Way(id: GridId): number
	return grounds[id].Way
end

-- Whether the stairs to a storey can be built now; if not, why.
function Storeys.CanOpen(state: KingdomState, id: any): (boolean, string?)
	if not isStorey(id) then
		return false, "There is no floor like that."
	elseif state.Open[id] then
		return false, "The stairs are there already."
	end
	for _, below in Grid.Storeys(id) do
		if below == id then
			break
		elseif not state.Open[below] then
			local config = GridConfig.Grids[below]
			return false,
				if config.Over
					then "Build the stairs to the floor below it first."
					else `The {config.Name} opens when {config.People} people live here.`
		end
	end
	local why = blocked(state, id)
	if why then
		return false, why
	end
	local goods, coins = Storeys.Cost(id)
	return Core.CanPay(state, goods, coins)
end

-- The way's cell on the floor the stairs start from becomes a road, which is what people walk on; the rest of their place is free
local function stand(state: KingdomState, id: GridId)
	local land = state.Land[StoreyConfig.Storeys[id].Stairs.From :: GridId]
	land.Cells = Grid.Set(land.Cells, grounds[id].Way, "r")
end

-- Builds the stairs and their landing.
function Storeys.Open(state: KingdomState, id: any): (boolean, string?)
	local allowed, reason = Storeys.CanOpen(state, id)
	if not allowed then
		return false, reason
	end
	local goods, coins = Storeys.Cost(id)
	Core.Pay(state, goods, coins)
	state.Land[id] = { Cells = Grid.Start(id), Found = Grid.Searched(id) }
	state.Open[id] = true
	stand(state, id)
	local events = Core.Memory(state).Pending
	table.insert(events, { Kind = "StoreyOpened", Grid = id })
	Core.TellOnce(state, events, id, "We built stairs inside you, and a floor over our own heads!")
	return true, nil
end

-- Floor ----------------------------------------------------------------------------------------------------------------

local function marked(state: KingdomState, id: GridId): { number }?
	return if state.Marks then state.Marks[id] else nil
end

local function keep(state: KingdomState, id: GridId, list: { number })
	local marks: { [GridId]: { number } } = state.Marks or {}
	marks[id] = (if #list > 0 then list else nil) :: any
	state.Marks = if next(marks) then marks else nil
end

-- Whether any cell waits for its floor
function Storeys.Waits(state: KingdomState): boolean
	for _, id in IDS do
		if marked(state, id) then
			return true
		end
	end
	return false
end

-- Marks cells for floor. Returns how many are new, and why not all of them, if there is something to say.
function Storeys.Mark(state: KingdomState, id: GridId, cells: { number }): (number, string?)
	local list = table.clone(marked(state, id) or {} :: { number })
	local known: { [number]: boolean } = {}
	for _, cell in list do
		known[cell] = true
	end
	local room = StoreyConfig.MostMarks
	for _, other in IDS do
		room -= #(marked(state, other) or {} :: { number })
	end
	local count, reason = 0, nil :: string?
	for _, cell in cells do
		if known[cell] or not Grid.IsCell(id, cell) then
			continue
		end
		local allowed, problem = Grid.CanMark(state, id, cell)
		if not allowed then
			reason = reason or problem
		elseif count >= room then
			keep(state, id, list)
			return count, PLENTY
		else
			known[cell] = true
			count += 1
			table.insert(list, cell)
		end
	end
	if count > 0 then
		keep(state, id, list)
		-- They wait for it, and dig meanwhile; the player should know why nothing happens
		local paid, short = Core.CanPay(state, StoreyConfig.Cell, 0)
		return count, if paid then nil else short
	end
	return count, reason
end

-- Lays floor for this much work, in cells of plain digging: the first marks first, one that can't be got at yet once others
-- lie beside it. Each cell is paid when it is laid; without the wood for one nothing is laid. Returns the work used, and the
-- cell that comes next if the work was used up before the marks were.
function Storeys.Work(state: KingdomState, work: number, events: { KingdomEvent }): (number, GridId?, number?)
	local spent = 0
	work += 1e-6
	for _, id in IDS do
		local list = marked(state, id)
		if list == nil then
			continue
		end
		local laid: { number }, done: { [number]: boolean } = {}, {}
		local following: number? = nil
		local before = -1
		while following == nil and #laid > before do
			before = #laid
			for _, cell in list do
				if done[cell] or not Grid.CanPaint(state, id, cell, "Floor") then
					continue
				elseif not Core.CanPay(state, StoreyConfig.Cell, 0) then
					break
				elseif spent + StoreyConfig.Toil > work then
					following = cell
					break
				end
				spent += StoreyConfig.Toil
				Core.Pay(state, StoreyConfig.Cell, 0)
				local land = state.Land[id]
				land.Cells = Grid.Set(land.Cells, cell, ".")
				done[cell] = true
				table.insert(laid, cell)
			end
		end
		local kept: { number } = {}
		for _, cell in list do
			if string.sub(state.Land[id].Cells, cell, cell) == "x" then
				table.insert(kept, cell)
			end
		end
		if #kept < #list then
			keep(state, id, kept)
		end
		if #laid > 0 then
			local memory = Core.Memory(state)
			memory.Painted.Floor = (memory.Painted.Floor or 0) + #laid
			table.insert(events, { Kind = "Painted", Grid = id, Cells = laid, Id = "Floor" })
		end
		if following then
			return spent, id, following
		end
	end
	return spent, nil, nil
end

-- Saves ----------------------------------------------------------------------------------------------------------------

local function giveBack(state: KingdomState, goods: Goods, times: number)
	for good, amount in goods do
		state.Goods[good] += amount * times -- more than the stores hold, if need be
	end
end

local function price(state: KingdomState, storey: number)
	giveBack(state, StoreyConfig.Price[storey].Goods, 1)
	state.Coins += StoreyConfig.Price[storey].Coins
end

-- After the land was read, before the buildings: every storey that the save calls open is put right, so that its stairs
-- stand, its floor lies over open ground and the ceiling over it is as high as the rules of today want it. What can't be is taken
-- away and paid back. `resized`: grids whose land means nothing any more; a storey over such a cavern goes with it.
function Storeys.Restore(state: KingdomState, resized: { [any]: boolean })
	for _, id in IDS do
		if not state.Open[id] then
			continue
		end
		local config = GridConfig.Grids[id]
		local cavern, storey = config.Over :: GridId, config.Storey :: number
		local ground, land = grounds[id], state.Land[id]
		local under = state.Land[cavern]
		local rock = Carve.Rock(cavern, under)
		local fits = not resized[cavern]
		for _, below in Grid.Storeys(id) do
			if below == id then
				break
			end
			fits = fits and state.Open[below] == true
		end
		local from = state.Land[StoreyConfig.Storeys[id].Stairs.From :: GridId]
		for _, cell in ground.Well do
			local letter = string.sub(from.Cells, cell, cell)
			fits = fits and (letter == "." or letter == "r") and Carve.CeilingAt(cavern, rock, cell) > 0
		end
		for _, cell in ground.Landing do
			fits = fits and Carve.CeilingAt(cavern, rock, cell) > 0
		end
		local floor: { number }, lost = {}, 0
		local cells = land.Cells
		for cell = 1, #cells do
			if string.sub(cells, cell, cell) == "x" then
				continue
			elseif fits and Carve.CeilingAt(cavern, rock, cell) > 0 then
				table.insert(floor, cell)
			else
				land.Cells = Grid.Set(land.Cells, cell, "x")
				lost += if Grid.IsLanding(id, cell) or Grid.IsWell(id, cell) then 0 else 1
			end
		end
		giveBack(state, StoreyConfig.Cell, lost)
		if not fits then
			state.Open[id] = false
			land.Cells = Grid.Start(id)
			price(state, storey)
			continue
		end
		table.move(ground.Well, 1, #ground.Well, #floor + 1, floor)
		under.Rock = Carve.Lift(cavern, rock, floor, StoreyConfig.Needs[storey])
		for _, cell in ground.Well do
			if string.sub(from.Cells, cell, cell) == "r" and cell ~= ground.Way then
				from.Cells = Grid.Set(from.Cells, cell, ".")
			end
		end
		stand(state, id)
	end
end

-- With the caverns off there are no storeys: what a save has of them is paid back, the stairs, the floor and (Kingdom/Save)
-- the buildings on them.
function Storeys.PayBack(state: KingdomState, open: { [any]: any }, land: { [any]: any })
	for name, storey in StoreyConfig.Storeys do
		if (GridConfig.Grids :: any)[name] or open[name] ~= true then
			continue
		end
		price(state, storey.Storey)
		local entry = land[name]
		local cells = if type(entry) == "table" then entry.Cells else nil
		if type(cells) == "string" then
			local size = GridConfig.CavernSizes[storey.Over :: GridId]
			local _, floor = string.gsub(string.sub(cells, 1, size.Columns * size.Rows), "[.r]", "")
			local by = storey.Stairs.Landing
			local born = 1 + (by.Right - by.Left + 1) * (by.Back - by.Front + 1)
			giveBack(state, StoreyConfig.Cell, math.max(0, floor - born))
		end
	end
end

return table.freeze(Storeys)
