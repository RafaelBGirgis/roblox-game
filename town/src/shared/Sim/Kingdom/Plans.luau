--!strict
-- City planning (KINGDOM.md, "City planning"): buildings that are laid out now and built when the goods are there, moving
-- what stands, and what a place would be worth. Pure, as all of KingdomSim.
--
-- A plan is free and takes its room: other plans keep off it, buildings and brushes do not, and a plan that lost its room
-- goes away. The people build the plans in the order they were made, one at a time. One that can't be paid yet keeps its
-- turn: a later one is built first only if the stores still hold everything the waiting one needs afterwards.
local Carve = require(script.Parent.Parent.Parent.Carve)
local CityConfig = require(script.Parent.Parent.Parent.Config.CityConfig)
local Core = require(script.Parent.Core)
local Grid = require(script.Parent.Parent.Parent.Grid)
local GridConfig = require(script.Parent.Parent.Parent.Config.GridConfig)
local KingdomTypes = require(script.Parent.Parent.Parent.KingdomTypes)
local Layout = require(script.Parent.Layout)
local TownConfig = require(script.Parent.Parent.Parent.Config.TownConfig)

type KingdomState = KingdomTypes.KingdomState
type KingdomEvent = KingdomTypes.KingdomEvent
type Building = KingdomTypes.Building
type Plan = KingdomTypes.Plan
type GridId = KingdomTypes.GridId
type Goods = KingdomTypes.Goods

local PLANNING = TownConfig.Kingdom.Planning
local MOST_ID = 5e8 -- as Save reads the ids of buildings

local Plans = {}

-- What is kept beside a state for planning; nothing of it is worth saving.
type Mind = {
	Wait: number, -- seconds until the people may begin the next plan
	Looked: any, -- Grid.Reach as it was when the plans were last looked over
	Taken: { [string]: { [number]: number } }, -- grid → cell → the Id of the building on it
	TakenFor: any, -- Grid.Reach as it was when Taken was made
	Served: { [number]: boolean }, -- the buildings that the services of ServedKey reach
	ServedFor: any,
	ServedKey: string,
}
local minds: { [KingdomState]: Mind } = setmetatable({}, { __mode = "k" }) :: any

local function mindOf(state: KingdomState): Mind
	local mind = minds[state]
	if mind == nil then
		local made: Mind =
			{ Wait = 0, Looked = nil, Taken = {}, TakenFor = nil, Served = {}, ServedFor = nil, ServedKey = "" }
		minds[state] = made
		return made
	end
	return mind
end

local NOBODY: { Building } = table.freeze({} :: { Building })

local function isTurn(turn: number): boolean
	return turn >= 0 and turn <= 3 and turn % 1 == 0
end

-- A building's turn as it is kept: caves know none
local function turnIn(grid: GridId, turn: number): number
	return if GridConfig.Grids[grid].Kind ~= "Cave" then turn else 0
end

-- Who stands on which cell. Grid gives another table for Reach whenever land or buildings changed, so this is made once
-- for each such change, however often it is asked for.
local function taken(state: KingdomState): { [string]: { [number]: number } }
	local mind = mindOf(state)
	local reach = Grid.Reach(state)
	if mind.TakenFor ~= reach then
		local all: { [string]: { [number]: number } } = {}
		for _, building in state.Buildings do
			local cells = all[building.Grid]
			if cells == nil then
				cells = {}
				all[building.Grid] = cells
			end
			for _, cell in Grid.Footprint(building.Grid, building.Kind, building.Plot, building.Turn) do
				cells[cell] = building.Id
			end
		end
		mind.Taken, mind.TakenFor = all, reach
	end
	return mind.Taken
end

