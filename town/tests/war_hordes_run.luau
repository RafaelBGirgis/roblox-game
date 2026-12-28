-- The mode Hordes on the server (WAR.md, HORDES.md): the real ModeService and the real server/Modes/Hordes with pretend bodies, a
-- pretend town and two players. A night begins, creatures climb, the town that breaks is a copy, and everything is back at the end.
--   lune run tests/war_hordes_run.luau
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
local attributes = {}
environment.workspace = {
	GetAttribute = function(_, name)
		return attributes[name]
	end,
	SetAttribute = function(_, name, value)
		attributes[name] = value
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

-- The ground is pretended
local built = 0
Loader.Replace("src/server/World/FieldBuilder.luau", {
	Build = function()
		built += 1
		return {
			BreakGate = function() end,
			Destroy = function()
				built -= 1
			end,
		}
	end,
})
local wanted = {}
Loader.Replace("src/shared/Meshes.luau", {
	Want = function(set)
		wanted[set] = true
	end,
	Get = function()
		return nil
	end,
})

local FieldConfig = Loader.Require("src/shared/Config/FieldConfig.luau")
local WarConfig = Loader.Require("src/shared/Config/WarConfig.luau")
local WarSim = Loader.Require("src/shared/Sim/WarSim.luau")
local Hordes = Loader.Require("src/shared/Config/Modes/Hordes.luau")
local HordesTown = Loader.Require("src/shared/Sim/War/HordesTown.luau")
local KingdomMaker = Loader.Require("src/shared/Sim/KingdomMaker.luau")
local ModeService = Loader.Require("src/server/Services/ModeService.luau")

local function dice(seed)
	return function()
		seed = (seed * 48271) % 2147483647
		return seed / 2147483647
	end
end
local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, one in value do
		copy[key] = deepCopy(one)
	end
	return copy
end

local bodies, coins, towns, fights, goods, touched = {}, {}, {}, {}, {}, 0
local ended = 0
local function newPlayer(id, name)
	local player = { UserId = id, Name = name, DisplayName = name, Parent = Players }
	local host = {
		FindFirstChildOfClass = function()
			return { Health = 100 }
		end,
		GetAttribute = function()
			return 12
		end,
	}
	bodies[player] = { Host = host, At = Vector3.new(500, 30, 0) }
	towns[id] = KingdomMaker.Rival(id, name, 30, dice(id + 3))
	table.insert(everybody, player)
	return player
end
ModeService:Init({
	BodyService = {
		GetHost = function(_, player)
			return bodies[player] and bodies[player].Host, 0
		end,
		BodyPosition = function(_, host)
			for _, body in bodies do
				if body.Host == host then
					return body.At
				end
			end
			return nil
		end,
		Look = function()
			return Vector3.new(0, 0, -1)
		end,
		SetSitting = function() end,
		SetSpeedShare = function() end,
		HoldScale = function(_, player, scale)
			bodies[player].Held = scale
		end,
		Teleport = function(_, player, frame)
			bodies[player].At = frame.Position
		end,
	},
	StateService = {
		Touch = function()
			touched += 1
		end,
	},
	TownService = {
		GetState = function(_, id)
			return towns[id]
		end,
		Pay = function(_, player, amount)
			coins[player] = (coins[player] or 0) + amount
		end,
		Deposit = function(_, player, won)
			goods[player] = won
		end,
		BeginBattle = function(_, player)
			fights[player] = deepCopy(towns[player.UserId])
			return fights[player]
		end,
		EndBattle = function(_, player)
			fights[player] = nil
			ended += 1
		end,
	},
})
ModeService:Start()

local function pass(seconds)
	for _ = 1, math.ceil(seconds / 0.2) do
		heartbeat.Fire(0.2)
	end
end
local function healths(state)
	local sum = 0
	for _, building in state.Buildings do
		sum += building.Health
	end
	return sum
end

local ann, ben = newPlayer(1, "Ann"), newPlayer(2, "Ben")
for id in towns do
	towns[id].MostPeople = 60
end
local whole = healths(towns[1])

handlers.ModeGo(ann, "Hordes")
local run = ModeService:Now()
check(run ~= nil and ModeService:IsIn(ann), "no night: " .. tostring(warned[1]))
check(wanted.DeepShared, "the creatures' sculptures are asked for")
local stand = Vector3.new(FieldConfig.Middle.X, 0, FieldConfig.Middle.Z) + Hordes.Stand
check((bodies[ann].At - stand).Magnitude < 60, "the golem stands before the mine")
check(built == 1 and run.IsNight and bodies[ann].Held == Hordes.Field.Golem, "a battlefield at night")
check(fights[ann] ~= nil, "a copy of the town fights")
handlers.ModeGo(ben, "Hordes")
check(ModeService:IsIn(ben), "a friend helps")

-- Who runs away is brought back
bodies[ben].At = Vector3.new(2000, 30, 0)
pass(Hordes.AwaySeconds + 1)
check((bodies[ben].At - stand).Magnitude < 80, "the golem was brought back")
handlers.ModeLeave(ben)
check(fights[ben] == nil and ModeService:Now() == run, "who leaves has their own town back")

-- Nobody defends: they come, climb and take the gemstone
local aboard, kinds, dents = 0, {}, 0
for _ = 1, 2000 do
	pass(0.2)
	for _, one in sent do
		if one.Name == "ModeTold" and one.Player == ann then
			for _, town in one.Args[1].Towns do
				aboard = math.max(aboard, #HordesTown.Read(town.On))
			end
			for _, event in one.Args[1].Events do
				kinds[event.Kind] = (kinds[event.Kind] or 0) + 1
			end
		end
	end
	if fights[ann] then
		dents = math.max(dents, whole - healths(fights[ann]))
	end
	local over = last("WarResult", ann)
	table.clear(sent)
	if over then
		check(over[1].Won == false, "a night that nobody defends is lost")
		break
	end
	if ModeService:Now() then
		local info = run.Info
		check(info.Phase and info.Left and info.Waves == #Hordes.Waves, "what the screen needs")
	end
end
check(ModeService:Now() == nil, "the night ends")
check(#warned == 0, tostring(warned[1]))
check(aboard > 3, `{aboard} aboard`)
check(kinds.Wave and kinds.Out and kinds.Up and kinds.Held and kinds.Fallen and kinds.Lost, "events")
check(healths(towns[1]) == whole, "the town itself is whole")
check(fights[ann] == nil and ended == 2, "the fights are over")
check(bodies[ann].At.X == 500 and bodies[ann].Held == nil and built == 0, "and the golem where it was")

-- Won: every creature is struck down as it comes
handlers.ModeGo(ann, "Hordes")
run = ModeService:Now()
check(run ~= nil, "a second night")
for _ = 1, 3000 do
	pass(0.2)
	if ModeService:Now() == nil then
		break
	end
	for id, squad in run.War.Squads do
		if squad.Side < 0 then
			WarSim.HurtSquad(run.War, id, 1e6, 1)
		end
	end
	for id, body in run.War.Bodies do
		if body.Side < 0 then
			WarSim.HurtBody(run.War, id, 1e6, 1)
		end
	end
end
check(ModeService:Now() == nil and last("WarResult", ann)[1].Won == true, "a night that is won")
check(coins[ann] > 0 and goods[ann].Gems >= 1, "is paid")
check(#warned == 0, tostring(warned[1]))
handlers.ModeGo(ann, "Hordes")
check(ModeService:Now() ~= nil, "a third night")
pass(1)
check(ModeService:Now().Info.Level == 2, "the next night is harder")
check(WarConfig.Most.Squads > Hordes.MostPacks, "room for the players' squads")
handlers.ModeLeave(ann)
check(ModeService:Now() == nil and fights[ann] == nil, "leaving ends it")
print("war_hordes_run: ok")
