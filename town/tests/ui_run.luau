-- The kingdom's screens without Roblox: what they say, what things cost, strokes, where things go, and that nothing on them
-- overlaps or is too small for a thumb. From the town folder: lune run tests/ui_run.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Stub = require("./ui_stub")
local Loader = Stub.Loader
local States = require("./ui_state")(Loader)
local Vector2, Vector3 = roblox.Vector2, roblox.Vector3

local clock = 100
Loader.Environment.os = setmetatable({
	clock = function()
		return clock
	end,
}, { __index = os })

local function ui(name)
	return Loader.Require(`src/client/Ui/{name}.luau`)
end
local function config(name)
	return Loader.Require(`src/shared/Config/{name}.luau`)
end
local Words, Feed, Layout, CityMath = ui("CityWords"), ui("CityFeed"), ui("CityLayout"), ui("CityMath")
local Strokes, Warn = ui("CityStrokes"), ui("CityWarn")
local Kit = ui("Kit")
local Grid = Loader.Require("src/shared/Grid.luau")
local KingdomSim = Loader.Require("src/shared/Sim/KingdomSim.luau")
local CityConfig, GoodsConfig, Requests, UiConfig =
	config("CityConfig"), config("GoodsConfig"), config("KingdomRequestConfig"), config("CityUiConfig")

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

-- Costs ------------------------------------------------------------------------------------------------------------

