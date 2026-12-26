-- Floors above each other as a player uses them (STOREYS.md), without Roblox: the real screens and controllers on the hero's
-- stage (the harness of inside_play.luau), with the real rules answering. The key at the side asks for the second floor, the
-- view goes up there, floor is laid with the brush, a road and a house go on it, and the golem cut open leads from cave to
-- cave and floor to floor.
--   lune run tests/ui_floors.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local modules = {
	["@lune/fs"] = fs,
	["@lune/luau"] = luau,
	["@lune/process"] = { args = { "above" }, env = process.env, exit = process.exit },
	["@lune/roblox"] = roblox,
	["@lune/serde"] = require("@lune/serde"),
	["@lune/task"] = require("@lune/task"),
	["./pictures"] = require("./pictures"),
	["./ui_stub"] = require("./ui_stub"),
	["./ui_state"] = require("./ui_state"),
	["./roblox_loader"] = require("./roblox_loader"),
}
local Vector2, Vector3 = roblox.Vector2, roblox.Vector3
local source = fs.readFile("tests/inside_play.luau")
local ends =
	assert(string.find(source, "\n\tif not InsideConfig.OnFoot then", 1, true), "inside_play.luau is another now")
local Play = luau.load(
	string.sub(source, 1, ends)
		.. "\tfire('TownState', new)\n\tenter(new)\n"
		.. "\treturn { Stub = Stub, City = City, Eye = camera, Fire = fire, Frames = frames, Gui = gui, Services = services,"
		.. " Enum = Enum, Origin = origin, Loader = Loader, Stage = stage, Calls = function() return calls end }\nend\nreturn play()",
	{
		debugName = "inside_play",
		environment = setmetatable({
			require = function(path)
				return modules[path] or error(`inside_play.luau asks for {path}: add it to ui_floors.luau`)
			end,
		}, { __index = getfenv() }),
		injectGlobals = true,
	}
)()
local Stub, City, Enum, frames, Loader = Play.Stub, Play.City, Play.Enum, Play.Frames, Play.Loader
local Body = Loader.Require("src/shared/Body.luau")
local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local Grid = Loader.Require("src/shared/Grid.luau")
local Inside = Loader.Require("src/shared/Inside.luau")
local KingdomSim = Loader.Require("src/shared/Sim/KingdomSim.luau")
local input = Play.Services.UserInputService