-- Grid.Fits, but the building `ignore` is not in the way, and with `plans` the plans are.
local function fits(
	state: KingdomState,
	kind: string,
	grid: GridId,
	plot: number,
	turn: number,
	ignore: number?,
	plans: boolean,
	level: number? -- of a building that stands already and wants to move
): (boolean, string?)
	-- The land's own rules first, as if nothing stood anywhere
	local bare: any = { Land = state.Land, Open = state.Open, Buildings = NOBODY }
	local allowed, problem = Grid.Fits(bare, grid, kind, plot, turn)
	if not allowed then
		return false, problem or "We can't build that there."
	end
	if level and level > 1 then
		local low = Carve.TooLow(grid, state.Land[grid], kind, level, plot, turn, bare)
		if low then
			return false, low
		end
	end
	local cells = Grid.Footprint(grid, kind, plot, turn)
	local owners = taken(state)[grid]
	if owners then
		for _, cell in cells do
			local owner = owners[cell]
			if owner and owner ~= ignore then
				return false, "Something already stands there."
			end
		end
	end
	if plans and state.Plans then
		local wanted: { [number]: boolean } = {}
		for _, cell in cells do
			wanted[cell] = true
		end
		for _, plan in state.Plans do
			if plan.Grid == grid then
				for _, cell in Grid.Footprint(grid, plan.Kind, plan.Plot, plan.Turn) do
					if wanted[cell] then
						return false, "Something is planned there already."
					end
				end
			end
		end
	end
	return true, nil
end

-- Why nothing more can be built, whatever and wherever, or nil
function Plans.Full(state: KingdomState): string?
	if #state.Buildings + #(state.Plans or {}) >= TownConfig.Kingdom.MostBuildings then
		return "We can't look after more buildings than this. Take something down first."
	end
	return nil
end

-- Whether one of this kind may be laid out there, as a plan or as a building: room, a kind that is open, and not a second
-- one of what there is only one of. Goods and coins don't matter.
local function canPlace(state: KingdomState, kind: string, grid: GridId, plot: number, turn: number): (boolean, string?)
	local config = CityConfig[kind]
	if config == nil or not Grid.IsCell(grid, plot) or not isTurn(turn) then
		return false, "We can't build that there."
	end
	local allowed, problem = fits(state, kind, grid, plot, turn, nil, true)
	if not allowed then
		return false, problem
	end
	local full = Plans.Full(state)
	if full then
		return false, full
	end
	local known, why = Core.Unlocked(state, kind)
	if not known then
		return false, why
	end
	if config.OnlyOne then
		local _, total = Core.Count(state, kind)
		for _, plan in state.Plans or {} :: { Plan } do
			total += if plan.Kind == kind then 1 else 0
		end
		if total > 0 then
			return false, `One {config.Name} is plenty.`
		end
	end
	return true, nil
end

-- Puts a new building site on the land. Whoever calls has checked that it may stand there, and pays for it.
function Plans.Raise(state: KingdomState, kind: string, grid: GridId, plot: number, turn: number, id: number?): Building
	local building: Building = {
		Id = id or state.NextId,
		Kind = kind,
		Grid = grid,
		Plot = plot,
		Turn = turnIn(grid, turn),
		Level = 1,
		Health = 1,
		Progress = 0,
		Work = 0,
		Lacks = nil,
		Rise = if kind == "House" then 0 else nil,
	}
	if id == nil then
		state.NextId += 1
	end
	table.insert(state.Buildings, building)
	return building
end

-- Plans ------------------------------------------------------------------------------------------------------------

function Plans.CanPlan(state: KingdomState, kind: string, grid: GridId, plot: number, turn: number): (boolean, string?)
	local allowed, problem = canPlace(state, kind, grid, plot, turn)
	if not allowed then
		return false, problem
	elseif state.Plans and #state.Plans >= PLANNING.MostPlans then
		return false, `We can keep {PLANNING.MostPlans} plans in mind. Let us build some of them first.`
	end
	return true, nil
end

