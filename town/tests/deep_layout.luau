-- The screens of the Deep on every size of screen: nothing overlaps, every key fits a thumb; then the real DeepView
-- runs through everything it can show. Run from the town folder:
--     lune run tests/deep_layout.luau                 checks only
--     lune run tests/deep_layout.luau /tmp/deep-ui    also writes screens.json for tests/preview/ui.mjs
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local task = require("@lune/task")
local Pictures = require("./pictures")
local Stub = require("./ui_stub")
local Loader = Stub.Loader

local out = process.args[1]
local SIZES = {
	{ 667, 375, true },
	{ 812, 375, true },
	{ 375, 667, true },
	{ 768, 1024, true },
	{ 1024, 768, true },
	{ 667, 375, false },
	{ 1280, 720, false },
	{ 1920, 1080, false },
}

local failed = 0
local function check(fine, message)
	if not fine then
		failed += 1
		print("FAIL  " .. message)
	end
end

-- Who hides the hero from the camera ----------------------------------------------------------------------------------

local Sight = Loader.Require("src/client/Deep/DeepSight.luau")
do
	local V = roblox.Vector3
	local function hides(x, z, radius, height)
		return Sight.Hides(V.new(x, 0, z), radius or 4, height or 15)
	end
	check(not hides(0, 20), "somebody is in the way before anybody looks")
	Sight.Look(V.new(0, 22, 33), V.new(0, 0, 0)) -- the usual view from behind
	check(hides(0, 10), "right before the hero nobody is in the way")
	check(hides(3, 12), "a little aside")
	check(not hides(14, 10), "far aside")
	check(not hides(0, -8), "behind the hero")
	check(not hides(6, 0), "beside the hero")
	check(not hides(0, 28), "the camera looks over a figure close to it")
	check(hides(0, 25, 9, 27), "a guardian before the camera")
	Sight.Look(V.new(0, 9, 14), V.new(0, 0, 0)) -- a wall has brought it near
	check(hides(0, 13), "a follower right before the camera")
	Sight.Look(nil, nil)
	check(not hides(0, 10), "nobody to look at")
	local share = 0
	for _ = 1, 30 do
		share = Sight.Ease(share, true, 1 / 60)
	end
	check(share == 1 and Sight.Clear(share) > 0.7 and Sight.Clear(share) < 1, "gone, or hardly faded")
	check(Sight.Clear(0) == 0, "never whole again")
end

-- Plain numbers ---------------------------------------------------------------------------------------------------

local CityLayout = Loader.Require("src/client/Ui/CityLayout.luau")
local DeepLayout = Loader.Require("src/client/Ui/DeepLayout.luau")

local function cross(a, b)
	return a.X < b.X + b.W - 0.01 and b.X < a.X + a.W - 0.01 and a.Y < b.Y + b.H - 0.01 and b.Y < a.Y + a.H - 0.01
end

local function apart(where, rects, w, h)
	local names = {}
	for name, rect in rects do
		check(
			rect.X >= 0 and rect.Y >= 0 and rect.X + rect.W <= w and rect.Y + rect.H <= h,
			`{where}: {name} leaves the screen`
		)
		for _, other in names do
			check(not cross(rect, rects[other]), `{where}: {name} lies on {other}`)
		end
		table.insert(names, name)
	end
end

local function thumb(where, rect)
	check(rect.W >= 44 and rect.H >= 44, `{where} is too small: {rect.W} x {rect.H}`)
end

