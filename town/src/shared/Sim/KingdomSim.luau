--!strict
-- The whole kingdom, as numbers (KINGDOM.md). Pure Luau: no services, no Instances, no randomness, no clock but the `dt` it
-- is given, so the same inputs always make the same kingdom and the `luau` CLI can test it.
--
-- `KingdomState` is exactly what clients receive. What only the simulation needs lives beside it (Kingdom/Core, `Memory`);
-- Export saves both. The work is done in Sim/Kingdom: Economy (workers, weather, goods, coins), Life (people, quakes,
-- festivals, castle), Requests, Layout (who reaches what) and Save. Here are the public functions and all actions.
local CityConfig = require(script.Parent.Parent.Config.CityConfig)
local Core = require(script.Parent.Kingdom.Core)
local Economy = require(script.Parent.Kingdom.Economy)
local GoodsConfig = require(script.Parent.Parent.Config.GoodsConfig)
local GolemConfig = require(script.Parent.Parent.Config.GolemConfig)
local Grid = require(script.Parent.Parent.Grid)
local GridConfig = require(script.Parent.Parent.Config.GridConfig)
local KingdomTypes = require(script.Parent.Parent.KingdomTypes)
local Layout = require(script.Parent.Kingdom.Layout)
local Life = require(script.Parent.Kingdom.Life)
local PeopleConfig = require(script.Parent.Parent.Config.PeopleConfig)
local PowerConfig = require(script.Parent.Parent.Config.PowerConfig)
local Requests = require(script.Parent.Kingdom.Requests)
local Save = require(script.Parent.Kingdom.Save)
local SaveConfig = require(script.Parent.Parent.Config.SaveConfig)
local SecretConfig = require(script.Parent.Parent.Config.SecretConfig)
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

-- The seam to Sim/Expeditions, which another team writes: it puts its functions in here. Until then nobody leaves.
-- `Ready` = true lets the people ask for a first expedition. Whoever is away (state.Expeditions with Left > 0) does not
-- work meanwhile; `state.Totals.Expeditions` counts those that came back.
export type Expeditions = {
	Ready: boolean,
	Send: (state: KingdomState, place: string, people: number, seconds: number) -> (boolean, string?),
	Unpack: (state: KingdomState, expeditionId: number) -> (boolean, string?),
	Step: (state: KingdomState, dt: number) -> { KingdomEvent },
	Away: (state: KingdomState, seconds: number) -> (),
}
KingdomSim.Expeditions = {
	Ready = false,
	Send = function(_state: KingdomState, _place: string, _people: number, _seconds: number): (boolean, string?)
		return false, "The boots are not ready yet."
	end,
	Unpack = function(_state: KingdomState, _expeditionId: number): (boolean, string?)
		return false, "There is nothing to unpack."
	end,
	Step = function(_state: KingdomState, _dt: number): { KingdomEvent }
		return {}
	end,
	Away = function(_state: KingdomState, _seconds: number) end,
} :: Expeditions

-- How to live that way; finishes "needs more days ..."
local CULTURE_WAYS: { [string]: string } = {
	Sun = "in the sun",
	Rain = "in the rain",
	Sea = "in the water",
	Peak = "in the snow",
	Wind = "of running",
	Rest = "of rest",
}

