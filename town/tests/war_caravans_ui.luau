-- The caravan war's own part of the war screen, without Roblox: the real mode in the real ModeController against a pretend server,
-- on phones, tablets and monitors. The wagons themselves are only counted here; how they look is seen in Studio.
--   lune run tests/war_caravans_ui.luau            # the checks
--   lune run tests/war_caravans_ui.luau /tmp/war   # and every page as JSON for tests/preview/ui.mjs
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Fake = require("./ui_fake")

local out = process.args[1]
local check, node, load = Fake.check, Fake.node, Fake.load
local Vector2, CFrame, Color3 = roblox.Vector2, roblox.CFrame, roblox.Color3
local ME, FOE = Fake.Me, -300
local W, H = 375, 650

local step
local listeners, calls = {}, {}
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
	BindToRenderStep = function() end,
	UnbindFromRenderStep = function() end,
}
for _, name in { "InputBegan", "TouchTapInWorld", "InputEnded", "InputChanged", "WindowFocusReleased", "TouchEnded" } do
	services.UserInputService[name] = Fake.signal()
end
services.GuiService.GetGuiInset = function()
	return Vector2.new(0, 0)
end
Fake.World({
	_children = {},
	GetAttribute = function(_, name)
		return name == "OpenAllPlaces"
	end,
})
Fake.replaced["src/shared/Remotes.luau"] = {
	OnClientEvent = function(name, fn)
		listeners[name] = fn
	end,
	FireServer = function(...)
		table.insert(calls, { ... })
	end,
}
Fake.replaced["src/client/War/WarField.luau"] = {
	new = function()
		local view
		local function nothing() end
		return {
			Start = function(new)
				view = new
			end,
			ColorOf = function(side)
				return if side == ME then Color3.fromRGB(80, 160, 90) else Color3.fromRGB(180, 60, 60)
			end,
			BodyAt = function(id)
				local body = view.Bodies[id]
				return body and CFrame.new(body.X, 0, body.Z)
			end,
			MenAt = function()
				return {}
			end,
			SquadAt = nothing,
			Mark = nothing,
			Event = nothing,
			Update = nothing,
			SetChosen = nothing,
			Step = nothing,
			Rebuild = nothing,
			Destroy = nothing,
		}
	end,
}
local wagons = { Convoys = {}, Sacks = {}, Steps = 0 }
Fake.replaced["src/client/Modes/Caravans/Wagons.luau"] = {
	new = function()
		return {
			Update = function(_, convoys, sacks)
				wagons.Convoys, wagons.Sacks = convoys, sacks
			end,
			Pick = function() end,
			Redraw = function() end,
			Step = function()
				wagons.Steps += 1
			end,
		}
	end,
}
Fake.replaced["src/shared/Meshes.luau"] = {
	When = function(_, fn)
		fn()
	end,
}

local Controller = load(node("src/client/Controllers/ModeController"))
Controller:Init({
	TownStore = {
		Mine = function()
			return { MostPeople = 500 }
		end,
		BodyOf = function() end,
	},
	CameraController = { SetAway = function() end, Shake = function() end },
})
local function layout(w, h)
	W, H = w, h
	for _, fn in Fake.Relayouts do
		fn(w, h, Fake.Input)
	end
end
layout(W, H)
Controller:Start()
listeners.ModeState({ Id = "Caravans", In = true, Names = { "Me" }, Open = true })
check(Controller.IsOn(), "not on")

local function info(ready: number, mine: number)
	local convoys = {
		{
			Id = 90,
			Side = FOE,
			Realm = "Hoarhold",
			Leg = "Home",
			Studs = 50,
			Held = false,
			Gold = 95,
			Wagons = { { Id = 1, Body = 11 } },
		},
	}
	for index = 1, mine do
		table.insert(convoys, {
			Id = index,
			Side = ME,
			Realm = "Harrowmead",
			Leg = "Out",
			Studs = 20,
			Held = false,
			Gold = 40,
			Wagons = { { Id = 1 + index, Body = nil } },
		})
	end
	return {
		Clock = 60,
		Sides = {
			{
				Id = ME,
				Name = "Me",
				Gold = 250,
				X = 27,
				Z = 89,
				ReadyAt = ready,
				Offers = {
					{ Realm = "Harrowmead", Gold = 72, Seconds = 80 },
					{ Realm = "Hoarhold", Gold = 126, Seconds = 130 },
					{ Realm = "Thornhallow", Gold = 141, Seconds = 150 },
				},
			},
			{ Id = FOE, Name = "The Tollmaster", Gold = 310, X = 0, Z = 0, ReadyAt = 0, Offers = {} },
		},
		Convoys = convoys,
		Sacks = { { Id = 5, X = 10, Z = 20, Gold = 30, From = FOE } },
	}