for _, size in SIZES do
	local w, h, touch = size[1], size[2], size[3]
	local where = `{w}x{h} {if touch then "touch" else "keys"}`

	-- On the island: "Go down" keeps clear of the town's own screen, whose keys now hold the Deep button
	local hud = CityLayout.Hud(w, h, touch, true)
	local island = DeepLayout.Island(w, h, touch)
	apart(where, { Down = island }, w, h)
	thumb(where .. " Down", island)
	for _, name in
		{ "People", "Goods", "Castle", "Book", "Settings", "Request", "Build", "Inside", "Map", "Stick", "Jump" }
	do
		check(hud[name] == nil or not cross(hud[name], island), `{where}: "Go down" lies on {name}`)
	end
	for index, rect in hud.Slots do
		check(not cross(rect, island), `{where}: "Go down" lies on key {index}`)
	end

	-- Below
	local mine = DeepLayout.Mine(w, h, touch)
	local rects = {}
	for name, rect in mine do
		if
			type(rect) == "table"
			and rect.X
			and name ~= "Banner"
			and name ~= "Wake"
			and name ~= "Confirm"
			and name ~= "Down"
		then
			rects[name] = rect
		end
	end
	for index, rect in mine.Compass do
		rects["Way" .. index] = rect
	end
	apart(where, rects, w, h)
	for _, name in { "Hit", "Dash", "Skill", "Near", "Leave" } do
		thumb(`{where} {name}`, mine[name])
	end
	check(mine.Hit.W > mine.Dash.W or not touch, `{where}: Hit is not the largest key`)
	-- What is there for a moment covers no key
	for _, name in { "Banner", "Confirm" } do
		apart(
			`{where} {name}`,
			{ Over = mine[name], Hit = mine.Hit, Dash = mine.Dash, Skill = mine.Skill, Leave = mine.Leave },
			w,
			h
		)
	end
	-- The sign of a guardian that wakes stays above its bar, where the camera keeps its head from
	apart(`{where} Wake`, { Wake = mine.Wake, Boss = mine.Boss, Health = mine.Health, Leave = mine.Leave }, w, h)
	check(mine.Wake.Y + mine.Wake.H <= mine.Boss.Y, `{where}: the sign of a guardian hangs below its bar`)
	apart(where, { Down = mine.Down }, w, h)
	-- The golem is in the middle: nothing that stays covers it
	local golem = { X = w / 2 - 40, Y = h / 2 - 20, W = 80, H = 60 }
	for name, rect in rects do
		if name ~= "Loot" then
			check(not cross(rect, golem), `{where}: {name} covers the golem`)
		end
	end

	for name, rows in { Anvil = 5, Lift = 7 } do
		local place = DeepLayout[name](w, h)
		apart(`{where} {name}`, { Panel = place.Panel }, w, h)
		check(place.RowHeight - 6 >= 43, `{where} {name}: rows of {place.RowHeight}`)
		check(place.KeyWidth >= 44, `{where} {name}: narrow keys`)
		local list = place.Panel.H - place.Top - 8
		check(place.Scrolls or list >= rows * place.RowHeight - 1, `{where} {name}: a row is cut off`)
		check(place.Scrolls or place.RowHeight * rows + place.Top <= h, `{where} {name}: too tall`)
	end
end

local function stops(current, deepest, down, floor)
	local list = {}
	for level = 0, 6 do
		table.insert(
			list,
			DeepLayout.Stop(level, { Current = current, Deepest = deepest, CanGoDown = down, Floor = floor })
		)
	end
	return table.concat(list, " ")
end
local function same(a, b)
	check(a == b, `lift: {a}, expected {b}`)
end
same(stops(0, 2, false), "Here Go Go Locked Locked Locked Locked")
same(stops(2, 2, false), "Go Camp Here Locked Locked Locked Locked")
same(stops(2, 2, true), "Go Camp Here Go Locked Locked Locked")
same(stops(5, 5, false), "Go Camp Camp Camp Camp Here Locked")
same(stops(5, 5, true), "Go Camp Camp Camp Camp Here Go")
same(stops(0, 5, false, 11), "Here Go Go Go Go Go Go")
same(stops(8, 5, false, 6), "Go Camp Camp Camp Camp Camp Here")
same(stops(8, 5, true, 6), "Go Camp Camp Camp Camp Camp Go")

-- The real view ----------------------------------------------------------------------------------------------------

