--!strict
-- The whole kingdom, as numbers (KINGDOM.md). Pure Luau: no services, no Instances, no randomness, no clock but the `dt` it
-- is given, so the same inputs always make the same kingdom and the `luau` CLI can test it.
--
-- `KingdomState` is exactly what clients receive. What only the simulation needs lives beside it (Kingdom/Core, `Memory`);
-- Export saves both. The work is done in Sim/Kingdom: Economy (workers, weather, goods, coins), Life (people, quakes,
-- castle), Requests, Layout (who reaches what), Plans (planning, moving, what a place is worth) and Save. Here
-- are the public functions and all actions.
local BoardingSim = require(script.Parent.BoardingSim)
local Carve = require(script.Parent.Parent.Carve)
local CarveConfig = require(script.Parent.Parent.Config.CarveConfig)
local Carving = require(script.Parent.Kingdom.Carving)
local CityConfig = require(script.Parent.Parent.Config.CityConfig)
local Core = require(script.Parent.Kingdom.Core)
local Digging = require(script.Parent.Kingdom.Digging)
local Economy = require(script.Parent.Kingdom.Economy)
local Expeditions = require(script.Parent.Expeditions)
local Parties = require(script.Parent.Parties)
local Trade = require(script.Parent.Trade)
local GoodsConfig = require(script.Parent.Parent.Config.GoodsConfig)
local GolemConfig = require(script.Parent.Parent.Config.GolemConfig)
local Grid = require(script.Parent.Parent.Grid)
local GridConfig = require(script.Parent.Parent.Config.GridConfig)
local Inner = require(script.Parent.Parent.Inner)
local InnerConfig = require(script.Parent.Parent.Config.InnerConfig)
local KingdomTypes = require(script.Parent.Parent.KingdomTypes)
local Layout = require(script.Parent.Kingdom.Layout)
local Life = require(script.Parent.Kingdom.Life)
local PeopleConfig = require(script.Parent.Parent.Config.PeopleConfig)
local Plans = require(script.Parent.Kingdom.Plans)
local PowerConfig = require(script.Parent.Parent.Config.PowerConfig)
local CliffConfig = require(script.Parent.Parent.Config.CliffConfig)
local Cliffs = require(script.Parent.Parent.Cliffs)
local Mass = require(script.Parent.Parent.Mass)
local LinkConfig = require(script.Parent.Parent.Config.LinkConfig)
local MassConfig = require(script.Parent.Parent.Config.MassConfig)
local PowerPrice = require(script.Parent.Parent.PowerPrice)
local Requests = require(script.Parent.Kingdom.Requests)
local Save = require(script.Parent.Kingdom.Save)
local SaveConfig = require(script.Parent.Parent.Config.SaveConfig)
local Storeys = require(script.Parent.Kingdom.Storeys)
local Shelves = require(script.Parent.Kingdom.Shelves)
local StoreyConfig = require(script.Parent.Parent.Config.StoreyConfig)
local TownConfig = require(script.Parent.Parent.Config.TownConfig)
local Types = require(script.Parent.Parent.Types)

type KingdomState = KingdomTypes.KingdomState
type KingdomEvent = KingdomTypes.KingdomEvent
type Building = KingdomTypes.Building
type GridId = KingdomTypes.GridId
type Tool = KingdomTypes.Tool
type Goods = KingdomTypes.Goods

local KINGDOM = TownConfig.Kingdom

local KingdomSim = {}

function KingdomSim.new(townId: number, name: string): KingdomState
	local goods: Goods, limits: Goods, rates = {}, {}, {}
	for _, good in Core.Goods do
		goods[good], limits[good] = GoodsConfig[good].Start, GoodsConfig[good].Limit
		rates[good] = { In = 0, Out = 0 }
	end
	local open: any, power = {}, {}
	for _, id in Grid.Ids do
		-- A storey opens by its stairs, never by people (STOREYS.md)
		open[id] = Grid.Earned(id, KINGDOM.StartPeople)
	end
	for id in PowerConfig do
		power[id] = 0
	end
	local people: any, homes: any, workers: any, needs: any = {}, {}, {}, {}
	for _, rank in Core.Ranks do
		people[rank], homes[rank], needs[rank] = 0, 0, {}
		workers[rank] = { Free = 0, Needed = 0 }
	end
	people.Settlers = KINGDOM.StartPeople
	local land = Grid.NewLand()
	for id, ground in land do
		ground.Rock = if Carve.Is(id) then Carve.Start(id) else nil
	end
	return {
		Version = Save.Version,
		TownId = townId,
		Name = name,
		Land = land,
		Open = open,
		Buildings = {},
		Goods = goods,
		Limits = limits,
		Rates = rates,
		Coins = KINGDOM.StartCoins,
		CoinsPerMinute = 0,
		People = people,
		Homes = homes,
		Workers = workers,
		Needs = needs,
		Mood = 0.6,
		Castle = { Rank = 0, Walls = 0, Moat = 0 },
		Power = power,
		Mass = {},
		Cliffs = {},
		Links = {},
		Expeditions = {},
		Trade = Trade.new(),
		Army = {},
		Tier = 1,
		Culture = { Sun = 0, Rain = 0, Sea = 0, Peak = 0, Wind = 0, Rest = 0 },
		Request = nil,
		Flood = 0,
		Legends = {},
		NextId = 1,
		Clock = 0,
		Residents = {},
		Discoveries = {},
		Helped = {},
		Golem = GolemConfig.Default,
		MostPeople = KINGDOM.StartPeople,
		Totals = {
			Quakes = 0,
			FriendSeconds = 0,
			NightSeconds = 0,
			Visitors = 0,
			Mined = 0,
			MobsBeaten = 0,
			Deepest = 0,
			Depth = 0,
			Finds = 0,
			Expeditions = 0,
			Caravans = 0,
			Fights = 0,
			Dug = 0,
		},
	}
