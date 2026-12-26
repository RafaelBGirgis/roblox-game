-- The city view as a player sees it: the real controllers play (the harness of tests/ui_play.luau) and open a rich
-- town; for each picture this writes down the screens with their marks, and exactly where the camera stands.
--   sh tests/preview/cityview.sh /tmp/cv [name...]     does everything and leaves /tmp/cv/<name>.png
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Stub = require("../ui_stub")
local State = require("../ui_state")
local dump = require("./ui_dump")(Stub)
local out = process.args[1] or "/tmp/cv"
local only = { table.unpack(process.args, 2) }
local Loader, Vector2 = Stub.Loader, roblox.Vector2

local Play = require("../play_stage")
local City, frames, Enum = Play.City, Play.Frames, Play.Enum

local Grid = Loader.Require("src/shared/Grid.luau")
local CityMath = Loader.Require("src/client/Ui/CityMath.luau")
local CityCamera = Loader.Require("src/client/Ui/CityCamera.luau")
local ScreenOf = Loader.Require("src/client/Ui/Screen.luau")
local SCALE = 4 -- BodyScale of the harness's golem

local ghost = nil
function Play.Renderer.Ghost(_, kind, grid, plot, turn, good)
	ghost = { kind = kind, grid = grid, plot = plot, turn = turn, good = good }
end
function Play.Renderer.ClearGhost()
	ghost = nil
end

-- The same town as the scene "city" of land.luau, with goods in its stores and a wish that is not finished
local town, freed = require("./city_town")(Loader)
town.TownId = 1
local rich = State(Loader).Kingdom()
for _, key in { "Goods", "Limits", "Rates", "Coins", "CoinsPerMinute", "People", "Homes", "Workers", "Needs", "Mood" } do
	town[key] = rich[key]
end
town.MostPeople = math.max(town.MostPeople or 0, rich.MostPeople)
town.Request = { Id = 77, Kind = "FirstBakery", Progress = 0.4 }

local SCREENS = {
	phone = { Vector2.new(844, 390), "Touch" },
	upright = { Vector2.new(390, 844), "Touch" },
	computer = { Vector2.new(1440, 900), "KeyboardAndMouse" },
}
local function setScreen(name)
	local screen = SCREENS[name]
	Stub.ScreenSize, Play.Camera.ViewportSize = screen[1], screen[1]
	Play.Input.PreferredInput = Enum.PreferredInput[screen[2]]
	for _, gui in Play.Gui:GetChildren() do
		gui:GetPropertyChangedSignal("AbsoluteSize"):Fire()
	end
	Play.Preferred:Fire()
	frames(2)
end

-- The middle of all the buildings of a grid, as a cell; and the building of a kind that is nearest to it
local function nearest(grid, kind)
	local from = Grid.Place(grid, CityMath.Home(town, grid))
	local best, least = nil, math.huge
	for _, building in town.Buildings do
		if building.Grid == grid and building.Kind == kind then
			local far = (Grid.Place(grid, building.Plot) - from).Magnitude
			if far < least then
				best, least = building, far
			end
		end
	end
	return assert(best, `no {kind} on {grid}`)
end

local function tap(path)
	local button = Play.Find("KingdomBuild", path)
	if button then
		Stub.Tap(button)
		frames(2)
	end
	return button ~= nil
end

-- What each picture shows. The town is open on its grid, seen as it opens, with nothing in hand.
local ON = "LeftShoulder"
-- A place near the middle of town that no road touches, with a few squares of road missing
local function offRoad(grid, kind)
	local Gap = Loader.Require("src/client/Ui/CityGap.luau")
	local from = Grid.Place(grid, freed[grid])
	local best, least = nil, math.huge
	for cell = 1, Grid.Count(grid) do
		local far = (Grid.Place(grid, cell) - from).Magnitude
		if far < least and Grid.Fits(town, grid, kind, cell, 0) then
			local there = { Id = 0, Grid = grid, Kind = kind, Plot = cell, Turn = 0 }
			if #Grid.Access(town, grid, kind, cell, 0) == 0 and Gap.Missing(town, there, 3) then
				best, least = cell, far
			end
		end
	end
	return assert(best, "every place is at a road")
end
local function hold(kind, off)
	return function(grid)
		local goal = if off then offRoad(grid, kind) else freed[grid]
		assert(tap(`/Cards/List/{kind}$`), `no card for a {kind}`)
		frames(3)
		assert(ghost, `no {kind} in the hand`)
		CityCamera.LookAt(goal, true)
		frames(60)
		-- A finger taps where it goes, a mouse only points there
		local at = Play.Pixel(grid, goal)
		if Play.Input.PreferredInput == Enum.PreferredInput.Touch then
			local finger = Play.Event(Enum.UserInputType.Touch, at)
			Play.Input.InputBegan:Fire(finger, false)
			frames(1)
			finger.UserInputState = Enum.UserInputState.End
			Play.Input.InputEnded:Fire(finger, false)
		else
			Play.Input.InputChanged:Fire(Play.Event(Enum.UserInputType.MouseMovement, at), false)
		end
	end
end
local function card(kind)
	return function(grid)
		City.ShowBuilding(nearest(grid, kind).Id)
	end
