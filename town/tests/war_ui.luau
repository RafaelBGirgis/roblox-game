-- Plays the war's screen without Roblox: the real controller, screen, map and sheets against a pretend server and picture, on
-- phones, tablets and monitors. Checks that every key can be hit, nothing covers anything else and taps become the right orders.
--   lune run tests/war_ui.luau            # the checks
--   lune run tests/war_ui.luau /tmp/war   # and every page as JSON for tests/preview/ui.mjs
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Fake = require("./ui_fake")

local out = process.args[1]
local check, node, load = Fake.check, Fake.node, Fake.load
local Enum, Vector3, Vector2, CFrame = roblox.Enum, roblox.Vector3, roblox.Vector2, roblox.CFrame
local ME, FOE = Fake.Me, -300
local W, H = 375, 650

local step
local listeners, calls, brokenCamera = {}, {}, nil
local inputBegan, tapped = Fake.signal(), Fake.signal()
local services = Fake.services
services.CollectionService = {
	GetTagged = function()
		return {}
	end,
}
services.RunService = {
	RenderStepped = {
		Connect = function(_, fn)
			step = fn
		end,
	},
	BindToRenderStep = function(_, _, _, fn)
		brokenCamera = fn
	end,
	UnbindFromRenderStep = function()
		brokenCamera = nil
	end,
}
services.UserInputService.InputBegan = inputBegan
services.UserInputService.TouchTapInWorld = tapped
for _, name in { "InputEnded", "InputChanged", "WindowFocusReleased", "TouchEnded" } do
	services.UserInputService[name] = Fake.signal()
end
services.UserInputService.GetMouseLocation = function()
	return Vector2.new(400, 300)
end
services.UserInputService.MouseEnabled, services.UserInputService.TouchEnabled = true, false
local down = {}
services.UserInputService.IsKeyDown = function(_, code)
	return down[code] == true
end
services.UserInputService.GetFocusedTextBox = function() end
services.Players.LocalPlayer.WaitForChild = function()
	return nil
end
services.GuiService.GetGuiInset = function()
	return Vector2.new(0, 0)
end
-- A camera that looks straight down on (0, 0) from 1,000 studs: one pixel is one stud
local viewport = Vector2.new(800, 600)
local overX, overZ = 0, 0
local function cameraAt(x, z)
	overX, overZ = x, z
end
local camera = {
	ViewportSize = viewport,
	FieldOfView = 2 * math.deg(math.atan(0.3)),
	CFrame = { LookVector = Vector3.new(0, -0.6, -0.8), Position = Vector3.new(0, 1000, 0) },
	WorldToViewportPoint = function(_, at)
		return Vector3.new(400 + at.X - overX, 300 + at.Z - overZ, 1000), true
	end,
	ViewportPointToRay = function(_, x, y)
		return { Origin = Vector3.new(x - 400 + overX, 1000, y - 300 + overZ), Direction = Vector3.new(0, -1, 0) }
	end,
}
local world = {
	_children = {},
	CurrentCamera = camera,
	GetAttribute = function(_, name)
		return name == "OpenAllPlaces"
	end,
	Raycast = function(_, origin)
		return { Position = Vector3.new(origin.X, 0, origin.Z) }
	end,
}
Fake.World(world)
Fake.replaced["src/shared/Remotes.luau"] = {
	OnClientEvent = function(name, fn)
		listeners[name] = fn
	end,
	FireServer = function(...)
		table.insert(calls, { ... })
	end,
}
local field = { Marks = 0, Chosen = {}, Gone = false }
Fake.replaced["src/client/War/WarField.luau"] = {
	new = function()
		local view
		return {
			Start = function(new)
				view = new
			end,
			ColorOf = function(side)
				return if side == ME
					then roblox.Color3.fromRGB(80, 160, 90)
					elseif side == FOE then roblox.Color3.fromRGB(180, 60, 60)
					else roblox.Color3.fromRGB(150, 150, 150)
			end,
			MenAt = function()
				return {}
			end,
			SquadAt = function(id)
				local squad = view.Squads[id]
				return squad and Vector3.new(squad.X, 0, squad.Z)
			end,
			BodyAt = function(id)
				local body = view.Bodies[id]
				return body and CFrame.new(body.X, 0, body.Z)
			end,
			Mark = function()
				field.Marks += 1
			end,
			Event = function() end,
			Update = function() end,
			SetFocus = function() end,
			SetAim = function() end,
			AwayFrom = function(id, x, z)
				local squad = view.Squads[id]
				return math.sqrt((squad.X - x) ^ 2 + (squad.Z - z) ^ 2)
			end,
			Stands = function(id)
				local squad = view.Squads[id]
				return { Vector3.new(squad.X, 0, squad.Z) }
			end,
			SetChosen = function(list)
				field.Chosen = list
			end,
			Step = function() end,
			Rebuild = function() end,
			Destroy = function()
				field.Gone = true
			end,
		}
	end,
}
local modeKit = nil
Fake.replaced["src/client/Modes/Kingdoms.luau"] = {
	Start = function(kit)
		modeKit = kit
		kit.Goal("Hold four kingdoms, or take your rival's gemstone.", 0.5)
		kit.Clock(1200)
		check(kit.Free().W >= 172 and kit.Free().H >= 176, "too little room for the mode")
	end,
	Told = function()
		error("a mode that breaks")
	end,
}

