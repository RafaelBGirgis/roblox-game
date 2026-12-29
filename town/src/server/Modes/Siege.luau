--!strict
-- The golem siege (WAR.md) on the server: places the players in Sim/War/SiegeSim, tells it where their golems walk, and holds the
-- golem of whoever climbs or is the colossus. Every client draws the colossus and the climbers itself, from what Tell brings.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CONFIG = require(Shared.Config.Modes.Siege)
local GolemConfig = require(Shared.Config.GolemConfig)
local Meshes = require(Shared.Meshes)
local SiegeCrew = require(Shared.Sim.War.SiegeCrew)
local SiegeMind = require(Shared.Sim.War.SiegeMind)
local SiegeSim = require(Shared.Sim.War.SiegeSim)
local Validate = require(Shared.Util.Validate)
local WarConfig = require(Shared.Config.WarConfig)
local WarSim = require(Shared.Sim.WarSim)

local SIEGERS, COLOSSUS = 1, 2 -- teams
local FIELD = 1500 -- studs from Home that a point may lie away

type Field = {
	Siege: SiegeSim.Siege,
	Crew: SiegeCrew.Crew,
	Foe: number, -- the colossus' side in the war
	Allies: number?, -- soldiers without a player
	King: Player?, -- who is the colossus
	Was: { [Player]: string }, -- the state their golem was last put in
	Damage: { [Player]: number },
	EndAt: number?,
	OrderAt: number,
	Waits: { [number]: { Order: WarSim.Order, Body: number, X: number, Z: number } }, -- soldiers held back from its feet, by squad
}

local fields: { [any]: Field } = {}

local Siege = {}

local function facing(run: any, x: number, z: number): CFrame
	local at = Vector3.new(x, run.Field.HeightAt(x, z), z)
	return CFrame.lookAt(at, Vector3.new(CONFIG.Home.X, at.Y, CONFIG.Home.Z + 0.01))
end

local function root(run: any, player: Player): BasePart?
	local host: Model? = run.Services.BodyService:GetHost(player)
	return if host then host.PrimaryPart or host:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function many(run: any): number
	local count = 0
	for _ in run.Players do
		count += 1
	end
	return count
end

local function newSiege(run: any): SiegeSim.Siege
	local random = Random.new()
	return SiegeSim.New(function()
		return random:NextNumber()
	end, if many(run) > 1 then CONFIG.Falls else CONFIG.FallsAlone)
end

local function setRope(run: any, id: string)
	for _, rope in CONFIG.Ropes do
		if rope.Id == id then
			WarSim.RemovePlace(run.War, id)
			WarSim.AddPlace(run.War, {
				Id = id,
				Name = rope.Name,
				X = CONFIG.Home.X + rope.X,
				Z = CONFIG.Home.Z + rope.Z,
				Radius = CONFIG.RopeRadius,
				Seconds = CONFIG.RopeSeconds,
				For = SIEGERS,
			})
		end
	end
end

-- Computer players in every place that no player has
local function fill(field: Field)
	local siege = field.Siege
	local people, bots = 0, 0
	for _, sieger in siege.Siegers do
		if sieger.Bot then
			bots += 1
		else
			people += 1
		end
	end
	for index = 1, CONFIG.Siegers do
		local id = -index
		local wanted = index <= CONFIG.Siegers - people
		if wanted and siege.Siegers[id] == nil then
			local x, z = SiegeSim.Camp(id)
			SiegeSim.AddSieger(siege, id, CONFIG.Bot.Names[index], true, x, z)
		elseif not wanted and siege.Siegers[id] then
			SiegeSim.RemoveSieger(siege, id)
			field.Crew[id] = nil
		end
	end
end

