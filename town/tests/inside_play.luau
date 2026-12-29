-- The hero's game with caverns (HERO.md and CAVERNS.md together), as a player's machine runs it, without Roblox: both switches
-- are on here, whatever the repository says. The real controllers (inside, camera, city, markers, weather, sound) on
-- stand-ins for instances: going in and out, the light and that it is given back, the doors, the view from above, planning in a
-- cavern, and that whatever is about the golem looks at the golem that sleeps outside.
--   lune run tests/inside_play.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
require("./roblox_loader").Caverns(true)
local Pictures = require("./pictures")
local Stub = require("./ui_stub")
local Loader = Stub.Loader
local Vector2, Vector3, CFrame = roblox.Vector2, roblox.Vector3, roblox.CFrame
do
	local config = table.clone(Loader.Require("src/shared/Config/InsideConfig.luau"))
	config.Enabled = true
	config.OnFoot = process.args[1] ~= "above" -- "above": the game without walking on foot, at the end of this file
	Loader.Replace("src/shared/Config/InsideConfig.luau", table.freeze(config))
end

local environment = Loader.Environment
-- Lune makes a new object for the same enum item every time, so they could not be keys of tables
local Enum = setmetatable({}, {
	__index = function(all, kind)
		local items = setmetatable({}, {
			__index = function(own, name)
				local item = roblox.Enum[kind][name]
				rawset(own, name, item)
				return item
			end,
		})
		rawset(all, kind, items)
		return items
	end,
})
environment.Enum = Enum
Pictures.Add(Stub.Services, environment)
local clock = 1000
environment.os = setmetatable({
	clock = function()
		return clock
	end,
}, { __index = os })
local passed, failed, warnings = 0, 0, 0
environment.warn = function(...)
	warnings += 1
	print("  warning:", ...)
end
local real = environment.CFrame
environment.CFrame = setmetatable({
	lookAt = real.lookAt,
	lookAlong = function(at, way)
		return real.lookAt(at, at + way)
	end,
}, { __index = roblox.CFrame })

local function check(ok, what)
	if ok then
		passed += 1
	else
		failed += 1
		print(`  failed: {what}`)
	end
end
local function same(got, wanted, what)
	check(got == wanted, `{what}: {got} instead of {wanted}`)
end

-- A phone, or another screen ------------------------------------------------------------------------------------------------

local TOP = 0
local camera = {
	CFrame = real.lookAt(Vector3.new(0, 20, 60), Vector3.new(0, 10, 0)),
	Focus = CFrame.new(0, 10, 0),
	FieldOfView = 70,
	ViewportSize = Stub.ScreenSize,
	CameraType = Enum.CameraType.Custom,
}
local function rays()
	local size = Stub.ScreenSize
	return size, size.Y / 2 / math.tan(math.rad(camera.FieldOfView) / 2)
end
function camera:ScreenPointToRay(x, y)
	local size, focal = rays()
	local way = Vector3.new(x - size.X / 2, size.Y / 2 - y - TOP, -focal).Unit
	return { Origin = camera.CFrame.Position, Direction = camera.CFrame:VectorToWorldSpace(way) }
end
function camera:WorldToScreenPoint(place)
	local size, focal = rays()
	local at = camera.CFrame:PointToObjectSpace(place)
	return Vector3.new(size.X / 2 + at.X / -at.Z * focal, size.Y / 2 - at.Y / -at.Z * focal - TOP, -at.Z), at.Z < 0
end
camera.WorldToViewportPoint = camera.WorldToScreenPoint
camera.ViewportPointToRay = camera.ScreenPointToRay
local workspaceStub = Stub.New("Folder")
workspaceStub.CurrentCamera = camera
environment.workspace = workspaceStub

-- The golem --------------------------------------------------------------------------------------------------------------------

local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local Grid = Loader.Require("src/shared/Grid.luau")
local host = Stub.New("Model")
host.Name = "Golem"
for id, info in GridConfig.Grids do
	if host:FindFirstChild(info.BodyPart) == nil then
		local part = Stub.New("Part")
		part.Name = info.BodyPart
		local at = Vector3.new(0, 10, 0)
		if string.find(id, "Arm") or string.find(id, "Leg") then
			at += Vector3.new(if string.find(id, "Left") then -4 else 4, if string.find(id, "Arm") then 0 else -5, 0)
		end
		part.CFrame = CFrame.new(at)
		part.Parent = host
	end
end
local root = Stub.New("Part")
root.Name, root.CFrame, root.Parent = "HumanoidRootPart", CFrame.new(0, 10, 0), host
host:SetAttribute("TownId", 1)
host:SetAttribute("BodyScale", 4)
local humanoid = Stub.New("Humanoid")
Stub.Data[humanoid].Values.FloorMaterial = Enum.Material.Grass
Stub.Data[humanoid].Values.GetState = function()
	return Enum.HumanoidStateType.Running
