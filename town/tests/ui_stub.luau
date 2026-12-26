-- Enough of Roblox to run the game's screens in Lune: instances with real property names and types (a wrong one is an
-- error, as in Roblox), signals, tweens that arrive at once. For ui_run.luau and preview/ui.luau; run from the town folder.
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local Pictures = require("./pictures")
local Loader = require("./roblox_loader")

local Stub = { Loader = Loader, ScreenSize = roblox.Vector2.new(740, 360) }

local function signal()
	local listeners = {}
	local self = {}
	function self:Connect(fn)
		local connection = { Connected = true }
		function connection:Disconnect()
			connection.Connected = false
			listeners[connection] = nil
		end
		listeners[connection] = fn
		return connection
	end
	function self:Once(fn)
		local connection
		connection = self:Connect(function(...)
			connection:Disconnect()
			fn(...)
		end)
		return connection
	end
	function self:Fire(...)
		for _, fn in table.clone(listeners) do
			fn(...)
		end
	end
	function self:Wait()
		return nil
	end
	return self
end
Stub.Signal = signal

local EVENTS = {
	Activated = true,
	InputBegan = true,
	InputEnded = true,
	InputChanged = true,
	Completed = true,
	Changed = true,
	Died = true,
	Destroying = true,
}

local methods = {}
local meta = {}
local data = setmetatable({}, { __mode = "k" })

local function new(class: string, parent: any?)
	local object = setmetatable({}, meta)
	data[object] = {
		Class = class,
		Shadow = roblox.Instance.new(class),
		Values = {},
		Children = {},
		Attributes = {},
		Events = {},
		Watch = {},
	}
	object.Name = class
	if parent then
		object.Parent = parent
	end
	return object
end
Stub.New = new
Stub.Data = data

-- Bursts of particles are nothing to look at here
function methods.Emit() end

meta.__index = function(self, key)
	local own = data[self]
	if methods[key] then
		return methods[key]
	elseif key == "Parent" then
		return own.Parent
	elseif key == "ClassName" then
		return own.Class
	elseif own.Values[key] ~= nil then
		return own.Values[key]
	elseif EVENTS[key] then
		own.Events[key] = own.Events[key] or signal()
		return own.Events[key]
	elseif key == "Position" and own.Class == "Part" then
		return own.Values.CFrame.Position
	elseif key == "AbsoluteSize" and own.Class == "ScreenGui" then
		return Stub.ScreenSize
	elseif key == "AbsolutePosition" or key == "AbsoluteSize" then
		return roblox.Vector2.new(0, 0)
	end
	for _, child in own.Children do
		if data[child].Values.Name == key then
			return child
		end
	end
	return own.Shadow[key]
end

meta.__newindex = function(self, key, value)
	local own = data[self]
	if key == "Parent" then
		if own.Parent then
			local list = data[own.Parent].Children
			table.remove(list, table.find(list, self))
		end
		own.Parent = value
		if value then
			table.insert(data[value].Children, self)
		end
		return
	end
	-- One stand-in pointing to another (Sound.SoundGroup) means nothing to the real Instance behind it
	if key ~= "CurrentCamera" and key ~= "ImageContent" and value ~= nil and data[value] == nil then
		local ok, problem = pcall(function()
			own.Shadow[key] = value -- Roblox would complain here too
		end)
		if not ok then
			error(`{own.Class}.{key} = {tostring(value)}: {problem}`, 2)
		end
	end
	own.Values[key] = value
	if own.Watch[key] then
		own.Watch[key]:Fire()
	end
end
meta.__tostring = function(self)
	return data[self].Values.Name
end

function methods:IsA(class)
	return self.ClassName == class or data[self].Shadow:IsA(class)
end
function methods:GetChildren()
	return table.clone(data[self].Children)
end
function methods:GetDescendants()
	local list = {}
	local function walk(object)
		for _, child in data[object].Children do
			table.insert(list, child)
			walk(child)
		end
	end
	walk(self)
	return list
end
function methods:FindFirstChild(name, deep)
	for _, child in data[self].Children do
		if data[child].Values.Name == name then
			return child
		end
	end
	for _, child in if deep then data[self].Children else {} do
		local found = child:FindFirstChild(name, true)
		if found then
			return found
		end
	end
	return nil
end
function methods:WaitForChild(name)
	return self:FindFirstChild(name)
end
function methods:FindFirstChildOfClass(class)
	for _, child in data[self].Children do
		if data[child].Class == class then
			return child
		end
	end
	return nil
end
function methods:ClearAllChildren()
	for _, child in self:GetChildren() do
		child:Destroy()
	end
end
function methods:Destroy()
	self:ClearAllChildren()
	self.Parent = nil
end
function methods:GetAttribute(name)
	return data[self].Attributes[name]
end
function methods:SetAttribute(name, value)
	data[self].Attributes[name] = value
end
function methods:GetPropertyChangedSignal(name)
	local watch = data[self].Watch
	watch[name] = watch[name] or signal()
	return watch[name]
end
methods.GetAttributeChangedSignal = methods.GetPropertyChangedSignal
function methods:GetPivot()
	local root = self:FindFirstChild("HumanoidRootPart")
	return if root then root.CFrame else roblox.CFrame.new()
end
function methods:IsDescendantOf()
	return true
end

-- Services ---------------------------------------------------------------------------------------------------------

local services: { [string]: any } = {}
Stub.Services = services
services.GuiService = {
	ReducedMotionEnabled = true,
	GetGuiInset = function()
		return roblox.Vector2.new(0, 0)
	end,
}
services.TweenService = {
	Create = function(_, instance, _, goal)
		local tween = { Completed = signal() }
		function tween:Play()
			for key, value in goal do
				instance[key] = value
			end
			tween.Completed:Fire()
		end
		return tween
	end,
}

local environment = Loader.Environment
Pictures.Add(services, environment)
environment.Instance = { new = new }
environment.task = task
environment.TweenInfo = {
	new = function()
		return {}
	end,
}
environment.game.GetService = function(_, name)
	if name == "ReplicatedStorage" then
		local folder = Loader.Shared
		return {
			Shared = folder,
			WaitForChild = function()
				return folder
			end,
		}
	end
	return services[name] or {}
end
Loader.Environment = environment

-- A tap on a button.
function Stub.Tap(button)
	assert(button and button:IsA("TextButton"), "not a button")
	button.Activated:Fire()
end

-- Every visible GuiObject with where it is on a screen of this size: { Object, X, Y, W, H, Depth }.
function Stub.Rects(root, width: number, height: number)
	local list = {}
	local function walk(object, x, y, w, h, path)
		for _, child in data[object].Children do
			if child:IsA("GuiObject") and child.Visible then
				local size, position, anchor = child.Size, child.Position, child.AnchorPoint
				local cw = size.X.Scale * w + size.X.Offset
				local ch = size.Y.Scale * h + size.Y.Offset
				local cx = x + position.X.Scale * w + position.X.Offset - anchor.X * cw
				local cy = y + position.Y.Scale * h + position.Y.Offset - anchor.Y * ch
				local name = `{path}/{child.Name}`
				table.insert(list, { Object = child, X = cx, Y = cy, W = cw, H = ch, Path = name })
				walk(child, cx, cy, cw, ch, name)
			end
		end
	end
	walk(root, 0, 0, width, height, "")
	return list
end

return Stub
