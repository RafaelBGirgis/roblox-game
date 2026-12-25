-- The kingdom's screens as Roblox would lay them out, written down for ui.mjs. Run from the town folder:
--   lune run tests/preview/ui.luau /tmp/city_ui.json && node tests/preview/ui.mjs /tmp/city_ui.json /tmp
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Stub = require("../ui_stub")
local Loader = Stub.Loader
local dump = require("./ui_dump")(Stub)

local States = require("../ui_state")(Loader)
local Rules = { Sim = Loader.Require("src/shared/Sim/KingdomSim.luau") }
local function ui(name)
	return Loader.Require(`src/client/Ui/{name}.luau`)
end
local CityHud, CityBuildView, CitySheet, CityLayout =
	ui("CityHud"), ui("CityBuildView"), ui("CitySheet"), ui("CityLayout")
local CityWords, CityFeed, CityMarks, Kit, Theme =
	ui("CityWords"), ui("CityFeed"), ui("CityMarks"), ui("Kit"), ui("Theme")
local MapView, MapLayout = ui("MapView"), ui("MapLayout")
local Requests = Loader.Require("src/shared/Config/KingdomRequestConfig.luau")
local Vector2 = roblox.Vector2

local nothing = setmetatable({}, {
	__index = function()
		return function() end
	end,
})
local shots = {}
local function root(w, h)
	return Kit.Box({ Name = "Root", Size = roblox.UDim2.fromOffset(w, h) })
end
local function shot(name, box, w, h, scene)
	table.insert(shots, { name = name, w = w, h = h, scene = scene, root = dump(box) })
end

local function hud(name, state, w, h, touch, more)
	local box = root(w, h)
	local view = CityHud.new(box, nothing)
	view.Apply(CityLayout.Hud(w, h, touch, CityWords.ShowsCastle(state)), touch, "B", "I")
	view.SetPeople(CityWords.People(state), CityWords.Beds(state), state.Mood)
	view.SetGoods(CityWords.Bar(state, CityLayout.Hud(w, h, touch, CityWords.ShowsCastle(state)).GoodsShown))
	view.SetCastle(if CityWords.ShowsCastle(state) then state.Castle.Rank else nil)
	local goal = CityWords.Goal(state, Requests[state.Request.Kind])
	view.SetRequest(goal.Text, goal.Share, false, goal.Counted, true)
	local warning = CityWords.Warning(state)
	view.SetWarning(if warning then warning.Text else nil, if warning then warning.Icon else "Alert")
	view.SetGrowth(CityWords.Growth(state))
	if CityWords.Most(state) >= 8 then
		if CityWords.Most(state) >= 36 then
			view.AddSlot("Battle", "Swords", "Battle", 30, Theme.Plum, function() end)
		end
		view.AddSlot("Deep", "Deep", "Deep", 10, Theme.Stone, function() end)
		view.AddSlot("Expeditions", "Expedition", "Trips", 20, Theme.Stone, function() end)
	end
	if CityWords.Most(state) >= 100 then
		view.AddSlot("Boarding", "Boarding", "Soldiers", 40, Theme.Stone, function() end)
	end
	-- The map's key belongs to MapController, but stands in the same row
	local map = MapView.Key(box, function() end)
	map.Apply(MapLayout.Key(w, h, touch), if touch then nil else "N")
	if more then
		more(view, box, w, h)
	end
	shot(name, box, w, h, "walk")
end

local function sheet(page)
	return function(state)
		return function(_, box, w, h)
			local view = CitySheet.new(box, nothing)
			view.Set(CityFeed.Sheet(state))
			view.Open(page)
			view.Apply(CityLayout.Hud(w, h, true, true))
		end
	end
end

