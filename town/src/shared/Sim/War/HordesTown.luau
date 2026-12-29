--!strict
-- What a horde does on one golem (mode Hordes, WAR.md): creatures climb up, go for the gemstone or break houses, while
-- towers, walls and guards hold them up. Pure, like all of Sim. HordesNight brings them, client/Modes/Hordes draws it from Look.
--
-- Cells of the golem are BoardingSim's nodes, and the ways to the heart are its fields: walls, moats, gates and houses
-- slow creatures as they slow soldiers.
local Shared = script.Parent.Parent.Parent
local BoardingConfig = require(Shared.Config.BoardingConfig)
local BoardingSim = require(Shared.Sim.BoardingSim)
local CityConfig = require(Shared.Config.CityConfig)
local Core = require(Shared.Sim.Kingdom.Core)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local Hordes = require(Shared.Config.Modes.Hordes)
local KingdomTypes = require(Shared.KingdomTypes)
local TownConfig = require(Shared.Config.TownConfig)

type GridId = GridConfig.GridId
type State = KingdomTypes.KingdomState
type Building = KingdomTypes.Building

export type Foe = {
	Id: number,
	Kind: string, -- of Hordes.Kinds
	Health: number,
	Most: number,
	Climbing: number, -- seconds until they are up; 0 when they are
	Node: number, -- where they are, or will come up
	To: number?,
	Share: number,
	Ready: number,
	Dazed: number,
	Fighting: boolean,
}
export type Guard = {
	Id: number,
	Kind: string, -- of BoardingConfig.Kinds
	Health: number,
	Post: number,
	Node: number,
	To: number?,
	Share: number,
	Ready: number,
	Dazed: number,
	Resting: number,
	Fighting: boolean,
}
type Tower = { Node: number, Grid: GridId, Defence: number, Ready: number, Building: Building }

-- "Up" (Id, Grid), "Gone" (Id: beaten), "Shot" (Node: from there, Id), "Hit" and "Broken" (BuildingId), "GuardOut" (Id, Node),
-- "Held" and "Freed" (the gemstone), "Taken"
export type Event = { Kind: string, Id: number?, Node: number?, Grid: GridId?, BuildingId: number? }

-- A blow of a tower at somebody on the ground: `Turn` spreads them over those within reach
export type Bolt = { Node: number, Damage: number, Turn: number }

export type Town = {
	State: State,
	Clock: number,
	Foes: { Foe },
	Guards: { Guard },
	Towers: { Tower },
	Ways: BoardingSim.Field,
	Key: string,
	WaysKey: string,
	NextLook: number,
	Grip: number, -- 0..1
	Held: boolean,
	Contested: boolean,
	Taken: boolean,
	Beaten: number,
	Broken: number,
	Turn: number,
	Events: { Event },
	NextId: number,
	Random: () -> number,
}

local HordesTown = {}

local RULES = Hordes
local KINDS = Hordes.Kinds
local SOLDIERS = BoardingConfig.Kinds

local root = 0
for cell = 1, Grid.Count("Chest") do
	if Grid.IsHeart("Chest", cell) then
		root = BoardingSim.Node("Chest", cell)
		break
	end
end

local function report(town: Town, event: Event)
	table.insert(town.Events, event)
end

local function works(building: Building): boolean
	return building.Progress >= 1 and building.Health >= TownConfig.BrokenBelow
end

local function isTarget(state: State, building: Building): boolean
	local config = CityConfig[building.Kind]
	return config ~= nil and not config.Decor and state.Open[building.Grid] == true and works(building)
end

local function at(node: number): (GridId, number, number)
	local id, cell = BoardingSim.Place(node)
	local column, row = Grid.At(id, cell)
	return id, column, row
end

-- The town as the horde finds it -------------------------------------------------------------------------------------

local function keyOf(state: State): string
	local list: { string } = {}
	for _, building in state.Buildings do
		table.insert(list, if works(building) then "1" else "0")
	end
	return table.concat(list)
end