-- Lays out a row of one kind. With `now`, each of them is built at once if it can be paid at this moment, and planned if
-- not; without, all of them are planned. Returns how many were built and how many planned, and for those that could be
-- neither the first reason why.
function Plans.Plan(
	state: KingdomState,
	kind: string,
	grid: GridId,
	plots: { number },
	turn: number,
	now: boolean
): (number, number, string?)
	if #plots > PLANNING.MostRow then
		return 0, 0, `A row is at most {PLANNING.MostRow} long.`
	end
	local built, planned = 0, 0
	local reason: string? = nil
	for _, plot in plots do
		local allowed, problem = canPlace(state, kind, grid, plot, turn)
		if not allowed then
			reason = reason or problem
			continue
		end
		local cost, coins = Core.CostOf(state, kind)
		if now and Core.CanPay(state, cost, coins) then
			Core.Pay(state, cost, coins)
			Plans.Raise(state, kind, grid, plot, turn, nil)
			built += 1
			continue
		end
		local plans: { Plan } = state.Plans or {}
		if #plans >= PLANNING.MostPlans then
			reason = reason or `We can keep {PLANNING.MostPlans} plans in mind. Let us build some of them first.`
			continue
		end
		table.insert(plans, { Id = state.NextId, Kind = kind, Grid = grid, Plot = plot, Turn = turnIn(grid, turn) })
		state.NextId += 1
		state.Plans = plans
		planned += 1
	end
	return built, planned, reason
end

-- Takes plans away: those with these ids, or all of them. Returns how many went.
function Plans.Unplan(state: KingdomState, ids: { number }?): number
	local plans = state.Plans
	if plans == nil then
		return 0
	end
	local count = 0
	if ids == nil then
		count = #plans
		table.clear(plans)
	else
		local going: { [number]: boolean } = {}
		for _, id in ids do
			going[id] = true
		end
		for index = #plans, 1, -1 do
			if going[plans[index].Id] then
				table.remove(plans, index)
				count += 1
			end
		end
	end
	if #plans == 0 then
		state.Plans = nil
	end
	return count
end

function Plans.SetWait(state: KingdomState, wait: boolean)
	state.PlansWait = if wait then true else nil
end

-- The plan the people would begin now, as its place in the list: the first that can be paid and leaves every plan before
-- it what that one needs. A plan whose price the stores can't hold, or whose kind is closed again, saves up for nothing.
local function nextUp(state: KingdomState, plans: { Plan }): (number?, Goods, number)
	local held: Goods, heldCoins = {}, 0
	for index, plan in plans do
		if not Core.Unlocked(state, plan.Kind) then
			continue
		end
		local cost, coins = Core.CostOf(state, plan.Kind)
		-- Only what it costs itself is asked for: what it does not touch, it leaves to those before it anyway
		local paid, kept = coins <= 0 or state.Coins - heldCoins - coins > -1e-6, true
		for good, amount in cost do
			paid = paid and (amount <= 0 or state.Goods[good] - (held[good] or 0) - amount > -1e-6)
			kept = kept and amount <= state.Limits[good]
		end
		if paid then
			return index, cost, coins
		elseif kept then
			for good, amount in cost do
				held[good] = (held[good] or 0) + amount
			end
			heldCoins += coins
		end
	end
	return nil, held, 0
end

-- Pays for the plan at this place in the list and makes it a building site, with the plan's Id.
local function begin(state: KingdomState, plans: { Plan }, index: number, cost: Goods, coins: number): Building
	local plan = table.remove(plans, index) :: Plan
	if #plans == 0 then
		state.Plans = nil
	end
	Core.Pay(state, cost, coins)
	return Plans.Raise(state, plan.Kind, plan.Grid, plan.Plot, plan.Turn, plan.Id)
end

-- Once a step: plans that lost their room go, and the people begin the next one they can pay.
function Plans.Step(state: KingdomState, dt: number, events: { KingdomEvent })
	local mind = mindOf(state)
	mind.Wait = math.max(0, mind.Wait - dt)
	local plans = state.Plans
	if plans == nil then
		return
	end
	local reach = Grid.Reach(state)
	if mind.Looked ~= reach then
		mind.Looked = reach
		local index = 1
		while index <= #plans do
			local plan = plans[index]
			local stays = fits(state, plan.Kind, plan.Grid, plan.Plot, plan.Turn, nil, false)
			if stays and CityConfig[plan.Kind].OnlyOne then
				local _, total = Core.Count(state, plan.Kind)
				stays = total == 0
			end
			if stays then
				index += 1
			else
				table.remove(plans, index)
				table.insert(
					events,
					{ Kind = "PlanLost", Id = plan.Kind, Grid = plan.Grid, Cells = { plan.Plot }, Amount = plan.Id }
				)
			end
		end
		if #plans == 0 then
			state.Plans = nil
			return
		end
	end
	if state.PlansWait or mind.Wait > 0 then
		return
	end
	local index, cost, coins = nextUp(state, plans)
	if index then
		begin(state, plans, index, cost, coins)
		mind.Wait = PLANNING.Seconds
	end