local function build(name, state, w, h, input, grid, tool, setup)
	local box = root(w, h)
	local marks = CityMarks.new(box, function() end)
	local view = CityBuildView.new(box, nothing)
	local layout = CityLayout.Build(w, h)
	view.Apply(layout, input)
	marks.Apply(layout.Free, input)
	local goal = CityWords.Goal(state, Requests[state.Request.Kind])
	view.SetTools(CityWords.Tools(state, grid), tool, true, true)
	view.SetPlaces(CityFeed.Places(state, goal), grid)
	view.SetGoods(CityWords.Bar(state, layout.GoodsShown))
	view.SetHeader(
		Loader.Require("src/shared/Config/GridConfig.luau").Grids[grid].Name,
		goal.Text,
		goal.Share,
		goal.Counted
	)
	setup(view, marks, layout, goal)
	shot(name, box, w, h, if CityWords.IsCave(grid) then "cave" else "deck")
end

local function cards(state, group, grid)
	return function(view, _, _, goal)
		view.SetMode("Cards")
		view.SetCards(CityFeed.Cards(state, group, grid, goal.Kind), group, CityWords.OpenGroups(state), nil)
	end
end

local new, village, kingdom = States.New(), States.Village(), States.Kingdom()
local first = States.New()
first.Request = { Id = 2, Kind = "FirstHouse", Progress = 0 }

hud("hud_new_phone", new, 740, 360, true)
hud("hud_new_phone_safe", new, 740, 302, true)
hud("hud_village_phone", village, 740, 360, true)
hud("hud_kingdom_phone_safe", kingdom, 740, 302, true, function(view)
	view.Toast("Your Bakery broke. Sit down to repair it.", "Bad", 1e6)
end)
hud("hud_small_phone", kingdom, 568, 262, true)
hud("hud_upright_phone", village, 390, 720, true)
hud("hud_kingdom_desktop", kingdom, 1400, 820, false)
hud("hud_kingdom_tablet", kingdom, 1024, 740, true)
hud("goods_phone", kingdom, 740, 302, true, sheet("Goods")(kingdom))
hud("people_phone", kingdom, 740, 302, true, sheet("People")(kingdom))
hud("people_village_phone", village, 740, 360, true, sheet("People")(village))
hud("castle_phone", kingdom, 740, 302, true, sheet("Castle")(kingdom))
hud("path_phone", village, 740, 302, true, sheet("Path")(village))
hud("path_desktop", village, 1400, 820, false, sheet("Path")(village))
hud("goods_desktop", kingdom, 1400, 820, false, sheet("Goods")(kingdom))
hud("people_desktop", kingdom, 1400, 820, false, sheet("People")(kingdom))