end

-- Moves the kingdom `dt` seconds on. Returns what happened, in order.
function KingdomSim.Step(state: KingdomState, sensors: Types.Sensors, dt: number): { KingdomEvent }
	local memory = Core.Memory(state)
	local events = memory.Pending
	memory.Pending = {}
	if not (dt > 0 and dt < math.huge) then
		return events
	end
	state.Clock += dt
	local resting = sensors.StillSeconds >= TownConfig.RestSeconds

	Life.Quake(state, memory, sensors, dt, events)
	Plans.Step(state, dt, events)
	Life.Construct(state, resting, dt, events)
	Core.Refresh(state)
	Layout.Refresh(state)
	Economy.Step(state, memory, sensors, dt, events)
	Economy.Homes(state)
	Digging.Step(state, memory, dt, events)
	Life.Flood(state, memory, sensors, dt, events)
	Life.People(state, memory, resting, dt, events)
	Life.Rise(state, dt, events)
	Life.Grow(state, events)
	Life.Remember(state, sensors, resting, dt, events)
	Life.Explore(state, memory, sensors, dt, events)
	memory.Look -= dt
	if memory.Look <= 0 then
		memory.Look = 1
		Life.Castle(state, memory, events)
		Life.Dream(state, events)
		Life.Welcome(state, memory, 1, events)
	end
	for _, event in Expeditions.Step(state, dt) do
		table.insert(events, event)
	end
	local spot = memory.Spot
	for _, event in Trade.Step(state, dt, if spot then spot.X else nil, if spot then spot.Z else nil) do
		table.insert(events, event)
	end
	Requests.Step(state, memory, sensors, dt, events)
	table.clear(memory.Painted)
	return events
end

-- Building ---------------------------------------------------------------------------------------------------------

-- What a building costs this town today: goods and coins.
function KingdomSim.CostOf(state: KingdomState, kind: string): (Goods, number)
	return Core.CostOf(state, kind)
end

function KingdomSim.CultureProgress(state: KingdomState, kind: string): number
	return Core.CultureProgress(state, kind)
end

function KingdomSim.MainCulture(state: KingdomState): string?
	return Core.MainCulture(state)
end

-- Whether it is known, wanted and paid for, wherever it may go; for the building menu.
function KingdomSim.CanAfford(state: KingdomState, kind: string): (boolean, string?)
	local config = CityConfig[kind]
	if config == nil then
		return false, "Nobody knows how to build that."
	elseif state.MostPeople < config.People then
		return false, `We need {config.People} people to build that.`
	end
	if config.OnlyOne then
		local _, total = Core.Count(state, kind)
		if total > 0 then
			return false, `One {config.Name} is plenty.`
		end
	end
	local known, why = Core.Unlocked(state, kind)
	if not known then
		return false, why
	end
	local cost, coins = Core.CostOf(state, kind)
	return Core.CanPay(state, cost, coins)
end

-- Whether it can be built there now; if not, a reason to show the player.
function KingdomSim.CanBuild(
	state: KingdomState,
	kind: string,
	grid: GridId,
	plot: number,
	turn: number
): (boolean, string?)
	if CityConfig[kind] == nil or not Grid.IsCell(grid, plot) or not (turn >= 0 and turn <= 3 and turn % 1 == 0) then
		return false, "We can't build that there."
	end
	local fits, problem = Grid.Fits(state, grid, kind, plot, turn)
	if not fits then
		return false, problem or "We can't build that there."
	end
	local full = Plans.Full(state)
	if full then
		return false, full
	end
	return KingdomSim.CanAfford(state, kind)
end

function KingdomSim.Build(
	state: KingdomState,
	kind: string,
	grid: GridId,
	plot: number,
	turn: number
): (boolean, string?)
	local allowed, reason = KingdomSim.CanBuild(state, kind, grid, plot, turn)
	if not allowed then
		return false, reason
	end
	local cost, coins = Core.CostOf(state, kind)
	Core.Pay(state, cost, coins)
	Plans.Raise(state, kind, grid, plot, turn, nil)
	return true, nil
end

-- Planning, moving and what a place is worth (KINGDOM.md, "City planning"; Kingdom/Plans) --------------------------

-- Whether one of this kind may be laid out there to be built later. Goods and coins don't matter.
function KingdomSim.CanPlan(
	state: KingdomState,
	kind: string,
	grid: GridId,
	plot: number,
	turn: number
): (boolean, string?)
	return Plans.CanPlan(state, kind, grid, plot, turn)
end

-- A row of one kind, at most TownConfig.Kingdom.Planning.MostRow plots. With `now`, each is built if it can be paid at
-- this moment and planned if not; else all are planned. Returns how many were built, how many planned, and a reason
-- when some could be neither.
function KingdomSim.Plan(
	state: KingdomState,
	kind: string,
	grid: GridId,
	plots: { number },
	turn: number,
	now: boolean
): (number, number, string?)
	return Plans.Plan(state, kind, grid, plots, turn, now)
end

-- Takes the plans with these ids away, or all of them. Returns how many.
function KingdomSim.Unplan(state: KingdomState, ids: { number }?): number
	return Plans.Unplan(state, ids)
end

-- true: the plans are laid out only, and nothing of them is built until this is false again.
function KingdomSim.SetPlansWait(state: KingdomState, wait: boolean)
	Plans.SetWait(state, wait)
end

function KingdomSim.CanMove(
	state: KingdomState,
	buildingId: number,
	grid: GridId,
	plot: number,
	turn: number
): (boolean, string?)
	return Plans.CanMove(state, buildingId, grid, plot, turn)
end

