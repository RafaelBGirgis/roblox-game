--!strict
-- The caravan war on the server (CARAVANS.md, WAR.md): shows the rules of Sim/War/Caravans on the war map, and opens a battlefield
-- when a golem catches a convoy. There Sim/War/CaravansRaid says where the wagons roll; each is a body of WarSim.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Battle = require(Shared.Sim.War.Battle)
local Caravans = require(Shared.Sim.War.Caravans)
local CaravansConfig = require(Shared.Config.Modes.Caravans)
local CaravansRaid = require(Shared.Sim.War.CaravansRaid)
local LordGolem = require(script.Parent.Parent.War.LordGolem)
local ModeService = require(script.Parent.Parent.Services.ModeService)
local RealmConfig = require(Shared.Config.RealmConfig)
local WarSim = require(Shared.Sim.WarSim)

type Run = ModeService.Run

local RAID = CaravansConfig.Raid
local COMPUTER = CaravansConfig.Computer
local COLORS = { "Blue", "Red" }

-- A raid that is being fought
type Raid = {
	State: CaravansRaid.State,
	Convoy: number,
	Bodies: { [number]: number }, -- wagon → its body
	Wagons: number, -- the side of wagons and guards
	Lords: { [number]: any }, -- band → the golem that the computer leads
	Fighters: { [number]: number }, -- band that came with its troops → its side
}
-- Of the run that is on: there is never more than one
type War = { State: Caravans.State, ThinkAt: number, Raid: Raid?, Starting: boolean }
local current: War? = nil

local function computerId(team: number): number
	return -team -- of its band; players' are their UserIds
end

local function tellTeam(run: Run, state: Caravans.State, team: number?, text: string, tone: ModeService.Tone)
	for player in run.Players do
		local band = Caravans.Band(state, player.UserId)
		if band and band.Team == team then
			run.Say(text, tone, player)
		end
	end
end

-- Whoever has no player gets the Tollmaster, and a team with players does without
local function fill(state: Caravans.State)
	for team in CaravansConfig.Depots do
		local id = computerId(team)
		local isThere = Caravans.Band(state, id) ~= nil
		local isNeeded = Caravans.CountPlayers(state, team) == 0
		if isNeeded and not isThere then
			Caravans.Join(state, id, COMPUTER.Name, team, false)
		elseif isThere and not isNeeded then
			Caravans.Leave(state, id)
		end
	end
end

-- The map ------------------------------------------------------------------------------------------------------------------

local function show(run: Run, state: Caravans.State)
	local tokens: { [string]: ModeService.Token } = {}
	local markets: { [string]: boolean } = {}
	for team, own in state.Teams do
		-- As a kingdom's sign: the golems that stand there are drawn over it
		tokens[`Depot{team}`] =
			{ X = own.X, Z = own.Z, Icon = "House", Color = COLORS[team], Name = `{COLORS[team]} depot`, Realm = true }
		for _, realm in own.Markets do
			markets[realm] = true
		end
	end
	for realm in markets do
		local place = RealmConfig.Realms[realm]
		tokens[`Realm{realm}`] =
			{ X = place.X, Z = place.Z, Icon = "Castle", Color = "Grey", Name = place.Name, Realm = true }
	end
	for _, convoy in state.Convoys do
		local x, z = Caravans.PlaceOf(state, convoy)
		tokens[`Convoy{convoy.Id}`] = {
			X = x,
			Z = z,
			Icon = "Caravan",
			Color = COLORS[convoy.Team],
			Name = `{Caravans.LoadOf(convoy)} gold`,
			Men = #convoy.Wagons,
		}
	end
	for _, band in state.Bands do
		local goal = band.Goal
		local isGoing = goal.Do ~= "Go" or band.Way[1] ~= nil
		tokens[`Band{band.Id}`] = {
			X = band.X,
			Z = band.Z,
			Icon = "Golem",
			Color = COLORS[band.Team],
			Name = band.Name,
			Men = Caravans.CountTroops(band.Troops),
			ToX = if isGoing then goal.X else nil,
			ToZ = if isGoing then goal.Z else nil,
		}
	end
	run.Board = { Tokens = tokens }