build("build_dig_phone", new, 740, 360, "Touch", "Chest", "Dig", function(view, marks)
	view.SetMode("Paint")
	view.SetDigging("Digging: 34 squares left, about 40 s")
	view.SetPaint(CityFeed.Paint(new, "Dig", 5, nil, true, 2))
	marks.SetHand(Vector2.new(170, 200), true)
end)
build("build_homes_phone", first, 740, 360, "Touch", "Chest", "Place", cards(first, "Homes", "Chest"))
build(
	"build_make_phone_safe",
	village,
	740,
	302,
	"Touch",
	"LeftShoulder",
	"Place",
	cards(village, "Workshops", "LeftShoulder")
)
build("build_raw_phone", village, 740, 360, "Touch", "Chest", "Place", cards(village, "Raw", "Chest"))
build("build_small_phone", village, 568, 262, "Touch", "Chest", "Place", cards(village, "Services", "Chest"))
build("build_upright", village, 390, 720, "Touch", "LeftShoulder", "Place", cards(village, "Raw", "LeftShoulder"))
build("build_desktop", kingdom, 1400, 820, "Keys", "Crown", "Place", cards(kingdom, "Workshops", "Crown"))
build("build_wonders_desktop", kingdom, 1024, 700, "Keys", "Crown", "Place", cards(kingdom, "Kingdom", "Crown"))
build("build_hold_phone", village, 740, 302, "Touch", "LeftShoulder", "Place", function(view, marks)
	view.SetMode("Hold")
	view.SetHold({
		Card = CityFeed.Card(village, "Bakery", "LeftShoulder", "Bakery"),
		Status = "A road runs there.",
		Good = false,
		CanTurn = true,
		Place = "Build here",
		CanPlace = false,
		Keys = false,
	})
	marks.SetFootprint({
		Low = Vector2.new(120, 130),
		High = Vector2.new(190, 190),
		Plate = false,
		Good = false,
		Text = "A road runs there.",
	})
end)
build("build_hold_desktop", village, 1400, 820, "Keys", "Chest", "Place", function(view, marks)
	view.SetMode("Hold")
	view.SetHold({
		Card = CityFeed.Card(village, "House", "Chest", nil),
		Status = "Click to build it there.",
		Good = true,
		CanTurn = false,
		Place = "Build here",
		CanPlace = true,
		Keys = true,
	})
	marks.SetFootprint({
		Low = Vector2.new(420, 330),
		High = Vector2.new(520, 430),
		Plate = true,
		Good = false,
		Text = "Too much rock here.",
		DigOut = "Dig it out",
	})
end)
build("build_road_phone", village, 740, 360, "Touch", "LeftShoulder", "Road", function(view, marks)
	view.SetMode("Paint")
	view.SetPaint(CityFeed.Paint(village, "Road", 12, nil, true, 2))
	marks.SetRing(Vector2.new(180, 200), 58, Theme.Honey)
end)
build("build_wall_phone", village, 740, 302, "Touch", "LeftShoulder", "Wall", function(view)
	view.SetMode("Paint")
	view.SetPaint(CityFeed.Paint(village, "Wall", 7, "We need 7 more bricks.", true, 2))
end)
build("build_map_phone", village, 740, 302, "Touch", "LeftShoulder", "Place", function(view)
	view.SetMode("Map")
end)
for index, name in { "house", "house2", "barrel", "sawmill", "weaver", "market" } do
	local w, h = 740, if index % 2 == 0 then 302 else 360
	build(`card_{name}`, village, w, h, "Touch", "LeftShoulder", "Place", function(view, marks)
		local building = village.Buildings[index]
		if name == "sawmill" then
			building.Health = 0.6
		end
		view.SetMode("Building")
		view.SetBuilding(CityFeed.Inspect(village, building, CityFeed.RepairWood(village, building), false))
		marks.SetMarkers({
			{ Position = Vector2.new(120, 160), Look = "Broken" },
			{ Position = Vector2.new(200, 160), Look = "Road" },
			{ Position = Vector2.new(260, 160), Look = "Rise" },
		})
	end)
end
build("card_keep_desktop", kingdom, 1400, 820, "Keys", "Crown", "Place", function(view)
	view.SetMode("Building")
	view.SetBuilding(CityFeed.Inspect(kingdom, kingdom.Buildings[8], nil, false))
end)
-- The smallest phone: all a card says has to fit over its keys
for index, name in { [2] = "house2", [6] = "market" } do
	build(`card_{name}_small`, village, 568, 262, "Touch", "LeftShoulder", "Place", function(view)
		local building = village.Buildings[index]
		view.SetMode("Building")
		view.SetBuilding(CityFeed.Inspect(village, building, CityFeed.RepairWood(village, building), false))
	end)
end
build("card_keep_small", kingdom, 568, 262, "Touch", "Crown", "Place", function(view)
	view.SetMode("Building")
	view.SetBuilding(CityFeed.Inspect(kingdom, kingdom.Buildings[8], nil, false))
end)
build("card_courtiers_phone", kingdom, 740, 302, "Touch", "RightShoulder", "Place", function(view)
	local house = kingdom.Buildings[10]
	view.SetMode("Building")
	view.SetBuilding(CityFeed.Inspect(kingdom, house, nil, true))
end)