function KingdomSim.new(townId: number, name: string): KingdomState
	local goods: Goods, limits: Goods, rates = {}, {}, {}
	for _, good in Core.Goods do
		goods[good], limits[good] = GoodsConfig[good].Start, GoodsConfig[good].Limit
		rates[good] = { In = 0, Out = 0 }
	end
	local open: any, power = {}, {}
	for _, id in Grid.Ids do
		open[id] = GridConfig.Grids[id].People <= KINGDOM.StartPeople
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
	return {
		Version = Save.Version,
		TownId = townId,
		Name = name,
		Land = Grid.NewLand(),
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
		Expeditions = {},
		Tier = 1,
		Culture = { Sun = 0, Rain = 0, Sea = 0, Peak = 0, Wind = 0, Rest = 0 },
		Request = nil,
		Flood = 0,
		Legends = {},
		NextId = 1,
		Clock = 0,
		Residents = {},
		Festivals = {},
		Festival = nil,
		Discoveries = {},
		Golem = GolemConfig.Default,
		MostPeople = KINGDOM.StartPeople,
		Totals = {
			Quakes = 0,
			FriendSeconds = 0,
			NightSeconds = 0,
			Visitors = 0,
			Mined = 0,
			MobsBeaten = 0,
			Expeditions = 0,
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

	local shaken = Life.Quake(state, memory, sensors, dt, events)
	Life.Construct(state, resting, dt, events)
	Core.Refresh(state)
	Layout.Refresh(state)
	Economy.Step(state, memory, sensors, dt, events)
	Economy.Homes(state)
	Life.Flood(state, memory, sensors, dt, events)
	Life.People(state, memory, resting, dt, events)
	Life.Rise(state, dt, events)
	Life.Grow(state, events)
	Life.Remember(state, sensors, resting, dt, events)
	Life.Explore(state, memory, sensors, dt, events)
	Life.Celebrate(state, memory, sensors, shaken, dt, events)
	memory.Look -= dt
	if memory.Look <= 0 then
		memory.Look = 1
		Life.Castle(state, memory, events)
		Life.Dream(state, events)
		Life.Welcome(state, memory, 1, events)
	end
	for _, event in KingdomSim.Expeditions.Step(state, dt) do
		table.insert(events, event)
	end
	Requests.Step(state, memory, sensors, KingdomSim.Expeditions.Ready, dt, events)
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
	if config.Culture and Core.CultureProgress(state, kind) < 1 then
		return false, `The {config.Name} needs more days {CULTURE_WAYS[config.Culture]}.`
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
	table.insert(state.Buildings, {
		Id = state.NextId,
		Kind = kind,
		Grid = grid,
		Plot = plot,
		Turn = if GridConfig.Grids[grid].Kind == "Deck" then turn else 0,
		Level = 1,
		Health = 1,
		Progress = 0,
		Work = 0,
		Lacks = nil,
		Rise = if kind == "House" then 0 else nil,
	})
	state.NextId += 1
	return true, nil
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
			return false, "They are happy. Give them a little time."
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
	table.insert(Core.Memory(state).Pending, { Kind = "Rose", BuildingId = buildingId, Amount = building.Level })
	return true, nil
end

-- Painting ---------------------------------------------------------------------------------------------------------

-- What was buried in a cell, if it has not been found yet
local function unearth(state: KingdomState, grid: GridId, cell: number, events: { KingdomEvent })
	local land = state.Land[grid]
	if string.sub(land.Found, cell, cell) == "1" then
		return
	end
	land.Found = Grid.Set(land.Found, cell, "1")
	Core.Give(state, "Stone", KINGDOM.DigStone)
	local id = Grid.Secret(state.TownId, grid, cell)
	if id == nil then
		return
	end
	local secret = SecretConfig[id]
	for good, amount in secret.Gives do
		-- More than the stores hold, if need be: it never comes back
		local now = if good == "Ore" then "Ore" else Core.OldGoods[good]
		state.Goods[now] += amount
	end
	if id == "Crystal" then
		state.Goods.Gems += 1
	end
	state.Mood = Core.Unit(state.Mood + (secret.Mood or 0))
	local text = secret.Texts[cell % #secret.Texts + 1]
	-- The event carries the text, so no "Legend" event repeats it.
	local told = Core.Memory(state).Told
	if secret.Legend == "Always" or (secret.Legend == "First" and not told["Secret" .. id]) then
		told["Secret" .. id] = true
		Core.Legend(state, text)
	end
	table.insert(events, { Kind = "Secret", Grid = grid, Amount = cell, Id = id, Text = text })
end

-- What one cell of a stroke costs
function KingdomSim.PaintCost(tool: Tool): Goods
	return (KINGDOM.Paint :: any)[tool] or {}
end

-- Whether one cell can be painted now; if not, a reason, or nil when there is nothing to change.
function KingdomSim.CanPaint(state: KingdomState, grid: GridId, cell: number, tool: Tool): (boolean, string?)
	local allowed, reason = Grid.CanPaint(state, grid, cell, tool)
	if not allowed then
		return false, reason
	end
	return Core.CanPay(state, KingdomSim.PaintCost(tool), 0)
end

-- Digs, fills, or lays roads, water and walls: as many of the cells as can be, in whatever order works. Returns how many
-- changed; if none did, a reason to show the player, or nil when there was nothing to do. If the goods ran out on the way,
-- both a number and a reason. The events come with the next step.
function KingdomSim.Paint(state: KingdomState, grid: GridId, cells: { number }, tool: Tool): (number, string?)
	if state.Land[grid] == nil or (KINGDOM.Paint :: any)[tool] == nil then
		return 0, "There is nothing to paint there."
	end
	local left: { number } = {}
	local seen: { [number]: boolean } = {}
	for _, cell in cells do
		if Grid.IsCell(grid, cell) and not seen[cell] then
			seen[cell] = true
			table.insert(left, cell)
		end
	end
	local events = Core.Memory(state).Pending
	local land = state.Land[grid]
	local cost, leaves = KingdomSim.PaintCost(tool), Grid.Leaves(tool)
	local changed: { number } = {}
	local reason: string? = nil
	local before = -1
	local poor = false
	-- A cell that can't be dug yet may touch a cave once the others are gone
	while #left > 0 and #changed > before and not poor do
		before = #changed
		reason = nil
		local waiting: { number } = {}
		for _, cell in left do
			local allowed, problem = false, nil :: string?
			if not poor then
				allowed, problem = Grid.CanPaint(state, grid, cell, tool)
			end
			if allowed then
				local paid, short = Core.CanPay(state, cost, 0)
				if not paid then
					poor, reason = true, short
					break
				end
				Core.Pay(state, cost, 0)
				if string.sub(land.Cells, cell, cell) == "#" then
					Core.Give(state, "Bricks", KINGDOM.WallBack)
				end
				land.Cells = Grid.Set(land.Cells, cell, leaves)
				table.insert(changed, cell)
			else
				reason = reason or problem
				table.insert(waiting, cell)
			end
		end
		left = waiting
	end
	if #changed == 0 then
		return 0, reason
	end
	table.insert(events, { Kind = "Painted", Grid = grid, Cells = changed, Id = tool })
	local painted = Core.Memory(state).Painted
	painted[tool] = (painted[tool] or 0) + #changed
	if tool == "Dig" then
		Core.TellOnce(state, events, "Dig", "Our first dig! You giggled, and we all held on.")
		for _, cell in changed do
			unearth(state, grid, cell, events)
		end
	end
	return #changed, if poor then reason else nil
end

-- Everything else ----------------------------------------------------------------------------------------------------

function KingdomSim.CastleOf(state: KingdomState): { Rank: number, Walls: number, Moat: number }
	return Layout.Castle(state)
end

function KingdomSim.People(state: KingdomState): number
	return Core.People(state)
end

-- How many people have nothing to do and could go on an expedition; two always stay.
function KingdomSim.FreePeople(state: KingdomState): number
	local free = 0
	for _, rank in Core.Ranks do
		free += (state.Workers :: any)[rank].Free
	end
	return math.max(0, math.floor(free) - KINGDOM.StartPeople)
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
function KingdomSim.Deposit(state: KingdomState, goods: Goods): Goods
	local fitted: Goods = {}
	for good, amount in goods do
		if type(amount) ~= "number" or not (amount > 0 and amount < math.huge) then
			continue
		elseif good == "Coins" then
			state.Coins += amount
			fitted.Coins = amount
		elseif GoodsConfig[good] then
			fitted[good] = Core.Give(state, good, amount)
		end
	end
	return fitted
end

-- What the next level of a power costs; nil when there is none.
function KingdomSim.PowerCost(state: KingdomState, id: string): Goods?
	local config = PowerConfig[id]
	local level = state.Power[id] or 0
	if config == nil or level >= config.MostLevel then
		return nil
	end
	local cost: Goods = {}
	for good, amount in config.Cost do
		cost[good] = math.ceil(amount * config.Growth ^ level - 1e-6)
	end
	return cost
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

function KingdomSim.Send(state: KingdomState, place: string, people: number, seconds: number): (boolean, string?)
	return KingdomSim.Expeditions.Send(state, place, people, seconds)
end

function KingdomSim.Unpack(state: KingdomState, expeditionId: number): (boolean, string?)
	return KingdomSim.Expeditions.Unpack(state, expeditionId)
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
	KingdomSim.Expeditions.Away(state, seconds)
	if seconds < SaveConfig.AwayFromSeconds then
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
	state.Festival = nil
	memory.FestivalLeft = 0
	table.clear(memory.Held)
	table.clear(memory.FestivalFrom)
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
	table.insert(memory.Pending, {
		Kind = "Away",
		Amount = seconds,
		Text = if mended
			then "You slept so well! We mended the roofs and filled the stores a bit."
			else "You slept so well! We tidied up and filled the stores a bit.",
	})
end

return table.freeze(KingdomSim)
