-- A whole visit to the Deep with the real service, controller and drawing, on simple stand-ins for physics, the screen
-- and the other services: a party sets out, mining, fighting, the rune, the shaft, a knockout, the camp, a lost body, home.
--     cd town && ~/tools/lune/lune run tests/deep_run.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Base = require("./roblox_loader")

-- As roblox_loader, for modules that are also reached with WaitForChild
local Loader = { Environment = Base.Environment }
local cache = {}
local function node(path)
	return setmetatable({ Path = path }, {
		__index = function(_, name)
			if name == "Parent" then
				return node((path:match("^(.*)/[^/]+$")))
			elseif name == "WaitForChild" then
				return function(_, child)
					return node(`{path}/{child}`)
				end
			elseif name == "FindFirstChild" then
				return function(_, child)
					local at = `{path}/{child}`
					return if fs.isFile(`{at}.luau`) or fs.isDir(at) then node(at) else nil
				end
			end
			return node(`{path}/{name}`)
		end,
	})
end
function Loader.Replace(path, value)
	cache[path] = { Value = value }
end
function Loader.Require(path)
	if cache[path] == nil then
		local file = path:gsub("^src/shared/Util/", "../src/shared/Util/")
		local own = table.clone(Loader.Environment)
		own.script = node((path:gsub("%.luau$", "")))
		own.require = function(target)
			return Loader.Require(target.Path .. ".luau")
		end
		local run = luau.load(fs.readFile(file), { debugName = path, environment = own, injectGlobals = true })
		cache[path] = { Value = run() }
	end
	return cache[path].Value
end

-- No sculptures here: everything is drawn with plain pieces, as where the engine makes no meshes
Loader.Replace("src/shared/MeshKit.luau", {
	Info = function()
		return nil
	end,
	Has = function()
		return false
	end,
	Part = function()
		return nil
	end,
})
Loader.Replace("src/shared/Meshes.luau", {
	Want = function() end,
	Get = function()
		return nil
	end,
	Find = function()
		return nil
	end,
	When = function() end,
})

local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local STEP = 1 / 30
local now = 1000

local failed = 0
local function check(fine, message)
	if not fine then
		failed += 1
		print("FAIL  " .. message)
	else
		print("PASS  " .. message)
	end
end

-- Engine -------------------------------------------------------------------------------------------------------------

local workspace = roblox.Instance.new("DataModel"):GetService("Workspace")
local camera = { CFrame = CFrame.new(0, 0, 0) }
roblox.implementProperty("Workspace", "CurrentCamera", function()
	return camera
end)
-- Lune has a camera of its own there, which knows no screen
workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(1280, 720)
roblox.implementMethod("Workspace", "BulkMoveTo", function(_, parts, frames)
	for index, part in parts do
		local at = frames[index]
		assert(at.X == at.X and at.Y == at.Y and at.Z == at.Z, `{part.Name} went nowhere`)
		part.CFrame = at
	end
end)
roblox.implementMethod("Model", "GetPivot", function(model)
	return model.PrimaryPart.CFrame
end)
local function moveTo(model, frame)
	local turn = frame * model.PrimaryPart.CFrame:Inverse()
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			local at = turn * part.CFrame
			part.CFrame, part.Position = at, at.Position -- Lune keeps the two apart
		end
	end
end

local function event()
	local handlers = {}
	return {
		Connect = function(_, handler)
			table.insert(handlers, handler)
		end,
		Fire = function(_, ...)
			for _, handler in handlers do
				handler(...)
			end
		end,
	}
end

local player = { UserId = 77, Name = "Tester", CameraMaxZoomDistance = 140, CameraMinZoomDistance = 4 }
local Players = { LocalPlayer = player, PlayerRemoving = event(), PlayerAdded = event() }
player.Parent = Players
function Players:GetPlayerByUserId(id)
	return if id == player.UserId then player else nil
end
function Players:GetPlayers()
	return { player }
end
local heartbeat, frame = event(), nil
local input = { InputBegan = event(), InputEnded = event(), InputChanged = event(), TouchPinch = event() }
local Lighting = { Ambient = "sky", Brightness = 2, ClockTime = 12, GlobalShadows = true }
function Lighting:FindFirstChildOfClass()
	return nil
end

local env = Loader.Environment
local problems = {}
env.workspace = workspace
env.typeof = typeof
env.warn = function(...)
	table.insert(problems, table.concat({ ... }, " "))
