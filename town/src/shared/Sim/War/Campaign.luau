--!strict
-- The war over the seven kingdoms on the war map (WAR.md), pure: armies travel, gather soldiers, besiege kingdoms and meet each
-- other. Where a player is in it, a fight begins ("Meet") and the map waits until Settle is told how it went; the computer's sieges
-- of kingdoms that nobody helps are counted out here.
local Shared = script.Parent.Parent.Parent
local CampaignConfig = require(Shared.Config.CampaignConfig)
local RealmConfig = require(Shared.Config.RealmConfig)
local WarRoute = require(Shared.World.WarRoute)

export type Troops = { [string]: number } -- squads by kind
-- "Go": to a spot. "Realm": to a kingdom, to take it or to stand in it. "Army": after an enemy
export type Goal = { Do: "Go" | "Realm" | "Army", X: number, Z: number, Realm: string?, Army: number? }
export type Realm = {
	Id: string,
	Name: string,
	X: number,
	Z: number,
	Team: number, -- 0: free
	Troops: Troops, -- on its walls
	GuardAt: number, -- when the next of them is there
	Siege: number?, -- the army before its gate,
	SiegeUntil: number, -- and when it falls if nobody helps
}
export type Army = {
	Id: number,
	Team: number,
	Name: string,
	IsPlayer: boolean,
	X: number,
	Z: number,
	Goal: Goal,
	Way: { WarRoute.Point },
	LookAt: number,
	Ordered: boolean?, -- it has been sent somewhere at least once
	Troops: Troops,
	Muster: number, -- 0..1, how far the next squad is
	RestUntil: number, -- nobody fights with it before,
	HeldUntil: number, -- and it stays where it is
	ThinkAt: number,
}
-- "Meet": fight it out now; at Realm's castle when Realm is there. "Besieged" (Realm of Team, by Army), "Fell" (Realm, to Team, from
-- From), "Repelled" (Realm held against Army), "Joined" (squads of Realm, to Army), "Beaten" (Army fled), "Over" (Team won, or nobody)
export type Event = {
	Kind: string,
	Team: number?,
	From: number?,
	Realm: string?,
	Army: number?,
	X: number?,
	Z: number?,
	Attackers: { number }?, -- armies that are there; the first one began it
	Defenders: { number }?,
	Why: string?, -- of "Over": "Held", "Beaten", "Time"
}
export type State = {
	Clock: number,
	Rules: CampaignConfig.Rules,
	Realms: { [string]: Realm },
	Order: { string }, -- their ids, always in the same order
	Armies: { Army },
	Ahead: number?, -- the team that holds enough,
	Since: number, -- from when on
	Over: boolean,
	Winner: number?,
}
export type Odds = "Good" | "Risky" | "Slim"
-- How a fight went. Troops: army → what it has left
export type Outcome = { Winner: number, Troops: { [number]: Troops }, Guards: Troops? }

local LOOK_EVERY = 1.5 -- seconds between two looks for the way after somebody who moves

local Campaign = {}

