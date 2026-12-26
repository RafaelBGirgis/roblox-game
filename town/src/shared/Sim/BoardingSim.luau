--!strict
-- Soldiers on golems, without Roblox: training them, sending them over, how they find their way through the other
-- golem's town, how they fight, and how its gemstone is taken. BoardingService runs it, clients read its snapshots.
--
-- Every body has the same cells (GridConfig). They are numbered through as "nodes", so that a way through the whole golem
-- is a list of numbers. A field holds the best way from every node to the heart; it is a tree, and defenders use the
-- same tree to get from anywhere to anywhere.
local Shared = script.Parent.Parent
local BoardingConfig = require(Shared.Config.BoardingConfig)
local CityConfig = require(Shared.Config.CityConfig)
local Core = require(Shared.Sim.Kingdom.Core)
local GridConfig = require(Shared.Config.GridConfig)
local Grid = require(Shared.Grid)
local KingdomTypes = require(Shared.KingdomTypes)
local LinkConfig = require(Shared.Config.LinkConfig)
local TownConfig = require(Shared.Config.TownConfig)

type GridId = GridConfig.GridId
type State = KingdomTypes.KingdomState
type Building = KingdomTypes.Building
export type Army = { [string]: number }
export type Field = { Next: { [number]: number }, Left: { [number]: number }, Cost: { [number]: number } }
export type Status = "Home" | "Crossing" | "Aboard" | "Resting"

export type Unit = {
	Id: number, -- unique within the battle
	Owner: number, -- TownId
	On: number, -- TownId of the golem they are on, or cross to
	Kind: string,
	Health: number,
	Status: Status, -- "Home" soldiers stand and fight on their own golem, "Aboard" ones on somebody else's
	Node: number,
	To: number?, -- the node they are walking to
	Share: number, -- of the way there
	Ready: number, -- seconds until the next blow
	Dazed: number,
	Wait: number, -- Crossing and Resting: seconds left
	Fighting: boolean,
}

export type Grip = { Owner: number, Share: number }

export type Side = {
	TownId: number,
	State: State,
	Army: Army,
	Ways: Field, -- for everybody but climbers
	ClimberWays: Field,
	Key: string, -- which buildings work; the other two are its value when each of the fields was made
	WaysKey: string,
	ClimberKey: string,
	NextLook: number, -- battle clock: no field is made before
	Posts: { number },
	Towers: { { Node: number, Defence: number, Ready: number } },
	Grip: Grip?,
	Contested: boolean,
	NextWave: number, -- battle clock
	Down: number, -- seconds
}

-- "Rope" (From, To, Grid, Nodes, Units, Kinds, Seconds), "Snap" (From, To), "Landed" (From, To, Grid), "Home" (From: called back),
-- "Out" (To: the golem it happened on, Unit, Node, From: whose soldier), "Arrow" (To, Node, Target), "Held" and "Freed"
-- (From?, To), "Taken" (From, To)
export type Event = {
	Kind: string,
	From: number?,
	To: number?,
	Grid: GridId?,
	Nodes: { number }?,
	Units: { number }?,
	Kinds: { string }?, -- of the Units
	Seconds: number?,
	Unit: number?,
	Node: number?,
	Target: number?,
}

export type Battle = {
	Clock: number, -- since the start of the round
	Sides: { [number]: Side },
	Units: { Unit },
	Events: { Event },
	Winner: number?,
	NextId: number,
	Random: () -> number,
}

local BoardingSim = {}

local RULES = BoardingConfig
local KINDS = BoardingConfig.Kinds

-- Cells ---------------------------------------------------------------------------------------------------------------

local order: { GridId } = {}
for id in GridConfig.Grids do
	table.insert(order, id)
end
table.sort(order, function(a: GridId, b: GridId)
	return GridConfig.Grids[a].Order < GridConfig.Grids[b].Order
end)

local firstNode: { [GridId]: number } = {}
local gridOf: { GridId } = {}
local cellOf: { number } = {}
local columnOf: { number } = {}
local rowOf: { number } = {}
local beside: { { number } } = {}
local climbs: { { boolean } } = {} -- goes with `beside`: whether that step goes up or down in a cave
local heart: { [number]: boolean } = {}
local root = 0 -- the heart cell where every way ends
for _, id in order do
	firstNode[id] = #gridOf
	for cell = 1, Grid.Count(id) do
		local column, row = Grid.At(id, cell)
		table.insert(gridOf, id)
		table.insert(cellOf, cell)
		table.insert(columnOf, column)
		table.insert(rowOf, row)
	end
end
local COUNT = #gridOf
local TENTHS = 10
local ROCK, ROAD, WATER, WALL, NOTHING =
	string.byte("0"), string.byte("r"), string.byte("w"), string.byte("#"), string.byte("x")

function BoardingSim.Node(id: GridId, cell: number): number
	return firstNode[id] + cell
end

function BoardingSim.Place(node: number): (GridId, number)
	return gridOf[node], cellOf[node]
end

for node = 1, COUNT do
	local id = gridOf[node]
	local grid = GridConfig.Grids[id]
	local column, row = columnOf[node], rowOf[node]
	local list: { number } = {}
	if column > 1 then
		table.insert(list, node - 1)
	end
	if column < grid.Columns then
		table.insert(list, node + 1)
	end
	if row > 1 then
		table.insert(list, node - grid.Columns)
	end
	if row < grid.Rows then
		table.insert(list, node + grid.Columns)
	end
	beside[node] = list
	local rises: { boolean } = {}
	for index, other in list do
		rises[index] = grid.Kind == "Cave" and math.abs(other - node) > 1
	end
	climbs[node] = rises
	if Grid.IsHeart(id, cellOf[node]) then
		heart[node] = true
		root = if root == 0 then node else root
	end