-- Puts a building or a site somewhere else, also in another district. Free; everything but the place stays.
function KingdomSim.Move(
	state: KingdomState,
	buildingId: number,
	grid: GridId,
	plot: number,
	turn: number
): (boolean, string?)
	return Plans.Move(state, buildingId, grid, plot, turn)
end

-- The homes a service of this kind would reach from there, and how many of them have no such service yet. `moving`: the
-- Id of the building in the player's hand, if it is one that stands already.
function KingdomSim.Cover(
	state: KingdomState,
	kind: string,
	grid: GridId,
	plot: number,
	turn: number,
	moving: number?
): Plans.Cover
	return Plans.Cover(state, kind, grid, plot, turn, moving)
end

-- Which services would reach a house there.
function KingdomSim.Around(state: KingdomState, grid: GridId, plot: number, turn: number): { [string]: boolean }
	return Plans.Around(state, grid, plot, turn)
end

-- Wood for a full repair; nil when there is nothing to repair.
function KingdomSim.RepairCost(state: KingdomState, buildingId: number): number?
	local building = Core.Find(state, buildingId)
	if building == nil or not Core.Finished(building) or building.Health >= 1 then
		return nil
	end
	local goods = 0
	for _, amount in CityConfig[building.Kind].Cost do
		goods += amount
	end
	return math.ceil(goods * KINGDOM.RepairShare * (1 - building.Health))
end

function KingdomSim.Repair(state: KingdomState, buildingId: number): (boolean, string?)
	local building = Core.Find(state, buildingId)
	local cost = KingdomSim.RepairCost(state, buildingId)
	if building == nil or cost == nil then
		return false, "Nothing to repair here."
	elseif state.Goods.Wood < cost then
		return false, `We need {math.ceil(cost - state.Goods.Wood)} more wood. Resting mends things too.`
	end
	state.Goods.Wood -= cost
	building.Health = 1
	Core.Refresh(state)
	table.insert(Core.Memory(state).Pending, { Kind = "Repaired", BuildingId = buildingId })
	return true, nil
end

-- What taking it down gives back: half, or everything from a building site and from what may move (the Keep, wonders).
function KingdomSim.RemoveGives(state: KingdomState, buildingId: number): (Goods, number)
	local building = Core.Find(state, buildingId)
	local back: Goods = {}
	if building == nil then
		return back, 0
	end
	local config = CityConfig[building.Kind]
	local share = if building.Progress < 1 or config.OnlyOne then 1 else KINGDOM.RemoveShare
	local cost, coins = Core.CostOf(state, building.Kind)
	for level = 1, building.Level - 1 do
		local step = if config.Levels then config.Levels[level] else nil
		local rise = if building.Kind == "House" then PeopleConfig.Ranks[Core.Ranks[level]].Rise else nil
		local more = step or rise
		if more then
			for good, amount in more.Cost do
				cost[good] = (cost[good] or 0) + amount
			end
			coins += more.Coins
		end
	end
	for good, amount in cost do
		back[good] = math.floor(amount * share)
	end
	return back, math.floor(coins * share)
end

function KingdomSim.Remove(state: KingdomState, buildingId: number): (boolean, string?)
	local building, index = Core.Find(state, buildingId)
	if building == nil or index == nil then
		return false, "Nothing stands here."
	end
	local goods, coins = KingdomSim.RemoveGives(state, buildingId)
	table.remove(state.Buildings, index)
	Core.Refresh(state)
	for good, amount in goods do
		if CityConfig[building.Kind].OnlyOne then
			state.Goods[good] += amount -- a Keep that moves must not lose stones to a full store
		else
			Core.Give(state, good, amount)
		end
	end
	state.Coins += coins
	return true, nil
end

-- Rising -----------------------------------------------------------------------------------------------------------

-- What the next level of a House or Keep costs; nil when there is none.
function KingdomSim.RiseCost(state: KingdomState, buildingId: number): (Goods?, number)
	local building = Core.Find(state, buildingId)
	if building == nil then
		return nil, 0
	end
	local levels = CityConfig[building.Kind].Levels
	if building.Kind == "House" then
		local rise = PeopleConfig.Ranks[Core.Ranks[building.Level]].Rise
		if rise then
			return table.clone(rise.Cost), rise.Coins
		end
	elseif levels and levels[building.Level] then
		return table.clone(levels[building.Level].Cost), levels[building.Level].Coins
	end
	return nil, 0
end

-- What a house still needs before its people ask to rise: keys of GoodsConfig, "Food", services, "Road", "Repair", or "People"
-- while too many of its beds are empty.
function KingdomSim.Missing(state: KingdomState, buildingId: number): { string }
	local building = Core.Find(state, buildingId)
	local missing: { string } = {}
	if building == nil or building.Kind ~= "House" then
		return missing
	end
	local layout = Layout.Of(state)
	local rank = Core.Ranks[building.Level]
	if not Core.Standing(building) then
		table.insert(missing, "Repair")
	end
	if layout.Reach[building.Id] == nil then
		table.insert(missing, "Road")
	end
	for _, need in Core.NeedsOf[rank] do
		if Core.Asks(state, need.Id) then
			local met = if need.Service
				then Economy.Served(layout, building, need.Id)
				else (state.Needs :: any)[rank][need.Id] or 0
			if met < KINGDOM.MetFrom then
				table.insert(missing, need.Id)
			end
		end
	end
	if (state.People :: any)[rank] < (state.Homes :: any)[rank] * 0.75 then
		table.insert(missing, "People")
	end
	return missing
end

-- Why the ceiling over a building, or the next floor, hangs too low for its next level; nil when it does not
function KingdomSim.LowRoof(state: KingdomState, building: Building): string?
	local land = state.Land[building.Grid]
	return (Carve.TooLow(building.Grid, land, building.Kind, building.Level + 1, building.Plot, building.Turn, state))