local services = {
	GuiService = { ReducedMotionEnabled = false },
	UserInputService = { InputEnded = Stub.Signal() },
	TweenService = {
		Create = function(_, instance, _, goal)
			return {
				Play = function()
					for key, value in goal do
						instance[key] = value
					end
				end,
			}
		end,
	},
}
-- Modules by their path, also those reached with WaitForChild
local function node(path)
	return setmetatable({ Path = path }, {
		__index = function(_, key)
			if key == "Parent" then
				return node((string.match(path, "^(.*)/[^/]+$")))
			elseif key == "WaitForChild" then
				return function(_, name)
					return node(`{path}/{name}`)
				end
			end
			return node(`{path}/{key}`)
		end,
	})
end
local environment = table.clone(Loader.Environment)
environment.task = setmetatable({ delay = function() end }, { __index = task })
environment.TweenInfo = { new = function() end }
environment.Instance = { new = Stub.New }
Pictures.Add(services, environment)
-- This lune wants whole offsets
local function whole(value)
	return if type(value) == "number" then math.floor(value + 0.5) else value
end
environment.UDim2 = setmetatable({
	new = function(a, b, c, d)
		if c == nil then
			return if a == nil then roblox.UDim2.new() else roblox.UDim2.new(a, b)
		end
		return roblox.UDim2.new(a, whole(b), c, whole(d))
	end,
	fromOffset = function(x, y)
		return roblox.UDim2.fromOffset(whole(x), whole(y))
	end,
}, { __index = roblox.UDim2 })
environment.UDim = setmetatable({
	new = function(scale, offset)
		return roblox.UDim.new(scale, whole(offset))
	end,
}, { __index = roblox.UDim })
environment.game = {
	GetService = function(_, name)
		return services[name] or node("src")
	end,
}
local cache = {}
local function load(target)
	local path = string.gsub(target.Path, "^src/Shared", "src/shared")
	if cache[path] == nil then
		local own = table.clone(environment)
		own.script = node(path)
		own.require = load
		cache[path] =
			luau.load(fs.readFile(path .. ".luau"), { debugName = path, environment = own, injectGlobals = true })()
	end
	return cache[path]
end

local DeepView = load(node("src/client/Ui/DeepView"))
local calls = {}
local actions = {}
for _, name in { "Enter", "HitDown", "HitUp", "Dash", "Skill", "Leave", "Use", "Go", "Buy", "Closed" } do
	actions[name] = function(value)
		table.insert(calls, name .. (if value then " " .. tostring(value) else ""))
	end
end

local function stateOf(changes)
	local state = {
		Level = 3,
		Health = 88,
		MaxHealth = 150,
		Bag = { Stone = 8, Coal = 6, Ore = 14, Gems = 3 },
		BagMost = 56,
		Danger = 3.4,
		Down = false,
		Deepest = 3,
		Power = { Skin = 5, Fists = 4, Pick = 3, Bag = 2 },
		Goods = { Ore = 60, Coal = 9, Stone = 140, Wood = 90, Gems = 2, Iron = 3, Tools = 1 },
		Party = {
			Hero = "Fieldstone",
			Level = 4,
			Share = 0.4,
			Skill = 0,
			Cooldown = 20,
			Up = { Spears = 3, Settlers = 4 },
			Hurt = { Spears = 2 },
		},
		Friends = {},
		Finds = 1 + 2 + 4 + 16 + 128,
	}
	for key, value in changes or {} do
		state[key] = value
	end
	return state
end

local dump = require("./preview/ui_dump")(Stub)
local shots = {}
local function press(root, name)
	for _, item in root:GetDescendants() do
		if item.Name == name and item:IsA("TextButton") then
			Stub.Tap(item)
			return
		end
	end
	error(`no key {name}`)
end

if out and not fs.isDir(out) then
	fs.writeDir(out)