local passed, failed = 0, 0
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
local function deep(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, each in value do
		copy[key] = deep(each)
	end
	return copy
end

-- The screens -------------------------------------------------------------------------------------------------------------

local function rects()
	return Stub.Rects(Play.Gui:FindFirstChild("KingdomBuild").Root, Stub.ScreenSize.X, Stub.ScreenSize.Y)
end
local function find(path)
	for _, entry in rects() do
		if entry.Object:IsA("TextButton") and string.find(entry.Path, path) then
			return entry
		end
	end
	return nil
end
local function press(path)
	local entry = find(path)
	check(entry ~= nil, `there is a key {path}`)
	if entry then
		Stub.Tap(entry.Object)
		frames(3)
	end
end
local function written(pattern)
	for _, entry in rects() do
		local object = entry.Object
		if (object:IsA("TextLabel") or object:IsA("TextButton")) and string.find(object.Text, pattern) then
			return object.Text
		end
	end
	return nil
end
local function setScreen(w, h, kind)
	Stub.ScreenSize = Vector2.new(w, h)
	Play.Eye.ViewportSize = Stub.ScreenSize
	input.PreferredInput = Enum.PreferredInput[kind]
	for _, each in Play.Gui:GetChildren() do
		each:GetPropertyChangedSignal("AbsoluteSize"):Fire()
	end
	frames(5)
end

-- The rules on the other side ------------------------------------------------------------------------------------------------

local server
local mark = 0
local function serve()
	frames(25)
	local calls = Play.Calls()
	local did, said = {}, nil
	for index = mark + 1, #calls do
		local call = calls[index]
		did[call.Name] = (did[call.Name] or 0) + 1
		local ok, why = nil, nil
		if call.Name == "Paint" then
			ok, why = KingdomSim.Paint(server, call[1], call[2], call[3])
		elseif call.Name == "OpenStorey" then
			ok, why = KingdomSim.OpenStorey(server, call[1])
		elseif call.Name == "Build" then
			ok, why = KingdomSim.Build(server, call[1], call[2], call[3], call[4])
		end
		said = why or said
	end
	mark = #calls
	Play.Fire("TownState", deep(server))
	frames(5)
	return did, said
end
local CALM = {
	Speed = 0,
	Impact = 0,
	Rain = 0,
	Sun = 0.9,
	Cold = 0,
	Submerged = 0,
	StillSeconds = 0,
	Night = false,
	Friend = false,
}
local function town(high)
	local state = KingdomSim.new(1, "Test")
	state.MostPeople = 60
	state.People.Settlers = 40
	for good in state.Goods do
		state.Goods[good], state.Limits[good] = 500, 1000
	end
	state.Coins = 5000
	if high then
		-- A hall to the west of the stairs, two ceilings high
		local wide = GridConfig.Grids.Chest.Columns
		local rock = string.split((string.gsub(state.Land.Chest.Rock, "[1-9]", "4")), "")
		for row = 10, 18 do
			for column = 12, 24 do
				state.Land.Chest.Cells = Grid.Set(state.Land.Chest.Cells, Grid.Cell("Chest", column, row), ".")
				local first = (row * 2 - 2) * wide * 2 + column * 2 - 1
				for _, nook in { first, first + 1, first + wide * 2, first + wide * 2 + 1 } do
					rock[nook] = "4"
				end
			end
		end
		state.Land.Chest.Rock = table.concat(rock)
	end
	return state
end

-- Where a cell is on the screen, and a finger or the mouse that goes there
local function pixel(id, cell)
	local at = Play.Eye:WorldToScreenPoint(Play.Origin + Inside.Place(id, cell))
	return Vector3.new(at.X, at.Y, 0)
end
local function stroke(id, cells)
	local touch = input.PreferredInput == Enum.PreferredInput.Touch
	local function event(kind, at, state)
		return {
			UserInputType = kind,
			KeyCode = Enum.KeyCode.World95,
			Position = at,
			Delta = Vector3.zero,
			UserInputState = state,
		}
	end
	local held = event(
		if touch then Enum.UserInputType.Touch else Enum.UserInputType.MouseButton1,
		pixel(id, cells[1]),
		Enum.UserInputState.Begin
	)
	if not touch then
		input.InputChanged:Fire(
			event(Enum.UserInputType.MouseMovement, held.Position, Enum.UserInputState.Change),
			false
		)
	end
	input.InputBegan:Fire(held, false)
	frames(2)
	for index = 2, #cells do
		held.Position = pixel(id, cells[index])
		held.UserInputState = Enum.UserInputState.Change
		input.InputChanged:Fire(
			if touch then held else event(Enum.UserInputType.MouseMovement, held.Position, Enum.UserInputState.Change),
			false
		)
		frames(2)
	end
	held.UserInputState = Enum.UserInputState.End
	input.InputEnded:Fire(held, false)
	frames(3)
end

local function tap(id, cell)
	stroke(id, { cell })
end

for name, screen in
	{ computer = { 1400, 780, "KeyboardAndMouse" }, phone = { 740, 360, "Touch" }, upright = { 390, 780, "Touch" } }
do
	setScreen(screen[1], screen[2], screen[3])
	-- Under a low ceiling the key says what is missing, and asks for nothing
	server = town(false)
	serve()
	if not City.IsOpen() then
		City.GoInside()
	end
	frames(60)
	if City.Grid() ~= "Chest" then
		press("^/Figure$")
		press("/Golem/Chest/Chest$")
		frames(60)
	end
	same(City.Grid(), "Chest", `{name}: in the chest`)
	check(find("^/Floors/Floor1$") ~= nil and find("^/Floors/Floor2$") ~= nil, `{name}: a key for the next floor`)
	local _, why = KingdomSim.CanOpenStorey(server, "Chest2")
	press("^/Floors/Floor1$")
	same(serve().OpenStorey, nil, `{name}: nothing is asked for`)
	if name == "computer" then
		check(why ~= nil and written(string.sub(why, 1, 20)) ~= nil, `{name}: the key says why: {why}`)
	end
	if #(KingdomSim.LowForStorey(server, "Chest2")) > 0 then
		press("^/Floors/Floor1$")
		same(serve().Carve, 1, `{name}: a second press has the ceiling raised`)
	end
	-- High enough: one press, and the view goes up
	server = town(true)
	serve()
	local can, reason = KingdomSim.CanOpenStorey(server, "Chest2")
	check(can, `{name}: the rules allow it: {reason}`)
	press("^/Floors/Floor1$")
	same(serve().OpenStorey, nil, `{name}: the first press only names the price`)
	press("^/Floors/Floor1$")
	same(serve().OpenStorey, 1, `{name}: the server is asked once`)
	check(server.Open.Chest2 == true, `{name}: and opens it`)
	frames(60)
	same(City.Grid(), "Chest2", `{name}: the view is up there`)
	same(City.Tool(), "Floor", `{name}: with the floor in hand`)
	check(Inside.Level("Chest2") > Inside.Level("Chest"), "a storey lies higher")
	-- Floor from the landing on
	local first = Grid.Cell("Chest2", 24, 18)
	local at = pixel("Chest2", first)
	local room = City.Layout().Free
	check(
		at.X > room.X and at.X < room.X + room.W and at.Y > room.Y and at.Y < room.Y + room.H,
		`{name}: the landing is in view: {at}`
	)
	local before = #(server.Marks and server.Marks.Chest2 or {})
	local line = {}
	for step = 1, 4 do
		table.insert(line, Grid.Cell("Chest2", 24 - step, 18))
	end
	stroke("Chest2", line)
	local did, no = serve()
	check((did.Paint or 0) > 0, `{name}: the stroke is sent`)
	local marks = server.Marks and server.Marks.Chest2 or {}
	check(#marks >= before + 4, `{name}: floor is marked: {#marks}, {no}`)
	press("^/Undo$")
	serve()
	same(#(server.Marks and server.Marks.Chest2 or {}), before, `{name}: undo takes the floor back`)
	press("^/Redo$")
	serve()
	same(#(server.Marks and server.Marks.Chest2 or {}), #marks, `{name}: and redo wants it again`)
	press("^/Tools/Clear$")
	stroke("Chest2", { line[4], line[3] })
	serve()
	check(#(server.Marks and server.Marks.Chest2 or {}) < #marks, `{name}: Clear rubs out what isn't laid yet`)
	press("^/Undo$")
	serve()
	same(#(server.Marks and server.Marks.Chest2 or {}), #marks, `{name}: and that can be undone`)
	-- The rest of the hall, with the biggest brush
	press("^/Tools/Floor$")
	press("^/Panel/Paint/BrushBox$")
	stroke("Chest2", { Grid.Cell("Chest2", 23, 18), Grid.Cell("Chest2", 13, 11) })
	serve()
	check(#server.Marks.Chest2 > 60, `{name}: a whole hall at once: {#server.Marks.Chest2}`)
	for _ = 1, 1500 do
		KingdomSim.Step(server, CALM, 0.5)
	end
	server.Goods.Wood, server.Goods.Stone, server.Goods.Planks = 500, 500, 500
	serve()
	same(server.Marks and server.Marks.Chest2, nil, `{name}: all of it is laid`)
	-- A road up there, a house beside it
	press("^/Tools/Road$")
	press("^/Panel/Paint/Brush1$")
	local road = {}
	for column = 23, 16, -1 do
		table.insert(road, Grid.Cell("Chest2", column, 17))
	end
	stroke("Chest2", road)
	local _, stops = serve()
	local cells = server.Land.Chest2.Cells
	same(string.sub(cells, road[8], road[8]), "r", `{name}: a road on the floor: {stops}`)
	press("^/Tools/Place$")
	press("^/Panel/Cards/List/House$")
	local houses = #server.Buildings
	tap("Chest2", Grid.Cell("Chest2", 19, 15))
	if #server.Buildings == houses then
		serve()
	end
	if #server.Buildings == houses then
		tap("Chest2", Grid.Cell("Chest2", 19, 15)) -- a finger shows it first
		serve()
	end
	local house = server.Buildings[#server.Buildings]
	check(#server.Buildings == houses + 1 and house.Grid == "Chest2", `{name}: a house up there`)
	if #server.Buildings > houses then
		local _, joined = Grid.Access(server, "Chest2", house.Kind, house.Plot, house.Turn)
		check(joined, `{name}: with road access`)
	end
	press("^/Panel/Hold/PutBack$")
	-- A house up there that has grown to need a higher ceiling: its card has the cavern's ceiling raised
	if #server.Buildings > houses then
		local whole = server.Land.Chest.Rock
		server.Land.Chest.Rock = string.gsub(whole, "4", "3")
		house.Progress, house.Level, house.Rise, house.Health = 1, 2, 1, 1
		check(KingdomSim.LowRoof(server, house) ~= nil, `{name}: the ceiling is too low for that house`)
		serve()
		local more = find("^/Panel/Done$") or find("^/Panel/Cards/Close$")
		if more then
			Stub.Tap(more.Object)
			frames(3)
		end
		press("^/Tools/Place$")
		tap("Chest2", house.Plot)
		check(find("/Building/Rise$") ~= nil, `{name}: its card has a key for that`)
		local from = #Play.Calls()
		press("/Building/Rise$")
		local sent = nil
		for index = from + 1, #Play.Calls() do
			local call = Play.Calls()[index]
			if call.Name == "Carve" then
				sent = call
			end
		end
		check(
			sent ~= nil and sent[1] == "Chest" and sent[2] == "Raise",
			`{name}: the chest's ceiling is raised: {sent and sent[1]}`
		)
		serve() -- the server's word comes while that is on its way
		server.Land.Chest.Rock, house.Rise, house.Level = whole, 0, 1
		press("/Building/Close$")
		serve()
	end
	-- What is cleared: the road first, the floor under it with a second stroke
	press("^/Tools/Clear$")
	press("^/Whole$")
	frames(60)
	stroke("Chest2", { road[8] })
	serve()
	same(string.sub(server.Land.Chest2.Cells, road[8], road[8]), ".", `{name}: the road goes, the floor stays`)
	stroke("Chest2", { road[8] })
	serve()
	same(string.sub(server.Land.Chest2.Cells, road[8], road[8]), "x", `{name}: then the floor`)
	press("^/Undo$")
	serve()
	check(table.find(server.Marks and server.Marks.Chest2 or {}, road[8]) ~= nil, `{name}: undo has it laid again`)
	for _ = 1, 100 do
		KingdomSim.Step(server, CALM, 0.5)
	end
	serve()
	check(string.sub(server.Land.Chest2.Cells, line[4], line[4]) == ".", `{name}: and laid by the people`)
	-- Down with a key, and up again by the golem cut open
	local ground = nil
	for index = 1, 3 do
		local entry = find(`^/Floors/Floor{index}$`)
		ground = entry and entry.Path or ground
	end
	press(`^{ground}$`)
	frames(30)
	same(City.Grid(), "Chest", `{name}: down again`)
	press("^/Figure$")
	check(find("/Golem/Chest/Chest2$") ~= nil, `{name}: the golem shows both floors`)
	press("/Golem/Chest/Chest2$")
	frames(60)
	same(City.Grid(), "Chest2", `{name}: up by way of the golem`)
end

print(`ui_floors: {passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