end
env.os = {
	clock = function()
		return now
	end,
	time = function()
		return 1798150000 + math.floor(now)
	end,
}
env.task = {
	spawn = function(fn, ...)
		fn(...)
	end,
	defer = function(fn, ...)
		fn(...)
	end,
	delay = function() end,
	wait = function() end,
}
local seed = 11
local function roll()
	seed = (seed * 48271) % 2147483647
	return seed / 2147483647
end
env.Random = {
	new = function()
		return {
			NextNumber = function(_, from, to)
				return (from or 0) + ((to or 1) - (from or 0)) * roll()
			end,
			NextUnitVector = function()
				return Vector3.new(roll() - 0.5, roll() - 0.5, roll() - 0.499).Unit
			end,
		}
	end,
}
local systems = {
	ReplicatedStorage = {
		Shared = node("src/shared"),
		WaitForChild = function()
			return node("src/shared")
		end,
	},
	Players = Players,
	Lighting = Lighting,
	UserInputService = input,
	GuiService = { ReducedMotionEnabled = false },
	StarterGui = { SetCoreGuiEnabled = function() end },
	RunService = {
		Heartbeat = heartbeat,
		Stepped = event(),
		PreSimulation = event(),
		BindToRenderStep = function(_, name, _, step)
			if name == "TownDeep" then
				frame = step
			end
		end,
	},
}
env.game = {
	GetService = function(_, name)
		-- No AssetService here: MeshKit makes nothing, and everything is drawn with plain pieces
		return if name == "AssetService" then {} else assert(systems[name], name)
	end,
}

-- The network, without a delay ------------------------------------------------------------------------------------------

local RemoteConfig = table.clone(Loader.Require("src/shared/Config/RemoteConfig.luau"))
for _, name in
	{
		"DeepEnter",
		"DeepLeave",
		"DeepHit",
		"DeepDash",
		"BuyPower",
		"DeepState",
		"DeepEvents",
		"DeepMoves",
		"DeepCrew",
		"DeepSkill",
	}
do
	RemoteConfig[name] = RemoteConfig[name] or {}
end
Loader.Replace("src/shared/Config/RemoteConfig.luau", RemoteConfig)

local toServer, toClient, sent, news = {}, {}, {}, {}
local bytes = 0
local Remotes = {
	OnServerEvent = function(name, handler)
		toServer[name] = handler
	end,
	OnClientEvent = function(name, handler)
		toClient[name] = handler
	end,
	FireServer = function(name, ...)
		toServer[name](player, ...)
	end,
	FireClient = function(name, _, payload, tone)
		sent[name] = (sent[name] or 0) + 1
		if name == "Notify" then
			news.Notify = { payload, tone }
			toClient.Notify(payload, tone)
			return
		elseif name == "DeepEvents" then
			for _, item in payload do
				news[item.Kind] = item
				news[item.Kind .. "Count"] = (news[item.Kind .. "Count"] or 0) + 1
			end
		elseif name == "DeepState" then
			news.State = payload
		else
			bytes += buffer.len(payload)
		end
		toClient[name](payload)
	end,
}
Loader.Replace("src/shared/Remotes.luau", Remotes)

-- The screen, as a list of what it was told -----------------------------------------------------------------------------------

local screen = { Notices = {}, Marks = {} }
-- The levels the server made, to help the hero along
local made = {}
do
	local rules = table.clone(Loader.Require("src/shared/Sim/DeepSim.luau"))
	local makeLevel = rules.NewLevel
	rules.NewLevel = function(number, ...)
		made[number] = makeLevel(number, ...)
		return made[number]
	end
	Loader.Replace("src/shared/Sim/DeepSim.luau", rules)
end

local actions
local isOpen = false
local view = {}
Loader.Replace("src/client/Ui/DeepView.luau", {
	new = function(_, given)
		actions = given
		return view
	end,
})
function view.Layout() end
function view.Mode(mode)
	screen.Mode = mode
end
function view.State(state)
	screen.State = state
end
function view.Tick(_, marks)
	screen.Marks = marks
end
function view.Near(place)
	screen.Near = place
end
function view.OpenAnvil()
	isOpen = true
end
function view.OpenLift(options)
	isOpen = true
	screen.Lift = options
end
function view.Close()
	isOpen = false
end
function view.IsOpen()
	return isOpen
end
function view.Say(name, text)
	screen.Said = { Name = name, Text = text }
end
function view.OpenShelf()
	isOpen = true
	screen.Shelf = true