end
humanoid.Health, humanoid.CameraOffset, humanoid.Parent = 100, Vector3.new(0, 0, 0), host

-- Services -----------------------------------------------------------------------------------------------------------------------

local services = Stub.Services
local gui = Stub.New("Folder")
gui.Name = "PlayerGui"
local player = {
	UserId = 1,
	Character = host,
	CameraMinZoomDistance = 0.5,
	CameraMaxZoomDistance = 128,
	CharacterAdded = Stub.Signal(),
	CharacterRemoving = Stub.Signal(),
	WaitForChild = function()
		return gui
	end,
}
services.Players = { LocalPlayer = player }
services.CollectionService = {
	GetTagged = function()
		return { host }
	end,
}
local bound = {}
services.RunService = {
	RenderStepped = Stub.Signal(),
	PreSimulation = Stub.Signal(),
	BindToRenderStep = function(_, name, priority, fn)
		bound[name] = { At = priority, Run = fn }
	end,
	UnbindFromRenderStep = function(_, name)
		bound[name] = nil
	end,
}
local preferred = Stub.Signal()
services.UserInputService = {
	PreferredInput = Enum.PreferredInput.Touch,
	TouchEnabled = true,
	InputBegan = Stub.Signal(),
	InputChanged = Stub.Signal(),
	InputEnded = Stub.Signal(),
	WindowFocusReleased = Stub.Signal(),
	GetPropertyChangedSignal = function()
		return preferred
	end,
	GetGamepadState = function()
		return {}
	end,
	GetMouseLocation = function()
		return Vector2.zero
	end,
}
services.UserInputService.GetFocusedTextBox = function() end
-- Keys go to the highest action first, as in Roblox; what sinks them is "processed" for everybody else
local actions = {}
services.ContextActionService = {
	BindActionAtPriority = function(_, name, fn, _, priority, ...)
		actions[name] = { Run = fn, At = priority, Keys = { ... } }
	end,
	UnbindAction = function(_, name)
		actions[name] = nil
	end,
}
local cameraZooms = 0
services.ContextActionService:BindActionAtPriority("RbxCameraKeypress", function()
	cameraZooms += 1
	return Enum.ContextActionResult.Pass
end, false, Enum.ContextActionPriority.Medium.Value, Enum.KeyCode.I, Enum.KeyCode.O)
local function sunk(input, code)
	local list = {}
	for name, action in actions do
		if table.find(action.Keys, code) then
			table.insert(list, { Name = name, Run = action.Run, At = action.At })
		end
	end
	table.sort(list, function(a, b)
		return a.At > b.At
	end)
	for _, action in list do
		if action.Run(action.Name, input.UserInputState, input) == Enum.ContextActionResult.Sink then
			return true
		end
	end
	return false
end
local walks = nil
services.StarterGui = {
	SetCoreGuiEnabled = function(_, _, on)
		walks = on
	end,
}
services.TextChatService = {
	FindFirstChildOfClass = function() end,
}
services.TweenService.GetValue = function(_, share)
	return share
end

-- The server: what is asked for, and the real sim answering --------------------------------------------------------------------------

local KingdomSim = Loader.Require("src/shared/Sim/KingdomSim.luau")
local calls, clients = {}, {}
Loader.Replace("src/shared/Remotes.luau", {
	OnClientEvent = function(name, fn)
		clients[name] = clients[name] or {}
		table.insert(clients[name], fn)
	end,
	FireServer = function(name, ...)
		table.insert(calls, { Name = name, ... })
	end,
})
local function fire(name, ...)
	for _, fn in clients[name] or {} do
		task.spawn(fn, ...)
	end
end
local function last(name)
	for index = #calls, 1, -1 do
		if calls[index].Name == name then
			return calls[index]
		end
	end
	return nil
end

-- The controllers ----------------------------------------------------------------------------------------------------

local SKY = {
	Ambient = roblox.Color3.fromRGB(104, 98, 92),
	OutdoorAmbient = roblox.Color3.fromRGB(150, 146, 138),
	Brightness = 2.7,
	ClockTime = 13.25,
	ColorShift_Top = roblox.Color3.fromRGB(46, 34, 14),
	EnvironmentDiffuseScale = 0.4,
	EnvironmentSpecularScale = 0.2,
	ExposureCompensation = 0,
	FogColor = roblox.Color3.fromRGB(192, 192, 192),
	FogStart = 0,
	FogEnd = 100000,
}
local lighting = Stub.New("Folder")
lighting.Name = "Lighting"
Stub.Data[lighting].Shadow = {} -- the service itself can't be made here; it takes what is written
for name, value in SKY do
	lighting[name] = value