local function survey(town: Town)
	local key = keyOf(town.State)
	if key ~= town.Key then
		town.Key = key
		for index = #town.Towers, 1, -1 do
			if not works(town.Towers[index].Building) then
				table.remove(town.Towers, index)
			end
		end
		local known: { [Building]: boolean } = {}
		for _, tower in town.Towers do
			known[tower.Building] = true
		end
		for _, building in town.State.Buildings do
			local config = CityConfig[building.Kind]
			-- Barracks send people out instead of shooting
			if
				config
				and config.Defence
				and not config.Soldiers
				and not known[building]
				and isTarget(town.State, building)
			then
				table.insert(town.Towers, {
					Node = BoardingSim.Node(building.Grid, building.Plot),
					Grid = building.Grid,
					Defence = config.Defence * Core.Worth(building),
					Ready = town.Random() * RULES.Tower.Every,
					Building = building,
				})
			end
		end
	end
	-- A field takes milliseconds: seldom, and only when something stands or lies that didn't
	if town.WaysKey ~= town.Key and town.Clock >= town.NextLook then
		town.NextLook = town.Clock + BoardingConfig.LookSeconds
		town.WaysKey = town.Key
		town.Ways = BoardingSim.Field(town.State, RULES.Ground)
	end
end

-- How much this town draws: 1 for TownPeople.
function HordesTown.SizeOf(state: State): number
	return math.clamp((state.MostPeople / RULES.TownPeople) ^ RULES.TownPower, RULES.TownLeast, RULES.TownMost)
end

-- `soldiers` guard the town beside its townsfolk, by kind of BoardingConfig.Trained. Changes `state`: give it a copy.
function HordesTown.new(state: State, soldiers: { [string]: number }, random: () -> number): Town
	local town: Town = {
		State = state,
		Clock = 0,
		Foes = {},
		Guards = {},
		Towers = {},
		Ways = { Next = {}, Left = {}, Cost = {} },
		Key = "?",
		WaysKey = "?",
		NextLook = 0,
		Grip = 0,
		Held = false,
		Contested = false,
		Taken = false,
		Beaten = 0,
		Broken = 0,
		Turn = 0,
		Events = {},
		NextId = 1,
		Random = random,
	}
	survey(town)
	local people = 0
	for _, count in state.People do
		people += count
	end
	local posts: { number } = {}
	for _, building in state.Buildings do
		local config = CityConfig[building.Kind]
		local node = BoardingSim.Node(building.Grid, building.Plot)
		if config and config.Soldiers and works(building) and town.Ways.Left[node] then
			table.insert(posts, node)
		end
	end
	local rule = RULES.Guards
	local counts: { [string]: number } = BoardingSim.CleanArmy(soldiers)
	counts.Militia = math.clamp(math.floor(people / rule.PerPeople), rule.Least, rule.Most)
	for _, kind in { "Spears", "Archers", "Climbers", "Militia" } do
		for index = 1, counts[kind] or 0 do
			local post = if kind == "Militia" or #posts == 0 then root else posts[(index - 1) % #posts + 1]
			table.insert(town.Guards, {
				Id = town.NextId,
				Kind = kind,
				Health = SOLDIERS[kind].Health,
				Post = post,
				Node = post,
				To = nil,
				Share = 0,
				Ready = 0,
				Dazed = 0,
				Resting = 0,
				Fighting = false,
			})
			town.NextId += 1
		end
	end
	return town
end

-- Hurting -------------------------------------------------------------------------------------------------------------

local function hurt(town: Town, foe: Foe, damage: number)
	if foe.Health <= 0 or not (damage > 0) then
		return
	end
	foe.Health -= damage
	if foe.Health <= 0 then
		town.Beaten += 1
		report(town, { Kind = "Gone", Id = foe.Id })
	end
end

local function hurtGuard(town: Town, guard: Guard, damage: number)
	guard.Health -= damage
	if guard.Health <= 0 and guard.Resting <= 0 then
		guard.Resting = RULES.RestSeconds
		guard.Fighting = false
		guard.To = nil
		report(town, { Kind = "GuardOut", Id = guard.Id, Node = guard.Node })
	end
end

local function batter(town: Town, building: Building, share: number)
	building.Health = math.max(0, building.Health - share * math.max(0.3, CityConfig[building.Kind].Fragile))
	if works(building) then
		report(town, { Kind = "Hit", BuildingId = building.Id })
	else
		town.Broken += 1
		report(town, { Kind = "Broken", BuildingId = building.Id })
	end