end
function view.Notice(text)
	table.insert(screen.Notices, text)
end
function view.Banner(title)
	screen.Banner = title
end
function view.Wake(name)
	screen.Wake = name
end
function view.Hurt() end
function view.Down()
	screen.Down = true
end
function view.Boss(list)
	screen.Bosses = list
end
function view.Covered()
	return 0.25
end
function view.Goal(text)
	screen.Goal = text
end
function view.Loot(goods)
	screen.Loot = goods
end
Loader.Replace("src/client/Ui/Screen.luau", {
	Input = function()
		return "Keys"
	end,
	Mount = function(_, _, layout)
		layout(1280, 720, "Keys", { Root = {} })
	end,
})
Loader.Replace("src/client/Ui/Feel.luau", { Buzz = function() end })
Loader.Replace("src/client/Ui/Settings.luau", {
	Get = function()
		return true
	end,
	GetQuality = function()
		return "Medium"
	end,
})
Loader.Replace(
	"src/client/Ui/Theme.luau",
	setmetatable({}, {
		__index = function(_, name)
			return if name == "Heading"
				then roblox.Font.fromEnum(roblox.Enum.Font.Merriweather)
				else roblox.Color3.new(1, 1, 1)
		end,
	})
)

-- Bodies ----------------------------------------------------------------------------------------------------------------------

local DeepConfig = Loader.Require("src/shared/Config/DeepConfig.luau")
local EndlessConfig = Loader.Require("src/shared/Config/Deep/Endless.luau")
local DeepMap = Loader.Require("src/shared/Sim/DeepMap.luau")
local DeepPlace = Loader.Require("src/shared/DeepPlace.luau")
local RULES, CAMP = DeepConfig.Rules, DeepConfig.Camp
local STAND = 12.8

local body
local function newBody(at)
	local model = roblox.Instance.new("Model")
	for name, up in { UpperTorso = 0, HumanoidRootPart = -1 } do
		local part = roblox.Instance.new("Part")
		part.Name, part.Size = name, Vector3.new(8, 6.4, 4)
		part.CFrame, part.Position = CFrame.new(0, up, 0), Vector3.new(0, up, 0)
		part.AssemblyLinearVelocity = Vector3.zero
		part.LocalTransparencyModifier = 0
		part.Parent = model
		if name == "UpperTorso" then
			model.PrimaryPart = part
		end
	end
	model.Parent = workspace
	player.Character = model
	body = { Model = model, Push = Vector3.zero, Share = 1, Fighting = false, Tier = 3, At = at }
	moveTo(model, CFrame.new(at))
end
newBody(Vector3.new(0, STAND, 0))

local BodyService = {}
function BodyService:GetHost()
	return body and body.Model, 0
end
function BodyService:IsHero()
	return body ~= nil and body.Errand ~= nil
end
function BodyService:BecomeHero(_, spot, errand)
	body.Errand, body.Back = errand, body.At
	BodyService:Teleport(player, spot)
	return true
end
function BodyService:BecomeGolem()
	if body and body.Errand then
		body.Errand = nil
		body.At = body.Back
		moveTo(body.Model, CFrame.new(body.At))
	end
end
function BodyService:SetFighting(_, on)
	if body then
		body.Fighting = on
	end
end
function BodyService:SetSpeedShare(_, share)
	body.Share = share
end
function BodyService:Teleport(_, spot)
	assert(spot.X == spot.X, "bad place")
	body.At = spot.Position + Vector3.new(0, STAND, 0)
	body.Push = Vector3.zero
	moveTo(body.Model, spot + Vector3.new(0, STAND, 0))
end
function BodyService:Push(_, velocity)
	body.Push += Vector3.new(velocity.X, 0, velocity.Z)
end

-- The part of TownService that the Deep talks to, on real rules; kingdom_server_test has the real one
local KingdomSim = Loader.Require("src/shared/Sim/KingdomSim.luau")
local town = KingdomSim.new(player.UserId, "Tester")
local TownService = { MayUseAnvil = nil }
local Parties = Loader.Require("src/shared/Sim/Parties.luau")
local Gear = Loader.Require("src/shared/Sim/Gear.luau")
town.People.Settlers = 20
town.Army.Spears = 4
function TownService:LeadParty(_, ...)
	return Parties.Lead(town, ...)
end
function TownService:ReturnParty(_, id, hurt)
	Parties.Return(town, id, hurt)
end
function TownService:TeachHero(_, hero, experience)
	Parties.Teach(town, hero, experience)
	return Parties.HeroLevel(town, hero)
