-- Plays the kingdom's controls without Roblox: the real controllers, a golem of parts, a camera that projects, fingers, a
-- mouse and keys, and the real sim behind the remotes. From the town folder: lune run tests/ui_play.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local Stub = require("./ui_stub")
local Loader = Stub.Loader
local States = require("./ui_state")(Loader)
local Vector2, Vector3, CFrame = roblox.Vector2, roblox.Vector3, roblox.CFrame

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

-- The controllers ---------------------------------------------------------------------------------------------------------------------

local controllers = {}
-- StageController is the real one, on a renderer and people that only count
local drawn = {}
local function counter(names)
	local module = {}
	for _, name in names do
		module[name] = function()
			drawn[name] = (drawn[name] or 0) + 1
		end
	end
	return module
end
local renderer = counter({
	"Start",
	"SetState",
	"Patch",
	"Remove",
	"Crumble",
	"Ghost",
	"ClearGhost",
	"Pick",
	"SetFocus",
	"SetQuality",
})
-- What the picture was told last about the marks of each kingdom (the chalk on its rock), and every crumbling
local chalk, crumbled = {}, {}
local counted = table.clone(renderer)
function renderer.SetState(body, kingdom)
	counted.SetState()
	chalk[body] = kingdom.Marks or {}
end
function renderer.Patch(body, patch)
	counted.Patch()
	chalk[body] = patch.Marks or chalk[body]
end
function renderer.Remove(townId)
	counted.Remove()
	crumbled.Removed = townId
end
function renderer.Crumble(body, id, cells, fill, most)
	counted.Crumble()
	table.insert(crumbled, { Host = body, Grid = id, Cells = table.clone(cells), Fill = fill, Most = most })
end
Loader.Replace("src/client/City/CityRenderer.luau", renderer)
Loader.Replace(
	"src/client/City/CityPeople.luau",
	counter({ "Start", "SetState", "Remove", "Event", "SetFocus", "SetQuality", "Step" })
)
local sounds = {}
controllers.SoundController = {
	Play = function(name)
		sounds[name] = (sounds[name] or 0) + 1
	end,
}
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
	}
do
	controllers[name] = Loader.Require(`src/client/Controllers/{name}.luau`)
end
-- The Deep, expeditions and barracks have tests of their own; here only what the HUD and the city ask of them
local Fakes = { Deep = 0, Below = false, Trips = false, Barracks = false, Bags = 0 }
controllers.DeepController = {
	Changed = Stub.Signal(),
	Enter = function()
		Fakes.Deep += 1
	end,
	IsDeep = function()
		return Fakes.Below
	end,
	IsNear = function()
		return false
	end,
}
controllers.ExpeditionController = {
	Changed = Stub.Signal(),
	Waiting = function()
		return Fakes.Bags
	end,
	IsOpen = function()
		return Fakes.Trips
	end,
	Close = function()
		Fakes.Trips = false
	end,
	Open = function()
		Fakes.Trips = controllers.HudController.CloseSheets()
	end,
}
controllers.BoardingController = {
	IsOpen = function()
		return Fakes.Barracks
	end,
	Close = function()
		Fakes.Barracks = false
	end,
	OpenBarracks = function()
		Fakes.Barracks = true
	end,
}
local previews = 0
controllers.StageController.Preview = function() -- models need real instances
	previews += 1
end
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

local City, Hud, Camera = controllers.CityController, controllers.HudController, controllers.CameraController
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
	end
	services.RunService.RenderStepped:Fire(1 / 30)
	task.wait()
end
local input = services.UserInputService
-- Marks as the server sends them: the whole list of a grid
local MarkCode = Loader.Require("src/shared/MarkCode.luau")
local function sent(cells)
	return "=" .. MarkCode.Write(cells)
end
-- Some versions of Lune call it None
local known, unknown = pcall(function()
	return Enum.KeyCode.Unknown
end)
local NO_KEY = if known then unknown else Enum.KeyCode.None
local function event(kind, at, code)
	return {
		UserInputType = kind,
		KeyCode = code or NO_KEY,
		Position = Vector3.new(if at then at.X else 0, if at then at.Y else 0, 0),
		UserInputState = Enum.UserInputState.Begin,
	}
end
local function drag(points, kind)
	local finger = event(kind or Enum.UserInputType.Touch, points[1])
	input.InputBegan:Fire(finger, false)
	frames(1)
	for index = 2, #points do
		finger.Position = Vector3.new(points[index].X, points[index].Y, 0)
		input.InputChanged:Fire(finger, false)
		frames(1)
	end
	finger.UserInputState = Enum.UserInputState.End
	input.InputEnded:Fire(finger, false)
	frames(8)
end
local function key(name)
	local pressed = event(Enum.UserInputType.Keyboard, nil, Enum.KeyCode[name])
	input.InputBegan:Fire(pressed, sunk(pressed, Enum.KeyCode[name]))
	frames(1)
	pressed.UserInputState = Enum.UserInputState.End
	input.InputEnded:Fire(pressed, sunk(pressed, Enum.KeyCode[name]))
	frames(2)
