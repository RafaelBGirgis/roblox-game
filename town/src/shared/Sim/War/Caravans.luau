--!strict
-- The caravan war on the war map (CARAVANS.md), pure: two teams send wagons to the little kingdoms, and golems with their troops
-- travel the roads to rob them or to go along with them. Who catches a convoy starts a raid (CaravansRaid); the map waits for it.
local Shared = script.Parent.Parent.Parent
local CaravansConfig = require(Shared.Config.Modes.Caravans)
local TradeRoute = require(Shared.World.TradeRoute)
local WarRoute = require(Shared.World.WarRoute)

export type Team = {
	Id: number, -- 1 or 2
	Name: string,
	X: number, -- its depot
	Z: number,
	Markets: { string },
	Gold: number,
	Raided: number, -- gold taken from the others, part of Gold
	Lost: number, -- wagons
	ReadyAt: number, -- no convoy sets out before
}
export type Wagon = { Id: number, Gold: number } -- Gold: when it comes home
export type Leg = "Out" | "Market" | "Home"
export type Convoy = {
	Id: number,
	Team: number,
	Realm: string,
	Leg: Leg,
	Studs: number, -- from the market's gate
	Wagons: { Wagon },
	Wait: number, -- seconds left at the market
	SafeUntil: number,
	-- A raid that no player is near to: whose, and when they have a wagon
	Raider: number?,
	RaidUntil: number,
}
-- "Go": to X, Z. "Raid", "Guard": after a convoy
export type Goal = { Do: "Go" | "Raid" | "Guard", X: number, Z: number, Convoy: number? }
-- A golem with its troops
export type Band = {
	Id: number, -- of the war's side: a player's UserId
	Team: number,
	Name: string,
	IsPlayer: boolean,
	X: number,
	Z: number,
	Goal: Goal,
	Way: { WarRoute.Point }, -- what is left of it
	LookAt: number, -- when it looks for its way again
	Troops: { [string]: number }, -- squads inside it
	MusterAt: number, -- the next lost squad is there again
	RestUntil: number,
}
-- "Sent", "Sold" (at the market), "Home" (Gold), "Caught" (Convoy, Band: fight it out now: Attackers, Defenders), "Raided" (Team's
-- wagons, by Band: somebody should come), "Robbed" (nobody came: Gold), "Over" (Team won; nil when nobody did)
export type Event = {
	Kind: string,
	Team: number?,
	Convoy: number?,
	Band: number?,
	Gold: number?,
	Attackers: { number }?, -- bands that are there with their troops
	Defenders: { number }?,
}
export type State = {
	Clock: number,
	Over: boolean,
	Winner: number?,
	Teams: { Team },
	Convoys: { Convoy },
	Bands: { Band },
	NextId: number,
}
-- What a raid came to
export type Outcome = {
	Broken: { number }, -- wagons
	Taken: number, -- gold the raiders got
	Saved: number, -- gold off broken wagons that the owners picked up again
	Troops: { [number]: { [string]: number } }, -- band → squads it has left
}

local LOOK_EVERY = 2 -- seconds between two looks for the way after somebody who moves
local BESIDE = 90 -- so near to its convoy a golem goes along with it

local Caravans = {}