-- City planning: phone, desktop, and the smallest phone -----------------------------------------------------------------
do
	local CityCheck = ui("CityCheck")
	local KingdomSim = Rules.Sim
	local SCREENS = {
		{ "phone", 740, 360, "Touch" },
		{ "desktop", 1400, 820, "Keys" },
		{ "small", 568, 262, "Touch" },
	}
	local function corner(view, count, checking)
		view.SetCorner(true, checking == true, count, false)
	end
	-- Where things are on the stand-in ground of ui.mjs
	local function at(w, h, x, y)
		return Vector2.new(w * (0.08 + x * 0.34), h * (0.3 + y * 0.55))
	end
	local function squares(marks, w, h, from, count)
		local dots = {}
		for index = 1, count do
			local middle = at(w, h, from + index * 0.17, 0.2)
			for dx = -1, 1 do
				for dy = -1, 1 do
					table.insert(dots, {
						Position = middle + Vector2.new(dx * 13, dy * 9),
						Size = 11,
						Color = Theme.Leaf,
						Transparency = 0.3,
						Square = true,
					})
				end
			end
		end
		marks.SetDots(dots)
	end
	for _, screen in SCREENS do
		local name, w, h, input = screen[1], screen[2], screen[3], screen[4]
		local touch = input == "Touch"
		-- A thing in hand that can't be paid: its key plans it
		local poor = States.Village()
		poor.Goods.Planks = 4
		build(`plan_hold_{name}`, poor, w, h, input, "LeftShoulder", "Place", function(view, marks)
			corner(view, 2)
			view.SetMode("Hold")
			view.SetHold({
				Card = CityFeed.Card(poor, "Sawmill", "LeftShoulder", nil),
				Status = "Built when the goods are there.",
				Good = true,
				CanTurn = true,
				CanPlace = true,
				Place = "Plan it",
				Keys = not touch,
				Plan = true,
			})
			local low = at(w, h, 0.3, 0.3)
			marks.SetFootprint({ Low = low, High = low + Vector2.new(70, 56), Plate = false, Good = true })
		end)
		-- A row of houses being dragged
		build(`plan_row_{name}`, village, w, h, input, "LeftShoulder", "Place", function(view, marks)
			corner(view, 0)
			local card = CityFeed.Card(village, "House", "LeftShoulder", nil)
			local cost, coins = KingdomSim.CostOf(village, "House")
			card.Cost = CityWords.Cost(village, CityWords.StrokeCost(cost, 8), coins * 8)
			view.SetMode("Hold")
			view.SetHold({
				Card = card,
				Status = "8 in a row: 6 built now, 2 planned.",
				Good = true,
				CanTurn = true,
				CanPlace = true,
				Place = "Build here",
				Keys = not touch,
				Row = touch,
				Rowing = true,
				Services = CityCheck.Services(village, { Market = true }),
			})
			local low = at(w, h, 0, 0.1)
			marks.SetFootprint({
				Low = low,
				High = low + Vector2.new(44, 34),
				Plate = false,
				Good = true,
				Text = "8 in a row",
			})
			squares(marks, w, h, 0.08, 4)
		end)
		-- A market in hand: the homes it would reach light up
		build(`plan_market_{name}`, village, w, h, input, "LeftShoulder", "Place", function(view, marks)
			corner(view, 0)
			view.SetMode("Hold")
			view.SetHold({
				Card = CityFeed.Card(village, "Market", "LeftShoulder", nil),
				Status = if touch then "Tap where it goes, then build." else "Click where it goes.",
				Good = true,
				CanTurn = true,
				CanPlace = true,
				Place = "Build here",
				Keys = not touch,
				Plan = true,
				Reach = CityCheck.ReachText({ Homes = { 1, 2, 3, 4, 5, 6, 7, 8 }, Fresh = 5 }),
			})
			local low = at(w, h, 0.45, 0.45)
			marks.SetFootprint({ Low = low, High = low + Vector2.new(70, 56), Plate = false, Good = true })
			local homes, dots = {}, {}
			for index = 1, 8 do
				local where = at(w, h, 0.05 + (index - 1) % 4 * 0.24, if index > 4 then 0.85 else 0.05)
				table.insert(homes, { Position = where, Look = "Focus" })
			end
			for index = 0, 14 do
				table.insert(dots, {
					Position = at(w, h, 0.03 + index * 0.066, 0.52),
					Size = 7,
					Color = Theme.Sky,
					Transparency = 0.25,
				})
			end
			marks.SetMarkers(homes)
			marks.SetDots(dots)
		end)
		-- A house in hand: which services reach the spot
		build(`plan_house_{name}`, kingdom, w, h, input, "LeftShoulder", "Place", function(view, marks)
			corner(view, 0)
			view.SetMode("Hold")
			view.SetHold({
				Card = CityFeed.Card(kingdom, "House", "LeftShoulder", nil),
				Status = if touch then "Tap where it goes, then build." else "Click where it goes. Drag for a row.",
				Good = true,
				CanTurn = true,
				CanPlace = true,
				Place = "Build here",
				Keys = not touch,
				Plan = true,
				Row = touch,
				Services = CityCheck.Services(kingdom, { Market = true, Tavern = true, School = true }),
			})
			local low = at(w, h, 0.3, 0.3)
			marks.SetFootprint({ Low = low, High = low + Vector2.new(44, 34), Plate = false, Good = true })
		end)
		-- The list of plans
		local planner = States.Village()
		planner.Goods.Wood = 40
		build(`plan_list_{name}`, planner, w, h, input, "LeftShoulder", "Place", function(view, marks)
			corner(view, 12)
			view.SetMode("Plans")
			local cost = CityWords.Cost(planner, { Wood = 120, Planks = 24 }, 60)
			view.SetPlans({
				Count = 12,
				Waits = false,
				Cost = cost,
				Text = "Built one by one, as the goods come in.",
			})
			local signs = {}
			for index = 1, 6 do
				table.insert(signs, { Position = at(w, h, 0.1 + index * 0.13, 0.2), Look = "Plan" })
			end
			marks.SetMarkers(signs)
		end)
		-- A planned building's card
		build(`plan_card_{name}`, planner, w, h, input, "LeftShoulder", "Place", function(view, marks)
			corner(view, 3)
			view.SetMode("Plan")
			local parts = CityWords.KindCost(planner, "Sawmill")
			view.SetPlan({
				Title = "Planned: Sawmill",
				Text = `{CityWords.Missing(parts) or "We need 2 more planks."} Then it is built.`,
				Cost = parts,
				CanBuild = false,
			})
			marks.SetRing(at(w, h, 0.4, 0.4), 64, Theme.Honey)
			marks.SetMarkers({
				{ Position = at(w, h, 0.75, 0.15), Look = "Plan" },
				{ Position = at(w, h, 0.9, 0.15), Look = "Plan" },
			})
		end)
		-- A building's card, with Move; and the building in hand
		build(`plan_move_{name}`, village, w, h, input, "LeftShoulder", "Place", function(view)
			corner(view, 0)
			local building = village.Buildings[4]
			view.SetMode("Building")
			view.SetBuilding(CityFeed.Inspect(village, building, CityFeed.RepairWood(village, building), false))
		end)
		build(`plan_moving_{name}`, village, w, h, input, "LeftShoulder", "Place", function(view, marks)
			corner(view, 0)
			local card = CityFeed.Card(village, "Sawmill", "LeftShoulder", nil)
			card.Name, card.Cost, card.Reason = "Move: Sawmill", {}, nil
			card.Text, card.Flow, card.Workers = "Moving is free. It keeps all it has.", { From = {} }, nil
			view.SetMode("Hold")
			view.SetHold({
				Card = card,
				Status = if touch then "Tap where it goes, then put it down." else "Click where it goes.",
				Good = true,
				CanTurn = true,
				CanPlace = true,
				Place = "Put it here",
				Keys = not touch,
			})
			local low = at(w, h, 0.3, 0.3)
			marks.SetFootprint({ Low = low, High = low + Vector2.new(70, 56), Plate = false, Good = true })
		end)
		-- Check mode
		local troubled = States.Village()
		troubled.Buildings[2].Health = 0.2
		States.Building(troubled, "House", "LeftShoulder", 12, 13)
		States.Building(troubled, "Lantern", "LeftShoulder", 15, 9, { Progress = 0.4 })
		build(`plan_check_{name}`, troubled, w, h, input, "LeftShoulder", "Place", function(view, marks)
			corner(view, 0, true)
			local report = CityCheck.Report(troubled, "LeftShoulder")
			view.SetMode("Check")
			view.SetCheck({ Title = "Check: Left Shoulder", Text = report.Text, Problems = report.Problems })
			local signs = {}
			for index, sign in report.Signs do
				table.insert(signs, {
					Position = at(w, h, 0.12 + (index - 1) % 4 * 0.24, if index > 4 then 0.75 else 0.2),
					Look = sign.Look,
					Icon = sign.Icon,
				})
			end
			marks.SetMarkers(signs)
		end)
	end