end
local function street(kind, yaw)
	return function(grid)
		CityCamera.LookAt(nearest(grid, kind).Plot)
		Play.Controllers.CameraController.Zoom(1e-6)
		Play.Controllers.CameraController.Orbit(yaw, 0)
	end
end
local SHOTS = {
	{ "phone", "phone", ON, function() end },
	{ "phone_cards", "phone", ON, function() end, true },
	{ "phone_house", "phone", ON, hold("House"), true },
	{ "phone_offroad", "phone", ON, hold("House", true), true },
	{ "computer_offroad", "computer", ON, hold("House", true), true },
	{ "phone_card", "phone", ON, card("Market") },
	{ "phone_street", "phone", ON, street("Market", 0) },
	{ "upright", "upright", ON, function() end },
	{ "upright_card", "upright", ON, card("Market") },
	{ "computer", "computer", "Crown", function() end },
	{ "computer_shoulder", "computer", ON, function() end },
	{ "computer_house", "computer", ON, hold("House"), true },
	-- The shelves in packed rock, with FULL=1
	{ "phone_cliff", "phone", "LeftCliff1", function() end },
	{ "phone_cliff2", "phone", "LeftCliff2", hold("House"), true },
	{ "phone_cliff_street", "phone", "LeftCliff2", street("House", 0) },
	{ "computer_cliff", "computer", "BackCliff1", function() end },
	{ "computer_cliff2", "computer", "BackCliff2", function() end },
	{ "computer_cliff3", "computer", "RightCliff3", function() end },
	{
		"phone_map",
		"phone",
		"LeftCliff3",
		function()
			tap("^/Figure$")
		end,
	},
	{
		"upright_map",
		"upright",
		"BackCliff3",
		function()
			tap("^/Figure$")
		end,
	},
}

-- The room for cards: open or put away, in whatever way this version of the screens has
local function cards(open)
	if (Play.Find("KingdomBuild", "/Cards/List/") ~= nil) ~= open then
		tap("^/Tools/Place$")
	end
end

local screens, views = {}, {}
Play.Fire("TownState", town)
frames(4)
for _, entry in SHOTS do
	local name, screen, grid, act, open = table.unpack(entry, 1, 5)
	local shelf = string.find(grid, "Cliff") ~= nil
	if #only > 0 and not table.find(only, name) or (shelf and not town.Open[grid]) then
		continue
	end
	setScreen(screen)
	if City.IsOpen() then
		City.Toggle()
		frames(60)
	end
	City.GoOutside()
	frames(3)
	-- By way of another part, so that the view opens as new
	for _, part in { if grid == "Crown" then ON else "Crown", grid } do
		tap("^/Figure$")
		local first = string.gsub(part, "(Cliff)%d", "%11")
		if not tap(`/Map/{part}$`) then
			tap(`/{first}/{part}$`) -- the golem cut open: a cave or a cliff, and its floors
		end
		frames(4)
	end
	assert(City.Grid() == grid, `{City.Grid()} is open instead of {grid}`)
	cards(open == true)
	act(grid)
	frames(150)

	local size = SCREENS[screen][1]
	local base = CityMath.Base(Play.Host, grid, SCALE)
	local seen = base:ToObjectSpace(Play.Camera.CFrame)
	seen = seen.Rotation + seen.Position / SCALE
	views[name] = {
		grid = grid,
		camera = { seen:GetComponents() },
		fov = Play.Camera.FieldOfView,
		width = size.X,
		height = size.Y,
		near = (Play.Camera.CFrame.Position - Play.Camera.Focus.Position).Magnitude / SCALE,
		ghost = ghost,
	}
	local scale = ScreenOf.ScaleFor(size.X, size.Y)
	-- All screens that are shown, one over the other
	local roots = {}
	for _, gui in Play.Gui:GetChildren() do
		local root = gui:FindFirstChild("Root")
		if root and root.Visible and gui.Enabled ~= false then
			table.insert(roots, { Order = gui.DisplayOrder, Root = root })
		end
	end
	table.sort(roots, function(a, b)
		return a.Order < b.Order
	end)
	local all = {
		kids = {},
		n = "Screens",
		c = "Frame",
		s = { 1, 0, 1, 0 },
		p = { 0, 0, 0, 0 },
		a = { 0, 0 },
		z = 1,
		r = 0,
		o = 0,
	}
	for index, entry2 in roots do
		local node = dump(entry2.Root)
		node.s, node.p, node.a, node.z = { 1, 0, 1, 0 }, { 0, 0, 0, 0 }, { 0, 0 }, index
		table.insert(all.kids, node)
	end
	table.insert(screens, {
		name = name,
		w = size.X,
		h = size.Y,
		scale = scale,
		root = all,
		picture = `{out}/work/city_{name}.png`,
	})
	print(`{name}: {grid}, {math.round(views[name].near * 100) / 100} body units away`)
end
fs.writeDir(out .. "/work")
fs.writeFile(out .. "/work/shots.json", serde.encode("json", views))
fs.writeFile(out .. "/work/ui.json", serde.encode("json", screens))
process.exit(0)
