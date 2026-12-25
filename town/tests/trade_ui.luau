-- Plays the trade screen without Roblox: the real controller, view and rules against a pretend server, on phones,
-- tablets and monitors. Checks that every key can be hit and nothing covers anything else.
--   lune run tests/trade_ui.luau              # the checks
--   lune run tests/trade_ui.luau /tmp/trade   # and every page as JSON for tests/preview/expedition.mjs
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local out = process.args[1]
local ME = 7
local clock = 1000

local function check(value: any, text: string)
	if not value then
		error(text, 2)
	end
end

local function signal()
	local handlers = {}
	return {
		Connect = function(_, fn)
			table.insert(handlers, fn)
			return { Disconnect = function() end }
		end,
		Fire = function(_, ...)
			for _, fn in table.clone(handlers) do
				fn(...)
			end
		end,
	}
end

-- Instances: plain tables that remember what they were given
local DEFAULTS = {
	Visible = true,
	ZIndex = 1,
	Text = "",
	TextSize = 14,
	Rotation = 0,
	BackgroundTransparency = 0,
	ClipsDescendants = false,
	Position = roblox.UDim2.new(),
	Size = roblox.UDim2.new(),
	AnchorPoint = roblox.Vector2.new(),
	Enabled = true,
	Scale = 1,
}
local EVENTS = { Activated = true, InputBegan = true, InputEnded = true }
local GUI = { Frame = true, TextLabel = true, TextButton = true, ScrollingFrame = true }
local Fake = {}
local function detach(self)
	local parent = rawget(self, "_parent")
	if parent then
		table.remove(parent._children, table.find(parent._children, self))
	end
	rawset(self, "_parent", nil)
end
local methods = {
	IsA = function(self, class)
		return self.ClassName == class or class == "Instance" or (class == "GuiObject" and GUI[self.ClassName] == true)
	end,
	FindFirstChild = function(self, name)
		for _, child in self._children do
			if child.Name == name then
				return child
			end
		end
		return nil
	end,
	Destroy = detach,
	ClearAllChildren = function(self)
		for _, child in table.clone(self._children) do
			detach(child)
		end
	end,
	SetAttribute = function(self, name, value)
		self._attributes[name] = value
	end,
	GetAttribute = function(self, name)
		return self._attributes[name]
	end,
}
Fake.__index = function(self, key)
	if methods[key] then
		return methods[key]
	elseif key == "Parent" then
		return rawget(self, "_parent")
	elseif EVENTS[key] then
		self._events[key] = self._events[key] or signal()
		return self._events[key]
	end
	local value = self._props[key]
	if value == nil then
		value = DEFAULTS[key]
	end
	return value
end
Fake.__newindex = function(self, key, value)
	if key == "Parent" then
		detach(self)
		if value then
			rawset(self, "_parent", value)
			table.insert(value._children, self)
		end
	else
		self._props[key] = value
	end
end
local function newInstance(class)
	local self = { ClassName = class, _children = {}, _props = { Name = class }, _attributes = {}, _events = {} }
	return setmetatable(self, Fake)
end

-- Modules
local replaced = {}
local loaded = {}
local environment
local function node(path)
	return setmetatable({ Path = path }, {
		__index = function(_, key)
			if key == "Parent" then
				return node((string.gsub(path, "/[^/]+$", "")))
			elseif key == "WaitForChild" then
				return function(self, name)
					return self[name]
				end
			end
			return node(`{path}/{key}`)
		end,
	})
end
local function load(target)
	local path = target.Path .. ".luau"
	if replaced[path] ~= nil then
		return replaced[path]
	elseif loaded[path] == nil then
		local scope = table.clone(environment)
		scope.script = target
		loaded[path] = luau.load(fs.readFile(path), { debugName = path, environment = scope, injectGlobals = true })()
	end
	return loaded[path]
end