end
for _, size in SIZES do
	local w, h, input = size[1], size[2], if size[3] then "Touch" else "Keys"
	local scale = math.clamp(math.min(w / 1400, h / 820), 1, 2.6)
	w, h = w / scale, h / scale
	local root = Stub.New("Frame")
	root.Size = roblox.UDim2.fromOffset(whole(w), whole(h))
	root.Position = roblox.UDim2.new()
	root.BackgroundTransparency = 1
	local view = DeepView.new(root, actions)
	view.Layout(w, h, input)
	local function save(name, dark)
		if out then
			table.insert(shots, {
				name = `{size[1]}x{size[2]}-{input}-{name}`,
				w = w,
				h = h,
				scene = if dark then "cave" else "walk",
				root = dump(root),
			})
		end
	end
	view.Mode("Door")
	save("door", false)
	view.Near("Door")
	view.State(stateOf({ Level = 0, Bag = {} }))
	view.Mode("Camp")
	view.Near("Anvil")
	save("camp", true)
	view.OpenAnvil()
	check(view.IsOpen() and view.CardFirst, "the anvil did not open")
	view.State(stateOf({ Level = 0 }))
	save("anvil", true)
	view.Close()
	check(not view.IsOpen() and view.CardFirst == nil, "the anvil did not close")
	view.OpenLift({
		Current = 0,
		Deepest = 3,
		CanGoDown = false,
		Gate = "Beat Mother Morel, or raise Skin and Fists to 26 at the anvil (now 12).",
		Risk = { [2] = "Risky.", [3] = "Too weak." },
	})
	save("lift", true)
	view.Close()
	view.Near("Shelf")
	view.OpenShelf()
	check(view.IsOpen(), "the shelf did not open")
	save("shelf", true)
	view.Close()
	view.Near("Cook")
	view.Say("Simmer", "Cracked walls hide rooms. Hit them until they break.")
	save("talk", true)
	view.OpenLift({ Current = 0, Deepest = 3, CanGoDown = false })
	view.Mode("Mine")
	check(not view.IsOpen(), "the lift stays open on the way down")
	view.Near("Lift")
	view.State(stateOf({ Danger = 7.6, Health = 30 }))
	view.Tick({ Hit = 0.3, Dash = 0.5, Skill = 8 }, {
		{ Name = "Lift", Angle = 0.7, Far = 230 },
		{ Name = "Shaft", Angle = -2, Far = 611 },
		{ Name = "Stash", Angle = 3, Far = 84 },
	})
	view.Boss({ { Name = "Hollowheart", Share = 0.6 }, { Name = "The Unblinking", Share = 0.3 } })
	view.Wake("Hollowheart", "A golem whose heart went out", 2.8)
	view.Notice("This rock needs a sharper pick.", "Bad")
	view.Loot({ Ore = 3, Stone = 1, Gems = 2 })
	save("mine", true)
	view.Hurt(0.2)
	view.Banner("The Last Ember", "Great geodes, and what guards them.", 3)
	press(root, "Leave")
	check(view.ConfirmFirst() ~= nil, "leaving is not asked twice")
	save("leave", true)
	table.clear(calls)
	press(root, "Yes")
	check(calls[1] == "Leave", "yes does not leave")
	view.Down(3)
	view.Boss({ { Name = "Hollowheart", Share = 0.6 } }, "1 of 2 beaten")
	save("one", true)
	view.Boss({})
	view.Tick({ Hit = 0, Dash = 0, Skill = 0 }, {})
	save("down", true)
	view.State(
		stateOf({ Power = { Skin = 20, Fists = 20, Pick = 15, Bag = 10, Core = 10 }, Bag = { Gems = 99 }, BagMost = 99 })
	)
	view.OpenAnvil()
	view.Mode("None")
end

if out then
	fs.writeFile(`{out}/screens.json`, serde.encode("json", shots))
end
print(if failed == 0 then "deep layout: all checks passed" else `deep layout: {failed} checks failed`)
process.exit(if failed == 0 then 0 else 1)
