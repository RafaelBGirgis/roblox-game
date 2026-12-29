-- A player goes to Battle Isle and fights whole rounds: the real BattleService, BoardingService, RivalService and
-- StateService on one side, the real BattleController, BattleFx, BoardingController and TownStore on the other, and remotes
-- between them that copy what they carry. Finds errors that only show while both play together.
--     cd town && ~/tools/lune/lune run tests/battle_play.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Pictures = require("./pictures")
local Stub = require("./ui_stub")
local Loader = Stub.Loader
local Vector2, Vector3, CFrame = roblox.Vector2, roblox.Vector3, roblox.CFrame

local FRAME = 1 / 30
local LATENCY = 0.06
local ME = 1
local passed, failed = 0, 0
local function check(ok, what)
	if ok then
		passed += 1
	else
		failed += 1
		print(`  failed: {what}`)
	end
end

-- Time ----------------------------------------------------------------------------------------------------------------

local now = 1000
local queue = {}
local function resume(thread, ...)
	local ok, problem = coroutine.resume(thread, ...)
	if not ok then
		error(`{problem}\n{debug.traceback(thread)}`, 0)
	end
end
local function later(seconds, thread, ...)
	table.insert(queue, { At = now + seconds, Thread = thread, Args = table.pack(...) })
end
local function threadOf(target)
	return if type(target) == "thread" then target else coroutine.create(target)
end
local tasks = {
	spawn = function(target, ...)
		local thread = threadOf(target)
		resume(thread, ...)
		return thread
	end,
	delay = function(seconds, target, ...)
		later(seconds, threadOf(target), ...)
	end,
	defer = function(target, ...)
		later(0, threadOf(target), ...)
	end,
	wait = function(seconds)
		later(math.max(seconds or 0, FRAME), coroutine.running())
		return coroutine.yield()
	end,
}
local function runQueue()
	local due = {}
	for index = #queue, 1, -1 do
		if queue[index].At <= now then
			table.insert(due, 1, table.remove(queue, index))
		end
	end
	for _, item in due do
		resume(item.Thread, table.unpack(item.Args, 1, item.Args.n))
	end
end

-- Engine --------------------------------------------------------------------------------------------------------------

local environment = Loader.Environment
-- Lune makes a new object for the same enum item every time, so they could not be keys of tables
local Enum = setmetatable({}, {
	__index = function(all, kind)
		local items = setmetatable({}, {
			__index = function(own, name)
				local item = roblox.Enum[kind][name]
				rawset(own, name, item)
				return item
			end,
		})
		rawset(all, kind, items)
		return items
	end,
})
environment.Enum = Enum
Pictures.Add(Stub.Services, environment)
environment.task = tasks
environment.os = setmetatable({
	clock = function()
		return now
	end,
}, { __index = os })
environment.warn = function(...)
	check(false, `a warning: {table.concat({ ... }, " ")}`)
end
local lookAt = environment.CFrame.lookAt
environment.CFrame = setmetatable({
	lookAt = lookAt,
	lookAlong = function(at, way)
		return lookAt(at, at + way)
	end,
}, { __index = CFrame })
local seed = 11
local function roll()
	seed = (seed * 48271) % 2147483647
	return seed / 2147483647
end
environment.Random = {
	new = function()
		return {
			NextNumber = function(_, from, to)
				return (from or 0) + ((to or 1) - (from or 0)) * roll()
			end,
			NextInteger = function(_, from, to)
				return math.min(to, from + math.floor(roll() * (to - from + 1)))
			end,
			NextUnitVector = function()
				return Vector3.new(roll() - 0.5, roll() - 0.5, roll() - 0.499).Unit
			end,
		}
	end,
}
environment.RaycastParams = {
	new = function()
		return {}
	end,
}

local camera = {
	CFrame = CFrame.new(0, 100, 0),
	Focus = CFrame.new(),
	FieldOfView = 70,
	ViewportSize = Stub.ScreenSize,
}
function camera:WorldToScreenPoint(place)
	local size = Stub.ScreenSize
	local focal = size.Y / 2 / math.tan(math.rad(camera.FieldOfView) / 2)
	local at = camera.CFrame:PointToObjectSpace(place)
	return Vector3.new(size.X / 2 + at.X / -at.Z * focal, size.Y / 2 - at.Y / -at.Z * focal, -at.Z), at.Z < 0