local inputBegan = signal()
local services = {
	ReplicatedStorage = {
		WaitForChild = function()
			return node("src/shared")
		end,
	},
	Players = { LocalPlayer = { UserId = ME } },
	GuiService = { ReducedMotionEnabled = true },
	UserInputService = { InputBegan = inputBegan },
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
local loops = {}
environment = {
	require = load,
	game = {
		GetService = function(_, name)
			return services[name]
		end,
	},
	Instance = { new = newInstance },
	TweenInfo = { new = function() end },
	os = {
		clock = function()
			return clock
		end,
	},
	task = {
		wait = function()
			coroutine.yield()
		end,
	},
}
for name, value in roblox do
	if environment[name] == nil then
		environment[name] = value
	end
end

local function run(fn, ...)
	local thread = coroutine.create(fn)
	local ok, problem = coroutine.resume(thread, ...)
	check(ok, tostring(problem))
	table.insert(loops, thread)
end
-- Time passes for the client, and only there
local function wait(seconds)
	clock += seconds
	for _, thread in loops do
		if coroutine.status(thread) == "suspended" then
			local ok, problem = coroutine.resume(thread)
			check(ok, tostring(problem))
		end
	end
end

-- The pretend server
local Trade = load(node("src/shared/Sim/Trade"))
local Goods = load(node("src/shared/Config/GoodsConfig"))
local town, sent, notify
local answering = true
local changed = signal()
local fighting = false
local golem = { X = 0, Z = 0 }
local store = {
	Changed = changed,
	Mine = function()
		return sent
	end,
	IsFighting = function()
		return fighting
	end,
	Golem = function()
		return {
			GetPivot = function()
				return { Position = roblox.Vector3.new(golem.X, 0, golem.Z) }
			end,
		}
	end,
}
local function copy(value)
	if type(value) ~= "table" then
		return value
	end
	local other = {}
	for key, item in value do
		other[key] = copy(item)
	end
	return other
end
local function push()
	sent = copy(town)
	changed:Fire(ME, sent)
end
replaced["src/shared/Remotes.luau"] = {
	OnClientEvent = function(name, fn)
		check(name == "Notify", name)
		notify = fn
	end,
	FireServer = function(name, ...)
		if not answering then
			return
		end
		local ok, text
		if name == "SendCaravan" then
			local realm, good, back, again = ...
			ok, text = Trade.Send(town, realm, good, back, again, golem.X, golem.Z)
		else
			check(name == "CaravanAgain", name)
			ok, text = Trade.SetAgain(town, ...)
		end
		if text then
			notify(text, if ok then "Info" else "Bad")
		end
		push()
	end,
}
replaced["src/shared/Util/Signal.luau"] = { new = signal }
replaced["src/client/Ui/Feel.luau"] = { Buzz = function() end }
local root = newInstance("Frame")
local input = "Touch"
local relayout
replaced["src/client/Ui/Screen.luau"] = {
	Input = function()
		return input
	end,
	Mount = function(_, _, fn)
		relayout = fn
		return { Root = root }
	end,
}
local trips = false
local places = {}
local hud = {
	CloseSheets = function()
		return true
	end,
	HasTrips = function()
		return trips
	end,
	OpenPlace = function(name)
		table.insert(places, name)
	end,
}

local function fresh(people: number?): any
	local state = {
		TownId = ME,
		MostPeople = people or 60,
		NextId = 41,
		Clock = 0,
		Coins = 0,
		Buildings = { { Id = 1, Kind = "Market", Progress = 1, Health = 1, Work = 1 } },
		Goods = {},
		Limits = {},
		Trade = Trade.new(),
		Totals = {},
	}
	for good in Goods do
		state.Goods[good], state.Limits[good] = 60, 100
	end
	return state
end

-- Everything visible with where it is on the screen
type Shown = { Thing: any, X: number, Y: number, W: number, H: number, Clip: boolean, Under: { any } }
local function shown(width, height): { Shown }
	local list = {}
	local function walk(thing, x, y, w, h, clip, under)
		for _, child in thing._children do
			if GUI[child.ClassName] and child.Visible then
				local size, position, anchor = child.Size, child.Position, child.AnchorPoint
				local cw, ch = size.X.Scale * w + size.X.Offset, size.Y.Scale * h + size.Y.Offset
				local cx = x + position.X.Scale * w + position.X.Offset - anchor.X * cw
				local cy = y + position.Y.Scale * h + position.Y.Offset - anchor.Y * ch
				table.insert(list, { Thing = child, X = cx, Y = cy, W = cw, H = ch, Clip = clip, Under = under })
				local below = table.clone(under)
				table.insert(below, child)
				walk(child, cx, cy, cw, ch, clip or child.ClipsDescendants, below)
			end
		end
	end
	walk(root, 0, 0, width, height, false, {})
	return list
end

local function find(name: string, width, height, card: string?): Shown?
	for _, item in shown(width, height) do
		if item.Thing.Name == name and item.Thing.ClassName == "TextButton" then
			if card == nil then
				return item
			end
			for _, above in item.Under do
				if above.Name == card then
					return item
				end
			end
		end
	end
	return nil
end

local function overlap(a: Shown, b: Shown): boolean
	local x = math.min(a.X + a.W, b.X + b.W) - math.max(a.X, b.X)
	local y = math.min(a.Y + a.H, b.Y + b.H) - math.max(a.Y, b.Y)
	return x > 0.5 and y > 0.5
end

local function inspect(where: string, width: number, height: number)
	local panel: Shown? = nil
	local keys, solid = {}, {}
	for _, item in shown(width, height) do
		local name, class = item.Thing.Name, item.Thing.ClassName
		if class == "TextLabel" and item.Thing.Text ~= "" then
			check(item.Thing.TextSize >= 12, `{where}: {name} is written too small`)
		end
		if name == "Panel" then
			panel = item
		elseif name ~= "Shade" and name ~= "Dim" and not item.Clip then
			local frame = panel :: Shown
			check(
				item.X >= frame.X - 0.6
					and item.Y >= frame.Y - 0.6
					and item.X + item.W <= frame.X + frame.W + 0.6
					and item.Y + item.H <= frame.Y + frame.H + 0.6,
				`{where}: {name} sticks out of the sheet`
			)
			if class == "TextButton" then
				check(item.W >= 43.9 and item.H >= 43.9, `{where}: {name} is only {item.W} x {item.H}`)
				table.insert(keys, item)
			end
			if
				class == "TextButton"
				or (class == "TextLabel" and item.Thing.Text ~= "")
				or name == "Picture"
				or name == "Bar"
			then
				check(item.W > 0 and item.H > 0, `{where}: {name} has no room`)
				table.insert(solid, item)
			end
		end
	end
	check(panel, `{where}: no sheet`)
	check(#keys >= 1, `{where}: no keys`)
	for _, item in solid do
		for _, above in item.Under do
			if string.match(above.Name, "^Caravan%d$") or above.Name == "Result" then
				for _, card in shown(width, height) do
					if card.Thing == above then
						check(
							item.Y >= card.Y - 0.6 and item.Y + item.H <= card.Y + card.H + 0.6,
							`{where}: {item.Thing.Name} "{item.Thing.Text}" leaves {above.Name}`
						)
					end
				end
			end
		end
	end
	for i, a in solid do
		for j = i + 1, #solid do
			local b = solid[j]
			if not table.find(a.Under, b.Thing) and not table.find(b.Under, a.Thing) then
				check(
					not overlap(a, b),
					`{where}: {a.Thing.Name} "{a.Thing.Text}" covers {b.Thing.Name} "{b.Thing.Text}"`
				)
			end
		end
	end
end

local function color(value)
	return `#{value:ToHex()}`
end

local pages = {}
local function capture(name: string, width: number, height: number)
	local function walk(thing)
		local list = {}
		for order, child in thing._children do
			if GUI[child.ClassName] and child.Visible then
				local corner, stroke
				for _, extra in child._children do
					if extra.ClassName == "UICorner" then
						corner = { extra.CornerRadius.Scale, extra.CornerRadius.Offset }
					elseif extra.ClassName == "UIStroke" and extra.Enabled then
						stroke = { color(extra.Color), extra.Thickness }
					end
				end
				local size, position, anchor = child.Size, child.Position, child.AnchorPoint
				local isText = child.ClassName == "TextLabel" and child.Text ~= ""
				table.insert(list, {
					name = child.Name,
					order = order,
					z = child.ZIndex,
					size = { size.X.Scale, size.X.Offset, size.Y.Scale, size.Y.Offset },
					position = { position.X.Scale, position.X.Offset, position.Y.Scale, position.Y.Offset },
					anchor = { anchor.X, anchor.Y },
					back = if child.BackgroundColor3 then color(child.BackgroundColor3) else nil,
					clear = child.BackgroundTransparency,
					corner = corner,
					stroke = stroke,
					turn = child.Rotation,
					clip = child.ClipsDescendants,
					text = if isText then child.Text else nil,
					textSize = child.TextSize,
					textColor = if isText then color(child.TextColor3) else nil,
					heading = if isText then string.find(child.FontFace.Family, "Merriweather") ~= nil else nil,
					center = if isText then child.TextXAlignment == roblox.Enum.TextXAlignment.Center else nil,
					wrap = child.TextWrapped == true,
					line = child.LineHeight or 1,
					children = walk(child),
				})
			end
		end
		return list
	end
	table.insert(pages, { name = name, width = width, height = height, children = walk(root) })
end

-- The safe area of each, below Roblox's top bar
local SCREENS = {
	{ "small-phone-upright", 320, 480 },
	{ "phone-upright", 375, 650 },
	{ "tall-phone-upright", 430, 830 },
	{ "small-phone-sideways", 568, 270 },
	{ "phone-sideways", 734, 320 },
	{ "long-phone-sideways", 844, 340 },
	{ "tablet-upright", 768, 960 },
	{ "tablet-sideways", 1024, 700 },
	{ "monitor", 1400, 780 },
	{ "narrow-window", 600, 600 },
}

town = fresh(10)
local Controller = load(node("src/client/Controllers/TradeController"))
Controller:Init({ TownStore = store, HudController = hud })
relayout(375, 650)
sent = { Buildings = {} }
run(Controller.Start, Controller)
Controller.Open()
check(not Controller.IsOpen(), "opened without a town that knows trade")
push()
Controller.Open()
check(not Controller.IsOpen(), "opened before trade has")
town = fresh()
push()

local W, H = 375, 650
local function tap(name: string, card: string?)
	local item = find(name, W, H, card)
	check(item, `no key {name}`)
	item.Thing.Activated:Fire()
end
local function text(name: string, card: string?): string
	for _, item in shown(W, H) do
		if item.Thing.Name == name and item.Thing.ClassName == "TextLabel" then
			if card == nil then
				return item.Thing.Text
			end
			for _, above in item.Under do
				if above.Name == card then
					return item.Thing.Text
				end
			end
		end
	end
	error(`no text {name}`)
end
local function says(name: string, card: string?, word: string)
	local now = text(name, card)
	check(string.find(now, word, 1, true) ~= nil, `"{now}" without "{word}"`)
end

-- A player loads wood for Harrowmead, for grain, and waits
Controller.Open()
check(Controller.IsOpen(), "did not open")
check(find("Other", W, H) == nil, "no trips, no key to them")
tap("New")
says("Text", "Load1", "Wood")
tap("Load2")
says("Result", nil, "Stone")
tap("Load1")
says("Result", nil, "30 Wood")
says("Result", nil, "coins")
tap("Bring2")
says("Result", nil, "Grain")
tap("Sallowmere")
says("Result", nil, "Walk to the gate")
tap("Send")
check(#town.Trade.Caravans == 0, "sent to strangers")
tap("Harrowmead")
tap("Load1")
tap("Bring2")
tap("Again")
tap("Send")
local caravan = town.Trade.Caravans[1]
check(caravan and caravan.Good == "Wood" and caravan.Back == "Grain" and caravan.Again, "the wrong caravan")
says("Status", "Caravan1", "On the way there")
says("Why", nil, "70 people")
wait(caravan.Way + 10)
says("Status", "Caravan1", "At the market")
wait(caravan.Way)
says("Status", "Caravan1", "On the way home")
wait(500)
says("Status", "Caravan1", "Almost home")
tap("Stay", "Caravan1")
check(not town.Trade.Caravans[1].Again, "goes again though told not to")
Trade.Step(town, 1000)
push()
check(find("New", W, H), "the next one can go")

-- Too little to load, and a server that never answers
town.Goods.Stone = 2
push()
tap("New")
tap("Load2")
says("Result", nil, "Too little")
tap("Load3")
answering = false
tap("Send")
says("Why", nil, "load the wagons")
wait(10)
check(find("New", W, H), "still waiting for the server")
answering = true

-- Over to the trips and back; B on a gamepad; a fight
trips = true
wait(0.5)
tap("Other")
check(places[1] == "Expeditions" and not Controller.IsOpen(), "no way over to the trips")
input = "Gamepad"
Controller.Open()
tap("New")
check(services.GuiService.SelectedObject.Name == "Send", "a gamepad needs somewhere to start")
inputBegan:Fire({ KeyCode = roblox.Enum.KeyCode.ButtonB })
check(find("New", W, H), "B goes back")
inputBegan:Fire({ KeyCode = roblox.Enum.KeyCode.ButtonB })
check(not Controller.IsOpen(), "B closes")
input = "Touch"
Controller.Open()
fighting = true
wait(0.5)
check(not Controller.IsOpen(), "a fight closes the sheet")
Controller.Open()
check(not Controller.IsOpen(), "not in a fight")
fighting = false

-- Every page on every screen
local function visit(name: string, before: () -> ())
	before()
	for _, screen in SCREENS do
		W, H = screen[2], screen[3]
		relayout(W, H)
		inspect(`{name} on {screen[1]}`, W, H)
		if out then
			capture(`{name}-{screen[1]}`, W, H)
		end
	end
end
visit("first", function()
	town = fresh()
	push()
	Controller.Open()
end)
visit("plan", function()
	tap("New")
	tap("Load1")
end)
visit("plan-goods", function()
	town = fresh(400)
	for id in load(node("src/shared/Config/RealmConfig")).Realms do
		Trade.Meet(town, id)
	end
	town.Trade.Realms.Sallowmere.Trips = 30
	push()
	tap("Sallowmere")
	tap("Load2")
	tap("Bring2")
	tap("Again")
end)
visit("plan-locked", function()
	town = fresh()
	push()
	tap("Saltmere")
end)
visit("full", function()
	town = fresh(400)
	for id in load(node("src/shared/Config/RealmConfig")).Realms do
		Trade.Meet(town, id)
	end
	check(Trade.Send(town, "Sallowmere", "Mushrooms", "Herbs", true, 0, 0))
	check(Trade.Send(town, "Thornhallow", "Bread", "Mushrooms", true, 0, 0))
	check(Trade.Send(town, "Harrowmead", "Stone", "Coins", false, 0, 0))
	push()
	Controller.Close()
	Controller.Open()
	wait(0.5)
end)
visit("no-market", function()
	town = fresh()
	town.Buildings = {}
	push()
end)

if out then
	fs.writeDir(out)
	fs.writeFile(`{out}/expedition.json`, serde.encode("json", pages))
end
print(`trade screen: all checks passed on {#SCREENS} screens`)