end

function KingdomSim.CanRise(state: KingdomState, buildingId: number): (boolean, string?)
	local building = Core.Find(state, buildingId)
	if building == nil or not Core.Finished(building) then
		return false, "Nothing can rise here yet."
	end
	local cost, coins = KingdomSim.RiseCost(state, buildingId)
	if cost == nil then
		return false,
			if building.Kind == "House" or building.Kind == "Keep"
				then "It can't get any finer."
				else "This is as big as it gets."
	end
	if building.Kind == "House" then
		if (building.Rise or 0) < 1 then
			local first = KingdomSim.Missing(state, buildingId)[1]
			if first == "Road" then
				return false, "This house needs a road."
			elseif first == "Repair" then
				return false, "This house needs mending first."
			elseif first == "People" then
				return false, "Some beds are still empty."
			elseif first then
				local good = GoodsConfig[first]
				return false, `They still miss {KingdomSim.NeedName(first, good ~= nil)}.`
			end
			return false, KingdomSim.LowRoof(state, building) or "They are happy. Give them a little time."
		end
	else
		local levels = CityConfig[building.Kind].Levels
		local step = if levels then levels[building.Level] else nil
		if step and state.MostPeople < step.People then
			return false, `We need {step.People} people for that.`
		elseif not Core.Standing(building) then
			return false, "It needs mending first."
		end
	end
	local low = KingdomSim.LowRoof(state, building)
	if low then
		return false, low
	end
	return Core.CanPay(state, cost, coins)
end

-- "bread", "food", "a school": a need as people say it
function KingdomSim.NeedName(need: string, _isGood: boolean?): string
	if need == "Food" then
		return "food"
	elseif GoodsConfig[need] then
		return string.lower(GoodsConfig[need].Name)
	end
	local config = CityConfig[need]
	local name = if config then config.Name else need
	return (if string.match(name, "^[AEIOU]") then "an " else "a ") .. string.lower(name) .. " nearby"
end

-- Gives a House or a Keep its next level. The people of a house change rank with it.
function KingdomSim.Rise(state: KingdomState, buildingId: number): (boolean, string?)
	local allowed, reason = KingdomSim.CanRise(state, buildingId)
	local building = Core.Find(state, buildingId)
	if not allowed or building == nil then
		return false, reason
	end
	local cost, coins = KingdomSim.RiseCost(state, buildingId)
	Core.Pay(state, cost :: Goods, coins)
	if building.Kind == "House" then
		local people: { [string]: number } = state.People :: any
		local from, to = Core.Ranks[building.Level], Core.Ranks[building.Level + 1]
		local beds = (state.Homes :: any)[from]
		local moving = PeopleConfig.Ranks[from].PerHouse * math.min(1, people[from] / math.max(1, beds))
		people[from] = math.max(0, people[from] - moving)
		people[to] += moving
	end
	building.Level += 1
	building.Rise = if building.Kind == "House" and building.Level < 4 then 0 else nil
	Core.Refresh(state)
	if CityConfig[building.Kind].Range then
		Layout.Forget(state) -- it reaches further now
	end
	table.insert(Core.Memory(state).Pending, { Kind = "Rose", BuildingId = buildingId, Amount = building.Level })
	return true, nil
end

-- Painting ---------------------------------------------------------------------------------------------------------

local FREE: Goods = table.freeze({} :: Goods)
-- The brushes that lay something at once; what they leave can be taken up again (Dig only marks)
local LAYING: { Tool } = { "Floor", "Road", "Water", "Wall", "Fill", "Clear" }
local laid: { [GridId]: { [string]: Goods } } = {}

-- What lies in the cells of a grid at a price: a letter of its land → what a cell of it cost
local function laidOn(grid: GridId): { [string]: Goods }
	local known = laid[grid]
	if known == nil and Grid.Shape(grid).Storey then
		known = { ["."] = StoreyConfig.Cell, r = (KINGDOM.Paint :: any).Road }
		laid[grid] = known
	elseif known == nil then
		known = {}
		for _, tool in LAYING do
			local cost: Goods? = (KINGDOM.Paint :: any)[tool]
			local leaves = Grid.Leaves(tool, grid)
			-- In a cavern Floor leaves plain floor, as digging does: that is worth nothing
			if cost and next(cost) and known[leaves] == nil and leaves ~= "." then
				known[leaves] = cost
			end
		end
		laid[grid] = known
	end
	return known
end

-- What one cell of a stroke costs. With the cell named: nothing where the brush only lays again what lay there when the
-- golem was born, a road of the first street. What is painted over comes off the price (KingdomSim.PaintBack).
function KingdomSim.PaintCost(tool: Tool, grid: GridId?, cell: number?): Goods
	local cost: Goods = (KINGDOM.Paint :: any)[tool] or FREE
	if grid and tool == "Floor" and Grid.Shape(grid).Storey then
		cost = StoreyConfig.Cell -- paid when it is laid, not when it is marked
	end
	if grid and cell and next(cost) and string.sub(Grid.Start(grid), cell, cell) == Grid.Leaves(tool, grid) then
		return FREE
	end
	return cost
end

-- What comes back when a cell with `now` in it (a letter of the land) is cleared or painted over: the price of the road,
-- wall or floor there, times TownConfig.Kingdom.PaintBack. Nothing for what lay there when the golem was born: that was
-- never paid for, and it costs nothing to lay again.
function KingdomSim.PaintBack(grid: GridId, cell: number, now: string): Goods
	local cost = laidOn(grid)[now]
	if cost == nil or KINGDOM.PaintBack <= 0 or string.sub(Grid.Start(grid), cell, cell) == now then
		return FREE
	end
	local back: Goods = {}
	for good, amount in cost do
		back[good] = amount * KINGDOM.PaintBack
	end
	return back
end