end

-- Rock that is marked and out of reach: chalk squares stand in for what the picture draws on every mark, the locks
-- are the screen's own. Once with the pick in hand, where the panel says it, and once without, where the line does.
do
	local Grid = Loader.Require("src/shared/Grid.luau")
	local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
	local Reach = ui("CityReach")
	local id = "Chest"
	local shape = Grid.Of(id)
	local function rect(left, bottom, wide, high)
		local cells = {}
		for row = bottom, bottom + high - 1 do
			for column = left, left + wide - 1 do
				table.insert(cells, Grid.Cell(id, column, row))
			end
		end
		return cells
	end
	local heart = GridConfig.Heart
	-- The rock under the first cave, about as near as a phone shows it
	local function middle(layout)
		local free = layout.Free
		local cell = 25
		return function(at)
			local column, row = Grid.At(id, at)
			return Vector2.new(
				free.X + free.W * 0.5 + (column - 17.5) * cell,
				free.Y + free.H * 0.5 + 24 - (row - 25.5) * cell
			)
		end
	end
	local function chalk(marks, state, where)
		local dots = {}
		for _, cell in state.Marks[id] do
			local at = where(cell)
			table.insert(dots, { Position = at, Size = 23, Color = Theme.OnColor, Transparency = 0.72, Square = true })
		end
		marks.SetDots(dots)
		marks.SetStuck(state, id, where)
	end
	-- A block of rock under the first cave that touches no room
	local function island(state)
		local cells = rect(12, 23, 4, 3)
		for _, cell in rect(11, 22, 6, 5) do
			assert(string.sub(state.Land[id].Cells, cell, cell) == "0", "no rock out of reach")
		end
		return cells
	end
	local far = States.New()
	far.DigRate = 3
	far.Marks = { [id] = island(far) }
	local mixed = States.New()
	mixed.DigRate = 3
	mixed.Marks = { [id] = island(mixed) }
	for row = 26, 28 do
		for column = 10, 30 do
			local cell = Grid.Cell(id, column, row)
			if #mixed.Marks[id] < 12 + 29 and Grid.CanPaint(mixed, id, cell, "Dig") then
				table.insert(mixed.Marks[id], cell)
			end
		end
	end
	-- The second row of them hangs on the first
	for column = 19, 23 do
		table.insert(mixed.Marks[id], Grid.Cell(id, column, 25))
	end
	print(
		`  out of reach: "{CityWords.Digging(far)}" and "{CityWords.Digging(mixed)}", {Reach.Of(mixed).Stuck} of them`
	)
	for name, size in { phone = { 740, 360 }, small_phone = { 568, 262 } } do
		local w, h = size[1], size[2]
		build(`build_dig_stuck_{name}`, far, w, h, "Touch", id, "Dig", function(view, marks, layout)
			view.SetMode("Paint")
			view.SetPaint(CityFeed.Paint(far, "Dig", 0, nil, true, 2))
			chalk(marks, far, middle(layout))
		end)
		build(`build_dig_some_stuck_{name}`, mixed, w, h, "Touch", id, "Dig", function(view, marks, layout)
			view.SetMode("Paint")
			view.SetPaint(CityFeed.Paint(mixed, "Dig", 0, nil, true, 2))
			chalk(marks, mixed, middle(layout))
		end)
		build(`build_stuck_line_{name}`, far, w, h, "Touch", id, "Place", function(view, marks, layout, goal)
			view.SetMode("Cards")
			view.SetCards(CityFeed.Cards(far, "Homes", id, goal.Kind), "Homes", CityWords.OpenGroups(far), nil)
			view.SetDigging(CityWords.Digging(far))
			chalk(marks, far, middle(layout))
		end)
		build(`build_some_stuck_line_{name}`, mixed, w, h, "Touch", id, "Place", function(view, marks, layout, goal)
			view.SetMode("Cards")
			view.SetCards(CityFeed.Cards(mixed, "Homes", id, goal.Kind), "Homes", CityWords.OpenGroups(mixed), nil)
			view.SetDigging(CityWords.Digging(mixed))
			chalk(marks, mixed, middle(layout))
		end)
	end
	-- As long as the line gets
	build("build_long_line_small_phone", far, 568, 262, "Touch", id, "Place", function(view, marks, layout, goal)
		view.SetMode("Cards")
		view.SetCards(CityFeed.Cards(far, "Homes", id, goal.Kind), "Homes", CityWords.OpenGroups(far), nil)
		view.SetDigging(
			"Nobody can get to these 600 squares yet. Dig a way from a room. A floor under the Mushroom Cellar helps too."
		)
		chalk(marks, far, middle(layout))
	end)
	for name, size in { phone = { 740, 360 }, small_phone = { 568, 262 } } do
		build(`build_dig_long_{name}`, far, size[1], size[2], "Touch", id, "Dig", function(view, marks, layout)
			view.SetMode("Paint")
			local paint = table.clone(CityFeed.Paint(far, "Dig", 0, nil, true, 2))
			paint.Digging =
				"Nobody can get to these 600 squares yet. Dig a way from a room. A floor under the Mushroom Cellar helps too."
			view.SetPaint(paint)
			chalk(marks, far, middle(layout))
		end)
	end
	hud("hud_stuck_toast_phone", far, 740, 360, true, function(view)
		view.Toast(CityWords.StrokeOutOfReach(far, id, far.Marks[id]), "Info", 1e6)
	end)