local function apart(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

function Campaign.Count(troops: Troops): number
	local sum = 0
	for _, many in troops do
		sum += many
	end
	return sum
end
local count = Campaign.Count

function Campaign.New(rules: CampaignConfig.Rules): State
	local realms: { [string]: Realm }, order: { string } = {}, {}
	for id, place in RealmConfig.Realms do
		local team = rules.Owners[id] or 0
		realms[id] = {
			Id = id,
			Name = place.Name,
			X = place.X,
			Z = place.Z,
			Team = team,
			Troops = table.clone(CampaignConfig.Realms[id].Guards),
			GuardAt = CampaignConfig.GarrisonEvery,
			Siege = nil,
			SiegeUntil = 0,
		}
		table.insert(order, id)
	end
	table.sort(order)
	return {
		Clock = 0,
		Rules = rules,
		Realms = realms,
		Order = order,
		Armies = {},
		Ahead = nil,
		Since = 0,
		Over = false,
		Winner = nil,
	}
end

function Campaign.Army(state: State, id: number?): Army?
	for _, army in state.Armies do
		if army.Id == id then
			return army
		end
	end
	return nil
end

function Campaign.Held(state: State, team: number): number
	local many = 0
	for _, realm in state.Realms do
		many += if realm.Team == team then 1 else 0
	end
	return many
end

function Campaign.CountPlayers(state: State, team: number): number
	local many = 0
	for _, army in state.Armies do
		many += if army.Team == team and army.IsPlayer then 1 else 0
	end
	return many
end

-- The kingdom of a team that is nearest to a spot; nil when it holds none
function Campaign.Nearest(state: State, team: number, x: number, z: number): Realm?
	local best: Realm?, least = nil, math.huge
	for _, id in state.Order do
		local realm = state.Realms[id]
		local far = apart(realm.X, realm.Z, x, z)
		if realm.Team == team and far < least then
			best, least = realm, far
		end
	end
	return best
end

function Campaign.Join(state: State, id: number, name: string, team: number, isPlayer: boolean): Army
	local home = RealmConfig.Realms[state.Rules.Homes[team]]
	local start = Campaign.Nearest(state, team, home.X, home.Z)
	local x, z = home.X, home.Z
	if start then
		x, z = start.X, start.Z
	end
	local army: Army = {
		Id = id,
		Team = team,
		Name = name,
		IsPlayer = isPlayer,
		X = x,
		Z = z,
		Goal = { Do = "Go", X = x, Z = z },
		Way = {},
		LookAt = math.huge,
		Troops = table.clone(if isPlayer then CampaignConfig.Troops else state.Rules.Lord.Troops),
		Muster = 0,
		RestUntil = 0,
		HeldUntil = 0,
		ThinkAt = state.Rules.Lord.From,
	}
	table.insert(state.Armies, army)
	return army
end

function Campaign.Leave(state: State, id: number)
	for index, army in state.Armies do
		if army.Id == id then
			table.remove(state.Armies, index)
			break
		end
	end
	for _, realm in state.Realms do
		if realm.Siege == id then
			realm.Siege = nil
		end
	end
end

-- Orders -------------------------------------------------------------------------------------------------------------------

function Campaign.Order(state: State, id: number, goal: Goal): boolean
	local army = Campaign.Army(state, id)
	if army == nil or state.Over then
		return false
	end
	if goal.Do == "Realm" then
		local realm = state.Realms[goal.Realm or ""]
		if realm == nil then
			return false
		end
		goal = { Do = "Realm", X = realm.X, Z = realm.Z, Realm = realm.Id } :: Goal
	elseif goal.Do == "Army" then
		local foe = Campaign.Army(state, goal.Army)
		if foe == nil or foe.Team == army.Team then
			return false
		end
		goal = { Do = "Army", X = foe.X, Z = foe.Z, Army = foe.Id } :: Goal
	end
	army.Goal, army.LookAt, army.Ordered = goal, 0, true
	return true
end

-- Soldiers -----------------------------------------------------------------------------------------------------------------

function Campaign.Most(state: State, army: Army): number
	local base = if army.IsPlayer then CampaignConfig.Most else state.Rules.Lord.Most
	return base + CampaignConfig.MostPerRealm * Campaign.Held(state, army.Team)
end

-- Who comes next: whoever is missing most from the first ones, then the people of the kingdoms the team holds
local function nextKind(state: State, army: Army): string
	local full: Troops = if army.IsPlayer then CampaignConfig.Troops else state.Rules.Lord.Troops
	local best: string?, most = nil, 0
	for kind, many in full do
		local missing = many - (army.Troops[kind] or 0)
		if missing > most or (missing == most and best and kind < best) then
			best, most = kind, missing
		end
	end
	if best then
		return best
	end
	local pick, least = "Spears", math.huge
	for _, id in state.Order do
		local unit = CampaignConfig.Realms[id].Unit
		local has = army.Troops[unit] or 0
		if state.Realms[id].Team == army.Team and has < least then
			pick, least = unit, has
		end
	end
	return pick
end

-- Squads a minute that come to an army where it is now
function Campaign.MusterSpeed(state: State, army: Army): number
	local speed = 1 + CampaignConfig.MusterPerRealm * Campaign.Held(state, army.Team)
	local home = Campaign.Nearest(state, army.Team, army.X, army.Z)
	if home and apart(home.X, home.Z, army.X, army.Z) <= CampaignConfig.Meet then
		speed *= CampaignConfig.MusterHome
	end
	if not army.IsPlayer then
		local lord = state.Rules.Lord
		speed *= math.min(lord.MusterMost, lord.Muster + lord.MusterPerMinute * state.Clock / 60)
	end
	return speed * 60 / CampaignConfig.Muster
end

local function muster(state: State, army: Army, dt: number)
	if count(army.Troops) >= Campaign.Most(state, army) then
		army.Muster = 0
		return
	end
	army.Muster += Campaign.MusterSpeed(state, army) * dt / 60
	if army.Muster >= 1 then
		army.Muster -= 1
		local kind = nextKind(state, army)
		army.Troops[kind] = (army.Troops[kind] or 0) + 1
	end
end

local function guard(state: State, realm: Realm)
	if realm.Siege or realm.Team == 0 or count(realm.Troops) >= CampaignConfig.Garrison then
		realm.GuardAt = state.Clock + CampaignConfig.GarrisonEvery
	elseif state.Clock >= realm.GuardAt then
		realm.GuardAt = state.Clock + CampaignConfig.GarrisonEvery
		local unit = CampaignConfig.Realms[realm.Id].Unit
		local kind = if (realm.Troops[unit] or 0) > (realm.Troops.Archers or 0) then "Archers" else unit
		realm.Troops[kind] = (realm.Troops[kind] or 0) + 1
	end
end

-- The map goes on ----------------------------------------------------------------------------------------------------------

local function travel(state: State, army: Army, dt: number)
	local goal = army.Goal
	if goal.Do == "Army" then
		local foe = Campaign.Army(state, goal.Army)
		if foe == nil then
			army.Goal, army.Way = { Do = "Go", X = army.X, Z = army.Z }, {}
			return
		end
		goal.X, goal.Z = foe.X, foe.Z
	end
	if state.Clock >= army.LookAt then
		army.LookAt = if goal.Do == "Army" then state.Clock + LOOK_EVERY else math.huge
		army.Way = WarRoute.Find(army.X, army.Z, goal.X, goal.Z)
	end
	local far = CampaignConfig.Speed * dt
	while far > 0 and army.Way[1] do
		local point = army.Way[1]
		local left = apart(army.X, army.Z, point[1], point[2])
		if left <= far then
			army.X, army.Z = point[1], point[2]
			far -= left
			table.remove(army.Way, 1)
		else
			army.X += (point[1] - army.X) / left * far
			army.Z += (point[2] - army.Z) / left * far
			far = 0
		end
	end
end

-- Armies of a team that are near enough to fight there, `first` before the others
local function near(state: State, team: number, x: number, z: number, first: number?): ({ number }, boolean)
	local list: { number }, player = {}, false
	for _, army in state.Armies do
		if army.Team == team and (army.Id == first or apart(army.X, army.Z, x, z) <= CampaignConfig.Near) then
			table.insert(list, if army.Id == first then 1 else #list + 1, army.Id)
			player = player or army.IsPlayer
		end
	end
	return list, player
end

local function meet(state: State, attacker: Army, realm: Realm?, x: number, z: number, against: number): Event
	return {
		Kind = "Meet",
		Team = attacker.Team,
		From = against,
		Army = attacker.Id,
		Realm = if realm then realm.Id else nil,
		X = x,
		Z = z,
		Attackers = near(state, attacker.Team, x, z, attacker.Id),
		Defenders = if against == 0 then {} else near(state, against, x, z),
	}
end

-- A team takes a kingdom, and soldiers of its own come along
local function take(state: State, realm: Realm, army: Army, events: { Event })
	local from = realm.Team
	local unit = CampaignConfig.Realms[realm.Id].Unit
	realm.Team, realm.Siege = army.Team, nil
	realm.Troops = { [unit] = 1 }
	realm.GuardAt = state.Clock + CampaignConfig.GarrisonEvery
	table.insert(events, { Kind = "Fell", Team = army.Team, From = from, Realm = realm.Id, Army = army.Id })
	local join = math.min(CampaignConfig.Joins, Campaign.Most(state, army) - count(army.Troops))
	if join > 0 then
		army.Troops[unit] = (army.Troops[unit] or 0) + join
		table.insert(events, { Kind = "Joined", Team = army.Team, Realm = realm.Id, Army = army.Id })
	end
end

local function finish(state: State, team: number?, why: string, events: { Event })
	if not state.Over then
		state.Over, state.Winner = true, team
		table.insert(events, { Kind = "Over", Team = team, Why = why })
	end
end

-- A beaten army flees to the nearest kingdom of its team. Without one the war is lost
local function beat(state: State, army: Army, events: { Event })
	table.insert(events, { Kind = "Beaten", Team = army.Team, Army = army.Id })
	local home = Campaign.Nearest(state, army.Team, army.X, army.Z)
	if home == nil then
		finish(state, 3 - army.Team, "Beaten", events)
		return
	end
	army.X, army.Z = home.X, home.Z
	army.Goal, army.Way, army.LookAt = { Do = "Go", X = home.X, Z = home.Z }, {}, math.huge
	army.RestUntil = state.Clock + CampaignConfig.Beaten
	army.HeldUntil = army.RestUntil
	while count(army.Troops) < CampaignConfig.Left do
		local kind = nextKind(state, army)
		army.Troops[kind] = (army.Troops[kind] or 0) + 1
	end
end

-- So many of them are left, the largest squads first
local function keep(troops: Troops, share: number): Troops
	local kinds: { string }, left: Troops = {}, {}
	for kind in troops do
		table.insert(kinds, kind)
	end
	table.sort(kinds)
	local owed = 0
	for _, kind in kinds do
		owed += troops[kind] * share
		local many = math.min(troops[kind], math.floor(owed + 0.5))
		owed -= many
		if many > 0 then
			left[kind] = many
		end
	end
	return left
end

-- What an army that nobody watches is up against at a kingdom, in squads
function Campaign.Strength(realm: Realm): number
	return count(realm.Troops) * CampaignConfig.Wall
end

local function countOut(state: State, realm: Realm, army: Army, events: { Event })
	local ours, theirs = count(army.Troops) + CampaignConfig.Golem, Campaign.Strength(realm)
	realm.Siege = nil
	army.RestUntil = state.Clock + CampaignConfig.Rest
	if ours > theirs then
		army.Troops = keep(army.Troops, math.sqrt(1 - (theirs / ours) ^ 2))
		take(state, realm, army, events)
	else
		army.Troops = keep(army.Troops, 0.4)
		realm.Troops = keep(realm.Troops, math.sqrt(1 - math.min(1, ours / theirs) ^ 2))
		table.insert(events, { Kind = "Repelled", Team = realm.Team, Realm = realm.Id, Army = army.Id })
		beat(state, army, events)
	end
end

-- An army that has come to the kingdom it was after. A fight, or nil
local function besiege(state: State, army: Army, events: { Event }): Event?
	local realm = state.Realms[army.Goal.Realm or ""]
	if realm == nil or realm.Team == army.Team or apart(army.X, army.Z, realm.X, realm.Z) > CampaignConfig.At then
		return nil
	end
	local _, isHelped = near(state, realm.Team, realm.X, realm.Z)
	local _, isPlayers = near(state, army.Team, realm.X, realm.Z, army.Id)
	if isPlayers or (realm.Team ~= 0 and isHelped) then
		realm.Siege = nil
		return meet(state, army, realm, realm.X, realm.Z, realm.Team)
	end
	if realm.Siege ~= army.Id then
		realm.Siege, realm.SiegeUntil = army.Id, state.Clock + CampaignConfig.SiegeSeconds
		table.insert(events, { Kind = "Besieged", Team = realm.Team, Realm = realm.Id, Army = army.Id })
	elseif state.Clock >= realm.SiegeUntil then
		countOut(state, realm, army, events)
	end
	return nil
end

-- The kingdom of its own team that an army stands in
local function shelter(state: State, army: Army): Realm?
	local home = Campaign.Nearest(state, army.Team, army.X, army.Z)
	return if home and apart(home.X, home.Z, army.X, army.Z) <= CampaignConfig.Meet then home else nil
end

function Campaign.IsHome(state: State, army: Army): boolean
	return shelter(state, army) ~= nil
end

-- How a fight at a kingdom, or against an army in the open, would go if it were now: soldiers count, not who leads them. Friends who
-- are near enough to take part count too. nil where there is nobody to fight
function Campaign.Odds(state: State, army: Army, realm: Realm?, foe: Army?): Odds?
	local odds = CampaignConfig.Odds
	local x, z, team = army.X, army.Z, 0
	local need = 0
	if realm then
		x, z, team = realm.X, realm.Z, realm.Team
		need = count(realm.Troops) * odds.Guard
	elseif foe then
		x, z, team = foe.X, foe.Z, foe.Team
	end
	if team == army.Team or (realm == nil and foe == nil) then
		return nil
	end
	local have = count(army.Troops)
	for _, other in state.Armies do
		if other.Id == army.Id or apart(other.X, other.Z, x, z) > CampaignConfig.Near then
			continue
		elseif other.Team == army.Team then
			have += count(other.Troops)
		elseif other.Team == team then
			need += count(other.Troops) * (if realm then odds.Behind else odds.Open)
		end
	end
	return if have >= need * odds.Good then "Good" elseif have < need * odds.Slim then "Slim" else "Risky"
end

local function collide(state: State): Event?
	for index, one in state.Armies do
		for other = index + 1, #state.Armies do
			local two = state.Armies[other]
			if
				one.Team == two.Team
				or state.Clock < math.max(one.RestUntil, two.RestUntil)
				or apart(one.X, one.Z, two.X, two.Z) > CampaignConfig.Meet
			then
				continue
			end
			-- Whoever is after the other attacks; behind walls it is a siege
			local attacker, defender = one, two
			local isAfter = two.Goal.Do == "Army" and two.Goal.Army == one.Id
			if shelter(state, one) or (isAfter and not shelter(state, two)) then
				attacker, defender = two, one
			end
			local realm = shelter(state, defender)
			if realm then
				local goal = attacker.Goal
				if (goal.Do == "Army" and goal.Army == defender.Id) or goal.Realm == realm.Id then
					return meet(state, attacker, realm, realm.X, realm.Z, defender.Team)
				end
				continue -- it only passes by
			end
			return meet(
				state,
				attacker,
				nil,
				(attacker.X + defender.X) / 2,
				(attacker.Z + defender.Z) / 2,
				defender.Team
			)
		end
	end
	return nil
end

local function judge(state: State, events: { Event })
	local rules = state.Rules
	local ahead: number? = nil
	for team = 1, 2 do
		if rules.Win[team] > 0 and Campaign.Held(state, team) >= rules.Win[team] then
			ahead = team
		end
	end
	if ahead ~= state.Ahead then
		state.Ahead, state.Since = ahead, state.Clock
	end
	if ahead and state.Clock - state.Since >= rules.WinHold then
		finish(state, ahead, "Held", events)
	elseif rules.Seconds and state.Clock >= rules.Seconds then
		local one, two = Campaign.Held(state, 1), Campaign.Held(state, 2)
		finish(state, if one > two then 1 elseif two > one then 2 else nil, "Time", events)
	end
end

-- Not to be called while a fight is on. At most one "Meet" comes back, as the last event
function Campaign.Step(state: State, dt: number): { Event }
	local events: { Event } = {}
	if state.Over or not (dt > 0) then
		return events
	end
	state.Clock += dt
	for _, army in state.Armies do
		if state.Clock >= army.HeldUntil then
			travel(state, army, dt)
		end
		muster(state, army, dt)
	end
	for _, id in state.Order do
		local realm = state.Realms[id]
		local before = Campaign.Army(state, realm.Siege)
		if
			before == nil
			or before.Goal.Realm ~= id
			or apart(before.X, before.Z, realm.X, realm.Z) > CampaignConfig.At
		then
			realm.Siege = nil
		end
		guard(state, realm)
	end
	local fight: Event? = nil
	for _, army in table.clone(state.Armies) do
		if fight == nil and not state.Over and army.Goal.Do == "Realm" and state.Clock >= army.RestUntil then
			fight = besiege(state, army, events)
		end
	end
	fight = fight or (if state.Over then nil else collide(state))
	if fight then
		table.insert(events, fight)
	elseif not state.Over then
		judge(state, events)
	end
	return events
end

-- After a fight: who has won it, and what they have left
function Campaign.Settle(state: State, fight: Event, outcome: Outcome): { Event }
	local events: { Event } = {}
	for id, troops in outcome.Troops do
		local army = Campaign.Army(state, id)
		if army then
			army.Troops = troops
			army.RestUntil = state.Clock + CampaignConfig.Rest
			if army.IsPlayer and army.Goal.Do == "Army" then
				-- That was the one it went after. Where next, the player says
				army.Goal, army.Way = { Do = "Go", X = army.X, Z = army.Z }, {}
			end
		end
	end
	local realm = if fight.Realm then state.Realms[fight.Realm] else nil
	local isWon = outcome.Winner == fight.Team
	if realm then
		if isWon then
			local first = Campaign.Army(state, (fight.Attackers :: { number })[1])
			for _, id in fight.Attackers :: { number } do
				first = first or Campaign.Army(state, id)
			end
			if first then
				take(state, realm, first, events)
			end
		else
			realm.Troops = outcome.Guards or realm.Troops
			realm.GuardAt = state.Clock + CampaignConfig.GarrisonEvery
			table.insert(events, { Kind = "Repelled", Team = realm.Team, Realm = realm.Id, Army = fight.Army })
		end
	end
	for _, id in (if isWon then fight.Defenders else fight.Attackers) :: { number } do
		local army = Campaign.Army(state, id)
		if army and not state.Over then
			beat(state, army, events)
		end
	end
	if not state.Over then
		judge(state, events)
	end
	return events
end

-- The computer's mind --------------------------------------------------------------------------------------------------------

function Campaign.Think(state: State, id: number)
	local army = Campaign.Army(state, id)
	if army == nil or army.IsPlayer or state.Over or state.Clock < math.max(army.ThinkAt, army.HeldUntil) then
		return
	end
	local lord = state.Rules.Lord
	army.ThinkAt = state.Clock + lord.ThinkEvery
	local own = count(army.Troops)
	local goal = army.Goal
	local home = Campaign.Nearest(state, army.Team, army.X, army.Z)
	if own < lord.Least and home then
		if goal.Realm ~= home.Id then
			Campaign.Order(state, id, { Do = "Realm", X = home.X, Z = home.Z, Realm = home.Id })
		end
		return
	end
	local ours = own + CampaignConfig.Golem
	local best: Goal?, most = nil, 0
	local function weigh(new: Goal, worth: number, x: number, z: number)
		-- It stays with what it is after, unless something else is much better
		local same = goal.Do == new.Do and goal.Realm == new.Realm and goal.Army == new.Army
		local score = worth / (apart(army.X, army.Z, x, z) / CampaignConfig.Speed + 12) * (if same then 1.6 else 1)
		if score > most then
			best, most = new, score
		end
	end
	for _, realmId in state.Order do
		local realm = state.Realms[realmId]
		local helpers = 0
		for _, other in state.Armies do
			if
				other.Team ~= army.Team
				and other.Team == realm.Team
				and apart(other.X, other.Z, realm.X, realm.Z) < CampaignConfig.Near
			then
				helpers += count(other.Troops) + CampaignConfig.Golem
			end
		end
		local target: Goal = { Do = "Realm", X = realm.X, Z = realm.Z, Realm = realm.Id }
		if realm.Team == army.Team then
			-- Somebody is on the way to it: home before them
			for _, other in state.Armies do
				if other.Team ~= army.Team and other.Goal.Realm == realm.Id then
					weigh(target, 1.5, realm.X, realm.Z)
				end
			end
		elseif ours >= (Campaign.Strength(realm) + helpers) * lord.Dare then
			weigh(target, if realm.Team == 0 then 1 else 1.3, realm.X, realm.Z)
		end
	end
	for _, other in state.Armies do
		if
			other.Team ~= army.Team
			and state.Clock >= other.RestUntil
			and shelter(state, other) == nil
			and ours >= (count(other.Troops) + CampaignConfig.Golem) * lord.Dare
		then
			weigh({ Do = "Army", X = other.X, Z = other.Z, Army = other.Id }, 1.2, other.X, other.Z)
		end
	end
	local target = best or (if home then { Do = "Realm", X = home.X, Z = home.Z, Realm = home.Id } :: Goal else nil)
	if target and (target.Do ~= goal.Do or target.Realm ~= goal.Realm or target.Army ~= goal.Army) then
		Campaign.Order(state, id, target)
	end
end

return table.freeze(Campaign)
