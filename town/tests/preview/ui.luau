-- The kingdom's screens as Roblox would lay them out, written down for ui.mjs. Run from the town folder:
--   lune run tests/preview/ui.luau /tmp/city_ui.json && node tests/preview/ui.mjs /tmp/city_ui.json /tmp
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Stub = require("../ui_stub")
local Loader = Stub.Loader

local States = require("../ui_state")(Loader)
local function ui(name)
	return Loader.Require(`src/client/Ui/{name}.luau`)
end
local CityHud, CityBuildView, CitySheet, CityLayout =
	ui("CityHud"), ui("CityBuildView"), ui("CitySheet"), ui("CityLayout")
local CityWords, CityFeed, CityMarks, Kit, Theme =
	ui("CityWords"), ui("CityFeed"), ui("CityMarks"), ui("Kit"), ui("Theme")
local Requests = Loader.Require("src/shared/Config/KingdomRequestConfig.luau")
local Vector2 = roblox.Vector2

local function color(c)
	return `rgb({math.round(c.R * 255)},{math.round(c.G * 255)},{math.round(c.B * 255)})`
end

local function dump(object)
	local own = Stub.Data[object]
	local size, position, anchor = object.Size, object.Position, object.AnchorPoint
	local node = {
		n = object.Name,
		c = object.ClassName,
		s = { size.X.Scale, size.X.Offset, size.Y.Scale, size.Y.Offset },
		p = { position.X.Scale, position.X.Offset, position.Y.Scale, position.Y.Offset },
		a = { anchor.X, anchor.Y },
		z = object.ZIndex,
		r = object.Rotation,
		b = color(object.BackgroundColor3),
		o = 1 - object.BackgroundTransparency,
		kids = {},
	}
	if object:IsA("TextLabel") and object.Text ~= "" then
		node.t = object.Text
		node.ts = object.TextSize
		node.tc = color(object.TextColor3)
		node.to = 1 - object.TextTransparency
		node.f = if string.find(object.FontFace.Family, "Fredoka") then "h" else "b"
		node.x = object.TextXAlignment.Name
		node.y = object.TextYAlignment.Name
		node.w = object.TextWrapped
		node.l = object.LineHeight
	end
	if object:IsA("ScrollingFrame") then
		node.clip = true
		node.scroll = { object.CanvasPosition.X, object.CanvasPosition.Y }
	end
	if object.ClipsDescendants then
		node.clip = true
	end
	for _, child in own.Children do
		if child:IsA("GuiObject") then
			if child.Visible then
				table.insert(node.kids, dump(child))
			end
		elseif child.ClassName == "UICorner" then
			node.k = { child.CornerRadius.Scale, child.CornerRadius.Offset }
		elseif child.ClassName == "UIStroke" and child.Enabled ~= false then
			node.st = { child.Thickness, color(child.Color) }
		end
	end
	return node
end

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
	view.SetPeople(CityWords.People(state), CityWords.Beds(state), state.Mood, "Hamlet")
	view.SetGoods(CityWords.Bar(state, CityLayout.Hud(w, h, touch, CityWords.ShowsCastle(state)).GoodsShown))
	view.SetCastle(if CityWords.ShowsCastle(state) then state.Castle.Rank else nil)
	local goal = CityWords.Goal(state, Requests[state.Request.Kind])
	view.SetRequest(goal.Text, goal.Share, false, goal.Counted, true)
	local warning = CityWords.Warning(state)
	view.SetWarning(if warning then warning.Text else nil, if warning then warning.Icon else "Alert")
	if CityWords.Most(state) >= 8 then
		view.AddSlot("Battle", "Swords", "Battle", 10, Theme.Plum, function() end)
		view.AddSlot("Deep", "Deep", "Deep", 20, Theme.Sky, function() end)
		view.AddSlot("Expeditions", "Expedition", "Trips", 30, Theme.Leaf, function() end)
	end
	if CityWords.Most(state) >= 100 then
		view.AddSlot("Boarding", "Boarding", "Boarding", 40, Theme.Berry, function() end)
	end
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

local out = process.args[1] or "/tmp/city_ui.json"
fs.writeFile(out, serde.encode("json", shots))
print(`{#shots} screens in {out}`)
process.exit(0)