local away, entered, fightView = false, false, nil
local led, steered = false, nil
local Controller = load(node("src/client/Controllers/ModeController"))
Controller:Init({
	TownStore = {
		Mine = function()
			return { MostPeople = 500 }
		end,
		BodyOf = function() end,
	},
	CameraController = {
		SetAway = function(on)
			away = on
		end,
		Shake = function() end,
		SetFight = function(units)
			fightView = units
		end,
	},
	HeftController = {
		Lead = function(on)
			led = on
		end,
		Steer = function(way)
			steered = way
		end,
	},
	BattleController = {
		Enter = function()
			entered = true
		end,
	},
})
local relayouts = Fake.Relayouts
local function layout(w, h)
	W, H = w, h
	for _, fn in relayouts do
		fn(w, h, Fake.Input)
	end
end
layout(W, H)
Controller:Start()

local function tap(name: string)
	local item = Fake.find(name, W, H)
	check(item, `no key {name}`)
	item.Thing.Activated:Fire()
end
local function last()
	return calls[#calls]
end
local function key(code)
	inputBegan:Fire({ KeyCode = code, UserInputType = Enum.UserInputType.Keyboard, Position = Vector3.zero }, false)
end
local function click(x, z)
	tapped:Fire(Vector2.new(400 + x, 300 + z), false)
end

-- The sheet with the modes
check(Controller.OpenSheet(), "no sheet")
check(Controller.IsSheetOpen(), "the sheet is not open")
tap("GoBattle")
check(entered and not Controller.IsSheetOpen(), "no way to Battle Isle")
Controller.OpenSheet()
tap("GoKingdoms")
check(last()[1] == "ModeGo" and last()[2] == "Kingdoms", "the war did not start")
check(not Controller.IsOn(), "on before the server said so")
listeners.ModeState({ Id = "Kingdoms", In = true, Names = { "Me" }, Open = true })
check(Controller.IsOn(), "not on")

local RealmsConfig = load(node("src/shared/Config/RealmConfig")).Realms
local function squad(id, side, kind, x, z, men, extra)
	local new = {
		Id = id,
		Side = side,
		Kind = kind,
		Men = men,
		Most = 10,
		X = x,
		Z = z,
		Turn = 0,
		Do = "Defend",
		Fighting = false,
		Moving = false,
	}
	for name, value in extra or {} do
		new[name] = value
	end
	return new
end
local function body(id, side, x, z)
	return {
		Id = id,
		Side = side,
		Kind = "Golem",
		Name = if side == ME then "Me" else "Warlord",
		Radius = 20,
		Health = 700,
		Most = 1000,
		X = x,
		Z = z,
		Down = false,
		Safe = false,
	}
end
local function state(squads: number)
	local list = {
		squad(100, FOE, "Spears", 150, 0, 8),
	}
	for index = 1, squads do
		table.insert(
			list,
			squad(index, ME, if index % 2 == 0 then "Archers" else "Spears", -150 + index * 12, 200, index % 10 + 1, {
				Moving = true,
				ToX = 0,
				ToZ = 100,
				Fighting = index == 3,
			})
		)
	end
	local places = {}
	local index = 0
	for id in RealmsConfig do
		index += 1
		table.insert(places, {
			Id = id,
			Name = id,
			X = -300 + index * 80,
			Z = -200,
			Radius = 30,
			Owner = if index == 1 then ME else 0,
			Income = 10,
			Share = if index == 2 then 0.4 else 0,
		})
	end
	return {
		Clock = 10,
		Sides = {
			{ Id = ME, Name = "Me", Team = 1, Color = "Mine", Supplies = 250, PerMinute = 60 },
			{ Id = FOE, Name = "Warlord", Team = 2, Color = "Foe", PerMinute = 0 },
			{ Id = 0, Name = "Nobody", Team = 0, Color = "None", PerMinute = 0 },
		},
		Squads = list,
		Bodies = { body(1, ME, 0, 220), body(2, FOE, 250, 120) },
		Places = places,
	}
end
local war = state(3)
check(#war.Places == 7, `{#war.Places} kingdoms`)
listeners.WarState(war, 10, {})
step(0.1)

-- Orders on the ground
click(0, 60)
check(last()[1] == "WarOrder" and last()[2] == "Move" and #last()[3] == 3, "a tap on the ground moves everybody")
check(math.abs(last()[4]) < 1 and math.abs(last()[5] - 60) < 1, "to the wrong place")
click(150, 0)
check(last()[2] == "Attack" and last()[6] == "Squad" and last()[7] == 100, "a tap on an enemy attacks")
click(250, 120)
check(last()[2] == "Attack" and last()[6] == "Body" and last()[7] == 2, "a tap on the enemy's golem attacks")
click(war.Places[3].X, -200)
check(last()[2] == "Capture" and last()[7] == war.Places[3].Id, "a tap in a ring captures")
click(war.Places[1].X, -200)
check(last()[2] == "Defend" and last()[7] == war.Places[1].Id, "our own ring is defended")
tap("Squad2")
click(0, 60)
check(#last()[3] == 1 and last()[3][1] == 2, "only the chosen squad")
key(Enum.KeyCode.Three)
click(0, 60)
check(#last()[3] == 2, "a second squad joins it")
tap("Follow")
check(last()[2] == "Defend" and last()[6] == "Body" and last()[7] == 1, "with me")
tap("Hold")
check(last()[2] == "Defend" and #last()[3] == 1 and last()[4] ~= nil, "hold where they stand")
tap("All")
local everybody = 0
click(0, 60)
everybody = #last()[3]
tap("All")
click(0, 60)
check(everybody > 2 and #last()[3] == everybody, "a second tap on All let some of them go")
local count

-- The golem
key(Enum.KeyCode.Q)
check(last()[1] == "WarMove" and last()[2] == "Stomp", "no stomp")
count = #calls
key(Enum.KeyCode.Q)
check(#calls == count, "stomped without a pause")
key(Enum.KeyCode.E)
check(last()[2] == "Throw" and last()[3] ~= nil, "no throw")

-- Calling, the map, a line of the server and a mode that breaks
tap("Call")
check(Fake.find("GoSpears", W, H), "no spears to call")
tap("GoSpears")
check(last()[1] == "WarRecruit" and last()[2] == "Spears", "did not call")
tap("Map")
check(Fake.find("MapFollow", W, H), "no map")
tap("MapFollow")
check(last()[2] == "Defend" and last()[6] == "Body", "with me, from the map")
count = #calls
click(0, 60)
check(#calls == count, "a tap through the map")
do
	local MapLayout = load(node("src/client/Ui/MapLayout"))
	local map = Fake.find("Map", W, H)
	for _, item in Fake.shown(W, H) do
		if item.Thing.Name == "Map" and item.Thing.ClipsDescendants then
			map = item
		end
	end
	map.Thing.AbsoluteSize = Vector2.new(map.W, map.H)
	map.Thing.AbsolutePosition = Vector2.new(map.X, map.Y)
	local fx, fy = MapLayout.At(war.Places[3].X, war.Places[3].Z)
	map.Thing.Activated:Fire({ Position = Vector3.new(map.X + fx * map.W, map.Y + fy * map.H, 0) })
	check(last()[1] == "WarOrder" and last()[4] ~= nil, "a tap on the map is no order")
end
inputBegan:Fire({ KeyCode = Enum.KeyCode.ButtonB }, true)
check(not Fake.find("MapFollow", W, H), "B closes the map")
listeners.WarSay("Not enough supplies.", "Bad")
listeners.ModeTold({})
check(Controller.IsOn(), "a broken mode ends the war")

-- Every page on every screen
local function rects()
	local list = {}
	for _, item in Fake.shown(W, H) do
		if #item.Under >= 1 and not item.Clip then
			table.insert(list, item)
		end
	end
	return list
end
local HUD = { "Supplies", "Goal", "Leave", "Follow", "Hold", "Call", "Map", "Squads", "Stomp", "Volley", "Message" }
local ON_FIELD =
	{ "Supplies", "Goal", "Leave", "Charge", "Follow", "Form", "Call", "Squads", "Stomp", "Volley", "Message" }
local fromAbove = false
local function hud(where: string, touch: boolean, bare: boolean?)
	local list, seen = {}, {}
	for _, item in rects() do
		local above = item.Under[#item.Under]
		if above.Name == "War" and (table.find(HUD, item.Thing.Name) or string.match(item.Thing.Name, "^Mode")) then
			table.insert(list, item)
			seen[item.Thing.Name] = true
			check(
				item.X >= -0.6 and item.Y >= -0.6 and item.X + item.W <= W + 0.6 and item.Y + item.H <= H + 0.6,
				`{where}: {item.Thing.Name} leaves the screen`
			)
			if item.Thing.ClassName == "TextButton" then
				check(item.W >= 43.9 and item.H >= 43.9, `{where}: {item.Thing.Name} is only {item.W} x {item.H}`)
			end
		end
	end
	for _, name in HUD do
		if name ~= "Message" and not (bare and (name == "Stomp" or name == "Volley")) then
			check(seen[name], `{where}: no {name}`)
		end
	end
	local Layouts = load(node("src/client/War/WarLayout"))
	local War = Layouts.War(W, H, touch, fromAbove)
	table.insert(
		list,
		{ Thing = { Name = "the mode's room" }, X = War.Free.X, Y = War.Free.Y, W = War.Free.W, H = War.Free.H }
	)
	local jump = load(node("src/client/Ui/Layout")).Hud(W, H, touch).Jump
	if jump and not fromAbove then
		table.insert(list, { Thing = { Name = "the jump button" }, X = jump.X, Y = jump.Y, W = jump.W, H = jump.H })
	end
	for i, a in list do
		for j = i + 1, #list do
			local b = list[j]
			local x = math.min(a.X + a.W, b.X + b.W) - math.max(a.X, b.X)
			local y = math.min(a.Y + a.H, b.Y + b.H) - math.max(a.Y, b.Y)
			local instead = a.Thing.Name == "Goal" and b.Thing.Name == "Message" and x == a.W and y == a.H
			check(x <= 0.5 or y <= 0.5 or instead, `{where}: {a.Thing.Name} covers {b.Thing.Name} by {x} x {y}`)
		end
	end
end
listeners.WarState(state(8), 11, {})
local problems = {}
-- The sheets lie over the war's screen
local function sheet(where: string)
	local under, own = Fake.root:FindFirstChild("War"), Fake.root:FindFirstChild("Mode")
	local was = under.Visible
	under.Visible, own.Visible = false, false
	local ok, problem = pcall(Fake.inspect, where, W, H)
	under.Visible, own.Visible = was, true
	check(ok, tostring(problem))
end
local screens = table.clone(Fake.Screens)
table.insert(screens, { "old-phone-sideways", 568, 320 })
local function page(name: string, look: (string) -> ())
	for _, screen in screens do
		Fake.Input = if string.find(screen[1], "monitor") or string.find(screen[1], "window") then "Keys" else "Touch"
		layout(screen[2], screen[3])
		step(0.3)
		local ok, problem = pcall(look, `{name} on {screen[1]}`)
		if not ok then
			table.insert(problems, tostring(problem))
		end
		if out then
			Fake.capture(`{name}-{screen[1]}`, W, H)
		end
	end
end
page("war", function(where)
	listeners.WarSay("Hoarhold is under attack! Send somebody there.", "Bad")
	hud(where, Fake.Input == "Touch")
end)
-- With as many keys of a mode as there can be, beside the golem's moves and instead of them
local four = {}
for index = 1, 4 do
	table.insert(four, { Id = `Key{index}`, Text = "Get off", Icon = "Flag" })
end
modeKit.Keys(four, function() end)
page("keys", function(where)
	hud(where, Fake.Input == "Touch")
end)
modeKit.Keys(four, function() end, true)
page("own keys", function(where)
	hud(where, Fake.Input == "Touch", true)
end)
modeKit.Keys({}, function() end)
-- Nobody to lead, nothing to call them with
do
	local alone = state(0)
	alone.Sides[1].Supplies = nil
	listeners.WarState(alone, 12, {})
	check(Fake.find("Follow", W, H) == nil and Fake.find("All", W, H) == nil, "keys for squads without squads")
	check(Fake.find("Call", W, H) == nil and Fake.find("Map", W, H) ~= nil, "the map is always there")
	listeners.WarState(state(8), 13, {})
	check(Fake.find("Follow", W, H) and Fake.find("All", W, H) and Fake.find("Call", W, H), "they don't come back")
end
tap("Map")
page("map", sheet)
inputBegan:Fire({ KeyCode = Enum.KeyCode.ButtonB }, true)
tap("Call")
page("calls", sheet)

-- On a battlefield there are other orders, soldiers inside the golem and no map
inputBegan:Fire({ KeyCode = Enum.KeyCode.ButtonB }, true)
listeners.ModeState({ Id = "Kingdoms", In = true, Names = { "Me" }, Open = true, Going = "Harrowmead", Fight = 0 })
step(1)
check(Fake.find("Cover", W, H), "one sees the ground being made")
listeners.ModeState({
	Id = "Kingdoms",
	In = true,
	Names = { "Me" },
	Open = true,
	Fight = 1,
	Rise = false,
	Field = { Land = "Harrowmead", Castle = "Harrowmead" },
})
for _ = 1, 30 do
	step(0.1)
end
check(Fake.find("Cover", W, H) == nil, "the cover stays")
check(modeKit.Field and modeKit.Field.Castle and next(modeKit.War.Squads) == nil, "the mode does not know the field")
do
	local fight = state(6)
	fight.Places = {}
	fight.Sides[1].Supplies = nil
	fight.Sides[1].Troops = { Spears = 24, Archers = 0, Climbers = 10 }
	for _, one in fight.Squads do
		one.Form, one.Heart = "Line", 1
	end
	listeners.WarState(fight, 14, {})
	cameraAt(modeKit.Field.X, modeKit.Field.Z)
	key(Enum.KeyCode.M)
	check(Fake.find("MapFollow", W, H) == nil, "a map of the overworld in a battle")
	tap("Charge")
	check(last()[1] == "WarOrder" and last()[2] == "Charge" and #last()[3] == 6, "no charge")
	tap("Form")
	check(last()[1] == "WarForm" and last()[3] == "Wall" and #last()[2] == 6, "no wall")
	tap("Form")
	check(last()[3] == "Loose", "not spread out")
	click(0, 60)
	check(last()[2] == "Move" and math.abs(last()[4] - modeKit.Field.X) < 1, "a tap on the field moves nobody")
	tap("Call")
	check(Fake.find("GoSpears", W, H) and not Fake.find("GoArchers", W, H), "who is inside")
	check(Fake.find("GoAll", W, H) and fightView, "no key for everybody, or no wider view")
	page("field-calls", sheet)
	inputBegan:Fire({ KeyCode = Enum.KeyCode.ButtonB }, true)
	step(10)
	HUD = ON_FIELD
	page("field", function(where)
		listeners.WarSay("Close ranks! Arrows hurt less, but they are slow.", "Info")
		hud(where, Fake.Input == "Touch")
	end)
	cameraAt(0, 0)

	-- Seen from above: a box or a click chooses, the right button sends, a finger does both, and the golem is one of them
	listeners.ModeState({
		Id = "Kingdoms",
		In = true,
		Names = { "Me" },
		Open = true,
		Fight = 2,
		Rise = false,
		Field = { Land = "Harrowmead", Castle = "Harrowmead", Above = true },
	})
	step(0.1)
	check(away and led and not services.GuiService.TouchControlsEnabled, "the golem still walks by hand")
	local middle = modeKit.Field
	cameraAt(middle.X, middle.Z)
	local over = state(3)
	over.Places = {}
	over.Sides[1].Supplies, over.Sides[1].Troops = nil, { Spears = 24 }
	for _, list in { over.Squads, over.Bodies } do
		for _, one in list do
			one.X, one.Z = one.X + middle.X, one.Z + middle.Z
			one.Form, one.Heart = "Line", 1
		end
	end
	listeners.WarState(over, 14, {})
	step(0.1)
	local input = services.UserInputService
	local function mouse(name, x, z)
		return {
			UserInputType = Enum.UserInputType[name],
			KeyCode = Enum.KeyCode.Unknown,
			Position = Vector3.new(400 + x, 300 + z, 0),
		}
	end
	local function press(name, x, z)
		local one = mouse(name, x, z)
		inputBegan:Fire(one, false)
		input.InputEnded:Fire(one, false)
	end
	local function drag(x, z, toX, toZ)
		inputBegan:Fire(mouse("MouseButton1", x, z), false)
		input.InputChanged:Fire(mouse("MouseMovement", toX, toZ), false)
		input.InputEnded:Fire(mouse("MouseButton1", toX, toZ), false)
	end
	local function many()
		local sum = 0
		for _ in field.Chosen do
			sum += 1
		end
		return sum
	end
	check(many() == 3, "not everybody obeys at the start")
	press("MouseButton1", -300, -200)
	check(many() == 0, "a click on nobody lets go")
	local before = #calls
	press("MouseButton2", 0, 0)
	check(#calls == before, "nobody was chosen, and somebody went")
	drag(-150, 190, -120, 210)
	check(many() == 2, `a box round two: {many()}`)
	press("MouseButton2", 0, 0)
	check(last()[1] == "WarOrder" and last()[2] == "Move" and #last()[3] == 2, "the right button sends them")
	check(math.abs(last()[4] - middle.X) < 1 and math.abs(last()[5] - middle.Z) < 1, "to the wrong place")
	press("MouseButton2", 150, 0)
	check(last()[2] == "Attack" and last()[6] == "Squad" and last()[7] == 100, "at an enemy")
	-- The golem: it goes, and fights by itself
	key(Enum.KeyCode.G)
	check(many() == 0, "the squads are chosen as well")
	before = #calls
	press("MouseButton2", -100, 100)
	check(#calls == before, "the squads were sent along")
	local host = {
		HumanoidRootPart = {
			IsA = function()
				return true
			end,
			Position = Vector3.new(middle.X, 0, middle.Z + 220),
		},
		FindFirstChild = function(self, name)
			return self[name]
		end,
	}
	services.Players.LocalPlayer.Character = host
	step(0.3)
	check(steered and steered.X < 0 and steered.Z < 0, "the golem doesn't go")
	host.HumanoidRootPart.Position = Vector3.new(middle.X + 150, 0, middle.Z + 20)
	Fake.wait(20)
	step(5)
	check(last()[1] == "WarMove", "it stands beside an enemy and does nothing")
	-- A finger
	Fake.Input = "Touch"
	press("Touch", -138, 200)
	check(many() == 1, "a finger on a squad")
	press("Touch", 20, 0)
	check(last()[1] == "WarOrder" and last()[2] == "Move" and #last()[3] == 1, "a finger on the ground")
	before = #calls
	local finger = mouse("Touch", 0, 0)
	inputBegan:Fire(finger, false)
	finger.Position = Vector3.new(440, 300, 0)
	input.InputChanged:Fire(finger, false)
	finger.Position = Vector3.new(480, 300, 0)
	input.InputChanged:Fire(finger, false)
	input.InputEnded:Fire(finger, false)
	check(#calls == before, "pushing the picture sent somebody")
	HUD = table.clone(ON_FIELD)
	table.insert(HUD, "SmallMap")
	fromAbove = true
	page("above", function(where)
		listeners.WarSay("Drag round soldiers to choose them. Right click sends them.", "Info")
		hud(where, Fake.Input == "Touch")
	end)
	-- Who waits inside takes the squads' place, and the field stays free
	key(Enum.KeyCode.C)
	check(Fake.find("Call1", W, H) and Fake.find("CallAll", W, H), "nobody to call")
	check(not Fake.find("GoSpears", W, H) and not Fake.find("All", W, H), "a sheet, or the squads as well")
	HUD[table.find(HUD, "Squads")] = "Calls"
	page("above-calls", function(where)
		hud(where, Fake.Input == "Touch")
	end)
	tap("Call1")
	check(last()[1] == "WarRecruit" and last()[2] == "Spears", "the wrong ones come")
	key(Enum.KeyCode.One)
	check(last()[1] == "WarRecruit" and last()[2] == "Spears", "the number calls nobody")
	tap("CallAll")
	check(last()[2] == "All" and Fake.find("All", W, H) and not Fake.find("Call1", W, H), "the squads don't come back")
	fromAbove = false
	services.Players.LocalPlayer.Character = nil
	cameraAt(0, 0)

	-- A mode with a war map: it fills the screen between two fights
	listeners.ModeState({ Id = "Kingdoms", In = true, Names = { "Me" }, Open = true, Fight = 1 })
	check(modeKit.Field == nil and not led, "still on the field")
	listeners.WarState({ Clock = 0, Sides = {}, Squads = {}, Bodies = {}, Places = {} }, 15, {})
	listeners.WarBoard({
		Mine = { X = -300, Z = 100, Icon = "Golem", Color = "Blue", Name = "Me", Men = 8, ToX = 0, ToZ = -400 },
		Harrowmead = { X = 0, Z = -400, Icon = "Castle", Color = "Red", Name = "Harrowmead", Realm = true, Share = 0 },
	})
	modeKit.Keys(four, function() end)
	HUD = { "Goal", "Leave", "Message" }
	page("board", function(where)
		hud(where, Fake.Input == "Touch", true)
		local seen = false
		for _, item in Fake.shown(W, H) do
			local name = item.Thing.Name
			seen = seen or name == "Land"
			check(name ~= "Charge" and name ~= "Follow" and name ~= "Stomp" and name ~= "Supplies", `{where}: {name}`)
		end
		check(seen, `{where}: no map`)
	end)
	step(0.1)
	check(away, "the world is drawn under the war map")
	-- The army's panel of the wars over the kingdoms beside it, at its fullest
	modeKit.Keys({}, function() end)
	local View = load(node("src/client/War/CampaignView")).New(function()
		return "Take the warlord's kingdoms, then beat him. He holds 3, and with 6 he wins.", 0.5
	end)
	local army = {
		Team = 1,
		Name = "Me",
		Troops = {
			Spears = 3,
			Archers = 3,
			Climbers = 2,
			Shieldwall = 2,
			Longbows = 2,
			Harpooners = 2,
			Reedrunners = 1,
		},
		Most = 16,
		Next = 12,
		Held = 0,
		Do = "Go",
		New = true, -- it was never sent anywhere
	}
	local campaign = setmetatable(
		{ Me = 1, Info = { Armies = { ["1"] = army }, Held = { 2, 3 }, Ahead = 0, WinIn = 0, Left = 700 } },
		{ __index = modeKit }
	)
	View.Start(campaign)
	page("campaign", function(where)
		View.Update(campaign)
		hud(where, Fake.Input == "Touch", true)
		local seen = false
		for _, item in Fake.shown(W, H) do
			if item.Thing.Name == "Army" then
				seen = true
				local land = load(node("src/client/War/WarLayout")).Board(
					W,
					H,
					Fake.Input == "Touch",
					load(node("src/client/Ui/MapLayout")).Ratio
				)
				check(item.X + item.W <= land.X or item.Y + item.H <= land.Y + 1, `{where}: the army lies on the map`)
			end
		end
		check(seen, `{where}: no army`)
	end)
	local function hinted()
		for _, item in Fake.shown(W, H) do
			if item.Thing.Name == "Hint" then
				return true
			end
		end
		return false
	end
	check(hinted(), "nothing says what to do first")
	army.New = false
	View.Update(campaign)
	check(not hinted(), "the hint stays after the first order")
	-- What a fight there would be like stands under the sign; with too few soldiers for all of them it says what to do
	local function noted()
		for _, item in Fake.shown(W, H) do
			if item.Thing.Name == "Note" then
				return item.Thing.Text
			end
		end
		return nil
	end
	check(noted() == nil, "odds without an enemy")
	army.Odds, army.Troops = { Harrowmead = "Slim" }, { Spears = 2 }
	View.Update(campaign)
	check(noted() == "too strong" and hinted(), `the odds: {noted()}`)
	army.Odds = { Harrowmead = "Good" }
	View.Update(campaign)
	check(noted() == "good odds" and not hinted(), `the odds: {noted()}`)
	-- In a battle: soldiers wait inside, and nobody is outside
	local said
	local troops = { Spears = 12 }
	local fighting = setmetatable({
		Field = {},
		Goal = function(text)
			said = text
		end,
		War = { Bodies = {}, Squads = {}, Sides = { [1] = { Team = 1, Troops = troops } } },
		Info = { Armies = { ["1"] = army }, Fight = { Attacker = 1, Men = { 12, 30 }, Left = 60 } },
	}, { __index = campaign })
	View.Update(fighting)
	check(string.find(said, "Call"), `nobody says that they wait: {said}`)
	troops.Spears = 0
	View.Update(fighting)
	check(not string.find(said, "Call"), "nobody is inside")
	View.Stop(campaign)
	-- A golem that stands in a kingdom is beside it, and covers neither its sign nor its name
	listeners.WarBoard({
		Mine = { X = 0, Z = -400, Icon = "Golem", Color = "Blue", Name = "Me", Men = 8, Beside = "Harrowmead" },
		His = { X = 0, Z = -400, Icon = "Golem", Color = "Red", Name = "Lord", Men = 9, Beside = "Harrowmead" },
		Harrowmead = { X = 0, Z = -400, Icon = "Castle", Color = "Red", Name = "Harrowmead", Realm = true, Share = 0 },
	})
	local things = {}
	for _, item in Fake.shown(W, H) do
		local text = item.Thing.Text
		if item.Thing.Name == "Sign" or (item.Thing.Name == "Text" and (text == "8" or text == "9")) then
			table.insert(things, item)
		elseif text == "Harrowmead" then
			things.Name = item
		end
	end
	check(#things == 5 and things.Name, `{#things} things of three signs`)
	for index, one in things do
		for other, two in things do
			local signs = one.Thing.Name == "Sign" and two.Thing.Name == "Sign"
			if one ~= two and (signs or other == "Name") and one.Thing ~= two.Thing.Parent then
				local across = math.min(one.X + one.W, two.X + two.W) - math.max(one.X, two.X)
				local down = math.min(one.Y + one.H, two.Y + two.H) - math.max(one.Y, two.Y)
				check(across <= 2 or down <= 1, `signs {index} and {other} lie over each other`)
			end
		end
	end
	listeners.WarBoard({
		Mine = { X = -300, Z = 100, Icon = "Golem", Color = "Blue", Name = "Me", Men = 8, ToX = 0, ToZ = -400 },
		Harrowmead = { X = 0, Z = -400, Icon = "Castle", Color = "Red", Name = "Harrowmead", Realm = true, Share = 0 },
	})
	local MapLayout = load(node("src/client/Ui/MapLayout"))
	local land
	for _, item in Fake.shown(W, H) do
		land = if item.Thing.Name == "Land" and item.Thing.ClipsDescendants then item else land
	end
	land.Thing.AbsoluteSize = Vector2.new(land.W, land.H)
	land.Thing.AbsolutePosition = Vector2.new(land.X, land.Y)
	local fx, fy = MapLayout.At(0, -400)
	land.Thing.Activated:Fire({ Position = Vector3.new(land.X + fx * land.W, land.Y + fy * land.H, 0) })
	check(last()[1] == "WarTap" and last()[2] == "Harrowmead", "a tap on a kingdom")
	count = #calls
	click(0, 60)
	check(#calls == count, "a tap through the war map")
	modeKit.Keys({}, function() end)
end

-- It ends
listeners.ModeState({ In = false, Names = {}, Open = false })
check(not Controller.IsOn() and field.Gone, "the war goes on")
step(0.1)
check(not away, "the world does not come back")
listeners.WarResult({
	Id = "Kingdoms",
	Won = true,
	Title = "Victory!",
	Text = "Four kingdoms fly your banner, and the warlord has gone home to think about it.",
	Coins = 400,
})
page("result", sheet)
tap("Again")
check(last()[1] == "ModeGo" and last()[2] == "Kingdoms", "not once more")
Controller.OpenSheet()
page("modes", sheet)
check(not away and brokenCamera == nil and fightView == nil, "the camera was not given back")
if out then
	fs.writeDir(out)
	fs.writeFile(`{out}/screens.json`, serde.encode("json", Fake.Pages))
end
check(#problems == 0, "\n" .. table.concat(problems, "\n"))
print(`war screen: all checks passed on {#screens} screens`)