end
local function join(a: number, b: number)
	table.insert(beside[a], b)
	table.insert(beside[b], a)
	table.insert(climbs[a], false)
	table.insert(climbs[b], false)
end
for _, way in GridConfig.Ways do
	join(
		BoardingSim.Node(way.A, Grid.Cell(way.A, way.ColumnA, way.RowA)),
		BoardingSim.Node(way.B, Grid.Cell(way.B, way.ColumnB, way.RowB))
	)
end
for link, config in LinkConfig.Links do
	if config.Own then
		-- The steps to the shelves are there whenever both ends are open
		local a, b = Grid.LinkEnds(link)
		join(BoardingSim.Node(a.Grid, a.Cell), BoardingSim.Node(b.Grid, b.Cell))
	end
end

function BoardingSim.IsHeart(node: number): boolean
	return heart[node] == true
end

local function cellsOf(state: State, id: GridId): string
	local land = state.Land[id]
	return if land then land.Cells else Grid.Start(id)
end

local function works(building: Building): boolean
	return building.Progress >= 1 and building.Health >= TownConfig.BrokenBelow
end

-- Ways ----------------------------------------------------------------------------------------------------------------

-- What each node costs to walk onto; nil where nobody can.
local function costs(state: State, ground: BoardingConfig.Ground): { [number]: number }
	local cost: { [number]: number } = {}
	for _, id in order do
		if not state.Open[id] then
			continue
		end
		local cells = cellsOf(state, id)
		local cave = GridConfig.Grids[id].Kind == "Cave"
		local first = firstNode[id]
		for cell = 1, Grid.Count(id) do
			local letter = string.byte(cells, cell)
			if cave then
				cost[first + cell] = if letter == ROCK then ground.Rock else ground.Road
			elseif letter ~= NOTHING then
				cost[first + cell] = if letter == ROAD
					then ground.Road
					elseif letter == WATER then ground.Water
					elseif letter == WALL then ground.Wall
					elseif letter == ROCK then ground.Rock -- a cavern (CAVERNS.md)
					else ground.Ground
			end
		end
	end
	for _, building in state.Buildings do
		local config = CityConfig[building.Kind]
		if config == nil or not state.Open[building.Grid] then
			continue
		end
		local cave = GridConfig.Grids[building.Grid].Kind == "Cave"
		local price = if not works(building) and not config.Decor
			then ground.Ground -- a ruin holds nobody up
			elseif building.Kind == "Gatehouse" then ground.Gate
			elseif config.Decor then ground.Decor
			elseif cave then ground.CaveHouse
			else ground.House
		for _, cell in Grid.Footprint(building.Grid, building.Kind, building.Plot, building.Turn) do
			local node = firstNode[building.Grid] + cell
			if cost[node] then
				cost[node] = price
			end
		end
	end
	return cost
end

local function climb(from: number, to: number, extra: number): number
	local id = gridOf[from]
	return if id == gridOf[to] and rowOf[from] ~= rowOf[to] and GridConfig.Grids[id].Kind == "Cave" then extra else 0
end

-- The best way to the heart from everywhere, for soldiers to whom the ground costs this much. Costs are tenths at the
-- finest, so the nodes can wait in one list for each length of way: far quicker than keeping them sorted.
function BoardingSim.Field(state: State, ground: BoardingConfig.Ground): Field
	local cost = costs(state, ground)
	local extra = math.round(ground.Climb * TENTHS)
	local far = table.create(COUNT, math.huge) -- in tenths
	local nextOf: { [number]: number } = {}
	local waiting: { [number]: { number } } = { [0] = { root } }
	local last, at = 0, 0
	far[root] = 0
	while at <= last do
		local list = waiting[at]
		if list then
			for _, node in list do
				if far[node] ~= at then
					continue -- a shorter way was found since
				end
				local onto = at + math.round((cost[node] or ground.Road) * TENTHS)
				local rises = climbs[node]
				for index, other in beside[node] do
					local total = if rises[index] then onto + extra else onto
					if total < far[other] and cost[other] then
						far[other] = total
						nextOf[other] = node
						local there = waiting[total]
						if there then
							table.insert(there, other)
						else
							waiting[total] = { other }
							last = math.max(last, total)
						end
					end
				end
			end
		end
		at += 1
	end
	local left: { [number]: number } = {}
	for node, total in far do
		if total < math.huge then
			left[node] = total / TENTHS
		end
	end
	return { Next = nextOf, Left = left, Cost = cost }
end

-- The next node on the way from one node to another, through the tree of a field. nil when there, or when no way leads there.
function BoardingSim.Step1(field: Field, from: number, goal: number): number?
	if from == goal or field.Left[from] == nil or field.Left[goal] == nil then
		return nil
	end
	local node: number? = goal
	while node do
		local up = field.Next[node]
		if up == from then
			return node
		end
		node = up
	end
	return field.Next[from]
end

-- Training ------------------------------------------------------------------------------------------------------------

function BoardingSim.ArmySize(army: Army?): number
	local count = 0
	for _, kind in RULES.Trained do
		count += if army then army[kind] or 0 else 0
	end
	return count
end