end
local air = Stub.New("Atmosphere", lighting)
services.Lighting = lighting
services.SoundService = Stub.New("Folder")
services.Debris = { AddItem = function() end }
services.ContentProvider = { PreloadAsync = function() end }
Stub.Data[workspaceStub].Shadow = {}
workspaceStub.BulkMoveTo = function() end
workspaceStub.Raycast = function() -- there is always ground right under the golem
	return {}
end
environment.RaycastParams = {
	new = function()
		return {}
	end,
}
environment.Random = {
	new = function()
		return {
			NextNumber = function(_, a, b)
				return if a then (a + b) / 2 else 0.5
			end,
			NextInteger = function(_, a)
				return a
			end,
		}
	end,
}
-- What Lune has no default for
local STILL = { Part = "AssemblyLinearVelocity", Sound = "IsPlaying" }
local function made(class, parent)
	local object = Stub.New(class, parent)
	if STILL[class] then
		Stub.Data[object].Values[STILL[class]] = if class == "Sound" then false else Vector3.zero
	end
	if class == "Model" then -- its PrimaryPart is one of our own tables
		Stub.Data[object].Shadow = {
			IsA = function(_, name)
				return name == "Model" or name == "Instance"
			end,
		}
	end
	if class == "Sound" then
		for _, name in { "Play", "Pause", "Stop" } do
			Stub.Data[object].Values[name] = function() end
		end
		Stub.Data[object].Values.Ended = Stub.Signal()
	end
	return object
end
environment.Instance = { new = made }
Stub.Data[root].Values.AssemblyLinearVelocity = Vector3.zero
services.ContextActionService.BindAction = function(_, name, fn, _, ...)
	services.ContextActionService:BindActionAtPriority(name, fn, false, 1000, ...)
end
services.UserInputService.IsKeyDown = function()
	return false
end

local controllers = {}
local quiet = setmetatable({}, {
	__index = function()
		return function() end
	end,
})
local land = {} -- the models the renderer would have drawn, by grid
local focus = nil
Loader.Replace(
	"src/client/City/CityRenderer.luau",
	setmetatable({
		LandModel = function(_, id)
			return land[id]
		end,
		SetFocus = function(id)
			focus = id
		end,
	}, getmetatable(quiet))
)
Loader.Replace("src/client/City/CityPeople.luau", quiet)
for _, name in
	{
		"TownStore",
		"StageController",
		"CameraController",
		"CityController",
		"HudController",
		"MarkerController",
		"BuildController",
		"CaveController",
		"SoundController",
		"JuiceController",
		"WeatherController",
		"InsideController",
	}
do
	controllers[name] = Loader.Require(`src/client/Controllers/{name}.luau`)
end
controllers.LoadingController = { Open = false } -- the cover has gone
controllers.DeepController = {
	Changed = Stub.Signal(),
	NearChanged = Stub.Signal(),
	Enter = function() end,
	IsDeep = function()
		return false
	end,
	IsNear = function()
		return false
	end,
}
for _, name in { "ExpeditionController", "BoardingController" } do
	controllers[name] = {
		Changed = Stub.Signal(),
		Waiting = function()
			return 0
		end,
		IsOpen = function()
			return false
		end,
		Close = function() end,
	}
end
controllers.StageController.Preview = function() end
local ordered = {}
for _, controller in controllers do
	table.insert(ordered, controller)
end
table.sort(ordered, function(a, b)
	return (a.Priority or 100) < (b.Priority or 100)
end)
for _, controller in ordered do
	if controller.Init then
		controller:Init(controllers)
	end
end
for _, controller in ordered do
	if controller.Start then
		task.spawn(controller.Start, controller)
	end
end
task.wait()
local Store, City, Camera = controllers.TownStore, controllers.CityController, controllers.CameraController
local Hero, Marker = controllers.InsideController, controllers.MarkerController

local function frames(count)
	for _ = 1, count do
		clock += 1 / 30
		local list = {}
		for _, entry in bound do
			table.insert(list, entry)
		end
		table.sort(list, function(a, b)
			return a.At < b.At
		end)
		for _, entry in list do
			entry.Run(1 / 30)
		end
		services.RunService.RenderStepped:Fire(1 / 30)
		services.RunService.PreSimulation:Fire(1 / 30)
	end
	task.wait()
end