end
local CityMath = Loader.Require("src/client/Ui/CityMath.luau")
-- Where a cell is on the screen, by the camera the controllers have set
local function pixel(id, cell)
	local base = CityMath.Base(host, id, 4)
	local place = Grid.Place(id, cell)
	if Grid.Of(id).Kind == "Cave" then
		place = Vector3.new(place.X, place.Y + GridConfig.Cell / 2, CityMath.Front(id))
	end
	local at = camera:WorldToScreenPoint(base * (place * 4))
	return Vector2.new(at.X, at.Y)
end
local screens = {}
local function find(name, path)
	local list = Stub.Rects(gui:FindFirstChild(name).Root, Stub.ScreenSize.X, Stub.ScreenSize.Y)
	for _, entry in list do
		if string.find(entry.Path, path) and entry.Object:IsA("TextButton") then
			return entry.Object
		end
	end
	return nil
end
local function press(name, path)
	local button = find(name, path)
	check(button ~= nil, `there is a key {path}`)
	if button then
		Stub.Tap(button)
		frames(2)
	end
end
screens.Find = find
-- The dots the building screen draws over the land, and how many of them lie on these cells
local function dotsOn(id, cells)
	local count, all = 0, 0
	for _, entry in Stub.Rects(gui:FindFirstChild("KingdomBuild").Root, Stub.ScreenSize.X, Stub.ScreenSize.Y) do
		if string.find(entry.Path, "/Marks/Dot$") then
			all += 1
			local middle = Vector2.new(entry.X + entry.W / 2, entry.Y + entry.H / 2)
			for _, cell in cells do
				if (pixel(id, cell) - middle).Magnitude < 4 then
					count += 1
					break
				end
			end
		end
	end
	return count, all
end
-- The marks of a grid as the picture has them
local function chalked(id)
	local marks = chalk[host] or {}
	return table.concat(marks[id] or {}, " ")
end
local function stored(id)
	local kingdom = controllers.TownStore.Mine()
	return table.concat((kingdom.Marks and kingdom.Marks[id]) or {}, " ")
end

-- What the server would do with the last Paint or Build
local state = States.New()
state.Goods.Wood = 200
state.Goods.Mushrooms = 100
local function whole()
	fire("TownState", KingdomSim.Clone and KingdomSim.Clone(state) or table.clone(state))
	frames(2)
end

-- Playing --------------------------------------------------------------------------------------------------------------------------------------

-- Roblox's own camera behind the golem, as it obeys the limits; `wall` is how near something pushes it
local function playWalking()
	local at, focus = camera.CFrame, camera.Focus
	local wish, wall = 0, math.huge
	local function walk(count)
		local jolt, last = 0, nil
		for _ = 1, count do
			wish = math.clamp(wish, player.CameraMinZoomDistance, player.CameraMaxZoomDistance)
			local eye = root.CFrame.Position + Vector3.new(0, 2, 0) + humanoid.CameraOffset
			local far = math.min(wish, wall)
			jolt = math.max(jolt, if last then math.abs(far / last - 1) else 0)
			last = far
			camera.Focus = CFrame.new(eye)
			camera.CFrame = real.lookAt(eye + Vector3.new(0, 0, far), eye)
			frames(1)
		end
		return jolt
	end
	local function grow(to)
		local jolt, step = 0, (to - host:GetAttribute("BodyScale")) / 14
		for _ = 1, 14 do
			host:SetAttribute("BodyScale", host:GetAttribute("BodyScale") + step)
			jolt = math.max(jolt, walk(4))
		end
		host:SetAttribute("BodyScale", to)
		return math.max(jolt, walk(60))
	end
	local function near(got, wanted, what)
		check(math.abs(got - wanted) < 0.02 * wanted, `{what}: {got} instead of {wanted}`)
	end
	player.CameraMaxZoomDistance, wish = 128, 44
	walk(30)
	near(wish, 44, "the player's zoom is left alone")
	near(humanoid.CameraOffset.Y + 2, 6, "at the height of the chest")
	player.CameraMaxZoomDistance, wish = 128, 60
	walk(30)
	local jolt = grow(5.5)
	near(wish, 60 / 4 * 5.5, "growing keeps the player's zoom")
	check(jolt < 0.06, `growing does not jolt the camera: {jolt} in one frame`)
	near(humanoid.CameraOffset.Y + 2, 5.5 * 1.5, "the view rises with the body")
	wall = 20
	walk(15)
	grow(7.5)
	wall = math.huge
	walk(30)
	near(wish, 60 / 4 * 7.5, "a wall behind the golem while it grows changes nothing")
	wish = 45
	walk(120)
	grow(10.5)
	near(wish, 45 / 7.5 * 10.5, "nearer by the player's own wish stays nearer")
	Camera.SetFight(15)
	walk(10)
	near(wish, 15 * 10.5, "further away in a fight")
	Camera.SetFight(nil)
	walk(10)
	near(wish, 45 / 7.5 * 10.5, "and back afterwards")
	host:SetAttribute("BodyScale", 4)
	walk(2)
	near(wish, 45 / 7.5 * 4, "another size for another place comes at once")
	check(player.CameraMinZoomDistance <= player.CameraMaxZoomDistance, "limits in order")
	camera.CFrame, camera.Focus = at, focus
	frames(1)
