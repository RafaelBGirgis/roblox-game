-- The caravan war on the real server (CARAVANS.md): ModeService, WarSim and server/Modes/Caravans with pretend bodies and ground.
-- Whole wars against the Tollmaster, map and raids: a player who only sends wagons, and one who raids; then two players.
--   lune run tests/war_caravans_run.luau
local roblox = require("@lune/roblox")
local Loader = require("./roblox_loader")

local environment = Loader.Environment
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local function check(value, text)
	if not value then
		error(text, 2)
	end
end
local function signal()
	local list = {}
	return {
		Connect = function(_, fn)
			table.insert(list, fn)
		end,
		Fire = function(...)
			for _, fn in list do
				fn(...)
			end
		end,
	}
end

local everybody = {}
local Players = { PlayerAdded = signal(), PlayerRemoving = signal() }
function Players.GetPlayers()
	return table.clone(everybody)
end
function Players.GetPlayerByUserId(_, id)
	for _, player in everybody do
		if player.UserId == id then
			return player
		end
	end
	return nil
end
local heartbeat, tried = signal(), signal()
environment.task = {
	spawn = function(fn)
		fn()
	end,
}
local attributes = {}
environment.workspace = {
	SetAttribute = function(_, name, value)
		attributes[name] = value
	end,
	GetAttribute = function(_, name)
		return attributes[name]
	end,
	GetAttributeChangedSignal = function()
		return tried
	end,
}
local service = environment.game.GetService
environment.game = setmetatable({
	GetService = function(self, name)
		if name == "Players" then
			return Players
		elseif name == "RunService" then
			return {
				Heartbeat = heartbeat,
				IsStudio = function()
					return true
				end,
				IsServer = function()
					return true
				end,
			}
		end
		return service(self, name)
	end,
}, { __index = environment.game })
environment.Random = {
	new = function()
		return {
			NextNumber = function()
				return 0.5
			end,
		}
	end,
}
environment.debug = {
	traceback = function()
		return ""
	end,
}
environment.xpcall, environment.pcall = xpcall, pcall
local warned = {}
environment.warn = function(text)
	table.insert(warned, text)
end
environment.Instance = {
	new = function()
		return {
			Destroy = function(self)
				self.Gone = true
			end,
		}
	end,
}

local handlers, sent = {}, {}
Loader.Replace("src/shared/Remotes.luau", {
	OnServerEvent = function(name, fn)
		handlers[name] = fn
	end,
	FireClient = function(name, player, ...)
		table.insert(sent, { Name = name, Player = player, Args = { ... } })
	end,
})
local function last(name, player)
	for index = #sent, 1, -1 do
		if sent[index].Name == name and sent[index].Player == player then
			return sent[index].Args
		end
	end
	return nil
end

local WarConfig = Loader.Require("src/shared/Config/WarConfig.luau")
local WarSim = Loader.Require("src/shared/Sim/WarSim.luau")
local WarView = Loader.Require("src/shared/WarView.luau")

local Captain = Loader.Require("src/shared/Sim/War/Captain.luau")

local ground = { Made = 0, There = 0 }
Loader.Replace("src/server/World/FieldBuilder.luau", {
	Build = function()
		ground.Made += 1
		ground.There += 1
		return {
			BreakGate = function() end,
			Destroy = function()
				ground.There -= 1
			end,
		}
	end,
})
-- The computer's golem without its stones: the same body in the war, led by the same mind
local lords = 0
Loader.Replace("src/server/War/LordGolem.luau", {
	New = function(run, team, place, numbers)
		local start = place or run.Field.Starts[team]
		lords += 1
		local war = run.War
		local side = WarSim.WildId(war)
		WarSim.AddSide(war, side, { Name = numbers.Name, Team = team, Color = "Red" })
		local body = WarSim.AddBody(war, {
			Side = side,
			Kind = "Golem",
			Name = numbers.Name,
			X = start.X,
			Z = start.Z,
			Radius = WarConfig.Golem.Radius,
			Health = numbers.Health,
		})
		WarSim.SetTroops(war, side, numbers.Troops)
		local mind, ready = Captain.New(war, side, body.Id, numbers.Captain), {}
		return {
			Side = side,
			Body = body,
			Step = function(dt)
				local blow = Captain.Step(war, mind, ready)
				if blow then
					run.Services.ModeService:Strike(body.Id, blow.Move, blow.X, blow.Z, ready)
				end
				local dx, dz = mind.GoX - body.X, mind.GoZ - body.Z
				local far = math.sqrt(dx * dx + dz * dz)
				if far > 6 and not body.Down then
					local go = math.min(1, numbers.Captain.Speed * dt / far)
					WarSim.MoveBody(war, body.Id, body.X + dx * go, body.Z + dz * go)
				end
			end,
			Destroy = function()
				lords -= 1
				WarSim.RemoveSide(war, side)
			end,
		}
	end,
})