end

-- What the clients of this mode need besides the map and the war
local function inform(run: Run, war: War)
	local state, raid = war.State, war.Raid
	local teams, bands = {}, {}
	for index, team in state.Teams do
		local offers = {}
		for _, realm in team.Markets do
			table.insert(offers, {
				Realm = realm,
				Gold = Caravans.Worth(team, realm) * CaravansConfig.Wagons,
				Seconds = math.round(Caravans.Seconds(team, realm)),
			})
		end
		local out = 0
		for _, convoy in state.Convoys do
			out += if convoy.Team == index then 1 else 0
		end
		teams[index] = { Name = team.Name, Gold = team.Gold, ReadyAt = team.ReadyAt, Out = out, Offers = offers }
	end
	for index, band in state.Bands do
		bands[index] = { Id = band.Id, Team = band.Team, Do = band.Goal.Do, Troops = Caravans.CountTroops(band.Troops) }
	end
	run.Info.Clock = math.round(state.Clock * 10) / 10
	run.Info.Teams, run.Info.Bands = teams, bands
	if raid == nil then
		run.Info.Raid = nil
		return
	end
	local fight = raid.State
	local wagons, sacks = {}, {}
	for index, wagon in fight.Wagons do
		wagons[index] = { Id = wagon.Id, Body = raid.Bodies[wagon.Id], Gold = wagon.Gold }
	end
	for index, sack in fight.Sacks do
		sacks[index] = { Id = sack.Id, X = sack.X, Z = math.round(sack.Z), Gold = sack.Gold }
	end
	run.Info.Raid = {
		Owner = fight.Owner,
		Raider = fight.Raider,
		Left = math.max(0, math.ceil(RAID.Seconds - fight.Clock)),
		Held = fight.IsHeld,
		Taken = fight.Taken,
		Saved = fight.Saved,
		Wagons = wagons,
		Sacks = sacks,
	}
end

-- The raid -----------------------------------------------------------------------------------------------------------------

-- The kinds that march out first: of each one, then once more round
local function firstOut(troops: { [string]: number }): { string }
	local kinds: { string } = {}
	for kind in troops do
		table.insert(kinds, kind)
	end
	table.sort(kinds, function(a: string, b: string): boolean
		return if troops[a] == troops[b] then a < b else troops[a] > troops[b]
	end)
	local list: { string } = {}
	for round = 1, CaravansConfig.First do
		for _, kind in kinds do
			if troops[kind] >= round and #list < CaravansConfig.First then
				table.insert(list, kind)
			end
		end
	end
	return list
end

local function addPlayer(run: Run, raid: Raid, band: Caravans.Band, player: Player, isNear: boolean)
	local troops: { [string]: number } = if isNear then band.Troops else {}
	run.AddPlayer(player, band.Team, firstOut(troops), { Color = COLORS[band.Team], Troops = troops })
	if isNear then
		raid.Fighters[band.Id] = player.UserId
	else
		run.Say("You were too far away to bring soldiers. Your golem fights alone.", "Info", player)
	end
end