local function apart(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

function Caravans.New(): State
	local teams: { Team } = {}
	for id, depot in CaravansConfig.Depots do
		teams[id] = {
			Id = id,
			Name = CaravansConfig.Teams[id],
			X = depot.X,
			Z = depot.Z,
			Markets = depot.Markets,
			Gold = 0,
			Raided = 0,
			Lost = 0,
			ReadyAt = 0,
		}
	end
	return { Clock = 0, Over = false, Winner = nil, Teams = teams, Convoys = {}, Bands = {}, NextId = 1 }
end

function Caravans.Band(state: State, id: number): Band?
	for _, band in state.Bands do
		if band.Id == id then
			return band
		end
	end
	return nil
end

function Caravans.Convoy(state: State, id: number?): Convoy?
	for _, convoy in state.Convoys do
		if convoy.Id == id then
			return convoy
		end
	end
	return nil
end

function Caravans.CountPlayers(state: State, team: number): number
	local count = 0
	for _, band in state.Bands do
		count += if band.Team == team and band.IsPlayer then 1 else 0
	end
	return count
end

local function fullTroops(isPlayer: boolean): { [string]: number }
	return if isPlayer then CaravansConfig.Troops else CaravansConfig.Computer.Troops
end

function Caravans.Join(state: State, id: number, name: string, team: number, isPlayer: boolean): Band
	local depot = state.Teams[team]
	local band: Band = {
		Id = id,
		Team = team,
		Name = name,
		IsPlayer = isPlayer,
		X = depot.X,
		Z = depot.Z,
		Goal = { Do = "Go", X = depot.X, Z = depot.Z },
		Way = {},
		LookAt = 0,
		Troops = table.clone(fullTroops(isPlayer)),
		MusterAt = 0,
		RestUntil = 0,
	}
	table.insert(state.Bands, band)
	return band
end

-- A golem goes home; the wagons are its team's and stay.
function Caravans.Leave(state: State, id: number)
	for index, band in state.Bands do
		if band.Id == id then
			table.remove(state.Bands, index)
			break
		end
	end
	for _, convoy in state.Convoys do
		if convoy.Raider == id then
			convoy.Raider = nil
		end
	end
end

-- Roads and wagons ---------------------------------------------------------------------------------------------------------

-- The same few are asked for all the time
local routes: { [string]: TradeRoute.Route } = {}
local function routeOf(team: Team, realm: string): TradeRoute.Route
	local key = `{realm} {team.Id}`
	local route = routes[key]
	if route == nil then
		route = TradeRoute.Find(realm, team.X, team.Z)
		routes[key] = route
	end
	return route
end

-- Gold on one wagon that comes home from there
function Caravans.Worth(team: Team, realm: string): number
	local length = routeOf(team, realm).Length
	return math.floor(length * (CaravansConfig.PerStud + length * CaravansConfig.PerStudFar) + 0.5)
end

-- Seconds until a convoy to this market would be home, if nobody stops it
function Caravans.Seconds(team: Team, realm: string): number
	return routeOf(team, realm).Length / CaravansConfig.Pace * 2 + CaravansConfig.MarketSeconds
end

-- What a wagon carries now
function Caravans.Load(convoy: Convoy, wagon: Wagon): number
	return if convoy.Leg == "Out" then math.floor(wagon.Gold * CaravansConfig.OutShare + 0.5) else wagon.Gold
end

function Caravans.LoadOf(convoy: Convoy): number
	local gold = 0
	for _, wagon in convoy.Wagons do
		gold += Caravans.Load(convoy, wagon)
	end
	return gold
end

function Caravans.PlaceOf(state: State, convoy: Convoy): (number, number)
	local x, z = TradeRoute.At(routeOf(state.Teams[convoy.Team], convoy.Realm), convoy.Studs)
	return x, z
end

-- Why this team can send no convoy now; nil when it can
function Caravans.Refusal(state: State, team: number): string?
	local count = 0
	for _, convoy in state.Convoys do
		count += if convoy.Team == team then 1 else 0
	end
	if state.Over then
		return "The caravan war is over."
	elseif count >= CaravansConfig.Convoys then
		return "Both convoys are on the road."
	elseif state.Clock < state.Teams[team].ReadyAt then
		return "The next wagons are still loading."
	end
	return nil
end

function Caravans.Send(state: State, team: number, realm: string): (Convoy?, string?)
	local refusal = Caravans.Refusal(state, team)
	if refusal then
		return nil, refusal
	end
	local own = state.Teams[team]
	if table.find(own.Markets, realm) == nil then
		return nil, "Your wagons can't go there."
	end
	local worth = Caravans.Worth(own, realm)
	local wagons: { Wagon } = {}
	for index = 1, CaravansConfig.Wagons do
		wagons[index] = { Id = state.NextId + index, Gold = worth }
	end
	local convoy: Convoy = {
		Id = state.NextId,
		Team = team,
		Realm = realm,
		Leg = "Out",
		Studs = routeOf(own, realm).Length,
		Wagons = wagons,
		Wait = 0,
		SafeUntil = 0,
		Raider = nil,
		RaidUntil = 0,
	}
	state.NextId += CaravansConfig.Wagons + 1
	own.ReadyAt = state.Clock + CaravansConfig.LoadSeconds
	table.insert(state.Convoys, convoy)
	return convoy, nil
end

-- Orders to a golem --------------------------------------------------------------------------------------------------------

-- A tap: on a convoy of the others (rob it), one of its own (go along), or a spot of the land
function Caravans.Order(state: State, id: number, convoyId: number?, x: number, z: number): (boolean, string?)
	local band = Caravans.Band(state, id)
	if band == nil or state.Over then
		return false, nil
	end
	local convoy = Caravans.Convoy(state, convoyId)
	band.LookAt = 0
	if convoy then
		band.Goal = { Do = if convoy.Team == band.Team then "Guard" else "Raid", X = x, Z = z, Convoy = convoy.Id }
	else
		band.Goal = { Do = "Go", X = x, Z = z }
	end
	return true, nil
end

-- Where somebody at x, z who goes so fast gets in the way of a convoy soonest, and in how many seconds. When nobody can catch it,
-- the place where it will be after LookAhead.
function Caravans.CutOff(state: State, convoy: Convoy, x: number, z: number, speed: number): (number, number, number)
	local route = routeOf(state.Teams[convoy.Team], convoy.Realm)
	local studs, leg, wait = convoy.Studs, convoy.Leg, convoy.Wait
	local px, pz = TradeRoute.At(route, studs)
	local most = CaravansConfig.Computer.LookAhead
	for seconds = 0, most do
		if leg ~= "Market" and apart(x, z, px, pz) <= speed * seconds + CaravansConfig.Catch / 2 then
			return px, pz, seconds
		end
		if leg == "Out" then
			studs -= CaravansConfig.Pace
			if studs <= 0 then
				studs, leg, wait = 0, "Market", CaravansConfig.MarketSeconds
			end
		elseif leg == "Market" then
			wait -= 1
			if wait <= 0 then
				leg = "Home"
			end
		else
			studs = math.min(route.Length, studs + CaravansConfig.Pace)
		end
		px, pz = TradeRoute.At(route, studs)
	end
	return px, pz, most
end

-- The map goes on ----------------------------------------------------------------------------------------------------------

local function travel(state: State, band: Band, dt: number)
	local goal = band.Goal
	local convoy = Caravans.Convoy(state, goal.Convoy)
	if goal.Do ~= "Go" and convoy == nil then
		-- Its convoy is home or gone: it stays where it is
		band.Goal = { Do = "Go", X = band.X, Z = band.Z }
		band.Way = {}
		return
	end
	local far = CaravansConfig.Speed * dt
	if convoy then
		local x, z = Caravans.PlaceOf(state, convoy)
		if apart(band.X, band.Z, x, z) <= (if goal.Do == "Guard" then BESIDE else CaravansConfig.Catch * 1.5) then
			-- Straight to it
			local left = apart(band.X, band.Z, x, z)
			local share = if left <= far then 1 else far / left
			band.X += (x - band.X) * share
			band.Z += (z - band.Z) * share
			band.Way = {}
			return
		end
		if state.Clock >= band.LookAt then
			band.LookAt = state.Clock + LOOK_EVERY
			-- Roads are longer than a bird's way
			goal.X, goal.Z = Caravans.CutOff(state, convoy, band.X, band.Z, CaravansConfig.Speed * 0.8)
			band.Way = WarRoute.Find(band.X, band.Z, goal.X, goal.Z)
		end
	elseif state.Clock >= band.LookAt then
		band.LookAt = math.huge
		band.Way = WarRoute.Find(band.X, band.Z, goal.X, goal.Z)
	end
	while far > 0 and band.Way[1] do
		local point = band.Way[1]
		local left = apart(band.X, band.Z, point[1], point[2])
		if left <= far then
			band.X, band.Z = point[1], point[2]
			far -= left
			table.remove(band.Way, 1)
		else
			band.X += (point[1] - band.X) / left * far
			band.Z += (point[2] - band.Z) / left * far
			far = 0
		end
	end
end

local function countTroops(troops: { [string]: number }): number
	local count = 0
	for _, many in troops do
		count += many
	end
	return count
end
Caravans.CountTroops = countTroops

local function muster(state: State, band: Band)
	local full = fullTroops(band.IsPlayer)
	if countTroops(band.Troops) >= countTroops(full) then
		band.MusterAt = state.Clock + CaravansConfig.Muster
	elseif state.Clock >= band.MusterAt then
		band.MusterAt = state.Clock + CaravansConfig.Muster
		-- The kind that is missing most; by name where two are level, or it would differ from run to run
		local best: string?, least = nil, 0
		for kind, many in full do
			local missing = many - (band.Troops[kind] or 0)
			if missing > least or (missing == least and best and kind < best) then
				best, least = kind, missing
			end
		end
		if best then
			band.Troops[best] = (band.Troops[best] or 0) + 1
		end
	end
end

-- Bands of a team that are near enough to fight as well
local function near(state: State, team: number, x: number, z: number): ({ number }, boolean)
	local list: { number }, player = {}, false
	for _, band in state.Bands do
		if band.Team == team and apart(band.X, band.Z, x, z) <= CaravansConfig.Near then
			table.insert(list, band.Id)
			player = player or band.IsPlayer
		end
	end
	return list, player
end

local function rob(state: State, convoy: Convoy, raider: Band): number
	local wagon = table.remove(convoy.Wagons) :: Wagon
	local gold = Caravans.Load(convoy, wagon)
	local team, own = state.Teams[raider.Team], state.Teams[convoy.Team]
	team.Gold += gold
	team.Raided += gold
	own.Lost += 1
	return gold
end

local function release(state: State, convoy: Convoy)
	convoy.Raider = nil
	convoy.SafeUntil = state.Clock + CaravansConfig.Safe
	if #convoy.Wagons == 0 then
		table.remove(state.Convoys, table.find(state.Convoys, convoy))
	end
end

-- Whether a convoy is stopped. A fight begins with "Caught", and nothing else happens in that step.
local function catch(state: State, convoy: Convoy, events: { Event }): boolean
	if convoy.Leg == "Market" or state.Clock < convoy.SafeUntil then
		return false
	end
	local x, z = Caravans.PlaceOf(state, convoy)
	local raider: Band? = nil
	for _, band in state.Bands do
		if
			band.Team ~= convoy.Team
			and band.Goal.Do == "Raid"
			and band.Goal.Convoy == convoy.Id
			and state.Clock >= band.RestUntil
			and apart(band.X, band.Z, x, z) <= CaravansConfig.Catch
		then
			raider = band
			break
		end
	end
	if raider == nil then
		convoy.Raider = nil
		return false
	end
	local attackers, isAttacked = near(state, raider.Team, x, z)
	local defenders, isDefended = near(state, convoy.Team, x, z)
	if isAttacked or isDefended then
		convoy.Raider = nil
		table.insert(events, {
			Kind = "Caught",
			Team = convoy.Team,
			Convoy = convoy.Id,
			Band = raider.Id,
			Attackers = attackers,
			Defenders = defenders,
		})
	elseif convoy.Raider ~= raider.Id then
		convoy.Raider, convoy.RaidUntil = raider.Id, state.Clock + CaravansConfig.RaidSeconds
		table.insert(events, { Kind = "Raided", Team = convoy.Team, Convoy = convoy.Id, Band = raider.Id })
	elseif state.Clock >= convoy.RaidUntil then
		local gold = rob(state, convoy, raider)
		raider.RestUntil = state.Clock + CaravansConfig.Rest
		table.insert(events, { Kind = "Robbed", Team = convoy.Team, Convoy = convoy.Id, Band = raider.Id, Gold = gold })
		release(state, convoy)
	end
	return true
end

local function roll(state: State, convoy: Convoy, dt: number, events: { Event })
	local team = state.Teams[convoy.Team]
	local pace = CaravansConfig.Pace
	local x, z = Caravans.PlaceOf(state, convoy)
	for _, band in state.Bands do
		if band.Team == convoy.Team and apart(band.X, band.Z, x, z) <= BESIDE then
			pace = CaravansConfig.Pace * CaravansConfig.Hurry
		end
	end
	if convoy.Leg == "Out" then
		convoy.Studs -= pace * dt
		if convoy.Studs <= 0 then
			convoy.Studs, convoy.Leg, convoy.Wait = 0, "Market", CaravansConfig.MarketSeconds
			table.insert(events, { Kind = "Sold", Team = team.Id, Convoy = convoy.Id })
		end
	elseif convoy.Leg == "Market" then
		convoy.Wait -= dt
		if convoy.Wait <= 0 then
			convoy.Wait, convoy.Leg = 0, "Home"
		end
	else
		convoy.Studs += pace * dt
		if convoy.Studs >= routeOf(team, convoy.Realm).Length then
			local gold = Caravans.LoadOf(convoy)
			team.Gold += gold
			table.remove(state.Convoys, table.find(state.Convoys, convoy))
			table.insert(events, { Kind = "Home", Team = team.Id, Convoy = convoy.Id, Gold = gold })
		end
	end
end

-- Who has the most gold; nil when two are level
function Caravans.Leader(state: State): Team?
	local one, two = state.Teams[1], state.Teams[2]
	return if one.Gold > two.Gold then one elseif two.Gold > one.Gold then two else nil
end

local function finish(state: State, events: { Event })
	local leader = Caravans.Leader(state)
	if not state.Over and (state.Clock >= CaravansConfig.Length or (leader and leader.Gold >= CaravansConfig.Goal)) then
		state.Over = true
		state.Winner = if leader then leader.Id else nil
		table.insert(events, { Kind = "Over", Team = state.Winner, Gold = if leader then leader.Gold else 0 })
	end
end

-- Not to be called while a raid is fought. At most one "Caught" comes back, as the last event.
function Caravans.Step(state: State, dt: number): { Event }
	local events: { Event } = {}
	if state.Over or not (dt > 0) then
		return events
	end
	state.Clock += dt
	for _, band in state.Bands do
		if state.Clock >= band.RestUntil then
			travel(state, band, dt)
		end
		muster(state, band)
	end
	for _, convoy in table.clone(state.Convoys) do
		if not catch(state, convoy, events) then
			roll(state, convoy, dt, events)
		elseif events[#events] and events[#events].Kind == "Caught" then
			return events
		end
	end
	finish(state, events)
	return events
end

-- After a raid: what it came to. The wagons that are left roll on.
function Caravans.Settle(state: State, convoyId: number, raiderTeam: number, outcome: Outcome): { Event }
	local events: { Event } = {}
	local convoy = Caravans.Convoy(state, convoyId)
	if convoy == nil then
		return events
	end
	for index = #convoy.Wagons, 1, -1 do
		if table.find(outcome.Broken, convoy.Wagons[index].Id) then
			table.remove(convoy.Wagons, index)
			state.Teams[convoy.Team].Lost += 1
		end
	end
	state.Teams[raiderTeam].Gold += outcome.Taken
	state.Teams[raiderTeam].Raided += outcome.Taken
	state.Teams[convoy.Team].Gold += outcome.Saved
	for id, troops in outcome.Troops do
		local band = Caravans.Band(state, id)
		if band then
			band.Troops = troops
			band.MusterAt = state.Clock + CaravansConfig.Muster
		end
	end
	for _, band in state.Bands do
		if band.Goal.Convoy == convoyId and band.Team == raiderTeam then
			band.RestUntil = state.Clock + CaravansConfig.Rest
			band.Goal = { Do = "Go", X = band.X, Z = band.Z }
			band.Way = {}
		end
	end
	release(state, convoy)
	finish(state, events)
	return events
end

-- The computer's captain: sends convoys for its team, and leads its golem.
function Caravans.Think(state: State, id: number): Convoy?
	local band = Caravans.Band(state, id)
	if band == nil or state.Over then
		return nil
	end
	local team = state.Teams[band.Team]
	local sent: Convoy? = nil
	if Caravans.Refusal(state, team.Id) == nil then
		sent = Caravans.Send(state, team.Id, team.Markets[state.NextId % #team.Markets + 1])
	end
	if state.Clock < band.RestUntil then
		return sent
	end
	local best: Convoy?, most = nil, 0
	local rich: Convoy?, load = nil, 0
	for _, convoy in state.Convoys do
		if convoy.Team == team.Id then
			if Caravans.LoadOf(convoy) > load then
				rich, load = convoy, Caravans.LoadOf(convoy)
			end
		elseif state.Clock + 4 >= convoy.SafeUntil then
			local _, _, seconds = Caravans.CutOff(state, convoy, band.X, band.Z, CaravansConfig.Speed * 0.8)
			-- It stays with the one it is after, unless another is much better
			local worth = Caravans.LoadOf(convoy) / (seconds + 8) * (if band.Goal.Convoy == convoy.Id then 1.5 else 1)
			if seconds < CaravansConfig.Computer.LookAhead and worth > most then
				best, most = convoy, worth
			end
		end
	end
	local target: Convoy? = nil
	if
		countTroops(band.Troops) >= CaravansConfig.Computer.Least
		and state.Clock >= CaravansConfig.Computer.RaidFrom
	then
		target = best or rich
	else
		target = rich
	end
	if target then
		if band.Goal.Convoy ~= target.Id then
			Caravans.Order(state, id, target.Id, band.X, band.Z)
		end
	elseif apart(band.X, band.Z, team.X, team.Z) > 60 and band.Goal.X ~= team.X then
		Caravans.Order(state, id, nil, team.X, team.Z)
	end
	return sent
end

return table.freeze(Caravans)
