-- A golem that walks by itself, with the real WalkService, WalkController and the weight of HeftRules, on the real land:
-- it arrives; the player's hand, a fight and a jump end the walk; building only interrupts it; a wall gives another way.
--     cd town && lune run tests/walk_run.luau
local roblox = require("@lune/roblox")
local Stub = require("./ui_stub")
local Loader = Stub.Loader
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local checks = 0
local function check(value: any, text: string)
	checks += 1
	if not value then
		error(text, 2)
	end
end

local clock = 100
local threads = {}
local function run(fn, ...)
	local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
	local ok, pause = coroutine.resume(thread, ...)
	check(ok, tostring(pause))
	if coroutine.status(thread) == "suspended" then
		table.insert(threads, { Thread = thread, At = clock + (pause or 0) })
	end
end
Loader.Environment.task = {
	wait = function(seconds)
		return coroutine.yield(seconds or 0)
	end,
	spawn = run,
	defer = run,
}
local real = os.clock
Loader.Environment.os = {
	clock = function()
		-- The service stops after a few milliseconds of real time: that part must be tried too
		return clock + (real() % 1) * 0.001
	end,
}
Loader.Environment.warn = function(text)
	error(text)
end

local SCALE = 4
local ground = Loader.Require("src/shared/World/Land.luau")
local body = { X = 0, Z = 0, Look = Vector3.new(0, 0, -1) }
local attributes = {}
local humanoid = { Health = 100, Jump = false }
local character = {}
local root = setmetatable({}, {
	__index = function(_, key)
		return if key == "Position" then Vector3.new(body.X, ground.WayAt(body.X, body.Z) + 12, body.Z) else nil
	end,
})
humanoid.RootPart = root
function character:FindFirstChildOfClass()
	return humanoid
end
function character:GetAttribute(name)
	return attributes[name]
end
function character:GetPivot()
	return CFrame.lookAt(root.Position, root.Position + body.Look)
end
function character:IsA()
	return true
end
function character:IsDescendantOf()
	return true
end
local me = { UserId = 7, Name = "Me", Character = character }
Stub.Services.Players = {
	LocalPlayer = me,
	GetPlayers = function()
		return { me }
	end,
	PlayerRemoving = Stub.Signal(),
}
-- Old Moss: a town host as well, but one that never moves, with an arm far out to the side
local moss = {
	IsA = function()
		return true
	end,
	IsDescendantOf = function()
		return true
	end,
}
Stub.Services.CollectionService = {
	GetTagged = function(_, tag)
		return if tag == "TownHost" then { character, moss } else {}
	end,
}
local beat = Stub.Signal()
Stub.Services.RunService = { Heartbeat = beat }

-- Something solid that no config knows of
local wall: { number }? = nil
local wallIsMoss = false
Loader.Environment.workspace = {
	Terrain = {},
	GetPartBoundsInBox = function(_, frame, size, params)
		if wallIsMoss and table.find(params.FilterDescendantsInstances, moss) then
			return {}
		end
		local at = frame.Position
		if
			wall
			and math.abs(at.X - wall[1]) < wall[3] + size.X / 2
			and math.abs(at.Z - wall[2]) < wall[4] + size.Z / 2
		then
			return { true }
		end
		return {}
	end,
}
Loader.Environment.OverlapParams = {
	new = function()
		return {}
	end,
}

local toServer, toClient, asks = {}, {}, 0
Loader.Replace("src/shared/Remotes.luau", {
	OnServerEvent = function(name, fn)
		toServer[name] = fn
	end,
	OnClientEvent = function(name, fn)
		toClient[name] = fn
	end,
	FireServer = function(name, ...)
		asks += 1
		run(toServer[name], me, ...)
	end,
	FireClient = function(name, _, ...)
		run(toClient[name], ...)
	end,
})
Loader.Replace("src/shared/Body.luau", {
	Scale = function()
		return SCALE
	end,
})
local shown: { any }? = nil
Loader.Replace("src/client/Ui/MapParts.luau", {
	Walk = function()
		return {
			Apply = function() end,
			Hide = function()
				shown = nil
			end,
			Show = function(...)
				shown = { ... }
			end,
		}
	end,
})
Loader.Replace("src/client/Ui/MapLayout.luau", { Walk = function() end })
Loader.Replace("src/client/Ui/Screen.luau", {
	Mount = function()
		return { Root = {} }
	end,
})