end
local war = {
	Clock = 60,
	Sides = {
		{ Id = ME, Name = "Me", Team = ME, Color = "Mine", Supplies = 90, PerMinute = 60 },
		{ Id = FOE, Name = "The Tollmaster", Team = FOE, Color = "Red", PerMinute = 0 },
	},
	Squads = {},
	Bodies = {
		{
			Id = 11,
			Side = FOE,
			Kind = "Wagon",
			Name = "Wagon",
			Radius = 7,
			Health = 90,
			Most = 120,
			X = 80,
			Z = 40,
			Down = false,
			Safe = false,
		},
	},
	Places = {},
}
local function tell(ready: number, mine: number)
	listeners.WarState(war, 60, info(ready, mine))
	step(0.3)
end

local function key(name: string)
	local item = Fake.find(name, W, H)
	check(item, `no key {name}`)
	return item
end
local MARKETS = { "Harrowmead", "Hoarhold", "Thornhallow" }

tell(0, 0)
check(wagons.Steps > 0 and #wagons.Convoys == 1 and #wagons.Sacks == 1, "the wagons are not drawn: the mode broke")
key("Hoarhold").Thing.Activated:Fire()
local last = calls[#calls]
check(last and last[1] == "ModeAsk" and last[2] == "Send" and last[3] == "Hoarhold", "the key sends no wagons")

-- On every screen the keys stay in the mode's room, whole and big enough, also while they wait
local problems = {}
local Layouts = load(node("src/client/War/WarLayout"))
for name, state in { ready = { 0, 0 }, loading = { 64, 1 }, out = { 0, 2 } } do
	for _, screen in Fake.Screens do
		Fake.Input = if string.find(screen[1], "monitor") or string.find(screen[1], "window") then "Keys" else "Touch"
		layout(screen[2], screen[3])
		tell(state[1], state[2])
		local ok, problem = pcall(function()
			local where = `{name} on {screen[1]}`
			local free = Layouts.War(W, H, Fake.Input == "Touch").Free
			local under = -1
			for _, market in MARKETS do
				local item = key(market)
				check(item.W >= 43.9 and item.H >= 43.9, `{where}: {market} is only {item.W} x {item.H}`)
				check(
					item.X >= free.X - 0.6
						and item.Y >= free.Y - 0.6
						and item.X + item.W <= free.X + free.W + 0.6
						and item.Y + item.H <= free.Y + free.H + 0.6,
					`{where}: {market} leaves the free room, {item.Y} + {item.H} in {free.Y} + {free.H}`
				)
				check(item.Y >= under, `{where}: {market} covers the key above`)
				under = item.Y + item.H
			end
			for _, item in Fake.shown(W, H) do
				if item.Thing.Name == "Word" and item.Under[#item.Under].Name == "Convoys" then
					check(
						item.Y >= free.Y - 0.6 and item.Y + item.H <= key("Harrowmead").Y + 0.6,
						`{where}: the line above`
					)
				end
			end
		end)
		if not ok then
			table.insert(problems, tostring(problem))
		end
		if out then
			Fake.capture(`caravans-{name}-{screen[1]}`, W, H)
		end
	end
end
check(#problems == 0, "\n" .. table.concat(problems, "\n"))

listeners.ModeState({ In = false, Names = {}, Open = false })
check(not Fake.find("Hoarhold", W, H), "the keys stay after the war")
if out then
	fs.writeDir(out)
	fs.writeFile(`{out}/screens.json`, serde.encode("json", Fake.Pages))
end
print(`caravan war screen: all checks passed on {#Fake.Screens} screens`)