end

-- The card of a found rune, one for each, and every picture a found place can have
do
	local task = require("@lune/task")
	local Found, Icons = ui("FoundWords"), ui("Icons")
	local Discoveries = Loader.Require("src/shared/Config/DiscoveryConfig.luau")
	local Runes = Loader.Require("src/shared/Config/RuneConfig.luau")
	local function card(name, id, w, h)
		hud(name, village, w, h, true, function(view)
			local found = Found.Discovery(id)
			task.spawn(view.Celebrate, {
				Over = found.Over,
				Title = found.Title,
				Sub = found.Sub,
				Seconds = 1e6,
				Color = found.Color,
				Confetti = true,
				Icon = found.Icon,
			}, true)
		end)
	end
	for id, rune in Runes do
		card(`rune_{string.lower(id)}_phone`, rune.Discovery, 740, 360)
	end
	card("rune_runner_small_phone", Runes.Runner.Discovery, 568, 262)
	card("found_waystone_phone", "WayFen", 740, 360)
	card("found_mill_phone", "DrownedMill", 740, 360)
	local ids = {}
	for id in Discoveries do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		return Discoveries[a].Order < Discoveries[b].Order
	end)
	local w, h = 740, 400
	local box = root(w, h)
	Kit.new(
		"Frame",
		{ Name = "Back", BackgroundColor3 = Theme.Slate, Size = roblox.UDim2.fromScale(1, 1), Parent = box }
	)
	for index, id in ids do
		local column, row = (index - 1) % 8, (index - 1) // 8
		local well = Kit.new("Frame", {
			Name = id,
			BackgroundColor3 = roblox.Color3.fromRGB(255, 226, 160),
			Position = roblox.UDim2.fromOffset(14 + column * 90, 8 + row * 98),
			Size = roblox.UDim2.fromOffset(64, 64),
			ZIndex = 2,
			Parent = box,
		})
		Kit.Corner(well, 16)
		local holder = Kit.Box({
			Name = "Icon",
			Position = roblox.UDim2.fromScale(0.12, 0.12),
			Size = roblox.UDim2.fromScale(0.76, 0.76),
			Parent = well,
		})
		Icons.Draw(holder, Found.Discovery(id).Icon)
		-- And small, as in a list
		local small = Kit.Box({
			Name = "Small",
			Position = roblox.UDim2.fromOffset(14 + column * 90 + 66, 8 + row * 98 + 40),
			Size = roblox.UDim2.fromOffset(20, 20),
			ZIndex = 2,
			Parent = box,
		})
		Icons.Draw(small, Found.Discovery(id).Icon)
		Kit.Label({
			Name = "Name",
			Text = id,
			TextSize = 11,
			Position = roblox.UDim2.fromOffset(6 + column * 90, 8 + row * 98 + 66),
			Size = roblox.UDim2.fromOffset(88, 14),
			ZIndex = 2,
			Parent = box,
		})
	end
	shot("found_icons", box, w, h, "walk")
