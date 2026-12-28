-- The caravan war on the real server (CARAVANS.md): ModeService, WarSim and server/Modes/Caravans with pretend bodies. Whole wars
-- against the Tollmaster, with a player who only sends wagons and one who leads the squads as well; then two players.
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
local heartbeat, tried = signal(), signal()
environment.task = {
	spawn = function(fn)
		fn()
	end,
}
local attributes = {}
environment.workspace = {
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
ModeService:Init({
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
})
ModeService:Start()

local function pass(seconds)
	for _ = 1, math.ceil(seconds / 0.1) do
		heartbeat.Fire(0.1)
	end
end

local ann, ben, cat = newPlayer(1, "Ann", 0), newPlayer(2, "Ben", 100), newPlayer(3, "Cat", 200)


local Land = Loader.Require("src/shared/World/Land.luau")
local Caravans = Loader.Require("src/shared/Sim/War/Caravans.luau")
local Config = Loader.Require("src/shared/Config/Modes/Caravans.luau")

local function infoSide(run, id)
	for _, side in run.Info.Sides do
		if side.Id == id then
			return side
		end
	end
	return nil
end

-- The state of the rules, as far as clients know it: enough for the captain to think for a player
local function guess(run)
	local state = Caravans.New()
	state.Clock = run.Info.Clock
	for _, side in run.Info.Sides do
		local markets = {}
		for index, offer in side.Offers do
			markets[index] = offer.Realm
		end
		local one = Caravans.Join(state, side.Id, side.Name, side.X, side.Z, markets)
		one.Gold, one.ReadyAt = side.Gold, math.huge -- it sends by the remote
	end
	for _, convoy in run.Info.Convoys do
		local copy = table.clone(convoy)
		copy.HeldUntil, copy.Wait, copy.Pace = if convoy.Held then math.huge else 0, 4, Config.Pace
		copy.Wagons = {}
		for index, wagon in convoy.Wagons do
			copy.Wagons[index] = { Id = wagon.Id, Gold = convoy.Gold }
		end
		table.insert(state.Convoys, copy)
	end
	for _, sack in run.Info.Sacks do
		table.insert(state.Sacks, sack)
	end
	return state
end

local function lead(run, player)
	local squads = {}
	for id, squad in run.War.Squads do
		if squad.Side == player.UserId then
			table.insert(squads, { Id = id, Side = squad.Side, X = squad.X, Z = squad.Z })
		end
	end
	local bodyOfWagon = {}
	for _, convoy in run.Info.Convoys do
		for _, wagon in convoy.Wagons do
			bodyOfWagon[wagon.Id] = wagon.Body
		end
	end
	for _, wish in Caravans.Think(guess(run), player.UserId, squads, 24) do
		local prey, ward = wish.Attack and bodyOfWagon[wish.Attack], wish.Guard and bodyOfWagon[wish.Guard]
		if prey then
			handlers.WarOrder(player, "Attack", { wish.Squad }, nil, nil, "Body", prey)
		elseif ward then
			handlers.WarOrder(player, "Defend", { wish.Squad }, nil, nil, "Body", ward)
		else
			handlers.WarOrder(player, "Move", { wish.Squad }, wish.X, wish.Z)
		end
	end
	for _, kind in { "Spears", "Climbers", "Archers" } do
		handlers.WarRecruit(player, kind)
	end
end

local function look(run)
	local wagons = 0
	for _, body in run.War.Bodies do
		check(body.X == body.X and Land.WaterAt(body.X, body.Z) == nil or Land.RoadAt(body.X, body.Z), "a body in the water")
		wagons += if body.Kind == "Wagon" then 1 else 0
	end
	local meant = 0
	for _, convoy in run.Info.Convoys do
		check(#convoy.Wagons > 0, "a convoy without wagons")
		for _, wagon in convoy.Wagons do
			meant += if wagon.Body then 1 else 0
			check(convoy.Leg == "Market" or run.War.Bodies[wagon.Body] ~= nil, "a wagon without a body")
		end
	end
	check(wagons == meant, `{wagons} wagon bodies for {meant} wagons`)
end

-- One war to its end. `led`: who leads their squads
local function play(name, players, led)
	for _, player in players do
		handlers.ModeGo(player, "Caravans")
		check(ModeService:IsIn(player), `{player.Name} is not in: {warned[1]}`)
	end
	local run = ModeService:Now()
	local before = {}
	for _, player in players do
		before[player] = coins[player] or 0
	end
	pass(0.5)
	check(#run.Info.Sides == 2, "somebody to play against")
	local at = bodies[players[1]].At
	check((Vector3.new(at.X, 0, at.Z) - Vector3.new(Config.Depots[1][1], 0, Config.Depots[1][2])).Magnitude <= Config.ComeWithin, "at the depot")
	local worst, lost, robbed = 0, 0, 0
	while ModeService:Now() == run do
		for _, player in players do
			local side = infoSide(run, player.UserId)
			handlers.ModeAsk(player, "Send", side.Offers[(math.floor(run.Clock) // 20) % 2 + 1].Realm)
			if table.find(led, player) then
				lead(run, player)
			end
		end
		look(run)
		local begun = os.clock()
		pass(2)
		worst = math.max(worst, (os.clock() - begun) / 10)
	end
	check(#warned == 0, tostring(warned[1]))
	local result = last("WarResult", players[1])[1]
	for _, entry in sent do
		if entry.Name == "WarSay" and entry.Player == players[1] then
			lost += if string.find(entry.Args[1], "You lost a wagon") then 1 else 0
			robbed += if string.find(entry.Args[1], "You took") then 1 else 0
		end
	end
	print(`  {name}: {math.floor(run.Clock)} s, {result.Title}. {string.gsub(result.Text, "\n", "; ")}. {lost} wagons lost, {robbed} sacks robbed, {math.round(worst * 100000) / 100} ms a step at worst`)
	for _, player in players do
		check(coins[player] - before[player] == last("WarResult", player)[1].Coins, "the coins")
	end
	table.clear(sent)
	return result, run, lost, robbed
end

local ann, ben = newPlayer(1, "Ann", 0), newPlayer(2, "Ben", 3000)

local _, run, lost = play("only sends", { ann }, {})
check(lost > 0, "the Tollmaster never robs anybody")
check(run.Clock > 180, "over too soon")
local _, _, _, robbed = play("sends and leads", { ann }, { ann })
check(robbed > 0, "raids bring nothing")
play("two players", { ann, ben }, { ann, ben })
check(math.abs(bodies[ben].At.X - 3000) < 1, "Ben is back where they were")

-- Nonsense, and leaving
handlers.ModeGo(ann, "Caravans")
handlers.ModeGo(ben, "Caravans")
run = ModeService:Now()
pass(1)
handlers.ModeAsk(ann, "Send", "Rustgate")
handlers.ModeAsk(ann, "Send", 5)
handlers.ModeAsk(ann, "Steal", "Harrowmead")
check(#run.Info.Convoys == 0, "nonsense sent wagons")
handlers.ModeAsk(ben, "Send", "Harrowmead")
check(#run.Info.Convoys == 1, "Ben's wagons")
handlers.ModeLeave(ben)
pass(1)
check(infoSide(run, 2) == nil, "Ben is gone")
check(#run.Info.Sides == 2, "the Tollmaster comes when one is alone")
look(run)
handlers.ModeLeave(ann)
check(ModeService:Now() == nil and #warned == 0, "over: " .. tostring(warned[1]))
print("war_caravans_run: ok")