end
function TownService:GetHeroRank()
	return 3
end
function TownService:GetGift(_, hero)
	return Gear.GiftOf(town, hero)
end
function TownService:FindGear(_, level, source, day, hero)
	local id = Gear.Find(town, level, source, day, hero, 0.5, 0.5)
	return id, if id then Gear.Count(town, id) else 0
end
function TownService:GetState()
	return town
end
function TownService:Deposit(_, goods)
	return KingdomSim.Deposit(town, goods)
end
function TownService:GetPower()
	return town.Power
end
function TownService:CountDeep(_, counts)
	KingdomSim.CountDeep(town, counts)
end
function TownService:GetFinds()
	return town.Totals.Finds
end
function TownService:GetDeepest()
	return math.max(1, town.Totals.Deepest)
end
function TownService:GetDepth()
	return town.Totals.Depth or 0
end
toServer.BuyPower = function(who, id)
	local may, why = TownService.MayUseAnvil(who)
	local done = false
	if may then
		done, why = KingdomSim.BuyPower(town, id)
	end
	if not done then
		Remotes.FireClient("Notify", who, why, "Bad")
	end
end

local services = {
	BodyService = BodyService,
	TownService = TownService,
	BattleService = {
		IsFighting = function()
			return false
		end,
	},
}
local DeepService = Loader.Require("src/server/Services/DeepService.luau")
local DeepController = Loader.Require("src/client/Controllers/DeepController.luau")
DeepService:Init(services)
DeepService:Start()
DeepController:Init({
	TownStore = {
		Mine = function()
			return town
		end,
		MyHost = function()
			return body and body.Model
		end,
		HostOf = function(id)
			return if id == player.UserId and body then body.Model else nil
		end,
	},
	SoundController = {
		Play = function(name)
			assert(Loader.Require("src/shared/Config/SoundConfig.luau")[name], `no sound {name}`)
		end,
	},
	CameraController = { Shake = function() end, SetAway = function() end },
	PartyController = {
		Open = function()
			screen.Party = true
		end,
		IsOpen = function()
			return false
		end,
	},
})
DeepController:Start()

-- Playing ---------------------------------------------------------------------------------------------------------------------

local KeyCode = roblox.Enum.KeyCode
local function key(code, down)
	(if down then input.InputBegan else input.InputEnded):Fire({ KeyCode = code, UserInputType = "None" }, false)
end

local walk = Vector3.zero -- studs per second
local mostParts, serverSeconds, frames = 0, 0, 0
local function map()
	return Loader.Require("src/client/Deep/DeepWorld.luau").Map()
end

local function tick()
	now += STEP
	if body then
		local step = (walk * body.Share + body.Push) * STEP
		body.Push *= 0.8
		local at = body.At + step
		local level = screen.State and screen.State.Level
		local open = true
		if level and level > 0 and map() and DeepController.IsDeep() then
			local x, z = DeepPlace.ToLocal(level, at)
			open = DeepMap.IsOpen(map(), x, z)
		end
		if open and step.Magnitude > 0 then
			body.At = at
			local way = if walk.Magnitude > 1 then walk.Unit else body.Model:GetPivot().LookVector
			moveTo(body.Model, env.CFrame.lookAt(at, at + way))
		end
		camera.CFrame = env.CFrame.lookAt(body.At + Vector3.new(0, 20, 40), body.At)
	end
	local begun = os.clock()
	heartbeat:Fire(STEP)
	serverSeconds += os.clock() - begun
	frame(STEP)
	frames += 1
	if frames % 60 == 0 then
		local count = 0
		for _, item in workspace:GetDescendants() do
			count += if item:IsA("BasePart") then 1 else 0
		end
		mostParts = math.max(mostParts, count)
	end
end

local function wait(seconds)
	for _ = 1, math.ceil(seconds / STEP) do
		tick()
	end
end

