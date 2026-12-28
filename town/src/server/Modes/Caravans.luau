--!strict
-- The caravan war on the server (CARAVANS.md, WAR.md): ties the rules in Sim/War/Caravans to the war. Each wagon on the road is a
-- body of WarSim, so squads and golems fight it like anything else; at the market it is away, and comes out mended.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Caravans = require(Shared.Sim.War.Caravans)
local CaravansConfig = require(Shared.Config.Modes.Caravans)
local Land = require(Shared.World.Land)
local ModeService = require(script.Parent.Parent.Services.ModeService)
local RealmConfig = require(Shared.Config.RealmConfig)
local TravelConfig = require(Shared.Config.TravelConfig)
local Unlocks = require(Shared.Unlocks)
local WarConfig = require(Shared.Config.WarConfig)
local WarSim = require(Shared.Sim.WarSim)

type Run = ModeService.Run

local WAGON = CaravansConfig.Wagon
local COMPUTER = CaravansConfig.Computer
local SPEAK_EVERY = 12 -- seconds between two warnings that one's wagons are attacked
local ASTRAY = 20 -- studs that a goal may have moved before a squad is told anew

-- Of the run that is on: there is never more than one
type Field = {
	State: Caravans.State,
	Bodies: { [number]: number }, -- wagon → its body
	Computer: number?, -- its side
	ThinkAt: number,
	WarnedAt: { [number]: number },
	Depots: { [number]: number }, -- side → which of the config's
}
local field: Field? = nil

local function playerOf(run: Run, side: number?): Player?
	for player in run.Players do
		if player.UserId == side then
			return player
		end
	end
	return nil
end

local function addDepot(run: Run, side: number, name: string, x: number, z: number)
	-- Nobody else can take it: recruits step out here
	WarSim.AddPlace(run.War, {
		Id = `Depot{side}`,
		Name = name,
		X = x,
		Z = z,
		Radius = CaravansConfig.DepotRadius,
		Owner = side,
		For = side,
	})
end

local function addComputer(run: Run, now: Field)
	local id = WarSim.WildId(run.War)
	WarSim.AddSide(
		run.War,
		id,
		{ Name = COMPUTER.Name, Team = id, Color = COMPUTER.Color, Supplies = COMPUTER.Supplies }
	)
	local side = Caravans.JoinComputer(now.State, id)
	now.Computer = id
	addDepot(run, id, COMPUTER.Name, side.X, side.Z)
	for index, kind in COMPUTER.Squads do
		WarSim.AddSquad(run.War, id, kind, side.X + (index - 2) * 14, side.Z + 14)
	end
	run.Say(
		`{COMPUTER.Name} sends wagons out of {RealmConfig.Realms[COMPUTER.Home].Name}. Their gold is yours if you can take it.`,
		"Info"
	)
end

local function freeDepot(now: Field): number?
	for index in CaravansConfig.Depots do
		local taken = false
		for _, used in now.Depots do
			taken = taken or used == index
		end
		if not taken then
			return index
		end
	end
	return nil
end

-- Brings a golem from the other end of the land to its depot
local function bring(run: Run, player: Player, x: number, z: number)
	local bodies = run.Services.BodyService
	local host: Model? = bodies:GetHost(player)
	local at: Vector3? = if host then bodies:BodyPosition(host) else nil
	if at == nil or math.sqrt((at.X - x) ^ 2 + (at.Z - z) ^ 2) <= CaravansConfig.ComeWithin then
		return
	end
	local spot = Vector3.new(x + CaravansConfig.ComeTo, 0, z)
	spot = Vector3.new(spot.X, Land.StandAt(spot.X, spot.Z), spot.Z)
	-- The land there soon, or the golem would fall through it on the player's own machine
	task.spawn(function()
		pcall(function()
			player:RequestStreamAroundAsync(spot, TravelConfig.StreamSeconds)
		end)
	end)
	bodies:Teleport(player, CFrame.lookAt(spot, Vector3.new(x, spot.Y, z)))
end

-- Everybody who can fight now, for the rules of the road
local function unitsOf(run: Run): { Caravans.Unit }
	local units: { Caravans.Unit } = {}
	for id, squad in run.War.Squads do
		table.insert(units, { Id = id, Side = squad.Side, X = squad.X, Z = squad.Z })
	end
	for id, body in run.War.Bodies do
		if body.Kind == "Golem" and not body.Down then
			table.insert(units, { Id = id, Side = body.Side, X = body.X, Z = body.Z, Golem = true })
		end
	end
	return units
end