end

-- Keys and sheets of the Deep, the hall and the barracks
local function playPlaces()
	local newborn = States.New()
	fire("TownState", newborn)
	frames(2)
	for _, name in { "Deep", "Expeditions", "Boarding" } do
		check(find("TownHud", `/{name}`) == nil, `a newborn kingdom has no key {name}`)
	end
	local grown = States.Village()
	local hall = States.Building(grown, "WayfarersHall", "LeftShoulder", 15, 8, { Progress = 0.5 })
	local barracks = States.Building(grown, "Barracks", "LeftShoulder", 15, 13)
	fire("TownState", grown)
	frames(2)
	check(find("TownHud", "/Expeditions") == nil, "a hall that is still being built sends nobody")
	hall.Progress = 1
	fire("TownState", grown)
	frames(2)

	press("TownHud", "/Deep")
	same(Fakes.Deep, 1, "the key leads to the Deep")
	press("TownHud", "/Expeditions")
	check(Fakes.Trips and Hud.IsSheetOpen(), "the key opens the trips")
	Hud.OpenPlace("Soldiers")
	check(Fakes.Barracks and not Fakes.Trips, "the soldiers close the trips")
	Hud.OpenSheet("Goods")
	check(not Fakes.Barracks and Hud.IsSheetOpen(), "the kingdom closes the soldiers")
	Hud.OpenPlace("Expeditions")
	check(Fakes.Trips, "the trips close the kingdom")
	check(Hud.CloseSheets() and not Hud.IsSheetOpen(), "all closed")

	-- Tapped in the city
	clock += 1
	City.GoInside()
	press("KingdomBuild", "^/Figure")
	press("KingdomBuild", "^/Panel/Map/LeftShoulder$")
	frames(45)
	for _, entry in { { hall, "Trips" }, { barracks, "Barracks" } } do
		City.ShowBuilding(entry[1].Id)
		frames(45)
		key("Backspace")
		Hud.CloseSheets()
		local at = pixel("LeftShoulder", entry[1].Plot)
		drag({ at, at })
		check(Fakes[entry[2]], `a tapped {entry[1].Kind} opens its sheet`)
	end
	check(not Fakes.Trips, "only one of them")
	Hud.CloseSheets()
	clock += 1
	if City.IsOpen() then
		City.Toggle()
	end

	-- Below, the island's sheets are gone
	Hud.OpenPlace("Expeditions")
	Fakes.Below = true
	controllers.DeepController.Changed:Fire(true)
	frames(2)
	check(not Fakes.Trips, "going down closes the trips")
	Hud.OpenPlace("Expeditions")
	check(not Fakes.Trips, "and they stay closed there")
	Fakes.Below = false
	controllers.DeepController.Changed:Fire(false)
	clock += 1
	frames(40)
end

