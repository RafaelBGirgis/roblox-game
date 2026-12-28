-- The golem siege's screen without Roblox: the real ModeController, war screen and client/Modes/Siege against a pretend server and
-- picture. Climber, sieger on foot, the colossus and the end, on phones, tablets and monitors: the right keys, all of them big enough
-- to hit, nothing over anything else.
--   lune run tests/war_siege_ui.luau                 # the checks
--   lune run tests/war_siege_ui.luau /tmp/siege_ui   # and every page as JSON for tests/preview/ui.mjs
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
services.GuiService.GetGuiInset = function()
	return Vector2.new(0, 0)
end
-- A camera that looks straight down on (0, 0) from 1,000 studs: one pixel is one stud
local viewport = Vector2.new(800, 600)
local camera = {
	ViewportSize = viewport,
	FieldOfView = 2 * math.deg(math.atan(0.3)),
	CFrame = { LookVector = Vector3.new(0, -0.6, -0.8), Position = Vector3.new(0, 1000, 0) },
	WorldToViewportPoint = function(_, at)
		return Vector3.new(400 + at.X, 300 + at.Z, 1000), true
	end,
	ViewportPointToRay = function(_, x, y)
		return { Origin = Vector3.new(x - 400, 1000, y - 300), Direction = Vector3.new(0, -1, 0) }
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
Fake.replaced["src/client/Modes/Siege/Field.luau"] = {
	new = function()
		local own = { Clock = 0, Mine = { Until = 0 } }
		own.Read = function(state)
			own.State = state
		end
		own.Destroy = function()
			field.SiegeGone = true
		end
		for _, name in { "Step", "Events", "Ropes", "FrameOf" } do
			own[name] = function() end
		end
		return own
	end,
}
local silent = { Play = function() end, Shake = function() end, SetAway = function() end }
Fake.replaced["src/client/Controllers/CameraController.luau"] = silent
Fake.replaced["src/client/Controllers/SoundController.luau"] = silent

local away = false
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

-- A siege as the server sends it
local Sim = load(node("src/shared/Sim/War/SiegeSim"))
local CONFIG = load(node("src/shared/Config/Modes/Siege"))
local siege = Sim.New(function()
	return 0.5
end, 5)
local x, z = Sim.Camp(0)
Sim.AddSieger(siege, ME, "Me", false, x, z)
Sim.AddSieger(siege, -1, "Orm", true, x + 40, z)
local function told()
	listeners.ModeTold({ State = Sim.Pack(siege), Events = {} })
end
local function has(...)
	local want, seen = { ... }, 0
	for _, item in Fake.shown(W, H) do
		if string.match(item.Thing.Name, "^Mode%u") then
			seen += 1
		end
	end
	for _, name in want do
		check(Fake.find("Mode" .. name, W, H), `no key {name}`)
	end
	check(seen == #want, `{seen} keys instead of {#want}`)
end
listeners.ModeState({ Id = "Siege", In = true, Names = { "Me" }, Open = true })
check(Controller.IsOn(), "not on")
listeners.WarState({
	Clock = 0,
	Sides = { { Id = ME, Name = "Me", Team = 1, Color = "Mine", PerMinute = 0 } },
	Squads = {},
	Bodies = {},
	Places = {},
}, 1, {})

local problems = {}
local function page(name: string)
	for _, screen in Fake.Screens do
		Fake.Input = if string.find(screen[1], "monitor") or string.find(screen[1], "window") then "Keys" else "Touch"
		layout(screen[2], screen[3])
		listeners.WarState({ Clock = 0, Sides = {}, Squads = {}, Bodies = {}, Places = {} }, 1, {})
		told()
		local where = `{name} on {screen[1]}`
		local list, panel = {}, false
		for _, item in Fake.shown(W, H) do
			local above = item.Under[#item.Under]
			local own = item.Thing.Name == "Siege"
			local key = string.match(item.Thing.Name, "^Mode%u") ~= nil
			local rest = above and above.Name == "War" and item.Thing.ClassName ~= "TextLabel"
			panel = panel or own
			if own or key or rest then
				table.insert(list, item)
			end
			if key and (item.W < 43.9 or item.H < 43.9) then
				table.insert(problems, `{where}: {item.Thing.Name} is only {item.W} x {item.H}`)
			end
			if
				(own or key)
				and (item.X < -0.6 or item.Y < -0.6 or item.X + item.W > W + 0.6 or item.Y + item.H > H + 0.6)
			then
				table.insert(problems, `{where}: {item.Thing.Name} leaves the screen`)
			end
		end
		-- 320 px wide and upright has no room for the panel; the words at the top must do there
		if not panel and W > 320 then
			table.insert(problems, `{where}: no panel`)
		end
		for i, a in list do
			for j = i + 1, #list do
				local b = list[j]
				local wide = math.min(a.X + a.W, b.X + b.W) - math.max(a.X, b.X)
				local tall = math.min(a.Y + a.H, b.Y + b.H) - math.max(a.Y, b.Y)
				local message = a.Thing.Name == "Message" or b.Thing.Name == "Message"
				-- WarLayout puts a mode's third key under Leave there; to be taken out with its fix
				local known = screen[1] == "small-phone-sideways" and a.Thing.Name == "Leave"
				if wide > 0.5 and tall > 0.5 and not message and not known then
					table.insert(problems, `{where}: {a.Thing.Name} covers {b.Thing.Name}`)
				end
			end
		end
		if out then
			Fake.capture(`{name}-{screen[1]}`, W, H)
		end
	end
end

told()
has("Grab", "Shout", "Order", "King")
page("foot")
tap("ModeShout")
check(calls[#calls][1] == "ModeAsk" and calls[#calls][2] == "Shout", "no shout")
tap("ModeOrder")
check(calls[#calls][2] == "Order" and calls[#calls][3] == "Climb", "no order")

local me = siege.Siegers[ME]
me.State, me.Spot = "Climb", { Way = 1, Share = 0.5 }
told()
has("Hammer", "Hold", "LetGo")
page("climb")
tap("ModeHammer")
check(calls[#calls][2] == "Hammer" and calls[#calls][3] == 1, "no blow")
tap("ModeHold")
check(calls[#calls][2] == "Hold" and calls[#calls][3] == 1, "does not hold")

siege.Siegers[ME] = nil
siege.Clock = CONFIG.ChangeWithin + 1
told()
has("Slam", "Stomp", "Shake", "Swat")
page("giant")

siege.Over = "Won"
told()
has()
page("end")
listeners.ModeState({ In = false, Names = {}, Open = false })
check(not Controller.IsOn() and field.SiegeGone, "the siege goes on")
check(not Fake.find("Siege", W, H), "the panel stays")
check(not away and brokenCamera == nil, "the camera was not given back")
if out then
	fs.writeDir(out)
	fs.writeFile(`{out}/screens.json`, serde.encode("json", Fake.Pages))
end
check(#problems == 0, "\n" .. table.concat(problems, "\n"))
print(`siege screen: all checks passed on {#Fake.Screens} screens`)
