-- A pretend Roblox for the war's server (WAR.md): players, bodies and towns that remember what is done to them, and time that only
-- passes when told to. For war_run and war_modes: replace what is to be replaced, then Load().
local roblox = require("@lune/roblox")
local Loader = require("./roblox_loader")

local environment = Loader.Environment
local Vector3 = roblox.Vector3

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

local bodies, coins, towns = {}, {}, {}
local function newPlayer(id, name, x)
	local player = { UserId = id, Name = name, DisplayName = name, Parent = Players }
	local host = {
		FindFirstChildOfClass = function()
			return { Health = 100 }
		end,
	}
	bodies[player] = { Host = host, At = Vector3.new(x, 30, 0), Share = 1, Sitting = false }
	towns[id] = { TownId = id, MostPeople = 40 }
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
local Stage = { Services = {} }
local ModeService
function Stage.Load()
	ModeService = Loader.Require("src/server/Services/ModeService.luau")
	local given = {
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
				bodies[player].Held = scale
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
	for name, service in Stage.Services do
		given[name] = service
	end
	ModeService:Init(given)
	ModeService:Start()
	return ModeService
end

local function pass(seconds)
	for _ = 1, math.ceil(seconds / 0.1) do
		heartbeat.Fire(0.1)
	end
end

Stage.Sent = sent
Stage.Loader, Stage.Environment, Stage.Vector3, Stage.Players = Loader, environment, Vector3, Players
Stage.check, Stage.last, Stage.pass, Stage.newPlayer = check, last, pass, newPlayer
Stage.everybody, Stage.attributes, Stage.tried, Stage.warned = everybody, attributes, tried, warned
Stage.handlers, Stage.bodies, Stage.coins, Stage.towns, Stage.deep = handlers, bodies, coins, towns, deep
return Stage
