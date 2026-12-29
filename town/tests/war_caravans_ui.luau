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
local drawn = { There = 0, Rolling = {}, Sacks = {}, Steps = 0 }
Fake.replaced["src/client/Modes/Caravans/Wagons.luau"] = {
	new = function(_, field)
		check(field and field.HeightAt, "no field to draw on")
		drawn.There += 1
		return {
			Update = function(rolling, sacks)
				drawn.Rolling, drawn.Sacks = rolling, sacks
			end,
			Redraw = function() end,
			Step = function()
				drawn.Steps += 1
			end,
			Destroy = function()
				drawn.There -= 1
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
	CameraController = { SetAway = function() end, Shake = function() end, SetFight = function() end },
})
local function layout(w, h)
	W, H = w, h
	for _, fn in Fake.Relayouts do
		fn(w, h, Fake.Input)
	end
end
layout(W, H)
Controller:Start()
listeners.ModeState({ Id = "Caravans", In = true, Names = { "Me" }, Open = true, Fight = 0 })
check(Controller.IsOn(), "not on")

local function info(ready: number, out: number, raid: any?)
	return {
		Clock = 60,
		Teams = {
			{
				Name = "The Blue Company",
				Gold = 250,
				ReadyAt = ready,
				Out = out,
				Offers = {
					{ Realm = "Harrowmead", Gold = 72, Seconds = 80 },
					{ Realm = "Hoarhold", Gold = 126, Seconds = 130 },
					{ Realm = "Thornhallow", Gold = 141, Seconds = 150 },
				},
			},
			{ Name = "The Red Company", Gold = 310, ReadyAt = 0, Out = 1, Offers = {} },
		},
		Bands = {
			{ Id = ME, Team = 1, Do = "Go", Troops = 7 },
			{ Id = -2, Team = 2, Do = "Raid", Troops = 7 },
		},
		Raid = raid,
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
	listeners.WarState(war, 60, info(ready, mine, nil))
	listeners.WarBoard({
		Band1 = { X = 27, Z = 89, Icon = "Golem", Color = "Blue", Name = "Me", Men = 7 },
		Convoy90 = { X = -400, Z = 150, Icon = "Caravan", Color = "Red", Name = "95 gold", Men = 3 },
	})
	step(0.3)
end

local function key(name: string)
	local item = Fake.find(name, W, H)
	check(item, `no key {name}`)
	return item
end
local MARKETS = { "Harrowmead", "Hoarhold", "Thornhallow" }

tell(0, 0)
check(drawn.There == 0, "a road on the war map")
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

-- On the field of a raid: its wagons, no keys for the market; afterwards the keys are back
local here = { Id = "Caravans", In = true, Names = { "Me" }, Open = true }
listeners.ModeState({
	Id = here.Id,
	In = true,
	Names = here.Names,
	Open = true,
	Fight = 1,
	Field = { Land = { X = -66, Z = 28 }, Flat = 240 },
})
for raider = 1, 2 do
	listeners.WarState(
		war,
		70,
		info(0, 0, {
			Owner = 3 - raider,
			Raider = raider,
			Left = 120,
			Held = raider == 1,
			Taken = 0,
			Saved = 0,
			Wagons = { { Id = 1, Body = 11, Gold = 24 } },
			Sacks = { { Id = 5, X = 0, Z = 20, Gold = 30 } },
		})
	)
	step(0.3)
	check(
		drawn.There == 1 and #drawn.Rolling == 1 and #drawn.Sacks == 1 and drawn.Steps > 0,
		"the wagons are not drawn"
	)
	check(not Fake.find("Hoarhold", W, H), "market keys in a fight")
end
listeners.ModeState({ Id = here.Id, In = true, Names = here.Names, Open = true, Fight = 1 })
tell(0, 0)
check(drawn.There == 0, "the road stays")
key("Hoarhold")

listeners.ModeState({ In = false, Names = {}, Open = false })
check(not Fake.find("Hoarhold", W, H), "the keys stay after the war")
if out then
	fs.writeDir(out)
	fs.writeFile(`{out}/screens.json`, serde.encode("json", Fake.Pages))
end
print(`caravan war screen: all checks passed on {#Fake.Screens} screens`)
