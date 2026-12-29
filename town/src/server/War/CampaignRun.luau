--!strict
-- A war over the seven kingdoms on the server (WAR.md), for War of the Seven Kingdoms and Rival warlord: shows the rules of
-- Sim/War/Campaign on the war map, opens a battlefield when two armies meet or a castle is stormed, and writes back who is left.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Battle = require(Shared.Sim.War.Battle)
local Campaign = require(Shared.Sim.War.Campaign)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Captain = require(Shared.Sim.War.Captain)
local FieldConfig = require(Shared.Config.FieldConfig)
local LordGolem = require(script.Parent.LordGolem)
local ModeService = require(script.Parent.Parent.Services.ModeService)
local WarSim = require(Shared.Sim.WarSim)

type Run = ModeService.Run
export type Coins = { Won: number, Lost: number, PerKingdom: number }

local COLORS = CampaignConfig.Colors
local LORDS = { -1, -2 } -- his army's id, for each team; players' are their UserIds
local ATTACK, DEFEND = 1, 2 -- teams on a battlefield: whoever attacks comes from the west

type Fight = {
	Event: Campaign.Event,
	Sides: { [number]: number }, -- army that brought its soldiers → its side
	Lords: { any },
	Guards: number?, -- the side on the walls,
	Captain: Captain.Captain?, -- and who leads it
	Winner: number?, -- known, and everybody looks at it until
	EndAt: number,
}

local CampaignRun = {}