local Body = Loader.Require("src/shared/Body.luau")
local CityMath = Loader.Require("src/client/Ui/CityMath.luau")
local Inside = Loader.Require("src/shared/Inside.luau")
local InsideConfig = Loader.Require("src/shared/Config/InsideConfig.luau")
local Carve = Loader.Require("src/shared/Carve.luau")
local CavernStyle = Loader.Require("src/shared/Config/CavernStyle.luau")
local KingdomMaker = Loader.Require("src/shared/Sim/KingdomMaker.luau")
local NearWall = Loader.Require("src/client/Inside/NearWall.luau")
assert(GridConfig.Caverns and InsideConfig.Enabled, "this run is about both switches")

local function isIsland()
	for name, value in SKY do
		if lighting[name] ~= value then
			return false, name
		end
	end
	return air.Parent == lighting and lighting:FindFirstChildOfClass("Sky") == nil, "sky"
end

local function play()
	-- 1. Outside: a golem with the body it has, and caverns that are not on it -------------------------------------------

	local new = KingdomSim.new(1, "Test")
	fire("TownState", KingdomSim.Clone and KingdomSim.Clone(new) or table.clone(new))
	frames(3)
	check(
		Store.Golem() == host and Store.HostOf(1) == host and not Store.IsHero(),
		"outside the character is the golem"
	)
	City.Toggle()
	frames(30)
	check(City.IsOpen() and City.Grid() == "LeftShoulder", `planning outside opens on a deck: {City.Grid()}`)
	check(Camera.Focused() == "LeftShoulder", "and the camera looks at it")
	City.ShowBuilding(-1)
	clock += 5
	City.Toggle()
	frames(60)
	check(not City.IsOpen() and camera.CameraType == Enum.CameraType.Custom, "the camera is Roblox's again")
	check((isIsland()), "the island's light is untouched outside")
	calls = {}
	City.GoInside()
	check(last("InsideEnter") ~= nil, "the key to the inside asks the server for the hero")

	-- 2. Going in ------------------------------------------------------------------------------------------------------------

	local hero = made("Model")
	hero.Name = "Hero"
	local body = made("Part")
	body.Name, body.Size, body.Parent = "HumanoidRootPart", Vector3.new(2, 2, 1), hero
	hero.PrimaryPart = body
	local legs = Stub.New("Humanoid")
	legs.HipHeight, legs.Health, legs.CameraOffset, legs.Parent = 2, 100, Vector3.new(0, 0, 0), hero
	local origin = Inside.Origin(3)
	local function enter(state)
		-- As the server does it: the golem that sleeps, the hero's body at the start, then the word
		local grid, start, look = Inside.Start(state)
		body.CFrame = real.lookAt(origin + start + Vector3.new(0, 3.3, 0), origin + look + Vector3.new(0, 3.3, 0))
		host.Name = "Sleeper"
		player.Character = hero
		player.CharacterRemoving:Fire(host)
		player.CharacterAdded:Fire(hero)
		fire("InsideState", { Inside = true, Slot = 3, Hero = "Fieldstone" })
		frames(3)
		return grid, start, look
	end
	local function comeOut()
		player.Character = host
		player.CharacterRemoving:Fire(hero)
		player.CharacterAdded:Fire(host)
		fire("InsideState", { Inside = false, Slot = 0 })
		frames(3)
	end
	if not InsideConfig.OnFoot then
		-- The game as Rafael wants it: no walking on foot in the towns
		for index, id in { "Chest", "LeftShoulder" } do
			table.insert(new.Buildings, {
				Id = 900 + index,
				Kind = "Tree",
				Grid = id,
				Plot = 5,
				Turn = 0,
				Level = 1,
				Health = 1,
				Progress = 1,
				Work = 1,
			})
		end
		fire("TownState", new)
		enter(new)
		frames(60)
		check(City.IsOpen() and City.Grid() == "Chest", `going in opens the city view: {City.Grid()}`)
		check(camera.CFrame.LookVector.Y < -0.6, "the camera looks down on the cavern")
		Hero.SetView("Foot")
		check(Hero.View() == "Above", "nobody walks there on foot")
		calls = {}
		clock += 2
		City.Toggle()
		frames(5)
		check(not City.IsOpen() and last("InsideLeave") ~= nil, "closing the city view leads out again")
		check(Hero.View() == "Above", "and never to the hero's feet")
		comeOut()
		frames(30)
		check(camera.CameraType == Enum.CameraType.Custom, "the camera is Roblox's, for the golem")
		-- And once more: the city view opens each time
		clock += 2
		enter(new)
		frames(60)
		check(City.IsOpen() and City.Grid() == "Chest", "the second time as well")
		calls = {}
		clock += 2
		City.GoInside()
		frames(5)
		check(last("InsideLeave") ~= nil, "the key to the inside leads out as well")
		comeOut()
		-- One tap leads to what lies on the other side
		frames(60)
		clock += 2
		City.GoOutside()
		frames(30)
		check(City.IsOpen() and City.Grid() == "LeftShoulder", `planning outside: {City.Grid()}`)
		calls = {}
		clock += 2
		City.ShowBuilding(new.Buildings[1].Id)
		frames(5)
		check(not City.IsOpen() and last("InsideEnter") ~= nil, "a house inside: the way in is asked for")
		enter(new)
		frames(60)
		check(City.IsOpen() and City.Grid() == "Chest", `and its card is open in there: {City.Grid()}`)
		calls = {}
		clock += 2
		City.ShowBuilding(new.Buildings[2].Id)
		frames(5)
		check(last("InsideLeave") ~= nil, "a house outside: the way out is asked for")
		comeOut()
		for _ = 1, 10 do
			task.wait(0.05)
			frames(5)
		end
		check(City.IsOpen() and City.Grid() == "LeftShoulder", `and planning goes on there: {City.Grid()}`)
		-- The server said no: nothing happens much later
		clock += 2
		City.ShowBuilding(new.Buildings[1].Id)
		frames(5)
		clock += 60
		enter(new)
		frames(60)
		check(City.IsOpen() and City.Grid() == "Chest", "an old wish is forgotten, the city view opens as always")
		clock += 2
		City.Toggle()
		comeOut()
		check(warnings == 0, `{warnings} warnings`)
		return
	end
	local grid, start, look = enter(new)
	local stage = Hero.Host()
	check(Hero.IsInside() and Hero.Grid() == "Chest" and grid == "Chest", "the hero is in the chest")
	check(
		stage ~= nil and stage:GetAttribute("Stage") == true and Store.HostOf(1) == stage,
		"its kingdom is on the stage"
	)
	check(Store.Golem() == host and Store.BodyOf(1) == host, "the golem is the one that sleeps outside")
	check(last("InsideReady") ~= nil, "the server hears that the ground is there")
	check(focus == "Chest", "the chest is drawn in full")
	local toHeart = camera.CFrame.LookVector:Dot((origin + look - camera.CFrame.Position).Unit)
	check(toHeart > 0.9, string.format("the camera is behind the hero and looks at the heart: %.2f", toHeart))

	-- 3. The light under the stone ---------------------------------------------------------------------------------------------

	local LIGHT = InsideConfig.Light
	check(
		lighting.ClockTime == 0 and lighting.Brightness == 0 and lighting.Ambient == LIGHT.Ambient,
		"no sun in the cavern"
	)
	check(air.Parent == nil, "no haze of the island over the fog")
	local vault = workspaceStub:FindFirstChild("InsideVault")
	check(vault ~= nil and #vault:GetChildren() == 6, "a dark vault instead of the sky")
	-- The server goes on writing the time of day
	lighting.ClockTime, lighting.Brightness = 14, 2.5
	frames(1)
	check(lighting.ClockTime == 0 and lighting.Brightness == 0, "also after the server has written the time of day")
	frames(120)
	check(lighting.FogEnd == LIGHT.Foot.End, "the dark is near on foot")
	Hero.SetView("Above")
	frames(60)
	local eye = (camera.CFrame.Position - origin).Magnitude
	check(lighting.FogStart >= LIGHT.Above.Start and lighting.FogStart > eye, "and far from above")
	do
		local lid = math.huge
		for _, part in vault and workspaceStub:FindFirstChild("InsideVault"):GetChildren() or {} do
			lid = math.min(lid, (part.Position - origin).Magnitude)
		end
		check(lid > eye, `the camera is inside the dark vault: {eye} of {lid}`)
	end

	-- 4. From above ----------------------------------------------------------------------------------------------------------------

	local function seen(state, id)
		local least, most, count, out = Vector2.new(1, 1) * math.huge, Vector2.new(-1, -1) * math.huge, 0, 0
		local size = Stub.ScreenSize
		local columns = GridConfig.Grids[id].Columns
		for cell in Inside.Walkable(state, id) do
			-- The hollow, not the road that leads out of it
			local column, row = (cell - 1) % columns + 1, (cell - 1) // columns + 1
			if math.abs(column - 24.5) < 8 and math.abs(row - 22.5) < 8 then
				local at = camera:WorldToScreenPoint(origin + Inside.Place(id, cell))
				least = Vector2.new(math.min(least.X, at.X), math.min(least.Y, at.Y))
				most = Vector2.new(math.max(most.X, at.X), math.max(most.Y, at.Y))
				count += 1
				out += if at.X < 0 or at.Y < 0 or at.X > size.X or at.Y > size.Y then 1 else 0
			end
		end
		return (most.Y - least.Y) / size.Y, out, count
	end
	local pitch = math.deg(math.asin(-camera.CFrame.LookVector.Y))
	check(math.abs(pitch - 55) < 0.5, string.format("the view from above looks 55 degrees down: %.1f", pitch))
	for _, size in { Vector2.new(740, 360), Vector2.new(1920, 1080), Vector2.new(390, 800) } do
		Stub.ScreenSize = size
		camera.ViewportSize = size
		Hero.SetView("Foot")
		frames(2)
		Hero.SetView("Above")
		frames(40)
		local share, out, count = seen(new, "Chest")
		local wide = size.X > size.Y
		check(
			out == 0 and (not wide or share > 0.55),
			string.format(
				"%dx%d: a new golem's cavern fills the picture: %.2f of its height, %d of %d cells outside",
				size.X,
				size.Y,
				share,
				out,
				count
			)
		)
	end
	Stub.ScreenSize = Vector2.new(740, 360)
	camera.ViewportSize = Stub.ScreenSize
	Hero.SetView("Foot")
	frames(5)
	check(camera.CameraType == Enum.CameraType.Custom, "back on foot the camera is Roblox's")

	-- 5. Planning in a cavern: the camera and the pointer ----------------------------------------------------------------------

	City.Toggle()
	frames(60)
	check(City.IsOpen() and City.Grid() == "Chest", `planning inside opens in the cavern: {City.Grid()}`)
	local down = -camera.CFrame.LookVector.Y
	check(down > 0.6, string.format("the camera looks down on it: %.2f", down))
	local floor = origin + Inside.Frame("Chest")
	check(
		math.abs(camera.CFrame.Position.X - floor.X) < 200 and camera.CFrame.Position.Y > floor.Y,
		"and stands over it on the stage"
	)
	do
		local wrong = 0
		local scale = Body.Scale(stage)
		local base = CityMath.Base(stage, "Chest", scale)
		for cell = 1, Grid.Count("Chest"), 37 do
			local at = camera:WorldToScreenPoint(origin + Inside.Place("Chest", cell))
			if at.Z > 0 then
				local ray = camera:ScreenPointToRay(at.X, at.Y)
				local hit = CityMath.Hit(
					"Chest",
					base:PointToObjectSpace(ray.Origin) / scale,
					base:VectorToObjectSpace(ray.Direction),
					false
				)
				wrong += if hit and CityMath.CellAt("Chest", hit) == cell then 0 else 1
			end
		end
		check(wrong == 0, `a pointer means the cell it lies on: {wrong} wrong`)
	end
	check(lighting.ClockTime == 0, "the light of the cavern stays while planning")
	do
		-- The same free city view as on open land: it fills the screen, goes all the way round and down to the street
		local layout = City.Layout()
		check(layout.City == true, "the city view's layout in a cavern")
		local before = camera.CFrame
		local over = before.Position.Y - floor.Y
		local turned = 0
		for _ = 1, 8 do
			local was = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
			Camera.Orbit(45, 0)
			frames(60)
			local now = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
			turned += math.deg(math.acos(math.clamp(was.Unit:Dot(now.Unit), -1, 1)))
		end
		check(math.abs(turned - 360) < 8, `the view turns all the way round: {turned}`)
		check((camera.CFrame.Position - before.Position).Magnitude < 3, "and is back where it began")
		Camera.Zoom(1e-6)
		frames(90)
		local low = camera.CFrame.Position.Y - floor.Y
		check(low < over * 0.7 and low > 3, `down to the street, never into the floor: {low} of {over}`)
		Camera.Zoom(1e6)
		frames(90)
		check(camera.CFrame.Position.Y - floor.Y > over, "and out to all of it")
	end
	clock += 5
	City.Toggle()
	frames(40)
	clock += 5

	-- A new golem is never stuck: the key "Plan city" opens on the ground the hero stands on, with what digs in the hand
	City.GoOutside()
	frames(60)
	check(City.IsOpen() and City.Grid() == "Chest", `"Plan city" opens where the hero stands: {City.Grid()}`)
	check(City.Tool() == "Dig", `and what was asked for first is in the hand: {City.Tool()}`)
	do
		local mine = Store.Get(1)
		local _, _, _, rock = Grid.FindRoom(mine, "Chest", "House")
		check(rock ~= nil and #rock > 0, "a first house needs some rock dug")
		local top = Vector3.yAxis * (CavernStyle.WallHigh + CavernStyle.Mark.Over) * GridConfig.Cell * Body.Scale(stage)
		local from = camera:WorldToScreenPoint(origin + Inside.Place("Chest", rock[1]) + top)
		local to = camera:WorldToScreenPoint(origin + Inside.Place("Chest", rock[#rock]) + top)
		local finger = {
			UserInputType = Enum.UserInputType.MouseButton1,
			KeyCode = Enum.KeyCode.World95, -- no key; not every Lune knows "Unknown"
			Position = Vector3.new(from.X, from.Y, 0),
			UserInputState = Enum.UserInputState.Begin,
		}
		local input = services.UserInputService
		input.InputBegan:Fire(finger, false)
		frames(2)
		finger.Position = Vector3.new(to.X, to.Y, 0)
		input.InputChanged:Fire({
			UserInputType = Enum.UserInputType.MouseMovement,
			KeyCode = finger.KeyCode,
			Position = finger.Position,
			UserInputState = Enum.UserInputState.Change,
		}, false)
		frames(2)
		finger.UserInputState = Enum.UserInputState.End
		input.InputEnded:Fire(finger, false)
		frames(20)
		local sent = last("Carve")
		check(sent ~= nil and sent[2] == "Dig" and sent[1] == "Chest", "a drag over the rock is sent to be dug")
		-- What the player saw under the finger is what is dug: the stroke covers the rock it began and ended on
		if sent then
			local under = {}
			for _, cell in Carve.CellsOf("Chest", Carve.Stroke("Chest", sent[3], sent[4])) do
				under[cell] = true
			end
			check(under[rock[1]] and under[rock[#rock]], "just where the finger was on the rock's top")
		end

		-- On the face of a wall behind open floor it is that wall, not the floor that lies hidden behind it
		clock += 5
		local columns = GridConfig.Grids.Chest.Columns
		local away = if camera.CFrame.LookVector.Z > 0 then columns else -columns
		local cells = mine.Land.Chest.Cells
		local wall = Grid.Cell("Chest", GridConfig.Heart.Left, GridConfig.Heart.Bottom)
		while Grid.IsDug(cells, wall) do
			wall += away
		end
		local face = Inside.Place("Chest", wall):Lerp(Inside.Place("Chest", wall - away), 0.45)
		local seen = camera:WorldToScreenPoint(origin + face + top * 0.4)
		calls = {}
		finger.Position = Vector3.new(seen.X, seen.Y, 0)
		finger.UserInputState = Enum.UserInputState.Begin
		input.InputBegan:Fire(finger, false)
		frames(2)
		finger.UserInputState = Enum.UserInputState.End
		input.InputEnded:Fire(finger, false)
		frames(20)
		sent = last("Carve")
		local near = sent and Vector2.new((wall - 1) % columns + 0.5, (wall - 1) // columns + 0.5)
		check(
			sent ~= nil and (sent[3][1] - near).Magnitude < 1,
			`a tap on a wall digs that wall: {sent and sent[3][1]}, {near}`
		)
	end
	clock += 5
	City.Toggle()
	frames(40)
	check(not City.IsOpen() and Hero.Grid() == "Chest", "and back to the hero")

	-- 6. Through every door of an open kingdom, there and back ------------------------------------------------------------------

	local full = KingdomMaker.OldMoss(1, "Test", 5)
	for id in GridConfig.Grids do
		full.Open[id] = true
	end
	fire("TownState", full)
	frames(20)
	local doors, lost, faces, sky, dark = 0, 0, 0, 0, 0
	local function take(id, door)
		-- The hero walks to the way's cell in its own grid, and on into the passage
		body.CFrame = CFrame.new(origin + Inside.Place(id, door.Cell) + Vector3.new(0, 3.3, 0))
		clock += 2
		frames(2)
		if Hero.Grid() == id then
			clock += 2
			body.CFrame = CFrame.new(origin + door.Center)
			frames(1)
		end
		doors += 1
		if Hero.Grid() ~= door.To.Grid then
			lost += 1
			print("   ", id, door.Cell, "to", door.To.Grid, "but in", Hero.Grid())
			return
		end
		if door.Face then
			local looks = body.CFrame.LookVector:Dot(door.Face) > 0.99 and camera.CFrame.LookVector:Dot(door.Face) > 0.7
			faces += if looks then 0 else 1
		end
		frames(2)
		if Hero.Grid() ~= door.To.Grid then
			lost += 1 -- taken straight back
		end
		if GridConfig.Grids[door.To.Grid].Kind == "Deck" then
			sky += if lighting.ClockTime ~= 0 and air.Parent == lighting then 0 else 1
		else
			dark += if lighting.ClockTime == 0 then 0 else 1
		end
	end
	local been = { Chest = true }
	local function visit(id)
		for _, door in Inside.Doors(full, id) do
			take(id, door)
			local there = door.To.Grid
			if not been[there] then
				been[there] = true
				visit(there)
			end
			for _, back in Inside.Doors(full, there) do
				if back.To.Grid == id and back.Cell == door.To.Cell then
					take(there, back)
				end
			end
		end
	end
	visit("Chest")
	local grids = 0
	for _ in been do
		grids += 1
	end
	check(grids == 10, `all ten grids are reached on foot: {grids}`)
	check(doors > 16 and lost == 0, `every door takes the hero to the grid behind it: {doors} doors, {lost} lost`)
	check(faces == 0, `one who comes into a cavern looks into it, and so does the camera: {faces} do not`)
	check(sky == 0 and dark == 0, `a deck has the island's sky, a cavern its dark: {sky}, {dark} wrong`)

	-- 7. A house or rock where the hero stands -----------------------------------------------------------------------------------------

	do
		local _, at = Inside.Start(full)
		clock += 2
		body.CFrame = CFrame.new(origin + at + Vector3.new(0, 3.3, 0))
		frames(5)
		local cell = Inside.CellAt("Chest", at)
		local cells = full.Land.Chest.Cells
		full.Land.Chest.Cells = string.sub(cells, 1, cell - 1) .. "0" .. string.sub(cells, cell + 1)
		fire("TownState", full)
		frames(2)
		local now = Inside.CellAt("Chest", body.CFrame.Position - origin)
		check(
			now ~= nil and now ~= cell and Inside.Walkable(full, "Chest")[now] == true,
			"filled rock pushes nobody into the ground"
		)
		full.Land.Chest.Cells = cells
		fire("TownState", full)
	end

	-- 8. A floor over the cavern (STOREYS.md): no door, the grid follows the height, and planning opens on that floor -------

	do
		local landing = Grid.Cell("Chest2", 24, 17)
		local function stand(id)
			clock += 2
			body.CFrame = CFrame.new(origin + Inside.Place(id, landing) + Vector3.new(0, 3.3, 0))
			frames(3)
		end
		stand("Chest2")
		check(
			Hero.Grid() == "Chest2" and focus == "Chest2",
			`on the second floor the hero is in its grid: {Hero.Grid()}`
		)
		check(lighting.ClockTime == 0, "under the stone as below")
		frames(20)
		Hero.SetView("Above")
		frames(60)
		local place = origin + Inside.Place("Chest2", landing)
		local at = camera:WorldToScreenPoint(place)
		check(at.Z > 0 and camera.CFrame.Position.Y > place.Y, "the view from above stands over that floor")
		Hero.SetView("Foot")
		frames(5)
		City.GoOutside()
		frames(60)
		check(City.IsOpen() and City.Grid() == "Chest2", `"Plan city" opens on that floor: {City.Grid()}`)
		local scale = Body.Scale(stage)
		local base = CityMath.Base(stage, "Chest2", scale)
		local wrong, tried = 0, 0
		for cell = 1, Grid.Count("Chest2"), 37 do
			local seen = camera:WorldToScreenPoint(origin + Inside.Place("Chest2", cell))
			if seen.Z > 0 then
				local ray = camera:ScreenPointToRay(seen.X, seen.Y)
				local hit = CityMath.Hit(
					"Chest2",
					base:PointToObjectSpace(ray.Origin) / scale,
					base:VectorToObjectSpace(ray.Direction),
					false
				)
				tried += 1
				wrong += if hit and CityMath.CellAt("Chest2", hit) == cell then 0 else 1
			end
		end
		check(tried > 20 and wrong == 0, `a pointer means the cell of that floor it lies on: {wrong} of {tried} wrong`)
		clock += 5
		City.Toggle()
		frames(40)
		clock += 5
		check(not City.IsOpen() and Hero.Grid() == "Chest2", `and back on foot he is still up there: {Hero.Grid()}`)
		stand("Chest")
		check(Hero.Grid() == "Chest", `right under it he is in the cavern: {Hero.Grid()}`)
	end

	-- 9. Out again ---------------------------------------------------------------------------------------------------------------------------

	lighting.ClockTime = 15.5 -- the server's newest
	frames(1)
	City.Toggle()
	frames(30)
	comeOut()
	local clean, what = isIsland()
	SKY.ClockTime, SKY.Brightness = 15.5, 2.5
	clean, what = isIsland()
	check(clean, `the island's light is back as the server last wrote it: {what}`)
	check(workspaceStub:FindFirstChild("InsideVault") == nil, "the vault is gone")
	check(workspaceStub:FindFirstChild("InsideStage") == nil and Store.HostOf(1) == host, "and so is the stage")
	check(not City.IsOpen() or City.Grid() ~= "Chest", `planning does not stay in the cavern: {City.Grid()}`)
	frames(30)
	check(camera.CameraType == Enum.CameraType.Custom, "the camera is Roblox's, for the golem")
	check(warnings == 0, `{warnings} warnings`)
end
-- The controllers' own loops would keep a broken run alive
local ok, problem = xpcall(play, debug.traceback)
check(ok, `the whole play: {if ok then "through" else problem}`)

print(`inside_play: {passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