-- Puts the wagons where the rules say they are
local function place(run: Run, now: Field)
	local onRoad: { [number]: boolean } = {}
	for _, convoy in now.State.Convoys do
		if convoy.Leg == "Market" then
			continue
		end
		for index, wagon in convoy.Wagons do
			local x, z = Caravans.PlaceOf(now.State, convoy, index)
			local body = now.Bodies[wagon.Id]
			if body then
				WarSim.MoveBody(run.War, body, x, z)
			else
				local side = Caravans.Side(now.State, convoy.Side) :: Caravans.Side
				local made = WarSim.AddBody(run.War, {
					Side = convoy.Side,
					Kind = "Wagon",
					Name = `Wagon of {side.Name}`,
					X = x,
					Z = z,
					Radius = WAGON.Radius,
					Health = WAGON.Health,
					Damage = WAGON.Damage,
					Reach = WAGON.Reach,
					Every = WAGON.Every,
					Tag = { Wagon = wagon.Id },
				})
				now.Bodies[wagon.Id] = if made then made.Id else nil :: any
			end
			onRoad[wagon.Id] = true
		end
	end
	for wagon, body in table.clone(now.Bodies) do
		if not onRoad[wagon] then
			WarSim.RemoveBody(run.War, body)
			now.Bodies[wagon] = nil
		end
	end
end

-- Whether a squad does this already: told anew, it would look for its way again
local function isDoing(run: Run, squad: number, order: WarSim.Order): boolean
	local now = run.War.Squads[squad].Order
	return now.Do == order.Do
		and now.Body == order.Body
		and (
			order.Body ~= nil
			or math.abs((now.X or 0) - (order.X or 0)) + math.abs((now.Z or 0) - (order.Z or 0)) < ASTRAY
		)
end

local function think(run: Run, now: Field)
	local id = now.Computer
	if id == nil or now.State.Clock < now.ThinkAt then
		return
	end
	now.ThinkAt = now.State.Clock + CaravansConfig.Think
	-- It buys what it has least of
	local count: { [string]: number } = {}
	local squads: { Caravans.Unit } = {}
	for squad, one in run.War.Squads do
		if one.Side == id then
			count[one.Kind] = (count[one.Kind] or 0) + 1
			table.insert(squads, { Id = squad, Side = id, X = one.X, Z = one.Z })
		end
	end
	table.sort(squads, function(a: Caravans.Unit, b: Caravans.Unit): boolean
		return a.Id < b.Id
	end)
	local wanted = COMPUTER.Squads[1]
	for _, kind in COMPUTER.Squads do
		if (count[kind] or 0) < (count[wanted] or 0) then
			wanted = kind
		end
	end
	WarSim.Recruit(run.War, id, wanted)
	for _, wish in Caravans.Think(now.State, id, squads, WarConfig.Kinds.Spears.Speed) do
		local prey, ward = wish.Attack and now.Bodies[wish.Attack], wish.Guard and now.Bodies[wish.Guard]
		local order: WarSim.Order = if prey
			then { Do = "Attack", Body = prey }
			elseif ward then { Do = "Defend", Body = ward }
			else { Do = "Move", X = wish.X, Z = wish.Z }
		if not isDoing(run, wish.Squad, order) then
			WarSim.Order(run.War, id, { wish.Squad }, order)
		end
	end
end

local function tell(run: Run, now: Field, event: Caravans.Event)
	local owner, robbed = playerOf(run, event.Side), playerOf(run, event.From)
	local taker = if event.Side then Caravans.Side(now.State, event.Side) else nil
	local gold = event.Gold or 0
	if event.Kind == "Held" and owner then
		local side = event.Side :: number
		if now.State.Clock >= (now.WarnedAt[side] or 0) then
			now.WarnedAt[side] = now.State.Clock + SPEAK_EVERY
			run.Say("Your wagons are under attack!", "Bad", owner)
		end
	elseif event.Kind == "Home" then
		if owner then
			run.Say(`Your convoy is home with {gold} gold.`, "Good", owner)
		end
	elseif event.Kind == "Broken" then
		if owner then
			run.Say(`The wagon is broken. Pick up its {gold} gold!`, "Good", owner)
		end
		if robbed then
			run.Say(`You lost a wagon. Its {gold} gold lies on the road: be there first.`, "Bad", robbed)
		end
	elseif event.Kind == "Taken" and taker then
		if owner then
			run.Say(
				if event.From == event.Side then `You saved {gold} gold.` else `You took {gold} gold.`,
				"Good",
				owner
			)
		end
		if robbed and robbed ~= owner then
			run.Say(`{taker.Name} took {gold} of your gold.`, "Bad", robbed)
		end
	end
	if (event.Kind == "Home" or event.Kind == "Taken") and event.Side then
		WarSim.Give(run.War, event.Side, gold * CaravansConfig.SuppliesPerGold)
	end
end