local field, fieldGoal = nil, nil
-- One step towards a place of the level, round the corners. True when there.
local function towards(x, z, reach)
	local level = screen.State.Level
	local hereX, hereZ = DeepPlace.ToLocal(level, body.At)
	local far = math.sqrt((x - hereX) ^ 2 + (z - hereZ) ^ 2)
	if far <= reach then
		walk = Vector3.zero
		return true
	end
	local goalX, goalZ = x, z
	local chart = map()
	if level > 0 and not DeepMap.Clear(chart, hereX, hereZ, x, z) then
		local goal = DeepMap.CellAt(chart.Size, x, z)
		if goal ~= fieldGoal then
			field, fieldGoal = DeepMap.Field(chart, goal, math.huge), goal
		end
		local cell = DeepMap.CellAt(chart.Size, hereX, hereZ)
		local best = field[cell] or math.huge
		goalX, goalZ = DeepMap.Middle(chart.Size, cell)
		for _, next in { cell - chart.Size, cell + chart.Size, cell - 1, cell + 1 } do
			if field[next] and field[next] < best then
				best = field[next]
				goalX, goalZ = DeepMap.Middle(chart.Size, next)
			end
		end
	end
	local way = Vector3.new(goalX - hereX, 0, goalZ - hereZ)
	walk = if way.Magnitude > 0.1 then way.Unit * math.min(46, way.Magnitude / STEP) else Vector3.zero
	return false
end

local function goTo(x, z, reach, seconds)
	local ends = now + seconds
	while now < ends do
		if screen.State.Down or towards(x, z, reach) then
			break
		end
		tick()
	end
	walk = Vector3.zero
	tick()
end

local function bagged()
	local count = 0
	for _, amount in screen.State.Bag do
		count += amount
	end
	return count
end

-- Mines with the key held down until the bag is this full.
local function mine(goal, seconds)
	local ends = now + seconds
	key(KeyCode.F, true)
	while now < ends and bagged() < goal and not screen.State.Down and screen.State.Level > 0 do
		local chart, best, least = map(), nil, math.huge
		local hereX, hereZ = DeepPlace.ToLocal(screen.State.Level, body.At)
		for index, vein in chart.Veins do
			local far = (vein.X - hereX) ^ 2 + (vein.Z - hereZ) ^ 2
			if DeepConfig.Veins[vein.Kind].Pick == 0 and far < least and not (screen.Gone or {})[index] then
				best, least = index, far
			end
		end
		local vein = chart.Veins[best]
		towards(vein.X + vein.DX * 7, vein.Z + vein.DZ * 7, 4)
		tick()
		if news.VeinBroken then
			screen.Gone = screen.Gone or {}
			screen.Gone[news.VeinBroken.Vein] = true
			news.VeinBroken = nil
		end
	end
	walk = Vector3.zero
	key(KeyCode.F, false)
end

-- The visit ---------------------------------------------------------------------------------------------------------------------

