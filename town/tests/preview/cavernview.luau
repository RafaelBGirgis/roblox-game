-- Planning in a cavern as a player sees it: the real controllers (the harness of tests/inside_play.luau) open the kingdom of
-- cavern.luau with the hero inside, and take the round brush over the rock. For each picture this adds where the camera
-- stands to cavern.luau's shots.json and writes down the screens with their marks.
--   sh tests/preview/cavernview.sh /tmp/cavern [name...]     does everything and leaves /tmp/cavern/<name>.png
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local out = process.args[1] or "/tmp/cavern"
local only = { table.unpack(process.args, 2) }
local Vector2, Vector3 = roblox.Vector2, roblox.Vector3

-- Everything of inside_play.luau up to where the hero stands in the cavern
local modules = {
	["@lune/fs"] = fs,
	["@lune/luau"] = luau,
	["@lune/process"] = process,
	["@lune/roblox"] = roblox,
	["@lune/serde"] = serde,
	["@lune/task"] = require("@lune/task"),
	["./ui_stub"] = require("../ui_stub"),
	["./ui_state"] = require("../ui_state"),
	["./roblox_loader"] = require("../roblox_loader"),
}
local source = fs.readFile("tests/inside_play.luau")
local ends =
	assert(string.find(source, "\n\t-- 3. The light under the stone", 1, true), "inside_play.luau has no part 3")
local Play = luau.load(
	string.sub(source, 1, ends)
		.. "\treturn { Stub = Stub, City = City, Camera = Camera, Eye = camera, Fire = fire, Frames = frames, Gui = gui,"
		.. " Services = services, Enum = Enum, Origin = origin, Loader = Loader, Stage = stage }\nend\nreturn play()",
	{
		debugName = "inside_play",
		environment = setmetatable({
			require = function(path)
				return modules[path] or error(`inside_play.luau asks for {path}: add it to cavernview.luau`)
			end,
		}, { __index = getfenv() }),
		injectGlobals = true,
	}
)()
local Stub, City, Enum, frames, Loader = Play.Stub, Play.City, Play.Enum, Play.Frames, Play.Loader
local dump = require("./ui_dump")(Stub)
local Body = Loader.Require("src/shared/Body.luau")
local Inside = Loader.Require("src/shared/Inside.luau")
local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local CavernStyle = Loader.Require("src/shared/Config/CavernStyle.luau")
local ScreenOf = Loader.Require("src/client/Ui/Screen.luau")
local input = Play.Services.UserInputService

local town = luau.load(fs.readFile(out .. "/state.luau"))()
town.TownId = 1
local rich = require("../ui_state")(Loader).Kingdom()
for _, key in { "Goods", "Limits", "Rates", "Coins", "CoinsPerMinute", "People", "Homes", "Workers", "Needs", "Mood" } do
	town[key] = rich[key]
end
town.MostPeople = math.max(town.MostPeople or 0, rich.MostPeople)
local tall = luau.load(fs.readFile(out .. "/tall.luau"))()
for key, value in town do
	if key ~= "Land" and key ~= "Open" and key ~= "Buildings" and key ~= "Carving" and key ~= "Raising" then
		tall[key] = value
	end
end
Play.Fire("TownState", town)
frames(10)

local SCREENS = {
	phone = { Vector2.new(844, 390), "Touch" },
	upright = { Vector2.new(390, 844), "Touch" },
	computer = { Vector2.new(1440, 900), "KeyboardAndMouse" },
}
local function setScreen(name)
	local screen = SCREENS[name]
	Stub.ScreenSize, Play.Eye.ViewportSize = screen[1], screen[1]
	input.PreferredInput = Enum.PreferredInput[screen[2]]
	for _, each in Play.Gui:GetChildren() do
		each:GetPropertyChangedSignal("AbsoluteSize"):Fire()
	end
	frames(3)
end