end

-- Several floors in a cave: the keys at the side, and the golem cut open
for name, size in { computer = { 1400, 820 }, phone = { 740, 338 }, upright = { 390, 720 }, tablet = { 1024, 740 } } do
	for _, mode in { "Look", "Map", "Cards" } do
		local w, h = size[1], size[2]
		local box = root(w, h)
		local view = CityBuildView.new(box, nothing)
		local layout = CityLayout.City(w, h, 5, 3)
		view.Apply(layout, if name == "computer" then "Keys" else "Touch")
		local floors = {
			{ Id = "Chest3", Number = 3, Look = "New", Text = "Raise the ceiling to 16 first.", Can = false },
			{ Id = "Chest2", Number = 2, Look = "Here", Text = "You are here", Can = true },
			{ Id = "Chest", Number = 1, Look = "Open", Text = "Below", Can = true },
		}
		local places = CityFeed.Places(kingdom, nil)
		for _, place in places do
			if place.Id == "Chest" then
				place.Floors = floors
			elseif place.Id == "Skull" or string.find(place.Id, "Arm") or string.find(place.Id, "Leg") then
				local open = place.Id == "LeftArm"
				place.Floors = {
					{ Id = `{place.Id}2`, Number = 2, Look = if open then "Open" else "New", Text = "", Can = true },
					{ Id = place.Id, Number = 1, Look = "Open", Text = "", Can = true },
				}
			end
		end
		view.SetTools({ "Floor", "Road", "Clear" }, "Place", true, true)
		view.SetPlaces(places, "Chest")
		view.SetFloors(floors)
		view.SetGoods(CityWords.Bar(kingdom, layout.GoodsShown))
		view.SetHeader("Chest, floor 2", "Flour, water, fire: a bakery!", 0.3, "3 of 9")
		view.SetCorner(true, false, 0, false)
		view.SetMode(mode)
		if mode == "Cards" then
			local open = {}
			for _, info in CityWords.Groups do
				open[info.Id] = true
			end
			view.SetCards(CityFeed.Cards(kingdom, "Workshops", "Crown", ""), "Workshops", open, nil)
		end
		shot(`floors_{name}_{string.lower(mode)}`, box, w, h, "cave")
		if mode == "Look" then
			view.SetHeader("Dig a room", "Hello, golem! Mark us a room to dig, beside your heart?", 0.3, "3 of 9", {
				Icon = "Dig",
				Text = "Dig a room",
			})
			view.OpenHeader(true)
			shot(`floors_{name}_request`, box, w, h, "cave")
		end
	end
end

-- The page of the town book about cliff villages, as somebody sees it who opened it on a phone
for name, size in { cliffs_upright = Vector2.new(390, 844), cliffs_wide = Vector2.new(844, 390) } do
	local BookView = ui("BookView")
	local state = States.New()
	state.MostPeople, state.Goods.Wood, state.Goods.Stone = 60, 32, 90
	state.Mass = { LeftArm = 5, RightArm = 1, Belly = 4 }
	state.Cliffs = { LeftArm = { "Homes", "Homes", "Garden" }, RightArm = { "Quarry" } }
	local box = root(size.X, size.Y)
	local view = BookView.new(box, nothing)
	view.Set(
		BookView.Read(state, function()
			return 0
		end),
		{ Cliffs = { Page = true } } -- it opens where something is new
	)
	view.Apply(CityLayout.Hud(size.X, size.Y, true, false))
	view.SetOpen(true)
	shot(name, box, size.X, size.Y, "walk")
end

local out = process.args[1] or "/tmp/city_ui.json"
fs.writeFile(out, serde.encode("json", shots))
print(`{#shots} screens in {out}`)
process.exit(0)
