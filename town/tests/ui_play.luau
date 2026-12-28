-- Plays the kingdom's controls without Roblox: the real controllers, a golem of parts, a camera that projects, fingers, a
-- mouse and keys, and the real sim behind the remotes. From the town folder: lune run tests/ui_play.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local Pictures = require("./pictures")
local Stub = require("./ui_stub")
local Loader = Stub.Loader
local States = require("./ui_state")(Loader)
-- The real rules, in a table of their own, so that the calls of the screens can be counted
local Rules = { Sim = table.clone(Loader.Require("src/shared/Sim/KingdomSim.luau")) }
Loader.Replace("src/shared/Sim/KingdomSim.luau", Rules.Sim)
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
local Words = Loader.Require("src/client/Ui/CityWords.luau")
local Requests = Loader.Require("src/shared/Config/KingdomRequestConfig.luau")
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
controllers.LoadingController = { Open = false } -- the cover has gone
controllers.DeepController = {
	Changed = Stub.Signal(),
	NearChanged = Stub.Signal(),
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
local CityUiConfig = Loader.Require("src/shared/Config/CityUiConfig.luau")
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
-- And the upper part of a building's body, which no other one hides as easily as its ground
local function roof(id, building)
	local place = Grid.Place(id, building.Plot)
	local tall = Loader.Require("src/shared/Config/CityConfig.luau")[building.Kind].Fit.H * GridConfig.Cell
	local at = camera:WorldToScreenPoint(CityMath.Base(host, id, 4) * ((place + Vector3.new(0, tall * 0.7, 0)) * 4))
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
-- On open land the tiles lie closed until Build is pressed
local function openTiles()
	if
		City.Layout().City
		and find("KingdomBuild", "^/Panel/Cards/") == nil
		and find("KingdomBuild", "^/Tools/Place$") ~= nil
	then
		Stub.Tap(find("KingdomBuild", "^/Tools/Place$"))
		frames(2)
	end
end
local function press(name, path)
	if string.find(path, "^^/Panel/Cards/") and find(name, path) == nil then
		openTiles()
	end
	local button = find(name, path)
	check(button ~= nil, `there is a key {path}`)
	if button then
		Stub.Tap(button)
		frames(2)
	end
end
screens.Find = find
-- What is written anywhere on a screen
local function textOn(name, pattern)
	for _, entry in Stub.Rects(gui:FindFirstChild(name).Root, Stub.ScreenSize.X, Stub.ScreenSize.Y) do
		local object = entry.Object
		if (object:IsA("TextLabel") or object:IsA("TextButton")) and string.find(object.Text, pattern) then
			return object.Text
		end
	end
	return nil
end
-- The signs on marked rock that nobody can get to, and how many of them lie on these cells
local function stuckOn(id, cells)
	local count, all = 0, 0
	for _, entry in Stub.Rects(gui:FindFirstChild("KingdomBuild").Root, Stub.ScreenSize.X, Stub.ScreenSize.Y) do
		if string.find(entry.Path, "/Marks/Stuck$") then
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

-- A house on the right shoulder whose road reaches the way into the chest: what is missing is rock in the chest, and
-- the warning, the sign on the house and its card all lead there and say so.
local function playGap()
	local deck = "RightShoulder"
	local server = States.New()
	server.Open[deck] = true
	local way = nil
	for cell = 1, Grid.Count(deck) do
		local to = Grid.WayTo(deck, cell)
		if to and to.Grid == "Chest" then
			way = cell
		end
	end
	local wayColumn, wayRow = Grid.At(deck, way)
	local plot = Grid.Cell(deck, wayColumn + 9, wayRow - 3)
	local house = nil
	for turn = 0, 3 do
		local door = Grid.Front(deck, "House", plot, turn)[2]
		local column, row = Grid.At(deck, door)
		if house == nil and row > wayRow - 3 then
			house = States.Building(server, "House", deck, wayColumn + 9, wayRow - 3, { Turn = turn, Lacks = "Road" })
			local cells = server.Land[deck].Cells
			for at = row, wayRow do
				cells = Grid.Set(cells, Grid.Cell(deck, column, at), "r")
			end
			for at = column - 1, wayColumn + 1, -1 do
				cells = Grid.Set(cells, Grid.Cell(deck, at, wayRow), "r")
			end
			server.Land[deck] = { Cells = cells, Found = cells }
		end
	end
	check(house ~= nil and Grid.Reach(server)[house.Id] == nil, "a house whose road ends at the way into the chest")
	clock += 60
	fire("TownState", server)
	frames(5)
	key("Backspace")
	key("Backspace")
	if City.IsOpen() then
		City.Toggle()
	end
	frames(60)
	check(not City.IsOpen(), "the view is closed")
	local said = textOn("TownHud", "cut off")
	-- The screen also looks for warnings every two real seconds, whatever this clock says. When that falls into the minute
	-- that was skipped above, the warning counts as read and rests, or as new and not lasting yet. In the game the next look
	-- comes two seconds later; here it is asked for, until the longest rest is over. A ribbon that celebrates something
	-- hides the warning for its time, and looks only every tenth of a real second whether that time is over.
	for _ = 1, 40 do
		if said then
			break
		end
		clock += 5
		task.wait(0.12)
		fire("TownState", server)
		frames(5)
		said = textOn("TownHud", "cut off")
	end
	check(said ~= nil and string.find(said, "Rock in the Chest") ~= nil, `the warning names the place: {said}`)
	same(textOn("TownHud", "storehouse"), nil, "and no storehouse, which this town does not have")
	-- "Show me": into the chest, pick in hand, with the words for it
	press("TownHud", "/Warning/Show$")
	frames(60)
	check(City.IsOpen(), "the warning opens the view")
	same(City.Grid(), "Chest", "in the chest, where the rock is")
	same(City.Tool(), "Dig", "with the pick in hand")
	local words = textOn("TownHud", "squares of rock in the Chest")
	same(
		words,
		"The road is fine, but 12 squares of rock in the Chest are in the way. Dig through!",
		"and says what to do"
	)
	local Gap = Loader.Require("src/client/Ui/CityGap.luau")
	local gap = Gap.Find(server, house)
	local room = City.Layout().Free
	local at = pixel("Chest", gap.Cells[1])
	check(
		at.X > room.X and at.X < room.X + room.W and at.Y > room.Y and at.Y < room.Y + room.H,
		`the first square to dig is in view: {at}`
	)
	-- The sign on the house itself: the first tap leads to the rock, the next opens the card
	local function toHouse()
		press("KingdomBuild", "^/Figure")
		press("KingdomBuild", `^/Panel/Map/{deck}$`)
		frames(60)
		same(City.Grid(), deck, "on the right shoulder")
		press("KingdomBuild", "^/Tools/Place$")
		local click = event(Enum.UserInputType.MouseButton1, pixel(deck, house.Plot))
		input.InputChanged:Fire(event(Enum.UserInputType.MouseMovement, pixel(deck, house.Plot)), false)
		frames(2)
		input.InputBegan:Fire(click, false)
		frames(1)
		click.UserInputState = Enum.UserInputState.End
		input.InputEnded:Fire(click, false)
		frames(30)
	end
	City.ShowGap(house.Id)
	frames(30)
	clock += 20
	frames(5)
	toHouse()
	same(City.Grid(), deck, "a second tap on the same house stays there")
	check(find("KingdomBuild", "^/Panel/Building/") ~= nil, "and opens its card")
	check(
		textOn("KingdomBuild", "12 squares of rock in the Chest") ~= nil,
		"the card says the same, and nothing of drawing a road"
	)
	same(textOn("KingdomBuild", "Draw one"), nil, "no 'Draw one'")
	-- Another house without a road, tapped for the first time: to the rock
	local other =
		States.Building(server, "House", deck, wayColumn + 15, wayRow - 3, { Turn = house.Turn, Lacks = "Road" })
	fire("TownState", server)
	frames(5)
	local led = pixel(deck, other.Plot)
	local click = event(Enum.UserInputType.MouseButton1, led)
	input.InputChanged:Fire(event(Enum.UserInputType.MouseMovement, led), false)
	frames(2)
	input.InputBegan:Fire(click, false)
	frames(1)
	click.UserInputState = Enum.UserInputState.End
	input.InputEnded:Fire(click, false)
	frames(60)
	check(City.Grid() ~= nil and City.Tool() ~= nil, "a first tap on a sign leads to what is missing, tool in hand")
	local gapOther = Gap.Find(server, other)
	same(City.Grid(), gapOther.Grid, "where its gap is")
	same(City.Tool(), gapOther.Tool, "with the tool that closes it")
	key("Backspace")
end

-- With a mouse, the place that is offered for a thing in hand: the way to the key on the panel doesn't carry it off, and a
-- click on it builds it right there
local function playOffer()
	local deck = "LeftShoulder"
	local function start()
		local server = States.New()
		server.Goods.Wood = 200
		fire("TownState", server)
		key("Backspace")
		if City.IsOpen() then
			City.Toggle()
		end
		frames(60)
		City.GoOutside()
		frames(60)
		press("KingdomBuild", "^/Tools/Place$")
		frames(5)
		press("KingdomBuild", "/House$")
		frames(60)
		return server, (Grid.FindRoom(server, deck, "House"))
	end
	local function move(point, over)
		input.InputChanged:Fire(event(Enum.UserInputType.MouseMovement, point), over == true)
		frames(2)
	end
	local function built()
		local call = calls[#calls]
		return if call.Name == "Build" then call[3] else call.Name
	end
	local server, plot = start()
	local panel = City.Layout().Panel
	local onPanel = Vector2.new(panel.X + panel.W / 2, panel.Y + panel.H / 2)
	local from = pixel(deck, plot)
	-- Over the land it follows the mouse
	for step = 1, 8 do
		move(from:Lerp(onPanel, step / 8))
	end
	move(onPanel, true)
	press("KingdomBuild", "^/Panel/Hold/Place$")
	frames(5)
	same(built(), plot, "the key on the panel builds at the offered place")

	-- A click beside its middle, but on it: there, with its road
	server, plot = start()
	local column, row = Grid.At(deck, plot)
	local function click(point)
		move(point)
		local button = event(Enum.UserInputType.MouseButton1, point)
		input.InputBegan:Fire(button, false)
		frames(1)
		button.UserInputState = Enum.UserInputState.End
		input.InputEnded:Fire(button, false)
		frames(5)
	end
	click(pixel(deck, Grid.Cell(deck, column + 1, row)))
	same(built(), plot, "a click on the offered thing builds it where it is shown")

	-- And elsewhere it goes where the mouse is
	server, plot = start()
	local away = Grid.Cell(deck, column, if row > 12 then row - 8 else row + 8)
	click(pixel(deck, away))
	check(built() ~= plot, "it follows the mouse to another place")
	key("Backspace")

	-- A sign over a building opens its card, also with the road in hand; a stroke that begins there draws all the same
	server, plot = start()
	key("Backspace")
	local lone = States.Building(server, "House", deck, column, row, { Lacks = "Road" })
	fire("TownState", server)
	frames(60)
	press("KingdomBuild", "^/Tools/Road$")
	frames(5)
	local ring = nil
	for _, entry in Stub.Rects(gui:FindFirstChild("KingdomBuild").Root, Stub.ScreenSize.X, Stub.ScreenSize.Y) do
		if string.find(entry.Path, "/Marks/Ring$") then
			ring = entry
		end
	end
	check(ring ~= nil, "a sign over a house without a road")
	if ring then
		local count = #calls
		click(Vector2.new(ring.X + ring.W / 2, ring.Y + ring.H / 2))
		check(find("KingdomBuild", "^/Panel/Building/") ~= nil, "a click on the sign opens the card")
		for index = count + 1, #calls do
			check(calls[index].Name ~= "Paint", "and paints no road")
		end
	end
	check(lone ~= nil, "a house")
	key("Backspace")
end

-- Every cave beyond the chest opens with its way in on the screen: the skull's is at the very bottom of its rock, and
-- its way on to the crown at the very top must not pull the view to the middle.
local function playEntrances()
	local server = States.New()
	for id in server.Open do
		server.Open[id] = true
	end
	fire("TownState", server)
	frames(5)
	if not City.IsOpen() then
		City.GoInside()
		frames(60)
	end
	for _, size in { Vector2.new(1400, 780), Vector2.new(740, 360) } do
		Stub.ScreenSize = size
		camera.ViewportSize = size
		input.PreferredInput = if size.X > 1000 then Enum.PreferredInput.KeyboardAndMouse else Enum.PreferredInput.Touch
		preferred:Fire()
		frames(5)
		for _, id in { "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Skull" } do
			key("Backspace")
			if not City.IsOpen() then
				City.GoInside()
				frames(30)
			end
			press("KingdomBuild", "^/Figure")
			press("KingdomBuild", `^/Panel/Map/{id}$`)
			frames(120)
			same(City.Grid(), id, `in the {id}`)
			local entrance = CityMath.Entrance(id)
			check(entrance ~= nil and Grid.IsWay(id, entrance), `{id} has a way in`)
			local room = City.Layout().Free
			local at = pixel(id, entrance)
			local edge = 6
			check(
				at.X > room.X + edge
					and at.X < room.X + room.W - edge
					and at.Y > room.Y + edge
					and at.Y < room.Y + room.H - edge,
				`{size.X} wide, {id}: the way in is on the screen when it opens: {at} in {room.X} {room.Y} {room.W} {room.H}`
			)
		end
	end
	Stub.ScreenSize = Vector2.new(1400, 780)
	camera.ViewportSize = Stub.ScreenSize
	input.PreferredInput = Enum.PreferredInput.KeyboardAndMouse
	preferred:Fire()
	frames(5)
	key("Backspace")
end

-- Undo takes back the last thing the player did, whatever the server has said by then, and never walls anybody in: a
-- shaft and a room are dug, a house is set down in the room, and the key is pressed at every awkward moment.
local function playUndo()
	local ID = "Chest"
	local function copy(value)
		if type(value) ~= "table" then
			return value
		end
		local new = {}
		for key, inner in value do
			new[key] = copy(inner)
		end
		return new
	end
	local server = States.New()
	server.Goods.Wood = 200
	clock += 30 -- whatever was on its way before is given up
	frames(5)
	local mark = #calls
	-- What was asked since the last time, by name; with `answer` the server does it and says what is true
	local function asked(answer)
		frames(20)
		local did = {}
		for index = mark + 1, #calls do
			local call = calls[index]
			if call.Name == "Paint" then
				table.insert(did, `Paint {call[3]}`)
				if answer then
					KingdomSim.Paint(server, call[1], call[2], call[3])
				end
			elseif call.Name == "Build" then
				table.insert(did, "Build")
				if answer then
					KingdomSim.Build(server, call[1], call[2], call[3], call[4])
				end
			elseif call.Name == "Remove" then
				table.insert(did, "Remove")
				if answer then
					KingdomSim.Remove(server, call[1])
				end
			end
		end
		if answer then
			mark = #calls
			fire("TownState", copy(server))
			frames(3)
		end
		return table.concat(did, ", ")
	end
	local function serve()
		return asked(true)
	end
	local function cell(column, row)
		return Grid.Cell(ID, column, row)
	end
	local function isOpen(column, row)
		return Grid.IsDug(server.Land[ID].Cells, cell(column, row))
	end
	local function houses()
		local count = 0
		for _, building in server.Buildings do
			count += if building.Kind == "House" and building.Grid == ID then 1 else 0
		end
		return count
	end
	fire("TownState", copy(server))
	frames(3)
	key("Backspace")
	if not City.IsOpen() or City.Grid() ~= ID then
		City.GoInside()
	end
	frames(60)
	press("KingdomBuild", "^/Tools/Dig$")
	same(City.Tool(), "Dig", "the pick is in hand")
	press("KingdomBuild", "^/Whole$")
	frames(60)
	-- A shaft down from the first cave, then a room at its foot: two strokes, and the people dig them
	press("KingdomBuild", "^/Panel/Paint/BrushBox$")
	local shaft = { cell(23, 26), cell(23, 25), cell(23, 24) }
	local room = {}
	for row = 21, 23 do
		for column = 22, 24 do
			table.insert(room, cell(column, row))
		end
	end
	drag({ pixel(ID, shaft[1]), pixel(ID, shaft[2]), pixel(ID, shaft[3]) })
	same(serve(), "Paint Dig", "the shaft is marked")
	drag({ pixel(ID, cell(22, 23)), pixel(ID, cell(23, 22)), pixel(ID, cell(24, 21)) })
	same(serve(), "Paint Dig", "and the room")
	same(#((server.Marks and server.Marks[ID]) or {}), #shaft + #room, "all of it waits to be dug")
	for _, list in { shaft, room } do
		for _, at in list do
			server.Land[ID].Cells = Grid.Set(server.Land[ID].Cells, at, "1")
		end
	end
	server.Marks = nil
	serve()
	check(isOpen(23, 25) and isOpen(22, 21) and isOpen(24, 23), "the people have dug it")
	local dug = server.Land[ID].Cells
	press("KingdomBuild", "^/Panel/Paint/Brush1$")
	-- A house in the room, and undo before the server has said anything
	local plot = cell(23, 21)
	local function build()
		key("Backspace")
		press("KingdomBuild", "^/Panel/Cards/List/House$")
		input.InputChanged:Fire(event(Enum.UserInputType.MouseMovement, pixel(ID, plot)), false)
		frames(3)
		key("Return")
		key("Backspace")
	end
	build()
	same(asked(false), "Build", "the house is asked for")
	press("KingdomBuild", "^/Undo$")
	same(asked(false), "Build", "undo before the answer fills no rock")
	same(textOn("TownHud", "still on its way"), nil, "and does not ask the player to wait")
	same(serve(), "Build", "the server builds it, a moment late")
	same(houses(), 1, "so it stands there")
	same(serve(), "Remove", "and is taken away at once: that was the last thing done")
	same(houses(), 0, "the house is gone")
	check(server.Land[ID].Cells == dug, "and the digging before it was not touched")
	-- Again, and undo once it stands as a site
	press("KingdomBuild", "^/Redo$")
	same(serve(), "Build", "redo builds it again")
	same(houses(), 1, "it stands")
	press("KingdomBuild", "^/Undo$")
	same(serve(), "Remove", "undo after the answer removes the site")
	same(houses(), 0, "gone again")
	check(server.Land[ID].Cells == dug, "the digging stays")
	-- Undo and redo both before the answer: it simply stays
	press("KingdomBuild", "^/Redo$")
	same(asked(false), "Build", "asked for once more")
	press("KingdomBuild", "^/Undo$")
	press("KingdomBuild", "^/Redo$")
	same(serve(), "Build", "taken back and wanted after all, before the server spoke")
	same(serve(), "", "nothing more is asked")
	same(houses(), 1, "and the house stands")
	-- The people finish it: undo says so and does nothing else
	local home = server.Buildings[#server.Buildings]
	home.Progress = 1
	serve()
	press("KingdomBuild", "^/Undo$")
	check(textOn("TownHud", "is finished") ~= nil, "a finished house: the player is told")
	same(serve(), "", "and nothing else is taken back in its place")
	check(server.Land[ID].Cells == dug, "least of all the digging")
	-- As often as the player asks: the house is still the last thing done, so nothing before it is taken back
	for _ = 1, 3 do
		press("KingdomBuild", "^/Undo$")
		same(serve(), "", "the digging around it stays")
	end
	check(textOn("TownHud", "is finished") ~= nil, "the player still hears why")
	same(serve(), "", "no rock comes back")
	check(server.Land[ID].Cells == dug, "the cave is as the people dug it")
	check(Grid.Reach(server)[home.Id] ~= nil, "and they still get to the house")
	-- The Fill brush: the same rule, with the same words
	press("KingdomBuild", "^/Tools/Fill$")
	if City.Tool() == "Fill" then
		drag({ pixel(ID, shaft[2]), pixel(ID, shaft[2]) + Vector2.new(1, 0) })
		check(textOn("TownHud", "People live behind there") ~= nil, "filling the shaft by hand is refused the same way")
		same(serve(), "", "and nothing is sent")
	end
	same(City.Tool(), "Fill", "the Fill brush was in hand for that")
	key("Backspace")
end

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
	frames(60) -- the camera is still on its way around him, back from the town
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
	local wide = camera.ViewportSize
	camera.ViewportSize = Vector2.new(390, 844) -- a phone held upright
	walk(2)
	near(wish, 45 / 7.5 * 4 * 1.8, "further back on an upright phone")
	walk(200)
	near(wish, 45 / 7.5 * 4 * 1.8, "and there it stays")
	camera.ViewportSize = Vector2.new(844, 390)
	walk(200)
	near(wish, 45 / 7.5 * 4, "and nearer again when it is turned")
	camera.ViewportSize = wide
	walk(2)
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
		local at = roof("LeftShoulder", entry[1])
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

-- City planning, played: plans without goods, a row with a finger and with the mouse, a building that moves, the homes a
-- market reaches, and the check that leads to what is wrong. The rules answer as the server would.
local function playPlans()
	local Planning = Loader.Require("src/client/Ui/CityRules.luau")
	local ID = "LeftShoulder"
	local function copy(value)
		if type(value) ~= "table" then
			return value
		end
		local new = {}
		for key, inner in value do
			new[key] = copy(inner)
		end
		return new
	end
	local server = States.Village()
	server.Goods.Wood = 0
	local mark = #calls
	local refuse = false
	-- The server does what was asked since the last time, in order, and sends what is true
	local function serve()
		frames(20) -- remotes go out in their own time
		local did = {}
		for index = mark + 1, #calls do
			local call = calls[index]
			table.insert(did, call.Name)
			if refuse then
				continue
			elseif call.Name == "Plan" then
				Rules.Sim.Plan(server, call[1], call[2], call[3], call[4], call[5])
			elseif call.Name == "Unplan" then
				Rules.Sim.Unplan(server, call[1])
			elseif call.Name == "PlansWait" then
				Rules.Sim.SetPlansWait(server, call[1])
			elseif call.Name == "Move" then
				Rules.Sim.Move(server, call[1], call[2], call[3], call[4])
			elseif call.Name == "Build" then
				KingdomSim.Build(server, call[1], call[2], call[3], call[4])
			elseif call.Name == "Remove" then
				KingdomSim.Remove(server, call[1])
			elseif call.Name == "Paint" then
				KingdomSim.Paint(server, call[1], call[2], call[3])
			end
		end
		mark = #calls
		fire("TownState", copy(server))
		frames(3)
		return did
	end
	local function count(did, name)
		local sum = 0
		for _, other in did do
			sum += if other == name then 1 else 0
		end
		return sum
	end
	local function shown(path)
		return find("KingdomBuild", path) ~= nil
	end
	-- What is written anywhere on the building screen
	local function written(pattern, screen)
		for _, entry in
			Stub.Rects(gui:FindFirstChild(screen or "KingdomBuild").Root, Stub.ScreenSize.X, Stub.ScreenSize.Y)
		do
			local object = entry.Object
			if (object:IsA("TextLabel") or object:IsA("TextButton")) and string.find(object.Text, pattern) then
				return object.Text
			end
		end
		return nil
	end
	local function marks(pattern)
		local sum = 0
		for _, entry in Stub.Rects(gui:FindFirstChild("KingdomBuild").Root, Stub.ScreenSize.X, Stub.ScreenSize.Y) do
			sum += if string.find(entry.Path, pattern) then 1 else 0
		end
		return sum
	end
	-- A free place for a thing that the player can see and touch, away from the keys on the view. A phone shows few
	-- cells, fewer still up a mountain, where the ground is nearer the eye: when all in view is taken, the player
	-- slides the land with a finger, towards the middle of the deck, and looks again.
	local free
	local function slide(kind, taken, fromColumn, slides)
		local room = City.Layout().Free
		local middle = Vector2.new(room.X + room.W / 2 + 55, room.Y + room.H / 2)
		local info = Grid.Of(ID)
		local goal = pixel(ID, Grid.Cell(ID, info.Columns // 2, info.Rows // 2)) - middle
		local way = goal.Unit * -math.min(goal.Magnitude, 60)
		-- Two fingers: one alone would carry what is in hand
		local fingers = {}
		for index, from in { middle - Vector2.new(30, 0), middle + Vector2.new(30, 0) } do
			fingers[index] = { Event = event(Enum.UserInputType.Touch, from), From = from }
			input.InputBegan:Fire(fingers[index].Event, false)
		end
		frames(1)
		for step = 1, 4 do
			for _, finger in fingers do
				local at = finger.From + way * step / 4
				finger.Event.Position = Vector3.new(at.X, at.Y, 0)
				input.InputChanged:Fire(finger.Event, false)
			end
			frames(1)
		end
		for _, finger in fingers do
			finger.Event.UserInputState = Enum.UserInputState.End
			input.InputEnded:Fire(finger.Event, false)
		end
		frames(30)
		return free(kind, taken, fromColumn, slides + 1)
	end
	function free(kind, taken, fromColumn, slides)
		local room = City.Layout().Free
		local info = Grid.Of(ID)
		for row = 3, info.Rows - 2 do
			for column = fromColumn or 2, info.Columns - 2 do
				local cell = Grid.Cell(ID, column, row)
				local at = pixel(ID, cell)
				local seen = at.X > room.X + 110
					and at.X < room.X + room.W - 24
					and at.Y > room.Y + 24
					and at.Y < room.Y + room.H - 24
				if seen and not taken[cell] and Rules.Sim.CanPlan(server, kind, ID, cell, 0) then
					local clear = true
					for _, part in Grid.Footprint(ID, kind, cell, 0) do
						clear = clear and not taken[part]
					end
					if clear then
						for _, part in Grid.Footprint(ID, kind, cell, 0) do
							taken[part] = true
						end
						return cell
					end
				end
			end
		end
		return if (slides or 0) < 3 then slide(kind, taken, fromColumn, slides or 0) else nil
	end
	-- Puts back what is in hand and closes any card, and leaves the view open
	local function calm()
		for _ = 1, 3 do
			if
				shown("^/Panel/Hold/")
				or shown("^/Panel/Building/")
				or shown("^/Panel/Plan/")
				or shown("^/Panel/Plans/")
			then
				key("Backspace")
			end
		end
		check(City.IsOpen(), "the view stays open")
	end
	local function tap(cell)
		local at = pixel(ID, cell)
		drag({ at, at })
	end
	local function outside()
		key("Backspace")
		key("Backspace")
		City.GoOutside()
		if City.Grid() ~= ID then
			press("KingdomBuild", "^/Figure")
			press("KingdomBuild", `^/Panel/Map/{ID}$`)
		end
		frames(60)
		same(City.Grid(), ID, "on the left shoulder")
	end
	local function phone()
		Stub.ScreenSize = Vector2.new(740, 360)
		camera.ViewportSize = Stub.ScreenSize
		input.PreferredInput = Enum.PreferredInput.Touch
		preferred:Fire()
		frames(5)
	end
	local function computer()
		Stub.ScreenSize = Vector2.new(1400, 780)
		camera.ViewportSize = Stub.ScreenSize
		input.PreferredInput = Enum.PreferredInput.KeyboardAndMouse
		preferred:Fire()
		frames(5)
	end
	local function plansOf(kind)
		local sum = 0
		for _, plan in Planning.Plans(server) do
			sum += if kind == nil or plan.Kind == kind then 1 else 0
		end
		return sum
	end

	-- A new player on a phone: nothing of planning, but a thing that can't be paid is planned
	phone()
	local young = States.New()
	young.Open[ID] = true
	young.Goods.Wood = 0
	local grown = server
	server = young
	serve()
	outside()
	check(not shown("^/Check$"), "a new player has no Check key")
	check(not shown("^/Plans$"), "and no list of plans")
	press("KingdomBuild", "^/Panel/Cards/List/House$")
	check(shown("^/Panel/Hold/Place$"), "a house that can't be paid goes into the hand all the same")
	check(not shown("^/Panel/Hold/Plan$") and not shown("^/Panel/Hold/Row$"), "a new player has no Plan and no Row key")
	local taken = {}
	local first = free("House", taken)
	check(first ~= nil, "there is room for a house in view")
	tap(first)
	check(written("^Plan it$") ~= nil, "without wood the key says: Plan it")
	press("KingdomBuild", "^/Panel/Hold/Place$")
	local did = serve()
	same(count(did, "Plan"), 1, "Plan it sends one plan")
	same(count(did, "Build"), 0, "and builds nothing")
	same(plansOf("House"), 1, "the rules have the plan")
	same(last("Plan")[5], true, "it is built as soon as the wood is there")
	check(shown("^/Plans$"), "now the list of plans has its key")
	check(written("^1 planned$") ~= nil, "which says how many")
	calm()

	-- A village: plan three houses without goods, cancel one
	server = grown
	serve()
	outside()
	check(shown("^/Check$"), "a village has the Check key")
	same(plansOf(), 0, "no plans yet")
	local signs = marks("/Marks/Ring/Icon$")
	taken = {}
	press("KingdomBuild", "^/Panel/Cards/List/House$")
	check(shown("^/Panel/Hold/Row$"), "with a house in hand a village has the Row key")
	local spots = {}
	for index = 1, 3 do
		local cell = free("House", taken)
		check(cell ~= nil, `room for house {index}`)
		tap(cell)
		check(shown("^/Panel/Hold/Plan$"), "where it fits there is a Plan key")
		check(written("^Plan it$") ~= nil, `house {index}: the key plans it`)
		press("KingdomBuild", "^/Panel/Hold/Place$")
		table.insert(spots, cell)
		check(written(`^{index} planned$`) ~= nil, `{index} planned, seen before the server answers`)
	end
	did = serve()
	same(count(did, "Plan"), 3, "three plans were sent")
	same(plansOf("House"), 3, "and the rules have three")
	same(#server.Buildings, #grown.Buildings, "nothing was built")
	check(written("^3 planned$") ~= nil, "the key still says 3 planned")
	check((drawn.Patch or 0) > 0, "the picture shows them")
	calm()
	-- The view was slid to find room for them: from further away all three are in it again
	Camera.Zoom(1.6)
	frames(60)
	local away = marks("/Marks/Ring/Icon$")
	same(away, 3 + signs, "each plan has its sign on the land")
	-- A tap on a plan opens its card
	local victim = Planning.Plans(server)[2]
	local seenAt = roof(ID, victim)
	drag({ seenAt, seenAt })
	check(shown("^/Panel/Plan/Cancel$"), "a tapped plan has its card")
	check(written("^Planned: House$") ~= nil, "with its name")
	check(written("wood") ~= nil, "and what is still missing")
	press("KingdomBuild", "^/Panel/Plan/Cancel$")
	check(written("^2 planned$") ~= nil, "cancelled: two are left, at once")
	did = serve()
	same(count(did, "Unplan"), 1, "one plan was cancelled")
	same(last("Unplan")[1][1], victim.Id, "the one that was tapped")
	same(plansOf(), 2, "the rules have two left")
	-- The server says no: the screen returns to what is true
	press("KingdomBuild", "^/Panel/Cards/List/House$")
	local denied = victim.Plot
	tap(denied)
	press("KingdomBuild", "^/Panel/Hold/Place$")
	check(written("^3 planned$") ~= nil, "a third plan is on the screen")
	refuse = true
	serve()
	fire("Notify", "You can't plan that.", "Bad")
	frames(3)
	refuse = false
	check(written("^2 planned$") ~= nil, "refused: two again, as the server has them")
	same(plansOf(), 2, "which is the truth")
	calm()
	-- The list
	press("KingdomBuild", "^/Plans$")
	check(shown("^/Panel/Plans/Go$") and shown("^/Panel/Plans/Clear$"), "the list of plans opens")
	check(written("^2 planned$") ~= nil, "and counts them")
	press("KingdomBuild", "^/Panel/Plans/Go$")
	did = serve()
	same(count(did, "PlansWait"), 1, "Wait tells the server")
	check(Planning.Waits(server), "and the plans wait")
	-- Undo and redo of a plan
	calm()
	press("KingdomBuild", "^/Panel/Cards/List/House$")
	local extra = free("House", {})
	tap(extra)
	press("KingdomBuild", "^/Panel/Hold/Place$")
	serve()
	same(plansOf(), 3, "another plan")
	calm()
	press("KingdomBuild", "^/Undo$")
	serve()
	same(plansOf(), 2, "undo takes it back")
	press("KingdomBuild", "^/Redo$")
	serve()
	same(plansOf(), 3, "redo plans it again")
	press("KingdomBuild", "^/Plans$")
	press("KingdomBuild", "^/Panel/Plans/Clear$")
	did = serve()
	same(plansOf(), 0, "Clear plans clears them")
	check(not shown("^/Plans$"), "and the key of the list is gone")
	check(not Planning.Waits(server), "nothing waits any more")

	-- A row with a finger: the Row key, then a drag
	server.Goods.Wood = 500
	serve()
	check(City.IsOpen(), "the view is still open")
	press("KingdomBuild", "^/Panel/Cards/List/House$")
	local info = Grid.Of(ID)
	local rowAt = nil
	for row = 3, info.Rows - 3 do
		local line = Planning.CanPlan(server, "House", ID, Grid.Cell(ID, 3, row), 0)
		for column = 3, 12 do
			line = line and Grid.Fits(server, ID, "House", Grid.Cell(ID, column, row), 0)
		end
		if line and rowAt == nil then
			rowAt = row
		end
	end
	check(rowAt ~= nil, "a free line for a row")
	local from, to = Grid.Cell(ID, 3, rowAt), Grid.Cell(ID, 12, rowAt)
	local before = #server.Buildings
	-- Without the Row key a drag is no row
	drag({ pixel(ID, from), (pixel(ID, from) + pixel(ID, to)) / 2, pixel(ID, to) })
	did = serve()
	same(count(did, "Plan") + count(did, "Build"), 0, "a finger that drags without the Row key lays nothing out")
	press("KingdomBuild", "^/Panel/Hold/Row$")
	local finger = event(Enum.UserInputType.Touch, pixel(ID, from))
	input.InputBegan:Fire(finger, false)
	frames(1)
	for step = 1, 6 do
		local at = pixel(ID, from):Lerp(pixel(ID, to), step / 6)
		finger.Position = Vector3.new(at.X, at.Y, 0)
		input.InputChanged:Fire(finger, false)
		frames(1)
	end
	check(written("in a row") ~= nil, "while the finger drags, the row is counted")
	check(marks("/Marks/Dot$") >= 2, "and the others are drawn on the land")
	finger.UserInputState = Enum.UserInputState.End
	input.InputEnded:Fire(finger, false)
	frames(8)
	did = serve()
	check(count(did, "Plan") >= 1, "the row is sent with the Plan remote")
	local sentRow = last("Plan")
	check(#sentRow[3] >= 2 and #sentRow[3] <= Planning.MostRow, `a row of several houses: {#sentRow[3]}`)
	same(sentRow[3][1], from, "from where the finger began")
	same(#server.Buildings - before, #sentRow[3], "with wood there they are all built")
	same(plansOf(), 0, "and none is left as a plan")
	-- One undo takes the whole row away again, while the sites are not finished
	calm()
	press("KingdomBuild", "^/Undo$")
	did = serve()
	same(#server.Buildings, before, "undo removes the whole row")
	press("KingdomBuild", "^/Redo$")
	serve()
	same(#server.Buildings - before, #sentRow[3], "and redo lays it out again")

	-- A row with the mouse: press and drag
	computer()
	outside()
	press("KingdomBuild", "^/Panel/Cards/List/House$")
	check(not shown("^/Panel/Hold/Row$"), "the mouse needs no Row key")
	local second = nil
	for row = 3, info.Rows - 3 do
		local line = true
		for column = 3, 12 do
			line = line and Grid.Fits(server, ID, "House", Grid.Cell(ID, column, row), 0)
		end
		if line and second == nil then
			second = row
		end
	end
	check(second ~= nil, "another free line")
	from, to = Grid.Cell(ID, 3, second), Grid.Cell(ID, 12, second)
	before = #server.Buildings
	server.Goods.Wood = 30 -- enough for some of them only
	serve()
	local cost = KingdomSim.CostOf(server, "House")
	local pays = math.floor(30 / cost.Wood)
	input.InputChanged:Fire(event(Enum.UserInputType.MouseMovement, pixel(ID, from)), false)
	frames(2)
	local button = event(Enum.UserInputType.MouseButton1, pixel(ID, from))
	input.InputBegan:Fire(button, false)
	frames(1)
	for step = 1, 6 do
		input.InputChanged:Fire(
			event(Enum.UserInputType.MouseMovement, pixel(ID, from):Lerp(pixel(ID, to), step / 6)),
			false
		)
		frames(1)
	end
	check(written("in a row") ~= nil, "the mouse drags a row")
	button.UserInputState = Enum.UserInputState.End
	button.Position = Vector3.new(pixel(ID, to).X, pixel(ID, to).Y, 0)
	input.InputEnded:Fire(button, false)
	frames(8)
	did = serve()
	sentRow = last("Plan")
	check(count(did, "Plan") >= 1 and #sentRow[3] >= 3, "the row is sent")
	same(#server.Buildings - before, pays, "what can be paid is built")
	same(plansOf(), #sentRow[3] - pays, "the rest is planned")
	calm()
	-- A click on a free spot still builds one, as ever; undo removes the site while it is not finished
	server.Goods.Wood = 500
	server.Plans = nil
	serve()
	press("KingdomBuild", "^/Panel/Cards/List/House$")
	local single = free("House", {})
	check(single ~= nil, "room for one more house")
	before = #server.Buildings
	input.InputChanged:Fire(event(Enum.UserInputType.MouseMovement, pixel(ID, single)), false)
	frames(2)
	local click = event(Enum.UserInputType.MouseButton1, pixel(ID, single))
	input.InputBegan:Fire(click, false)
	frames(1)
	click.UserInputState = Enum.UserInputState.End
	input.InputEnded:Fire(click, false)
	frames(8)
	did = serve()
	same(count(did, "Build"), 1, "a click builds one house")
	same(count(did, "Plan"), 0, "with the Build remote, as ever")
	same(#server.Buildings, before + 1, "the site stands")
	-- The city view's camera knows the houses: they stay under the pointer while it zooms, and the eye stays over them
	local built = server.Buildings[#server.Buildings]
	local ground = Grid.Place(built.Grid, built.Plot)
	local eye = Loader.Require("src/client/Ui/CityCamera.luau")
	check(eye.RoofAt(ground.X, ground.Z) > 0, "the camera knows of a new house")
	calm()
	press("KingdomBuild", "^/Undo$")
	did = serve()
	same(count(did, "Remove"), 1, "undo removes the site")
	same(#server.Buildings, before, "it is gone")
	check(eye.RoofAt(ground.X, ground.Z) <= 0, "and that it is gone")
	press("KingdomBuild", "^/Redo$")
	did = serve()
	same(count(did, "Build"), 1, "redo builds it again")
	same(#server.Buildings, before + 1, "it stands again")
	server.Buildings[#server.Buildings].Progress = 1
	serve()
	press("KingdomBuild", "^/Undo$")
	did = serve()
	same(count(did, "Remove"), 0, "a finished house is not removed by undo")
	check(written("is finished", "TownHud") ~= nil, "and the player is told why")
	same(#server.Buildings, before + 1, "it still stands")

	-- Move a building, and undo
	phone()
	outside()
	local mover = nil
	for _, building in server.Buildings do
		if building.Kind == "Sawmill" then
			mover = building
		end
	end
	City.ShowBuilding(mover.Id)
	frames(45)
	check(shown("^/Panel/Building/Move$"), "a building's card has the Move key")
	press("KingdomBuild", "^/Panel/Building/Move$")
	check(written("^Move: Sawmill$") ~= nil, "the building is in the hand")
	check(written("^Put it here$") ~= nil, "and can be put down")
	local home = { Plot = mover.Plot, Turn = mover.Turn }
	local goods = copy(server.Goods)
	taken = {}
	local target = nil
	local room = City.Layout().Free
	for row = 3, info.Rows - 3 do
		for column = 3, info.Columns - 4 do
			local cell = Grid.Cell(ID, column, row)
			local at = pixel(ID, cell)
			local seen = at.X > room.X + 130
				and at.X < room.X + room.W - 40
				and at.Y > room.Y + 40
				and at.Y < room.Y + room.H - 40
			if
				target == nil
				and seen
				and cell ~= mover.Plot
				and Rules.Sim.CanMove(server, mover.Id, ID, cell, mover.Turn)
			then
				target = cell
			end
		end
	end
	check(target ~= nil, "there is a place to move it to")
	tap(target)
	press("KingdomBuild", "^/Panel/Hold/Place$")
	did = serve()
	same(count(did, "Move"), 1, "the Move remote")
	same(last("Move")[1], mover.Id, "with the building")
	check(mover.Plot ~= home.Plot, "the rules moved it")
	same(server.Goods.Wood, goods.Wood, "moving costs nothing")
	same(mover.Progress, 1, "and it is not built anew")
	local movedTo = mover.Plot
	press("KingdomBuild", "^/Undo$")
	did = serve()
	same(count(did, "Move"), 1, "undo moves it")
	same(mover.Plot, home.Plot, "back to where it stood")
	press("KingdomBuild", "^/Redo$")
	serve()
	same(mover.Plot, movedTo, "redo moves it again")
	-- Onto another building: beside it, where it fits, or not at all
	City.ShowBuilding(mover.Id)
	frames(45)
	press("KingdomBuild", "^/Panel/Building/Move$")
	local other = server.Buildings[1]
	tap(other.Plot)
	press("KingdomBuild", "^/Panel/Hold/Place$")
	serve()
	local own = {}
	for _, cell in Grid.Footprint(ID, other.Kind, other.Plot, other.Turn) do
		own[cell] = true
	end
	for _, cell in Grid.Footprint(ID, mover.Kind, mover.Plot, mover.Turn) do
		check(not own[cell], "a building does not move onto another")
	end
	calm()

	-- A market in hand: the homes it would reach light up, and are counted
	server = States.Village() -- room again
	for _, building in server.Buildings do
		if building.Kind == "Sawmill" then
			mover = building
		end
	end
	local homes = 0
	for _, building in server.Buildings do
		homes += if building.Kind == "House" and building.Grid == ID then 1 else 0
		if building.Kind == "House" then
			building.Progress = 1
		end
	end
	serve()
	-- A road before the doors of the two houses, so that a market can serve them
	local street = {}
	for _, building in server.Buildings do
		if building.Kind == "House" and building.Grid == ID then
			for _, cell in Grid.Front(ID, "House", building.Plot, building.Turn) do
				local _, row = Grid.At(ID, cell)
				for column = 2, 20 do
					street[Grid.Cell(ID, column, row)] = true
				end
			end
		end
	end
	local land = string.split(server.Land[ID].Cells, "")
	for cell in street do
		land[cell] = "r"
	end
	server.Land[ID].Cells = table.concat(land)
	serve()
	computer() -- where the whole shoulder is in view, and the thing in hand follows the mouse
	outside()
	press("KingdomBuild", "^/Whole$")
	frames(60)
	-- And a way from there to the first street: whom no road reaches, no market reaches
	local ground = server.Land[ID].Cells
	local function pave(column, row)
		local cell = Grid.Cell(ID, column, row)
		if Grid.BuildingAt(ID, server.Buildings, cell) == nil then
			ground = Grid.Set(ground, cell, "r")
		end
	end
	for column = 2, 20 do
		pave(column, 18)
	end
	for row = 3, 18 do
		pave(2, row)
	end
	server.Land[ID] = { Cells = ground, Found = server.Land[ID].Found }
	serve()
	frames(3)
	local asked = 0
	local realCover = Rules.Sim.Cover
	Rules.Sim.Cover = function(...)
		asked += 1
		return realCover(...)
	end
	openTiles()
	for _, tab in { "Services", "Trade", "Town", "Public", "Homes", "Work", "Food", "Craft", "Small", "Culture" } do
		if not shown("^/Panel/Cards/List/Market$") and shown(`^/Panel/Cards/Tabs/{tab}$`) then
			press("KingdomBuild", `^/Panel/Cards/Tabs/{tab}$`)
		end
	end
	check(shown("^/Panel/Cards/List/Market$"), "the market has its card")
	press("KingdomBuild", "^/Panel/Cards/List/Market$")
	local best, bestCell = -1, nil
	room = City.Layout().Free
	for row = 3, info.Rows - 3 do
		for column = 3, info.Columns - 4 do
			local cell = Grid.Cell(ID, column, row)
			local at = pixel(ID, cell)
			local seen = at.X > room.X + 130
				and at.X < room.X + room.W - 40
				and at.Y > room.Y + 40
				and at.Y < room.Y + room.H - 40
			if seen and Grid.Fits(server, ID, "Market", cell, 0) then
				local reach = #realCover(server, "Market", ID, cell, 0).Homes
				if reach > best then
					best, bestCell = reach, cell
				end
			end
		end
	end
	check(best > 0, `a market on the shoulder reaches homes: {best} of {homes}`)
	local started = asked
	input.InputChanged:Fire(event(Enum.UserInputType.MouseMovement, pixel(ID, bestCell)), false)
	frames(30)
	local said = written("^Reaches %d+ homes?")
	check(said ~= nil, "the card says how many homes it reaches")
	local cover = realCover(server, "Market", ID, bestCell, 0)
	if said then
		print(`  a market in hand: {said}`)
		same(said, Loader.Require("src/client/Ui/CityCheck.luau").ReachText(cover), "as the rules count them")
		check(string.find(said, `Reaches {#cover.Homes} homes`) ~= nil, `the number of homes: {#cover.Homes}`)
	end
	check(marks("/Marks/Ring/Icon$") >= #cover.Homes, `the homes light up: {marks("/Marks/Ring/Icon$")} signs`)
	frames(60)
	check(
		asked - started <= 1 + 3 * 10 + 2,
		`three seconds with a market in hand ask the rules at most ten times a second: {asked - started}`
	)
	Rules.Sim.Cover = realCover
	calm()
	-- With a house in hand: the services that reach the spot
	openTiles()
	for _, tab in { "Homes" } do
		if not shown("^/Panel/Cards/List/House$") and shown(`^/Panel/Cards/Tabs/{tab}$`) then
			press("KingdomBuild", `^/Panel/Cards/Tabs/{tab}$`)
		end
	end
	press("KingdomBuild", "^/Panel/Cards/List/House$")
	local houseAt = free("House", {})
	input.InputChanged:Fire(event(Enum.UserInputType.MouseMovement, pixel(ID, houseAt)), false)
	frames(10)
	check(marks("^/Panel/Hold/Reach/") > 0, "a house in hand shows the services of the spot")
	calm()

	phone()
	outside()
	-- Check mode: a sign for each building, and the worst problem leads to its building
	local broken = server.Buildings[2]
	broken.Health = 0.1
	serve()
	press("KingdomBuild", "^/Check$")
	press("KingdomBuild", "^/Whole$")
	frames(60)
	check(shown("^/Panel/Check/Problem1$"), "check mode shows what is wrong")
	check(written("^Check: ") ~= nil, "with the name of the district")
	local here = 0
	for _, building in server.Buildings do
		here += if building.Grid == ID then 1 else 0
	end
	same(marks("/Marks/Ring/Icon$"), here, "with the whole district in view, every building has its sign")
	check(written("Broken") ~= nil, "the broken house is the first problem")
	press("KingdomBuild", "^/Panel/Check/Problem1$")
	frames(45)
	check(shown("^/Panel/Building/"), "the key leads to the building and opens its card")
	check(written("^It is broken") ~= nil, "the card of the broken one")
	check(shown("^/Panel/Building/Move$"), "which can be moved or repaired from there")
	calm()
	-- Closing the card leads back to the check; the key again, and the keyboard's C, leave it
	check(shown("^/Panel/Check/"), "closing the card leads back to the check")
	press("KingdomBuild", "^/Check$")
	check(not shown("^/Panel/Check/"), "and the key leaves it")
	computer()
	outside()
	key("C")
	check(shown("^/Panel/Check/"), "C opens check mode")
	key("C")
	check(not shown("^/Panel/Check/"), "and closes it")
	City.ShowBuilding(mover.Id)
	frames(45)
	key("T")
	check(written("^Move: Sawmill$") ~= nil, "T takes the building in hand")
	calm()

	-- A key held down draws a row, as a pressed mouse does: Return and Space with the mouse, A with the stick
	local function hold(code, kind)
		local pressed = event(kind or Enum.UserInputType.Keyboard, nil, Enum.KeyCode[code])
		input.InputBegan:Fire(pressed, sunk(pressed, Enum.KeyCode[code]))
		frames(2)
		return function()
			pressed.UserInputState = Enum.UserInputState.End
			input.InputEnded:Fire(pressed, sunk(pressed, Enum.KeyCode[code]))
			frames(8)
		end
	end
	local function takeHouse()
		openTiles()
		if not shown("^/Panel/Cards/List/House$") and shown("^/Panel/Cards/Tabs/Homes$") then
			press("KingdomBuild", "^/Panel/Cards/Tabs/Homes$")
		end
		press("KingdomBuild", "^/Panel/Cards/List/House$")
	end
	local function freeLine()
		for row = 3, info.Rows - 3 do
			local line = true
			for column = 3, 12 do
				local cell = Grid.Cell(ID, column, row)
				line = line
					and Grid.Fits(server, ID, "House", cell, 0)
					and Planning.CanPlan(server, "House", ID, cell, 0)
			end
			if line then
				return row
			end
		end
		return nil
	end
	server = States.Village()
	server.Goods.Wood = 2000
	serve()
	outside()
	for _, code in { "Return", "Space" } do
		calm()
		takeHouse()
		local row = freeLine()
		check(row ~= nil, `{code}: a free line for a row`)
		from, to = Grid.Cell(ID, 3, row), Grid.Cell(ID, 12, row)
		before = #server.Buildings
		input.InputChanged:Fire(event(Enum.UserInputType.MouseMovement, pixel(ID, from)), false)
		frames(3)
		local let = hold(code)
		same(count(serve(), "Build") + count(serve(), "Plan"), 0, `{code} held down builds nothing yet`)
		for step = 1, 6 do
			input.InputChanged:Fire(
				event(Enum.UserInputType.MouseMovement, pixel(ID, from):Lerp(pixel(ID, to), step / 6)),
				false
			)
			frames(1)
		end
		check(written("in a row") ~= nil, `{code} held down and the mouse moved: the row is counted`)
		check(marks("/Marks/Dot$") >= 2, `{code}: and drawn on the land`)
		let()
		did = serve()
		sentRow = last("Plan")
		check(count(did, "Plan") >= 1 and #sentRow[3] >= 3, `{code} let go: the row is sent ({#sentRow[3]})`)
		same(sentRow[3][1], from, `{code}: from where the key went down`)
		same(#server.Buildings - before, #sentRow[3], `{code}: and all of it is built`)
		check(written("in a row") == nil, `{code}: the row is over`)
		-- Pressed and let go on one spot: one house, as ever
		local single = free("House", {})
		check(single ~= nil, `{code}: room for one more`)
		before = #server.Buildings
		input.InputChanged:Fire(event(Enum.UserInputType.MouseMovement, pixel(ID, single)), false)
		frames(3)
		hold(code)()
		did = serve()
		same(count(did, "Build"), 1, `{code} pressed once builds one house`)
		same(count(did, "Plan"), 0, `{code}: with the Build remote`)
		same(#server.Buildings, before + 1, `{code}: and it stands`)
	end
	-- Backspace while the key is held drops the row; letting go then builds nothing
	do
		calm()
		takeHouse()
		local row = freeLine()
		check(row ~= nil, "a free line for a row that is dropped")
		from, to = Grid.Cell(ID, 3, row), Grid.Cell(ID, 12, row)
		before = #server.Buildings
		input.InputChanged:Fire(event(Enum.UserInputType.MouseMovement, pixel(ID, from)), false)
		frames(3)
		local let = hold("Return")
		input.InputChanged:Fire(event(Enum.UserInputType.MouseMovement, pixel(ID, to)), false)
		frames(3)
		check(written("in a row") ~= nil, "a row is being drawn")
		key("Backspace")
		check(written("in a row") == nil, "Backspace drops it")
		let()
		did = serve()
		same(count(did, "Plan") + count(did, "Build"), 0, "and letting go of the key then lays nothing out")
		same(#server.Buildings, before, "nothing was built")
		check(shown("^/Panel/Hold/Place$"), "the house is still in the hand")
	end
	-- L with a thing in hand plans it and builds nothing; with nothing in hand it opens the list
	do
		calm()
		key("L")
		check(not shown("^/Panel/Plans/"), "L with nothing planned opens no list")
		check(written("^Nothing is planned yet", "TownHud") ~= nil, "and says why")
		takeHouse()
		local spot = free("House", {})
		check(spot ~= nil, "room for a plan")
		before = #server.Buildings
		input.InputChanged:Fire(event(Enum.UserInputType.MouseMovement, pixel(ID, spot)), false)
		frames(3)
		key("L")
		did = serve()
		same(count(did, "Plan"), 1, "L with a house in hand sends a plan")
		same(count(did, "Build"), 0, "and builds nothing, though the wood is there")
		same(last("Plan")[3][1], spot, "where the mouse is")
		same(last("Plan")[5], false, "to be built when the player says so")
		same(#server.Buildings, before, "nothing stands yet")
		same(plansOf("House"), 1, "the rules have the plan")
		check(Planning.Waits(server), "and the plans wait")
		calm()
		key("L")
		check(shown("^/Panel/Plans/Go$") and shown("^/Panel/Plans/Clear$"), "L with nothing in hand opens the list")
		key("Backspace")
		check(not shown("^/Panel/Plans/"), "Backspace closes it")
		key("L")
		key("Return")
		did = serve()
		same(count(did, "PlansWait"), 1, "Return in the list says: build them")
		check(not Planning.Waits(server), "and they wait no longer")
		calm()
	end

	-- The gamepad: the right stick's click checks, the left one's plans or lists, A held with the cross draws a row
	do
		local PAD = Enum.UserInputType.Gamepad1
		local function pad(code)
			hold(code, PAD)()
		end
		input.PreferredInput = Enum.PreferredInput.Gamepad
		preferred:Fire()
		frames(5)
		server = States.Village()
		server.Goods.Wood = 2000
		serve()
		outside()
		pad("ButtonR3")
		check(shown("^/Panel/Check/"), "the right stick's click opens check mode")
		check(written("^Check: ") ~= nil, "with the name of the district")
		pad("ButtonR3")
		check(not shown("^/Panel/Check/"), "and closes it")
		pad("ButtonR3")
		pad("ButtonB")
		check(not shown("^/Panel/Check/") and City.IsOpen(), "B leaves check mode and stays in the view")
		pad("ButtonL3")
		check(not shown("^/Panel/Plans/"), "the left stick's click with nothing planned opens no list")
		-- A row: A goes down where the house stands, the cross moves on, A comes up
		takeHouse()
		pad("DPadRight")
		pad("DPadLeft")
		before = #server.Buildings
		local let = hold("ButtonA", PAD)
		same(count(serve(), "Build") + count(serve(), "Plan"), 0, "A held down builds nothing yet")
		for _ = 1, 6 do
			pad("DPadRight")
		end
		check(written("in a row") ~= nil, "A held down and the cross pressed: the row is counted")
		let()
		did = serve()
		sentRow = last("Plan")
		check(count(did, "Plan") >= 1 and #sentRow[3] >= 2, `A let go: the row is sent ({#sentRow[3]})`)
		same(#server.Buildings - before, #sentRow[3], "and built")
		-- The cross leads on until the house fits somewhere else
		local function lead(way)
			for _ = 1, 20 do
				pad(way)
				if shown("^/Panel/Hold/Plan$") then
					return true
				end
			end
			return false
		end
		-- A pressed once: one house
		check(lead("DPadDown"), "the cross leads to a free spot")
		before = #server.Buildings
		pad("ButtonA")
		did = serve()
		same(count(did, "Build"), 1, "A pressed once builds one house")
		same(count(did, "Plan"), 0, "with the Build remote")
		same(#server.Buildings, before + 1, "which stands")
		-- The left stick's click plans the thing in hand, and with empty hands shows the list
		check(lead("DPadDown"), "and to another")
		before = #server.Buildings
		pad("ButtonL3")
		did = serve()
		same(count(did, "Plan"), 1, "the left stick's click with a house in hand sends a plan")
		same(count(did, "Build"), 0, "and builds nothing")
		same(last("Plan")[5], false, "it waits for the player")
		same(#server.Buildings, before, "nothing stands yet")
		pad("ButtonB")
		pad("ButtonL3")
		check(shown("^/Panel/Plans/Go$"), "with nothing in hand it opens the list")
		pad("ButtonA")
		did = serve()
		same(count(did, "PlansWait"), 1, "A in the list says: build them")
		pad("ButtonB")
		check(not shown("^/Panel/Plans/"), "B closes the list")
		-- T has no key on the gamepad: the card's Move key is the way
		City.ShowBuilding(mover.Id)
		frames(45)
		check(shown("^/Panel/Building/Move$"), "a building's card has the Move key on a gamepad")
		calm()
	end

	-- A house beside a road says so, whichever way its door is turned; one that is off the road is offered the missing piece
	for name, set in { phone = phone, computer = computer } do
		server = States.Village()
		server.Goods.Wood, server.Goods.Bricks, server.Coins = 300, 300, 5000
		set()
		serve()
		outside()
		press("KingdomBuild", "^/Whole$")
		frames(60)
		local Gap = Loader.Require("src/client/Ui/CityGap.luau")
		local room, info = City.Layout().Free, Grid.Of(ID)
		local beside, off, corner = nil, nil, nil
		for cell = 1, Grid.Count(ID) do
			local column, row = Grid.At(ID, cell)
			if column < 3 or row < 3 or column > info.Columns - 2 or row > info.Rows - 2 then
				continue
			end
			local at = pixel(ID, cell)
			if
				at.X > room.X + 130
				and at.X < room.X + room.W - 60
				and at.Y > room.Y + 60
				and at.Y < room.Y + room.H - 60
				and Grid.Fits(server, ID, "House", cell, 0)
			then
				local touching, joined = Grid.Access(server, ID, "House", cell, 0)
				local wall = false
				for turn = 0, 3 do
					for _, front in Grid.Front(ID, "House", cell, turn) do
						wall = wall or table.find(touching, front) ~= nil
					end
				end
				if joined and wall then
					beside = beside or cell
				elseif joined then
					corner = corner or cell
				elseif #touching == 0 then
					local missing = Gap.Missing(server, { Grid = ID, Kind = "House", Plot = cell, Turn = 0 }, 5)
					off = off or (if missing then cell else nil)
				end
			end
		end
		check(beside ~= nil and off ~= nil, `{name}: places at the road and off it`)
		local function point(cell)
			if name == "phone" then
				tap(cell)
			else
				input.InputChanged:Fire(event(Enum.UserInputType.MouseMovement, pixel(ID, cell)), false)
			end
			frames(5)
		end
		press("KingdomBuild", "^/Panel/Cards/List/House$")
		for _, cell in { beside, corner } do -- a second tap on one place would build there
			point(cell)
			check(written("^Road access$") ~= nil, `{name}: the house says that it has road access`)
			check(written("[Aa]dd the road$") == nil, `{name}: and offers nothing`)
		end
		point(off)
		check(written("^No road access$") ~= nil, `{name}: off the road it says so`)
		check(written("[Aa]dd the road$") ~= nil, `{name}: and offers the missing piece`)
		serve() -- a tap on the house itself has built one
		local before = #server.Buildings
		if name == "phone" then
			press("KingdomBuild", "/Help$")
		else
			key("J")
		end
		frames(5)
		did = serve()
		check(count(did, "Paint") > 0 and count(did, "Build") == 0, `{name}: the key lays the road, and only that`)
		check(written("^Road access$") ~= nil, `{name}: now it has road access, still in hand`)
		press("KingdomBuild", "^/Panel/Hold/Place$")
		serve()
		same(#server.Buildings, before + 1, `{name}: and it is built`)
		local new = server.Buildings[#server.Buildings]
		check(Grid.Reach(server)[new.Id] ~= nil, `{name}: joined to the town`)
		same(new.Plot, off, `{name}: where it was shown`)
		calm()
	end
	phone()
end

-- The city view on open land: tiles open and close, a card never lies over its building, the line of problems leads from
-- one to the next, and fingers mean what they point at from low down as from high up.
local function playCity()
	local ID = "LeftShoulder"
	local CityLayout = Loader.Require("src/client/Ui/CityLayout.luau")
	local CityConfig = Loader.Require("src/shared/Config/CityConfig.luau")
	local function shown(path)
		return find("KingdomBuild", path) ~= nil
	end
	local function rectOf(path)
		for _, entry in Stub.Rects(gui:FindFirstChild("KingdomBuild").Root, Stub.ScreenSize.X, Stub.ScreenSize.Y) do
			if string.find(entry.Path, path) then
				return entry
			end
		end
		return nil
	end
	local function count(pattern)
		local sum = 0
		for _, entry in Stub.Rects(gui:FindFirstChild("KingdomBuild").Root, Stub.ScreenSize.X, Stub.ScreenSize.Y) do
			sum += if string.find(entry.Path, pattern) then 1 else 0
		end
		return sum
	end
	local function screen(w, h, kind)
		Stub.ScreenSize = Vector2.new(w, h)
		camera.ViewportSize = Stub.ScreenSize
		input.PreferredInput = Enum.PreferredInput[kind]
		preferred:Fire()
		frames(5)
	end
	local function tapAt(at)
		drag({ at, at })
	end
	-- The box of a building on the screen
	local function boxOf(building)
		local base = CityMath.Base(host, ID, 4)
		local fit = CityConfig[building.Kind].Fit
		local place = Grid.Stand(ID, building.Kind, building.Plot, building.Turn or 0)
		local low, high = nil, nil
		for corner = 0, 7 do
			local at = place
				+ Vector3.new(
						(if corner % 2 == 0 then -0.5 else 0.5) * (fit.W - 1),
						if corner >= 4 then fit.H * 0.85 else 0,
						(if corner // 2 % 2 == 0 then -0.5 else 0.5) * (fit.D - 1)
					)
					* GridConfig.Cell
			local seen = camera:WorldToScreenPoint(base * (at * 4))
			local point = Vector2.new(seen.X, seen.Y)
			low, high = if low then low:Min(point) else point, if high then high:Max(point) else point
		end
		return { X = low.X, Y = low.Y, W = high.X - low.X, H = high.Y - low.Y }
	end
	local server = States.Village()
	server.Request = { Id = 901, Kind = "FirstBakery", Progress = 0 }
	for index = 1, 3 do
		-- Three houses that no road reaches, and one more thing that is wrong
		States.Building(server, "House", ID, 13 + index * 4, 13, { Work = 0, Lacks = "Road" })
	end
	clock += 60
	screen(740, 360, "Touch")
	fire("TownState", server)
	frames(5)
	key("Backspace")
	key("Backspace")
	key("Backspace")
	clock += 1
	if not City.IsOpen() then
		City.GoOutside()
	end
	press("KingdomBuild", "^/Figure")
	press("KingdomBuild", `^/Panel/Map/{ID}$`)
	frames(60)
	same(City.Grid(), ID, "on the left shoulder")

	-- Nothing open: the camera looks at the middle of nearly all of the screen
	local layout = City.Layout()
	check(layout.City == true, "an open district fills the screen")
	check(rectOf("^/Panel$") == nil, "with no panel over it")
	check(rectOf("^/North$") ~= nil and shown("^/Undo$") and shown("^/Redo$"), "the small keys are at the edge")
	check(layout.Free.W * layout.Free.H > 740 * 360 * 0.65, "the free part is most of the screen")

	-- Tiles
	press("KingdomBuild", "^/Tools/Place$")
	check(shown("^/Panel/Cards/List/"), "Build opens the tiles")
	press("KingdomBuild", "^/Tools/Place$")
	check(not shown("^/Panel/"), "and closes them")
	press("KingdomBuild", "^/Tools/Place$")
	local empty = nil
	for row = 3, Grid.Of(ID).Rows - 2 do
		for column = 3, Grid.Of(ID).Columns - 2 do
			local cell = Grid.Cell(ID, column, row)
			local at = pixel(ID, cell)
			local fits = Grid.Fits(server, ID, "House", cell, 0)
			if fits and at.X > 200 and at.X < 600 and at.Y > 110 and at.Y < 200 then
				empty = empty or cell
			end
		end
	end
	check(empty ~= nil, "a free place in view")
	tapAt(pixel(ID, empty))
	check(not shown("^/Panel/"), "a tap on the empty land closes them too")
	press("KingdomBuild", "^/Panel/Cards/List/House$")
	check(
		not shown("^/Panel/Cards/") and shown("^/Panel/Hold/Place$"),
		"a thing in hand closes them: only the bar is left"
	)
	check(not shown("^/Tools/"), "and the tools make room for it")
	local bar = rectOf("^/Panel$")
	check(bar.H <= 60, `the bar is slim: {bar.H}`)
	frames(3)
	check(count("/Marks/Grid/Line$") > 5, "the grid shows around the thing in hand")
	press("KingdomBuild", "^/Panel/Hold/PutBack$")
	check(shown("^/Panel/Cards/List/House$"), "put back: the tiles it came from")
	frames(3)
	same(count("/Marks/Grid/Line$"), 0, "and no grid with empty hands")
	Camera.Zoom(3)
	frames(60)
	local afar = (pixel(ID, 2) - pixel(ID, 1)).Magnitude
	press("KingdomBuild", "^/Tools/Road$")
	same(City.Tool(), "Road", "a brush")
	frames(60)
	check((pixel(ID, 2) - pixel(ID, 1)).Magnitude > afar, "a finger with a brush sees the cells from nearer")
	check(shown("^/Panel/Paint/Brush1$") and shown("^/Tools/Place$"), "its bar leaves the tools there")
	press("KingdomBuild", "^/Tools/Road$")
	same(City.Tool(), nil, "pressed again it is put away")
	check(not shown("^/Panel/"), "and nothing is open")

	-- The request: folded, unfolded by a tap, followed by the next one
	press("KingdomBuild", "^/Header/Request$")
	check(rectOf("^/Header/ShowMe$") ~= nil, "a tap unfolds the request")
	tapAt(pixel(ID, empty))
	check(rectOf("^/Header/ShowMe$") == nil, "and a touch of the city folds it")
	press("KingdomBuild", "^/Header/Request$")
	press("KingdomBuild", "^/Header/Request$")
	check(shown("^/Panel/"), "followed, it opens what is needed")
	key("Backspace")
	key("Backspace")
	if not City.IsOpen() then
		clock += 1
		City.GoOutside()
		frames(60)
	end

	-- A card never covers its building, on any screen and from any side
	for _, size in
		{
			{ 740, 360, "Touch" },
			{ 740, 302, "Touch" },
			{ 568, 262, "Touch" },
			{ 390, 720, "Touch" },
			{ 1024, 740, "Touch" },
			{ 1400, 820, "KeyboardAndMouse" },
		}
	do
		screen(size[1], size[2], size[3])
		for _, building in server.Buildings do
			if building.Grid ~= ID then
				continue
			end
			for turn = 1, 3 do
				Camera.Orbit(turn * 65, if turn == 2 then 12 else -8)
				frames(60)
				City.ShowBuilding(building.Id)
				frames(60)
				-- Dragged right under its card
				local card, box = rectOf("^/Panel$"), boxOf(building)
				if card then
					drag({
						Vector2.new(box.X + box.W / 2, box.Y + box.H * 0.8),
						Vector2.new(card.X + card.W / 2, card.Y + card.H / 2),
					})
				end
				box = boxOf(building)
				local thrown = box.X + box.W < 0 or box.X > size[1] or box.Y + box.H < 0 or box.Y > size[2]
				frames(400)
				card, box = rectOf("^/Panel$"), boxOf(building)
				check(
					card ~= nil and shown("^/Panel/Building/"),
					`{size[1]}x{size[2]}: the {building.Kind}'s card is open`
				)
				check(
					card ~= nil and not CityLayout.Overlap(card, box),
					`{size[1]}x{size[2]} {turn}: the card lies over the {building.Kind}: {box.X} {box.Y} {box.W} {box.H}`
				)
				check(
					thrown -- by the finger, not by the card
						or box.X + box.W > 0 and box.X < size[1] and box.Y + box.H > 0 and box.Y < size[2],
					`{size[1]}x{size[2]} {turn}: and the {building.Kind} is in sight`
				)
				check(
					not card or card.W <= size[1] * 0.36 or card.H <= math.max(136, size[2] * 0.4) + 1,
					`{size[1]}x{size[2]}: the card is small`
				)
			end
		end
		key("Backspace")
	end
	screen(740, 360, "Touch")

	-- From low down, from high up, from every side: a tap on a wall means that building, and a brush paints the cell under it
	local full = server.Buildings
	local house = full[1]
	server.Buildings = { house } -- nothing stands before it
	fire("TownState", server)
	frames(5)
	City.ShowBuilding(house.Id)
	frames(60)
	key("Backspace")
	for _, pitch in { -60, 25, 60 } do
		Camera.Orbit(0, pitch)
		for _ = 1, 4 do
			Camera.Orbit(90, 0)
			frames(60)
			local base = CityMath.Base(host, ID, 4)
			local eye = base:PointToObjectSpace(camera.CFrame.Position) / 4
			local flat = eye - Grid.Place(ID, house.Plot)
			local angle = math.deg(math.asin(flat.Y / flat.Magnitude))
			local wall = roof(ID, house)
			tapAt(wall)
			check(shown("^/Panel/Building/"), `from {math.floor(angle)} degrees a tap on the wall opens the card`)
			if shown("^/Panel/") then
				key("Backspace")
			end
			-- The brush, on the free cell nearest to the middle of the view
			local best, bestCell = math.huge, nil
			for cell = 1, Grid.Count(ID) do
				local at = pixel(ID, cell)
				local far = (at - Vector2.new(369, 205)).Magnitude
				local ray = camera:ScreenPointToRay(at.X, at.Y)
				local hit = CityMath.Hit(
					ID,
					base:PointToObjectSpace(ray.Origin) / 4,
					base:VectorToObjectSpace(ray.Direction),
					false
				)
				if
					far < best
					and hit
					and CityMath.CellAt(ID, hit) == cell
					and Grid.CanPaint(server, ID, cell, "Road")
				then
					best, bestCell = far, cell
				end
			end
			if bestCell and best < 140 then
				press("KingdomBuild", "^/Tools/Road$")
				press("KingdomBuild", "^/Panel/Paint/Brush1$")
				tapAt(pixel(ID, bestCell))
				frames(20)
				local call = last("Paint")
				check(
					call ~= nil and call[1] == ID and table.find(call[2], bestCell) ~= nil,
					`from {math.floor(angle)} degrees the brush paints the cell under the finger`
				)
				press("KingdomBuild", "^/Undo$")
				frames(20)
				press("KingdomBuild", "^/Tools/Road$")
				clock += 3
				fire("TownState", server)
				frames(5)
			end
		end
	end

	server.Buildings = full
	clock += 3
	fire("TownState", server)
	frames(5)

	-- Check mode: one key for the three houses, which leads to one after the other
	Camera.Orbit(0, -20)
	press("KingdomBuild", "^/Check$")
	local function keyOf(text)
		for _, entry in Stub.Rects(gui:FindFirstChild("KingdomBuild").Root, 740, 360) do
			local name = string.match(entry.Path, "^/Panel/Check/(Problem%d)/")
			if name and entry.Object:IsA("TextLabel") and string.find(entry.Object.Text, text) then
				return name
			end
		end
		return nil
	end
	local houses = keyOf("^3 Houses\nNo road$")
	check(houses ~= nil, "three houses without a road share a key")
	if houses then
		local been = {}
		for _ = 1, 3 do
			press("KingdomBuild", `^/Panel/Check/{houses}$`)
			frames(60)
			table.insert(been, textOn("TownHud", "road") or "")
			check(City.IsOpen(), "it leads somewhere")
			if City.Grid() ~= ID then
				press("KingdomBuild", "^/Figure")
				press("KingdomBuild", `^/Panel/Map/{ID}$`)
				frames(30)
			end
			if not shown(`^/Panel/Check/{houses}$`) then
				key("Backspace")
			end
			check(keyOf("^3 Houses") ~= nil, "and the key stays for the next one")
		end
	end
	press("KingdomBuild", "^/Check$")
	key("Backspace")
	key("Backspace")
	if City.IsOpen() then
		clock += 1
		City.Toggle()
	end
	frames(40)

	-- Who is new sees the whole request at once, with its way
	local young = States.New()
	young.Request = { Id = 950, Kind = "FirstHouse", Progress = 0 }
	fire("TownState", young)
	frames(3)
	clock += 1
	City.GoOutside()
	frames(40)
	if not shown("^/Panel/Hold/") then
		check(rectOf("^/Header/ShowMe$") ~= nil, "a new player sees Show me")
		press("KingdomBuild", "^/Header/Request$")
		frames(40)
	end
	check(shown("^/Panel/Hold/Place$"), "the first request puts the house into the hand")
	check(rectOf("^/Marks/Hand$") ~= nil, "and the hand shows where to tap")
	key("Backspace")
	key("Backspace")
	clock += 1
	if City.IsOpen() then
		City.Toggle()
	end
	frames(40)
end

-- A way to a new part of the body: one step is done, then the next is in the hand by itself, up to where it is joined
local function playWay()
	local WayGap = Loader.Require("src/client/Ui/CityGap.luau")
	local town = States.New()
	town.Open.Skull, town.Open.Crown = true, true
	town.Request = { Id = 960, Kind = "ReachCrown", Progress = 0 }
	fire("TownState", town)
	frames(3)
	clock += 1
	City.ShowRequest()
	frames(45)
	local places = {}
	for _ = 1, 8 do
		local goal = Words.Goal(town, Requests.ReachCrown)
		if goal == nil or goal.Cells == nil then
			break
		end
		table.insert(places, City.Grid())
		same(City.Tool(), goal.Tool, "what comes next is in the hand")
		same(City.Grid(), goal.Grid, "where it has to be done")
		town = table.clone(town)
		town.Land = table.clone(town.Land)
		local land = table.clone(town.Land[goal.Grid])
		for _, cell in WayGap.Way(town, "Crown").Cells do -- those that are marked already as well
			land.Cells = Grid.Set(land.Cells, cell, Grid.Leaves(goal.Tool, goal.Grid))
		end
		town.Land[goal.Grid] = land
		fire("TownState", town)
		frames(45)
	end
	same(table.concat(places, " "), "Chest Skull", "first a tunnel in the chest, then one in the skull")
	check(Grid.Reached(town).Crown == true, "and the crown is joined")
	key("Backspace")
	key("Backspace")
	clock += 1
	if City.IsOpen() then
		City.Toggle()
	end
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
	same(find("TownMarker", "^/Chest$"), nil, "nothing floats on the golem")
	check(find("TownHud", "^/Inside$") ~= nil, "the key that leads inside is there")
	check(find("TownHud", "^/Outside$") ~= nil, "and the one that leads outside")
	press("TownHud", "^/Outside$")
	same(City.Grid(), "LeftShoulder", "outside is open from the first minute")
	frames(5)
	same(find("KingdomBuild", "^/Panel/"), nil, "the city fills the screen, with nothing open over it")
	openTiles()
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
	-- Rock that touches no room: it is marked all the same, but nobody can get there, and the player hears it at once
	do
		same(textOn("TownHud", "^Nobody can get to"), nil, "strokes at the edge of a cave need no word")
		if controllers.TownStore.Mine().Marks then
			press("KingdomBuild", "^/Panel/Paint/Stop$")
		end
		fire("TownChange", 1, { Marks = { Chest = sent({}) } })
		frames(20)
		same(controllers.TownStore.Mine().Marks, nil, "nothing is marked")
		same(select(2, stuckOn("Chest", {})), 0, "and there are no signs")
		local land = controllers.TownStore.Mine().Land.Chest.Cells
		local shape = Grid.Of("Chest")
		local far = nil
		-- The brush is two cells wide and high: those four and all around them are rock
		for row = 2, shape.Rows - 2 do
			for column = 2, shape.Columns - 2 do
				local alone = true
				for y = row - 1, row + 2 do
					for x = column - 1, column + 2 do
						local cell = Grid.Cell("Chest", x, y)
						local painted = x >= column and x <= column + 1 and y >= row and y <= row + 1
						alone = alone and string.sub(land, cell, cell) == "0" and (inView("Chest", cell) or not painted)
					end
				end
				if alone and far == nil then
					far = Grid.Cell("Chest", column, row)
				end
			end
		end
		check(far ~= nil, "rock in view that is far from every room")
		local before = #calls
		drag({ pixel("Chest", far), pixel("Chest", far) + Vector2.new(1, 0) })
		local paint = last("Paint")
		check(#calls > before and paint[3] == "Dig", "a stroke far from any room is sent as ever")
		local marked = table.clone(controllers.TownStore.Mine().Marks.Chest)
		check(table.find(marked, far) ~= nil, "and marked")
		same(chalked("Chest"), table.concat(marked, " "), "the picture chalks it as ever")
		local told = textOn("TownHud", "^Nobody can get to")
		local words = if #marked == 1 then "this square" else `these {#marked} squares`
		same(told, `Nobody can get to {words} yet. Dig a way from a room.`, "the player is told at once")
		same(textOn("KingdomBuild", "^Nobody can get to"), told, "and the panel says the same")
		frames(2)
		local on, all = stuckOn("Chest", marked)
		same(on, #marked, "every one of them wears its sign")
		same(all, #marked, "and nothing else does")
		-- One at the edge besides: that one is dug, the others still wait for a way
		local near = edgeInView()[1]
		drag({ pixel("Chest", near), pixel("Chest", near) + Vector2.new(1, 0) })
		local both = controllers.TownStore.Mine().Marks.Chest
		local text = textOn("KingdomBuild", "Nobody can get to")
		check(
			text ~= nil and string.find(text, `left, about .+%. Nobody can get to {#marked} more yet%.$`) ~= nil,
			`with some in reach the panel says both: {text}`
		)
		same(
			#both - #marked,
			select(2, string.gsub(text or "", "^(%d+) square", "%1")) and tonumber(string.match(text or "", "^(%d+)")),
			"and counts only those for the time"
		)
		frames(2)
		on, all = stuckOn("Chest", marked)
		check(on == #marked and all == #marked, `the signs stay on the far ones only: {on} of {all}`)
		press("KingdomBuild", "^/Panel/Paint/Stop$")
		frames(2)
		same(select(2, stuckOn("Chest", {})), 0, "no marks, no signs")
		fire("TownChange", 1, { Marks = { Chest = sent({}) } })
		frames(20)
	end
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
		if Grid.Of(id).Pack then
			continue -- the older map has no keys for the shelves; that of the caverns has (tests/ui_run.luau)
		end
		press("KingdomBuild", "^/Figure")
		press("KingdomBuild", `^/Panel/Map/{id}$`)
		same(City.Grid(), id, "the little golem leads there")
		frames(45)
		-- A cave is seen from the front, and every cell in view can be hit. An open district is a city seen aslant: a
		-- hill hides the ground right behind it, and far cells are narrower than near ones. So there the cells around
		-- the middle of the view count for the width, and what a hill hides must come round when the view is turned.
		local deck = Grid.Of(id).Kind == "Deck"
		if deck then
			-- It opens wide, to see the city; with something in hand it comes near enough for a finger
			Camera.SetPainting(false)
			Camera.Zoom(2)
			frames(60)
			local before = (pixel(id, 2) - pixel(id, 1)).Magnitude
			Camera.SetPainting(true, true)
			frames(60)
			check((pixel(id, 2) - pixel(id, 1)).Magnitude > before, `the view of {id} comes nearer for a finger`)
			Camera.SetPainting(false)
		end
		local room = City.Layout().Free
		local middle = Vector2.new(room.X + room.W / 2, room.Y + room.H / 2)
		local wrong, seen, least, leastOnHill, hidden = 0, 0, math.huge, math.huge, {}
		-- On terraces the next one down is much further from the eye: the one in the middle of the view counts
		local terrace = 0
		if deck then
			local ray = camera:ScreenPointToRay(middle.X, middle.Y)
			local base = CityMath.Base(host, id, 4)
			local under = CityMath.Hit(
				id,
				base:PointToObjectSpace(ray.Origin) / 4,
				base:VectorToObjectSpace(ray.Direction),
				false
			)
			local cell = under and CityMath.CellAt(id, under)
			check(cell ~= nil, `the middle of the view lies on {id}`)
			terrace = if cell then Grid.Shelf(id, select(2, Grid.At(id, cell))) else 0
		end
		local function hitAt(cell)
			local at = pixel(id, cell)
			local ray = camera:ScreenPointToRay(at.X, at.Y)
			local base = CityMath.Base(host, id, 4)
			local from = base:PointToObjectSpace(ray.Origin) / 4
			local hit = CityMath.Hit(id, from, base:VectorToObjectSpace(ray.Direction), false)
			return if hit then CityMath.CellAt(id, hit) else nil
		end
		for cell = 1, Grid.Count(id) do
			if inView(id, cell) then
				seen += 1
				local at = pixel(id, cell)
				local hit = hitAt(cell)
				if hit ~= cell then
					local eye = CityMath.Base(host, id, 4):PointToObjectSpace(camera.CFrame.Position) / 4
					local nearer = hit
						and (Grid.Place(id, hit) - eye).Magnitude < (Grid.Place(id, cell) - eye).Magnitude
					local behind = nearer and (Grid.OnHill(id, hit) or Grid.Place(id, hit).Y > Grid.Place(id, cell).Y)
					-- Or the cell lies on the very rim of its hill as the eye sees it, and its middle is the last of it
					if deck and (behind or Grid.OnHill(id, cell)) then
						table.insert(hidden, cell)
					else
						wrong += 1
					end
				end
				local column = Grid.At(id, cell)
				local _, row = Grid.At(id, cell)
				local near = not deck or ((at - middle).Magnitude < room.H * 0.3 and Grid.Shelf(id, row) == terrace)
				if column > 1 and near then
					local wide = (at - pixel(id, cell - 1)).Magnitude
					if deck and row > 1 then
						-- Turned, a cell is as wide as its longer side looks
						wide = math.max(wide, (at - pixel(id, cell - Grid.Of(id).Columns)).Magnitude)
					end
					-- The level ring behind a peak is seen as flat as a slope
					if Grid.OnHill(id, cell) or Grid.OnHill(id, cell - 1) or GridConfig.Mountains[id] then
						leastOnHill = math.min(leastOnHill, wide)
					else
						least = math.min(least, wide)
					end
				end
			end
		end
		print(
			`  {id}: {seen} of {Grid.Count(id)} cells in view on a phone, {math.floor(least)} px wide at least`
				.. (if deck then ` around the middle, {#hidden} behind a hill` else "")
		)
		same(wrong, 0, `cells of {id} a finger would miss`)
		if deck then
			-- A mountain with a castle on its peak hides more of its far side
			local most = if GridConfig.Mountains[id] then 0.3 else 0.2
			check(#hidden < seen * most, `a hill hides few cells of {id}: {#hidden} of {seen}`)
			-- Turned round, each of them can be hit
			local turns = 0
			for index = 1, #hidden, math.max(1, #hidden // 4) do
				local cell, found = hidden[index], false
				for _ = 1, 8 do
					if hitAt(cell) == cell and inView(id, cell) then
						found = true
						break
					end
					key("E")
					turns += 1
					frames(25)
					Camera.Show(CityMath.FromMiddle(id, cell))
					frames(25)
				end
				check(found, `cell {cell} of {id} behind a hill comes round when the view is turned`)
			end
			if turns % 8 ~= 0 then
				for _ = 1, 8 - turns % 8 do
					key("E")
				end
				frames(40)
			end
		end
		-- Every corner can be brought into view
		local info = Grid.Of(id)
		local corners = { { 1, 1 }, { info.Columns, 1 }, { 1, info.Rows }, { info.Columns, info.Rows } }
		for _, corner in corners do
			local cell = Grid.Cell(id, corner[1], corner[2])
			for _ = 1, 12 do
				local room = City.Layout().Free
				local way = Vector2.new(room.X + room.W / 2, room.Y + room.H / 2) - pixel(id, cell)
				if deck then
					-- Seen aslant, a far corner may lie behind the eye, where no finger points: the view is led there
					Camera.Show(CityMath.FromMiddle(id, cell))
				else
					Camera.Pan(way)
				end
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
	-- On open land Q and E turn the city view; the square brackets go from district to district everywhere
	local start = City.Grid()
	same(Grid.Of(start).Kind, "Deck", "the last district is an open one")
	Camera.Orbit(10 - Camera.Yaw() % 45, 0) -- ten degrees past one of the eight headings
	local yawBefore = Camera.Yaw()
	local function turned()
		return math.round((Camera.Yaw() - yawBefore) * 1000) / 1000
	end
	key("E")
	same(City.Grid(), start, "E stays in an open district")
	same(turned(), 35, "and turns the view to the next of the eight headings")
	key("E")
	same(turned(), 80, "E again turns it 45 degrees on")
	key("Q")
	key("Q")
	same(turned(), -10, "Q turns it back, and on the other way")
	Camera.Orbit(100, 0)
	key("N")
	same(math.round(Camera.Yaw() - CityUiConfig.Orbit.North[start]) % 360, 0, "N turns it to north")
	frames(40)
	key("RightBracket")
	check(City.Grid() ~= start, "] goes on")
	key("LeftBracket")
	same(City.Grid(), start, "[ goes back")
	press("KingdomBuild", "^/Figure")
	press("KingdomBuild", "^/Panel/Map/Chest$")
	key("E")
	check(City.Grid() ~= "Chest", "in a cave E goes on")
	key("LeftBracket")
	same(City.Grid(), "Chest", "and [ goes back")
	press("KingdomBuild", "^/Figure")
	press("KingdomBuild", `^/Panel/Map/{start}$`)
	frames(30)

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
	playOffer()
	playUndo()
	playGap()
	playEntrances()
	playPlans()
	City.Toggle()
	frames(60)
	check(not City.IsOpen(), "building ends")
	playWay()
	playCity()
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