end

-- Coming up -----------------------------------------------------------------------------------------------------------

-- The rim of a deck, or the mouth of a cave: where climbers come up.
local function rim(town: Town, id: GridId): { number }
	local grid = GridConfig.Grids[id]
	local land = town.State.Land[id]
	local cells = if land then land.Cells else Grid.Start(id)
	local best = math.huge
	local list: { number } = {}
	for cell = 1, Grid.Count(id) do
		local node = BoardingSim.Node(id, cell)
		local cost = town.Ways.Cost[node]
		if cost == nil or town.Ways.Left[node] == nil then
			continue
		end
		local column, row = Grid.At(id, cell)
		local depth: number
		if grid.Kind ~= "Deck" then
			if not Grid.IsDug(cells, cell) then
				continue
			end
			depth = row
		elseif cost > RULES.Ground.Water then
			continue -- not onto a roof or a wall
		else
			depth = if id == "Back"
				then grid.Rows - row
				elseif grid.Center.X < 0 then column
				else grid.Columns + 1 - column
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

-- One creature begins to climb. `side`: from the golem to where it stands, in the body's space (X right, Z back). It comes up
-- in the district whose side that is, so a golem can turn its best walls to them.
function HordesTown.Climb(town: Town, kind: string, health: number, side: { X: number, Y: number, Z: number })
	local places = rim(town, BoardingSim.Landing(town.State, side))
	table.insert(town.Foes, {
		Id = town.NextId,
		Kind = kind,
		Health = health,
		Most = health,
		Climbing = RULES.ClimbSeconds,
		Node = if #places > 0 then places[math.min(#places, 1 + math.floor(town.Random() * #places))] else root,
		To = nil,
		Share = 0,
		Ready = KINDS[kind].BiteEvery * town.Random(),
		Dazed = 0,
		Fighting = false,
	})
	town.NextId += 1
end

-- What falls over when something on the ground hits the golem: any house on an open deck, or with `towers` a tower first.
local function anyBuilding(town: Town, towers: boolean): Building?
	local list: { Building } = {}
	if towers then
		for _, tower in town.Towers do
			if works(tower.Building) then
				table.insert(list, tower.Building)
			end
		end
	end
	if #list == 0 then
		for _, building in town.State.Buildings do
			if GridConfig.Grids[building.Grid].Kind == "Deck" and isTarget(town.State, building) then
				table.insert(list, building)
			end
		end
	end
	return if #list > 0 then list[math.min(#list, 1 + math.floor(town.Random() * #list))] else nil
end

-- A blow from below at some building. Gives back its Id.
function HordesTown.Batter(town: Town, share: number, towers: boolean): number?
	local building = anyBuilding(town, towers)
	if building == nil then
		return nil
	end
	batter(town, building, share)
	return building.Id
end

function HordesTown.Daze(town: Town, seconds: number)
	for _, guard in town.Guards do
		guard.Dazed = math.max(guard.Dazed, seconds)
	end
end

-- On the golem --------------------------------------------------------------------------------------------------------

type Walker = { Node: number, To: number?, Share: number }

local function gap(a: Walker, b: Walker): number
	local first, ac, ar = at(a.Node)
	local second, bc, br = at(b.Node)
	return if first ~= second then math.huge else math.sqrt((ac - bc) ^ 2 + (ar - br) ^ 2)
end

local function walk(town: Town, one: Walker, goal: number, left: number, most: number?)
	while left > 0 do
		local to = one.To
		if to == nil then
			to = BoardingSim.Step1(town.Ways, one.Node, goal)
			if to == nil then
				return
			end
			one.To = to
			one.Share = 0
		end
		local cost = math.min(town.Ways.Cost[to :: number] or 1, most or math.huge)
		local need = (1 - one.Share) * cost
		if need > left then
			one.Share += left / cost
			return
		end
		left -= need
		one.Node = to :: number
		one.To = nil
		one.Share = 0
	end
end