-- What clients need besides the war itself. Between two messages they let the wagons walk on by Pace.
local function inform(run: Run, now: Field)
	local state = now.State
	local sides, convoys, sacks = {}, {}, {}
	for _, side in state.Sides do
		local offers = {}
		for _, realm in side.Markets do
			table.insert(offers, {
				Realm = realm,
				Gold = Caravans.Worth(side, realm) * CaravansConfig.Wagons,
				Seconds = math.round(Caravans.Seconds(side, realm)),
			})
		end
		table.insert(sides, {
			Id = side.Id,
			Name = side.Name,
			Gold = side.Gold,
			X = side.X,
			Z = side.Z,
			ReadyAt = side.ReadyAt,
			Offers = offers,
		})
	end
	for _, convoy in state.Convoys do
		local wagons = {}
		for index, wagon in convoy.Wagons do
			wagons[index] = { Id = wagon.Id, Body = now.Bodies[wagon.Id] }
		end
		table.insert(convoys, {
			Id = convoy.Id,
			Side = convoy.Side,
			Realm = convoy.Realm,
			Leg = convoy.Leg,
			Studs = math.round(convoy.Studs * 10) / 10,
			Held = state.Clock < convoy.HeldUntil,
			Gold = if convoy.Wagons[1] then Caravans.Load(convoy, convoy.Wagons[1]) * #convoy.Wagons else 0,
			Wagons = wagons,
		})
	end
	for _, sack in state.Sacks do
		table.insert(sacks, { Id = sack.Id, X = sack.X, Z = sack.Z, Gold = sack.Gold, From = sack.From })
	end
	run.Info.Clock = math.round(state.Clock * 10) / 10
	run.Info.Sides, run.Info.Convoys, run.Info.Sacks = sides, convoys, sacks
end

local function finish(run: Run, now: Field)
	local winner = if now.State.Winner then Caravans.Side(now.State, now.State.Winner) else nil
	local won: { [Player]: boolean }, coins: { [Player]: number } = {}, {}
	for player in run.Players do
		local side = Caravans.Side(now.State, player.UserId)
		if side then
			won[player] = side == winner
			coins[player] = math.floor(side.Gold * CaravansConfig.Coins.PerGold)
				+ (if side == winner then CaravansConfig.Coins.Won else 0)
		end
	end
	local lines: { string } = {}
	local ranked = table.clone(now.State.Sides)
	table.sort(ranked, function(a: Caravans.Side, b: Caravans.Side): boolean
		return a.Gold > b.Gold
	end)
	for _, side in ranked do
		table.insert(lines, `{side.Name}: {side.Gold} gold, {side.Raided} of it taken from others`)
	end
	run.Finish({
		Won = won,
		Title = if winner then `{winner.Name} rules the roads` else "Nobody rules the roads",
		Text = table.concat(lines, "\n"),
		Coins = coins,
	})
end

local CaravansMode = {}

function CaravansMode.Start(_run: Run)
	field = {
		State = Caravans.New(),
		Bodies = {},
		Computer = nil,
		ThinkAt = 0,
		WarnedAt = {},
		Depots = {},
	}
end

function CaravansMode.Join(run: Run, player: Player)
	local now = field
	local depot = if now then freeDepot(now) else nil
	if now == nil or depot == nil or now.State.Over then
		return
	end
	local id = player.UserId
	local x, z = CaravansConfig.Depots[depot][1], CaravansConfig.Depots[depot][2]
	bring(run, player, x, z) -- first: the squads step out beside the golem
	run.AddPlayer(player, id, CaravansConfig.Squads)
	-- Wagons go only where their golem may walk
	local town = run.Services.TownService:GetState(id)
	local markets: { string } = {}
	for _, realm in CaravansConfig.Markets do
		if town and Unlocks.IsRegionOpen(town, RealmConfig.Realms[realm].Region) then
			table.insert(markets, realm)
		end
	end
	if #markets == 0 then
		markets = { CaravansConfig.Markets[1] }
	end
	now.Depots[id] = depot
	Caravans.Join(now.State, id, player.DisplayName, x, z, markets)
	addDepot(run, id, `Depot of {player.DisplayName}`, x, z)
	inform(run, now)
end

function CaravansMode.Leave(run: Run, player: Player)
	local now = field
	if now then
		Caravans.Leave(now.State, player.UserId)
		now.Depots[player.UserId] = nil
		WarSim.RemovePlace(run.War, `Depot{player.UserId}`)
	end
end

-- "Send" (value: the market): the player's next convoy
function CaravansMode.Ask(run: Run, player: Player, action: string, value: any)
	local now = field
	if now == nil or action ~= "Send" or type(value) ~= "string" then
		return
	end
	local convoy, why = Caravans.Send(now.State, player.UserId, value)
	if convoy then
		place(run, now)
		inform(run, now)
	elseif why then
		run.Say(why, "Bad", player)
	end
end

function CaravansMode.Step(run: Run, dt: number, events: { WarSim.Event })
	local now = field
	if now == nil or now.State.Over then
		return
	end
	if now.Computer == nil and #now.State.Sides > 0 and #now.State.Sides < CaravansConfig.Sides then
		addComputer(run, now)
	end
	for _, event in events do
		if event.Kind == "BodyDown" then
			for wagon, body in table.clone(now.Bodies) do
				if body == event.Body then
					now.Bodies[wagon] = nil
					WarSim.RemoveBody(run.War, body)
					for _, broken in Caravans.Break(now.State, wagon, event.By) do
						tell(run, now, broken)
					end
				end
			end
		end
	end
	for _, event in Caravans.Step(now.State, unitsOf(run), dt) do
		tell(run, now, event)
	end
	think(run, now)
	place(run, now)
	inform(run, now)
	if now.State.Over then
		finish(run, now)
	end
end

function CaravansMode.Stop(_run: Run)
	field = nil
	Caravans.Forget()
end

return CaravansMode