local state = { MostPeople = 1000, Totals = {} }
local Service = Loader.Require("src/server/Services/WalkService.luau")
Service:Init({
	BodyService = {
		GetHost = function()
			return character
		end,
		BodyPosition = function(_, host)
			return if host == moss then Vector3.new(0, 0, -150) else root.Position
		end,
	},
	NpcService = {
		GetHost = function()
			return moss
		end,
	},
	TownService = {
		GetState = function()
			return state
		end,
	},
})
Service:Start()

local steered, held, fighting, building, hero = nil, false, false, false, false
local Walker = Loader.Require("src/client/Controllers/WalkController.luau")
Walker:Init({
	TownStore = {
		Mine = function()
			return state
		end,
		IsHero = function()
			return hero
		end,
		IsFighting = function()
			return fighting
		end,
	},
	HeftController = {
		Steer = function(way)
			steered = way
		end,
		IsHeld = function()
			return held
		end,
	},
	BuildController = {
		IsOpen = function()
			return building
		end,
	},
})
run(Walker.Start, Walker)

-- The body, as HeftController drives it and Roblox moves it: it does not go through the wall unless it is let to
local Rules = Loader.Require("src/client/Juice/HeftRules.luau")
local PACE, STEP = 29, 1 / 30
local drive = { X = 0, Z = -1, Share = 0 }
local frozen, most = false, 0
local function frame()
	clock += STEP
	for index = #threads, 1, -1 do
		if threads[index].At <= clock then
			run(table.remove(threads, index).Thread)
		end
	end
	local wish = if attributes.Sitting then nil else steered
	Rules.Drive(drive, if wish then wish.X else 0, if wish then wish.Z else 0, {
		StartSeconds = 0.5,
		StopSeconds = 0.35,
		Turn = math.rad(200),
		Pivot = 0.2,
		Breakaway = 0.2,
	}, STEP)
	body.Look = Vector3.new(drive.X, 0, drive.Z)
	local x, z = body.X + drive.X * drive.Share * PACE * STEP, body.Z + drive.Z * drive.Share * PACE * STEP
	local solid = frozen or (wall and math.abs(x - wall[1]) < wall[3] + 4 and math.abs(z - wall[2]) < wall[4] + 4)
	if not solid then
		body.X, body.Z = x, z
	end
	beat:Fire(STEP)
end
local function pass(seconds: number, till: (() -> boolean)?)
	local goal = clock + seconds
	while clock < goal do
		frame()
		if till and till() then
			return
		end
	end
end
local function over(): boolean
	return Walker.Now() == nil
end
local function apart(x: number, z: number): number
	return math.sqrt((body.X - x) ^ 2 + (body.Z - z) ^ 2)
end
local function start(x: number, z: number)
	body.X, body.Z, frozen, wall = x, z, false, nil
	drive.Share = 0
end

-- To the Weeping Fen's stone, without a hand on it
local Targets = Loader.Require("src/shared/World/WalkTargets.luau")
local Discovery = Loader.Require("src/shared/Config/DiscoveryConfig.luau")
do
	local goal = Discovery.WayFen
	local to = Targets.Of("WayFen")
	Walker.Go("Weeping Fen", to[1], to[2])
	pass(1)
	check(shown and shown[1] == "Walking to Weeping Fen" and shown[3], "nothing says where it walks")
	pass(2)
	check(apart(0, 0) > 20, "does not set out")
	local left = Walker.Left()
	pass(120, over)
	check(
		over() and apart(goal.Position.X, goal.Position.Z) < goal.Radius,
		`{apart(goal.Position.X, goal.Position.Z)} from the stone`
	)
	check(steered == nil, "goes on after it arrived")
	check(math.abs(clock - 103 - left) < left * 0.25, `said {left} s, took {clock - 103}`)
	check(asks == 1, `asked {asks} times for one way`)
	pass(0.5)
	check(shown and string.find(shown[1], "Here we are") and not shown[3], "does not say that it is there")
	pass(5)
	check(shown == nil, "says it for ever")