-- How many soldiers the barracks have beds for.
function BoardingSim.Room(state: State): number
	local room = 0
	for _, building in state.Buildings do
		local config = CityConfig[building.Kind]
		if config and config.Soldiers and works(building) then
			room += math.floor(config.Soldiers * Core.Worth(building))
		end
	end
	return math.min(room, RULES.MostSoldiers)
end

function BoardingSim.CanTrain(state: State, army: Army, kind: string): (boolean, string?)
	local config = KINDS[kind]
	local cost = if config then config.Cost else nil
	if cost == nil then
		return false, "Nobody can train that."
	end
	local room = BoardingSim.Room(state)
	if room == 0 then
		return false, "Build barracks first."
	elseif BoardingSim.ArmySize(army) >= room then
		return false,
			if room >= RULES.MostSoldiers then "Your army is complete." else "The barracks are full. Build more."
	end
	for good, amount in cost do
		if (state.Goods[good] or 0) < amount then
			return false, `Needs {amount} {string.lower(good)}.`
		end
	end
	if state.Coins < config.Coins then
		return false, `Needs {config.Coins} coins.`
	end
	return true, nil
end

function BoardingSim.Train(state: State, army: Army, kind: string): (boolean, string?)
	local can, reason = BoardingSim.CanTrain(state, army, kind)
	if not can then
		return false, reason
	end
	local config = KINDS[kind]
	for good, amount in config.Cost or {} :: { [string]: number } do
		state.Goods[good] -= amount
	end
	state.Coins -= config.Coins
	army[kind] = (army[kind] or 0) + 1
	return true, nil
end

-- What a save or a client may contain: whole numbers of known kinds, no more than an army can be.
function BoardingSim.CleanArmy(data: any): Army
	local army: Army = {}
	local left = RULES.MostSoldiers
	for _, kind in RULES.Trained do
		local count = if type(data) == "table" then data[kind] else nil
		if type(count) == "number" and count >= 1 and count < math.huge then
			local taken = math.min(math.floor(count), left)
			army[kind] = if taken > 0 then taken else nil
			left -= taken
		end
	end
	return army
end

-- The army of a stone giant whose town has this many buildings. `against` is how many soldiers the players there have on
-- average: stone giants bring Fewer less than that, so that somebody's first few soldiers can win.
function BoardingSim.RivalArmy(buildings: number, against: number?): Army
	local rule = RULES.Rivals
	local size = math.clamp(math.floor(buildings / rule.PerBuildings), rule.Least, rule.Most)
	if against then
		size = math.min(size, math.max(rule.Least, math.ceil(against) - rule.Fewer))
	end
	local climbers, archers = size // 4, size // 3
	return { Spears = size - climbers - archers, Archers = archers, Climbers = climbers }
end

-- Battle --------------------------------------------------------------------------------------------------------------

function BoardingSim.new(random: () -> number): Battle
	return { Clock = 0, Sides = {}, Units = {}, Events = {}, Winner = nil, NextId = 1, Random = random }
end

local function report(battle: Battle, event: Event)
	table.insert(battle.Events, event)
end

-- Ways, posts and towers change only when something breaks or is mended.
local function buildingKey(state: State): string
	local list: { string } = {}
	for _, building in state.Buildings do
		table.insert(list, if works(building) then "1" else "0")
	end
	return table.concat(list)
end

-- Making a field takes milliseconds, so in a fight there is one at a time, and only while boarders are about.
local function findWays(battle: Battle, side: Side)
	if battle.Clock < side.NextLook or (side.WaysKey == side.Key and side.ClimberKey == side.Key) then
		return
	end
	side.NextLook = battle.Clock + RULES.LookSeconds
	if side.WaysKey ~= side.Key then
		side.Ways = BoardingSim.Field(side.State, RULES.Ground)
		side.WaysKey = side.Key
	else
		side.ClimberWays = BoardingSim.Field(side.State, RULES.ClimberGround)
		side.ClimberKey = side.Key
	end
end

local function survey(side: Side)
	local key = buildingKey(side.State)
	if key == side.Key then
		return
	end
	side.Key = key
	local posts: { number } = {}
	local ready: { [number]: number } = {}
	for _, tower in side.Towers do
		ready[tower.Node] = tower.Ready
	end
	table.clear(side.Towers)
	for _, building in side.State.Buildings do
		local config = CityConfig[building.Kind]
		if config == nil or not works(building) or not side.State.Open[building.Grid] then
			continue
		end
		local node = BoardingSim.Node(building.Grid, building.Plot)
		if config.Soldiers then
			if side.Ways.Left[node] then
				table.insert(posts, node)
			end
		elseif config.Defence then
			table.insert(
				side.Towers,
				{ Node = node, Defence = config.Defence * Core.Worth(building), Ready = ready[node] or 0 }
			)
		end
	end
	if #posts == 0 then
		posts = { root }
	end
	side.Posts = posts
end

-- Everything at once, before a round
local function prepare(battle: Battle, side: Side)
	for _ = 1, 2 do
		side.NextLook = battle.Clock
		side.Key = buildingKey(side.State)
		findWays(battle, side)
	end
	side.NextLook = battle.Clock
	side.Key = "?" -- posts need the ways
	survey(side)
end