-- Where a place in cells is on the screen: on the floor, or on the top of the rock
local columns = GridConfig.Grids.Chest.Columns
local function pixel(column, row, rock)
	local id = City.Grid()
	local a, b, c = Inside.Place(id, 1), Inside.Place(id, 2), Inside.Place(id, columns + 1)
	local place = a + (b - a) * (column - 1) + (c - a) * (row - 1)
	if rock then
		place += Vector3.yAxis * (CavernStyle.WallHigh + CavernStyle.Mark.Over) * GridConfig.Cell * Body.Scale(
			Play.Stage
		)
	end
	local at = Play.Eye:WorldToScreenPoint(Play.Origin + place)
	return Vector3.new(at.X, at.Y, 0)
end

-- A stroke that is still being drawn
local held = nil
local function drag(places, rock)
	local touch = input.PreferredInput == Enum.PreferredInput.Touch
	local at = pixel(places[1][1], places[1][2], rock)
	held = {
		UserInputType = if touch then Enum.UserInputType.Touch else Enum.UserInputType.MouseButton1,
		KeyCode = Enum.KeyCode.World95,
		Position = at,
		Delta = Vector3.zero,
		UserInputState = Enum.UserInputState.Begin,
	}
	input.InputBegan:Fire(held, false)
	frames(2)
	for index = 2, #places do
		held.Position = pixel(places[index][1], places[index][2], rock)
		held.UserInputState = Enum.UserInputState.Change
		input.InputChanged:Fire(
			if touch
				then held
				else {
					UserInputType = Enum.UserInputType.MouseMovement,
					KeyCode = held.KeyCode,
					Position = held.Position,
					Delta = Vector3.zero,
					UserInputState = Enum.UserInputState.Change,
				},
			false
		)
		frames(2)
	end
end