end

-- The player's own hand
start(0, 0)
Walker.Go("Elderwood", 1400, 1700)
pass(4)
held = true
pass(0.1)
held = false
check(not over(), "a twitch of the stick ends the walk")
held = true
pass(0.4)
check(over() and steered == nil, "the stick does not take over")
-- A key still down from before the map opened is no wish to stop
Walker.Go("Elderwood", 1400, 1700)
pass(1)
check(not over(), "a key from before ends the walk")
held = false
pass(1)
held = true
pass(0.4)
check(over(), "the stick does not take over later")
held = false

-- Building: the golem sits, and goes on afterwards
Walker.Go("Elderwood", 1400, 1700)
pass(4)
building, attributes.Sitting = true, true
pass(20)
local x, z = body.X, body.Z
check(not over() and Walker.Now().Waits and steered == nil and shown == nil, "sitting is not waiting")
building, attributes.Sitting = false, false
pass(4)
check(not over() and apart(x, z) > 40, "does not go on after building")

-- Stopping, fights, jumps, a new body
Walker.Stop()
check(over() and steered == nil, "Stop does not stop")
Walker.Go("Elderwood", 1400, 1700)
pass(2)
fighting = true
pass(0.1)
check(over() and steered == nil, "walks in a fight")
fighting = false
Walker.Go("Elderwood", 1400, 1700)
pass(2)
start(-1000, 1200)
pass(0.1)
check(steered == nil, "walks on after a jump over the map")
pass(3.5)
check(over(), "the walk goes on after a jump over the map")

-- Into the golem and out again: the body moves a moment before the game says so, and comes back a moment after
start(0, 0)
Walker.Go("Elderwood", 1400, 1700)
pass(4)
x, z = body.X, body.Z
body.X, body.Z = -6003, -6033
pass(0.5)
hero = true
pass(20)
check(not over() and Walker.Now().Waits and steered == nil, "the inside ends the walk")
hero = false
pass(0.5)
check(not over() and steered == nil, "the way out ends the walk")
body.X, body.Z = x, z
pass(4)
check(not over() and apart(x, z) > 40, "does not go on after the inside")
Walker.Stop()

-- A wall nobody knew of when the way was found: another way round it
start(0, 40)
asks = 0
Walker.Go("Giants' Rest", 60, 480)
pass(3)
wall = { body.X + drive.X * 60, body.Z + drive.Z * 60, 30, 8 }
pass(120, over)
check(over() and apart(60, 480) < 40, `{apart(60, 480)} from the goal behind a wall`)
check(asks > 1 and asks < 6, `{asks} ways round a wall`)

-- Old Moss is known before: around his arms at the first try
start(0, 0)
wall, wallIsMoss = { 0, -150, 33, 26 }, true
asks = 0
Walker.Go("the north", 0, -700)
pass(120, over)
check(over() and apart(0, -700) < 40, `{apart(0, -700)} from the goal behind Old Moss`)
check(asks == 1, `{asks} ways round Old Moss`)
wallIsMoss = false

-- Held fast: it tries, and then says so
start(0, 40)
asks = 0
Walker.Go("Giants' Rest", 60, 480)
pass(1)
frozen = true
pass(90, over)
check(over() and asks <= 6, `never gives up: {asks}`)
pass(0.5)
check(shown and string.find(shown[1], "past here"), "does not say that it gave up")

-- Shut land
start(0, 0)
state.MostPeople = 0
Walker.Go("Elderwood", 1400, 1700)
pass(1)
check(over() and shown and string.find(shown[1], "opens when"), "walks into the mist")

-- Numbers from a bad client
for _, junk in
	{ { "a", 1, 1, false }, { 1, 0 / 0, 1, false }, { 1, 1, math.huge, false }, { 1, 1, 1, 7 }, { 1.5, 1, 1, false } }
do
	toServer.WalkTo(me, table.unpack(junk))
end
print(`walking by itself: {checks} checks passed`)