-- What painting a cell takes from the stores and what it puts into them, once what lay there is set against the price
local function strokeDue(grid: GridId, cell: number, tool: Tool, now: string): (Goods, Goods)
	local cost, back = KingdomSim.PaintCost(tool, grid, cell), KingdomSim.PaintBack(grid, cell, now)
	if next(back) == nil or next(cost) == nil then
		return cost, back
	elseif now == "." and Grid.Shape(grid).Storey then
		return cost, FREE -- a road lies on the floor, which stays
	end
	local pays: Goods, gets: Goods = {}, {}
	for good, amount in cost do
		local rest = amount - (back[good] or 0)
		if rest > 0 then
			pays[good] = rest
		end
	end
	for good, amount in back do
		local rest = amount - (cost[good] or 0)
		if rest > 0 then
			gets[good] = rest
		end
	end
	return pays, gets
end

-- Whether one cell can be painted now; if not, a reason, or nil when there is nothing to change. For "Dig" that is
-- whether it can be marked, and so it is for "Floor" on a storey.
function KingdomSim.CanPaint(state: KingdomState, grid: GridId, cell: number, tool: Tool): (boolean, string?)
	if tool == "Unmark" then
		local list = if state.Marks then state.Marks[grid] else nil
		return list ~= nil and table.find(list, cell) ~= nil, nil
	elseif tool == "Dig" or tool == "Floor" and Grid.Shape(grid).Storey then
		if tool == "Dig" and Grid.Shape(grid).Storey then
			return false, nil
		end
		return Grid.CanMark(state, grid, cell)
	end
	local allowed, reason = Grid.CanPaint(state, grid, cell, tool)
	if not allowed then
		return false, reason
	end
	local land = state.Land[grid]
	local now = string.sub(if land then land.Cells else Grid.Start(grid), cell, cell)
	return Core.CanPay(state, (strokeDue(grid, cell, tool, now)), 0)
end

