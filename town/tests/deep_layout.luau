-- The screens of the Deep on every size of screen: nothing overlaps, every key fits a thumb; then the real DeepView
-- runs through everything it can show. Run from the town folder:
--     lune run tests/deep_layout.luau                 checks only
--     lune run tests/deep_layout.luau /tmp/deep-ui    also writes pages that show the frames, one per screen and scene
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local Loader = require("./roblox_loader")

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
		if type(rect) == "table" and rect.X and name ~= "Banner" and name ~= "Confirm" and name ~= "Down" then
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
	apart(where, { Down = mine.Down }, w, h)
	-- The golem is in the middle: nothing that stays covers it
	local golem = { X = w / 2 - 40, Y = h / 2 - 20, W = 80, H = 60 }
	for name, rect in rects do
		if name ~= "Loot" then
			check(not cross(rect, golem), `{where}: {name} covers the golem`)
		end
	end

	for name, rows in { Anvil = 5, Lift = 6 } do
		local place = DeepLayout[name](w, h)
		apart(`{where} {name}`, { Panel = place.Panel }, w, h)
		check(place.RowHeight - 6 >= 43, `{where} {name}: rows of {place.RowHeight}`)
		check(place.KeyWidth >= 44, `{where} {name}: narrow keys`)
		local list = place.Panel.H - place.Top - 8
		check(place.Scrolls or list >= rows * place.RowHeight - 1, `{where} {name}: a row is cut off`)
		check(place.Scrolls or place.RowHeight * rows + place.Top <= h, `{where} {name}: too tall`)
	end
end

local function stops(current, deepest, down)
	local list = {}
	for level = 0, 5 do
		table.insert(list, DeepLayout.Stop(level, { Current = current, Deepest = deepest, CanGoDown = down }))
	end
	return table.concat(list, " ")
end
local function same(a, b)
	check(a == b, `lift: {a}, expected {b}`)
end
same(stops(0, 2, false), "Here Go Go Locked Locked Locked")
same(stops(2, 2, false), "Go Camp Here Locked Locked Locked")
same(stops(2, 2, true), "Go Camp Here Go Locked Locked")
same(stops(5, 5, false), "Go Camp Camp Camp Camp Here")

-- The real view ----------------------------------------------------------------------------------------------------

local function signalOf(instance, name)
	return {
		Connect = function(_, fn)
			-- Only presses are played here: kept in a list by the key's name
			Loader.Pressed = Loader.Pressed or {}
			if name == "Activated" then
				Loader.Pressed[instance.Name] = fn
			end
			return { Disconnect = function() end }
		end,
	}
end
for class, names in { GuiObject = { "InputBegan", "InputEnded" }, GuiButton = { "Activated" } } do
	for _, name in names do
		roblox.implementProperty(class, name, function(self)
			return signalOf(self, name)
		end)
	end