end
-- Fields that Lune's instances do not know
local function give(item, values)
	for key, value in values do
		Stub.Data[item].Values[key] = value
	end
	return item
end
local isle = { Center = nil, Radius = 0 }
local moved = 0
local world = Stub.New("Folder")
world.CurrentCamera = camera
give(world, {
	Gravity = 196.2,
	GetServerTimeNow = function()
		return now
	end,
	Raycast = function(_, from, way)
		local out = Vector3.new(from.X - isle.Center.X, 0, from.Z - isle.Center.Z).Magnitude
		if out <= isle.Radius and from.Y >= isle.Center.Y and from.Y + way.Y <= isle.Center.Y then
			return { Position = Vector3.new(from.X, isle.Center.Y, from.Z) }
		end
		return nil
	end,
	BulkMoveTo = function(_, parts, frames)
		assert(#parts == #frames, "parts without a place")
		for index, part in parts do
			local at = frames[index].Position
			assert(at.X == at.X and at.Y == at.Y and at.Z == at.Z, "a part went nowhere")
			part.CFrame = frames[index]
			moved += 1
		end
	end,
})
environment.workspace = world

-- Services both sides share -------------------------------------------------------------------------------------------

local services = Stub.Services
local gui = Stub.New("Folder")
local player = {
	UserId = ME,
	Name = "Ann",
	DisplayName = "Ann",
	WaitForChild = function()
		return gui
	end,
}
local leaving = Stub.Signal()
services.Players = { LocalPlayer = player, PlayerRemoving = leaving }
player.Parent = services.Players
local tagged = {}
services.CollectionService = {
	AddTag = function(_, item)
		table.insert(tagged, item)
	end,
	GetTagged = function()
		local list = {}
		for _, item in tagged do
			if item.Parent then
				table.insert(list, item)
			end
		end
		return list
	end,
}
local bound = {}
services.RunService = {
	Heartbeat = Stub.Signal(),
	RenderStepped = Stub.Signal(),
	Stepped = Stub.Signal(),
	IsServer = function()
		return true
	end,
	BindToRenderStep = function(_, name, priority, action)
		bound[name] = { At = priority, Run = action }
	end,
}
local preferred = Stub.Signal()
services.UserInputService = {
	PreferredInput = Enum.PreferredInput.KeyboardAndMouse,
	TouchEnabled = false,
	InputBegan = Stub.Signal(),
	InputChanged = Stub.Signal(),
	InputEnded = Stub.Signal(),
	WindowFocusReleased = Stub.Signal(),
	GetPropertyChangedSignal = function()
		return preferred
	end,
}
services.StarterGui = {
	GetCoreGuiEnabled = function()
		return true
	end,
	SetCoreGuiEnabled = function() end,
}
local oldGet = environment.game.GetService
environment.game = { GetService = oldGet, BindToClose = function() end }

-- What crosses the network arrives as a copy, a little later
local function copied(value)
	if type(value) == "table" then
		local result = {}
		for key, item in value do
			result[key] = copied(item)
		end
		return result
	end
	assert(type(value) ~= "function" and type(value) ~= "thread", "this cannot be sent")
	return value
end
local RemoteConfig = Loader.Require("src/shared/Config/RemoteConfig.luau")
local onServer, onClient, asked, told = {}, {}, {}, {}
local lossy = {} -- events by kind, over all remotes
local function toClient(name, ...)
	assert(RemoteConfig[name] and RemoteConfig[name].Direction ~= "ToServer", name)
	told[name] = (told[name] or 0) + 1
	if name == "BattleEvents" or name == "BoardingEvents" then
		for _, event in ... do
			lossy[event.Kind] = (lossy[event.Kind] or 0) + 1
			lossy.Reason = event.Reason or lossy.Reason
		end
	end
	local sent = copied(table.pack(...))
	for _, action in onClient[name] or {} do
		tasks.delay(LATENCY, action, table.unpack(sent, 1, sent.n))
	end
end
local notes = {}
Loader.Replace("src/shared/Remotes.luau", {
	OnServerEvent = function(name, action)
		onServer[name] = action
	end,
	OnClientEvent = function(name, action)
		onClient[name] = onClient[name] or {}
		table.insert(onClient[name], action)
	end,
	FireAllClients = toClient,
	FireClient = function(name, to, ...)
		assert(to == player, "sent to nobody")
		if name == "Notify" then
			table.insert(notes, (...))
		end
		toClient(name, ...)
	end,
	FireServer = function(name, ...)
		assert(RemoteConfig[name] and RemoteConfig[name].Direction ~= "ToClient", name)
		asked[name] = (asked[name] or 0) + 1
		if onServer[name] then
			tasks.delay(LATENCY, onServer[name], player, table.unpack(copied({ ... })))
		end
	end,
})

-- Bodies --------------------------------------------------------------------------------------------------------------

local BattleConfig = Loader.Require("src/shared/Config/BattleConfig.luau")
local BoardingConfig = Loader.Require("src/shared/Config/BoardingConfig.luau")
local GolemConfig = Loader.Require("src/shared/Config/GolemConfig.luau")
local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local SoundConfig = Loader.Require("src/shared/Config/SoundConfig.luau")
local TownConfig = Loader.Require("src/shared/Config/TownConfig.luau")
local RULES = BattleConfig.Rules
isle.Center, isle.Radius = RULES.Isle.Center, RULES.Isle.Radius

local PLACES = {
	HumanoidRootPart = Vector3.new(0, 2.5, 0),
	UpperTorso = Vector3.new(0, 3.2, 0),
	Head = Vector3.new(0, 4.6, 0),
	LeftUpperArm = Vector3.new(-1.5, 3.3, 0),
	RightUpperArm = Vector3.new(1.5, 3.3, 0),
	LeftLowerArm = Vector3.new(-1.5, 2.5, 0),
	RightLowerArm = Vector3.new(1.5, 2.5, 0),
	LeftUpperLeg = Vector3.new(-0.5, 1.6, 0),
	RightUpperLeg = Vector3.new(0.5, 1.6, 0),
	LeftLowerLeg = Vector3.new(-0.5, 0.8, 0),
	RightLowerLeg = Vector3.new(0.5, 0.8, 0),
}
for id, grid in GridConfig.Grids do
	assert(PLACES[grid.BodyPart], `no {grid.BodyPart} for {id}`)
end
local function newBody(townId, scale)
	local model = Stub.New("Model")
	model.Name = `Body {townId}`
	for name, at in PLACES do
		local part = Stub.New("Part")
		part.Name, part.CFrame, part.Parent = name, CFrame.new(at * scale), model
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	give(model, {
		PrimaryPart = root,
		GetPivot = function()
			return root.CFrame
		end,
		PivotTo = function(_, place)
			for name, at in PLACES do
				model:FindFirstChild(name).CFrame = place
					* CFrame.new((at - PLACES.HumanoidRootPart) * model:GetAttribute("BodyScale"))
			end
		end,
	})
	model:SetAttribute("TownId", townId)
	model:SetAttribute("BodyScale", scale)
	model:SetAttribute("GolemKind", GolemConfig.Default)
	model.Parent = world
	return model
end

local rivalBodies = {}
Loader.Replace("src/server/World/RivalBody.luau", {
	RootHeight = 2.5,
	Build = function(_, townId, scale)
		local model = newBody(townId, scale)
		local root = model:FindFirstChild("HumanoidRootPart")
		give(root, { AssemblyLinearVelocity = Vector3.zero, AssemblyAngularVelocity = Vector3.zero })
		local limbs = {}
		for _, name in { "LeftArm", "RightArm", "LeftLeg", "RightLeg" } do
			limbs[name] = { DesiredAngle = 0 }
		end
		local body = {
			Model = model,
			Root = root,
			Turn = { CFrame = CFrame.new() },
			Limbs = limbs,
			Eyes = {},
			EyeColor = roblox.Color3.new(1, 1, 1),
		}
		table.insert(rivalBodies, body)
		return body
	end,
})

-- The server ----------------------------------------------------------------------------------------------------------

local KingdomMaker = Loader.Require("src/shared/Sim/KingdomMaker.luau")
local town = KingdomMaker.Rival(ME, "Ann", 14, roll)
town.Army = { Spears = 5, Archers = 2, Climbers = 2 }
local HOME_SCALE = TownConfig.Kingdom.Tiers[town.Tier].Scale
local scale = HOME_SCALE
local HOME = CFrame.new(20, 12, 30)
local host = newBody(ME, scale)
host:PivotTo(HOME)
local humanoid = Stub.New("Humanoid")
humanoid.Health, humanoid.Parent = 100, host
table.insert(tagged, host)
local mine = { Walk = Vector3.zero, Knock = Vector3.zero, Rise = 0, Share = 1, Fighting = false }

local server = {
	BattleService = Loader.Require("src/server/Services/BattleService.luau"),
	BoardingService = Loader.Require("src/server/Services/BoardingService.luau"),
	RivalService = Loader.Require("src/server/Services/RivalService.luau"),
	StateService = Loader.Require("src/server/Services/StateService.luau"),
	DeepService = {
		IsDeep = function()
			return false
		end,
	},
	WorldService = {
		IsleSpawn = function(_, index)
			local angle = index / RULES.MaxFighters * 2 * math.pi
			local at = isle.Center
				+ Vector3.new(math.cos(angle), 0, math.sin(angle)) * isle.Radius * 0.6
				+ Vector3.new(0, 14, 0)
			return lookAt(at, isle.Center + Vector3.new(0, 14, 0))
		end,
		IsOnIsle = function(_, at)
			return Vector3.new(at.X - isle.Center.X, 0, at.Z - isle.Center.Z).Magnitude <= isle.Radius
		end,
	},
	BodyService = {
		GetHost = function()
			return host
		end,
		SetSitting = function() end,
		Teleport = function(_, _, spot)
			mine.Knock, mine.Rise = Vector3.zero, 0
			host:PivotTo(spot)
		end,
		Push = function(_, _, velocity)
			mine.Knock += Vector3.new(velocity.X, 0, velocity.Z)
			mine.Rise = math.max(mine.Rise, velocity.Y)
		end,
		SetSpeedShare = function(_, _, share)
			mine.Share = share
		end,
		HoldScale = function(_, _, held)
			scale = held or HOME_SCALE
			host:SetAttribute("BodyScale", scale)
		end,
		SetFighting = function(_, _, on)
			mine.Fighting = on
			host:SetAttribute("ChestDoor", if on then GolemConfig.DoorShut else GolemConfig.DoorAjar)
		end,
	},
}
local fight = nil
local spoils = 0
server.TownService = {
	GetState = function()
		return town
	end,
	BeginBattle = function()
		fight = copied(town)
		server.StateService:Show(fight, player)
		return fight
	end,
	GiveSpoils = function()
		spoils += 1
	end,
	EndBattle = function()
		fight = nil
		server.StateService:Show(town, player)
	end,
}

-- The client ----------------------------------------------------------------------------------------------------------

local Grid = Loader.Require("src/shared/Grid.luau")
local cells = 0
local controllers = {
	TownStore = Loader.Require("src/client/Controllers/TownStore.luau"),
	BattleController = Loader.Require("src/client/Controllers/BattleController.luau"),
	BattleFx = Loader.Require("src/client/Controllers/BattleFx.luau"),
	BoardingController = Loader.Require("src/client/Controllers/BoardingController.luau"),
	StageController = {
		Renderer = {
			CellCFrame = function(body, id, cell)
				cells += 1
				return if cells % 3 == 0 then nil else Grid.Look(body, id, cell) -- as when a grid is not drawn
			end,
		},
	},
}
local heard = {}
controllers.SoundController = {
	Play = function(name)
		assert(SoundConfig[name] or (SoundConfig.Sounds and SoundConfig.Sounds[name]), `no sound {name}`)
		heard[name] = (heard[name] or 0) + 1
	end,
}
local shakes, fightCamera = 0, nil
controllers.CameraController = {
	Shake = function(amount)
		assert(amount == amount and amount >= 0)
		shakes += 1
	end,
	SetFight = function(units)
		fightCamera = units
	end,
}
local builderOpen = false
controllers.BuildController = {
	Opened = Stub.Signal(),
	IsOpen = function()
		return builderOpen
	end,
	Toggle = function()
		builderOpen = not builderOpen
	end,
}

local function startAll(all)
	local order = {}
	for _, one in all do
		table.insert(order, one)
	end
	table.sort(order, function(a, b)
		return (a.Priority or 100) < (b.Priority or 100)
	end)
	for _, one in order do
		if one.Init then
			one:Init(all)
		end
	end
	for _, one in order do
		if one.Start then
			tasks.spawn(one.Start, one)
		end
	end
end
startAll(server)
server.StateService:Show(town, player)
startAll(controllers)

-- Playing -------------------------------------------------------------------------------------------------------------

local Battle, Boarding = controllers.BattleController, controllers.BoardingController
local PartPool = Loader.Require("src/client/Battle/PartPool.luau")
local PartStore = Loader.Require("src/client/Boarding/PartStore.luau")
local most = { Fx = 0, Soldiers = 0 }

local function physics()
	give(humanoid, { MoveDirection = mine.Walk })
	local place = host:GetPivot()
	if mine.Fighting then
		local stand = 2.5 * scale
		local grounded = mine.Rise <= 0
			and server.WorldService:IsOnIsle(place.Position)
			and place.Position.Y - stand <= isle.Center.Y + 0.5
		mine.Rise = if grounded then 0 else mine.Rise - 196 * FRAME
		mine.Knock *= math.exp(-3.2 * FRAME)
		local at = place.Position
			+ (mine.Walk * 38 * math.sqrt(scale / 4) * mine.Share + mine.Knock + Vector3.new(0, mine.Rise, 0))
				* FRAME
		if grounded then
			at = Vector3.new(at.X, isle.Center.Y + stand, at.Z)
		end
		local look = if mine.Walk.Magnitude > 0.1 then mine.Walk else place.LookVector
		host:PivotTo(lookAt(at, at + Vector3.new(look.X, 0, look.Z)))
	end
	for _, body in rivalBodies do
		if body.Model.Parent then
			local at = body.Root.CFrame.Position + body.Root.AssemblyLinearVelocity * FRAME
			body.Model:PivotTo(CFrame.new(at) * body.Turn.CFrame.Rotation)
		end
	end
end

local function frame()
	now += FRAME
	runQueue()
	physics()
	services.RunService.Heartbeat:Fire(FRAME)
	services.RunService.Stepped:Fire(now, FRAME)
	local back = host:GetPivot()
	camera.CFrame = lookAt(
		back.Position - back.LookVector * 15 * scale + Vector3.new(0, 5 * scale, 0),
		back.Position + Vector3.new(0, scale, 0)
	)
	local list = {}
	for _, entry in bound do
		table.insert(list, entry)
	end
	table.sort(list, function(a, b)
		return a.At < b.At
	end)
	for _, entry in list do
		entry.Run(FRAME)
	end
	services.RunService.RenderStepped:Fire(FRAME)
	most.Fx = math.max(most.Fx, PartPool.Count())
	most.Soldiers = math.max(most.Soldiers, PartStore.Count())
end
local function run(seconds, each)
	for _ = 1, math.ceil(seconds / FRAME) do
		if each then
			each()
		end
		frame()
	end
end

local input = services.UserInputService
-- Some versions of Lune call it None
local known, unknown = pcall(function()
	return Enum.KeyCode.Unknown
end)
local NO_KEY = if known then unknown else Enum.KeyCode.None
local function key(name, hold)
	local pressed = { KeyCode = NO_KEY, UserInputType = Enum.UserInputType.Keyboard }
	if name == "Click" then
		pressed.UserInputType = Enum.UserInputType.MouseButton1
	else
		pressed.KeyCode = Enum.KeyCode[name]
	end
	input.InputBegan:Fire(pressed, false)
	run(hold or FRAME)
	input.InputEnded:Fire(pressed, false)
end
local function find(screen, path)
	for _, mount in gui:GetChildren() do
		if mount.Name == screen then
			for _, entry in Stub.Rects(mount.Root, Stub.ScreenSize.X, Stub.ScreenSize.Y) do
				if string.find(entry.Path, path) then
					return entry.Object
				end
			end
		end
	end
	return nil
end
local function press(screen, path)
	local button = find(screen, path)
	check(button ~= nil, `there is a key {path} on {screen}`)
	if button then
		Stub.Tap(button)
	end
end
local function hold(path, seconds)
	local button = find("TownBattle", path)
	check(button ~= nil, `there is a move {path}`)
	if button then
		local finger = { UserInputType = Enum.UserInputType.Touch, KeyCode = NO_KEY }
		button.InputBegan:Fire(finger)
		run(seconds)
		button.InputEnded:Fire(finger)
		finger.UserInputState = Enum.UserInputState.End
		input.InputEnded:Fire(finger, false)
	end
end

local texts = {}
local function readTexts()
	for _, mount in gui:GetChildren() do
		for _, entry in Stub.Rects(mount.Root, Stub.ScreenSize.X, Stub.ScreenSize.Y) do
			if entry.Object:IsA("TextLabel") then
				texts[entry.Object.Text] = true
			end
		end
	end
end
local function wasRead(pattern)
	for text in texts do
		if string.find(text, pattern) then
			return true
		end
	end
	return false
end

-- Walks to the nearest giant and uses everything, as a player would
local touch = false
local nextMove, nextLook = 0, 0
local moves = { "Click", "Q", "E", "F", "R", "G", "Click", "Q" }
local fingers = { "Shove", "Volley", "Stomp", "Dash", "Brace", "Board", "Shove", "Volley" }
local step = 0
local function playOn()
	local at = host:GetPivot().Position
	local best, least = nil, math.huge
	for _, body in rivalBodies do
		if body.Model.Parent then
			local way = body.Root.CFrame.Position - at
			if way.Magnitude < least then
				best, least = way, way.Magnitude
			end
		end
	end
	local inside = isle.Center - at
	inside = Vector3.new(inside.X, 0, inside.Z)
	mine.Walk = if best == nil
		then Vector3.zero
		elseif inside.Magnitude > isle.Radius * 0.85 then inside.Unit
		elseif least > 3 * scale then Vector3.new(best.X, 0, best.Z).Unit
		else Vector3.zero
	if now >= nextLook then
		nextLook = now + 0.5
		readTexts()
	end
	if now < nextMove then
		return
	end
	nextMove = now + 0.5
	step = step % #moves + 1
	if touch then
		if fingers[step] == "Board" then
			local button = find("TownBoarding", "^/Boarding/Board$")
			if button then
				Stub.Tap(button)
			end
		else
			hold(`/{fingers[step]}$`, if fingers[step] == "Brace" then 0.4 else FRAME)
		end
	else
		key(moves[step], if moves[step] == "R" then 0.4 else nil)
	end
end

local function play()
	run(1)
	local shown = controllers.TownStore.Mine()
	check(shown ~= nil and shown ~= town, "the client has the kingdom")
	check(find("TownBattle", "^/Fight$") == nil, "no fight at home")

	-- Barracks
	Boarding.OpenBarracks()
	run(0.2)
	check(find("TownBoarding", "Barracks") ~= nil, "the barracks open")
	readTexts()
	press("TownBoarding", "/Train$")
	check(asked.Train == 1, "training is asked for")
	press("TownBoarding", "/Close$")
	run(0.2)
	check(not Boarding.IsOpen(), "and they close")

	-- Too small, then the card, then there
	local buildings = shown.Buildings
	shown.Buildings = { buildings[1] }
	Battle.Enter()
	readTexts()
	check(wasRead("^You need 3 finished buildings"), "too small to fight")
	press("TownBattle", "/Yes$")
	shown.Buildings = buildings
	check(asked.BattleEnter == nil, "nobody went")
	Battle.Enter()
	readTexts()
	check(wasRead("^5 spears, 2 archers, 2 climbers%."), "the card counts the soldiers")
	press("TownBattle", "/Yes$")
	run(2)
	check(Battle.IsFighting() and fightCamera ~= nil, "in the fight")
	check(find("TownBattle", "^/Fight$") ~= nil, "with its screen")
	check(find("TownBoarding", "^/Boarding$") ~= nil, "and the soldiers' screen")

	local gems, points = 0, 0
	local before = 0
	for round = 1, 14 do
		touch = round % 2 == 0
		input.PreferredInput = if touch then Enum.PreferredInput.Touch else Enum.PreferredInput.KeyboardAndMouse
		preferred:Fire()
		local began = lossy.RoundEnd or 0
		lossy.Reason = nil
		local guard = now + RULES.RoundSeconds + RULES.BreakSeconds + 10
		while (lossy.RoundEnd or 0) == began and now < guard do
			run(1, playOn)
		end
		check((lossy.RoundEnd or 0) == began + 1, `round {round} ends`)
		run(1)
		readTexts()
		if lossy.Reason == "Gemstone" then
			gems += 1
			check((lossy.Taken or 0) > before, "a gem was taken")
			check(wasRead("gemstone!$"), "and the banner says so")
		else
			points += 1
			check(PartStore.Count() < 60, `everybody goes home after a round: {PartStore.Count()} parts`)
		end
		before = lossy.Taken or 0
		-- Until everything asked for below had its chance: in two short rounds not always a building breaks
		if gems > 0 and points > 0 and round >= 2 and (lossy.BuildingBroken or 0) > 0 then
			break
		end
	end
	print(
		`  rounds: {gems} by a gemstone, {points} by points; at most {most.Fx} parts for blows, {most.Soldiers} for soldiers`
	)
	if gems == 0 then
		-- Luck: then one by hand
		run(RULES.BreakSeconds + 2)
		check(server.BattleService:Win(ME, "Gemstone"), "a win by hand")
		run(1)
	end
	check(points > 0, "some rounds are won by points")
	check(spoils > 0, "spoils")
	for _, kind in
		{
			"Shove",
			"Stomp",
			"Dash",
			"Shot",
			"Hit",
			"BraceOn",
			"Down",
			"Back",
			"BuildingBroken",
			"Rope",
			"Landed",
			"Out",
			"Arrow",
		}
	do
		check((lossy[kind] or 0) > 0, `nobody saw a {kind}`)
	end
	check(asked.BoardingOrder and asked.BoardingOrder > 0, "soldiers were sent")
	check(most.Fx > 20 and most.Soldiers > 20, "there was something to see")
	check(shakes > 0 and cells > 0 and moved > 0, "camera, city and parts take part")
	check(wasRead("aboard! Stomp"), "a warning about boarders")

	-- Home again
	key("H")
	press("TownBattle", "/Leave$")
	press("TownBattle", "/Confirm/Yes$")
	run(RULES.LeaveSeconds + 1)
	check(not Battle.IsFighting() and not mine.Fighting and fight == nil, "home again")
	check((host:GetPivot().Position - HOME.Position).Magnitude < 1, "where it started")
	check(
		find("TownBattle", "^/Fight$") == nil and find("TownBoarding", "^/Boarding$") == nil,
		"no fight on the screen"
	)
	run(12)
	check(PartPool.Count() == 0, `parts of the fight are left: {PartPool.Count()}`)
	check(PartStore.Count() == 0, `parts of soldiers are left: {PartStore.Count()}`)
	check(#services.CollectionService:GetTagged() == 1, "no stone giant is left")
	for id in controllers.TownStore.All() do
		check(id == ME, `kingdom {id} is left`)
	end
end
local ok, problem = xpcall(play, function(text)
	return `{text}\n{debug.traceback()}`
end)
check(ok, problem)
print(`Battle play: {passed} checks passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