-- The nearest building of that district that still stands, and how far its edge is.
local function nearestHouse(town: Town, foe: Foe): (Building?, number)
	local id, column, row = at(foe.Node)
	local best: Building? = nil
	local nearest = math.huge
	for _, building in town.State.Buildings do
		if building.Grid == id and isTarget(town.State, building) then
			local c, r = Grid.At(id, building.Plot)
			local fit = CityConfig[building.Kind].Fit
			local deck = GridConfig.Grids[id].Kind == "Deck"
			local wide = if deck and building.Turn % 2 == 1 then fit.D else fit.W
			local deep = if not deck then fit.H elseif building.Turn % 2 == 1 then fit.W else fit.D
			local dx = math.max(0, math.abs(c - column) - wide / 2)
			local dy = math.max(0, math.abs(r - row) - deep / 2)
			local away = math.sqrt(dx * dx + dy * dy)
			if away < nearest then
				best, nearest = building, away
			end
		end
	end
	return best, nearest
end

type Crowd = { [any]: number }

local function stepAboard(town: Town, foe: Foe, crowd: Crowd, standing: { [number]: boolean }, dt: number)
	local kind = KINDS[foe.Kind]
	local best: Guard? = nil
	local nearest = RULES.Reach
	for _, guard in town.Guards do
		if guard.Resting <= 0 then
			local away = gap(foe, guard)
			if away <= nearest and (crowd[guard] or 0) < BoardingConfig.Gang then
				best, nearest = guard, away
			end
		end
	end
	foe.Fighting = best ~= nil
	if best then
		crowd[best] = (crowd[best] or 0) + 1
		if foe.Ready <= 0 then
			foe.Ready = kind.BiteEvery
			hurtGuard(town, best, kind.Bite)
		end
		return
	end
	if kind.Goal == "Houses" then
		local building, away = nearestHouse(town, foe)
		if building then
			if away <= RULES.BatterReach then
				foe.Fighting = true
				if foe.Ready <= 0 then
					foe.Ready = kind.BiteEvery
					batter(town, building, kind.Batter)
				end
			else
				walk(town, foe, BoardingSim.Node(building.Grid, building.Plot), dt * kind.Pace)
			end
			return
		end
	end
	-- One for each cell round the gemstone
	if BoardingSim.IsHeart(foe.Node) and foe.To == nil and not standing[foe.Node] then
		standing[foe.Node] = true
		return
	end
	walk(town, foe, root, dt * kind.Pace)
end

local function stepGuards(town: Town, aboard: { Foe }, dt: number)
	local crowd: Crowd, chased: Crowd = {}, {}
	for _, guard in town.Guards do
		local config = SOLDIERS[guard.Kind]
		guard.Ready = math.max(0, guard.Ready - dt)
		guard.Fighting = false
		if guard.Resting > 0 then
			guard.Resting -= dt
			if guard.Resting <= 0 then
				guard.Node, guard.To, guard.Share, guard.Health = guard.Post, nil, 0, config.Health
			end
			continue
		elseif guard.Dazed > 0 then
			guard.Dazed -= dt
			continue
		end
		local best: Foe? = nil
		local nearest = config.Reach
		local goal: Foe? = nil
		local least = math.huge
		for _, foe in aboard do
			if foe.Health <= 0 then
				continue
			end
			local away = gap(guard, foe)
			if away <= nearest and (config.Shoots or (crowd[foe] or 0) < BoardingConfig.Gang) then
				best, nearest = foe, away
			end
			local urgency = (town.Ways.Left[foe.Node] or 999) + (chased[foe] or 0) * BoardingConfig.ChasedCells
			if urgency < least then
				goal, least = foe, urgency
			end
		end
		if best then
			guard.Fighting = true
			crowd[best] = (crowd[best] or 0) + 1
			if guard.Ready <= 0 then
				guard.Ready = config.Every
				if config.Shoots then
					report(town, { Kind = "Shot", Node = guard.Node, Id = best.Id })
				end
				hurt(town, best, config.Damage)
			end
		elseif goal then
			chased[goal] = (chased[goal] or 0) + 1
			walk(town, guard, goal.Node, dt * config.Speed, BoardingConfig.HomeMost)
		else
			guard.Health = math.min(config.Health, guard.Health + BoardingConfig.HealPerSecond * dt)
			walk(town, guard, guard.Post, dt * config.Speed, BoardingConfig.HomeMost)
		end
	end
end