local function play()
	check(not gui:FindFirstChild("TownHud").Root.Visible, "nothing is shown before there is a kingdom")
	same(calls[1] and calls[1].Name, "Ready", "the client says it is ready")
	City.GoInside()
	check(not City.IsOpen(), "and nothing can be opened")
	whole()
	check(gui:FindFirstChild("TownHud").Root.Visible, "the HUD is there")
	task.wait(2.2)
	check(City.IsOpen() and City.Grid() == "Chest", "a newborn golem's camera goes inside by itself")
	same(City.Tool(), "Dig", "ready to dig")
	frames(40)
	clock += 1
	City.Toggle()
	frames(40)
	check(find("TownHud", "^/Inside$") ~= nil, "Inside is there from the first minute")
	check(find("TownHud", "Battle") == nil, "the battle is not")

	playPlaces()
	whole()
	local pressed = 0
	for index, name in { "Deep", "Expeditions", "Boarding" } do
		local slot = Hud:AddButton(name, name, name, index * 20, function()
			pressed += 1
		end)
		slot.SetVisible(true)
		slot.SetText("Go!")
		slot.SetDot(true)
		slot.Pulse()
		press("TownHud", `/{name}`)
	end
	same(pressed, 3, "three keys for the others")

	-- "Show me" for the very first wish: into the chest, digging
	frames(3)
	check(find("TownMarker", "^/Chest$") ~= nil, "the key on the chest is there")
	check(find("TownHud", "^/Outside$") ~= nil, "and the one that leads outside")
	press("TownHud", "^/Outside$")
	same(City.Grid(), "LeftShoulder", "outside is open from the first minute")
	frames(5)
	check(find("KingdomBuild", "^/Panel/Cards/List/House$") ~= nil, "a house can be chosen there")
	City.GoInside()
	same(City.Grid(), "Chest", "and inside from there")
	-- The I key: inside it closes the view, as B does on a deck; from anywhere else it leads inside
	clock += 1
	key("I")
	check(not City.IsOpen(), "I closes the view inside the golem")
	frames(40)
	check(find("TownHud", "^/Inside$") ~= nil, "the Inside key on the screen is as it was")
	press("TownHud", "^/Inside$")
	check(City.IsOpen() and City.Grid() == "Chest", "and still leads inside")
	clock += 1
	key("I")
	check(not City.IsOpen(), "I closes it again")
	frames(40)
	clock += 1
	key("I")
	check(City.IsOpen() and City.Grid() == "Chest", "I opens it inside again")
	frames(40)
	City.GoOutside()
	same(City.Grid(), "LeftShoulder", "outside")
	clock += 1
	key("I")
	check(City.IsOpen() and City.Grid() == "Chest", "I from a deck leads inside and leaves the view open")
	clock += 1
	City.Toggle()
	frames(40)
	press("TownHud", "^/Request")
	check(City.IsOpen(), "Show me opens the golem")
	same(City.Grid(), "Chest", "at the chest")
	same(City.Tool(), "Dig", "with the pick in hand")
	same(last("Sit") and last("Sit")[1], true, "the golem sits down")
	same(walks, false, "chat makes room")
	frames(60)
	local width = (pixel("Chest", 2) - pixel("Chest", 1)).Magnitude
	print(`  a cell of the chest on a phone: {math.floor(width * 10) / 10} px`)
	local function inView(id, cell)
		local at, room = pixel(id, cell), City.Layout().Free
		return at.X > room.X and at.X < room.X + room.W and at.Y > room.Y and at.Y < room.Y + room.H
	end
	local function edgeInView()
		local list = {}
		for _, cell in CityMath.Edge(controllers.TownStore.Mine(), "Chest") do
			if inView("Chest", cell) then
				table.insert(list, cell)
			end
		end
		return list
	end
	check(width >= 24, `cells are big enough for a thumb: {width}`)
	-- A stroke over the edge of the rock: people dig it, so it is only marked
	local edge = edgeInView()
	check(#edge >= 3, `rock to dig is in view: {#edge}`)
	local target = edge[1]
	drag({ pixel("Chest", target), pixel("Chest", target) + Vector2.new(1, 0) })
	local paint = last("Paint")
	check(paint ~= nil, "a tap digs")
	if paint then
		same(paint[1], "Chest", "in the chest")
		same(paint[3], "Dig", "with the pick")
		check(table.find(paint[2], target) ~= nil, "the cell under the finger")
		local list = controllers.TownStore.Mine().Marks
		check(list and table.find(list.Chest, target) ~= nil, "seen at once")
		-- Drawn once: as chalk on the rock, by the picture; the screen has dots only for where digging can begin
		same(chalked("Chest"), table.concat(paint[2], " "), "the picture has the marks before the server answers")
		frames(2)
		local onMarks, dotsShown = dotsOn("Chest", paint[2])
		same(onMarks, 0, "the screen draws no dots on what is marked")
		local rim = edgeInView()
		check(
			#rim > 0 and dotsOn("Chest", rim) == #rim,
			`but on the rock beside the cave: {dotsOn("Chest", rim)} of {#rim}`
		)
		check(dotsShown <= #rim, `and nothing else: {dotsShown}`)
		-- The server agrees, and a little later the people have dug one of them
		local waits = table.clone(paint[2])
		fire("TownChange", 1, { Marks = { Chest = sent(waits) }, DigRate = 2 })
		frames(2)
		same(#controllers.TownStore.Mine().Marks.Chest, #paint[2], "and it stays")
		same(chalked("Chest"), stored("Chest"), "in the picture too")
		same(dotsOn("Chest", paint[2]), 0, "still without dots")
		same(#crumbled, 0, "nothing has crumbled yet")
		check(find("KingdomBuild", "^/Panel/Paint/Stop$") ~= nil, "it can be stopped")
		waits = table.clone(waits)
		table.remove(waits, table.find(waits, target))
		state.Land.Chest = table.clone(state.Land.Chest)
		state.Land.Chest.Cells = Grid.Set(state.Land.Chest.Cells, target, "1")
		fire("TownChange", 1, { Land = { Chest = table.clone(state.Land.Chest) }, Marks = { Chest = sent(waits) } })
		fire("TownEvents", 1, { { Kind = "Painted", Id = "Dig", Grid = "Chest", Cells = { target } } })
		frames(2)
		same(#controllers.TownStore.Mine().Marks.Chest, #paint[2] - 1, "one less to dig")
		same(chalked("Chest"), stored("Chest"), "and one less chalked")
		same(#crumbled, 1, "the rock crumbles where they dug")
		local fell = crumbled[1]
		check(fell and fell.Host == host and fell.Grid == "Chest", "on this golem, in the chest")
		check(fell and #fell.Cells == 1 and fell.Cells[1] == target, "at the cell that is open now")
		check(fell and not fell.Fill, "outwards")
		press("KingdomBuild", "^/Panel/Paint/Stop$")
		same(controllers.TownStore.Mine().Marks, nil, "stopped")
		same(chalked("Chest"), "", "the chalk goes with the marks")
		press("KingdomBuild", "^/Undo$")
		check(controllers.TownStore.Mine().Marks ~= nil, "undo takes the stop back")
		check(chalked("Chest") ~= "" and chalked("Chest") == stored("Chest"), "and the chalk comes back")
		press("KingdomBuild", "^/Redo$")
		same(controllers.TownStore.Mine().Marks, nil, "and redo stops again")
		same(chalked("Chest"), "", "without chalk")
		fire("TownChange", 1, { Marks = { Chest = sent({}) } })
		frames(20)
	end
	-- One that is refused
	edge = edgeInView()
	drag({ pixel("Chest", edge[#edge]), pixel("Chest", edge[#edge]) + Vector2.new(1, 0) })
	check(controllers.TownStore.Mine().Marks ~= nil, "a second stroke")
	check(chalked("Chest") ~= "" and chalked("Chest") == stored("Chest"), "is chalked at once")
	fire("Notify", "No.", "Bad")
	frames(2)
	same(controllers.TownStore.Mine().Marks, nil, "goes back when the server says no")
	same(chalked("Chest"), "", "and so does its chalk")
	-- The people are done before the land arrives: the word of it comes first, the open cells after. A cell that is dug
	-- is no longer marked, and nobody says so.
	do
		edge = edgeInView()
		local first, second = edge[1], edge[#edge]
		drag({ pixel("Chest", first), pixel("Chest", first) + Vector2.new(1, 0) })
		drag({ pixel("Chest", second), pixel("Chest", second) + Vector2.new(1, 0) })
		local waits = table.clone(controllers.TownStore.Mine().Marks.Chest)
		check(table.find(waits, first) ~= nil and table.find(waits, second) ~= nil, "two strokes wait")
		fire("TownChange", 1, { Marks = { Chest = sent(waits) } })
		frames(2)
		same(chalked("Chest"), table.concat(waits, " "), "both are chalked")
		local before = #crumbled
		fire("TownEvents", 1, { { Kind = "Painted", Id = "Dig", Grid = "Chest", Cells = { first } } })
		frames(1)
		same(#crumbled, before + 1, "it crumbles when the word comes, before the land")
		same(crumbled[#crumbled].Cells[1], first, "at the cell they dug")
		local rock = state.Land.Chest
		state.Land.Chest = table.clone(state.Land.Chest)
		state.Land.Chest.Cells = Grid.Set(state.Land.Chest.Cells, first, "1")
		fire("TownChange", 1, { Land = { Chest = table.clone(state.Land.Chest) } })
		frames(2)
		same(#crumbled, before + 1, "and only once")
		table.remove(waits, table.find(waits, first))
		same(stored("Chest"), table.concat(waits, " "), "the open cell is no longer marked")
		same(chalked("Chest"), stored("Chest"), "nor chalked, though the server sent no marks")
		-- What this player fills crumbled under the finger; the server's word of it does not do it again
		fire("TownEvents", 1, { { Kind = "Painted", Id = "Fill", Grid = "Chest", Cells = { first } } })
		fire("TownEvents", 1, { { Kind = "Painted", Id = "Floor", Grid = "Chest", Cells = { first } } })
		fire("TownEvents", 1, { { Kind = "Painted", Id = "Dig", Grid = "Chest", Cells = {} } })
		fire("TownEvents", 1, { { Kind = "Secret", Grid = "Chest", Amount = first, Id = "Crystal" } })
		frames(1)
		same(#crumbled, before + 1, "only digging crumbles in one's own kingdom")
		-- Other kingdoms: one that is drawn, one whose golem is not here
		local other = Stub.New("Model")
		other.Name = "Other"
		other:SetAttribute("TownId", 2)
		local alone = services.CollectionService.GetTagged
		services.CollectionService.GetTagged = function()
			return { host, other }
		end
		local theirs, unseen = States.New(), States.New()
		theirs.TownId, unseen.TownId = 2, 3
		fire("TownState", theirs)
		fire("TownState", unseen)
		frames(2)
		fire("TownEvents", 2, { { Kind = "Painted", Id = "Dig", Grid = "Chest", Cells = { 5, 6 } } })
		fire("TownEvents", 2, { { Kind = "Painted", Id = "Fill", Grid = "Chest", Cells = { 7 } } })
		frames(1)
		same(#crumbled, before + 3, "a neighbour's rock crumbles too, dug and filled")
		local dug, filled = crumbled[before + 2], crumbled[before + 3]
		check(dug and dug.Host == other and #dug.Cells == 2 and not dug.Fill, "dug on the neighbour's golem")
		check(filled and filled.Host == other and filled.Cells[1] == 7 and filled.Fill == true, "and filled there")
		fire("TownEvents", 3, { { Kind = "Painted", Id = "Dig", Grid = "Chest", Cells = { 5 } } })
		fire("TownEvents", 4, { { Kind = "Painted", Id = "Dig", Grid = "Chest", Cells = { 5 } } })
		frames(1)
		same(#crumbled, before + 3, "a kingdom that is not drawn shows nothing")
		-- The neighbour's golem is gone, and nobody has said so yet
		services.CollectionService.GetTagged = alone
		fire("TownEvents", 2, { { Kind = "Painted", Id = "Dig", Grid = "Chest", Cells = { 5 } } })
		frames(1)
		same(#crumbled, before + 3, "nor one whose golem has left")
		fire("TownRemoved", 2)
		fire("TownRemoved", 3)
		frames(2)
		fire("TownEvents", 2, { { Kind = "Painted", Id = "Dig", Grid = "Chest", Cells = { 5 } } })
		frames(1)
		same(#crumbled, before + 3, "nor one that is gone")
		-- The rest is taken back, and the rock is as it was
		state.Land.Chest = rock
		fire("TownChange", 1, { Land = { Chest = table.clone(rock) }, Marks = { Chest = sent({}) } })
		frames(20)
		same(controllers.TownStore.Mine().Marks, nil, "nothing waits any more")
		same(chalked("Chest"), "", "and no chalk is left")
	end
	-- A rectangle, with a brush for that; and to the edge of the picture, where the view moves along
	press("KingdomBuild", "^/Panel/Paint/BrushBox$")
	local room = City.Layout().Free
	local middle = Vector2.new(room.X + room.W / 2, room.Y + room.H / 2)
	local from = pixel("Chest", 1)
	edge = edgeInView()
	local corner = pixel("Chest", edge[1])
	drag({ corner, corner + Vector2.new(20, 20), corner + Vector2.new(60, 60) })
	local boxed = controllers.TownStore.Mine().Marks
	local count = if boxed then #boxed.Chest else 0
	check(count >= 4, `a rectangle is marked: {count}`)
	same(chalked("Chest"), stored("Chest"), "and chalked")
	same(dotsOn("Chest", boxed and boxed.Chest or {}), 0, "without dots")
	press("KingdomBuild", "^/Undo$")
	same(controllers.TownStore.Mine().Marks, nil, "and unmarked in one go")
	same(chalked("Chest"), "", "the chalk with it")
	local finger = event(Enum.UserInputType.Touch, middle)
	from = pixel("Chest", 1)
	input.InputBegan:Fire(finger, false)
	frames(2)
	finger.Position = Vector3.new(room.X + room.W - 4, middle.Y, 0)
	input.InputChanged:Fire(finger, false)
	frames(30)
	check(pixel("Chest", 1).X < from.X - 60, "at the right edge the view goes right")
	input.InputEnded:Fire(finger, false)
	frames(3)
	press("KingdomBuild", "^/Undo$")
	press("KingdomBuild", "^/Panel/Paint/Brush1$")
	-- All of it, and back
	press("KingdomBuild", "^/Whole$")
	frames(60)
	local corners = 0
	for _, cell in { 1, 40, 1561, 1600 } do
		corners += if inView("Chest", cell) then 1 else 0
	end
	same(corners, 4, "all of the chest can be seen")
	press("KingdomBuild", "^/Whole$")
	frames(60)
	check((pixel("Chest", 2) - pixel("Chest", 1)).Magnitude >= 24, "and it comes near again")
	Camera.Zoom(1e6)
	frames(90)
	check(inView("Chest", 1) and inView("Chest", 1600), "zooming out by hand leads to all of it as well")
	press("KingdomBuild", "^/Whole$")
	frames(60)

	-- Every screen of a bigger kingdom, by keys and by tapping
	local kingdom = States.Kingdom()
	fire("TownState", kingdom)
	frames(3)
	for _, id in Grid.Ids do
		press("KingdomBuild", "^/Figure")
		press("KingdomBuild", `^/Panel/Map/{id}$`)
		same(City.Grid(), id, "the little golem leads there")
		frames(45)
		-- Cells on the far side of a hill look narrow from the first view; turning it brings them round
		local wrong, seen, least, leastOnHill = 0, 0, math.huge, math.huge
		for cell = 1, Grid.Count(id) do
			if inView(id, cell) then
				seen += 1
				local at = pixel(id, cell)
				local ray = camera:ScreenPointToRay(at.X, at.Y)
				local base = CityMath.Base(host, id, 4)
				local from = base:PointToObjectSpace(ray.Origin) / 4
				local hit = CityMath.Hit(id, from, base:VectorToObjectSpace(ray.Direction), false)
				if hit == nil or CityMath.CellAt(id, hit) ~= cell then
					wrong += 1
				end
				local column = Grid.At(id, cell)
				if column > 1 then
					local wide = (at - pixel(id, cell - 1)).Magnitude
					if Grid.OnHill(id, cell) or Grid.OnHill(id, cell - 1) then
						leastOnHill = math.min(leastOnHill, wide)
					else
						least = math.min(least, wide)
					end
				end
			end
		end
		print(`  {id}: {seen} of {Grid.Count(id)} cells in view on a phone, {math.floor(least)} px wide at least`)
		same(wrong, 0, `cells of {id} a finger would miss`)
		-- Every corner can be brought into view
		local info = Grid.Of(id)
		local corners = { { 1, 1 }, { info.Columns, 1 }, { 1, info.Rows }, { info.Columns, info.Rows } }
		for _, corner in corners do
			local cell = Grid.Cell(id, corner[1], corner[2])
			for _ = 1, 12 do
				local room = City.Layout().Free
				local way = Vector2.new(room.X + room.W / 2, room.Y + room.H / 2) - pixel(id, cell)
				Camera.Pan(way)
				frames(12)
			end
			check(
				inView(id, cell),
				`{id}: the corner {corner[1]}, {corner[2]} can be brought into view: {pixel(id, cell)}`
			)
		end
		check(seen >= 45, `enough of {id} is in view: {seen}`)
		check(least >= 24, `cells of {id} are big enough: {least}`)
		check(leastOnHill >= 12, `cells on the hills of {id} are big enough to tap: {leastOnHill}`)
	end
	local start = City.Grid()
	key("E")
	check(City.Grid() ~= start, "E goes on")
	key("Q")
	same(City.Grid(), start, "Q goes back")

	-- Building: choose, turn, tap where, tap again
	press("KingdomBuild", "^/Figure")
	press("KingdomBuild", "^/Panel/Map/LeftShoulder$")
	frames(45)
	City.ShowBuilding(kingdom.Buildings[1].Id)
	frames(3)
	check(find("KingdomBuild", "^/Panel/Building/") ~= nil, "a building has its card")
	key("U")
	check(last("Rise") == nil or type(last("Rise")[1]) == "number", "raising sends the id")
	key("X")
	key("X")
	check(last("Remove") ~= nil, "removing asks twice and then does it")
	key("Backspace")
	kingdom.Request = { Id = 77, Kind = "FirstHouse", Progress = 0 }
	fire("TownState", kingdom)
	frames(2)
	City.ShowRequest()
	frames(45)
	check((drawn.Ghost or 0) > 0, "the thing in hand is seen on the land")
	key("R")
	key("Return")
	check(last("Build") ~= nil, "Return builds")
	if last("Build") then
		local built = last("Build")
		same(type(built[3]), "number", "with a plot")
		local fits = Grid.Fits(kingdom, built[2], built[1], built[3], built[4])
		check(fits, "that fits")
		-- The next house waits on a free spot, not in red on the one just built
		frames(3)
		key("Return")
		check(last("Build")[3] ~= built[3], "the next one goes beside it")
	end
	key("Backspace")
	City.GoOutside()
	clock += 1
	key("B")
	check(not City.IsOpen(), "B closes")
	same(walks, true, "the chat is back")
	same(last("Sit")[1], false, "the golem stands up")

	-- The sheets
	frames(40)
	for _, page in { "Goods", "People", "Castle" } do
		Hud.OpenSheet(page)
		frames(1)
		check(Hud.IsSheetOpen(), `{page} opens`)
	end
	key("G")
	check(not Hud.IsSheetOpen(), "G closes")
	key("M")
	check(Hud.IsSheetOpen(), "M opens the book")
	key("M")
	key("O")
	key("O")
	check(not Hud.IsSheetOpen(), "all closed")
	-- Every event there is
	for _, kind in
		{
			"Built",
			"Broken",
			"Left",
			"Secret",
			"RequestDone",
			"TierUp",
			"DistrictUnlocked",
			"Rose",
			"RankUp",
			"WantsRise",
			"CastleUp",
			"ExpeditionBack",
			"FloodEnd",
			"Legend",
			"Away",
		}
	do
		fire("TownEvents", 1, {
			{ Kind = kind, Id = "Crafters", Grid = "Chest", Amount = 2, BuildingId = kingdom.Buildings[1].Id },
		})
		frames(1)
	end
	fire("Notify", "Hello", "Info")

	-- A computer
	Stub.ScreenSize = Vector2.new(1400, 780)
	camera.ViewportSize = Stub.ScreenSize
	input.PreferredInput = Enum.PreferredInput.KeyboardAndMouse
	preferred:Fire()
	frames(5)
	clock += 1
	key("I")
	frames(60)
	check(City.IsOpen(), "I goes inside")
	frames(30)
	local cellNow = (pixel("Chest", 802) - pixel("Chest", 801)).Magnitude
	check(cellNow > 28, `the chest is seen from near on a big screen too: {cellNow}`)
	same(City.Grid(), "Chest", "to the chest")
	local mouse = event(Enum.UserInputType.MouseMovement, pixel("Chest", 40))
	input.InputChanged:Fire(mouse, false)
	frames(3)
	key("One")
	key("Z")
	for _, name in { "Right", "Down", "Left", "Up", "Space", "Tab", "Y", "F", "F", "Six" } do
		key(name)
	end
	same(cameraZooms, 0, "Roblox's camera never gets to see I or O")
	frames(40)
	local seenAt = pixel("Chest", 800)
	local held = event(Enum.UserInputType.Keyboard, nil, Enum.KeyCode.A)
	sunk(held, Enum.KeyCode.A)
	frames(20)
	held.UserInputState = Enum.UserInputState.End
	sunk(held, Enum.KeyCode.A)
	frames(20)
	check(pixel("Chest", 800).X > seenAt.X + 50, "A moves the view to the left")
	seenAt = pixel("Chest", 800)
	held = event(Enum.UserInputType.Keyboard, nil, Enum.KeyCode.D)
	sunk(held, Enum.KeyCode.D)
	frames(10)
	held.UserInputState = Enum.UserInputState.End
	sunk(held, Enum.KeyCode.D)
	frames(20)
	check(pixel("Chest", 800).X < seenAt.X - 25, "D moves it back to the right")
	seenAt = pixel("Chest", 800)
	local right = event(Enum.UserInputType.MouseButton2, Vector2.new(400, 400))
	check(actions.KingdomPan ~= nil, "the right button is taken")
	actions.KingdomPan.Run("KingdomPan", Enum.UserInputState.Begin, right)
	input.InputChanged:Fire(event(Enum.UserInputType.MouseMovement, Vector2.new(320, 400)), false)
	actions.KingdomPan.Run("KingdomPan", Enum.UserInputState.End, right)
	frames(30)
	check(pixel("Chest", 800).X < seenAt.X - 40, "and drags the land along")
	-- A house in a big room, up where nothing is under it: the floor and the house in one press
	do
		local dug = States.New()
		dug.Goods.Wood = 200
		local cells = dug.Land.Chest.Cells
		for row = 10, 24 do
			for column = 10, 30 do
				cells = Grid.Set(cells, Grid.Cell("Chest", column, row), "1")
			end
		end
		dug.Land.Chest = table.clone(dug.Land.Chest)
		dug.Land.Chest.Cells = cells
		fire("TownState", dug)
		key("Backspace")
		City.GoInside()
		frames(60)
		press("KingdomBuild", "^/Panel/Cards/List/House$")
		local spot = Grid.Cell("Chest", 20, 17)
		input.InputChanged:Fire(event(Enum.UserInputType.MouseMovement, pixel("Chest", spot)), false)
		frames(3)
		local before = #calls
		key("Return")
		local sent = {}
		for index = before + 1, #calls do
			table.insert(sent, calls[index].Name .. " " .. tostring(calls[index][3]))
		end
		print("  one tap sends: " .. table.concat(sent, ", "))
		same(sent[1], "Paint Floor", "the floor comes first")
		check(#sent == 2 and string.find(sent[2], "^Build") ~= nil, "and then the house")
		check(string.find(controllers.TownStore.Mine().Land.Chest.Cells, "2") ~= nil, "the floor is seen at once")
		-- And where there is only rock: it is dug first
		local rocky = States.New()
		rocky.Goods.Wood = 200
		fire("TownState", rocky)
		frames(3)
		City.GoInside()
		key("One")
		press("KingdomBuild", "^/Panel/Cards/List/House$")
		input.InputChanged:Fire(
			event(Enum.UserInputType.MouseMovement, pixel("Chest", Grid.Cell("Chest", 20, 24))),
			false
		)
		frames(3)
		key("Return")
		same(calls[#calls].Name, "Paint", "rock is dug first")
		same(calls[#calls][3], "Dig", "with the pick")
	end
	City.Toggle()
	frames(60)
	check(not City.IsOpen(), "building ends")
	playWalking()
	-- The body falls apart and comes back
	player.CharacterRemoving:Fire(host)
	frames(2)
	check(not City.IsOpen(), "closed when the body is gone")
	fire("TownRemoved", 1)
	frames(5)
	City.GoInside()
	check(not City.IsOpen(), "no kingdom, nothing to open")

	same(warnings, 0, "warnings")
	check(previews > 0, "cards show pictures")
	for _, name in { "Start", "SetState", "Patch", "Crumble", "SetFocus", "SetQuality", "Step", "Event", "Remove" } do
		check((drawn[name] or 0) > 0, `{name} reaches the picture`)
	end
end
local ok, problem = xpcall(play, function(text)
	return `{text}\n{debug.traceback()}`
end)
check(ok, problem) -- waiting threads would keep Lune running
print(`Play: {passed} checks passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