end

-- After a long sleep: everything that the stores pay for has been begun, and is as far as other sites are then.
function Plans.Away(state: KingdomState)
	if state.PlansWait then
		return
	end
	for _ = 1, PLANNING.MostPlans do
		local plans = state.Plans
		if plans == nil then
			break
		end
		local index, cost, coins = nextUp(state, plans)
		if index == nil then
			break
		end
		-- A plan may have lost its room in a save that was changed: then it stays for the next step to tell
		local plan = plans[index]
		if not fits(state, plan.Kind, plan.Grid, plan.Plot, plan.Turn, nil, false) then
			break
		end
		begin(state, plans, index, cost, coins).Progress = 0.99
	end
end

-- Saving -------------------------------------------------------------------------------------------------------------

function Plans.Export(state: KingdomState): { any }
	local list = {}
	for index, plan in state.Plans or {} :: { Plan } do
		list[index] = { Id = plan.Id, Kind = plan.Kind, Grid = plan.Grid, Plot = plan.Plot, Turn = plan.Turn }
	end
	return list
end

local function whole(value: any, least: number, most: number): number?
	if type(value) ~= "number" or value ~= value or value % 1 ~= 0 or value < least or value > most then
		return nil
	end
	return value
end

-- Reads plans back into a state that has its land, buildings, expeditions and request already. Nothing in `saved` is
-- trusted: an entry that is not a plan, or has no room today, is dropped; an Id that something else has is given anew.
function Plans.Import(state: KingdomState, saved: any, wait: any)
	state.Plans = nil
	state.PlansWait = if wait == true then true else nil
	if type(saved) ~= "table" then
		return
	end
	local used: { [number]: boolean } = {}
	for _, building in state.Buildings do
		used[building.Id] = true
	end
	for _, expedition in state.Expeditions do
		used[expedition.Id] = true
	end
	for _, caravan in state.Trade.Caravans do
		used[caravan.Id] = true
	end
	if state.Request then
		used[state.Request.Id] = true
	end
	for index = 1, math.min(#saved, PLANNING.MostPlans * 4) do
		local entry = saved[index]
		if type(entry) ~= "table" then
			continue
		end
		local kind, grid = entry.Kind, entry.Grid
		if type(kind) ~= "string" or CityConfig[kind] == nil or type(grid) ~= "string" then
			continue
		elseif (GridConfig.Grids :: any)[grid] == nil then
			continue
		end
		local plot, turn = whole(entry.Plot, 1, MOST_ID), whole(entry.Turn, 0, 3)
		if plot == nil or turn == nil or not Plans.CanPlan(state, kind, grid :: any, plot, turn) then
			continue
		end
		local saidId = whole(entry.Id, 1, MOST_ID)
		local id = state.NextId
		if saidId and saidId < state.NextId and not used[saidId] then
			id = saidId
		else
			state.NextId += 1
		end
		used[id] = true
		local plans: { Plan } = state.Plans or {}
		table.insert(plans, { Id = id, Kind = kind, Grid = grid :: any, Plot = plot, Turn = turnIn(grid :: any, turn) })
		state.Plans = plans
	end
end

-- Moving -------------------------------------------------------------------------------------------------------------

-- Whether a building or a site may stand there instead. It needs what a new one would need there, but is not in its own
-- way. Plans are not in the way either: they go when something stands on them.
function Plans.CanMove(state: KingdomState, id: number, grid: GridId, plot: number, turn: number): (boolean, string?)
	local building = Core.Find(state, id)
	if building == nil then
		return false, "Nothing stands here."
	elseif not Grid.IsCell(grid, plot) or not isTurn(turn) then
		return false, "It can't stand there."
	elseif building.Grid == grid and building.Plot == plot and building.Turn == turnIn(grid, turn) then
		return false, "It stands there already."
	end
	return fits(state, building.Kind, grid, plot, turn, id, false, building.Level)
end

-- Free, and nothing but the place changes: level, health, progress, its people and its workers stay as they are.
function Plans.Move(state: KingdomState, id: number, grid: GridId, plot: number, turn: number): (boolean, string?)
	local allowed, reason = Plans.CanMove(state, id, grid, plot, turn)
	local building = Core.Find(state, id)
	if not allowed or building == nil then
		return false, reason
	end
	building.Grid, building.Plot, building.Turn = grid, plot, turnIn(grid, turn)
	Layout.Moved(state, building)
	table.insert(Core.Memory(state).Pending, { Kind = "Moved", BuildingId = id, Grid = grid })
	return true, nil
end

-- What a place is worth ----------------------------------------------------------------------------------------------

export type Cover = { Homes: { number }, Fresh: number }

-- The homes that a service of this kind would reach from there, by Id in rising order, and how many of them no service of
-- that sort reaches yet. `moving`: the Id of the building that is being carried there, which then does not count as
-- already serving, and reaches as far as its level lets it. Changes nothing.
function Plans.Cover(
	state: KingdomState,
	kind: string,
	grid: GridId,
	plot: number,
	turn: number,
	moving: number?
): Cover
	local cover: Cover = { Homes = {}, Fresh = 0 }
	local config = CityConfig[kind]
	if config == nil or config.Serves == nil or config.Range == nil then
		return cover
	elseif not Grid.IsCell(grid, plot) or not isTurn(turn) then
		return cover
	end
	local carried = if moving then Core.Find(state, moving) else nil
	local range = config.Range * (if carried and carried.Kind == kind then Core.Worth(carried) else 1)
	local near = Grid.NearFrom(state, grid, kind, plot, turnIn(grid, turn), range)
	if next(near) == nil then
		return cover
	end
	local reach = Grid.Reach(state)
	-- The others of its sort, by how far they reach: nearly always one range for all of them
	local others: { [number]: { number } } = {}
	local key = `{config.Serves}/{moving or 0}`
	for _, building in state.Buildings do
		if building.Kind == "House" and near[building.Id] then
			table.insert(cover.Homes, building.Id)
		elseif building.Id ~= moving and reach[building.Id] then
			local other = CityConfig[building.Kind]
			if other.Serves == config.Serves and other.Range then
				local far = other.Range * Core.Worth(building)
				others[far] = others[far] or {}
				table.insert(others[far], building.Id)
				key ..= `/{building.Id}:{far}`
			end
		end
	end
	table.sort(cover.Homes)
	-- Whom they reach is the same wherever the finger goes, until something is built, moved, raised or painted
	local mind = mindOf(state)
	if mind.ServedFor ~= reach or mind.ServedKey ~= key then
		local served: { [number]: boolean } = {}
		for far, ids in others do
			for id in Grid.NearSome(state, ids, far) do
				served[id] = true
			end
		end
		mind.Served, mind.ServedFor, mind.ServedKey = served, reach, key
	end
	for _, home in cover.Homes do
		cover.Fresh += if mind.Served[home] then 0 else 1
	end
	return cover
end

-- Which services would reach a house that stood there: keys are what CityConfig calls `Serves`. Changes nothing.
function Plans.Around(state: KingdomState, grid: GridId, plot: number, turn: number): { [string]: boolean }
	local found: { [string]: boolean } = {}
	if not Grid.IsCell(grid, plot) or not isTurn(turn) then
		return found
	end
	local reach = Grid.Reach(state)
	local ranges: { [Building]: number } = {}
	local far = -1
	for _, building in state.Buildings do
		local config = CityConfig[building.Kind]
		if config.Serves and config.Range and reach[building.Id] then
			local range = config.Range * Core.Worth(building)
			ranges[building] = range
			far = math.max(far, range)
		end
	end
	if far < 0 then
		return found
	end
	local near = Grid.NearFrom(state, grid, "House", plot, turnIn(grid, turn), far)
	for building, range in ranges do
		local steps = near[building.Id]
		-- A service looks as far as Grid.Near does: whole steps, the last one begun counts
		if steps and steps <= math.ceil(range) then
			found[CityConfig[building.Kind].Serves :: string] = true
		end
	end
	return found
end

return table.freeze(Plans)