-- Towers with nobody on the golem to shoot at give `bolts` for those on the ground, if there are any.
local function stepTowers(town: Town, ground: boolean, dt: number): { Bolt }
	local rule = RULES.Tower
	local bolts: { Bolt } = {}
	for _, tower in town.Towers do
		tower.Ready -= dt
		if tower.Ready > 0 then
			continue
		end
		tower.Ready = 0
		local target: Foe? = nil
		local nearest = rule.Reach
		local spot: Walker = { Node = tower.Node, To = nil, Share = 0 }
		for _, foe in town.Foes do
			local away = if foe.Health > 0 and foe.Climbing <= 0 then gap(foe, spot) else math.huge
			if away <= nearest then
				target, nearest = foe, away
			end
		end
		local damage = rule.Damage * tower.Defence ^ rule.Power
		if target then
			tower.Ready = rule.Every
			report(town, { Kind = "Shot", Node = tower.Node, Id = target.Id })
			hurt(town, target, damage)
		elseif ground and GridConfig.Grids[tower.Grid].Kind == "Deck" then
			tower.Ready = rule.Every
			town.Turn += 1
			table.insert(bolts, { Node = tower.Node, Damage = damage, Turn = town.Turn })
		end
	end
	return bolts
end

local function stepGem(town: Town, aboard: { Foe }, dt: number)
	local count = 0
	local contested = false
	for _, foe in aboard do
		if foe.Health > 0 and foe.Dazed <= 0 and BoardingSim.IsHeart(foe.Node) then
			count += 1
			for _, guard in town.Guards do
				if guard.Resting <= 0 and guard.Dazed <= 0 and gap(foe, guard) <= RULES.ContestCells then
					contested = true
				end
			end
		end
	end
	town.Contested = contested
	if count > 0 and contested then
		return
	elseif count > 0 then
		if not town.Held then
			town.Held = true
			report(town, { Kind = "Held" })
		end
		local seconds = RULES.HoldSeconds + RULES.HoldPerCastle * town.State.Castle.Rank
		town.Grip += dt * math.min(1 + RULES.HoldCrowd * (count - 1), RULES.HoldMost) / seconds
		if town.Grip >= 1 then
			town.Grip = 1
			town.Taken = true
			report(town, { Kind = "Taken" })
		end
	elseif town.Grip > 0 or town.Held then
		town.Grip = math.max(0, town.Grip - dt / RULES.ReleaseSeconds)
		if town.Grip <= 0 then
			town.Held = false
			report(town, { Kind = "Freed" })
		end
	end
end

-- One step ------------------------------------------------------------------------------------------------------------

-- The golem stomped: it shakes everybody who is on it.
function HordesTown.Stomp(town: Town)
	local rule = RULES.Stomp
	for _, foe in town.Foes do
		if foe.Climbing > 0 then
			if town.Random() < rule.Fall then
				hurt(town, foe, foe.Health)
			end
		else
			local deck = GridConfig.Grids[(BoardingSim.Place(foe.Node))].Kind == "Deck"
			foe.Dazed = math.max(foe.Dazed, if deck then rule.DeckDaze else rule.CaveDaze)
			hurt(town, foe, if deck then rule.DeckDamage else rule.CaveDamage)
		end
	end
end

-- Between two waves people mend what was broken, towers first.
function HordesTown.Mend(town: Town, dt: number)
	local worst: Building? = nil
	for _, building in town.State.Buildings do
		local config = CityConfig[building.Kind]
		if building.Progress >= 1 and building.Health < 1 and config and not config.Decor then
			-- Towers first, then whatever is nearest to standing again
			local better = worst == nil
				or (config.Defence ~= nil and CityConfig[worst.Kind].Defence == nil)
				or (
					(config.Defence ~= nil) == (CityConfig[worst.Kind].Defence ~= nil)
					and building.Health > worst.Health
				)
			if better then
				worst = building
			end
		end
	end
	if worst then
		worst.Health = math.min(1, worst.Health + RULES.MendShare * HordesTown.SizeOf(town.State) * dt)
	end
end