local function begin(run: Run, war: War, event: Caravans.Event)
	war.Starting = false
	local state = war.State
	local field = run.Field
	local convoy = Caravans.Convoy(state, event.Convoy)
	if field == nil or convoy == nil then
		return
	end
	local owner = convoy.Team
	local raider = 3 - owner
	local loads: { { Id: number, Gold: number } } = {}
	for index, wagon in convoy.Wagons do
		loads[index] = { Id = wagon.Id, Gold = Caravans.Load(convoy, wagon) }
	end
	local fight = CaravansRaid.New(owner, raider, loads)
	local side = WarSim.WildId(run.War)
	WarSim.AddSide(run.War, side, { Name = state.Teams[owner].Name, Team = owner, Color = COLORS[owner] })
	local raid: Raid = { State = fight, Convoy = convoy.Id, Bodies = {}, Wagons = side, Lords = {}, Fighters = {} }
	war.Raid = raid
	for _, wagon in fight.Wagons do
		local body = WarSim.AddBody(run.War, {
			Side = side,
			Kind = "Wagon",
			Name = `Wagon with {wagon.Gold} gold`,
			X = field.X,
			Z = field.Z + wagon.Z,
			Radius = RAID.Wagon.Radius,
			Health = RAID.Wagon.Health,
			Damage = RAID.Wagon.Damage,
			Reach = RAID.Wagon.Reach,
			Every = RAID.Wagon.Every,
			Tag = { Wagon = wagon.Id },
		})
		if body then
			raid.Bodies[wagon.Id] = body.Id
		end
	end
	-- Guards walk on the side from which the raiders come
	local toRaider = if raider == 1 then -1 else 1
	for index, kind in RAID.Guards do
		local wagon = fight.Wagons[math.min(index, #fight.Wagons)]
		local guard = WarSim.AddSquad(run.War, side, kind, field.X + toRaider * 18, field.Z + wagon.Z)
		if guard and raid.Bodies[wagon.Id] then
			WarSim.Order(run.War, side, { guard.Id }, { Do = "Defend", Body = raid.Bodies[wagon.Id] })
		end
	end

	local near: { [number]: boolean } = {}
	for _, list in { event.Attackers or {}, event.Defenders or {} } do
		for _, id in list do
			near[id] = true
		end
	end
	for player in run.Players do
		local band = Caravans.Band(state, player.UserId)
		if band then
			addPlayer(run, raid, band, player, near[band.Id] == true)
		end
	end
	for _, band in state.Bands do
		if not band.IsPlayer and near[band.Id] then
			local numbers: any = table.clone(COMPUTER.Golem)
			numbers.Troops = band.Troops
			local lord = LordGolem.New(run, band.Team, nil, numbers)
			run.War.Sides[lord.Side].Color = COLORS[band.Team]
			raid.Lords[band.Id], raid.Fighters[band.Id] = lord, lord.Side
		end
	end
	tellTeam(run, state, raider, "Break the wagons, then stand by the gold until it is yours.", "Info")
	tellTeam(run, state, owner, "Raiders! Keep them off your wagons until these are through.", "Bad")
	inform(run, war)
end

-- Nobody of them fights any more, and nobody can come
local function isBeaten(run: Run, team: number): boolean
	if Battle.Stands(run.War, team) then
		return false
	end
	for _, body in run.War.Bodies do
		if body.Kind == "Golem" and not body.Down and run.War.Sides[body.Side].Team == team then
			return false -- without soldiers a golem can still strike
		end
	end
	return true
end

local function unitsOf(run: Run, x: number, z: number): { CaravansRaid.Unit }
	local units: { CaravansRaid.Unit } = {}
	for _, squad in run.War.Squads do
		table.insert(units, { Team = run.War.Sides[squad.Side].Team, X = squad.X - x, Z = squad.Z - z })
	end
	for _, body in run.War.Bodies do
		if body.Kind == "Golem" and not body.Down then
			table.insert(units, { Team = run.War.Sides[body.Side].Team, X = body.X - x, Z = body.Z - z })
		end
	end
	return units
end

local function finish(run: Run, state: Caravans.State)
	local winner = state.Winner
	local won: { [Player]: boolean }, coins: { [Player]: number } = {}, {}
	for player in run.Players do
		local band = Caravans.Band(state, player.UserId)
		if band then
			won[player] = band.Team == winner
			coins[player] = math.floor(state.Teams[band.Team].Gold * CaravansConfig.Coins.PerGold)
				+ (if band.Team == winner then CaravansConfig.Coins.Won else 0)
		end
	end
	local lines: { string } = {}
	for _, team in state.Teams do
		table.insert(lines, `{team.Name}: {team.Gold} gold, {team.Raided} of it robbed. {team.Lost} wagons lost`)
	end
	run.Finish({
		Won = won,
		Title = if winner then `{state.Teams[winner].Name} rules the roads` else "Nobody rules the roads",
		Text = table.concat(lines, "\n"),
		Coins = coins,
	})
end

-- Back to the map, with who is left
local function settle(run: Run, war: War, raid: Raid)
	local state, fight = war.State, raid.State
	local troops: { [number]: { [string]: number } } = {}
	for band, side in raid.Fighters do
		if run.War.Sides[side] then
			local squads: { [string]: number } = {}
			for kind, men in WarSim.MenOf(run.War, side) do
				local many = math.floor(men / run.War.Kinds[kind].Men + 0.5)
				if many > 0 then
					squads[kind] = many
				end
			end
			troops[band] = squads
		end
	end
	for _, lord in raid.Lords do
		lord.Destroy()
	end
	war.Raid = nil
	run.EndBattle()
	Caravans.Settle(state, raid.Convoy, fight.Raider, {
		Broken = fight.Broken,
		Taken = fight.Taken,
		Saved = fight.Saved,
		Troops = troops,
	})
	if fight.Taken > 0 then
		tellTeam(run, state, fight.Raider, `You robbed {fight.Taken} gold.`, "Good")
		tellTeam(run, state, fight.Owner, `They robbed {fight.Taken} gold.`, "Bad")
	else
		tellTeam(run, state, fight.Raider, "The wagons got away with their gold.", "Bad")
		tellTeam(run, state, fight.Owner, "Your gold is safe.", "Good")
	end
	show(run, state)
	inform(run, war)
	if state.Over then
		finish(run, state)
	end
end

local function fightOn(run: Run, dt: number, events: { WarSim.Event })
	local war = current
	local raid = if war then war.Raid else nil
	local field = run.Field
	if war == nil or raid == nil or field == nil then
		return
	end
	local state, fight = war.State, raid.State
	local told: { CaravansRaid.Event } = {}
	local function keep(list: { CaravansRaid.Event })
		for _, event in list do
			table.insert(told, event)
		end
	end
	for _, event in events do
		if event.Kind == "BodyDown" then
			for wagon, body in table.clone(raid.Bodies) do
				if body == event.Body then
					raid.Bodies[wagon] = nil
					WarSim.RemoveBody(run.War, body)
					keep(CaravansRaid.Break(fight, wagon))
				end
			end
		end
	end
	for _, lord in raid.Lords do
		lord.Step(dt)
	end
	keep(CaravansRaid.Step(fight, unitsOf(run, field.X, field.Z), isBeaten(run, fight.Raider), dt))
	for _, event in told do
		local gold = event.Gold or 0
		if event.Kind == "Broken" then
			tellTeam(run, state, fight.Raider, `A wagon is broken. Fetch its {gold} gold!`, "Good")
			tellTeam(run, state, fight.Owner, `They broke a wagon. Save its {gold} gold!`, "Bad")
		elseif event.Kind == "Through" and event.Wagon then
			local body = raid.Bodies[event.Wagon]
			if body then
				WarSim.RemoveBody(run.War, body)
				raid.Bodies[event.Wagon] = nil
			end
			tellTeam(run, state, fight.Raider, "A wagon got away.", "Bad")
			tellTeam(run, state, fight.Owner, "A wagon is through.", "Good")
		elseif event.Kind == "Taken" then
			tellTeam(run, state, event.Team, `{gold} gold is yours.`, "Good")
		end
	end
	for _, wagon in fight.Wagons do
		local body = raid.Bodies[wagon.Id]
		if body then
			WarSim.MoveBody(run.War, body, field.X, field.Z + wagon.Z)
		end
	end
	if fight.Over then
		settle(run, war, raid)
	else
		inform(run, war)
	end
end

local function catch(run: Run, war: War, event: Caravans.Event)
	local convoy = Caravans.Convoy(war.State, event.Convoy)
	if convoy == nil then
		return
	end
	local x, z = Caravans.PlaceOf(war.State, convoy)
	war.Starting = true
	run.Battle({
		Field = {
			Land = { X = x, Z = z },
			Flat = RAID.Flat,
			Name = `The road to {RealmConfig.Realms[convoy.Realm].Name}`,
			Road = CaravansConfig.Look.Road.Wide / 2,
		},
		Start = function(now: Run)
			begin(now, war, event)
		end,
		Step = fightOn,
	})
end

-- The mode -----------------------------------------------------------------------------------------------------------------

local CaravansMode = {}

function CaravansMode.Start(run: Run)
	local war: War = { State = Caravans.New(), ThinkAt = 0, Raid = nil, Starting = false }
	current = war
	show(run, war.State)
end

function CaravansMode.Join(run: Run, player: Player)
	local war = current
	if war == nil then
		return
	end
	local state = war.State
	local team = if Caravans.CountPlayers(state, 2) < Caravans.CountPlayers(state, 1) then 2 else 1
	local band = Caravans.Join(state, player.UserId, player.DisplayName, team, true)
	fill(state)
	if war.Raid and run.Field then
		addPlayer(run, war.Raid, band, player, false)
	else
		run.Say(
			"Send wagons for gold. Tap red wagons to rob them, blue ones to go along with them." :: string,
			"Info",
			player
		)
	end
	show(run, state)
	inform(run, war)
end

function CaravansMode.Leave(run: Run, player: Player)
	local war = current
	if war then
		Caravans.Leave(war.State, player.UserId)
		if next(run.Players) then
			fill(war.State)
			show(run, war.State)
			inform(run, war)
		end
	end
end

-- "Send" (value: the market): a convoy of the player's team
function CaravansMode.Ask(run: Run, player: Player, action: string, value: any)
	local war = current
	local band = if war then Caravans.Band(war.State, player.UserId) else nil
	if war == nil or band == nil or run.Field or war.Starting or action ~= "Send" or type(value) ~= "string" then
		return
	end
	local convoy, why = Caravans.Send(war.State, band.Team, value)
	if convoy then
		show(run, war.State)
		inform(run, war)
	elseif why then
		run.Say(why, "Bad", player)
	end
end

-- A touch on the map: a convoy, somebody or something else that stands there, or a spot
function CaravansMode.Tap(run: Run, player: Player, id: string?, x: number, z: number)
	local war = current
	if war == nil or war.Starting then
		return
	end
	local state = war.State
	local token = if id and run.Board then run.Board.Tokens[id] else nil
	if token then
		x, z = token.X, token.Z
	end
	local convoy = Caravans.Convoy(state, if id then tonumber(string.match(id, "^Convoy(%d+)$")) else nil)
	local band = Caravans.Band(state, player.UserId)
	if band and Caravans.Order(state, player.UserId, if convoy then convoy.Id else nil, x, z) then
		if convoy then
			run.Say(
				if convoy.Team == band.Team
					then "Your golem goes along with these wagons."
					else "Your golem is after these wagons.",
				"Info",
				player
			)
		end
		show(run, state)
	end
end

local function tell(run: Run, state: Caravans.State, event: Caravans.Event)
	local gold = event.Gold or 0
	local team = event.Team
	if event.Kind == "Home" then
		tellTeam(run, state, team, `Your wagons are home with {gold} gold.`, "Good")
	elseif event.Kind == "Raided" then
		tellTeam(run, state, team, "Your wagons are being robbed! Tap them to help.", "Bad")
	elseif event.Kind == "Robbed" and team then
		tellTeam(run, state, team, `You lost a wagon with {gold} gold.`, "Bad")
		tellTeam(run, state, 3 - team, `Your side robbed {gold} gold.`, "Good")
	end
end

function CaravansMode.Step(run: Run, dt: number)
	local war = current
	if war == nil or run.Field or war.Starting or war.State.Over then
		return
	end
	local state = war.State
	if state.Clock >= war.ThinkAt then
		war.ThinkAt = state.Clock + COMPUTER.Think
		for _, band in state.Bands do
			if not band.IsPlayer then
				Caravans.Think(state, band.Id)
			end
		end
	end
	local caught: Caravans.Event? = nil
	for _, event in Caravans.Step(state, dt) do
		if event.Kind == "Caught" then
			caught = event
		else
			tell(run, state, event)
		end
	end
	show(run, state)
	inform(run, war)
	if caught then
		catch(run, war, caught)
	elseif state.Over then
		finish(run, state)
	end
end

function CaravansMode.Stop(_run: Run)
	local war = current
	if war and war.Raid then
		for _, lord in war.Raid.Lords do
			lord.Destroy()
		end
	end
	current = nil
end

return CaravansMode