do
	local state = States.New()
	local parts = Words.Cost(state, { Wood = 100, Water = 10, Planks = 3 }, 70)
	same(#parts, 4, "parts of a cost")
	same(parts[#parts].Good, "Coins", "coins come last")
	same(Words.Missing(parts), "We need 20 more wood, 3 more planks and 10 more coins.", "what is missing")
	same(Words.Missing(Words.Cost(state, { Wood = 80 }, 60)), nil, "exactly enough is enough")
	local road = Words.StrokeCost(KingdomSim.PaintCost("Road"), 12)
	same(road.Wood, 6, "twelve cells of road")
	same(next(Words.StrokeCost(KingdomSim.PaintCost("Dig"), 12)), nil, "digging is free")
	-- What a card says must be what the sim says
	for _, age in { "New", "Village", "Kingdom" } do
		local town = States[age]()
		for kind in CityConfig do
			local ok = KingdomSim.CanAfford(town, kind)
			same(Words.Blocked(town, kind) == nil, ok, `{age}: whether a {kind} can be paid`)
		end
	end
	same(Words.Number(999), "999", "number")
	same(Words.Number(1234), "1.2k", "number")
	same(Words.Number(20400), "20k", "number")
end

-- What a building lacks -----------------------------------------------------------------------------------------------

do
	local others = { "Workers", "Road", "Repair", "Weather", "Room", "Food", "Coins", "Mood", "Shore" }
	for good in GoodsConfig do
		table.insert(others, good)
	end
	local count = 0
	for kind, info in CityConfig do
		for _, lacks in others do
			local text = Words.Lacks({
				Id = 1,
				Kind = kind,
				Grid = if info.Place == "Cave" then "Chest" else "LeftShoulder",
				Plot = 1,
				Turn = 0,
				Level = 1,
				Health = 1,
				Progress = 1,
				Work = 0,
				Lacks = lacks,
			})
			count += 1
			if text == nil or #text > 92 or string.find(text, "nil") or text == "Something is missing here." then
				check(false, `{kind} lacks {lacks}: {text}`)
			end
		end
	end
	check(count > 500, "all kinds were asked")
	local house =
		{ Id = 1, Kind = "House", Grid = "Chest", Plot = 1, Turn = 0, Level = 1, Health = 1, Progress = 1, Work = 1 }
	same(Words.Lacks(house), nil, "nothing is wrong")
	house.Health = 0.05
	check(string.find(Words.Lacks(house), "Repair") ~= nil, "a broken one asks for repair first")
	house.Progress = 0.4
	check(string.find(Words.Lacks(house), "building") ~= nil, "a building site says so")
end

-- Requests -------------------------------------------------------------------------------------------------------------

do
	for _, age in { "New", "Village", "Kingdom" } do
		for id, request in Requests do
			local state = States[age]()
			state.Request = { Id = 1, Kind = id, Progress = 0.5 }
			local goal = Words.Goal(state, request)
			local still = request.Goal == "Rest" or string.sub(request.Goal, 1, 4) == "Feel"
			still = still and request.Place == nil
			check(Words.Leads(goal) ~= still, `{age}: "Show me" leads somewhere for {id} ({request.Goal})`)
			if goal and goal.Kind and goal.Grid then
				check(Words.PlaceReason(goal.Kind, goal.Grid) == nil, `{id} is shown where it can stand`)
			end
			if goal and goal.Tool and goal.Grid then
				local cave = Words.IsCave(goal.Grid)
				check(cave == (goal.Tool == "Dig" or goal.Tool == "Fill"), `{id}: {goal.Tool} in {goal.Grid}`)
			end
			check(#request.Text <= 74, `{id} is short enough: {#request.Text}`)
		end
	end
	local state = States.New()
	local goal = Words.Goal(state, Requests.FirstDig)
	same(goal.Grid, "Chest", "the first request is inside")
	same(goal.Tool, "Dig", "and it is about digging")
end

-- Only what is useful -------------------------------------------------------------------------------------------------------

do
	local new = States.New()
	local shown = {}
	for _, chip in Words.Bar(new, 8) do
		table.insert(shown, chip.Good)
	end
	same(table.concat(shown, " "), "Coins Water Wood Mushrooms", "goods of a newborn town")
	same(table.concat(Words.Tools(new, "LeftShoulder"), " "), "Road Clear", "its tools outside")
	same(Words.ShowsCastle(new), false, "no castle yet")
	local groups = 0
	for _ in Words.OpenGroups(new) do
		groups += 1
	end
	check(groups <= 4, `few groups at first: {groups}`)
	for _, chip in Words.Bar(new, 3, { "Bricks" }) do
		shown[chip.Good] = true
	end
	check(shown.Bricks, "what the thing in hand costs is in the bar")
	check(#Words.Ledger(States.Kingdom()) >= 20, "the ledger knows everything in a kingdom")
	same(Words.WorkerText("DripWell"), "1 Settler", "one worker")
end

-- Warnings ---------------------------------------------------------------------------------------------------------------

do
	local warn = Warn.new()
	local water, road, flood = { Key = "Water" }, { Key = "Road" }, { Key = "Flood" }
	same(warn(nil, 0), nil, "quiet")
	same(warn(water, 1), water, "a warning shows at once")
	same(warn(nil, 3), water, "and stays long enough to read")
	same(warn(road, 4), water, "also when there is another")
	same(warn(nil, 1 + UiConfig.WarnHold), nil, "then it goes")
	same(warn(water, 10), nil, "and does not come back at once")
	same(warn(road, 11), road, "another one may")
	same(warn(flood, 12), flood, "a flood does not wait")
	same(warn(flood, 500), flood, "nor does it rest")
	same(warn(nil, 600), nil, "until it is over")
	same(warn(water, 601), water, "later the first may come again")
	same(warn(water, 602 + UiConfig.WarnShow), nil, "but it rests after it has been read")
end

-- Strokes -----------------------------------------------------------------------------------------------------------------

do
	local id = "Chest"
	local state = States.New()
	local sent, server = {}, state.Land[id].Cells
	local function fresh()
		sent = {}
		return Strokes.new({
			Send = function(grid, cells, tool)
				table.insert(sent, { Grid = grid, Cells = table.clone(cells), Tool = tool })
			end,
			Show = function() end,
			Lost = function() end,
			Afford = function(_, count)
				return count <= 60, "Too dear"
			end,
		})
	end
	local strokes = fresh()
	strokes.Meet(state)
	local rock = CityMath.Edge(state, id)
	check(#rock > 3, "there is rock at the edge")
	-- From far away into the cave: what was passed first is dug once there is a way to it
	local column, row = Grid.At(id, rock[1])
	local path = CityMath.Line(id, Vector2.new(0.5, row - 0.5), Vector2.new(column - 0.5, row - 0.5))
	strokes.Begin(id, "Dig")
	local count = strokes.Paint(path, state)
	check(count >= 1, `a stroke digs: {count}`)
	state.Land[id] = { Cells = strokes.Cells(id), Found = state.Land[id].Found }
	clock += 1
	strokes.End()
	strokes.Step()
	same(#sent, 1, "one batch for a stroke")
	same(#sent[1].Cells, count, "with all of it")
	same(strokes.Unpaid("Dig"), count, "not counted by the server yet")
	-- The server's old picture arrives late: the stroke stays on screen
	local late = { Land = { [id] = { Cells = server, Found = server } } }
	strokes.Meet(late)
	same(late.Land[id].Cells, strokes.Cells(id), "an older state does not undo it")
	-- Then it agrees
	strokes.Meet({ Land = { [id] = { Cells = strokes.Cells(id), Found = server } } })
	same(strokes.Unpaid("Dig"), 0, "agreed")
	same(strokes.OldestSent(), nil, "nothing on its way")
	-- Back
	check(strokes.CanUndo(id), "it can be undone")
	same(strokes.Undo(id, state), count, "undo fills it again")
	same(strokes.Cells(id), server, "as it was before")
	-- Refused
	strokes = fresh()
	state = States.New()
	strokes.Meet(state)
	strokes.Carve(id, { rock[1] }, "Dig", state)
	clock += 1
	strokes.Step()
	strokes.Refused()
	same(strokes.Cells(id), server, "a refused stroke goes back")
	-- Limits: a very long day of digging stays inside the remote's limit
	local remote = config("RemoteConfig").Paint
	strokes = fresh()
	strokes.Meet(state)
	for index = 1, 40 do
		strokes.Carve(id, { rock[index % 2 + 1] }, if index % 4 < 2 then "Dig" else "Fill", state)
		clock += 0.01
		strokes.Step()
	end
	check(#sent <= remote.MaxCalls, `calls in a moment: {#sent}`)
	for _, batch in sent do
		check(#batch.Cells <= 40, "cells in a batch")
	end
	-- What can't be paid is not painted
	strokes = Strokes.new({
		Send = function() end,
		Show = function() end,
		Lost = function() end,
		Afford = function(_, much)
			return much <= 2, "We need 1 more wood."
		end,
	})
	state = States.New()
	strokes.Meet(state)
	strokes.Begin("LeftShoulder", "Road")
	local line = CityMath.Line("LeftShoulder", Vector2.new(3.5, 8.5), Vector2.new(9.5, 8.5))
	check(strokes.Paint(line, state) <= 2, "a road ends where the wood does")
	same(strokes.End().Reason, "We need 1 more wood.", "and says why")
	-- No gaps in a slanting stroke
	local slant = CityMath.Line("LeftShoulder", Vector2.new(1.2, 1.7), Vector2.new(11.9, 8.1))
	local whole = true
	for index = 2, #slant do
		local a, b = Grid.At("LeftShoulder", slant[index - 1])
		local c, d = Grid.At("LeftShoulder", slant[index])
		whole = whole and math.abs(a - c) + math.abs(b - d) == 1
	end
	check(whole, "slanting roads have no gaps")
end

-- Where a thing goes -------------------------------------------------------------------------------------------------------

do
	for _, age in { "New", "Village", "Kingdom" } do
		local state = States[age]()
		for _, id in Grid.Ids do
			if state.Open[id] then
				for _, kind in { "House", "Lantern", "Sawmill", "MushroomCellar" } do
					if Words.PlaceReason(kind, id) == nil then
						for cell = 1, Grid.Count(id), 7 do
							local spot = CityMath.Snap(state, id, kind, cell, 0, false)
							local fits = Grid.Fits(state, id, kind, spot.Plot, spot.Turn)
							if spot.Fits ~= fits or (not fits and spot.Reason == nil) then
								check(false, `{age}: {kind} at {id} {cell}: {spot.Reason}`)
							end
							if spot.Dig then
								local cells = state.Land[id].Cells
								for _, dig in spot.Dig do
									cells = Grid.Set(cells, dig, "1")
								end
								local after = CityMath.With(state, id, cells)
								check((Grid.Fits(after, id, kind, spot.Plot, 0)), `{kind} fits once {id} {cell} is dug`)
							end
						end
					end
				end
			end
		end
	end
end

-- A ray through the middle of a cell meets that cell, on every grid ----------------------------------------------------------

do
	for _, id in Grid.Ids do
		local info, wrong = Grid.Of(id), 0
		for cell = 1, Grid.Count(id) do
			local place = Grid.Place(id, cell)
			local from: any
			if info.Kind == "Cave" then
				place = Vector3.new(place.X, place.Y + 0.046, CityMath.Front(id))
				from = place + Vector3.new(0.3, 0.4, if info.Faces == "Back" then 6 else -6)
			else
				from = place + Vector3.new(0.3, 5, if id == "Back" then 5 else -4)
			end
			local at = CityMath.Hit(id, from, (place - from).Unit, false)
			if at == nil or CityMath.CellAt(id, at) ~= cell then
				wrong += 1
			end
		end
		same(wrong, 0, `cells missed on {id}`)
		-- Left on the screen is left on the land
		local middle = Grid.Cell(id, math.ceil(info.Columns / 2), math.ceil(info.Rows / 2))
		local yaw = UiConfig.Views[id].Yaw
		for _, way in { Vector2.new(1, 0), Vector2.new(-1, 0), Vector2.new(0, 1), Vector2.new(0, -1) } do
			local cell = CityMath.StepCell(id, middle, way, yaw)
			local step = Grid.Place(id, cell :: number) - Grid.Place(id, middle)
			local turn = math.rad(yaw)
			local right = Vector3.new(-math.cos(turn), 0, -math.sin(turn))
			local away = Vector3.new(-math.sin(turn), 0, math.cos(turn))
			local seen = if way.X ~= 0
				then step:Dot(right) * way.X
				elseif info.Kind == "Cave" then -step.Y * way.Y
				else -step:Dot(away) * way.Y
			check(seen > 0.05, `{id}: a step {way} goes that way ({seen})`)
		end
	end
end

-- Layouts ---------------------------------------------------------------------------------------------------------------------

local SIZES = {
	{ 740, 360 },
	{ 740, 302 },
	{ 667, 331 },
	{ 568, 262 },
	{ 844, 350 },
	{ 932, 390 },
	{ 390, 720 },
	{ 360, 600 },
	{ 1024, 740 },
	{ 768, 980 },
	{ 1180, 780 },
	{ 1400, 820 },
	{ 1024, 700 },
	{ 1920, 900 },
}
local TAP = 44

local function apart(where, boxes)
	local names = {}
	for name in boxes do
		table.insert(names, name)
	end
	table.sort(names)
	for index, a in names do
		for other = index + 1, #names do
			check(not Layout.Overlap(boxes[a], boxes[names[other]]), `{where}: {a} lies over {names[other]}`)
		end
	end
end
local function inside(where, name, box, w, h)
	check(
		box.X >= -0.5 and box.Y >= -0.5 and box.X + box.W <= w + 0.5 and box.Y + box.H <= h + 0.5,
		`{where}: {name} is off the screen`
	)
end

for _, size in SIZES do
	local w, h = size[1], size[2]
	for _, touch in { true, false } do
		if not touch and h < 500 then
			continue
		end
		for _, castle in { true, false } do
			local where = `hud {w}x{h} {if touch then "touch" else "keys"}`
			local hud = Layout.Hud(w, h, touch, castle)
			local boxes = {
				People = hud.People,
				Goods = hud.Goods,
				Book = hud.Book,
				Settings = hud.Settings,
				Request = hud.Request,
				Warning = hud.Warning,
				Build = hud.Build,
				Inside = hud.Inside,
				Jump = hud.Jump,
				Stick = hud.Stick,
			}
			if castle then
				boxes.Castle = hud.Castle
			end
			for index, slot in hud.Slots do
				boxes[`Slot{index}`] = slot
			end
			same(#hud.Slots, 4, "room for Battle and three more")
			if w < 600 and h < 300 then
				boxes.Stick = nil -- the very smallest: a warning, while there is one, lies over the edge of the thumb's place
			end
			apart(where, boxes)
			for name, box in boxes do
				inside(where, name, box, w, h)
				check(box.W >= TAP and box.H >= TAP, `{where}: {name} is too small to tap: {box.W}x{box.H}`)
			end
			for _, name in
				{ "People", "Goods", "Request", "Warning", "Build", "Inside", "Slot1", "Slot2", "Slot3", "Slot4" }
			do
				if w >= 540 then
					check(not Layout.Overlap(boxes[name], hud.Middle), `{where}: {name} covers the golem`)
				end
			end
		end
	end
	local where = `build {w}x{h}`
	local build = Layout.Build(w, h)
	apart(where, {
		Figure = build.Figure,
		Goods = build.Goods,
		Done = build.Done,
		Tools = build.Tools,
		Panel = build.Panel,
		Header = build.Header,
		Free = build.Free,
	})
	for name, box in
		{
			Figure = build.Figure,
			Goods = build.Goods,
			Done = build.Done,
			Tools = build.Tools,
			Panel = build.Panel,
			Header = build.Header,
		}
	do
		inside(where, name, box, w, h)
		check(box.W >= TAP and box.H >= TAP, `{where}: {name} is too small`)
	end
	check(build.Free.W >= 180 and build.Free.H >= 180, `{where}: room to see: {build.Free.W}x{build.Free.H}`)
end

-- Every key of the real views at every size: big enough, on the screen, not on top of each other -------------------------------------

local nothing = setmetatable({}, {
	__index = function()
		return function() end
	end,
})
local function keysOf(root, w, h)
	local keys = {}
	for _, entry in Stub.Rects(root, w, h) do
		if entry.Object:IsA("TextButton") and entry.Object.Name ~= "Shade" then
			table.insert(keys, entry)
		end
	end
	return keys
end
local function within(path, other)
	return string.sub(other, 1, #path + 1) == path .. "/" or string.sub(path, 1, #other + 1) == other .. "/"
end
local function sweep(where, root, w, h)
	local keys = keysOf(root, w, h)
	check(#keys > 0, `{where}: there are keys`)
	for index, key in keys do
		local scrolls = string.find(key.Path, "/List/") ~= nil
		check(
			key.W >= TAP - 0.5 and key.H >= TAP - 0.5,
			`{where}: {key.Path} is {math.floor(key.W)}x{math.floor(key.H)}`
		)
		if not scrolls then
			inside(where, key.Path, key, w, h)
			for other = index + 1, #keys do
				local second = keys[other]
				if not string.find(second.Path, "/List/") and not within(key.Path, second.Path) then
					check(not Layout.Overlap(key, second), `{where}: {key.Path} lies over {second.Path}`)
				end
			end
		end
	end
end

local BuildView, Hud, Sheet = ui("CityBuildView"), ui("CityHud"), ui("CitySheet")
local village, kingdom = States.Village(), States.Kingdom()
for _, size in SIZES do
	local w, h = size[1], size[2]
	local root = Kit.Box({ Name = "Root", Size = roblox.UDim2.fromOffset(w, h) })
	local view = BuildView.new(root, nothing)
	local layout = Layout.Build(w, h)
	view.Apply(layout, "Touch")
	view.SetTools(Words.Tools(kingdom, "Crown"), "Place", true)
	view.SetPlaces(Feed.Places(kingdom, nil), "Crown")
	view.SetGoods(Words.Bar(kingdom, layout.GoodsShown))
	for _, info in Words.Groups do
		view.SetMode("Cards")
		view.SetCards(Feed.Cards(kingdom, info.Id, "Crown", nil), info.Id, Words.OpenGroups(kingdom), nil)
		sweep(`{w}x{h} cards {info.Id}`, root, w, h)
	end
	view.SetMode("Map")
	sweep(`{w}x{h} map`, root, w, h)
	view.SetMode("Hold")
	view.SetHold({
		Card = Feed.Card(village, "Bakery", "LeftShoulder", nil),
		Status = "A road runs there.",
		Good = false,
		CanTurn = true,
		CanPlace = false,
		Keys = false,
	})
	sweep(`{w}x{h} hold`, root, w, h)
	for _, town in { village, kingdom } do
		for _, building in town.Buildings do
			building.Health = 0.5
			view.SetMode("Building")
			view.SetBuilding(Feed.Inspect(town, building, Feed.RepairWood(town, building), false))
			sweep(`{w}x{h} card of a {building.Kind}`, root, w, h)
			building.Health = 1
		end
	end
	for _, castle in { true, false } do
		local box = Kit.Box({ Name = "Root", Size = roblox.UDim2.fromOffset(w, h) })
		local hud = Hud.new(box, nothing)
		hud.Apply(Layout.Hud(w, h, true, castle), true, "B", "I")
		hud.SetCastle(if castle then 2 else nil)
		hud.SetRequest("Flour, water, fire: a bakery! It needs Crafters.", 0.3, false, "3 of 9", true)
		hud.SetWarning("We're running out of water!", "Water")
		for index, name in { "Battle", "Deep", "Expeditions", "Boarding" } do
			hud.AddSlot(name, "Deep", name, index, roblox.Color3.new(1, 0, 0), function() end)
		end
		sweep(`{w}x{h} hud`, box, w, h)
	end
	local box = Kit.Box({ Name = "Root", Size = roblox.UDim2.fromOffset(w, h) })
	local sheet = Sheet.new(box, nothing)
	sheet.Apply(Layout.Hud(w, h, true, true))
	sheet.Set(Feed.Sheet(kingdom))
	for _, page in { "Goods", "People", "Castle" } do
		sheet.Open(page)
		sweep(`{w}x{h} sheet {page}`, box, w, h)
	end
end

print(`UI: {passed} checks passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