-- Steps of Hordes.StepSeconds. `ground`: somebody down there is within reach of the towers. Read and empty Events afterwards.
function HordesTown.Step(town: Town, ground: boolean, dt: number): { Bolt }
	town.Clock += dt
	if town.Taken then
		return {}
	end
	survey(town)
	local aboard: { Foe } = {}
	local crowd: Crowd = {}
	local standing: { [number]: boolean } = {}
	for _, foe in town.Foes do
		if foe.Health <= 0 then
			continue
		end
		foe.Ready = math.max(0, foe.Ready - dt)
		if foe.Climbing > 0 then
			foe.Climbing -= dt
			if foe.Climbing > 0 then
				continue
			end
			foe.Climbing = 0
			report(town, { Kind = "Up", Id = foe.Id, Grid = (BoardingSim.Place(foe.Node)) })
		elseif foe.Dazed > 0 then
			foe.Dazed = math.max(0, foe.Dazed - dt)
			foe.Fighting = false
		else
			stepAboard(town, foe, crowd, standing, dt)
		end
		table.insert(aboard, foe)
	end
	stepGuards(town, aboard, dt)
	local bolts = stepTowers(town, ground, dt)
	stepGem(town, aboard, dt)
	for index = #town.Foes, 1, -1 do
		if town.Foes[index].Health <= 0 then
			table.remove(town.Foes, index)
		end
	end
	return bolts
end

-- What clients see ----------------------------------------------------------------------------------------------------

export type Seen = {
	Id: number,
	Kind: string, -- of Hordes.Kinds, or of BoardingConfig.Kinds for a guard
	Guard: boolean,
	Climbing: number, -- share of the climb that is left
	Health: number, -- share
	Node: number,
	To: number?,
	Share: number,
	Fighting: boolean,
	Dazed: boolean,
}

local BYTES = 10
local NAMES = { "Gnawer", "Spitter", "Breaker", "Spears", "Archers", "Climbers", "Militia" }
local FIRST_GUARD = 4

-- Creatures, and guards while there are any creatures.
function HordesTown.Pack(town: Town): buffer
	local list: { { One: any, Climbing: number, Health: number } } = {}
	for _, foe in town.Foes do
		table.insert(list, { One = foe, Climbing = foe.Climbing / RULES.ClimbSeconds, Health = foe.Health / foe.Most })
	end
	if #town.Foes > 0 then
		for _, guard in town.Guards do
			if guard.Resting <= 0 then
				table.insert(list, { One = guard, Climbing = 0, Health = guard.Health / SOLDIERS[guard.Kind].Health })
			end
		end
	end
	local data = buffer.create(#list * BYTES)
	for index, item in list do
		local offset, one = (index - 1) * BYTES, item.One
		local flags = (if one.Fighting then 16 else 0) + (if one.Dazed > 0 then 32 else 0)
		buffer.writeu16(data, offset, one.Id % 65536)
		buffer.writeu8(data, offset + 2, (table.find(NAMES, one.Kind) or 1) + flags)
		buffer.writeu8(data, offset + 3, math.ceil(math.clamp(item.Climbing, 0, 1) * 255))
		buffer.writeu8(data, offset + 4, math.ceil(math.clamp(item.Health, 0, 1) * 255))
		buffer.writeu16(data, offset + 5, one.Node)
		buffer.writeu16(data, offset + 7, one.To or 0)
		buffer.writeu8(data, offset + 9, math.floor(math.clamp(one.Share, 0, 1) * 255))
	end
	return data
end

function HordesTown.Read(data: buffer): { Seen }
	local list: { Seen } = {}
	for offset = 0, buffer.len(data) - BYTES, BYTES do
		local flags = buffer.readu8(data, offset + 2)
		local to = buffer.readu16(data, offset + 7)
		table.insert(list, {
			Id = buffer.readu16(data, offset),
			Kind = NAMES[flags % 16],
			Guard = flags % 16 >= FIRST_GUARD,
			Climbing = buffer.readu8(data, offset + 3) / 255,
			Health = buffer.readu8(data, offset + 4) / 255,
			Node = buffer.readu16(data, offset + 5),
			To = if to > 0 then to else nil,
			Share = buffer.readu8(data, offset + 9) / 255,
			Fighting = bit32.btest(flags, 16),
			Dazed = bit32.btest(flags, 32),
		})
	end
	return list
end

return table.freeze(HordesTown)