local function setAllies(run: any, field: Field)
	local wanted = field.King ~= nil and many(run) <= 1
	if wanted and field.Allies == nil then
		local id = WarSim.WildId(run.War)
		WarSim.AddSide(run.War, id, { Name = "Rope crews", Team = SIEGERS, Color = "Blue" })
		for index, kind in CONFIG.AllySquads do
			local x, z = SiegeSim.Camp(index)
			WarSim.AddSquad(run.War, id, kind, x, z)
		end
		field.Allies = id
	elseif not wanted and field.Allies then
		WarSim.RemoveSide(run.War, field.Allies)
		field.Allies = nil
	end
end

-- Puts a player's golem at the camp and gives them their part in the siege
local function begin(run: any, field: Field, player: Player)
	local body: any = run.Services.BodyService
	local king = field.King == player
	local x, z = SiegeSim.Camp(player.UserId)
	if king then
		-- The golem waits far behind the camp while its player is somebody else
		z -= 90
	end
	WarSim.RemoveSide(run.War, player.UserId)
	run.AddPlayer(
		player,
		if king then COLOSSUS else SIEGERS,
		if king then {} else nil,
		{ NoGolem = king, Color = if king then "Red" else nil, Troops = if king then {} else nil }
	)
	-- The core put them at the edge of the field
	body:Teleport(player, facing(run, x, z))
	SiegeSim.RemoveSieger(field.Siege, player.UserId)
	field.Was[player] = if king then "King" else "Ground"
	if king then
		body:SetSpeedShare(player, 0)
	else
		body:SetSpeedShare(player, WarConfig.Golem.Speed)
		SiegeSim.AddSieger(field.Siege, player.UserId, player.DisplayName, false, x, z)
	end
end

-- From the beginning, with everybody who is there
local function restart(run: any, field: Field)
	field.Siege, field.Crew, field.EndAt = newSiege(run), {}, nil
	field.Siege.Giant.Player = if field.King then field.King.UserId else nil
	for _, rope in CONFIG.Ropes do
		setRope(run, rope.Id)
	end
	for player in run.Players do
		begin(run, field, player)
	end
	fill(field)
	setAllies(run, field)
end

function Siege.Field(_run: any, _player: Player): any
	return { Land = CONFIG.Land, Flat = CONFIG.Flat, Golem = CONFIG.SiegerScale }
end

function Siege.Start(run: any)
	-- Light and full stone of the colossus and of the computer players: made on this server when somebody first needs it
	local kinds = table.clone(CONFIG.Bot.Kinds) :: { string }
	table.insert(kinds, CONFIG.Kind)
	for _, kind in kinds do
		local set = GolemConfig.Sculpted[kind]
		if set then
			Meshes.Want(set .. "Light")
			if kind == CONFIG.Kind then
				Meshes.Want(set)
			end
		end
	end
	local foe = WarSim.WildId(run.War)
	WarSim.AddSide(run.War, foe, { Name = CONFIG.Name, Team = COLOSSUS, Color = "Red" })
	local field: Field = {
		Siege = newSiege(run),
		Crew = {},
		Foe = foe,
		Allies = nil,
		King = nil,
		Was = {},
		Damage = {},
		EndAt = nil,
		OrderAt = 0,
		Waits = {},
	}
	fields[run] = field
	for _, rope in CONFIG.Ropes do
		setRope(run, rope.Id)
	end
	fill(field)
end

function Siege.Join(run: any, player: Player)
	local field = fields[run]
	begin(run, field, player)
	fill(field)
	setAllies(run, field)
	-- With company there are fewer falls to spare, but none that are left are taken away in the middle
	if field.Siege.Clock < 5 and many(run) > 1 then
		field.Siege.Falls = CONFIG.Falls
	end
end

local function letGo(run: any, player: Player, atOnce: boolean)
	run.Services.BodyService:HoldScale(player, nil, atOnce)
end

function Siege.Leave(run: any, player: Player)
	local field = fields[run]
	letGo(run, player, false)
	SiegeSim.RemoveSieger(field.Siege, player.UserId)
	field.Was[player], field.Damage[player] = nil, nil
	if field.King == player then
		-- Nobody loses his siege because the colossus went home: it goes on by itself
		field.King, field.Siege.Giant.Player = nil, nil
	end
	fill(field)
	setAllies(run, field)