local ModeService = Loader.Require("src/server/Services/ModeService.luau")

local bodies, coins, towns = {}, {}, {}
local function newPlayer(id, name, x)
	local player = { UserId = id, Name = name, DisplayName = name, Parent = Players }
	local host = {
		FindFirstChildOfClass = function()
			return { Health = 100 }
		end,
	}
	bodies[player] = { Host = host, At = Vector3.new(x, 30, 0), Share = 1, Sitting = false }
	towns[id] = { TownId = id, MostPeople = 400, Totals = {} }
	table.insert(everybody, player)
	return player
end
local function bodyOf(host)
	for _, body in bodies do
		if body.Host == host then
			return body
		end
	end
	return nil
end
local deep = {}
local loaded = {
	BodyService = {
		GetHost = function(_, player)
			return bodies[player] and bodies[player].Host, 0
		end,
		BodyPosition = function(_, host)
			return bodyOf(host).At
		end,
		Look = function()
			return Vector3.new(0, 0, -1)
		end,
		SetSitting = function(_, player, on)
			bodies[player].Sitting = on
		end,
		SetSpeedShare = function(_, player, share)
			bodies[player].Share = share
		end,
		HoldScale = function(_, player, scale)
			bodies[player].Scale = scale
		end,
		Teleport = function(_, player, frame)
			bodies[player].At = frame.Position
		end,
	},
	TownService = {
		GetState = function(_, id)
			return towns[id]
		end,
		Pay = function(_, player, amount)
			coins[player] = (coins[player] or 0) + amount
		end,
		Deposit = function() end,
	},
	DeepService = {
		IsDeep = function(_, player)
			return deep[player] == true
		end,
	},
	ModeService = ModeService,
}
ModeService:Init(loaded)
ModeService:Start()

local function pass(seconds)
	for _ = 1, math.ceil(seconds / 0.1) do
		heartbeat.Fire(0.1)
	end
end

local Config = Loader.Require("src/shared/Config/Modes/Caravans.luau")
local FieldConfig = Loader.Require("src/shared/Config/FieldConfig.luau")

local function teamOf(run, player)
	for _, band in run.Info.Bands do
		if band.Id == player.UserId then
			return band.Team
		end
	end
	return nil
end

-- What somebody does who raids: taps the nearest foreign wagons on the map, and in a fight charges and strikes with the golem
local function lead(run, player)
	local team = teamOf(run, player)
	if run.Field == nil then
		local own = run.Board.Tokens[`Band{player.UserId}`]
		local best, least = nil, math.huge
		for id, token in run.Board.Tokens do
			if string.find(id, "^Convoy") and token.Color ~= own.Color then
				local far = (token.X - own.X) ^ 2 + (token.Z - own.Z) ^ 2
				if far < least then
					best, least = id, far
				end
			end
		end
		if best and own.Men >= 3 then
			handlers.WarTap(player, best, 0, 0)
		end
		return
	end
	local squads = {}
	for id, squad in run.War.Squads do
		if squad.Side == player.UserId then
			table.insert(squads, id)
		end
	end
	if #squads > 0 then
		handlers.WarOrder(player, "Charge", squads)
	end
	for _, kind in { "Spears", "Climbers", "Archers" } do
		handlers.WarRecruit(player, kind)
	end
	local raid = run.Info.Raid
	local x, z
	if raid and raid.Sacks[1] then
		x, z = run.Field.X + raid.Sacks[1].X, run.Field.Z + raid.Sacks[1].Z
	elseif raid and raid.Wagons[1] then
		local body = run.War.Bodies[raid.Wagons[1].Body]
		x, z = body.X, body.Z
	end
	local golem = run.GolemOf(player)
	if x and golem and not golem.Down then
		local at = bodies[player].At
		local dx, dz = x - at.X, z - at.Z
		local far = math.max(1, math.sqrt(dx * dx + dz * dz))
		local go = math.min(1, 28 * 0.5 / far)
		bodies[player].At = Vector3.new(at.X + dx * go, at.Y, at.Z + dz * go)
		if raid.Raider == team then
			handlers.WarMove(player, "Stomp", at.X, at.Z)
		end
		handlers.WarMove(player, "Throw", x, z)
	end
end