wait(0.2)
check(screen.Mode == "Door" and screen.Near == nil, "on the island there is only the Deep button")
body.At = DeepConfig.Door.Position + Vector3.new(12, STAND, 0)
moveTo(body.Model, CFrame.new(body.At))
wait(0.1)
check(screen.Near == "Door", "the stair offers the way down")
key(KeyCode.E, true)
wait(0.2)
check(screen.Party and not DeepService:IsDeep(player), "there one chooses who goes along")
toServer.DeepEnter(player, 0)
wait(0.2)
check(not DeepService:IsDeep(player), "nobody goes down without a party")
DeepService:Lead(player, 1, "Fieldstone", { Spears = 9 })
check(not DeepService:IsDeep(player) and body.Errand == nil, "nor with soldiers there are none of")
local CREW = { Spears = 3, Settlers = 4 }
DeepService:Lead(player, 1, "Fieldstone", CREW)
wait(1.5)
check(screen.Mode == "Mine" and screen.State.Level == 1, "the party is on level 1")
check(DeepService:IsDeep(player) and DeepController.IsDeep(), "both sides know it")
check(body.Errand and body.Errand.Kind == "Fieldstone" and body.Fighting, "the player is the hero, and doors are shut")
check(#town.Expeditions == 1 and town.Expeditions[1].Led, "the town knows who is away")
local function mates()
	local folder = workspace:FindFirstChild("DeepParty")
	return if folder then #folder:GetChildren() else 0
end
check(mates() == 14, `seven people of two pieces each, not {mates()}`)
check(screen.State.Party.Up.Spears == 3 and screen.State.Party.Up.Settlers == 4, "the screen shows who is there")
actions.Go(0)
wait(1.5)
check(screen.Mode == "Camp" and screen.State.Level == 0, "the lift goes to the camp")
check(mates() == 14, "they sit round the fire")
check(Lighting.Brightness < 1 and player.CameraMaxZoomDistance < 60, "it is dark, and the camera stays under the roof")

toServer.DeepEnter(player, 1)
wait(0.2)
check(screen.State.Level == 0, "no riding from the far side of the camp")
goTo(CAMP.Anvil.X - 14, CAMP.Anvil.Z, 6, 6)
check(screen.Near == "Anvil", "the anvil can be used")
goTo(CAMP.Lift.X, CAMP.Lift.Z + 8, 6, 6)
check(screen.Near == "Lift", "the lift can be used")
actions.Use("Lift")
check(isOpen and screen.Lift.Deepest == 1, "it shows how far one may go")
check(screen.Lift.Risk[3] == "Too weak.", "and that a new hero is too weak for level 3")
wait(2)
for _, bad in { 2, 5, 6, -1, 1.5, "1", 0 / 0 } do
	toServer.DeepEnter(player, bad)
end
toServer.DeepEnter(player)
wait(0.2)
check(screen.State.Level == 0, "no way to what is not open yet")
actions.Go(1)
wait(1.5)
check(screen.State.Level == 1 and screen.Mode == "Mine" and map() ~= nil, "on level 1, with its map")
check(#map().Lurkers == 0, "nobody is told where something lurks")
check(#screen.Marks >= 1, "the compass shows the shaft")

for _, bad in { "north", 0 / 0, Vector3.new(0 / 0, 0, 1), Vector3.zero, Vector3.new(1e9, 0, 0), {} } do
	toServer.DeepHit(player, bad)
	toServer.DeepDash(player, bad)
end
toServer.DeepHit(player)
check(news.Swing == nil and news.Dash == nil, "nonsense moves nothing")

mine(20, 120)
check(bagged() >= 20, `mined {bagged()} pieces`)
check(news.VeinHitCount and news.LootCount, "veins cracked and burst")
wait(1)
key(KeyCode.Q, true)
wait(0.3)
check(news.Dash ~= nil, "dashed")
key(KeyCode.R, true)
wait(0.3)
check(news.Skill and news.Skill.Name == "Fieldstone" and screen.State.Party.Skill > 15, "the rune was called")
key(KeyCode.R, true)
wait(0.3)
check(news.SkillCount == 1, "and needs its time")
check((town.Heroes and town.Heroes.Fieldstone or 0) > 0, "the hero learns")

local home = screen.State.Goods.Stone
goTo(map().Entry.X, map().Entry.Z, 6, 40)
wait(1)
check(town.Totals.Mined >= 20 and town.Totals.Deepest == 1, "the town counts what was mined, and how deep")
check(news.Banked ~= nil and bagged() == 0 and screen.State.Goods.Stone > home, "the lift takes the haul home")

-- Into the rock: the body must come back
local chart, wall = map(), nil
for column = 1, chart.Size - 2 do
	local x, z = DeepMap.Middle(chart.Size, 5 * chart.Size + column + 1)
	if
		not DeepMap.IsOpen(chart, x, z)
		and not DeepMap.IsOpen(chart, x + 16, z)
		and not DeepMap.IsOpen(chart, x - 16, z)
	then
		wall = DeepPlace.ToWorld(1, x, z)
		break
	end
end
body.At = wall + Vector3.new(0, STAND, 0)
moveTo(body.Model, CFrame.new(body.At))
wait(1.5)
local x, z = DeepPlace.ToLocal(1, body.At)
check(DeepMap.IsOpen(chart, x, z), "nobody hides in the rock")

goTo(map().Shaft.X, map().Shaft.Z, 6, 60)
wait(0.6)
if screen.State.Down or screen.State.Level == 0 then
	-- Met too many on the way; that may happen
	print("      (knocked out on the way to the shaft, trying again)")
	wait(5)
	goTo(CAMP.Lift.X, CAMP.Lift.Z + 8, 6, 10)
	actions.Go(1)
	wait(1.5)
	goTo(map().Shaft.X, map().Shaft.Z, 6, 60)
	wait(0.6)
end
check(screen.State.Lift == "Shaft" and screen.State.Deepest == 1, "the shaft is barred by the guardian")
wait(2)
toServer.DeepEnter(player, 2)
wait(1)
check(screen.State.Level == 1, "nobody rides through a barred shaft")
KingdomSim.CountDeep(town, { Finds = 1 }) -- as if the guardian had fallen
wait(1)
check(screen.State.Lift == "Shaft" and screen.State.Deepest == 2, "with the guardian beaten, the shaft opens level 2")
wait(2)
actions.Go(2)
wait(1.5)
screen.Gone = nil
check(screen.State.Level == 2 and map().Level == 2, "rode down to level 2")

-- Stands still with a full bag until it goes wrong
mine(12, 90)
local before = bagged()
local waited = 0
while not screen.State.Down and waited < 400 do
	tick()
	waited += STEP
end
check(screen.State.Down and screen.Down, `standing still ends badly, after {math.floor(waited)} seconds`)
before = math.max(before, bagged())
wait(RULES.DownSeconds + 1)
check(screen.State.Level == 0 and not screen.State.Down, "woke up in the camp")
local stash = screen.State.Stash
check(stash and stash.Level == 2 and stash.Count >= before / 2 - 1, "half of the bag stayed behind")
goTo(CAMP.Lift.X, CAMP.Lift.Z + 8, 6, 10)
wait(1)
actions.Go(2)
wait(1.5)
goTo(stash.X, stash.Z, 5, 60)
wait(0.6)
check(screen.State.Stash == nil or screen.State.Down, "and can be fetched")

-- The body is lost
screen.State.Down = false
local old = body
body, player.Character = nil, nil
old.Model:Destroy()
wait(1)
newBody(Vector3.new(0, 60, -1500))
wait(1)
check(not DeepService:IsDeep(player) and not DeepController.IsDeep(), "whoever loses the hero is the golem again")
check(#town.Expeditions == 0, "and the party is home")
town.Hurt = nil
DeepService:Lead(player, 1, "Clay", { Settlers = 2 })
wait(1.5)
check(screen.State.Level == 1 and screen.State.Party.Hero == "Clay", "another hero sets out")
actions.Go(0)
wait(1.5)

-- The endless depths, started behind the second landmark
actions.Leave()
wait(0.5)
town.Hurt = nil
KingdomSim.CountDeep(town, { Depth = 16 })
DeepService:Lead(player, 16, "Clay", { Settlers = 2 })
wait(1.5)
check(screen.State.Level == 16 and made[16] ~= nil, `a party starts on floor 16 ({news.Notify and news.Notify[1]})`)
check(screen.State.Goal and screen.State.Goal.Need > 0 and screen.Goal, `it is told what to do: {screen.Goal}`)
check(
	workspace.DeepFloors:FindFirstChild("Floor16") and workspace.DeepFloors:FindFirstChild("Floor17"),
	"on solid ground"
)
local function toShaft()
	local here, shaft = made[screen.State.Level], map().Shaft
	for _ = 1, 90 do
		here.Mobs = {}
		for _, miner in here.Miners do
			miner.Health = miner.Stats.Health
			miner.SafeUntil = here.Clock + 1.5 -- one trap is enough for a beginner down here
		end
		goTo(shaft.X, shaft.Z, 6, 1)
	end
	wait(0.6)
	check(screen.State.Lift == "Shaft", `floor {here.Number}: one can walk to the shaft`)
end
toShaft()
actions.Go(17)
wait(1.5)
check(screen.State.Level == 16, "the shaft waits for the goal")
wait(2)
for floor = 16, 20 do
	made[floor].Goal.Done = made[floor].Goal.Need
	if floor > 16 then
		toShaft()
	end
	actions.Go(floor + 1)
	wait(1.5)
	check(screen.State.Level == floor + 1 and screen.State.Depth == floor + 1, `down to floor {floor + 1}, a record`)
end
check(town.Totals.Depth == 21 and news.RecordCount == 5 and news.LandmarkCount == 1, "and a mark for the landmark")
check(town.Totals.Deepest == 5, "the levels are counted by themselves")
toServer.DeepEnter(player, 99)
wait(0.5)
check(screen.State.Level == 21, "nobody jumps ahead")
actions.Go(0)
wait(1.5)
check(screen.State.Level == 0, "and back to the camp")
wait(EndlessConfig.KeepSeconds + EndlessConfig.GroundSeconds + 2)
check(workspace.DeepFloors:FindFirstChild("Floor18") == nil, "the ground of floors nobody is on is cleared away")
check(
	workspace.DeepFloors:FindFirstChild("Floor21") and workspace.DeepFloors:FindFirstChild("Floor5"),
	"but not where one may start, nor of the levels"
)

-- The anvil
local power = screen.State.Power.Skin or 0
local health = screen.State.MaxHealth
for _ = 1, 2 do
	toServer.BuyPower(player, "Skin")
end
toServer.BuyPower(player, "Wings")
toServer.BuyPower(player, 4)
wait(0.6)
if (screen.State.Power.Skin or 0) > power then
	check(screen.State.MaxHealth > health, "thicker skin, more health")
else
	check(news.Notify ~= nil, `the anvil says what is missing: {news.Notify and news.Notify[1]}`)
end

actions.Leave()
wait(0.5)
check(not DeepController.IsDeep() and not DeepService:IsDeep(player), "home again")
check(body.Errand == nil and not body.Fighting and body.Share == 1, "the body is as it was")
check(#town.Expeditions == 0, "the party is home")
check(Lighting.Ambient == "sky" and Lighting.Brightness == 2 and Lighting.GlobalShadows, "so is the light")
check(player.CameraMaxZoomDistance == 140 and screen.Mode == "Door", "and the camera")
toServer.BuyPower(player, "Skin")
check(string.find(news.Notify[1], "anvil", 1, true), "no anvil on the island")
check(workspace:FindFirstChild("Deep") == nil, "nothing of the mine is left on the screen")
local left = 0
for _, item in workspace:GetChildren() do
	left += if item.Name == "DeepMobs" or item.Name == "DeepParty" then 1 else 0
end
check(left == 0, "no mobs and nobody of the party either")

-- Leaving the game from down there
wait(3)
DeepService:Lead(player, 1, "Clay", { Settlers = 2 })
wait(1)
check(DeepService:IsDeep(player), "and down once more")
Players.PlayerRemoving:Fire(player)
wait(0.5)
check(not DeepService:IsDeep(player), "whoever leaves the game is gone")
-- The head of every guardian is below the panels, on a computer and on a phone held either way
do
	local DeepCamera = Loader.Require("src/client/Deep/DeepCamera.luau")
	local CAMERA = Loader.Require("src/shared/Config/Deep/Feel.luau").Camera
	local screens = {
		{ Name = "computer", Covered = 0.2, Upright = 1 },
		{ Name = "phone upright", Covered = 0.29, Upright = CAMERA.Upright },
		{ Name = "phone on its side", Covered = 0.34, Upright = 1 },
	}
	local half = math.tan(math.rad(35))
	for _, screenKind in screens do
		local worst, highest, lowest = -1, 0, 1
		for name, kind in DeepConfig.Mobs do
			for _, away in if kind.Boss then { 14, 30, 60 } else {} do
				local feet = Vector3.zero
				local head = Vector3.new(0, kind.Height * CAMERA.Fit.Rears, -away)
				local aim = Vector3.new(0, CAMERA.High, -math.min(away * 0.4, CAMERA.Guardian.Most))
				local roof = CAMERA.Top / math.sin(math.rad(CAMERA.First))
				local far = math.min(CAMERA.Far * CAMERA.Guardian.Further * screenKind.Upright, roof)
				local most = math.max(far, math.min(CAMERA.Far * CAMERA.Fit.Furthest * screenKind.Upright, roof))
				local covered = screenKind.Covered
				local wide, up = DeepCamera.Fit(aim, 0, CAMERA.First, far, most, { head }, feet, 70, covered)
				local frame = DeepCamera.Frame(aim, 0, CAMERA.First, wide) * CFrame.new(0, up, 0)
				local high, foot = frame:PointToObjectSpace(head), frame:PointToObjectSpace(feet)
				local over = high.Y / -high.Z / half - (1 - 2 * covered)
				if over > 0 then
					print(`      {screenKind.Name}: {name} at {away}, {math.floor(over * 50)}% too high`)
				end
				worst, highest = math.max(worst, over), math.max(highest, wide)
				lowest = math.min(lowest, foot.Y / -foot.Z / half)
			end
		end
		check(lowest > -0.65, `{screenKind.Name}: the hero stays well on the screen`)
		check(worst <= 0, `{screenKind.Name}: no guardian's head is hidden, at most {math.floor(highest)} studs away`)
	end
end

for _, problem in problems do
	print("      warned: " .. problem)
end
check(#problems == 0, "no warnings")

print(
	string.format(
		"%.0f seconds played | server %.3f ms a step | most parts %d | a second: %.1f DeepEvents, %.1f DeepMoves with %.0f bytes, %.1f DeepState",
		now - 1000,
		serverSeconds / frames * 1000,
		mostParts,
		sent.DeepEvents / (now - 1000),
		sent.DeepMoves / (now - 1000),
		bytes / sent.DeepMoves,
		sent.DeepState / (now - 1000)
	)
)
print(if failed == 0 then "deep run: all checks passed" else `deep run: {failed} checks failed`)
process.exit(if failed == 0 then 0 else 1)
