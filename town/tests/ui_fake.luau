-- A pretend screen for the sheets of the game: instances are plain tables that remember what they were given, time passes only
-- when told to, and every page can be measured on many screens. For expedition_ui and party_ui.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local ME = 7
local Fake = { Me = ME, Input = "Touch", Relayout = nil, Pages = {} }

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
local Meta = {}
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
Meta.__index = function(self, key)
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
Meta.__newindex = function(self, key, value)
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
	return setmetatable(self, Meta)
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

replaced["src/shared/Util/Signal.luau"] = { new = signal }
replaced["src/client/Ui/Feel.luau"] = { Buzz = function() end }
local root = newInstance("Frame")
replaced["src/client/Ui/Screen.luau"] = {
	Input = function()
		return Fake.Input
	end,
	Mount = function(_, _, fn)
		Fake.Relayout = fn
		return { Root = root }
	end,
}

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
			if string.match(above.Name, "^Party%d$") or string.match(above.Name, "^Row") or above.Name == "Result" then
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
	table.insert(Fake.Pages, { name = name, width = width, height = height, children = walk(root) })
end

-- The safe area of each, below Roblox's top bar
Fake.Screens = {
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

Fake.check, Fake.signal, Fake.node, Fake.load = check, signal, node, load
Fake.replaced, Fake.loaded, Fake.services, Fake.root = replaced, loaded, services, root
Fake.inputBegan, Fake.run, Fake.wait = inputBegan, run, wait
Fake.shown, Fake.find, Fake.inspect, Fake.capture = shown, find, inspect, capture
function Fake.Forget()
	loops = {}
	root:ClearAllChildren()
end

return Fake