local function postOf(side: Side, unit: Unit): number
	-- Townsfolk stay by the heart
	return if unit.Kind == "Militia" then root else side.Posts[unit.Id % #side.Posts + 1]
end

local function settle(side: Side, unit: Unit)
	unit.Status = "Home"
	unit.On = unit.Owner
	unit.Node = postOf(side, unit)
	unit.To = nil
	unit.Share = 0
	if unit.Health <= 0 then
		unit.Health = KINDS[unit.Kind].Health -- rested; whoever was called home keeps their bruises
	end
	unit.Dazed = 0
	unit.Wait = 0
	unit.Ready = 0
	unit.Fighting = false
end

function BoardingSim.Join(battle: Battle, state: State, army: Army)
	BoardingSim.Leave(battle, state.TownId)
	local counts = BoardingSim.CleanArmy(army)
	local empty: Field = { Next = {}, Left = {}, Cost = {} }
	local side: Side = {
		TownId = state.TownId,
		State = state,
		Army = counts,
		Ways = empty,
		ClimberWays = empty,
		Key = "?",
		WaysKey = "?",
		ClimberKey = "?",
		NextLook = 0,
		Posts = {},
		Towers = {},
		Grip = nil,
		Contested = false,
		NextWave = RULES.AfterSeconds,
		Down = 0,
	}
	prepare(battle, side)
	battle.Sides[state.TownId] = side
	local people = 0
	for _, count in state.People do
		people += count
	end
	local militia = RULES.Militia
	counts.Militia = math.clamp(math.floor(people / militia.PerPeople), militia.Least, militia.Most)
	for _, kind in { "Spears", "Archers", "Climbers", "Militia" } do
		for _ = 1, counts[kind] or 0 do
			local unit: Unit = {
				Id = battle.NextId,
				Owner = state.TownId,
				On = state.TownId,
				Kind = kind,
				Health = 0,
				Status = "Home",
				Node = root,
				To = nil,
				Share = 0,
				Ready = 0,
				Dazed = 0,
				Wait = 0,
				Fighting = false,
			}
			battle.NextId = battle.NextId % 65535 + 1
			settle(side, unit)
			table.insert(battle.Units, unit)
		end
	end
end

-- Sends everybody of this town who is away back home.
local function callHome(battle: Battle, townId: number): number
	local count = 0
	for _, unit in battle.Units do
		if unit.Owner == townId and (unit.Status == "Aboard" or unit.Status == "Crossing") then
			unit.Status = "Resting"
			unit.Wait = RULES.ReturnSeconds
			unit.Fighting = false
			count += 1
		end
	end
	return count
end

function BoardingSim.Leave(battle: Battle, townId: number)
	if battle.Sides[townId] == nil then
		return
	end
	battle.Sides[townId] = nil
	for index = #battle.Units, 1, -1 do
		local unit = battle.Units[index]
		if unit.Owner == townId then
			table.remove(battle.Units, index)
		elseif unit.On == townId and unit.Status ~= "Resting" then
			unit.Status = "Resting"
			unit.Wait = RULES.ReturnSeconds
			unit.Fighting = false
		end
	end
	for _, side in battle.Sides do
		if side.Grip and side.Grip.Owner == townId then
			side.Grip = nil
		end
	end
end

-- A new round: everybody at home, every gem in its place.
function BoardingSim.Restart(battle: Battle)
	battle.Clock = 0
	battle.Winner = nil
	for _, side in battle.Sides do
		prepare(battle, side)
		side.Grip = nil
		side.Contested = false
		side.Down = 0
		side.NextWave = RULES.AfterSeconds
	end
	for _, unit in battle.Units do
		unit.Health = 0
		settle(battle.Sides[unit.Owner], unit)
	end
end

-- A round that ended without a gem being taken: whoever is away goes home, and nobody holds a gem any more.
function BoardingSim.Finish(battle: Battle)
	for townId, side in battle.Sides do
		if callHome(battle, townId) > 0 then
			report(battle, { Kind = "Home", From = townId })
		end
		side.Grip = nil
		side.Contested = false
	end
end

-- Where a wave lands that comes from this direction (in the space of the golem it boards).
function BoardingSim.Landing(state: State, direction: { X: number, Y: number, Z: number }): GridId
	local best: GridId = "LeftShoulder"
	local most = -math.huge
	for _, id in order do
		local side = RULES.Landings[id]
		if side and state.Open[id] then
			local score = side.X * direction.X + side.Y * direction.Y + side.Z * direction.Z
			if score > most then
				best, most = id, score
			end
		end
	end
	return best
end

-- The outer edge of a deck, or the lowest hollows of a cave.
local function shore(side: Side, id: GridId): { number }
	local grid = GridConfig.Grids[id]
	local list: { number } = {}
	local best = math.huge
	local cells = cellsOf(side.State, id)
	for cell = 1, Grid.Count(id) do
		local node = firstNode[id] + cell
		local column, row = columnOf[node], rowOf[node]
		local cost = side.Ways.Cost[node]
		if side.Ways.Left[node] == nil or cost == nil then
			continue
		end
		local depth: number
		if grid.Kind ~= "Deck" then
			-- A cavern is entered at its mouth, which is its first row
			if not Grid.IsDug(cells, cell) then
				continue
			end
			depth = row
		else
			if cost > RULES.Ground.Water then
				continue -- not onto a roof or a wall
			end
			local middle = GridConfig.Grids[id].Center.X
			depth = if id == "Back" then grid.Rows - row elseif middle < 0 then column else grid.Columns + 1 - column
		end
		if depth < best then
			best = depth
			table.clear(list)
		end
		if depth == best then
			table.insert(list, node)
		end
	end
	return list
end

-- Counts what stands ready at home, for screens and for CanBoard.
function BoardingSim.AtHome(battle: Battle, townId: number, kinds: { [string]: boolean }?): number
	local count = 0
	for _, unit in battle.Units do
		if
			unit.Owner == townId
			and unit.Status == "Home"
			and unit.Kind ~= "Militia"
			and (kinds == nil or kinds[unit.Kind])
		then
			count += 1
		end
	end
	return count
end

function BoardingSim.CanBoard(
	battle: Battle,
	from: number,
	to: number,
	kinds: { [string]: boolean }?
): (boolean, string?)
	local own, other = battle.Sides[from], battle.Sides[to]
	if own == nil or other == nil or from == to or battle.Winner then
		return false, "There is nobody to board."
	elseif own.Down > 0 then
		return false, "Get up first."
	elseif battle.Clock < own.NextWave then
		return false, `The ropes are ready in {math.ceil(own.NextWave - battle.Clock)} seconds.`
	elseif BoardingSim.AtHome(battle, from, kinds) == 0 then
		return false,
			if BoardingSim.ArmySize(own.Army) == 0
				then "You have no soldiers yet. Barracks train them."
				else "Nobody is ready to go."
	end
	return true, nil
end

-- Throws the ropes. `direction` points from the one who is boarded to where the wave comes from, in their body's space.
function BoardingSim.Board(
	battle: Battle,
	from: number,
	to: number,
	direction: { X: number, Y: number, Z: number },
	kinds: { [string]: boolean }?
): (boolean, string?)
	local can, reason = BoardingSim.CanBoard(battle, from, to, kinds)
	if not can then
		return false, reason
	end
	local own, other = battle.Sides[from], battle.Sides[to]
	local id = BoardingSim.Landing(other.State, direction)
	local places = shore(other, id)
	if #places == 0 then
		return false, "There is nowhere to land."
	end
	local list: { Unit } = {}
	for _, unit in battle.Units do
		if
			unit.Owner == from
			and unit.Status == "Home"
			and unit.Kind ~= "Militia"
			and (kinds == nil or kinds[unit.Kind])
		then
			table.insert(list, unit)
		end
	end
	-- The healthiest go; between equals the sturdy go first
	table.sort(list, function(a: Unit, b: Unit)
		local first, second = a.Health / KINDS[a.Kind].Health, b.Health / KINDS[b.Kind].Health
		return if first == second then a.Id < b.Id else first > second
	end)
	local start = math.floor(battle.Random() * #places)
	local nodes: { number }, units: { number }, names: { string } = {}, {}, {}
	for index = 1, math.min(#list, RULES.WaveSize) do
		local unit = list[index]
		unit.Status = "Crossing"
		unit.On = to
		unit.Node = places[(start + index - 1) % #places + 1]
		unit.To = nil
		unit.Share = 0
		unit.Fighting = false
		unit.Wait = RULES.CrossSeconds
		table.insert(nodes, unit.Node)
		table.insert(units, unit.Id)
		table.insert(names, unit.Kind)
	end
	own.NextWave = battle.Clock + RULES.WaveSeconds
	report(battle, {
		Kind = "Rope",
		From = from,
		To = to,
		Grid = id,
		Nodes = nodes,
		Units = units,
		Kinds = names,
		Seconds = RULES.CrossSeconds,
	})
	return true, nil
end

-- The two golems got too far apart: whoever is still on the ropes swings back home.
function BoardingSim.Snap(battle: Battle, from: number, to: number)
	local torn = false
	for _, unit in battle.Units do
		if unit.Status == "Crossing" and unit.Owner == from and unit.On == to then
			unit.Status = "Resting"
			unit.Wait = RULES.ReturnSeconds
			torn = true
		end
	end
	if torn then
		report(battle, { Kind = "Snap", From = from, To = to })
	end
end

-- Pairs of golems with soldiers on the ropes between them, for the one who knows how far apart they are.
function BoardingSim.Ropes(battle: Battle): { { From: number, To: number } }
	local list: { { From: number, To: number } } = {}
	local seen: { [string]: boolean } = {}
	for _, unit in battle.Units do
		local key = `{unit.Owner}>{unit.On}`
		if unit.Status == "Crossing" and not seen[key] then
			seen[key] = true
			table.insert(list, { From = unit.Owner, To = unit.On })
		end
	end
	return list
end

function BoardingSim.Recall(battle: Battle, townId: number): (boolean, string?)
	if callHome(battle, townId) == 0 then
		return false, "Nobody is away."
	end
	report(battle, { Kind = "Home", From = townId })
	return true, nil
end

-- Fighting ------------------------------------------------------------------------------------------------------------

local function active(unit: Unit): boolean
	return unit.Status == "Home" or unit.Status == "Aboard"
end

local function place(unit: Unit): (number, number)
	local node, to = unit.Node, unit.To
	if to == nil or gridOf[to] ~= gridOf[node] then
		return columnOf[node], rowOf[node]
	end
	return columnOf[node] + (columnOf[to] - columnOf[node]) * unit.Share,
		rowOf[node] + (rowOf[to] - rowOf[node]) * unit.Share
end

local function gap(a: Unit, b: Unit): number
	if gridOf[a.Node] ~= gridOf[b.Node] then
		-- On both sides of a way between two districts
		return if table.find(beside[a.Node], b.Node) then 1 else math.huge
	end
	local ax, ay = place(a)
	local bx, by = place(b)
	return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

-- Rock stops arrows; on a deck they fly over everything.
local function sees(state: State, from: number, to: number): boolean
	local id = gridOf[from]
	if id ~= gridOf[to] then
		return table.find(beside[from], to) ~= nil
	elseif GridConfig.Grids[id].Kind == "Deck" or GridConfig.Grids[id].Kind == "Storey" then
		return true
	end
	local cells = cellsOf(state, id)
	local dx, dy = columnOf[to] - columnOf[from], rowOf[to] - rowOf[from]
	local steps = math.max(math.abs(dx), math.abs(dy))
	for step = 1, steps - 1 do
		local column = math.round(columnOf[from] + dx * step / steps)
		local row = math.round(rowOf[from] + dy * step / steps)
		local cell = Grid.Cell(id, column, row)
		if not Grid.IsDug(cells, cell) then
			return false
		end
	end
	return true
end

local function knockOut(battle: Battle, unit: Unit)
	report(battle, { Kind = "Out", From = unit.Owner, To = unit.On, Unit = unit.Id, Node = unit.Node })
	local rest = RULES.RestSeconds
	unit.Wait = if unit.Status == "Aboard" then rest.Raider else rest.Defender
	unit.Status = "Resting"
	unit.Fighting = false
	unit.To = nil
	unit.Share = 0
end

local function hurt(battle: Battle, unit: Unit, damage: number)
	if not active(unit) then
		return
	end
	unit.Health -= damage
	if unit.Health <= 0 then
		knockOut(battle, unit)
	end
end

-- Townsfolk are braver the more they are outnumbered.
local function heartiness(battle: Battle, unit: Unit, foe: Unit): number
	if unit.Kind ~= "Militia" then
		return 1
	end
	local rule = RULES.Underdog
	local own, theirs = battle.Sides[unit.Owner], battle.Sides[foe.Owner]
	local ratio = (BoardingSim.ArmySize(theirs.Army) + rule.Even) / (BoardingSim.ArmySize(own.Army) + rule.Even)
	return math.clamp(ratio ^ rule.Power, 1, rule.Most)
end

type Crowd = { [Unit]: number }

-- Strikes, or keeps standing in front of an enemy. False when there is nobody to fight.
local function fight(battle: Battle, side: Side, unit: Unit, here: { Unit }, crowd: Crowd): boolean
	local config = KINDS[unit.Kind]
	local best: Unit? = nil
	local nearest = math.huge
	local close = false
	for _, other in here do
		if other.Owner == unit.Owner or not active(other) then
			continue
		end
		local distance = gap(unit, other)
		if distance > config.Reach or not sees(side.State, unit.Node, other.Node) then
			continue
		end
		close = true
		if distance < nearest and (config.Shoots or (crowd[other] or 0) < RULES.Gang) then
			best, nearest = other, distance
		end
	end
	unit.Fighting = close
	if best == nil then
		return close
	end
	if not config.Shoots then
		crowd[best] = (crowd[best] or 0) + 1
	end
	if unit.Ready <= 0 then
		unit.Ready = config.Every
		if config.Shoots then
			report(battle, { Kind = "Arrow", To = side.TownId, Node = unit.Node, Target = best.Id })
		end
		hurt(battle, best, config.Damage * heartiness(battle, unit, best) / heartiness(battle, best, unit))
	end
	return true
end

local function walk(side: Side, unit: Unit, goal: number, dt: number)
	local field = if unit.Kind == "Climbers" then side.ClimberWays else side.Ways
	local ground = if unit.Kind == "Climbers" then RULES.ClimberGround else RULES.Ground
	local left = dt * KINDS[unit.Kind].Speed
	while left > 0 do
		local to = unit.To
		if to == nil then
			to = BoardingSim.Step1(field, unit.Node, goal)
			if to == nil then
				return
			end
			unit.To = to
			unit.Share = 0
		end
		local cost = (field.Cost[to :: number] or 1) + climb(unit.Node, to :: number, ground.Climb)
		if unit.Status == "Home" then
			cost = math.min(cost, RULES.HomeMost)
		end
		local need = (1 - unit.Share) * cost
		if need > left then
			unit.Share += left / cost
			return
		end
		left -= need
		unit.Node = to :: number
		unit.To = nil
		unit.Share = 0
	end
end

-- The boarder that a defender should go for: the one closest to the heart who isn't surrounded yet.
local function quarry(side: Side, raiders: { Unit }, chased: Crowd): Unit?
	local best: Unit? = nil
	local least = math.huge
	for _, raider in raiders do
		local urgency = (side.Ways.Left[raider.Node] or 999) + (chased[raider] or 0) * RULES.ChasedCells
		if active(raider) and urgency < least then
			best, least = raider, urgency
		end
	end
	return best
end

local function stepTowers(battle: Battle, side: Side, raiders: { Unit }, dt: number)
	local rule = RULES.Tower
	for _, tower in side.Towers do
		tower.Ready = math.max(0, tower.Ready - dt)
		if tower.Ready > 0 or side.Down > 0 then
			continue
		end
		local target: Unit? = nil
		local nearest = rule.Reach
		for _, raider in raiders do
			if active(raider) and gridOf[raider.Node] == gridOf[tower.Node] then
				local x, y = place(raider)
				local distance = math.sqrt((x - columnOf[tower.Node]) ^ 2 + (y - rowOf[tower.Node]) ^ 2)
				if distance <= nearest and sees(side.State, tower.Node, raider.Node) then
					target, nearest = raider, distance
				end
			end
		end
		if target then
			tower.Ready = rule.Every
			report(battle, { Kind = "Arrow", To = side.TownId, Node = tower.Node, Target = target.Id })
			hurt(battle, target, rule.Damage * tower.Defence ^ 0.7)
		end
	end
end

local function stepGem(battle: Battle, side: Side, raiders: { Unit }, here: { Unit }, dt: number)
	-- Who has the most soldiers in the heart
	local counts: { [number]: number } = {}
	local holder: number? = nil
	for _, raider in raiders do
		if active(raider) and heart[raider.Node] and raider.Dazed <= 0 then
			local count = (counts[raider.Owner] or 0) + 1
			counts[raider.Owner] = count
			if holder == nil or count > counts[holder] then
				holder = raider.Owner
			end
		end
	end
	local contested = false
	if holder then
		for _, other in here do
			if other.Owner == holder or not active(other) or other.Dazed > 0 then
				continue
			end
			for _, raider in raiders do
				if raider.Owner == holder and active(raider) and heart[raider.Node] then
					contested = contested or gap(other, raider) <= RULES.ContestCells
				end
			end
		end
	end
	side.Contested = contested
	local grip = side.Grip
	if holder and contested then
		return
	elseif holder and (grip == nil or grip.Owner == holder) then
		if grip == nil then
			grip = { Owner = holder, Share = 0 }
			side.Grip = grip
			report(battle, { Kind = "Held", From = holder, To = side.TownId })
		end
		local hold = grip :: Grip
		local seconds = RULES.HoldSeconds + RULES.HoldPerCastle * side.State.Castle.Rank
		local pace = math.min(1 + RULES.HoldCrowd * (counts[holder] - 1), RULES.HoldMost)
		hold.Share = math.min(1, hold.Share + dt * pace / seconds)
		if hold.Share >= 1 and battle.Winner == nil then
			battle.Winner = holder
			report(battle, { Kind = "Taken", From = holder, To = side.TownId })
		end
	elseif grip then
		-- Let go, or held by somebody else, who has to pull their fingers off first
		grip.Share -= dt / RULES.ReleaseSeconds
		if grip.Share <= 0 then
			side.Grip = nil
			report(battle, { Kind = "Freed", From = grip.Owner, To = side.TownId })
		end
	end
end

local function stepSide(battle: Battle, side: Side, dt: number)
	side.Down = math.max(0, side.Down - dt)
	survey(side)
	local here: { Unit }, raiders: { Unit } = {}, {}
	for _, unit in battle.Units do
		if unit.On == side.TownId and active(unit) then
			table.insert(here, unit)
			if unit.Status == "Aboard" then
				table.insert(raiders, unit)
			end
		end
	end
	if #raiders > 0 then
		findWays(battle, side)
	end
	local crowd: Crowd, chased: Crowd = {}, {}
	local standing: { [number]: Unit } = {}
	for _, unit in here do
		if not active(unit) then
			continue -- knocked out by somebody earlier in this list
		end
		unit.Ready = math.max(0, unit.Ready - dt)
		if unit.Dazed > 0 then
			unit.Dazed = math.max(0, unit.Dazed - dt)
			unit.Fighting = false
			continue
		end
		if #raiders > 0 and fight(battle, side, unit, here, crowd) then
			continue
		end
		unit.Fighting = false
		if unit.Status == "Aboard" then
			-- One soldier per cell round the gem, or they all stand in the same place
			local at = unit.Node
			if not heart[at] or unit.To or (standing[at] or unit) ~= unit then
				walk(side, unit, root, dt)
			end
			if heart[unit.Node] and unit.To == nil and standing[unit.Node] == nil then
				standing[unit.Node] = unit
			end
			continue
		end
		local goal = quarry(side, raiders, chased)
		if goal then
			chased[goal] = (chased[goal] or 0) + 1
			walk(side, unit, goal.Node, dt)
		else
			unit.Health = math.min(KINDS[unit.Kind].Health, unit.Health + RULES.HealPerSecond * dt)
			walk(side, unit, postOf(side, unit), dt)
		end
	end
	stepTowers(battle, side, raiders, dt)
	stepGem(battle, side, raiders, here, dt)
end

-- One step of everything. Read and empty battle.Events afterwards.
function BoardingSim.Step(battle: Battle, dt: number)
	if battle.Winner then
		return
	end
	battle.Clock += dt
	local landed: { [string]: boolean } = {}
	for _, unit in battle.Units do
		if unit.Status ~= "Crossing" and unit.Status ~= "Resting" then
			continue
		end
		unit.Wait -= dt
		if unit.Wait > 0 then
			continue
		elseif unit.Status == "Crossing" then
			unit.Status = "Aboard"
			local key = `{unit.Owner}>{unit.On}`
			if not landed[key] then
				landed[key] = true
				report(battle, { Kind = "Landed", From = unit.Owner, To = unit.On, Grid = gridOf[unit.Node] })
			end
		else
			settle(battle.Sides[unit.Owner], unit)
		end
	end
	for _, side in battle.Sides do
		stepSide(battle, side, dt)
		if battle.Winner then
			return
		end
	end
end

-- What the golems do ---------------------------------------------------------------------------------------------------

-- A golem's own stomp shakes boarders off its decks.
function BoardingSim.Stomp(battle: Battle, townId: number)
	local rule = RULES.Stomp
	for _, unit in battle.Units do
		if unit.On == townId and unit.Status == "Aboard" then
			local deck = GridConfig.Grids[gridOf[unit.Node]].Kind == "Deck"
			unit.Dazed = math.max(unit.Dazed, if deck then rule.DeckDaze else rule.CaveDaze)
			if deck then
				hurt(battle, unit, rule.Damage)
			end
		end
	end
end

-- A golem was hit there: its own soldiers on that district are thrown about, boarders hold on to their ropes.
function BoardingSim.Hit(battle: Battle, townId: number, id: GridId, damage: number)
	local rule = RULES.Hit
	for _, unit in battle.Units do
		if unit.On == townId and active(unit) and gridOf[unit.Node] == id then
			if unit.Status == "Home" then
				unit.Dazed = math.max(unit.Dazed, rule.Daze)
			end
			hurt(battle, unit, damage * (if unit.Status == "Home" then rule.Share else rule.BoarderShare))
		end
	end
end

-- Knocked out: its soldiers abroad come home, those at home see stars as long as it lies there.
function BoardingSim.Knockdown(battle: Battle, townId: number, seconds: number)
	local side = battle.Sides[townId]
	if side == nil then
		return
	end
	side.Down = seconds
	if callHome(battle, townId) > 0 then
		report(battle, { Kind = "Home", From = townId })
	end
	for _, unit in battle.Units do
		if unit.Owner == townId and unit.Status == "Home" then
			unit.Dazed = math.max(unit.Dazed, seconds)
		end
	end
end

-- Snapshots -----------------------------------------------------------------------------------------------------------

export type Seen = {
	Id: number,
	Owner: number,
	On: number,
	Kind: string,
	Health: number, -- share
	Node: number,
	To: number?,
	Share: number,
	Fighting: boolean,
	Dazed: boolean,
}
export type SideView = {
	TownId: number,
	Home: Army, -- ready to go, by kind
	Away: number,
	Resting: number,
	Boarders: number, -- enemies on this golem
	Grip: Grip?,
	Contested: boolean,
	WaveIn: number, -- seconds until the ropes are ready
}
export type Snapshot = { Sides: { SideView }, Units: buffer, Winner: number? }

local BYTES = 11
local KIND_NAMES = { "Spears", "Archers", "Climbers", "Militia" }

-- Everybody on a golem that is being boarded. The others stand at their posts, and nobody needs to hear about them.
function BoardingSim.Snapshot(battle: Battle): Snapshot
	local views: { SideView } = {}
	local index: { [number]: number } = {}
	local boarded: { [number]: boolean } = {}
	for townId, side in battle.Sides do
		local view: SideView = {
			TownId = townId,
			Home = {},
			Away = 0,
			Resting = 0,
			Boarders = 0,
			Grip = if side.Grip then table.clone(side.Grip) else nil,
			Contested = side.Contested,
			WaveIn = math.max(0, side.NextWave - battle.Clock),
		}
		table.insert(views, view)
		index[townId] = #views
	end
	for _, unit in battle.Units do
		local view = views[index[unit.Owner]]
		if unit.Status == "Aboard" then
			boarded[unit.On] = true
			views[index[unit.On]].Boarders += 1
		end
		if unit.Kind == "Militia" then
			continue
		elseif unit.Status == "Home" then
			view.Home[unit.Kind] = (view.Home[unit.Kind] or 0) + 1
		elseif unit.Status == "Resting" then
			view.Resting += 1
		else
			view.Away += 1
		end
	end
	local shown: { Unit } = {}
	for _, unit in battle.Units do
		if active(unit) and boarded[unit.On] then
			table.insert(shown, unit)
		end
	end
	local data = buffer.create(#shown * BYTES)
	for at, unit in shown do
		local offset = (at - 1) * BYTES
		local kind = table.find(KIND_NAMES, unit.Kind) or 1
		buffer.writeu16(data, offset, unit.Id)
		buffer.writeu8(data, offset + 2, index[unit.Owner])
		buffer.writeu8(data, offset + 3, index[unit.On])
		buffer.writeu8(data, offset + 4, kind + (if unit.Fighting then 16 else 0) + (if unit.Dazed > 0 then 32 else 0))
		buffer.writeu16(data, offset + 5, unit.Node)
		buffer.writeu16(data, offset + 7, unit.To or 0)
		buffer.writeu8(data, offset + 9, math.floor(unit.Share * 255))
		buffer.writeu8(data, offset + 10, math.ceil(math.clamp(unit.Health / KINDS[unit.Kind].Health, 0, 1) * 255))
	end
	return { Sides = views, Units = data, Winner = battle.Winner }
end

function BoardingSim.Read(snapshot: Snapshot): { Seen }
	local list: { Seen } = {}
	local data = snapshot.Units
	for offset = 0, buffer.len(data) - BYTES, BYTES do
		local flags = buffer.readu8(data, offset + 4)
		local to = buffer.readu16(data, offset + 7)
		table.insert(list, {
			Id = buffer.readu16(data, offset),
			Owner = snapshot.Sides[buffer.readu8(data, offset + 2)].TownId,
			On = snapshot.Sides[buffer.readu8(data, offset + 3)].TownId,
			Kind = KIND_NAMES[flags % 16],
			Health = buffer.readu8(data, offset + 10) / 255,
			Node = buffer.readu16(data, offset + 5),
			To = if to > 0 then to else nil,
			Share = buffer.readu8(data, offset + 9) / 255,
			Fighting = bit32.btest(flags, 16),
			Dazed = bit32.btest(flags, 32),
		})
	end
	return list
end

return table.freeze(BoardingSim)