-- The functions of a mode. `teamFor`: which team a new player joins. `isLordly`: a team that has no player is the warlord's
function CampaignRun.New(
	rules: CampaignConfig.Rules,
	pay: Coins,
	teamFor: (state: Campaign.State) -> number,
	isLordly: (state: Campaign.State, team: number) -> boolean
): any
	local mode = {}
	local state: Campaign.State? = nil
	local fight: Fight? = nil
	local starting = false
	local warned: { [number]: Campaign.Goal } = {} -- by army: the order that it was warned about

	local function tellTeam(run: Run, now: Campaign.State, team: number?, text: string, tone: ModeService.Tone)
		for player in run.Players do
			local army = Campaign.Army(now, player.UserId)
			if army and army.Team == team then
				run.Say(text, tone, player)
			end
		end
	end

	local function show(run: Run, now: Campaign.State)
		local tokens: { [string]: ModeService.Token } = {}
		for id, realm in now.Realms do
			tokens[`Realm{id}`] = {
				X = realm.X,
				Z = realm.Z,
				Icon = "Castle",
				Color = if realm.Team == 0 then "Grey" else COLORS[realm.Team],
				Name = `{realm.Name} {Campaign.Count(realm.Troops)}`,
				Men = Campaign.Count(realm.Troops),
				Realm = true,
				Share = if realm.Siege
					then math.clamp(1 - (realm.SiegeUntil - now.Clock) / CampaignConfig.SiegeSeconds, 0, 1)
					else nil,
			}
		end
		for _, army in now.Armies do
			local isGoing = army.Way[1] ~= nil or now.Clock >= army.LookAt
			local beside: string? = nil
			for id, realm in now.Realms do
				if math.abs(realm.X - army.X) + math.abs(realm.Z - army.Z) < CampaignConfig.At and not isGoing then
					beside = `Realm{id}`
				end
			end
			tokens[`Army{army.Id}`] = {
				X = army.X,
				Z = army.Z,
				Beside = beside,
				Icon = "Golem",
				Color = COLORS[army.Team],
				Name = army.Name,
				Men = Campaign.Count(army.Troops),
				ToX = if isGoing then army.Goal.X else nil,
				ToZ = if isGoing then army.Goal.Z else nil,
			}
		end
		run.Board = { Tokens = tokens }
	end

	-- What a player's fights would be like now, by the sign on the map. An army in a castle is part of that castle's
	local function oddsOf(now: Campaign.State, army: Campaign.Army): { [string]: Campaign.Odds }
		local list: { [string]: Campaign.Odds } = {}
		for id, realm in now.Realms do
			local odds: Campaign.Odds? = Campaign.Odds(now, army, realm, nil)
			if odds then
				list[`Realm{id}`] = odds
			end
		end
		for _, foe in now.Armies do
			local odds: Campaign.Odds? = if Campaign.IsHome(now, foe) then nil else Campaign.Odds(now, army, nil, foe)
			if odds then
				list[`Army{foe.Id}`] = odds
			end
		end
		return list
	end

	-- Where this army is going is too strong for it: says so once for each order, also when it only becomes so on the way
	local function warn(run: Run, now: Campaign.State, army: Campaign.Army, player: Player)
		local goal = army.Goal
		if warned[army.Id] == goal or goal.Do == "Go" then
			return
		end
		local foe = if goal.Do == "Army" then Campaign.Army(now, goal.Army) else nil
		local realm = if goal.Realm then now.Realms[goal.Realm] else nil
		if foe and Campaign.IsHome(now, foe) then
			realm = Campaign.Nearest(now, foe.Team, foe.X, foe.Z)
		end
		if Campaign.Odds(now, army, realm, if realm then nil else foe) ~= "Slim" then
			return
		end
		warned[army.Id] = goal
		local many = Campaign.Count(army.Troops)
		local squads = if many == 1 then "1 squad" else `{many} squads`
		local name = if foe then foe.Name elseif realm then realm.Name else ""
		run.Say(`{name} is too strong for {squads}. Gather more in a kingdom of yours first.`, "Bad", player)
	end

	-- What clients need besides the map and the war
	local function inform(run: Run, now: Campaign.State)
		local armies: { [string]: any } = {}
		for _, army in now.Armies do
			local speed = Campaign.MusterSpeed(now, army)
			armies[tostring(army.Id)] = {
				Team = army.Team,
				Name = army.Name,
				Troops = table.clone(army.Troops),
				Most = Campaign.Most(now, army),
				Next = math.ceil((1 - army.Muster) * 60 / speed),
				Held = math.max(0, math.ceil(army.HeldUntil - now.Clock)),
				Do = army.Goal.Do,
				New = not army.Ordered,
				Home = Campaign.IsHome(now, army),
				Odds = if army.IsPlayer and fight == nil then oddsOf(now, army) else nil,
				Realm = army.Goal.Realm,
			}
		end
		run.Info.Armies = armies
		run.Info.Held = { Campaign.Held(now, 1), Campaign.Held(now, 2) }
		run.Info.Ahead = now.Ahead or 0
		run.Info.WinIn = if now.Ahead then math.ceil(rules.WinHold - (now.Clock - now.Since)) else 0
		run.Info.Left = if rules.Seconds then math.max(0, math.ceil(rules.Seconds - now.Clock)) else nil
		local on = fight
		if on == nil or run.Field == nil then
			run.Info.Fight = nil
			return
		end
		local men = { 0, 0 }
		for id, side in run.War.Sides do
			for _, many in WarSim.MenOf(run.War, id) do
				if men[side.Team] then
					men[side.Team] += many
				end
			end
		end
		run.Info.Fight = {
			Attacker = on.Event.Team,
			Realm = on.Event.Realm,
			Men = men,
			Won = on.Winner,
			Left = math.max(0, math.ceil(CampaignConfig.Fight - run.War.Clock)),
		}
	end

	local function finish(run: Run, now: Campaign.State, winner: number?, why: string?)
		local won: { [Player]: boolean }, coins: { [Player]: number } = {}, {}
		local titles: { [Player]: string } = {}
		local held = { Campaign.Held(now, 1), Campaign.Held(now, 2) }
		for player in run.Players do
			local army = Campaign.Army(now, player.UserId)
			local team = if army then army.Team else 1
			won[player] = team == winner
			titles[player] = if winner == nil then "A draw" elseif team == winner then "Victory!" else "Defeat"
			coins[player] = (if team == winner then pay.Won else pay.Lost) + held[team] * pay.PerKingdom
		end
		local names: { string } = {}
		local other: string = "The enemy"
		for _, army in now.Armies do
			if army.Team == winner then
				table.insert(names, army.Name)
			else
				other = army.Name
			end
		end
		local who = table.concat(names, " and ")
		run.Finish({
			Won = won,
			Title = "The war is over",
			Titles = titles,
			Text = if winner == nil
				then `Time is up, and both sides hold {held[1]}.`
				elseif why == "Beaten" then `{other} has nowhere left to go. The kingdoms are {who}'s.`
				elseif
					why == "Time"
				then `Time is up. {who} held {held[winner]} kingdoms, the others {held[3 - winner]}.`
				else `{who} held {held[winner]} kingdoms.`,
			Coins = coins,
		})
	end

	-- The warlord takes a team that nobody plays, and makes room for whoever does
	local function fill(now: Campaign.State)
		for team, id in LORDS do
			local army = Campaign.Army(now, id)
			local isNeeded = Campaign.CountPlayers(now, team) == 0 and isLordly(now, team)
			if isNeeded and army == nil then
				Campaign.Join(now, id, rules.Lord.Name, team, false)
			elseif army and not isNeeded then
				Campaign.Leave(now, id)
			end
		end
	end

	-- Battles ----------------------------------------------------------------------------------------------------------------

	local function sideTeam(event: Campaign.Event, team: number): number
		return if team == event.Team then ATTACK else DEFEND
	end

	-- The kinds that march out first: one of each, then once more round
	local function firstOut(troops: Campaign.Troops): { string }
		local kinds: { string }, list: { string } = {}, {}
		for kind in troops do
			table.insert(kinds, kind)
		end
		table.sort(kinds, function(a: string, b: string): boolean
			return if troops[a] == troops[b] then a < b else troops[a] > troops[b]
		end)
		for round = 1, CampaignConfig.First do
			for _, kind in kinds do
				if troops[kind] >= round and #list < CampaignConfig.First then
					table.insert(list, kind)
				end
			end
		end
		return list
	end

	local function addPlayer(run: Run, on: Fight, army: Campaign.Army, player: Player, isNear: boolean)
		local troops: Campaign.Troops = if isNear then army.Troops else {}
		run.AddPlayer(
			player,
			sideTeam(on.Event, army.Team),
			firstOut(troops),
			{ Color = COLORS[army.Team], Troops = troops }
		)
		if isNear then
			on.Sides[army.Id] = player.UserId
		else
			run.Say("You were too far away to bring soldiers. Your golem fights alone.", "Info", player)
		end
	end

	local function man(run: Run, on: Fight, realm: Campaign.Realm)
		local field = assert(run.Field, "a fight has its field")
		local castle = assert(field.Castle, "a siege has its castle")
		local side = WarSim.WildId(run.War)
		local color = if realm.Team == 0 then "Grey" else COLORS[realm.Team]
		WarSim.AddSide(run.War, side, { Name = `The guards of {realm.Name}`, Team = DEFEND, Color = color })
		on.Guards = side
		local seat = 0
		for kind, many in realm.Troops do
			for _ = 1, many do
				WarSim.AddSquad(run.War, side, kind, castle.GateX + 60, castle.GateZ + (seat % 3 - 1) * 34)
				seat += 1
			end
		end
		local gate = Battle.ShutGate(run.War, side)
		if gate then
			on.Captain = Captain.New(run.War, side, gate.Id, CampaignConfig.Guard)
		end
	end

	local function begin(run: Run, now: Campaign.State, event: Campaign.Event)
		starting = false
		run.Rise = false -- a golem that falls has fallen, until the next fight
		run.Info.Over = nil
		local on: Fight =
			{ Event = event, Sides = {}, Lords = {}, Guards = nil, Captain = nil, Winner = nil, EndAt = 0 }
		fight = on
		if event.Realm then
			man(run, on, now.Realms[event.Realm])
		end
		local isNear: { [number]: boolean } = {}
		local there: { { number } } = { event.Attackers or {}, event.Defenders or {} }
		for _, list in there do
			for _, id in list do
				isNear[id] = true
			end
		end
		for player in run.Players do
			local army = Campaign.Army(now, player.UserId)
			if army then
				addPlayer(run, on, army, player, isNear[army.Id] == true)
			end
		end
		for _, army in now.Armies do
			if not army.IsPlayer and isNear[army.Id] then
				local lord = rules.Lord
				local foes = Campaign.CountPlayers(now, 3 - army.Team)
				local health = (lord.Health + lord.HealthPerRealm * Campaign.Held(now, army.Team))
					* (1 + lord.HealthPerPlayer * math.max(0, foes - 1))
				local golem = LordGolem.New(run, sideTeam(event, army.Team), nil, {
					Name = army.Name,
					Stone = lord.Stone,
					Buildings = lord.Buildings,
					Health = health,
					Captain = lord.Captain,
					Troops = army.Troops,
				})
				run.War.Sides[golem.Side].Color = COLORS[army.Team]
				table.insert(on.Lords, golem)
				on.Sides[army.Id] = golem.Side
			end
		end
		inform(run, now)
	end

	-- Whole squads out of men
	local function squadsOf(run: Run, side: number): Campaign.Troops
		local troops: Campaign.Troops = {}
		for kind, men in WarSim.MenOf(run.War, side) do
			local many = math.floor(men / run.War.Kinds[kind].Men + 0.5)
			if many > 0 then
				troops[kind] = many
			end
		end
		return troops
	end

	local function tellMap(run: Run, now: Campaign.State, events: { Campaign.Event })
		for _, event in events do
			local realm = if event.Realm then now.Realms[event.Realm].Name else ""
			local army = Campaign.Army(now, event.Army)
			local team = event.Team
			if event.Kind == "Besieged" and army then
				tellTeam(run, now, team, `{army.Name} is before {realm}! Tap it to help.`, "Bad")
			elseif event.Kind == "Fell" and team then
				tellTeam(run, now, team, `{realm} is yours!`, "Good")
				tellTeam(run, now, 3 - team, `{realm} has fallen to the enemy.`, "Bad")
			elseif event.Kind == "Joined" and event.Realm then
				local unit = CampaignConfig.Realms[event.Realm].Unit
				tellTeam(run, now, team, `{run.War.Kinds[unit].Name} of {realm} join you.`, "Good")
			elseif event.Kind == "Repelled" and team then
				tellTeam(run, now, team, `{realm} has held.`, "Good")
				tellTeam(run, now, 3 - team, `{realm} has held against you.`, "Bad")
			elseif event.Kind == "Beaten" and army and team and not now.Over then
				local home = Campaign.Nearest(now, team, army.X, army.Z)
				local where = if home then home.Name else "the hills"
				tellTeam(run, now, team, `Beaten. {army.Name} gathers new soldiers in {where}.`, "Bad")
				tellTeam(run, now, 3 - team, `{army.Name} is beaten and flees to {where}.`, "Good")
			elseif event.Kind == "Over" then
				finish(run, now, team, event.Why)
			end
		end
	end

	-- Back to the map, with who is left
	local function settle(run: Run, now: Campaign.State, on: Fight)
		local outcome: Campaign.Outcome = {
			Winner = if on.Winner == ATTACK then on.Event.Team :: number else on.Event.From :: number,
			Troops = {},
			Guards = if on.Guards then squadsOf(run, on.Guards) else nil,
		}
		for id, side in on.Sides do
			if run.War.Sides[side] then
				outcome.Troops[id] = squadsOf(run, side)
			end
		end
		for _, lord in on.Lords do
			lord.Destroy()
		end
		fight = nil
		run.Info.Over = nil
		run.EndBattle()
		run.Rise = true
		tellMap(run, now, Campaign.Settle(now, on.Event, outcome))
		show(run, now)
		inform(run, now)
	end

	local function fightOn(run: Run, dt: number)
		local now, on = state, fight
		if now == nil or on == nil then
			return
		end
		for _, lord in on.Lords do
			lord.Step(dt)
		end
		if on.Captain then
			Captain.Step(run.War, on.Captain, {}) -- walls throw nothing: what it wants to strike is nobody's
		end
		if on.Winner then
			if run.Clock >= on.EndAt then
				settle(run, now, on)
				return
			end
		else
			local winner = Battle.Winner(run.War)
			if winner or run.War.Clock >= CampaignConfig.Fight then
				on.Winner = if winner == ATTACK then ATTACK else DEFEND
				on.EndAt = run.Clock + FieldConfig.Aftermath
				run.Info.Over = "The battle is over"
			end
		end
		inform(run, now)
	end

	local function open(run: Run, now: Campaign.State, event: Campaign.Event)
		starting = true
		local realm = if event.Realm then now.Realms[event.Realm] else nil
		run.Battle({
			Field = if realm
				then { Land = realm.Id, Castle = realm.Id, Name = `The battle for {realm.Name}` }
				else { Land = { X = event.X :: number, Z = event.Z :: number }, Name = "Two armies meet" },
			Start = function(on: Run)
				begin(on, now, event)
			end,
			Step = fightOn,
		})
	end

	-- The mode ---------------------------------------------------------------------------------------------------------------

	function mode.Start(run: Run)
		local now = Campaign.New(rules)
		state, fight, starting = now, nil, false
		table.clear(warned)
		show(run, now)
	end

	function mode.Join(run: Run, player: Player)
		local now = state
		if now == nil then
			return
		end
		local team = teamFor(now)
		local lord = Campaign.Army(now, LORDS[team])
		local on = fight
		local army = Campaign.Join(now, player.UserId, player.DisplayName, team, true)
		if lord and not on then
			-- A player takes over from the warlord: where he stands, with all who follow him
			army.X, army.Z = lord.X, lord.Z
			army.Goal = { Do = "Go", X = lord.X, Z = lord.Z }
			for kind, many in lord.Troops do
				army.Troops[kind] = math.max(army.Troops[kind] or 0, many)
			end
			run.Say(`{player.DisplayName} takes over from the warlord!`, "Info")
		end
		if on and run.Field then
			addPlayer(run, on, army, player, false) -- the warlord fights this one to its end
		else
			fill(now)
		end
		show(run, now)
		inform(run, now)
	end

	function mode.Leave(run: Run, player: Player)
		local now = state
		if now then
			Campaign.Leave(now, player.UserId)
			if next(run.Players) and fight == nil then
				fill(now)
				show(run, now)
				inform(run, now)
			end
		end
	end

	function mode.Tap(run: Run, player: Player, id: string?, x: number, z: number)
		local now = state
		local army = if now then Campaign.Army(now, player.UserId) else nil
		if now == nil or army == nil or starting then
			return
		end
		local realm = if id then string.match(id, "^Realm(%a+)$") else nil
		local other = Campaign.Army(now, if id then tonumber(string.match(id, "^Army(-?%d+)$")) else nil)
		if other and other.Team == army.Team then
			other = nil -- a spot like any other
		end
		local goal: Campaign.Goal = if realm
			then { Do = "Realm", X = x, Z = z, Realm = realm }
			elseif other then { Do = "Army", X = x, Z = z, Army = other.Id }
			else { Do = "Go", X = x, Z = z }
		if Campaign.Order(now, army.Id, goal) then
			if army.HeldUntil > now.Clock then
				run.Say("Your golem has to rest first. Then it goes.", "Info", player)
			end
			warn(run, now, army, player)
			show(run, now)
			inform(run, now)
		end
	end

	function mode.Step(run: Run, dt: number)
		local now = state
		if now == nil or run.Field or starting or now.Over then
			return
		end
		fill(now)
		for _, id in LORDS do
			Campaign.Think(now, id)
		end
		local events = Campaign.Step(now, dt)
		tellMap(run, now, events)
		show(run, now)
		inform(run, now)
		local last = events[#events]
		if not now.Over and not (last and last.Kind == "Meet") then
			for player in run.Players do
				local army = Campaign.Army(now, player.UserId)
				if army then
					warn(run, now, army, player)
				end
			end
		end
		if last and last.Kind == "Meet" then
			open(run, now, last)
		end
	end

	function mode.Stop(_run: Run)
		if fight then
			for _, lord in fight.Lords do
				lord.Destroy()
			end
		end
		state, fight, starting = nil, nil, false
	end

	return mode
end

return table.freeze(CampaignRun)
