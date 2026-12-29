-- The golem siege on the server (WAR.md): the real ModeService and the real server/Modes/Siege with pretend bodies. One player climbs
-- and hammers, falls, becomes the colossus, somebody else joins, and everybody comes home as they were. Then the places on the
-- stone, with real frames: they stay on the body in every pose.
--   lune run tests/war_siege_run.luau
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
				return math.random()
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

local fields = 0
Loader.Replace("src/server/World/FieldBuilder.luau", {
	Build = function()
		fields += 1
		return {
			Destroy = function()
				fields -= 1
			end,
		}
	end,
})
Loader.Replace("src/shared/Meshes.luau", { Want = function() end })
local WarSim = Loader.Require("src/shared/Sim/WarSim.luau")
local ModeService = Loader.Require("src/server/Services/ModeService.luau")

local bodies, coins, towns = {}, {}, {}
local function newPlayer(id, name, x)
	local player = { UserId = id, Name = name, DisplayName = name, Parent = Players }
	local host = {
		PrimaryPart = { Anchored = false, Position = Vector3.new(x, 30, 0) },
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
ModeService:Init({
	BodyService = {
		GetHost = function(_, player)
			return bodies[player] and bodies[player].Host, 0
		end,
		BodyPosition = function(_, host)
			return host.PrimaryPart.Position
		end,
		Look = function()
			return Vector3.new(0, 0, -1)
		end,
		SetSitting = function(_, player, on)
			bodies[player].Sitting = on
		end,
		HoldScale = function(_, player, scale)
			bodies[player].Scale = scale
		end,
		SetSpeedShare = function(_, player, share)
			bodies[player].Share = share
		end,
		Teleport = function(_, player, frame)
			local part = bodies[player].Host.PrimaryPart
			part.Position, part.Anchored = frame.Position, false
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

local CONFIG = Loader.Require("src/shared/Config/Modes/Siege.luau")
local Colossus = Loader.Require("src/shared/Colossus.luau")
local SiegeSim = Loader.Require("src/shared/Sim/War/SiegeSim.luau")
local newSiege = SiegeSim.New
SiegeSim.New = function(...)
	SiegeSim.Last = newSiege(...)
	return SiegeSim.Last
end
local ann, ben = newPlayer(1, "Ann", 900), newPlayer(2, "Ben", 950)
local function part(player)
	return bodies[player].Host.PrimaryPart
end
local function told(player)
	return last("ModeTold", player)[1]
end
local function shown(player)
	for _, one in told(player).State.Siegers do
		if one.Id == player.UserId then
			return one
		end
	end
	return nil
end

handlers.ModeGo(ann, "Siege")
local run = ModeService:Now()
check(run ~= nil, "no siege: " .. tostring(warned[1]))
check(bodies[ann].Scale == CONFIG.SiegerScale, `size {bodies[ann].Scale}: {warned[1]}`)
check(fields == 1 and math.abs(part(ann).Position.X - CONFIG.Home.X) < CONFIG.Flat, "on a battlefield of its own")
local begun = part(ann).Position
check(
	math.abs(math.sqrt((begun.X - CONFIG.Home.X) ^ 2 + (begun.Z - CONFIG.Home.Z) ^ 2) - CONFIG.Camp) < 1,
	"at the camp"
)
pass(12)
check(#told(ann).State.Siegers == 3, "computer players fill the empty places")
check(shown(ann).State == "Ground" and WarSim.CountSquads(run.War, 1) == 3, "a sieger with soldiers")

-- Takes hold of a leg, wherever it stands by then
local function grab()
	for _ = 1, 40 do
		local x, z = SiegeSim.HoldAt({ Giant = told(ann).State.Giant }, "FootR")
		if shown(ann).State == "Ground" then
			part(ann).Position = Vector3.new(x, 30, z)
			pass(0.2)
			handlers.ModeAsk(ann, "Grab")
		end
		pass(0.2)
		if shown(ann).State == "Climb" then
			return true
		end
	end
	return false
end
handlers.ModeAsk(ann, "Grab")
pass(0.2)
check(shown(ann).State == "Ground", "nobody takes hold from the camp")
check(grab(), "takes hold of a foot")
check(part(ann).Anchored, "a climber's golem is held")
handlers.ModeAsk(ann, "Go", "Crown")
handlers.ModeAsk(ann, "Go", 5)
handlers.ModeAsk(ann, "Go", "Nonsense")
pass(0.2)
check(shown(ann).Toward == nil, "only to a place beside")
handlers.ModeAsk(ann, "Go", "KneeR")
pass(0.6)
check(shown(ann).State ~= "Climb" or shown(ann).Share > 0, "climbs")
for _, squad in run.War.Squads do
	check(squad.Side ~= 1 or squad.Order.Body == nil and squad.Order.X ~= nil, "soldiers wait out of reach")
end
if shown(ann).State == "Climb" then
	handlers.ModeAsk(ann, "LetGo")
	pass(0.4)
	check(shown(ann).State == "Ground" and not part(ann).Anchored, "let go, and free")
end

-- Their golem changes sides: the soldiers go round it, not between its feet
do
	local function nearest(): number
		local least, giant = math.huge, told(ann).State.Giant
		for _, squad in run.War.Squads do
			if squad.Side == 1 then
				least = math.min(least, math.sqrt((squad.X - giant.X) ^ 2 + (squad.Z - giant.Z) ^ 2))
			end
		end
		return least
	end
	local function stand(side: number)
		local giant = told(ann).State.Giant
		part(ann).Position = Vector3.new(giant.X + side * 60, 30, giant.Z)
	end
	if shown(ann).State == "Ground" then
		stand(-1)
		pass(16)
		local before = nearest()
		stand(1)
		local least = math.huge
		for _ = 1, 160 do
			pass(0.1)
			least = math.min(least, nearest())
		end
		check(before == math.huge or least > 90, `soldiers crossed at {least} studs, from {before}`)
		print(`soldiers round it: {before} studs before, {least} at the nearest`)
	end
end

-- Ropes: a place that soldiers take is a held rope
local held = run.War.Places.RopeNorth
held.Owner = 1
pass(0.4)
check(told(ann).State.Ropes >= 1, "a held rope counts")

-- A charge: they wait out of reach while all ropes are held, and run for one that is torn out
do
	local ids = {}
	for id, squad in run.War.Squads do
		if squad.Side == 1 then
			table.insert(ids, id)
		end
	end
	local function hold()
		for _, place in run.War.Places do
			place.Owner = 1
		end
	end
	check(#ids > 0 and WarSim.Order(run.War, 1, ids, { Do = "Charge" }) == #ids, "nobody charges")
	for _ = 1, 40 do
		hold()
		pass(0.4)
	end
	local giant = told(ann).State.Giant
	for _, id in ids do
		local squad = run.War.Squads[id]
		if squad then
			local far = math.sqrt((squad.X - giant.X) ^ 2 + (squad.Z - giant.Z) ^ 2)
			check(far > CONFIG.SquadsWait - 25, `a squad waits {far} studs from it`)
			check(squad.Order.Do == "Charge", "they forget to charge")
		end
	end
	held.Owner = 0
	pass(0.4)
	local gone = 0
	for _, id in ids do
		gone += if run.War.Squads[id] and run.War.Squads[id].Toward == held.Id then 1 else 0
	end
	check(gone > 0 or held.Owner == 1, "nobody runs for a rope that was torn out")
end

-- As the colossus
handlers.ModeAsk(ann, "Be", "King")
pass(0.4)
check(
	told(ann).King == 1 and shown(ann) == nil and #told(ann).State.Siegers == 3,
	"the player is the colossus, three others come"
)
check(part(ann).Anchored, "their golem waits")
check(told(ann).State.Clock < 2, "from the beginning")
handlers.ModeAsk(ann, "Slam", 0 / 0, 0)
handlers.ModeAsk(ann, "Slam", 1e9, 0)
handlers.ModeAsk(ann, "Slam", "x", 0)
pass(3.5)
check(told(ann).State.Giant.Act == nil, "it does nothing by itself")
handlers.ModeAsk(ann, "Slam", CONFIG.Home.X, CONFIG.Home.Z - 80)
pass(0.4)
check(told(ann).State.Giant.Act.Move == "Slam", "a player's fist")
handlers.ModeAsk(ann, "Swat", 99)
handlers.ModeAsk(ann, "Shake")
pass(0.4)
check(told(ann).State.Giant.Act.Move == "Slam", "one move at a time")
pass(20)
local mates = 0
for _, squad in run.War.Squads do
	mates += if squad.Side ~= 1 then 1 else 0
end
check(mates > 0, "soldiers pull the ropes against a player")

-- Somebody joins, and is a sieger
handlers.ModeGo(ben, "Siege")
pass(0.4)
check(shown(ben) ~= nil and #told(ben).State.Siegers == 3, "a player takes a computer player's place")
handlers.ModeAsk(ben, "Be", "King")
pass(0.4)
check(told(ben).King == 1, "there is only one colossus")
handlers.ModeLeave(ann)
pass(0.4)
check(told(ben).King == nil and ModeService:Now() == run, "the siege goes on without them")
check(bodies[ann].Scale == nil and math.abs(part(ann).Position.X - 900) < 0.1, "home as before")

-- To its end, whatever that is
for _ = 1, 60 do
	pass(10)
	if ModeService:Now() == nil then
		break
	end
end
check(ModeService:Now() == nil, "a siege ends")
check(last("WarResult", ben) ~= nil and bodies[ben].Scale == nil and not part(ben).Anchored, "with a result, and home")
check(fields == 0, "the battlefield is gone")
check(#warned == 0, tostring(warned[1]))

-- Away while climbing: by the key, when the time is over and with a win. Home every time, free, and as before
local Place = Loader.Require("src/client/Modes/Siege/Place.luau")
for _, way in { "key", "time", "win" } do
	part(ann).Position = Vector3.new(900, 30, 0)
	handlers.ModeGo(ann, "Siege")
	pass(1)
	local on = SiegeSim.Last
	local caught = false
	for _ = 1, 20 do
		caught = grab()
		if caught then
			break
		end
	end
	check(caught and on ~= nil, way .. ": climbs")
	if way == "key" then
		handlers.ModeLeave(ann)
	else
		if way == "time" then
			on.Clock = CONFIG.Seconds
		else
			for stone in CONFIG.Stones do
				on.Giant.Stones[stone] = if stone == "Crown" then 5 else 0
			end
			on.Siegers[1].Spot, on.Siegers[1].Toward = SiegeSim.SpotOf("Crown"), nil
			handlers.ModeAsk(ann, "Hammer", 1)
		end
		pass(0.4)
		check(shown(ann).State == "Climb", way .. ": still up there")
		pass(CONFIG.EndAfter + 8)
	end
	check(ModeService:Now() == nil, `{way}: over`)
	check(math.abs(part(ann).Position.X - 900) < 0.1 and not part(ann).Anchored, way .. ": home and free")
	check(bodies[ann].Scale == nil and bodies[ann].Share == 1, way .. ": as before")
end
-- The player's own machine meanwhile: the golem is moved before the message that the siege is over has come
do
	local held = Place.New()
	local stone = Vector3.new(CONFIG.Home.X + 20, 90, CONFIG.Home.Z)
	local at, now = Vector3.new(stone.X, 30, stone.Z), 0
	local function frame(goal)
		now += 1 / 60
		if Place.May(held, at, now) then
			at = goal
			held.Wrote = at
		end
	end
	for step = 1, 60 do
		frame(stone + Vector3.new(0, step * 0.15, 0))
		check(at.Y > 80, "drawn on the stone")
	end
	at = Vector3.new(stone.X + 60, 30, stone.Z) -- down to the ground
	for _ = 1, 20 do
		frame(stone)
	end
	check(at.Y == 30, "the server put it on the ground, and there it stays")
	Place.Let(held)
	frame(stone)
	check(at.Y > 80, "climbs again")
	at = Vector3.new(900, 30, 0)
	for _ = 1, 300 do
		frame(stone)
	end
	check(at.X == 900, "home, and there it stays")
end
check(#warned == 0, tostring(warned[1]))

-- The places on the stone go along with the body, and no pose has a hole in it
local Surface = Loader.Require("src/client/Modes/Siege/Surface.luau")
local WAYS = Loader.Require("src/shared/Config/Modes/SiegeRoutes.luau")
local function look(posture, what)
	local frames = Colossus.Place(Colossus.Frames(posture), CFrame.new(10, 5, 20), CONFIG.Scale)
	for _, frame in frames do
		check(frame.X == frame.X and frame.Position.Magnitude < 1000, what .. ": a part is lost")
	end
	for index in WAYS do
		for step = 0, 10 do
			local at, out = Surface.At(frames, index, step / 10, CONFIG.Scale)
			check(at.X == at.X and math.abs(out.Magnitude - 1) < 1e-3, what .. ": a hold is lost")
			local cling = Surface.Cling(at, out, CONFIG.SiegerScale, Vector3.new(0, 0, -1))
			check(cling.X == cling.X, what .. ": a climber is lost")
		end
	end
end
local base = { Walked = 0, Pace = 0, Time = 1 }
look(Colossus.Posture(base, nil, 0), "standing")
for move in Colossus.Moves do
	local act = { Move = move, Side = "Right", At = Vector3.new(0.5, if move == "Swat" then 3 else 0, -2) }
	for step = 0, 20 do
		look(Colossus.Posture(base, act, Colossus.Length(act) * step / 20), move)
	end
end
for step = 0, 10 do
	look(Colossus.Posture({ Walked = step, Pace = 1, Time = 1, Kneel = step / 10 }, nil, 0), "kneeling")
	look(Colossus.Posture({ Walked = 0, Pace = 0, Time = 1, Fallen = step / 10 }, nil, 0), "falling")
	look(Colossus.Posture({ Walked = 0, Pace = 0, Time = 1, Sit = step / 10 }, nil, 0), "sitting")
	look(Colossus.Cling(step, step / 10, step / 10), "climbing")
end
print("war_siege_run: ok")