-- Marks rock to be dug or takes the marks away, or fills, lays floors, roads, water and walls: as many of the cells as can
-- be. Returns how many changed; if none did, a reason to show the player, or nil when there was nothing to do. If not all of
-- them could be paid for or marked, both a number and a reason. Digging itself takes time (Kingdom/Digging). The events
-- come with the next step.
--
-- The price of what a cell held comes back, whatever takes it away (KingdomSim.PaintBack), as far as the stores have
-- room: every cell is worth its price or, as it was at birth, nothing, and a stroke takes or gives the difference. So no
-- round of strokes leaves more than there was, and undoing one gives back what it took.
--
-- On a storey (STOREYS.md) "Floor" only marks as well; "Unmark", and "Clear" on a marked cell, take the marks away.
function KingdomSim.Paint(state: KingdomState, grid: GridId, cells: { number }, tool: Tool): (number, string?)
	if state.Land[grid] == nil or (KINGDOM.Paint :: any)[tool] == nil then
		return 0, "There is nothing to paint there."
	end
	local storey = Grid.Shape(grid).Storey
	if tool == "Dig" then
		if storey then
			return 0, nil
		end
		return Digging.Mark(state, grid, cells)
	elseif tool == "Unmark" then
		return Digging.Unmark(state, grid, cells), nil
	elseif tool == "Floor" and storey then
		return Storeys.Mark(state, grid, cells)
	end
	local land = state.Land[grid]
	local leaves = Grid.Leaves(tool, grid)
	local fed = tool == "Clear" and (Grid.Shape(grid).Cavern or storey) -- a pool may come back, or the floor go
	local unmarked = if tool == "Clear" and storey then Digging.Unmark(state, grid, cells) else 0
	local changed: { number } = {}
	local reason, short = nil :: string?, nil :: string?
	-- Returns the cells that could not change
	local function pass(list: { number }, from: number, to: number): { number }
		local left: { number } = {}
		for index = from, to, if from <= to then 1 else -1 do
			local cell = list[index]
			local allowed, problem = Grid.CanPaint(state, grid, cell, tool)
			if allowed then
				local pays, gets = strokeDue(grid, cell, tool, string.sub(land.Cells, cell, cell))
				local paid, missing = Core.CanPay(state, pays, 0)
				if not paid then
					short = missing
					break
				end
				Core.Pay(state, pays, 0)
				for good, amount in gets do
					Core.Give(state, good, amount)
				end
				land.Cells = Grid.Set(land.Cells, cell, if fed then Grid.Paints(state, grid, cell, tool) else leaves)
				table.insert(changed, cell)
			else
				reason = reason or problem
				table.insert(left, cell)
			end
		end
		return left
	end
	local left = pass(cells, 1, #cells)
	-- Rock that would have walled something in (Grid.CanPaint) may come once the cells behind it are rock: the rest again
	-- from the other end, so that a tunnel can be filled from either side
	-- Floor that others hang on (Grid.CanPaint) goes the same way
	for _ = 1, if (tool == "Fill" or (tool == "Clear" and storey)) and short == nil then KINGDOM.FillPasses else 0 do
		local still = pass(left, #left, 1)
		if #still == #left then
			break
		end
		left = still
	end
	if #changed == 0 then
		return unmarked, if unmarked == 0 then short or reason else nil
	end
	local memory = Core.Memory(state)
	if Carve.Is(grid) then
		-- The nooks follow what became of their cells
		Carving.Tidy(state, grid)
		if tool == "Fill" then
			local nooks: { number } = {}
			for _, cell in changed do
				for _, nook in { Carve.NooksOf(grid, cell) } do
					table.insert(nooks, nook)
				end
			end
			table.insert(memory.Pending, { Kind = "Carved", Grid = grid, Nooks = nooks, Id = tool })
		end
	end
	table.insert(memory.Pending, { Kind = "Painted", Grid = grid, Cells = changed, Id = tool })
	memory.Painted[tool] = (memory.Painted[tool] or 0) + #changed
	return #changed + unmarked, short
end

-- What the stairs to a storey cost, with their landing: goods and coins
function KingdomSim.StoreyCost(id: GridId): (Goods, number)
	return Storeys.Cost(id)
end

-- Whether the stairs to a storey can be built now; if not, a reason to show the player.
function KingdomSim.CanOpenStorey(state: KingdomState, id: GridId): (boolean, string?)
	return Storeys.CanOpen(state, id)
end

-- The cells whose ceiling has to be raised before the stairs to a storey fit, and the cell to look at for them
function KingdomSim.LowForStorey(state: KingdomState, id: GridId): ({ number }, number)
	return Storeys.Low(state, id), Storeys.Way(id)
end

-- Builds the stairs up to a storey (STOREYS.md), a key of StoreyConfig.Storeys, and their landing. Its floor is laid with
-- KingdomSim.Paint(state, id, cells, "Floor").
function KingdomSim.OpenStorey(state: KingdomState, id: GridId): (boolean, string?)
	return Storeys.Open(state, id)
end

local CARVE_TOOLS: { [string]: boolean } = { Dig = true, Raise = true, Fill = true, Unmark = true, Undo = true }

-- A free stroke in a cavern (CARVING.md): the nooks of Carve.Stroke(grid, points, radius) are marked to be dug ("Dig") or to
-- have their ceiling raised by one level ("Raise"), or become rock again ("Fill", which only rubs out the mark of a marked
-- one), or lose their marks ("Unmark"). "Undo" takes back the last stroke of that cavern. Returns how many nooks that
-- was about, and a reason as KingdomSim.Paint does. `radius` is a place in CarveConfig.Radius.
function KingdomSim.Carve(
	state: KingdomState,
	grid: GridId,
	tool: KingdomTypes.CarveTool,
	points: { Vector2 },
	radius: number
): (number, string?)
	if state.Land[grid] == nil or not Carve.Is(grid) or not CARVE_TOOLS[tool] then
		return 0, "There is nothing to dig there."
	elseif tool ~= "Undo" and CarveConfig.Radius[radius] == nil then
		return 0, nil
	end
	return Carving.Stroke(state, grid, tool, points, radius)
end

-- Opens rock at once, as much of it as can be reached: for towns that are laid out rather than played (KingdomMaker).
-- Returns how many cells.
function KingdomSim.DigNow(state: KingdomState, grid: GridId, cells: { number }): number
	return if state.Land[grid] then Digging.Now(state, grid, cells) else 0
end

-- How many cells are marked to be dug
function KingdomSim.MarkCount(state: KingdomState): number
	return Digging.Count(state)
end

-- Everything else ----------------------------------------------------------------------------------------------------

function KingdomSim.CastleOf(state: KingdomState): { Rank: number, Walls: number, Moat: number }
	return Layout.Castle(state)
end

function KingdomSim.People(state: KingdomState): number
	return Core.People(state)
end

-- How well a rank lives, 0..1
function KingdomSim.Content(state: KingdomState, rank: string): number
	return Core.Content(state, rank)
end

-- How much more a building makes in this district, 1 = as its card says
function KingdomSim.Bonus(kind: string, grid: GridId): number
	return Economy.Bonus(kind, grid)
end

-- Puts goods (and "Coins") in the stores, as much as fits. Returns what fitted.
-- With `whole`, a good that does not fit completely goes in by whole pieces only.
function KingdomSim.Deposit(state: KingdomState, goods: Goods, whole: boolean?): Goods
	local fitted: Goods = {}
	for good, amount in goods do
		if type(amount) ~= "number" or not (amount > 0 and amount < math.huge) then
			continue
		elseif good == "Coins" then
			state.Coins += amount
			fitted.Coins = amount
		elseif GoodsConfig[good] then
			local room = state.Limits[good] - state.Goods[good]
			local fits = if whole and amount > room then math.max(0, math.floor(room)) else amount
			fitted[good] = if fits > 0 then Core.Give(state, good, fits) else 0
		end
	end
	return fitted
end

-- What the next level of a power costs; nil when there is none.
function KingdomSim.PowerCost(state: KingdomState, id: string): Goods?
	return PowerPrice(id, state.Power[id] or 0)
end

function KingdomSim.BuyPower(state: KingdomState, id: string): (boolean, string?)
	local config = PowerConfig[id]
	if config == nil then
		return false, "The anvil doesn't know that."
	end
	local cost = KingdomSim.PowerCost(state, id)
	if cost == nil then
		return false, `{config.Name} can't get any better.`
	end
	local allowed, reason = Core.CanPay(state, cost, 0)
	if not allowed then
		return false, reason
	end
	Core.Pay(state, cost, 0)
	state.Power[id] = (state.Power[id] or 0) + 1
	table.insert(Core.Memory(state).Pending, { Kind = "Powered", Id = id, Amount = state.Power[id] })
	return true, nil
end

-- Packs one more level of rock onto a part of the golem, or takes the topmost one off again for some of its stone.
function KingdomSim.PackMass(state: KingdomState, part: string, more: boolean): (boolean, string?)
	local config = MassConfig.Parts[part]
	if config == nil then
		return false, "There is no such part on you."
	end
	local level = state.Mass[part] or 0
	if more then
		local stone = Mass.Cost(level)
		if stone == nil then
			return false, `No more rock would hold on your {string.lower(config.Name)}.`
		end
		local allowed, reason = Core.CanPay(state, { Stone = stone }, 0)
		if not allowed then
			return false, reason
		end
		Core.Pay(state, { Stone = stone }, 0)
		level += 1
	else
		local stone = Mass.Refund(level)
		if stone == nil then
			return false, `There is no packed rock on your {string.lower(config.Name)}.`
		end
		local settled = state.Cliffs[part]
		if settled and #settled > Cliffs.Open(part, level - 1) then
			return false, "Somebody lives on that ledge. Clear it first."
		end
		local shelf = Shelves.Holds(state, part)
		if shelf then
			return false, `People built on the {string.lower(GridConfig.Grids[shelf].Name)}. Clear it first.`
		end
		Core.Give(state, "Stone", stone)
		level -= 1
	end
	state.Mass[part] = if level > 0 then level else nil
	for _, id in Shelves.Settle(state) do
		local name = GridConfig.Grids[id].Name
		table.insert(Core.Memory(state).Pending, { Kind = "DistrictUnlocked", Grid = id })
		Core.TellOnce(
			state,
			Core.Memory(state).Pending,
			id,
			`The rock grew a shelf: the {string.lower(name)}. We can build there!`
		)
	end
	Core.Refresh(state)
	table.insert(Core.Memory(state).Pending, { Kind = "Packed", Id = part, Amount = level })
	return true, nil
end

-- Puts something on the next free ledge of a part, or with no kind clears its last one for some of the price.
function KingdomSim.SettleCliff(state: KingdomState, part: string, kind: string?): (boolean, string?)
	local config = MassConfig.Parts[part]
	if config == nil or CliffConfig.LevelsPerLedge[part] == nil then
		return false, "There are no cliffs there."
	end
	local settled = state.Cliffs[part] or {}
	if kind == nil then
		local last = table.remove(settled)
		if last == nil then
			return false, `Nothing stands on the cliffs of your {string.lower(config.Name)}.`
		end
		for good, amount in Cliffs.Refund(last) do
			Core.Give(state, good, amount)
		end
	else
		local wanted = CliffConfig.Kinds[kind]
		if wanted == nil then
			return false, "Nobody knows how to build that."
		end
		if #settled >= Cliffs.Open(part, state.Mass[part] or 0) then
			return false, `No free ledge on your {string.lower(config.Name)}. Pack on more rock.`
		end
		local allowed, reason = Core.CanPay(state, wanted.Cost, 0)
		if not allowed then
			return false, reason
		end
		Core.Pay(state, wanted.Cost, 0)
		if next(state.Cliffs) == nil then
			Core.Legend(state, "The Brave Few: we moved out onto the cliff. Don't look down.")
		end
		table.insert(settled, kind)
	end
	state.Cliffs[part] = if #settled > 0 then settled else nil
	Core.Refresh(state)
	return true, nil
end

-- What the next level of a bridge or stairs costs; nil when there is none.
function KingdomSim.LinkCost(state: KingdomState, link: string): Goods?
	local built: { [string]: number } = state.Links or {}
	local level = LinkConfig.Levels[(built[link] or 0) + 1]
	return if LinkConfig.Links[link] and level then level.Cost else nil
end

function KingdomSim.CanLink(state: KingdomState, link: string): (boolean, string?)
	local config = LinkConfig.Links[link]
	if config == nil then
		return false, "Nothing leads there."
	elseif config.Own then
		return false, "Those steps come with the rock."
	end
	local cost = KingdomSim.LinkCost(state, link)
	if cost == nil then
		return false, "It can't get any better."
	end
	if ((state.Links or {})[link] or 0) == 0 then
		local allowed, reason = Grid.CanLink(state, link)
		if not allowed then
			return false, reason
		end
	end
	return Core.CanPay(state, cost, 0)
end

-- Builds a bridge or stairs between two towns, or its next level. Both ends become road.
function KingdomSim.Link(state: KingdomState, link: string): (boolean, string?)
	local allowed, reason = KingdomSim.CanLink(state, link)
	if not allowed then
		return false, reason
	end
	Core.Pay(state, KingdomSim.LinkCost(state, link) :: Goods, 0)
	local links = table.clone(state.Links or {})
	local level = (links[link] or 0) + 1
	links[link] = level
	state.Links = links
	if level == 1 then
		local a, b = Grid.LinkEnds(link)
		for _, place in { a, b } do
			local land = state.Land[place.Grid]
			land.Cells = Grid.Set(land.Cells, place.Cell, "r")
		end
	end
	Core.Refresh(state)
	table.insert(Core.Memory(state).Pending, { Kind = "Linked", Id = link, Amount = level })
	return true, nil
end

-- The heart grows by one level (INNER.md): it needs heart shards found in the caves, and goods.
function KingdomSim.GrowHeart(state: KingdomState): (boolean, string?)
	local done, reason = Inner.GrowHeart(state)
	if not done then
		return false, reason
	end
	local level = Inner.Heart(state)
	local text = `Your heart grew! It is a {InnerConfig.Heart.Levels[level].Name} now. We felt it in our feet.`
	Core.Legend(state, text)
	table.insert(Core.Memory(state).Pending, { Kind = "HeartGrew", Amount = level, Text = text })
	return true, nil
end

function KingdomSim.Send(state: KingdomState, place: string, people: number, seconds: number): (boolean, string?)
	return Expeditions.Send(state, place, people, seconds)
end

-- A party into the mine, without its player (Sim/Parties).
function KingdomSim.SendParty(
	state: KingdomState,
	level: number,
	hero: string,
	crew: KingdomTypes.Crew,
	seconds: number
): (boolean, string?)
	return Parties.Send(state, level, hero, crew, seconds)
end

-- May also have something to say when it worked: that the rest has to wait for room.
function KingdomSim.Unpack(state: KingdomState, expeditionId: number): (boolean, string?)
	return Expeditions.Unpack(state, expeditionId)
end

-- Where the golem stands above ground: caravans set out from there, and find it there when they come home.
function KingdomSim.StandAt(state: KingdomState, x: number, z: number)
	Core.Memory(state).Spot = { X = x, Z = z }
end

-- A caravan to one of the little kingdoms (TRADE.md). `back`: "Coins" or a good they sell.
function KingdomSim.SendCaravan(
	state: KingdomState,
	realm: string,
	good: string,
	back: string,
	again: boolean
): (boolean, string?)
	local spot = Core.Memory(state).Spot
	return Trade.Send(state, realm, good, back, again, if spot then spot.X else 0, if spot then spot.Z else 0)
end

function KingdomSim.CaravanAgain(state: KingdomState, id: number, again: boolean): (boolean, string?)
	return Trade.SetAgain(state, id, again)
end

function KingdomSim.MeetRealm(state: KingdomState, realm: string)
	for _, event in Trade.Meet(state, realm) do
		table.insert(Core.Memory(state).Pending, event)
	end
end

-- One more soldier of a kind of BoardingConfig.Trained, for the barracks.
function KingdomSim.Train(state: KingdomState, kind: string): (boolean, string?)
	return BoardingSim.Train(state, state.Army, kind)
end

-- What a golem did in the Deep: `Mined` and `MobsBeaten` since the last time, `Deepest` as the level it stands on,
-- `Finds` as a bit for everything it ever found there, `Depth` as the floor of the endless depths it stands on.
function KingdomSim.CountDeep(
	state: KingdomState,
	counts: {
		Mined: number?,
		MobsBeaten: number?,
		Deepest: number?,
		Depth: number?,
		Finds: number?,
	}
)
	local totals = state.Totals
	totals.Mined += math.max(0, counts.Mined or 0)
	totals.MobsBeaten += math.max(0, counts.MobsBeaten or 0)
	totals.Deepest = math.max(totals.Deepest, counts.Deepest or 0)
	totals.Depth = math.max(totals.Depth or 0, counts.Depth or 0)
	totals.Finds = bit32.bor(totals.Finds or 0, counts.Finds or 0)
end

-- Whether the golem may be made of this stone; if not, a reason to show the player.
function KingdomSim.CanPickGolem(state: KingdomState, kind: string): (boolean, string?)
	local config = GolemConfig.Kinds[kind]
	if config == nil then
		return false, "Nobody knows that stone."
	elseif state.MostPeople < config.UnlockPopulation then
		return false, `{config.Name} comes with {config.UnlockPopulation} people.`
	end
	return true, nil
end

function KingdomSim.PickGolem(state: KingdomState, kind: string): (boolean, string?)
	local allowed, reason = KingdomSim.CanPickGolem(state, kind)
	if allowed then
		state.Golem = kind
	end
	return allowed, reason
end

-- Carries `share` of the damage that `fought`, a copy of this town, took in a fight over to the town itself.
function KingdomSim.KeepDamage(state: KingdomState, fought: KingdomState, share: number)
	share = Core.Unit(share)
	for _, building in state.Buildings do
		local copy = Core.Find(fought, building.Id)
		if copy and copy.Kind == building.Kind then
			local lost = math.max(0, building.Health - Core.Unit(copy.Health))
			building.Health = Core.Unit(building.Health - lost * share)
		end
	end
	Core.Refresh(state)
end

function KingdomSim.Export(state: KingdomState): any
	return Save.Export(state)
end

-- nil means that this is no town, or one from a newer game: then the save must be left alone.
function KingdomSim.Import(data: any, townId: number, name: string): KingdomState?
	local state = KingdomSim.new(townId, name)
	if not Save.Import(state, data) then
		return nil
	end
	Core.Refresh(state)
	return state
end

-- The golem slept for `seconds`: roofs are mended, streets are dry and a little is put aside. Nobody starves or leaves, and
-- expeditions go on.
function KingdomSim.Away(state: KingdomState, seconds: number)
	if not (seconds > 0 and seconds < math.huge) then
		return
	end
	for _, event in Expeditions.Away(state, seconds) do
		table.insert(Core.Memory(state).Pending, event)
	end
	Digging.Away(state, seconds)
	if seconds < SaveConfig.AwayFromSeconds then
		for _, event in Trade.Step(state, seconds) do
			table.insert(Core.Memory(state).Pending, event)
		end
		return
	end
	local memory = Core.Memory(state)
	local mended = false
	for _, building in state.Buildings do
		if Core.Finished(building) then
			mended = mended or building.Health < 1
			building.Health = 1
		else
			building.Progress = math.max(building.Progress, 0.99) -- the next step finishes it and tells everyone
		end
	end
	state.Flood = 0
	state.Mood = math.max(state.Mood, 0.6)
	Core.Refresh(state)
	local share = math.min(seconds / SaveConfig.AwayFullSeconds, 1)
	-- What the town makes itself, and what everybody can pick up
	local made: { [string]: boolean } = { Water = true, Wood = true, Mushrooms = true }
	for _, building in state.Buildings do
		local makes = CityConfig[building.Kind].Makes
		if makes and Core.Standing(building) then
			made[makes.Good] = true
		end
	end
	for good in made do
		local most = state.Limits[good] * SaveConfig.AwayStoreShare
		local have = state.Goods[good]
		state.Goods[good] = math.max(have, math.min(have + most * share, most))
	end
	state.Coins += math.floor(
		math.max(0, state.CoinsPerMinute) * math.min(seconds / 60, KINGDOM.AwayCoinMinutes * math.sqrt(share))
	)
	for _, event in Trade.Away(state, seconds, made) do
		table.insert(memory.Pending, event)
	end
	Plans.Away(state)
	table.insert(memory.Pending, {
		Kind = "Away",
		Amount = seconds,
		Text = if mended
			then "You slept so well! We mended the roofs and filled the stores a bit."
			else "You slept so well! We tidied up and filled the stores a bit.",
	})
end

return table.freeze(KingdomSim)