local CityCamera = Loader.Require("src/client/Ui/CityCamera.luau")
local function brush(tool, places, rock)
	return function()
		local middle = places[math.ceil(#places / 2)]
		CityCamera.LookAt((math.floor(middle[2]) - 1) * columns + math.floor(middle[1]))
		local key = nil
		for _, entry in Stub.Rects(Play.Gui:FindFirstChild("KingdomBuild").Root, Stub.ScreenSize.X, Stub.ScreenSize.Y) do
			key = if entry.Path == `/Tools/{tool}` then entry.Object else key
		end
		if City.Tool() ~= tool then
			Stub.Tap(assert(key, `no key for {tool}`))
		end
		frames(90)
		if tool == "Floor" then
			for _, entry in
				Stub.Rects(Play.Gui:FindFirstChild("KingdomBuild").Root, Stub.ScreenSize.X, Stub.ScreenSize.Y)
			do
				if entry.Path == "/Panel/Paint/BrushBox" then
					Stub.Tap(entry.Object)
				end
			end
			frames(3)
		end
		drag(places, rock)
	end
end
local Strokes = require("./cavern_city").Strokes
local EAST, HALL = Strokes.Dig, Strokes.Raise
-- A house in the hand, over free ground and over the rock
local function hold(column, row, rock)
	return function()
		local function key(path)
			for _, entry in
				Stub.Rects(Play.Gui:FindFirstChild("KingdomBuild").Root, Stub.ScreenSize.X, Stub.ScreenSize.Y)
			do
				if string.find(entry.Path, path) and entry.Object:IsA("TextButton") then
					return entry.Object
				end
			end
			return nil
		end
		if key("/Cards/List/House$") == nil then
			Stub.Tap(assert(key("^/Tools/Place$"), "no key to build"))
			frames(3)
		end
		Stub.Tap(assert(key("/Cards/List/House$"), "no card for a house"))
		CityCamera.LookAt((row - 1) * columns + column)
		frames(90)
		local at = pixel(column, row, rock)
		input.InputChanged:Fire({
			UserInputType = Enum.UserInputType.MouseMovement,
			KeyCode = Enum.KeyCode.World95,
			Position = at,
			Delta = Vector3.zero,
			UserInputState = Enum.UserInputState.Change,
		}, false)
		frames(5)
	end
end
-- On the second floor of the other kingdom: floor in the hand, or the golem cut open
local LAID = Strokes.Floor
local function button(path)
	for _, entry in Stub.Rects(Play.Gui:FindFirstChild("KingdomBuild").Root, Stub.ScreenSize.X, Stub.ScreenSize.Y) do
		if entry.Object:IsA("TextButton") and string.find(entry.Path, path) then
			return entry.Object
		end
	end
	return error(`no key {path}`)
end
local function upstairs(act)
	return function()
		Stub.Tap(button("^/Floors/Floor2$"))
		frames(90)
		assert(City.Grid() == "Chest2", "the key leads up")
		act()
	end
end
local function cutOpen()
	Stub.Tap(button("^/Figure$"))
	frames(5)
end
local SHOTS = {
	{ "cavern_house", "computer", hold(35, 28, false) },
	{ "cavern_house_rock", "computer", hold(29, 36, true) },
	{ "cavern_plan", "computer", function() end },
	{ "cavern_dig", "computer", brush("Dig", EAST, true) },
	{ "cavern_raise", "computer", brush("Raise", HALL, false), true },
	{ "cavern_phone_dig", "phone", brush("Dig", EAST, true) },
	{ "cavern_phone_raise", "phone", brush("Raise", HALL, false), true },
	{ "cavern_upright_dig", "upright", brush("Dig", EAST, true) },
	{ "floors_lay", "computer", upstairs(brush("Floor", LAID, false)), Storey = "Chest2" },
	{ "floors_map", "computer", upstairs(cutOpen), Storey = "Chest2" },
	{ "floors_phone", "phone", upstairs(brush("Floor", LAID, false)), Storey = "Chest2" },
	{ "floors_upright", "upright", upstairs(function() end), Storey = "Chest2" },
}

local shots = serde.decode("json", fs.readFile(out .. "/shots.json"))
local screens = {}
for _, entry in SHOTS do
	local name, screen, act, ceilings = table.unpack(entry, 1, 4)
	if #only > 0 and not table.find(only, name) then
		continue
	end
	Play.Fire("TownState", if entry.Storey then tall else town)
	frames(5)
	setScreen(screen)
	City.GoOutside()
	frames(90)
	assert(City.IsOpen() and City.Grid() == "Chest", `{name}: {City.Grid()} is open`)
	act()
	local size = SCREENS[screen][1]
	local eye = Play.Eye.CFrame.Position - Play.Origin
	local look = eye + Play.Eye.CFrame.LookVector * 50
	shots[name] = {
		scene = if entry.Storey then "storey-above" else "cavern",
		eye = { eye.X, eye.Y, eye.Z },
		look = { look.X, look.Y, look.Z },
		fov = Play.Eye.FieldOfView,
		ceilings = ceilings == true,
		width = if size.X > 1000 then size.X else size.X * 2,
		height = if size.X > 1000 then size.Y else size.Y * 2,
	}
	local roots = {}
	for _, each in Play.Gui:GetChildren() do
		local root = each:FindFirstChild("Root")
		local said = root and root:FindFirstChild("Toasts")
		if said then
			said.Visible = false -- no server answers here, so the game would say that the strokes were lost
		end
		if root and root.Visible and each.Enabled ~= false then
			table.insert(roots, { Order = each.DisplayOrder, Root = root })
		end
	end
	table.sort(roots, function(a, b)
		return a.Order < b.Order
	end)
	local all = { kids = {}, n = "Screens", c = "Frame", s = { 1, 0, 1, 0 }, p = { 0, 0, 0, 0 }, a = { 0, 0 } }
	all.z, all.r, all.o = 1, 0, 0
	for index, each in roots do
		local node = dump(each.Root)
		node.s, node.p, node.a, node.z = { 1, 0, 1, 0 }, { 0, 0, 0, 0 }, { 0, 0 }, index
		table.insert(all.kids, node)
	end
	table.insert(screens, {
		name = name,
		w = size.X,
		h = size.Y,
		scale = ScreenOf.ScaleFor(size.X, size.Y),
		root = all,
		picture = `{out}/p/{name}.jpg`,
	})
	print(`{name}: tool {City.Tool()}`)
	if held then
		held.UserInputState = Enum.UserInputState.End
		input.InputEnded:Fire(held, false)
		held = nil
		frames(3)
	end
	City.Toggle()
	frames(40)
end
fs.writeFile(out .. "/shots.json", serde.encode("json", shots))
fs.writeFile(out .. "/ui.json", serde.encode("json", screens))
process.exit(0)