local function look(run)
	local raid = run.Info.Raid
	if run.Field == nil then
		check(raid == nil, "a raid on the map")
		check(next(run.War.Squads) == nil, "squads without a field")
		check(ground.There == 0 and lords == 0, "the field is still there")
		return
	end
	check(ground.There == 1, `{ground.There} fields`)
	check(raid ~= nil, "a field without a raid")
	local wagons = 0
	for _, body in run.War.Bodies do
		wagons += if body.Kind == "Wagon" then 1 else 0
		check(math.abs(body.X - run.Field.X) <= run.Field.Radius + 1, "a body off the field")
	end
	check(wagons == #raid.Wagons, `{wagons} wagon bodies for {#raid.Wagons} wagons`)
	for _, wagon in raid.Wagons do
		check(run.War.Bodies[wagon.Body], "a wagon without a body")
	end
end

-- One war to its end. `led`: who raids
local function play(name, players, led)
	for _, player in players do
		handlers.ModeGo(player, "Caravans")
		check(ModeService:IsIn(player), `{player.Name} is not in: {warned[1]}`)
	end
	local run = ModeService:Now()
	local before, homes = {}, {}
	for _, player in players do
		before[player], homes[player] = coins[player] or 0, bodies[player].At
	end
	pass(0.5)
	local worst, fights, onMap, fighting = 0, run.Fight, 0, 0
	while ModeService:Now() == run do
		for _, player in players do
			local offers = run.Info.Teams[teamOf(run, player)].Offers
			handlers.ModeAsk(player, "Send", offers[(math.floor(run.Clock) // 20) % 2 + 1].Realm)
			if table.find(led, player) then
				lead(run, player)
			end
		end
		look(run)
		if run.Field then
			fighting += 0.5
		else
			onMap += 0.5
		end
		local begun = os.clock()
		pass(0.5)
		worst = math.max(worst, (os.clock() - begun) / 2.5)
		check(run.Clock < 3600, "never ends")
	end
	check(#warned == 0, tostring(warned[1]))
	check(ground.There == 0 and lords == 0, "something is left of the field")
	fights = run.Fight - fights
	local result = last("WarResult", players[1])[1]
	print(
		`  {name}: {onMap} s on the map, {fights} raids of {if fights > 0 then math.floor(fighting / fights) else 0} s. {result.Title}. {string.gsub(
			result.Text,
			"\n",
			"; "
		)}. {math.round(worst * 100000) / 100} ms a step at worst`
	)
	for _, player in players do
		check(coins[player] - before[player] == last("WarResult", player)[1].Coins, "the coins")
		check(math.abs(bodies[player].At.X - homes[player].X) < 5, "not back home")
		check(bodies[player].Scale == nil, "still the size of the field")
	end
	table.clear(sent)
	return result, run, fights
end

local ann, ben = newPlayer(1, "Ann", 0), newPlayer(2, "Ben", 3000)

local idle, run = play("only sends", { ann }, {})
check(not idle.Won, "one who never raids wins")
check(run.Info.Teams[1].Lost ~= 0, "the Tollmaster never robs anybody")
local won, _, fights = play("sends and raids", { ann }, { ann })
check(fights >= 1, "no raids")
check(won.Won, "a player who raids loses")
play("two players", { ann, ben }, { ann, ben })

-- Nonsense, joining in the middle of a raid, and leaving
handlers.ModeGo(ann, "Caravans")
run = ModeService:Now()
pass(1)
handlers.ModeAsk(ann, "Send", "Rustgate")
handlers.ModeAsk(ann, "Send", 5)
handlers.ModeAsk(ann, "Steal", "Harrowmead")
handlers.WarTap(ann, "Convoy99", 0, 0)
handlers.WarTap(ann, nil, 0 / 0, 0)
check(run.Info.Teams[1].Out == 0, "nonsense sent wagons")
handlers.ModeAsk(ann, "Send", "Harrowmead")
check(run.Info.Teams[1].Out == 1, "Ann's wagons")
while run.Field == nil do
	handlers.ModeAsk(ann, "Send", "Hoarhold")
	lead(run, ann)
	pass(0.5)
	check(run.Clock < 600, "no raid")
end
check(bodies[ann].At.X < FieldConfig.Middle.X, "team 1 begins in the west")
check(bodies[ann].Scale == FieldConfig.Golem, "the size of the field")
handlers.ModeGo(ben, "Caravans")
check(ModeService:IsIn(ben) and teamOf(run, ben) == 2, "Ben joins the others")
check(run.GolemOf(ben) ~= nil, "Ben's golem is on the field")
pass(1)
look(run)
handlers.ModeLeave(ben)
pass(1)
check(teamOf(run, ben) == nil, "Ben is gone")
check(#run.Info.Bands == 2, "the Tollmaster is back")
handlers.ModeLeave(ann)
check(ModeService:Now() == nil and #warned == 0, "over: " .. tostring(warned[1]))
check(ground.There == 0 and lords == 0, "the field is still there")
print("war_caravans_run: ok")