end

-- What a player's golem does follows what the rules say about its sieger
local function follow(run: any, field: Field, player: Player, sieger: SiegeSim.Sieger)
	local body: any = run.Services.BodyService
	local was = field.Was[player]
	local part = root(run, player)
	if sieger.State == "Climb" then
		-- Its own machine and everybody else's draw it on the body; here it stays where it took hold
		if part and not part.Anchored then
			part.Anchored = true
		end
	elseif was ~= sieger.State then
		if was == "Climb" or sieger.State == "Out" then
			body:Teleport(player, facing(run, sieger.X, sieger.Z))
		end
		body:SetSpeedShare(player, if sieger.State == "Ground" then WarConfig.Golem.Speed else 0)
	end
	field.Was[player] = sieger.State
	-- Only the colossus hurts golems here, and the siege counts that in hearts: the war's bar shows them
	local golem = run.GolemOf(player)
	if golem then
		golem.Health = golem.Most * sieger.Hearts / CONFIG.Hearts
	end
end

local function orderAllies(run: any, field: Field)
	local war: WarSim.War = run.War
	local free: { string } = {}
	for _, rope in CONFIG.Ropes do
		local place = war.Places[rope.Id]
		if place and place.Owner ~= field.Allies then
			table.insert(free, rope.Id)
		end
	end
	local index = 0
	for id, squad in war.Squads do
		if squad.Side == field.Allies and #free > 0 and squad.Order.Do ~= "Capture" then
			index += 1
			WarSim.Order(war, field.Allies :: number, { id }, { Do = "Capture", Place = free[(index - 1) % #free + 1] })
		end
	end
end

-- Out of the colossus's reach, on the side of their golem: in rows of five across the way between the two
local function waitingAt(giant: any, squad: WarSim.Squad, body: { X: number, Z: number }): (number, number, number)
	local near = CONFIG.SquadsWait
	local dx, dz = body.X - giant.X, body.Z - giant.Z
	local away = math.sqrt(dx * dx + dz * dz)
	local turn = (if away > 1 then math.atan2(dx, dz) else giant.Turn) + (squad.Seat % 5 - 2) * 0.2
	-- To another side they go round it step by step, never between its feet
	local now = math.atan2(squad.X - giant.X, squad.Z - giant.Z)
	local round = (turn - now + math.pi) % (math.pi * 2) - math.pi
	if math.abs(round) > CONFIG.SquadsRound then
		turn = now + CONFIG.SquadsRound * math.sign(round)
	end
	local out = near + math.floor(squad.Seat / 5) * 26
	return giant.X + math.sin(turn) * out, giant.Z + math.cos(turn) * out, turn
end

local function golemOf(war: WarSim.War, side: number): WarSim.Body?
	for _, body in war.Bodies do
		if body.Side == side and body.Kind == "Golem" then
			return body
		end
	end
	return nil
end

-- Soldiers whom nobody has sent anywhere keep with their golem, but not under the feet of the colossus: while the golem is near it
-- or climbs, they wait out of reach behind. Where a player sends them, they go.
-- Those who charge wait there too, until there is a rope to take
local function holdBack(run: any, field: Field)
	local war: WarSim.War = run.War
	local giant = field.Siege.Giant
	local near = CONFIG.SquadsWait
	for id, squad in war.Squads do
		local order = squad.Order
		if order.Do == "Charge" then
			local own = golemOf(war, squad.Side)
			if own then
				local x, z = waitingAt(giant, squad, own)
				squad.RestAt = { X = x, Z = z }
			end
		end
		local waits = field.Waits[id]
		if waits and waits.Order ~= order then
			field.Waits[id], waits = nil, nil :: any -- the player has sent them
		end
		local body = war.Bodies[if waits then waits.Body else order.Body or 0]
		if body == nil or order.Do ~= "Defend" then
			continue
		end
		local dx, dz = body.X - giant.X, body.Z - giant.Z
		local away = math.sqrt(dx * dx + dz * dz)
		if away > near + 60 then
			if waits then
				field.Waits[id] = nil
				WarSim.Order(war, squad.Side, { id }, { Do = "Defend", Body = waits.Body })
			end
			continue
		end
		local x, z, turn = waitingAt(giant, squad, body)
		if waits and (waits.X - x) ^ 2 + (waits.Z - z) ^ 2 < 24 ^ 2 then
			continue
		end
		local face = math.atan2(math.sin(turn), math.cos(turn))
		WarSim.Order(war, squad.Side, { id }, { Do = "Defend", X = x, Z = z, Face = face })
		field.Waits[id] = { Order = squad.Order, Body = body.Id, X = x, Z = z }
	end
	for id in field.Waits do
		if war.Squads[id] == nil then
			field.Waits[id] = nil
		end
	end
end

local function report(run: any, field: Field, events: { SiegeSim.Event })
	local siege = field.Siege
	local war: WarSim.War = run.War
	for _, event in events do
		local reach = if event.Move == "Slam"
			then CONFIG.SlamRadius
			elseif event.Move == "Stomp" then CONFIG.StompRadius
			else nil
		if event.Kind == "Landed" and reach and event.X and event.Z then
			WarSim.Strike(war, field.Foe, event.X, event.Z, reach, CONFIG.SquadDamage, "Squads")
		elseif event.Kind == "RopeOut" and event.Rope then
			setRope(run, event.Rope)
			run.Say("A rope is torn out. Send soldiers to hold it again.", "Bad")
		elseif event.Kind == "Stone" and event.Stone and event.Stone ~= "Crown" then
			local name = CONFIG.Stones[event.Stone].Name
			run.Say(`{name} is broken.`, if field.King then "Info" else "Good")
			if siege.Giant.Knelt == siege.Clock then
				run.Say(`{CONFIG.Name} goes down on its knees.`, "Good")
			end
		elseif event.Kind == "Crown" then
			run.Say("The crown is open. Climb to its head!", "Good")
		elseif event.Kind == "Out" and event.Sieger then
			local sieger = siege.Siegers[event.Sieger]
			run.Say(`{if sieger then sieger.Name else "A golem"} is carried to the camp.`, "Bad")
		elseif event.Kind == "Won" or event.Kind == "Lost" then
			field.EndAt = run.Clock + (if event.Kind == "Won" then CONFIG.EndAfter else 2)
		end
	end
end

local function finish(run: any, field: Field)
	local siege = field.Siege
	local fell = siege.Over == "Won"
	local won: { [Player]: boolean }, coins: { [Player]: number } = {}, {}
	for player in run.Players do
		won[player] = (player == field.King) ~= fell
		coins[player] = if won[player] then CONFIG.Coins.Won else CONFIG.Coins.Lost
	end
	local minutes = math.floor(siege.Clock / 60)
	local seconds = math.floor(siege.Clock % 60)
	run.Finish({
		Won = won,
		Title = if fell then `{CONFIG.Name} has fallen` else `{CONFIG.Name} stands`,
		Text = if fell
			then `It took {minutes} min {seconds} s. {SiegeSim.HeldRopes(siege)} ropes held to the end.`
			elseif
				siege.Falls <= 0
			then `Too many golems were carried away. {SiegeSim.Broken(siege)} of 5 stones were broken.`
			else `It walks off into the hills. {SiegeSim.Broken(siege)} of 5 stones were broken.`,
		Coins = coins,
	})
end

function Siege.Step(run: any, dt: number, _: { WarSim.Event })
	local field = fields[run]
	local siege = field.Siege
	local war: WarSim.War = run.War
	for player in run.Players do
		local sieger = siege.Siegers[player.UserId]
		local part = root(run, player)
		if
			sieger
			and part
			and (sieger.State == "Ground" or sieger.State == "Down")
			and field.Was[player] ~= "Climb"
		then
			SiegeSim.Place(siege, player.UserId, part.Position.X, part.Position.Z)
		elseif part and field.King == player and not part.Anchored then
			part.Anchored = true
		end
	end
	for _, rope in CONFIG.Ropes do
		local place = war.Places[rope.Id]
		siege.Ropes[rope.Id] = place ~= nil and place.Owner ~= 0 and WarSim.Enemies(war, place.Owner, field.Foe)
	end
	table.clear(siege.Squads)
	for _, squad in war.Squads do
		if WarSim.Enemies(war, squad.Side, field.Foe) then
			table.insert(siege.Squads, { X = squad.X, Z = squad.Z })
		end
	end
	local events = SiegeSim.Step(siege, dt, function(on: SiegeSim.Siege, step: number)
		SiegeMind.Think(on)
		SiegeCrew.Think(on, field.Crew, step)
	end)
	report(run, field, events)
	holdBack(run, field)
	for player in run.Players do
		local sieger = siege.Siegers[player.UserId]
		if sieger then
			follow(run, field, player, sieger)
		end
	end
	if field.Allies and run.Clock >= field.OrderAt then
		field.OrderAt = run.Clock + 3
		orderAllies(run, field)
	end
	run.Tell({ State = SiegeSim.Pack(siege), Events = events, King = if field.King then field.King.UserId else nil })
	if field.EndAt and run.Clock >= field.EndAt then
		finish(run, field)
	end
end

local function be(run: any, field: Field, player: Player, what: any)
	local siege = field.Siege
	if siege.Over then
		return
	elseif many(run) > 1 and siege.Clock > CONFIG.ChangeWithin then
		run.Say("Sides can only change at the beginning of a siege.", "Info", player)
		return
	end
	if what == "King" and field.King == nil then
		field.King = player
	elseif what == "Sieger" and field.King == player then
		field.King = nil
	else
		return
	end
	restart(run, field)
end

function Siege.Ask(run: any, player: Player, action: string, a: any, b: any, _: any)
	local field = fields[run]
	local siege, id = field.Siege, player.UserId
	if action == "Be" then
		be(run, field, player, a)
	elseif field.King == player then
		local at = Validate.Number(a, CONFIG.Home.X - FIELD, CONFIG.Home.X + FIELD)
			and Validate.Number(b, CONFIG.Home.Z - FIELD, CONFIG.Home.Z + FIELD)
		if action == "Slam" and at then
			SiegeSim.Slam(siege, a, b)
		elseif action == "Stomp" and at then
			SiegeSim.Stomp(siege, a, b)
		elseif action == "Face" and at then
			SiegeSim.Face(siege, a, b)
		elseif action == "Shake" then
			SiegeSim.Shake(siege)
		elseif action == "Swat" and Validate.Integer(a) and siege.Siegers[a] then
			SiegeSim.Swat(siege, a)
		end
	elseif action == "Go" and Validate.String(a, 12) then
		SiegeSim.Go(siege, id, if CONFIG.Nodes[a] then a else nil)
	elseif action == "Hold" then
		SiegeSim.Hold(siege, id, a == 1)
	elseif action == "Hammer" then
		SiegeSim.KeepHammering(siege, id, a == 1)
	elseif action == "Grab" then
		SiegeSim.Grab(siege, id)
	elseif action == "LetGo" then
		SiegeSim.LetGo(siege, id)
	elseif action == "Shout" then
		SiegeSim.Shout(siege, id)
	elseif action == "Order" and (a == "Auto" or a == "Climb" or a == "Draw") then
		siege.Order = a
	end
end

function Siege.Stop(run: any)
	for player in run.Players do
		if player.Parent == Players then
			letGo(run, player, true)
		end
	end
	fields[run] = nil
end

return Siege