end
local services = {
	GuiService = { ReducedMotionEnabled = false },
	UserInputService = { InputEnded = signalOf(nil, "") },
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

-- Every frame as an HTML box, to look at without Roblox
local function page(root, w, h, dark)
	local html = {
		`<body style="margin:0;background:{if dark then "#2b3a44" else "#8fca6c"};font-family:Nunito,sans-serif;overflow:hidden">`,
	}
	local function css(color)
		return string.format("rgb(%d,%d,%d)", color.R * 255, color.G * 255, color.B * 255)
	end
	local function draw(item, pw, ph, sx)
		if not item:IsA("GuiObject") or item.Visible == false then
			return
		end
		local size, at, anchor = item.Size, item.Position, item.AnchorPoint or roblox.Vector2.zero
		local iw, ih = size.X.Scale * pw + size.X.Offset, size.Y.Scale * ph + size.Y.Offset
		local x = at.X.Scale * pw + at.X.Offset - anchor.X * iw
		local y = at.Y.Scale * ph + at.Y.Offset - anchor.Y * ih
		local style =
			`position:absolute;box-sizing:border-box;left:{x}px;top:{y}px;width:{iw}px;height:{ih}px;z-index:{item.ZIndex or 1};`
		local see = 1 - (item.BackgroundTransparency or 0)
		if see > 0 and iw > 0 and ih > 0 then
			local c = item.BackgroundColor3
			style ..= string.format("background:rgba(%d,%d,%d,%.2f);", c.R * 255, c.G * 255, c.B * 255, see)
		end
		if item.Rotation and item.Rotation ~= 0 then
			style ..= `transform:rotate({item.Rotation}deg);`
		else
			style ..= "isolation:isolate;"
		end
		if item:IsA("ScrollingFrame") or item.ClipsDescendants then
			style ..= "overflow:hidden;"
		end
		local corner = item:FindFirstChildOfClass("UICorner")
		if corner then
			local r = corner.CornerRadius
			style ..= `border-radius:{r.Scale * math.min(iw, ih) + r.Offset}px;`
		end
		local stroke = item:FindFirstChildOfClass("UIStroke")
		if stroke and stroke.Enabled ~= false then
			style ..= `box-shadow:0 0 0 {stroke.Thickness or 1}px {css(stroke.Color)};`
		end
		local text = ""
		if item:IsA("TextLabel") then
			local across = tostring(item.TextXAlignment):match("%w+$")
			local down = tostring(item.TextYAlignment):match("%w+$")
			local heavy = item.Name ~= "Text" and tostring(item.FontFace):find("Merriweather")
			style ..= `color:{css(item.TextColor3)};font-size:{item.TextSize * 0.92}px;line-height:1.08;font-weight:{if heavy
				then 900
				else 800};display:flex;align-items:{if down == "Top" then "start" else "center"};justify-content:{if across
					== "Center"
				then "center"
				elseif across == "Right" then "end"
				else "start"};text-align:{across:lower()};white-space:{if item.TextWrapped then "pre-wrap" else "pre"};`
			text = item.Text or ""
		end
		table.insert(html, `<div style="{style}">{text}`)
		for _, child in item:GetChildren() do
			draw(child, iw, ih, sx)
		end
		table.insert(html, "</div>")
	end
	draw(root, w, h, 1)
	return table.concat(html)
end

if out and not fs.isDir(out) then
	fs.writeDir(out)
end
for _, size in SIZES do
	local w, h, input = size[1], size[2], if size[3] then "Touch" else "Keys"
	local scale = math.clamp(math.min(w / 1400, h / 820), 1, 2.6)
	w, h = w / scale, h / scale
	local root = roblox.Instance.new("Frame")
	root.Size = roblox.UDim2.fromOffset(whole(w), whole(h))
	root.Position = roblox.UDim2.new()
	root.BackgroundTransparency = 1
	local view = DeepView.new(root, actions)
	view.Layout(w, h, input)
	local function save(name, dark)
		if out then
			fs.writeFile(`{out}/{size[1]}x{size[2]}-{input}-{name}.html`, page(root, w, h, dark))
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
		Gate = "Beat Mother Morel, or forge Skin + Fists to 26 (now 12).",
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
	view.Boss("Hollowheart", 0.6)
	view.Notice("This rock needs a sharper pick.", "Bad")
	view.Loot({ Ore = 3, Stone = 1, Gems = 2 })
	save("mine", true)
	view.Hurt(0.2)
	view.Banner("The Last Ember", "Great geodes, and what guards them.", 3)
	Loader.Pressed.Leave()
	check(view.ConfirmFirst() ~= nil, "leaving is not asked twice")
	save("leave", true)
	table.clear(calls)
	Loader.Pressed.Yes()
	check(calls[1] == "Leave", "yes does not leave")
	view.Down(3)
	view.Boss(nil)
	view.Tick({ Hit = 0, Dash = 0, Skill = 0 }, {})
	save("down", true)
	view.State(
		stateOf({ Power = { Skin = 20, Fists = 20, Pick = 15, Bag = 10, Core = 10 }, Bag = { Gems = 99 }, BagMost = 99 })
	)
	view.OpenAnvil()
	view.Mode("None")
end

print(if failed == 0 then "deep layout: all checks passed" else `deep layout: {failed} checks failed`)
process.exit(if failed == 0 then 0 else 1)
