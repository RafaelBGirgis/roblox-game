-- The kingdom's screens without Roblox: what they say, what things cost, strokes, where things go, and that nothing on them
-- overlaps or is too small for a thumb. From the town folder: lune run tests/ui_run.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Stub = require("./ui_stub")
local Loader = Stub.Loader
local States = require("./ui_state")(Loader)
local Rules = { Sim = Loader.Require("src/shared/Sim/KingdomSim.luau") }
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
local Strokes, Warn, Land = ui("CityStrokes"), ui("CityWarn"), ui("CityLand")
local Kit = ui("Kit")
local Grid = Loader.Require("src/shared/Grid.luau")
local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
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
	same(Words.Missing(Words.Cost(state, { Planks = 1 }, 0)), "We need 1 more plank.", "one of a thing")
	-- A house that waits to rise shows its sign only once somebody here makes what that costs, or it is there
	do
		local town = States.New()
		town.MostPeople, town.Goods.Planks, town.Goods.Stone, town.Coins = 60, 0, 20, 500
		local house = States.Building(town, "House", "LeftShoulder", 8, 5, { Rise = 1 })
		same(Words.InReach(town, house), false, "no planks, and nobody who saws them")
		same((Words.Rise(town, house) :: any).Text, "First a Sawmill, for planks.", "the card says what comes first")
		States.Building(town, "Sawmill", "LeftShoulder", 14, 5)
		same(Words.InReach(town, house), true, "a sawmill makes them")
		town.Buildings[#town.Buildings] = nil
		town.Goods.Planks = 12
		same(Words.InReach(town, house), true, "the planks are there")
	end
	local road = Words.StrokeCost(KingdomSim.PaintCost("Road"), 12)
	same(road.Wood, 6, "twelve cells of road")
	same(next(Words.StrokeCost(KingdomSim.PaintCost("Dig"), 12)), nil, "digging is free")
	-- Building outside is open from the first minute, by the server's rules too
	local newborn, found = States.New(), 0
	for plot = 1, Grid.Count("LeftShoulder") do
		found += if KingdomSim.CanBuild(newborn, "House", "LeftShoulder", plot, 0) then 1 else 0
	end
	check(found > 0, "a newborn golem can have a house on its shoulder")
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

-- A building without a road hears what is really missing, wherever that is (Ui/CityGap) ---------------------------------

do
	local Gap = ui("CityGap")
	local deck = "RightShoulder"
	local function town()
		local state = States.New()
		state.Open[deck] = true
		return state
	end
	local function lay(state, id, cells)
		local land = state.Land[id]
		local now = land.Cells
		for _, cell in cells do
			now = Grid.Set(now, cell, "r")
		end
		state.Land[id] = { Cells = now, Found = land.Found }
	end
	-- A house on the right shoulder, and the cells of a road from its door along its row to the way into the chest
	local way = nil
	for cell = 1, Grid.Count(deck) do
		local to = Grid.WayTo(deck, cell)
		if to and to.Grid == "Chest" then
			way = cell
		end
	end
	local wayColumn, wayRow = Grid.At(deck, way)
	local state = town()
	local house, road = nil, nil
	for turn = 0, 3 do
		local plot = Grid.Cell(deck, wayColumn + 9, wayRow - 3)
		local door = Grid.Front(deck, "House", plot, turn)[2]
		local column, row = Grid.At(deck, door)
		if house == nil and row > select(2, Grid.At(deck, plot)) then
			house = States.Building(state, "House", deck, wayColumn + 9, wayRow - 3, { Turn = turn, Lacks = "Road" })
			road = {}
			for at = row, wayRow do
				table.insert(road, Grid.Cell(deck, column, at))
			end
			for at = column - 1, wayColumn + 1, -1 do
				table.insert(road, Grid.Cell(deck, at, wayRow))
			end
		end
	end
	check(house ~= nil and #road >= 6, "a house on the right shoulder, some way from the way into the chest")
	check(Grid.Reach(state)[house.Id] == nil, "nothing leads to it")
	-- No road at all
	local gap = Gap.Find(state, house)
	check(gap ~= nil, "something is missing")
	same(gap.Kind, "Door", "no road beside it")
	same(gap.Grid, deck, "on its own shoulder")
	same(gap.Tool, "Road", "a road closes it")
	check(
		#gap.Cells >= #road - 2 and #gap.Cells <= #road,
		`about as many squares as lie between door and way: {#gap.Cells}`
	)
	check(table.find(Grid.Doors(deck, "House", house.Plot, house.Turn), gap.Cells[1]) ~= nil, "from its side")
	same(gap.Next, "Chest", "towards the chest")
	check(gap.More > 0, "and more is missing behind it")
	local words = Words.Lacks(house, state)
	check(string.find(words, "^No road touches it") ~= nil, words)
	check(string.find(words, `{#gap.Cells} squares of road to the way into the Chest`) ~= nil, words)
	check(string.find(words, "storehouse") == nil, `a town without a storehouse hears of none: {words}`)
	-- A road that leaves the door and stops half way
	local half = table.move(road, 1, 3, 1, {})
	lay(state, deck, half)
	gap = Gap.Find(state, house)
	same(gap.Kind, "Short", "a road is there, and ends too early")
	same(#gap.Cells, #road - 3, "by what is left of the way")
	same(gap.Cells[1], road[4], "from where it ends")
	words = Words.Lacks(house, state)
	check(string.find(words, "^Its road ends") ~= nil and string.find(words, "Chest") ~= nil, words)
	-- The road reaches the way: now the rock in the chest is what is missing, 13 squares of it
	lay(state, deck, road)
	check(Grid.Reach(state)[house.Id] == nil, "the road reaches the pit, and still nothing leads to the heart")
	gap = Gap.Find(state, house)
	same(gap.Kind, "Far", "the gap is somewhere else")
	same(gap.Grid, "Chest", "in the chest")
	same(gap.Tool, "Dig", "the pick closes it")
	-- Straight along the tunnel's row it is 13 squares to the first cave; round the corner of the cave it is 12
	local rock = #gap.Cells
	same(rock, 12, "the fewest squares of rock that join it")
	same(gap.More, 0, "and nothing else")
	local there = Grid.WayTo(deck, way).Cell
	local column, row = Grid.At("Chest", gap.Cells[1])
	local wc, wr = Grid.At("Chest", there)
	check(math.abs(column - wc) + math.abs(row - wr) == 1, "beginning beside the way to the shoulder")
	for _, cell in gap.Cells do
		same(string.sub(state.Land.Chest.Cells, cell, cell), "0", "all of it is rock")
	end
	words = Words.Lacks(house, state)
	same(
		words,
		"The road is fine, but 12 squares of rock in the Chest are in the way. Dig through!",
		"the card names it"
	)
	same(Words.Lacks(house), "No road leads here from your heart. Draw one.", "without the kingdom: the old words")
	-- The warning for the whole kingdom names it in a few words
	for index = 1, UiConfig.WarnCutOff do
		States.Building(state, "House", deck, 3 + index * 4, 30, { Lacks = "Road" })
	end
	local warning = Words.Warning(state)
	check(warning ~= nil and warning.Key == "Road", "the kingdom is warned")
	check(string.find(warning.Text, "storehouse") == nil, `without a word of storehouses: {warning.Text}`)
	check(string.find(warning.Text, "Rock in the Chest") ~= nil, `and with the place: {warning.Text}`)
	same(warning.Building, house.Id, "it leads to the first of them")
	-- Asked ten times a second: the land is searched once, and again only when it changes
	local searches = Gap.Searches
	local began = os.clock()
	for _ = 1, 100 do
		Gap.Find(state, house)
	end
	local took = (os.clock() - began) / 100
	same(Gap.Searches, searches, "asking again searches nothing")
	check(took < 0.002, `and costs next to nothing: {took * 1000} ms`)
	-- Dug through: nothing is missing
	local dug = state.Land.Chest.Cells
	for index, cell in gap.Cells do
		if index < #gap.Cells then
			dug = Grid.Set(dug, cell, "1")
		end
	end
	state.Land.Chest = { Cells = dug, Found = dug }
	began = os.clock()
	gap = Gap.Find(state, house)
	took = os.clock() - began
	same(Gap.Searches, searches + 1, "new land is searched once")
	print(`  CityGap: a search of the whole land takes {math.round(took * 1e4) / 10} ms`)
	check(took < 0.1, `a search took {took} s`)
	same(#gap.Cells, 1, "one square is left")
	check(string.find(Words.Lacks(house, state), "1 square of rock") ~= nil, Words.Lacks(house, state))
	dug = Grid.Set(dug, gap.Cells[1], "1")
	state.Land.Chest = { Cells = dug, Found = dug }
	check(Grid.Reach(state)[house.Id] ~= nil, "dug through: the house is joined")
	same(Gap.Find(state, house), nil, "and nothing is missing")
	-- A cellar in the chest behind rock
	local cave = town()
	local hollow = cave.Land.Chest.Cells
	for row = 10, 12 do
		for column = 8, 12 do
			hollow = Grid.Set(hollow, Grid.Cell("Chest", column, row), "1")
		end
	end
	cave.Land.Chest = { Cells = hollow, Found = hollow }
	local cellar = States.Building(cave, "MushroomCellar", "Chest", 10, 10, { Lacks = "Road" })
	gap = Gap.Find(cave, cellar)
	check(
		gap ~= nil and gap.Kind == "Short" and gap.Tool == "Dig" and gap.Grid == "Chest",
		"rock between it and the heart"
	)
	words = Words.Lacks(cellar, cave)
	check(string.find(words, "squares of rock are in the way of its tunnel") ~= nil, words)
	-- However far and wherever: the words fit on a card
	for _, id in Grid.Ids do
		for _, kind in { "Door", "Short", "Far" } do
			for _, tool in { if Grid.Of(id).Kind == "Cave" then "Dig" else "Road" } do
				local cells = table.create(113, 1)
				local text =
					Gap.Words(house, { Kind = kind, Grid = id, Cells = cells, Tool = tool, Next = id, More = 0 })
				check(#text <= 92, `{#text} letters: {text}`)
				text = Gap.Words(cellar, { Kind = kind, Grid = id, Cells = cells, Tool = tool, Next = id, More = 0 })
				check(#text <= 92, `{#text} letters: {text}`)
			end
		end
	end
end

-- Where a district is first looked at: at its way in, whatever leads on from it ---------------------------------------

do
	local state = States.New()
	for id in state.Open do
		state.Open[id] = true
	end
	for _, id in { "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Skull" } do
		local entrance = CityMath.Entrance(id)
		check(entrance ~= nil and Grid.IsWay(id, entrance), `{id} has a way in`)
		same(CityMath.Home(state, id), entrance, `an untouched {id} opens at its way in`)
	end
	same(CityMath.Entrance("Chest"), nil, "the chest is where the heart is")
	same(select(2, Grid.At("Skull", CityMath.Entrance("Skull"))), 1, "the skull's is in its bottom row")
	-- A little is dug beside it: the view stays there, and the way on to the crown at the top does not count
	local cells = state.Land.Skull.Cells
	local column = Grid.At("Skull", CityMath.Entrance("Skull"))
	for row = 2, 4 do
		cells = Grid.Set(cells, Grid.Cell("Skull", column, row), "1")
	end
	state.Land.Skull = { Cells = cells, Found = cells }
	local _, row = Grid.At("Skull", CityMath.Home(state, "Skull"))
	check(row <= 3, `the first tunnel in the skull is looked at, not the middle of the rock: row {row}`)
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
			-- Nobody asks for a way to a place that hasn't opened yet
			local to = string.match(request.Goal, "^Join:(%w+)$")
			local asked = to == nil or state.Open[to] == true
			check(not asked or Words.Leads(goal) ~= still, `{age}: "Show me" leads somewhere for {id} ({request.Goal})`)
			if goal and goal.Kind and goal.Grid then
				check(Words.PlaceReason(goal.Kind, goal.Grid) == nil, `{id} is shown where it can stand`)
			end
			if goal and goal.Tool and goal.Grid then
				local cave = Words.IsCave(goal.Grid)
				local digs = table.find({ "Dig", "Unmark", "Fill", "Floor", "Raise" }, goal.Tool) ~= nil
				check(cave == digs, `{id}: {goal.Tool} in {goal.Grid}`)
			end
			check(#request.Text <= 74, `{id} is short enough: {#request.Text}`)
		end
	end
	local state = States.New()
	local goal = Words.Goal(state, Requests.FirstDig)
	same(goal.Grid, "Chest", "the first request is inside")
	same(goal.Tool, "Dig", "and it is about digging")
	local town = States.Kingdom()
	for id, level in { 1, 2 } do
		table.insert(town.Buildings, {
			Id = 9000 + id,
			Kind = "Storehouse",
			Grid = "Chest",
			Plot = 1,
			Turn = 0,
			Level = level,
			Health = 1,
			Progress = 1,
			Work = 1,
		})
	end
	town.Request = { Id = 1, Kind = "FinerStore", Progress = 0.5 }
	same(Words.Goal(town, Requests.FinerStore).Building, 9002, "the finest store is the one to raise")
	town.Request = { Id = 1, Kind = "Wonder", Progress = 0 }
	local wonder = Words.Goal(town, Requests.Wonder).Kind
	check(wonder ~= nil and not Words.Has(town, wonder), "a wonder that isn't there yet")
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
	same(table.concat(Words.Tools(new, "Chest"), " "), "Dig Unmark Fill Floor Clear", "and inside")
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
	local wait = UiConfig.WarnWait
	same(warn(nil, 0), nil, "quiet")
	same(warn(water, 1), nil, "what may mend itself is not worth a word yet")
	same(warn(nil, 2), nil, "and it did")
	same(warn(water, 3), nil, "so it starts from the beginning")
	same(warn(water, 3 + wait), water, "a warning shows when it lasts")
	same(warn(nil, 5 + wait), water, "and stays long enough to read")
	same(warn(road, 6 + wait), water, "also when there is another")
	same(warn(nil, 3 + wait + UiConfig.WarnHold), nil, "then it goes")
	same(warn(water, 20), nil, "and does not come back at once")
	same(warn(water, 20 + wait), nil, "not even if it lasts")
	same(warn(road, 30), nil, "another one may")
	same(warn(road, 30 + wait), road, "once it has lasted as well")
	same(warn(flood, 31 + wait), flood, "a flood does not wait")
	same(warn(flood, 500), flood, "nor does it rest")
	same(warn(nil, 600), nil, "until it is over")
	warn(water, 601)
	same(warn(water, 601 + wait), water, "later the first may come again")
	same(warn(water, 602 + wait + UiConfig.WarnShow), nil, "but it rests after it has been read")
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
	-- A wide stroke from far away: rock is only marked, also where it touches nothing yet
	local column, row = Grid.At(id, rock[1])
	local path = CityMath.Line(id, Vector2.new(0.5, row - 0.5), Vector2.new(column - 0.5, row - 0.5))
	path = CityMath.Brush(id, path, 2)
	strokes.Begin(id, "Dig")
	local count = strokes.Paint(path, state)
	check(count >= 8, `a stroke marks: {count}`)
	same(strokes.Paint(path, state), 0, "what is marked is not marked again")
	same(strokes.Cells(id), server, "nothing is dug yet")
	same(#strokes.Marks()[id], count, "all of it waits")
	clock += 1
	local stroke = strokes.End()
	strokes.Step()
	same(#sent, 1, "one batch for a stroke")
	same(#sent[1].Cells, count, "with all of it")
	-- The server's old picture arrives late: the marks stay on screen
	local late = { Land = { [id] = { Cells = server, Found = server } } }
	strokes.Meet(late)
	same(#late.Marks[id], count, "an older state does not undo it")
	-- Then it agrees, and the first is dug
	local waits = table.clone(stroke.Cells)
	local first = table.remove(waits, 1)
	local now = Grid.Set(server, first, "1")
	local said = { Land = { [id] = { Cells = now, Found = now } }, Marks = { [id] = waits } }
	strokes.Meet(said)
	same(strokes.Unpaid("Dig"), 0, "agreed")
	same(strokes.OldestSent(), nil, "nothing on its way")
	same(#strokes.Marks()[id], count - 1, "one less to dig")
	state.Land[id], state.Marks = said.Land[id], said.Marks
	-- Back: marks go, and what is dug is filled again
	check(strokes.CanUndo(id) and not strokes.CanRedo(id), "it can be undone")
	same(strokes.Undo(id, state), count, "undo takes all of it back")
	same(strokes.Cells(id), server, "the rock is as it was")
	same(strokes.Marks(), nil, "and nothing waits")
	check(strokes.CanRedo(id), "it can be done again")
	same(strokes.Redo(id, state), count, "redo marks it again")
	check(strokes.CanUndo(id) and not strokes.CanRedo(id), "and that can be undone")
	strokes.Undo(id, state)
	strokes.Carve(id, { rock[1] }, "Dig", state)
	check(not strokes.CanRedo(id), "a new stroke ends what could be done again")
	-- Refused
	strokes = fresh()
	state = States.New()
	strokes.Meet(state)
	strokes.Carve(id, { rock[1] }, "Dig", state)
	clock += 1
	strokes.Step()
	strokes.Refused()
	same(strokes.Marks(), nil, "refused marks go away")
	-- Unmark, and back
	strokes.Carve(id, { rock[1], rock[2], rock[3] }, "Dig", state)
	same(strokes.Carve(id, { rock[2] }, "Unmark", state), 1, "one stays rock")
	same(table.concat(strokes.Marks()[id], " "), `{rock[1]} {rock[3]}`, "the others keep their order")
	same(strokes.Undo(id, state), 1, "undone")
	same(#strokes.Marks()[id], 3, "three wait again")
	-- Never too much at once
	local all = {}
	for cell = 1, Grid.Count(id) do
		table.insert(all, cell)
	end
	local many, why = strokes.Carve(id, all, "Dig", state)
	same(many, config("TownConfig").Kingdom.Digging.MostMarks - 3, "marks end at the most there may be")
	check(why ~= nil and string.find(why, "600") ~= nil, `and it says so: {why}`)
	-- Fill, floor and clear, and their way back
	strokes = fresh()
	state = States.New()
	local open = {}
	for cell = 1, Grid.Count(id) do
		if Grid.IsDug(server, cell) and Land.CanPaint(state, id, cell, "Floor") then
			table.insert(open, cell)
		end
	end
	check(#open > 20, `floors can be laid beside the heart: {#open}`)
	strokes.Meet(state)
	same(strokes.Carve(id, { open[1], open[2] }, "Floor", state), 2, "a floor")
	same(string.sub(strokes.Cells(id), open[1], open[1]), "2", "is there at once")
	same(strokes.Carve(id, { open[1] }, "Fill", state), 1, "it can be filled")
	strokes.Undo(id, state)
	same(#strokes.Marks()[id], 1, "undoing a fill asks for digging")
	same(strokes.Undo(id, state), 1, "undoing the floor takes away what is left of it")
	same(string.sub(strokes.Cells(id), open[2], open[2]), "1", "and leaves the cave")
	-- Undo takes back one stroke, the last on that part of the golem, and never an older one in its place
	do
		strokes = fresh()
		state = States.New()
		strokes.Meet(state)
		local deck = "LeftShoulder"
		same(strokes.Carve(id, { rock[1] }, "Dig", state), 1, "a mark in the chest")
		same(strokes.Carve(id, { rock[2] }, "Dig", state), 1, "and another")
		clock += 1
		strokes.Step()
		-- The server took both, and then the second is no longer marked: nothing is left of that stroke
		local said = { Land = { [id] = { Cells = server, Found = server } }, Marks = { [id] = { rock[1], rock[2] } } }
		strokes.Meet(said)
		said = { Land = { [id] = { Cells = server, Found = server } }, Marks = { [id] = { rock[1] } } }
		strokes.Meet(said)
		state.Marks = said.Marks
		same(table.concat(strokes.Marks()[id], " "), tostring(rock[1]), "one mark waits")
		same(strokes.Undo(id, state), 0, "undo of a stroke nothing is left of changes nothing")
		same(table.concat(strokes.Marks()[id], " "), tostring(rock[1]), "least of all the stroke before it")
		check(strokes.CanUndo(id), "that one is the next")
		-- A road on the shoulder since then: undo in the chest is still the chest's
		local ground = nil
		for cell = 1, Grid.Count(deck) do
			if ground == nil and Land.CanPaint(state, deck, cell, "Road") then
				ground = cell
			end
		end
		same(strokes.Carve(deck, { ground }, "Road", state), 1, "then a road on the shoulder")
		check(strokes.CanUndo(id) and strokes.CanUndo(deck), "both parts have something to undo")
		same(strokes.Undo(id, state), 1, "in the chest: the mark")
		same(strokes.Marks(), nil, "nothing waits any more")
		same(string.sub(strokes.Cells(deck), ground, ground), "r", "the road on the shoulder stays")
		check(not strokes.CanUndo(id) and strokes.CanUndo(deck), "and can still be taken back there")
		same(strokes.Undo(deck, state), 1, "on the shoulder: the road")
		-- Rock comes back only where it walls nobody in, and the stroke says why the rest stays
		strokes = fresh()
		local lived = States.New()
		local cells = lived.Land[id].Cells
		local shaft = { Grid.Cell(id, 23, 26), Grid.Cell(id, 23, 25), Grid.Cell(id, 23, 24) }
		local spur = { Grid.Cell(id, 24, 25), Grid.Cell(id, 25, 25) }
		strokes.Meet(lived)
		same(strokes.Carve(id, shaft, "Dig", lived), 3, "a shaft is marked")
		same(strokes.Carve(id, spur, "Dig", lived), 2, "and a spur off it")
		for _, cell in { shaft[1], shaft[2], shaft[3], spur[1], spur[2] } do
			cells = Grid.Set(cells, cell, "1")
		end
		for row = 21, 23 do
			for column = 22, 24 do
				cells = Grid.Set(cells, Grid.Cell(id, column, row), "1")
			end
		end
		lived.Land[id] = { Cells = cells, Found = cells }
		local home = States.Building(lived, "House", id, 23, 21)
		clock += 1
		strokes.Step()
		strokes.Meet(lived)
		check(Grid.Reach(lived)[home.Id] ~= nil, "the people dug it and live at its foot")
		local back, why = strokes.Undo(id, lived)
		same(back, 2, "undo of the spur fills it, from its end")
		lived.Land[id] = { Cells = strokes.Cells(id), Found = cells }
		back, why = strokes.Undo(id, lived)
		same(back, 0, "undo of the shaft fills nothing")
		same(why, "People live behind there.", "and says why")
		check(Grid.Reach(lived)[home.Id] ~= nil, "the house is not walled in")
		-- The Fill brush from the mouth of a tunnel: the rest again from the other end
		strokes = fresh()
		local hollow = States.New()
		cells = hollow.Land[id].Cells
		for _, cell in shaft do
			cells = Grid.Set(cells, cell, "1")
		end
		hollow.Land[id] = { Cells = cells, Found = cells }
		strokes.Meet(hollow)
		local count, said2, first = strokes.Carve(id, shaft, "Fill", hollow)
		clock += 1
		strokes.Step()
		same(count, 3, "an empty tunnel is filled whichever end the brush begins at")
		local paid = Rules.Sim.Paint(hollow, id, sent[1] and sent[1].Cells or shaft, "Fill")
		same(paid, 3, `the server takes them in that order: {said2} {first}`)
	end
	-- Limits: a very long day of digging stays inside the remote's limit
	local remote = config("RemoteConfig").Paint
	strokes = fresh()
	strokes.Meet(state)
	for index = 1, 40 do
		strokes.Carve(id, { rock[index % 2 + 1] }, if index % 4 < 2 then "Dig" else "Unmark", state)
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
	-- Brush and box
	local at = Grid.Cell("Chest", 10, 10)
	same(#CityMath.Brush("Chest", { at }, 3), 9, "a wide brush")
	same(#CityMath.Brush("Chest", { at, at + 1 }, 3), 12, "every cell once")
	same(#CityMath.Brush("Chest", { 1 }, 3), 4, "cut off at the corner")
	local box = CityMath.BoxOf("Chest", Vector2.new(4.5, 9.2), Vector2.new(1.1, 5.9))
	local cells = CityMath.Fill("Chest", box, Vector2.new(4.5, 9.2))
	same(#cells, 20, "a rectangle from corner to corner")
	same(cells[1], Grid.Cell("Chest", 5, 10), "begins where the finger did")
	same(CityMath.BoxOf("Chest", Vector2.new(-9, -9), Vector2.new(-1, 50)), nil, "beside the rock there is none")
	local edge = CityMath.EdgeWay(Vector2.new(5, 100), { X = 0, Y = 0, W = 200, H = 200 }, 30)
	check(edge.X < -0.5 and edge.Y == 0, "at the left edge the view goes left")
	-- How a drag and the land belong together
	for _, id in Grid.Ids do
		local way = Vector2.new(0.3, -0.7)
		local back = CityMath.Slide(id, CityMath.Unslide(id, way, 20, 50), 20, 50)
		check((back - way).Magnitude < 1e-4, `{id}: there and back`)
	end
end

-- The screen and the server: the same cells, the same words --------------------------------------------------------------------

-- Every brush over every part of the golem, in kingdoms rich and poor, with a house, floors and marks in the way: what
-- CityStrokes takes of a stroke is what KingdomSim.Paint takes of it, it says the same about it, and the batches it sends
-- leave the server with the land and the marks the screen shows.
do
	local TOOLS = { "Dig", "Unmark", "Fill", "Floor", "Road", "Water", "Wall", "Clear" }
	local MOST = config("TownConfig").Kingdom.Digging.MostMarks
	local chest = "Chest"
	-- A kingdom the sim made, twice the same: one for the server, one for the screen
	local made = {}
	local function copy(value)
		if type(value) ~= "table" then
			return value
		end
		local result = {}
		for key, item in value do
			result[key] = copy(item)
		end
		return result
	end
	local function kingdom(prepare)
		local state = made[prepare]
		if state == nil then
			state = KingdomSim.new(1, "Test")
			state.Goods.Wood, state.Goods.Bricks = 30, 3
			for _, id in Grid.Ids do
				state.Open[id] = Grid.Of(id).Kind == "Deck" or id == chest or id == "Skull"
			end
			prepare(state)
			made[prepare] = state
		end
		return copy(state)
	end
	local function hall(state) -- a house on a floor in a hall, a floor beside it, and marks around
		local plot, _, rock = Grid.FindRoom(state, chest, "House")
		KingdomSim.DigNow(state, chest, rock)
		local column, row = Grid.At(chest, plot)
		local high = {}
		for up = 1, 4 do
			for aside = -3, 3 do
				table.insert(high, Grid.Cell(chest, column + aside, row + up))
				table.insert(high, Grid.Cell(chest, column + aside, row - up))
			end
		end
		KingdomSim.DigNow(state, chest, high)
		local bounds = CityMath.Bounds(chest, "House", plot, 0)
		local under = {}
		for c = bounds.Left - 1, bounds.Right do
			table.insert(under, Grid.Cell(chest, c, bounds.Bottom))
		end
		KingdomSim.Paint(state, chest, under, "Floor")
		local built, why = KingdomSim.Build(state, "House", chest, plot, 0)
		check(built, `a house stands on a floor in the hall: {why}`)
		-- And one on the rock
		plot, _, rock = Grid.FindRoom(state, chest, "House")
		KingdomSim.DigNow(state, chest, rock)
		built, why = KingdomSim.Build(state, "House", chest, plot, 0)
		check(built, `and another on the rock: {why}`)
		KingdomSim.Paint(state, chest, { 1, 2, 3, Grid.Cell(chest, 5, 5) }, "Dig")
		state.Goods.Wood, state.Goods.Bricks = 30, 3
	end
	local kingdoms = {
		New = function() end,
		Hall = hall,
		Poor = function(state)
			hall(state)
			state.Goods.Wood, state.Goods.Bricks = 0.6, 0
		end,
		Full = function(state) -- nearly as many marks as there may be
			local cells = {}
			for cell = 1, Grid.Count(chest) do
				table.insert(cells, cell)
			end
			KingdomSim.Paint(state, chest, cells, "Dig")
			same(KingdomSim.MarkCount(state), MOST, "the chest holds all the marks there may be")
			KingdomSim.Paint(state, chest, { state.Marks[chest][1], state.Marks[chest][2] }, "Unmark")
		end,
	}
	local function marksOf(state, id)
		return table.concat((state.Marks and state.Marks[id]) or {}, " ")
	end
	local strokesTried, refusals, plenty, short = 0, {}, 0, 0
	for name, prepare in kingdoms do
		for _, id in { chest, "Skull", "LeftArm", "LeftShoulder", "Back" } do
			local count = Grid.Count(id)
			local orders = { All = {}, Back = {}, Some = {} }
			for cell = 1, count do
				table.insert(orders.All, cell)
				table.insert(orders.Back, count + 1 - cell)
				if cell % 7 == 3 or cell % 11 == 0 then
					table.insert(orders.Some, cell)
				end
			end
			-- Only where something is in the way, so that there is a reason to give
			local lived = kingdom(prepare)
			orders.Heart, orders.Houses, orders.Around = {}, {}, {}
			for cell = 1, count do
				if Grid.IsHeart(id, cell) then
					table.insert(orders.Heart, cell)
				end
			end
			for _, building in lived.Buildings do
				local bounds = CityMath.Bounds(building.Grid, building.Kind, building.Plot, building.Turn)
				for column = bounds.Left, bounds.Right do
					for row = bounds.Bottom - 1, bounds.Top + 1 do
						local inside = row >= bounds.Bottom and row <= bounds.Top
						if building.Grid == id and Grid.Within(id, column, row) then
							table.insert(if inside then orders.Houses else orders.Around, Grid.Cell(id, column, row))
						end
					end
				end
			end
			for _, tool in TOOLS do
				for order, cells in orders do
					if #cells == 0 or (id ~= chest and order ~= "All") then
						continue -- the chest has every rule; elsewhere it is about what a brush is for there
					end
					local what = `{name}, {tool} on {id} ({order})`
					-- The server, asked for all of it at once
					local whole = kingdom(prepare)
					local wanted, said = KingdomSim.Paint(whole, id, cells, tool)
					-- The screen, with the goods it knows of; as CityController's `afford` without anything else on its way
					local server, client = kingdom(prepare), kingdom(prepare)
					local batches = {}
					local strokes = Strokes.new({
						Send = function(grid, list, brush)
							table.insert(batches, { Grid = grid, Cells = table.clone(list), Tool = brush })
						end,
						Show = function() end,
						Lost = function() end,
						Afford = function(brush, much)
							local cost = Words.StrokeCost(KingdomSim.PaintCost(brush), much)
							local missing = Words.Missing(Words.Cost(client, cost, 0))
							return missing == nil, missing
						end,
					})
					strokes.Meet(client)
					local took, why = strokes.Carve(id, cells, tool, client)
					strokesTried += 1
					if took ~= wanted or why ~= said then
						check(false, `{what}: the screen takes {took} and says {why}, the server {wanted} and {said}`)
						continue
					end
					passed += 1
					if why then
						refusals[why] = true
						plenty += if why == Strokes.Plenty then 1 else 0
						short += if string.find(why, "We need") then 1 else 0
					end
					local shownLand, shownMarks = strokes.Cells(id), marksOf({ Marks = strokes.Marks() }, id)
					-- What it sends: little enough each time, and all of it is taken. Nobody answers here, so the screen
					-- gives the stroke up in the end; what it showed before that counts.
					local taken, complaint = 0, nil
					for _ = 1, 40 do
						clock += 3
						strokes.Step()
					end
					check(not strokes.Busy(), `{what}: everything is sent`)
					for _, batch in batches do
						check(#batch.Cells <= config("SendConfig").PaintMostCells, `{what}: cells in a batch`)
						local done, problem = KingdomSim.Paint(server, batch.Grid, batch.Cells, batch.Tool)
						taken += done
						complaint = complaint or problem
					end
					same(taken, took, `{what}: the server takes what was sent`)
					same(complaint, nil, `{what}: and has nothing to say against it`)
					check(server.Land[id].Cells == shownLand, `{what}: the same land`)
					check(marksOf(server, id) == shownMarks, `{what}: the same marks`)
				end
			end
		end
	end
	check(strokesTried >= 250, `strokes compared: {strokesTried}`)
	check(plenty > 0, "the most of marks was met")
	check(short > 0, "and goods ran out")
	for _, wanted in
		{
			Strokes.Plenty,
			"That holds up the House.",
			"Your heart needs that space.",
			"The House is in the way.",
			"Dig there first.",
			"opens when",
		}
	do
		local met = false
		for why in refusals do
			met = met or string.find(why, wanted, 1, true) ~= nil
		end
		check(met, `a stroke was refused with "{wanted}"`)
	end
	-- What a brush may do to one cell, with the marks the screen knows of
	local state = kingdom(hall)
	local marked = state.Marks[chest][1]
	local free
	for cell = 1, Grid.Count(chest) do
		if not table.find(state.Marks[chest], cell) and Grid.CanMark(state, chest, cell) then
			free = cell
			break
		end
	end
	same(Land.CanPaint(state, chest, marked, "Dig"), false, "what is marked is not marked again")
	same(Land.CanPaint(state, chest, marked, "Unmark"), true, "but it can be unmarked")
	same(Land.CanPaint(state, chest, free, "Dig"), true, "rock can be marked")
	same(Land.CanPaint(state, chest, free, "Unmark"), false, "and there is nothing to unmark")
	same(Land.CanPaint(state, chest, free, "Dig", { [free] = true }), false, "a mark on its way counts")
	same(Land.CanPaint(state, chest, marked, "Dig", {}), true, "and so does one that is on its way out")
	for cell = 1, Grid.Count(chest) do
		for _, tool in TOOLS do
			local ok, why = Land.CanPaint(state, chest, cell, tool)
			local wanted, said = KingdomSim.CanPaint(state, chest, cell, tool)
			if tool == "Dig" and table.find(state.Marks[chest], cell) then
				wanted, said = false, nil
			end
			if ok ~= wanted or why ~= said then
				check(false, `{tool} at {cell}: the screen says {ok}, {why}, the server {wanted}, {said}`)
			end
		end
	end
	passed += 1
	-- A stroke chains: rock far from every cave, each cell beside the last, all in one stroke
	local far = kingdom(kingdoms.New)
	local strokes = Strokes.new({
		Send = function() end,
		Show = function() end,
		Lost = function() end,
		Afford = function()
			return true, nil
		end,
	})
	strokes.Meet(far)
	strokes.Begin(chest, "Dig")
	local chain = 0
	for column = 1, 6 do
		local cell = Grid.Cell(chest, column, 1)
		check(not Grid.CanPaint(far, chest, cell, "Dig"), "nobody could dig there yet")
		chain += strokes.Paint({ cell }, far)
		chain += strokes.Paint({ cell }, far) -- the finger rests: not twice
	end
	same(chain, 6, "a stroke goes on from its own marks")
	same(marksOf({ Marks = strokes.Marks() }, chest), "1 2 3 4 5 6", "in the order of the finger")
	same(Strokes.Why(strokes.End()), nil, "and there is nothing to say against it")
end

-- Floors: a house in the middle of a high hall -----------------------------------------------------------------------------

do
	local state = States.New()
	local id = "Chest"
	local cells = state.Land[id].Cells
	for row = 2, 16 do
		for column = 4, 14 do
			cells = Grid.Set(cells, Grid.Cell(id, column, row), "1")
		end
	end
	state.Land[id] = { Cells = cells, Found = cells }
	local ground = CityMath.Snap(state, id, "House", Grid.Cell(id, 9, 3), 0, false)
	check(ground.Fits, "on the ground it just fits")
	local spot = CityMath.Snap(state, id, "House", Grid.Cell(id, 9, 11), 0, false)
	check(not spot.Fits and spot.Floor ~= nil and spot.Dig == nil, `high up it asks for a floor: {spot.Reason}`)
	if spot.Floor then
		same(#spot.Floor, CityConfig.House.Fit.W, "as wide as the house")
		same(({ Grid.At(id, spot.Plot) })[2], 11, "right there")
		for _, cell in spot.Floor do
			cells = Grid.Set(cells, cell, "2")
		end
		local after = CityMath.With(state, id, cells)
		check(Grid.Fits(after, id, "House", spot.Plot, 0), "then it fits")
		table.insert(after.Buildings, {
			Id = 5,
			Kind = "House",
			Grid = id,
			Plot = spot.Plot,
			Turn = 0,
			Level = 1,
			Health = 1,
			Progress = 1,
			Work = 1,
		})
		local ok, why = Land.CanPaint(after, id, spot.Floor[1], "Clear")
		check(not ok and why ~= nil, "its floor stays while it stands")
	end
	same(Land.Dug(States.New()), 0, "a newborn golem has dug nothing")
	check(Land.IsLearning(States.New()) and not Land.IsLearning(state), "after a hall the hints are over")
	-- Rock beside open space, which the people can get to; the rest is told apart further down
	local function inReach(of, grid, most)
		local cells = {}
		for cell = 1, Grid.Count(grid) do
			if #cells < most and Grid.CanPaint(of, grid, cell, "Dig") then
				table.insert(cells, cell)
			end
		end
		return cells
	end
	state.Open.LeftArm = true
	state.Marks, state.DigRate = { [id] = inReach(state, id, 3), LeftArm = inReach(state, "LeftArm", 1) }, 0.5
	same(#state.Marks[id] + #state.Marks.LeftArm, 4, "four squares that can be dug, in two caves")
	same(Words.Digging(state), "4 squares left, about 8 s", "how long it takes")
	state.DigRate = 0
	check(string.find(Words.Digging(state), "nobody") ~= nil, "nobody to dig")
	state.Marks = nil
	same(Words.Digging(state), nil, "nothing to dig")
end

-- Rock that nobody can get to ----------------------------------------------------------------------------------------

do
	local Reach = ui("CityReach")
	local id = "Chest"
	local info = Grid.Of(id)
	local function rock(state, grid, column, row)
		local cell = Grid.Cell(grid, column, row)
		return string.sub(state.Land[grid].Cells, cell, cell) == "0" and not Grid.CanPaint(state, grid, cell, "Dig")
	end
	-- A block of rock that touches no room, as far from the heart as it gets
	local function island(state, wide, high)
		for row = 2, info.Rows - high - 1 do
			for column = 2, info.Columns - wide - 1 do
				local free = true
				for y = row - 1, row + high do
					for x = column - 1, column + wide do
						free = free and rock(state, id, x, y)
					end
				end
				if free then
					local cells = {}
					for y = row, row + high - 1 do
						for x = column, column + wide - 1 do
							table.insert(cells, Grid.Cell(id, x, y))
						end
					end
					return cells
				end
			end
		end
		error("no rock for an island")
	end
	local function reachable(state, most)
		local cells = {}
		for cell = 1, Grid.Count(id) do
			if #cells < most and Grid.CanPaint(state, id, cell, "Dig") then
				table.insert(cells, cell)
			end
		end
		return cells
	end

	local state = States.New()
	local far = island(state, 4, 3)
	state.Marks, state.DigRate = { [id] = table.clone(far) }, 0.5
	local reach = Reach.Of(state)
	same(reach.Marks, 12, "twelve are marked")
	same(reach.Stuck, 12, "and nobody gets to any of them")
	same(
		Words.Digging(state),
		"Nobody can get to these 12 squares yet. Dig a way from a room.",
		"the line says so plainly, and what helps"
	)
	check(Reach.Of(state) == reach, "asked again, it is not worked out again")
	same(Words.StrokeOutOfReach(state, id, far), Words.Digging(state), "a stroke of them is told in the same words")
	same(
		Words.StrokeOutOfReach(state, id, { far[1] }),
		"Nobody can get to this square yet. Dig a way from a room.",
		"one"
	)
	same(Words.StrokeOutOfReach(state, id, { 1 }), nil, "nothing to say about what is not marked")
	-- Some that can be dug besides: the time is for those only
	local near = reachable(state, 4)
	same(#near, 4, "rock beside the first cave")
	for _, cell in near do
		table.insert(state.Marks[id], cell)
	end
	check(Reach.Of(state) ~= reach, "new marks are looked at anew")
	same(Reach.Of(state).Stuck, 12, "the far ones stay out of reach")
	same(Words.Digging(state), "4 squares left, about 8 s. Nobody can get to 12 more yet.", "both, briefly")
	same(Words.StrokeOutOfReach(state, id, near), nil, "a stroke that can be dug needs no word")
	same(Words.StrokeOutOfReach(state, id, { near[1], far[1] }), nil, "nor one of which a part can be")
	same(Words.StrokeOutOfReach(state, id, far), Words.OutOfReach(Reach.Count(state, id, far)), "the far ones do")
	state.DigRate = 0
	check(
		string.find(Words.Digging(state), "nobody is free to dig. Nobody can get to 12 more yet.", 1, true),
		"no diggers"
	)
	state.DigRate = 0.5
	-- A way of marks from a room to the island: then all of it is dug in time
	do
		local column, row = Grid.At(id, far[1])
		local way = {}
		local heart = config("GridConfig").Heart
		local toColumn, toRow = heart.Left, heart.Bottom
		while column ~= toColumn do
			column += if toColumn > column then 1 else -1
			table.insert(way, Grid.Cell(id, column, row))
		end
		while row ~= toRow do
			row += if toRow > row then 1 else -1
			table.insert(way, Grid.Cell(id, column, row))
		end
		local joined = table.clone(state)
		joined.Marks = { [id] = table.clone(far) }
		for _, cell in way do
			if Grid.CanMark(joined, id, cell) and not table.find(joined.Marks[id], cell) then
				table.insert(joined.Marks[id], cell)
			end
		end
		same(Reach.Of(joined).Stuck, 0, "with a way of marks from the heart nothing is out of reach")
		same(Words.OutOfReach(Reach.Count(joined)), nil, "and there is nothing to say")
		check(string.find(Words.Digging(joined), "squares left, about") ~= nil, "but how long it takes")
	end
	-- Many of them: signs on forty at most, spread over all
	do
		local many = States.New()
		local block = island(many, 12, 9)
		many.Marks = { [id] = block }
		local signs = Reach.Signs(many, id, UiConfig.StuckSigns)
		same(#signs, UiConfig.StuckSigns, "as many signs as there may be")
		check(UiConfig.StuckSigns <= 40, "which is not more than forty")
		local seen, rows = {}, {}
		for _, cell in signs do
			check(table.find(block, cell) ~= nil and not seen[cell], "each on another cell that is out of reach")
			seen[cell] = true
			local _, row = Grid.At(id, cell)
			rows[row] = true
		end
		local count = 0
		for _ in rows do
			count += 1
		end
		same(count, 9, "in every row of the block")
		same(#Reach.Signs(state, id, UiConfig.StuckSigns), 12, "few are all shown")
		same(#Reach.Signs(many, "LeftArm", UiConfig.StuckSigns), 0, "none where nothing is marked")
	end
	-- Rock that holds up a house: a floor helps, and it says so only there
	do
		local built = States.New()
		built.Goods.Wood = 500
		local plot, _, dig = Grid.FindRoom(built, id, "House")
		check(plot ~= nil, "room for a house")
		for _, cell in dig do
			built.Land[id].Cells = Grid.Set(built.Land[id].Cells, cell, "1")
		end
		check(Grid.Fits(built, id, "House", plot, 0), "the house fits")
		local column, row = Grid.At(id, plot)
		States.Building(built, "House", id, column, row)
		local under = plot - info.Columns
		same(string.sub(built.Land[id].Cells, under, under), "0", "it stands on rock")
		check(not Grid.CanMark(built, id, under), "which may not go")
		built.Marks, built.DigRate = { [id] = { under } }, 1
		same(Reach.Of(built).Stuck, 1, "so nobody digs it")
		same(
			Words.Digging(built),
			"Nobody can get to this square yet. Put a floor under the House first.",
			"a floor helps there"
		)
		local floored = table.clone(built)
		floored.Land = table.clone(built.Land)
		floored.Land[id] = { Cells = Grid.Set(built.Land[id].Cells, plot, "2"), Found = built.Land[id].Found }
		check(Grid.CanPaint(floored, id, under, "Dig"), "with the floor the rules let it go")
		same(Reach.Of(floored).Stuck, 0, "and so does the helper")
		same(Words.Digging(floored), "1 square left, about 1 s", "then it is counted")
		-- Far rock and held rock together
		local both = table.clone(built)
		both.Marks = { [id] = { under } }
		for _, cell in island(built, 2, 2) do
			table.insert(both.Marks[id], cell)
		end
		same(
			Words.Digging(both),
			"Nobody can get to these 5 squares yet. Dig a way from a room. A floor under the House helps too.",
			"both kinds"
		)
		same(
			Words.StrokeOutOfReach(both, id, island(built, 2, 2)),
			"Nobody can get to these 4 squares yet. Dig a way from a room.",
			"a stroke of far rock alone hears nothing of floors"
		)
	end
	-- A closed district
	do
		local closed = States.New()
		local arm = nil
		for _, grid in Grid.Ids do
			if Grid.Of(grid).Kind == "Cave" and not closed.Open[grid] then
				arm = arm or grid
			end
		end
		check(arm ~= nil, "a cave that is closed at first")
		closed.Marks = { [arm] = { Grid.Cell(arm, 2, 2) } }
		same(Reach.Of(closed).Stuck, 1, "nobody digs in a closed district")
		local said = Words.Digging(closed)
		check(said and string.find(said, "opens when") ~= nil, `and the line says when it opens: {said}`)
	end

	-- The helper against the rules: random land, floors, buildings and marks, and what KingdomSim.Step digs of them
	local seed = 20261225
	local function random(most)
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed // 65536 % most + 1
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
	local caves = {}
	for _, grid in Grid.Ids do
		if Grid.Of(grid).Kind == "Cave" then
			table.insert(caves, grid)
		end
	end
	local KINDS = { "House", "CaveLamp", "Bunk", "GlowCaps", "MushroomCellar", "CaveLamp" }
	local cases, withStuck, withDug, withHeld, withFloor, stuckSum, dugSum = 0, 0, 0, 0, 0, 0, 0
	for case = 1, 160 do
		local town = KingdomSim.new(-case, "Test")
		town.Goods.Wood = 500
		for _, grid in caves do
			if random(3) == 1 then
				town.Open[grid] = true
			end
		end
		-- Rooms
		local used = {}
		for _ = 1, random(6) do
			local grid = caves[if random(3) > 1 then 1 else random(#caves)]
			local shape = Grid.Of(grid)
			local left, bottom = random(shape.Columns), random(shape.Rows)
			local cells = town.Land[grid].Cells
			for row = bottom, math.min(shape.Rows, bottom + random(6) - 1) do
				for column = left, math.min(shape.Columns, left + random(9) - 1) do
					local cell = Grid.Cell(grid, column, row)
					if string.sub(cells, cell, cell) == "0" then
						cells = Grid.Set(cells, cell, "1")
					end
				end
			end
			town.Land[grid].Cells = cells
			used[grid] = true
		end
		used.Chest = true
		local grids = {}
		for grid in used do
			table.insert(grids, grid)
		end
		table.sort(grids)
		-- Buildings where the rules let them stand, and floors where they may lie
		local wantedBuildings = random(6) - 1
		for _ = 1, 300 do
			local grid = grids[random(#grids)]
			local kind = KINDS[random(#KINDS)]
			local plot = random(Grid.Count(grid))
			if #town.Buildings < wantedBuildings and Grid.Fits(town, grid, kind, plot, 0) then
				local column, row = Grid.At(grid, plot)
				States.Building(town, kind, grid, column, row)
			end
		end
		for _ = 1, random(12) do
			local grid = grids[random(#grids)]
			local cell = random(Grid.Count(grid))
			if Grid.CanPaint(town, grid, cell, "Floor") then
				town.Land[grid].Cells = Grid.Set(town.Land[grid].Cells, cell, "2")
			end
		end
		-- Marks: blocks and crooked ways of rock, by the rules or (every third town) wherever there is rock
		local byRules = case % 3 ~= 0
		local wanted = {}
		-- Every fourth town only marks a way that begins where digging can begin
		local onlyNear = case % 4 == 0
		if onlyNear then
			local starts = {}
			for cell = 1, Grid.Count(id) do
				if Grid.CanPaint(town, id, cell, "Dig") then
					table.insert(starts, cell)
				end
			end
			local column, row = Grid.At(id, starts[random(#starts)])
			local cells = {}
			for _ = 1, random(60) do
				local cell = Grid.Cell(id, column, row)
				if string.sub(town.Land[id].Cells, cell, cell) ~= "0" or not Grid.CanMark(town, id, cell) then
					break
				end
				table.insert(cells, cell)
				local way = random(4)
				column = math.clamp(column + (if way == 1 then 1 elseif way == 2 then -1 else 0), 1, info.Columns)
				row = math.clamp(row + (if way == 3 then 1 elseif way == 4 then -1 else 0), 1, info.Rows)
			end
			KingdomSim.Paint(town, id, cells, "Dig")
		end
		for _ = 1, if onlyNear then 0 else random(7) do
			local grid = grids[random(#grids)]
			local shape = Grid.Of(grid)
			local cells = {}
			if random(2) == 1 then
				local left, bottom = random(shape.Columns), random(shape.Rows)
				for row = bottom, math.min(shape.Rows, bottom + random(5) - 1) do
					for column = left, math.min(shape.Columns, left + random(7) - 1) do
						table.insert(cells, Grid.Cell(grid, column, row))
					end
				end
			else
				local column, row = random(shape.Columns), random(shape.Rows)
				for _ = 1, random(40) do
					table.insert(cells, Grid.Cell(grid, column, row))
					local way = random(4)
					column = math.clamp(column + (if way == 1 then 1 elseif way == 2 then -1 else 0), 1, shape.Columns)
					row = math.clamp(row + (if way == 3 then 1 elseif way == 4 then -1 else 0), 1, shape.Rows)
				end
			end
			-- Not always the nearest first
			if random(2) == 1 then
				for index = 1, #cells // 2 do
					cells[index], cells[#cells + 1 - index] = cells[#cells + 1 - index], cells[index]
				end
			end
			if byRules then
				KingdomSim.Paint(town, grid, cells, "Dig")
			else
				wanted[grid] = wanted[grid] or {}
				for _, cell in cells do
					local now = string.sub(town.Land[grid].Cells, cell, cell)
					if now == "0" and not table.find(wanted[grid], cell) then
						table.insert(wanted[grid], cell)
					end
				end
			end
		end
		if not byRules then
			-- And the rock that buildings stand on, which the rules would not let a stroke mark
			-- with the rock beside it, from where the digging would come
			for _, building in town.Buildings do
				local shape = Grid.Of(building.Grid)
				local column, row = Grid.At(building.Grid, building.Plot)
				local list = wanted[building.Grid] or {}
				if row > 1 and random(2) == 1 then
					for beside = math.max(1, column - 3), math.min(shape.Columns, column + 3) do
						local under = Grid.Cell(building.Grid, beside, row - 1)
						local now = string.sub(town.Land[building.Grid].Cells, under, under)
						if now == "0" and not table.find(list, under) then
							table.insert(list, under)
							wanted[building.Grid] = list
						end
					end
				end
			end
			town.Marks = if next(wanted) then wanted else nil
		end
		if town.Marks == nil then
			continue
		end
		cases += 1
		town.Totals.Dug = if random(2) == 1 then 0 else 100
		-- What the helper says
		local told = Reach.Of(town)
		local stuck, marked = {}, 0
		for grid, cells in told.Cells do
			for _, cell in cells do
				stuck[`{grid} {cell}`] = true
			end
		end
		local all = {}
		for grid, cells in town.Marks do
			for _, cell in cells do
				marked += 1
				table.insert(all, { Grid = grid, Cell = cell })
			end
		end
		same(told.Marks, marked, `town {case}: every mark is counted`)
		same(Reach.Count(town).Stuck, told.Stuck, `town {case}: the count agrees with the list`)
		for grid, of in told.Of do
			for _, why in of do
				withHeld += if why.Far then 0 else 1
				withFloor += if why.Floor then 1 else 0
			end
		end
		-- What the people dig, given all the time they need
		local idle, steps = 0, 0
		while town.Marks and idle < 3 and steps < 4000 do
			local before = KingdomSim.MarkCount(town)
			KingdomSim.Step(town, CALM, 5)
			steps += 1
			idle = if town.Digging == nil and KingdomSim.MarkCount(town) == before then idle + 1 else 0
		end
		check(steps < 4000, `town {case}: the digging comes to an end`)
		local left = {}
		for grid, cells in town.Marks or {} do
			for _, cell in cells do
				left[`{grid} {cell}`] = true
			end
		end
		local wrong = 0
		for _, mark in all do
			local name = `{mark.Grid} {mark.Cell}`
			local dug = Grid.IsDug(town.Land[mark.Grid].Cells, mark.Cell)
			-- Out of reach by the helper: still marked and still rock. All others: dug, and no mark left.
			if stuck[name] then
				wrong += if left[name] and not dug then 0 else 1
			else
				wrong += if dug and not left[name] then 0 else 1
			end
		end
		same(
			wrong,
			0,
			`town {case}: the helper and the digging agree on all {marked} marks ({told.Stuck} out of reach)`
		)
		withStuck += if told.Stuck > 0 then 1 else 0
		withDug += if told.Stuck < marked then 1 else 0
		stuckSum += told.Stuck
		dugSum += marked - told.Stuck
	end
	print(
		`  out of reach: {cases} random towns, {withStuck} with rock out of reach ({stuckSum} cells), {withDug} with digging ({dugSum} cells), {withHeld} cells held, a floor would free {withFloor}`
	)
	check(cases >= 120, `enough towns with marks: {cases}`)
	check(withStuck >= 30 and withDug >= 30, `both kinds are among them: {withStuck} and {withDug}`)
	check(cases - withStuck >= 10, `and towns where all of it is dug: {cases - withStuck}`)
	check(stuckSum >= 300 and dugSum >= 300, `many cells of both kinds: {stuckSum} and {dugSum}`)
	check(withHeld >= 1, `and rock that holds something up: {withHeld}`)
	check(withFloor >= 1, `some of which a floor would free: {withFloor}`)
	-- Cheap enough for every change: all the marks there may be, far from any room
	do
		local full = States.New()
		local block = {}
		for cell = 1, Grid.Count(id) do
			local column, row = Grid.At(id, cell)
			local inside = column > 1 and column < info.Columns and row > 1 and row < info.Rows
			if #block < 600 and inside and rock(full, id, column, row) then
				table.insert(block, cell)
			end
		end
		full.Marks = { [id] = block }
		same(#block, config("TownConfig").Kingdom.Digging.MostMarks, "as many marks as there may be")
		local began = os.clock()
		for round = 1, 20 do
			full.Marks = { [id] = table.clone(block) }
			table.remove(full.Marks[id], round)
			same(Reach.Of(full).Stuck, #block - 1, "all of them out of reach")
		end
		local each = (os.clock() - began) / 20
		print(`  out of reach: {math.floor(each * 1e5) / 100} ms for 600 marks, worked out anew`)
		began = os.clock()
		for _ = 1, 200 do
			Reach.Of(full)
		end
		print(`  and {math.floor((os.clock() - began) / 200 * 1e6)} us when nothing changed`)
	end
end

-- Bridges in the book ---------------------------------------------------------------------------------------------------

do
	local Book, Links = ui("BookView"), config("LinkConfig")
	local Sim = Loader.Require("src/shared/Sim/KingdomSim.luau")
	local state = Sim.new(1, "Test")
	local function page()
		for _, found in
			Book.Read(state, function()
				return 0
			end)
		do
			if found.Key == "Links" then
				return found
			end
		end
		return nil
	end
	for id in state.Open do
		state.Open[id] = id == "LeftShoulder"
	end
	check(page() == nil, "no page for bridges before two towns are open")
	state.Open.Back = true
	state.Goods.Wood, state.Goods.Stone = 0, 0
	local entry = page().Entries[1]
	check(#page().Entries == 1 and entry.Id == "LeftBack", "one page entry for the one link that can be built")
	check(entry.Link.Word == "Build" and not entry.Link.Can, "it can't be built without goods")
	check(string.find(entry.Extra, "20 wood") ~= nil, `it says what it costs: {entry.Extra}`)
	state.Goods.Wood, state.Goods.Stone = 60, 60
	check(page().Entries[1].Link.Can, "with goods it can")
	Sim.Link(state, "LeftBack")
	entry = page().Entries[1]
	check(entry.Link.Word == "Improve", "then it can be improved")
	check(string.find(entry.Text, "No street") ~= nil, `it asks for a street: {entry.Text}`)
	state.Links.LeftBack = #Links.Levels
	check(page().Entries[1].Link == nil, "and at last there is nothing left to do")

	-- All words fit on the cards, on a phone held upright too
	local function lines(text, size, wide)
		local count, at = 1, 0
		for _, word in string.split(text, " ") do
			local long = #word * size * 0.58
			if at > 0 and at + long > wide then
				count, at = count + 1, 0
			end
			at += long + size * 0.28
		end
		return count
	end
	for id in state.Open do
		state.Open[id] = true
	end
	for _, level in { 0, 1, 2 } do
		state.Links = {}
		for id in Links.Links do
			state.Links[id] = if level > 0 then level else nil
		end
		for _, size in { { 336, 620 }, { 640, 351 }, { 820, 620 } } do
			local root = Kit.Box({ Name = "Root", Size = roblox.UDim2.fromOffset(size[1], size[2]) })
			local nothing = function() end
			local book = Book.new(root, {
				Close = nothing,
				Turn = nothing,
				Preview = nothing,
				Pick = nothing,
				Pack = nothing,
				Link = nothing,
				Settle = nothing,
			})
			book.Set({ page() }, { Links = { LeftBack = true } })
			book.Apply({ Page = { X = 0, Y = 0, W = size[1], H = size[2] } })
			book.SetOpen(true)
			local cards = 0
			for _, card in root:GetDescendants() do
				if card.Name ~= "Card" then
					continue
				end
				cards += 1
				for _, name in { "Text", "Extra" } do
					local label = card:FindFirstChild(name)
					local wide = card.Size.X.Offset + label.Size.X.Offset
					local high = label.Size.Y.Offset + card.Size.Y.Offset * label.Size.Y.Scale
					local need = lines(label.Text, label.TextSize, wide) * label.TextSize * 1.3
					check(need <= high, `{size[1]} wide, {name}: "{label.Text}" needs {need} of {high}, {wide} wide`)
				end
			end
			check(cards == 5, `{cards} cards for five links at {size[1]}`)
		end
	end
end

-- Found places and runes: the card's words and pictures ---------------------------------------------------------------

do
	local Found, Icons = ui("FoundWords"), ui("Icons")
	local Discoveries, Runes = config("DiscoveryConfig"), config("RuneConfig")
	local places, pictures = 0, {}
	for id, place in Discoveries do
		places += 1
		local card = Found.Discovery(id)
		check(card ~= nil, `{id} has a card`)
		check(Icons.Exists(card.Icon), `{id}: its picture {card.Icon} exists`)
		check(card.Icon ~= "Places", `{id} has a picture of its own kind, not the signpost`)
		check(Icons.Exists(id), `{id}: the book finds a picture under its id`)
		-- The picture is really drawn: shapes inside its box
		local holder = Kit.Box({ Name = "Icon", Size = roblox.UDim2.fromOffset(64, 64) })
		Icons.Draw(holder, card.Icon)
		local shapes = holder:GetChildren()
		check(#shapes >= 3, `{id}: its picture is made of shapes: {#shapes}`)
		local sign = {}
		for _, shape in shapes do
			local at, size = shape.Position, shape.Size
			check(
				at.X.Scale >= 0
					and at.Y.Scale >= 0
					and at.X.Scale + size.X.Scale <= 1.001
					and at.Y.Scale + size.Y.Scale <= 1.001,
				`{id}: a shape of its picture stays inside the box`
			)
			same(shape.Rotation, 0, `{id}: nothing in it is turned, so it can stand in a list`)
			local c = shape.BackgroundColor3
			table.insert(sign, `{at.X.Scale} {at.Y.Scale} {size.X.Scale} {size.Y.Scale} {c.R} {c.G} {c.B}`)
		end
		if not place.Waystone then
			local key = table.concat(sign, "|")
			check(pictures[key] == nil, `{id} looks like no other: {pictures[key]}`)
			pictures[key] = id
		end
		if place.Deed then
			same(card.Over, "A rune wakes!", `{id}: a rune is no hidden place`)
		else
			same(card.Over, "New place on your map!", `{id}: a place is found`)
			same(card.Title, place.Name, `{id}: by its name`)
			same(card.Sub, place.Story, `{id}: with its story`)
		end
	end
	check(places >= 31, `all the places: {places}`)
	same(Found.Discovery("Nowhere"), nil, "an id this client does not know has no card")
	local runes = 0
	for id, rune in Runes do
		runes += 1
		local card = Found.Discovery(rune.Discovery)
		check(card ~= nil and Discoveries[rune.Discovery] ~= nil, `the rune {id} is kept as a found place`)
		same(card.Title, rune.Name, `{id}: the card names the rune`)
		same(card.Icon, rune.Discovery, `{id}: with its own picture`)
		local percent = `{math.floor(rune.Share * 100 + 0.5)}%`
		check(
			string.find(card.Sub, percent, 1, true) ~= nil,
			`{id}: what it gives, with {percent} from its Share: {card.Sub}`
		)
		same(card.Sub, rune.Text, `{id}: which is what RuneConfig says today`)
		-- The number follows the Share, whatever the text says
		local other = table.clone(rune)
		other.Share = 0.25
		check(string.find(Found.Gives(other), "25%", 1, true) ~= nil, `{id}: another Share, another number`)
		check(
			string.find(Found.Gives(other), percent, 1, true) == nil or percent == "25%",
			`{id}: and the old one is gone`
		)
		other.Ready = false
		same(Found.Gives(other), nil, `{id}: a rune that is not ready promises nothing`)
		-- The colour it glows in on the golem is in its picture
		local holder = Kit.Box({ Name = "Icon", Size = roblox.UDim2.fromOffset(64, 64) })
		Icons.Draw(holder, card.Icon)
		local glows = false
		for _, shape in holder:GetChildren() do
			glows = glows or shape.BackgroundColor3 == rune.Color
		end
		check(glows, `{id}: its picture has the rune's colour`)
	end
	same(runes, 4, "four runes")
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
								local fine = Grid.Fits(after, id, kind, spot.Plot, 0)
									or Land.FloorFor(after, id, kind, spot.Plot) ~= nil
								check(fine, `{kind} fits once {id} {cell} is dug`)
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
		local info, wrong, hidden = Grid.Of(id), 0, 0
		for cell = 1, Grid.Count(id) do
			local place = Grid.Place(id, cell)
			local from: any
			if info.Kind == "Cave" then
				place = Vector3.new(place.X, place.Y + 0.023, CityMath.Front(id))
				from = place + Vector3.new(0.3, 0.4, if info.Faces == "Back" then 6 else -6)
			else
				from = place + Vector3.new(0.3, 5, if id == "Back" then 5 else -4)
			end
			local at = CityMath.Hit(id, from, (place - from).Unit, false)
			local met = if at then CityMath.CellAt(id, at) else nil
			if met ~= cell and met and GridConfig.Mountains[id] and Grid.Place(id, met).Y > place.Y then
				-- Behind the brow of a mountain: from this side the pointer meets the higher ground that hides the cell.
				-- From above the cell itself is met
				hidden += 1
				from = place + Vector3.new(0.02, 5, -0.03)
				at = CityMath.Hit(id, from, (place - from).Unit, false)
				met = if at then CityMath.CellAt(id, at) else nil
			end
			if met ~= cell then
				wrong += 1
			end
		end
		same(wrong, 0, `cells missed on {id}`)
		check(hidden < Grid.Count(id) / 4, `{id}: {hidden} cells lie behind a brow from the front`)
		check(GridConfig.Mountains[id] ~= nil or hidden == 0, `{id}: cells are hidden without a mountain`)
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
			check(seen > 0.02, `{id}: a step {way} goes that way ({seen})`)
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

-- While a phone is turned the screen has sizes nobody plays at: they must not break anything
for w = 60, 560, 25 do
	for _, touch in { true, false } do
		local ok, hud = pcall(Layout.Hud, w, 785, touch, true)
		check(ok and #hud.Slots == 4, `a screen {w} wide for a moment: {hud}`)
	end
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
				Map = hud.Map,
				Outside = hud.Build,
				Inside = hud.Inside,
				Jump = hud.Jump,
				Stick = hud.Stick,
			}
			if castle then
				boxes.Castle = hud.Castle
			end
			same(hud.Inside.Y, hud.Build.Y, `{where}: the two ways stand side by side`)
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
				{ "People", "Goods", "Request", "Warning", "Outside", "Inside", "Slot1", "Slot2", "Slot3", "Slot4" }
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
	view.SetTools(Words.Tools(kingdom, "Crown"), "Place", true, true)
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
		Place = "Put a floor here",
		Keys = false,
	})
	sweep(`{w}x{h} hold`, root, w, h)
	view.SetMode("Paint")
	view.SetTools(Words.Tools(kingdom, "Chest"), "Dig", true, true)
	-- The line that counts what is left to dig, short and as long as it gets: over no key, and on the screen
	for _, text in
		{
			"34 squares left, about 40 s",
			"134 squares left, about 2 min. Nobody can get to 112 more yet.",
			"Nobody can get to these 600 squares yet. Dig a way from a room. A floor under the Mushroom Cellar helps too.",
		}
	do
		view.SetDigging(text)
		local line = nil
		for _, entry in Stub.Rects(root, w, h) do
			line = if entry.Path == "/Digging" then entry else line
		end
		check(line ~= nil, `{w}x{h}: the digging line is shown`)
		if line then
			inside(`{w}x{h} digging line`, "/Digging", line, w, h)
			for _, key in keysOf(root, w, h) do
				check(not Layout.Overlap(line, key), `{w}x{h}: the digging line ({#text} letters) lies over {key.Path}`)
			end
		end
	end
	view.SetDigging("34 squares left, about 40 s")
	kingdom.Marks, kingdom.DigRate = { Chest = { 1, 2, 3 } }, 1
	for _, tool in Words.Tools(kingdom, "Chest") do
		view.SetPaint(Feed.Paint(kingdom, tool, 0, nil, true, 2))
		sweep(`{w}x{h} tool {tool}`, root, w, h)
	end
	kingdom.Marks = nil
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
		hud.SetGrowth(0.9)
		for index, name in { "Battle", "Deep", "Expeditions", "Boarding" } do
			hud.AddSlot(name, "Deep", name, index, roblox.Color3.new(1, 0, 0), function() end)
		end
		sweep(`{w}x{h} hud`, box, w, h)
	end
	local box = Kit.Box({ Name = "Root", Size = roblox.UDim2.fromOffset(w, h) })
	local sheet = Sheet.new(box, nothing)
	sheet.Apply(Layout.Hud(w, h, true, true))
	sheet.Set(Feed.Sheet(kingdom))
	for _, page in { "Goods", "People", "Castle", "Path" } do
		sheet.Open(page)
		sweep(`{w}x{h} sheet {page}`, box, w, h)
	end
end

-- What a card says about levels: the level it has, and what the next one gives by the rules -------------------------------

do
	local Core = Loader.Require("src/shared/Sim/Kingdom/Core.luau")
	local KingdomLayout = Loader.Require("src/shared/Sim/Kingdom/Layout.luau")
	local BoardingSim = Loader.Require("src/shared/Sim/BoardingSim.luau")
	local PeopleConfig, TownConfig = config("PeopleConfig"), config("TownConfig")

	local function numbers(text)
		local found = {}
		for number in string.gmatch(text, "%d+%.?%d*") do
			table.insert(found, tonumber(number))
		end
		return found
	end
	local function rich()
		local state = States.New()
		state.MostPeople, state.Coins = 1e6, 1e9
		for good in GoodsConfig do
			state.Goods[good] = 1e6
		end
		return state
	end
	-- A test's own count of lines, word by word, with the width the screens reckon for a letter
	local function linesOf(text, size, width)
		local lines, at = 1, 0
		for word in string.gmatch(text, "%S+") do
			local wide = (#word + 1) * size * 0.57
			if at > 0 and at + wide > width then
				lines, at = lines + 1, 0
			end
			at += wide
		end
		return lines
	end

	local rising = {}
	for kind, entry in CityConfig do
		if entry.Levels then
			table.insert(rising, kind)
		end
	end
	table.sort(rising)
	same(#rising, 10, "kinds that have levels")
	local said = {}
	for _, kind in rising do
		local entry = CityConfig[kind]
		local top = #entry.Levels + 1
		same(top, if kind == "Keep" then 6 else 3, `levels of a {kind}`)
		for level = 1, top do
			local where = `{kind} at level {level}`
			local state = rich()
			local building = States.Building(state, kind, "LeftShoulder", 8, 5, { Level = level })
			Core.Refresh(state)
			local grade = Words.Grade(building)
			check(grade ~= nil, `{where}: its card names a level`)
			if grade == nil then
				continue
			end
			same(grade.Text, `Level {level} of {top}`, `{where}: the level`)
			if level == top then
				same(grade.Next, nil, `{where}: nothing comes after the top`)
				check(Words.Rise(state, building) == nil, `{where}: no key to raise it`)
				check(not KingdomSim.CanRise(state, building.Id), `{where}: the rules agree that it is the top`)
				continue
			end
			local next = grade.Next
			check(type(next) == "string" and #next > 10, `{where}: it says what comes next`)
			if type(next) ~= "string" then
				continue
			end
			said[kind] = said[kind] or next
			-- The same in a few words, for a full card on a small screen
			local brief = grade.Brief
			check(type(brief) == "string" and #brief > 10 and #brief < #next, `{where}: a short way to say it: {brief}`)
			check(
				type(brief) == "string" and string.find(brief, "nil") == nil and string.find(brief, "nan") == nil,
				`{where}: {brief}`
			)
			check(string.find(next, "nil") == nil and string.find(next, "nan") == nil, `{where}: {next}`)
			check(string.find(next, "\u{2014}") == nil, `{where}: no long dashes`)
			-- Before and after by the rules themselves
			local limits = table.clone(state.Limits)
			local reach = (entry.Range or 0) * Core.Worth(building)
			local beds = BoardingSim.Room(state)
			local arrows = (entry.Defence or 0) * Core.Worth(building)
			local castle = KingdomLayout.Castle(state).Rank
			local ok, reason = KingdomSim.Rise(state, building.Id)
			check(ok, `{where}: it rises: {reason}`)
			same(building.Level, level + 1, `{where}: one level up`)
			local wanted = {}
			if entry.Stock then
				local most = 0
				for good, limit in state.Limits do
					most = math.max(most, limit - limits[good])
				end
				check(most > 0, `{where}: the stores grow`)
				check(string.find(next, "stores hold up to") ~= nil, `{where}: it speaks of the stores`)
				check(string.find(grade.Brief or "", "stores %+") ~= nil, `{where}: in short, too`)
				table.insert(wanted, most)
			end
			if entry.Serves and entry.Range then
				local more = entry.Range * Core.Worth(building) - reach
				check(more > 0, `{where}: it reaches further`)
				check(string.find(next, "steps? further") ~= nil, `{where}: it speaks of its reach`)
				table.insert(wanted, more)
			end
			if entry.Soldiers then
				local more = BoardingSim.Room(state) - beds
				check(more > 0, `{where}: more soldiers fit`)
				check(string.find(next, "more soldiers?%.") ~= nil, `{where}: it speaks of soldiers`)
				check(string.find(next, "rrows") == nil, `{where}: barracks shoot no arrows`)
				table.insert(wanted, more)
			elseif entry.Defence then
				local after = entry.Defence * Core.Worth(building)
				check(after > arrows, `{where}: it shoots harder`)
				check(string.find(next, "rrows hit") ~= nil, `{where}: it speaks of arrows`)
				table.insert(wanted, after)
				table.insert(wanted, arrows)
			end
			local rank = KingdomLayout.Castle(state).Rank
			same(
				string.find(next, "astle rank %+") ~= nil,
				rank > castle,
				`{where}: a castle rank only when there is one`
			)
			if rank > castle then
				table.insert(wanted, rank - castle)
			end
			if kind == "Keep" then
				same(rank > castle, level + 1 == TownConfig.Kingdom.CastleKeepLevel, `{where}: the Keep's rank`)
			end
			if entry.Upkeep > 0 then
				check(string.find(next, "pkeep %+") ~= nil, `{where}: it speaks of upkeep`)
				table.insert(wanted, entry.Upkeep * (level + 1) - entry.Upkeep * level)
			end
			check(#wanted > 0, `{where}: the next level gives something real`)
			local found = numbers(next)
			same(#found, #wanted, `{where}: numbers in "{next}"`)
			for index, number in wanted do
				same(found[index], number, `{where}: number {index} in "{next}"`)
			end
			same(string.find(next, " 1 steps") or string.find(next, " 1 more soldiers"), nil, `{where}: one of a thing`)
		end
	end
	-- A house rises by a rank: who lives there then, and how many
	for level = 1, #PeopleConfig.Order do
		local where = `house at level {level}`
		local state = rich()
		local house = States.Building(state, "House", "LeftShoulder", 8, 5, { Level = level, Rise = 1 })
		Core.Refresh(state)
		local rank = PeopleConfig.Order[level]
		state.People[rank] = state.Homes[rank]
		local grade = Words.Grade(house)
		check(grade ~= nil, `{where}: its card names a level`)
		if grade == nil then
			continue
		end
		same(grade.Text, `Level {level} of {#PeopleConfig.Order}`, `{where}: the level`)
		same(grade.Of, CityConfig.House.MaxLevel, `{where}: as many levels as the rules know`)
		if level == #PeopleConfig.Order then
			same(grade.Next, nil, `{where}: nothing comes after the top`)
			check(Words.Rise(state, house) == nil, `{where}: no key to raise it`)
			continue
		end
		local next = grade.Next
		check(type(next) == "string", `{where}: it says what comes next`)
		if type(next) ~= "string" then
			continue
		end
		said[`House {level}`] = next
		check(string.find(next, "nil") == nil, `{where}: {next}`)
		local before = state.Homes[rank]
		local above = PeopleConfig.Order[level + 1]
		local ok, reason = KingdomSim.Rise(state, house.Id)
		check(ok, `{where}: it rises: {reason}`)
		local found = numbers(next)
		same(#found, 2, `{where}: numbers in "{next}"`)
		same(found[1], state.Homes[above], `{where}: beds after it rose`)
		same(found[2], state.Homes[above] - before, `{where}: more beds than before`)
		same(state.Homes[rank], 0, `{where}: nobody of the old rank has a bed there`)
		check(
			string.find(next, PeopleConfig.Ranks[above].Name, 1, true) ~= nil,
			`{where}: it names who lives there then`
		)
		check(state.People[above] > 0, `{where}: they moved up`)
		check(string.find(next, "%d more people%.$") ~= nil, `{where}: more than one more`)
	end
	if process.env.SHOW_LEVELS then
		for kind, text in said do
			print(kind, text)
		end
	end

	-- On every screen: the level and the next level stand on the card, whole, over the keys, with the longest reason
	local function show(where, view, root, w, h, state, building, mayRoll)
		view.SetMode("Building")
		view.SetBuilding(Feed.Inspect(state, building, Feed.RepairWood(state, building), false))
		local grade = Words.Grade(building)
		local rects = Stub.Rects(root, w, h)
		local byName, keys = {}, {}
		for _, entry in rects do
			local name = string.match(entry.Path, "^/Panel/Building/About/(%a+)$")
				or string.match(entry.Path, "^/Panel/Building/About/Body/(%a+)$")
			if name then
				byName[name] = entry
			elseif entry.Object:IsA("TextButton") and string.find(entry.Path, "^/Panel/Building/") then
				table.insert(keys, entry)
			end
		end
		local body, level, next, rise = byName.Body, byName.Level, byName.Next, byName.RiseText
		check(body ~= nil and level ~= nil, `{where}: the card has a body and a level`)
		if body == nil or level == nil or grade == nil then
			return
		end
		same(level.Object.Text, grade.Text, `{where}: the level on the card`)
		same(next ~= nil, grade.Next ~= nil, `{where}: the next level on the card`)
		same(rise ~= nil, Words.Rise(state, building) ~= nil, `{where}: why it can or cannot rise`)
		check(#keys >= 2, `{where}: keys on the card`)
		check(
			level.W >= linesOf(level.Object.Text, level.Object.TextSize, 1e6) and level.H >= 12,
			`{where}: level has room`
		)
		check(level.W >= #level.Object.Text * level.Object.TextSize * 0.57, `{where}: the level is cut off`)
		local work = byName.Work
		if work then
			local ends = work.X + #work.Object.Text * work.Object.TextSize * 0.57
			check(not Layout.Overlap(work, level) or ends <= level.X, `{where}: the level lies over the work`)
		end
		for _, key in keys do
			check(not Layout.Overlap(key, level), `{where}: the level lies under {key.Path}`)
			if key.Object.Name ~= "Close" then
				check(not Layout.Overlap(key, body), `{where}: the words lie under {key.Path}`)
			end
		end
		local rolls = body.Object.CanvasSize.Y.Offset > body.H + 0.5
		if not mayRoll then
			check(not rolls, `{where}: the words do not all fit: {body.Object.CanvasSize.Y.Offset} in {body.H}`)
		end
		local deepest = 0
		for name, entry in byName do
			local object = entry.Object
			if object:IsA("TextLabel") and name ~= "Title" then
				check(string.find(object.Text, "nil") == nil, `{where}: {name} says {object.Text}`)
			end
			if entry.Path == `/Panel/Building/About/Body/{name}` then
				deepest = math.max(deepest, entry.Y + entry.H - body.Y)
				check(entry.Y >= body.Y - 0.5, `{where}: {name} starts over the body`)
				for _, key in keys do
					-- What rolls is cut off at the body's end, and the body itself was looked at above
					local cut = rolls and key.Object.Name ~= "Close"
					check(cut or not Layout.Overlap(key, entry), `{where}: {name} lies under {key.Path}`)
				end
				check(entry.X >= body.X and entry.X + entry.W <= body.X + body.W + 0.5, `{where}: {name} is too wide`)
				if object:IsA("TextLabel") then
					local lines = linesOf(object.Text, object.TextSize, entry.W)
					check(
						entry.H >= lines * object.TextSize * object.LineHeight - 0.5,
						`{where}: {name} needs {lines} lines of {object.TextSize} and has {entry.H}: {object.Text}`
					)
					check(object.TextWrapped and object.TextSize >= 11, `{where}: {name} can be read`)
				end
			end
		end
		check(deepest <= math.max(body.H, body.Object.CanvasSize.Y.Offset) + 0.5, `{where}: words under the body's end`)
	end
	for _, size in SIZES do
		local w, h = size[1], size[2]
		local root = Kit.Box({ Name = "Root", Size = roblox.UDim2.fromOffset(w, h) })
		local view = BuildView.new(root, nothing)
		view.Apply(Layout.Build(w, h), "Touch")
		for _, kind in rising do
			for level = 1, #CityConfig[kind].Levels + 1 do
				for _, short in { "goods", "people" } do
					-- With nothing in the stores the reason names every good; with too few people it names them
					local state = States.New()
					state.MostPeople = if short == "goods" then 1e6 else 2
					state.Coins = 0
					for good in GoodsConfig do
						state.Goods[good] = 0
					end
					local building = States.Building(state, kind, "LeftShoulder", 8, 5, { Level = level })
					local where = `{w}x{h} {kind} {level} short of {short}`
					show(where, view, root, w, h, state, building, false)
					sweep(where, root, w, h)
					building.Health = 0.5
					show(where .. ", cracked", view, root, w, h, state, building, false)
					building.Health = 0.2
					show(where .. ", broken", view, root, w, h, state, building, h < 300)
					building.Health, building.Lacks, building.Work = 1, "Road", 0
					show(where .. ", no road", view, root, w, h, state, building, h < 300)
				end
			end
		end
		for level = 1, #PeopleConfig.Order do
			for _, share in { 0, 0.4, 1 } do
				local state = States.Village()
				state.Coins = 0
				for good in GoodsConfig do
					state.Goods[good] = 0
				end
				local house = States.Building(state, "House", "LeftShoulder", 14, 13, { Level = level, Rise = share })
				local where = `{w}x{h} house {level} at {share}`
				show(where, view, root, w, h, state, house, false)
				sweep(where, root, w, h)
			end
		end
	end
end

-- City planning ------------------------------------------------------------------------------------------------------------------

-- Rows: wall to wall along a road and round its corner, straight where there is none, never through what stands there
do
	local Plans = ui("CityPlans")
	local function roads(state, id, cells)
		local land = state.Land[id]
		local text = string.split(Land.CellsOf(state, id), "")
		for _, cell in cells do
			text[cell] = "r"
		end
		land.Cells = table.concat(text)
	end
	-- Every one of a row fits after those before it, as the server will see them one by one
	local function sound(where, state, id, kind, row)
		local work = table.clone(state)
		work.Buildings = table.clone(state.Buildings)
		for index, spot in row do
			check(Grid.Fits(work, id, kind, spot.Plot, spot.Turn), `{where}: number {index} of the row fits`)
			States.Building(work, kind, id, 1, 1, { Plot = spot.Plot, Turn = spot.Turn })
		end
	end
	local id = "LeftShoulder"
	local info = Grid.Of(id)
	local state = States.New()
	state.Open[id] = true
	local first, far = Grid.Cell(id, 3, 4), Grid.Cell(id, info.Columns - 1, 4)
	check(Grid.Fits(state, id, "House", first, 0), "a house fits on the open deck")
	local straight = Plans.Row(state, id, "House", first, 0, far, 12)
	check(#straight >= 3, `a straight row has several houses: {#straight}`)
	same(straight[1].Plot, first, "the row begins where the first one stands")
	sound("straight", state, id, "House", straight)
	for _, spot in straight do
		local _, row = Grid.At(id, spot.Plot)
		same(row, 4, "a straight row stays in its line")
	end
	same(#Plans.Row(state, id, "House", first, 0, far, 2), 2, "a row is never longer than it may be")
	same(#Plans.Row(state, id, "House", first, 0, first, 12), 1, "no drag, no row")
	-- Something in the way is left out, and the row goes on behind it
	local blocked = States.New()
	blocked.Open[id] = true
	local second = straight[2]
	local stone = States.Building(blocked, "House", id, 1, 1, { Plot = second.Plot, Turn = 0 })
	local around = Plans.Row(blocked, id, "House", first, 0, far, 12)
	sound("round a house", blocked, id, "House", around)
	for _, spot in around do
		check(spot.Plot ~= stone.Plot, "a row leaves out what is in the way")
	end
	check(#around >= 2, "and goes on behind it")
	-- Along a road: every door on the road; round the corner the houses turn with it
	local town = States.New()
	town.Open[id] = true
	local street = {}
	local corner = math.min(info.Columns - 3, 16)
	for column = 2, corner do
		table.insert(street, Grid.Cell(id, column, 9))
	end
	for row = 10, math.min(info.Rows - 1, 17) do
		table.insert(street, Grid.Cell(id, corner, row))
	end
	roads(town, id, street)
	local function onRoad(spot)
		for _, cell in Grid.Front(id, "House", spot.Plot, spot.Turn) do
			if table.find(street, cell) then
				return true
			end
		end
		return false
	end
	local start = nil
	for turn = 0, 3 do
		for row = 5, 8 do
			local plot = Grid.Cell(id, 3, row)
			if start == nil and Grid.Fits(town, id, "House", plot, turn) and onRoad({ Plot = plot, Turn = turn }) then
				start = { Plot = plot, Turn = turn }
			end
		end
	end
	check(start ~= nil, "a house can stand with its door on the road")
	if start then
		local _, startRow = Grid.At(id, start.Plot)
		local along = Plans.Row(town, id, "House", start.Plot, start.Turn, Grid.Cell(id, corner - 3, startRow), 12)
		check(#along >= 3, `a row along the road has several houses: {#along}`)
		sound("along the road", town, id, "House", along)
		for index, spot in along do
			check(onRoad(spot), `along the road: number {index} has its door on the road`)
			same(spot.Turn, start.Turn, "along a straight road they all face the same way")
		end
		local goal = Grid.Cell(id, corner + (if startRow < 9 then 2 else -2), math.min(info.Rows - 2, 15))
		local bent = Plans.Row(town, id, "House", start.Plot, start.Turn, goal, 12)
		sound("round the corner", town, id, "House", bent)
		local turned = 0
		for index, spot in bent do
			check(onRoad(spot), `round the corner: number {index} has its door on the road`)
			turned += if spot.Turn ~= start.Turn then 1 else 0
		end
		check(turned > 0, `round the corner the houses turn with the road: {#bent} houses`)
		local parts = Plans.Parts("House", id, bent)
		check(#parts >= 2, "and are sent as one part for each way they face")
		local sum = 0
		for _, part in parts do
			sum += #part.Plots
		end
		same(sum, #bent, "every house of the row is in a part")
	end
	-- Inside the golem a row lies on the floor, side by side
	local cave = States.New()
	local dug = string.split(Land.CellsOf(cave, "Chest"), "")
	local spot = nil
	for _, row in { 24, 23, 25, 22 } do
		for column = 4, 30 do
			local plot = Grid.Cell("Chest", column, row)
			if spot == nil and Grid.Fits(cave, "Chest", "House", plot, 0) then
				spot = plot
			end
		end
	end
	if spot then
		local column, row = Grid.At("Chest", spot)
		local inside = Plans.Row(cave, "Chest", "House", spot, 0, Grid.Cell("Chest", column + 8, row - 3), 12)
		sound("in the chest", cave, "Chest", "House", inside)
		for _, one in inside do
			local _, r = Grid.At("Chest", one.Plot)
			same(r, row, "a row in a cave stays on its floor")
		end
	end
	check(#dug > 0, "the chest has cells")
end

-- Plans ahead of the server: seen at once, sent in order, undone and done again, and back to the truth when it says no
do
	local Plans, Planning = ui("CityPlans"), ui("CityRules")
	local id = "LeftShoulder"
	local sent, patches, lost = {}, {}, 0
	local strokes = { Undone = 0 }
	strokes.CanUndo = function()
		return (strokes.Kept or 0) > 0
	end
	strokes.CanRedo = function()
		return false
	end
	strokes.Undo = function()
		strokes.Kept -= 1
		strokes.Undone += 1
		return 1
	end
	strokes.Redo = function()
		return 0
	end
	local unbuilt = {}
	local host = {}
	local plans = Plans.new({
		Send = function(name, ...)
			table.insert(sent, { Name = name, ... })
		end,
		Patch = function(patch)
			table.insert(patches, patch)
		end,
		Host = function()
			return host
		end,
		Strokes = strokes,
		Unbuild = function(kind, grid, plot)
			table.insert(unbuilt, plot)
			return true, nil
		end,
		Rebuild = function()
			return true
		end,
		Lost = function()
			lost += 1
		end,
	})
	local server = States.New()
	server.Open[id] = true
	server.MostPeople = 40
	server.Goods.Wood = 0
	local function seen()
		local copy = table.clone(server)
		copy.Buildings = table.clone(server.Buildings)
		copy.Goods = table.clone(server.Goods)
		plans.Foresee(copy)
		return copy
	end
	-- The server does what was sent, and says so
	local function answer()
		local from = #sent
		clock += 0.5
		plans.Step(clock, false)
		for index = from + 1, #sent do
			local call = sent[index]
			if call.Name == "Plan" then
				Rules.Sim.Plan(server, call[1], call[2], call[3], call[4], call[5])
			elseif call.Name == "Unplan" then
				Rules.Sim.Unplan(server, call[1])
			elseif call.Name == "PlansWait" then
				Rules.Sim.SetPlansWait(server, call[1])
			elseif call.Name == "Move" then
				Rules.Sim.Move(server, call[1], call[2], call[3], call[4])
			end
		end
		plans.Meet(server, nil)
		return #sent - from
	end
	plans.Meet(server, nil)
	same(#plans.List(), 0, "no plans at first")
	check(not plans.CanUndo(id), "and nothing to undo")
	local row = Plans.Row(server, id, "House", Grid.Cell(id, 3, 4), 0, Grid.Cell(id, 14, 4), 3)
	same(#row, 3, "three houses in a row")
	local built, planned, reason = plans.Lay(seen(), Plans.Parts("House", id, row), true)
	same(built, 0, "without wood nothing is built")
	same(planned, 3, "three are planned")
	same(reason, nil, "and nothing is wrong with that")
	same(#plans.List(), 3, "they are seen at once")
	same(#sent, 0, "before anything is sent")
	for _, plan in plans.List() do
		check(Plans.IsPlan(plan.Id), "a plan's id on the screen is one no building has")
		check(plan.PlanId == nil, "the server's id is not known yet")
	end
	local future = seen()
	same(#future.Buildings, 3, "what is foreseen has them as sites")
	check(not Grid.Fits(future, id, "House", row[2].Plot, 0), "so nothing else goes there")
	check(#patches > 0, "the picture is told")
	local shown = patches[#patches].Buildings or {}
	check(#shown > 0 and shown[1].Id < 0 and shown[1].Progress <= UiConfig.PlanProgress, "as sites that have not begun")
	same(answer(), 1, "one call for the row")
	same(sent[1].Name, "Plan", "the Plan remote")
	same(#sent[1][3], 3, "with three plots")
	same(sent[1][5], true, "to be built as soon as they can be")
	same(#Planning.Plans(server), 3, "the rules took all three")
	same(#plans.List(), 3, "and the screen still shows three")
	check(plans.List()[1].PlanId ~= nil, "now by the server's ids")
	check(not plans.Busy(), "nothing is on its way any more")
	-- Cancel one
	local gone = plans.List()[2]
	local count = plans.Unplan({ gone.Id })
	same(count, 1, "one plan cancelled")
	same(#plans.List(), 2, "gone at once")
	check(plans.At(id, gone.Plot) == nil, "nothing is planned there any more")
	check(Grid.Fits(seen(), id, "House", gone.Plot, 0), "and the spot is free on the screen")
	answer()
	same(sent[#sent].Name, "Unplan", "the Unplan remote")
	same(sent[#sent][1][1], gone.PlanId, "with the server's id")
	same(#Planning.Plans(server), 2, "two are left with the rules")
	-- Undo and redo, in one order
	check(plans.CanUndo(id), "the cancelling can be undone")
	local ok = plans.Undo(id, seen())
	check(ok, "undo plans it again")
	same(#plans.List(), 3, "three again")
	answer()
	same(#Planning.Plans(server), 3, "with the rules too")
	ok = plans.Undo(id, seen())
	check(ok, "undo again takes the row away")
	same(#plans.List(), 0, "all three, also the one that was planned again")
	answer()
	same(#Planning.Plans(server), 0, "with the rules too")
	check(plans.CanRedo(id), "it can be done again")
	ok = plans.Redo(id, seen())
	check(ok, "redo lays the row out again")
	same(#plans.List(), 3, "three once more")
	answer()
	same(#Planning.Plans(server), 3, "with the rules")
	check(not plans.CanUndo("RightShoulder"), "undo belongs to the part of the golem it happened on")
	-- A stroke and a building by hand stand in the same line
	strokes.Kept = 1
	plans.Stroke(id)
	plans.Built("House", id, Grid.Cell(id, 3, 12), 0)
	ok = plans.Undo(id, seen())
	check(ok and #unbuilt == 1, "the last thing was a building: its site is taken away")
	ok = plans.Undo(id, seen())
	check(ok and strokes.Undone == 1, "before it a stroke: CityStrokes undoes it")
	same(#plans.List(), 3, "the plans were not touched")
	-- Every part of the golem has its own order: what was done elsewhere since is not in the way
	strokes.Kept = 1
	plans.Stroke(id)
	plans.Built("House", "RightShoulder", Grid.Cell("RightShoulder", 5, 5), 0)
	check(plans.CanUndo(id) and plans.CanUndo("RightShoulder"), "after a look at another part, undo is there on both")
	ok = plans.Undo(id, seen())
	check(ok and strokes.Undone == 2 and #unbuilt == 1, "here it takes back the stroke done here")
	ok = plans.Undo("RightShoulder", seen())
	check(ok and #unbuilt == 2, "there the building set down there")
	-- The last thing stands and can't be taken back: that is said, and nothing older goes in its place
	do
		local said, word, asked = nil, nil, 0
		local finished = Plans.new({
			Send = function() end,
			Patch = function() end,
			Host = function()
				return host
			end,
			Strokes = strokes,
			Unbuild = function()
				asked += 1
				return said, word
			end,
			Rebuild = function()
				return true
			end,
			Lost = function() end,
		})
		finished.Meet(States.New(), nil)
		strokes.Kept, strokes.Undone = 1, 0
		finished.Stroke(id)
		finished.Built("House", id, Grid.Cell(id, 3, 12), 0)
		local done, why = finished.Undo(id, States.New())
		check(not done and asked == 1 and strokes.Undone == 0, "not yet: nothing happens")
		check(why ~= nil and string.find(why, "on its way") ~= nil, `and the player hears it: {why}`)
		done = finished.Undo(id, States.New())
		check(not done and asked == 2 and strokes.Undone == 0, "the key stays with the building, however often")
		said, word = false, "The House is finished."
		done, why = finished.Undo(id, States.New())
		same(why, "The House is finished.", "finished meanwhile: that is said")
		check(not done and strokes.Undone == 0, "and the stroke before it is left alone")
		-- One the server never took is nothing the player did: then the stroke is the last thing
		finished.Built("House", id, Grid.Cell(id, 3, 12), 0)
		word = nil
		done, why = finished.Undo(id, States.New())
		check(done and strokes.Undone == 1, `a building that is not there any more: the stroke before it: {why}`)
	end
	-- A row is taken back before the server has answered: off the screen at once, and gone the moment it stands
	do
		local base = #Planning.Plans(server)
		local shown = #plans.List()
		local late = Plans.Row(seen(), id, "House", Grid.Cell(id, 3, 20), 0, Grid.Cell(id, 14, 20), 2)
		same(#late, 2, "two more houses in a row")
		plans.Lay(seen(), Plans.Parts("House", id, late), true)
		clock += 0.5
		plans.Step(clock, false)
		local call = sent[#sent]
		same(call.Name, "Plan", "the row is on its way")
		ok = plans.Undo(id, seen())
		check(ok, "undo before the answer takes it back")
		same(#plans.List(), shown, "it is off the screen at once")
		check(Grid.Fits(seen(), id, "House", late[1].Plot, 0), "and the ground is free")
		Rules.Sim.Plan(server, call[1], call[2], call[3], call[4], call[5])
		plans.Meet(server, nil)
		same(#Planning.Plans(server), base + 2, "the server planned them meanwhile")
		same(#plans.List(), shown, "the screen does not show them again")
		answer()
		same(sent[#sent].Name, "Unplan", "they are cancelled as soon as the server knows them")
		same(#Planning.Plans(server), base, "and are gone with the rules too")
		-- Taken back and wanted again before the answer: they simply stay
		ok = plans.Redo(id, seen())
		check(ok, "redo lays the row again")
		clock += 0.5
		plans.Step(clock, false)
		call = sent[#sent]
		plans.Undo(id, seen())
		ok = plans.Redo(id, seen())
		check(ok, "undo and redo before the answer")
		same(#plans.List(), shown + 2, "they are on the screen")
		local calls = #sent
		Rules.Sim.Plan(server, call[1], call[2], call[3], call[4], call[5])
		plans.Meet(server, nil)
		answer()
		same(#sent, calls, "nothing more is sent")
		same(#Planning.Plans(server), base + 2, "and the plans stand")
		plans.Undo(id, seen())
		answer()
		same(#Planning.Plans(server), base, "until they are taken back")
	end
	-- The server says no: the screen is back at the truth
	local full = seen()
	local more = Plans.Row(full, id, "House", Grid.Cell(id, 3, 12), 0, Grid.Cell(id, 14, 12), 2)
	plans.Lay(full, Plans.Parts("House", id, more), true)
	same(#plans.List(), 3 + #more, "more plans on the screen")
	clock += 0.5
	plans.Step(clock, false)
	check(plans.OldestSent() ~= nil, "sent, and not answered")
	plans.Refused()
	same(#plans.List(), 3, "refused: only what the server has is shown")
	check(not plans.Busy(), "and nothing waits")
	-- It never answers
	plans.Lay(seen(), Plans.Parts("House", id, more), true)
	clock += 0.5
	plans.Step(clock, false)
	clock += 60
	plans.Step(clock, false)
	same(lost, 1, "an answer that never comes is given up")
	same(#plans.List(), 3, "and the screen is back at the truth")
	-- Wood comes: a plan is built now
	server.Goods.Wood = 500
	plans.Meet(server, nil)
	local one = plans.List()[1]
	local paid = plans.BuildNow(seen(), one.Id)
	check(paid, "a plan that can be paid is built now")
	same(#plans.List(), 2, "it leaves the list")
	answer()
	same(#Planning.Plans(server), 2, "with the rules too")
	same(#server.Buildings, 1, "and stands as a site")
	-- Moving
	local site = server.Buildings[1]
	local to = Grid.Cell(id, 16, 14)
	local moved, why = plans.Move(seen(), site.Id, id, to, 0)
	check(moved, `a building moves: {why}`)
	local after = seen()
	for _, building in after.Buildings do
		if building.Id == site.Id then
			same(building.Plot, to, "it is foreseen where it goes")
		end
	end
	local taken = plans.Move(seen(), site.Id, id, plans.List()[1].Plot, 0)
	check(not taken, "not onto a plan")
	local from = site.Plot
	answer()
	same(sent[#sent].Name, "Move", "the Move remote")
	same(site.Plot, to, "the rules moved it")
	ok = plans.Undo(id, seen())
	check(ok, "undo moves it back")
	answer()
	same(site.Plot, from, "with the rules too")
	ok = plans.Redo(id, seen())
	answer()
	check(ok and site.Plot == to, "and redo moves it again")
	-- Waiting
	plans.SetWait(true)
	check(plans.Waits(), "plans wait at once")
	answer()
	check(Planning.Waits(server), "with the rules too")
	plans.Clear()
	same(#plans.List(), 0, "all cleared")
	check(not plans.Waits(), "an empty list does not wait")
	answer()
	same(#Planning.Plans(server), 0, "no plans with the rules")
	check(not Planning.Waits(server), "and no waiting")
	-- No more than there may be
	local crowd = States.New()
	crowd.MostPeople = 40
	crowd.Goods.Wood = 0
	for _, part in { "LeftShoulder", "RightShoulder" } do
		crowd.Open[part] = true
	end
	local many = Plans.new({
		Send = function() end,
		Patch = function() end,
		Host = function()
			return host
		end,
		Strokes = strokes,
		Unbuild = function()
			return true, nil
		end,
		Rebuild = function()
			return true
		end,
		Lost = function() end,
	})
	many.Meet(crowd, nil)
	local last = nil
	for _ = 1, 200 do
		local work = table.clone(crowd)
		work.Buildings = {}
		many.Foresee(work)
		local found = false
		for _, part in { "LeftShoulder", "RightShoulder" } do
			for cell = 1, Grid.Of(part).Columns * Grid.Of(part).Rows do
				if not found and Grid.Fits(work, part, "Lantern", cell, 0) then
					found = true
					local _, laid, said =
						many.Lay(work, { { Kind = "Lantern", Grid = part, Turn = 0, Plots = { cell } } }, true)
					last = if laid == 0 then said else nil
				end
			end
		end
		if last or not found then
			break
		end
	end
	check(#many.List() <= Planning.MostPlans, `never more plans than there may be: {#many.List()}`)
	if #many.List() == Planning.MostPlans then
		check(type(last) == "string" and #last > 0, "and the player is told why")
	end
end

-- Check mode: one sign each, the worst first, and words a child can read
do
	local Check, Planning = ui("CityCheck"), ui("CityRules")
	local town = States.Village()
	town.Buildings[2].Health = 0.1
	States.Building(town, "Lantern", "LeftShoulder", 15, 9, { Progress = 0.4 })
	local report = Check.Report(town, "LeftShoulder")
	local here = 0
	for _, building in town.Buildings do
		here += if building.Grid == "LeftShoulder" then 1 else 0
	end
	same(#report.Signs, here, "one sign for each building of the district")
	local looks = {}
	for _, sign in report.Signs do
		looks[sign.Look] = (looks[sign.Look] or 0) + 1
		same(sign.Building.Grid, "LeftShoulder", "only this district's")
	end
	same(looks.Broken, 1, "the broken one")
	same(looks.Site, 1, "the one being built")
	check((looks.Stopped or 0) >= 1, "the one without a road stands still")
	check((looks.Slow or 0) >= 1, "slow ones")
	check((looks.Fine or 0) >= 1, "and fine ones")
	check(
		#report.Problems >= 1 and #report.Problems <= UiConfig.ProblemsShown,
		`at most three problems: {#report.Problems}`
	)
	same(report.Problems[1].Id, town.Buildings[2].Id, "the worst comes first")
	same(report.Problems[1].Text, "Broken", "in a word")
	local last = math.huge
	for _, problem in report.Problems do
		local building = Words.Building(town, problem.Id)
		local _, weight, brief = Check.Grade(building)
		check(weight > 0 and weight <= last, "problems are in order, the worst first")
		last = weight
		same(problem.Text, brief, "a problem says what its sign says")
		check(#problem.Text <= 18 and not string.find(problem.Text, "\u{2014}"), `short words: {problem.Text}`)
	end
	check(string.find(report.Text, "fine") ~= nil, `the line counts them: {report.Text}`)
	local calm = States.New()
	local fine = Check.Report(calm, "LeftShoulder")
	same(#fine.Problems, 0, "an empty district has no problems")
	-- Every reason the rules know has its sign and its words
	for _, lacks in { "Road", "Workers", "Weather", "Room", "Food", "Coins", "Mood", "Shore", "Wood", "Repair" } do
		local building = States.Building(States.New(), "Sawmill", "LeftShoulder", 5, 5, { Lacks = lacks, Work = 0 })
		local look, weight, brief, icon = Check.Grade(building)
		check(look ~= "Fine" and weight > 0, `{lacks}: a sign that something is wrong`)
		check(#brief > 0 and #brief <= 18 and #icon > 0, `{lacks}: a few words and a picture: {brief}`)
	end
	same(Check.ReachText({ Homes = { 1, 2, 3, 4, 5, 6, 7, 8 }, Fresh = 5 }), "Reaches 8 homes, 5 of them new.", "reach")
	same(Check.ReachText({ Homes = {}, Fresh = 0 }), "Reaches no homes from here.", "no reach")
	check(string.find(Check.ReachText({ Homes = { 1 }, Fresh = 1 }), "1 home") ~= nil, "one home")
	local services = Check.Services(States.Kingdom(), { Market = true })
	check(#services >= 2, "a kingdom knows several services")
	for _, service in services do
		same(service.On, service.Id == "Market", `{service.Id} reaches or not`)
		check(#service.Name > 0 and #service.Icon > 0, "with a name and a picture")
	end
	-- The rules are asked ten times a second at most, however fast the hand moves
	local asker = Check.new()
	local state = States.Village()
	local time = 500
	local fresh = 0
	for frame = 1, 120 do
		time += 1 / 60
		local _, new =
			asker.Cover(state, "Market", "LeftShoulder", Grid.Cell("LeftShoulder", 3 + frame % 9, 9), 0, time)
		fresh += if new then 1 else 0
		asker.Around(state, "LeftShoulder", Grid.Cell("LeftShoulder", 3 + frame % 7, 9), 0, time)
	end
	check(asker.Asked <= 21, `two seconds of moving ask the rules at most 20 times: {asker.Asked}`)
	check(asker.Asked >= 10 and fresh >= 5, `and often enough to follow the hand: {asker.Asked}`)
	local before = asker.Asked
	for _ = 1, 60 do
		time += 1 / 60
		asker.Cover(state, "Market", "LeftShoulder", Grid.Cell("LeftShoulder", 5, 9), 0, time)
	end
	check(asker.Asked - before <= 1, "a hand that rests asks once")
	asker.Forget()
	time += 1
	local _, again = asker.Cover(state, "Market", "LeftShoulder", Grid.Cell("LeftShoulder", 5, 9), 0, time)
	check(again, "after the kingdom changed it is asked anew")
	local cover = Planning.Cover(state, "Market", "LeftShoulder", Grid.Cell("LeftShoulder", 6, 9), 0)
	check(
		type(cover.Homes) == "table" and cover.Fresh <= #cover.Homes,
		"what a market reaches: homes, some of them new"
	)
end

-- The planning screens at every size: keys for thumbs, on the screen, apart, and nothing too small to read
do
	local Check = ui("CityCheck")
	local function readable(where, root, w, h)
		for _, entry in Stub.Rects(root, w, h) do
			local object = entry.Object
			-- The pages and keys of planning; the hints of older keys are not looked at here
			local mine = string.find(entry.Path, "^/Panel/")
				or string.find(entry.Path, "^/Check")
				or string.find(entry.Path, "^/Plans")
			if mine and (object:IsA("TextLabel") or object:IsA("TextButton")) and object.Text ~= "" then
				check(object.TextSize >= 11, `{where}: {entry.Path} is written at {object.TextSize} px`)
				check(not string.find(object.Text, "\u{2014}"), `{where}: {entry.Path} has a long dash`)
			end
		end
	end
	local function has(root, w, h, path)
		for _, key in keysOf(root, w, h) do
			if string.find(key.Path, path) then
				return key
			end
		end
		return nil
	end
	for _, size in SIZES do
		local w, h = size[1], size[2]
		local build = Layout.Build(w, h)
		local where = `plans {w}x{h}`
		for _, name in { "Check", "Plans" } do
			local box = build[name]
			inside(where, name, box, w, h)
			check(box.W >= TAP and box.H >= TAP, `{where}: {name} is too small: {box.W}x{box.H}`)
			for _, other in { "Figure", "Goods", "Done", "Tools", "Panel", "Header" } do
				check(not Layout.Overlap(box, build[other]), `{where}: {name} lies over {other}`)
			end
			for index, other in build.Corner do
				check(not Layout.Overlap(box, other), `{where}: {name} lies over corner key {index}`)
			end
		end
		check(not Layout.Overlap(build.Check, build.Plans), `{where}: Check lies over Plans`)
		for _, input in { "Touch", "Keys" } do
			if input == "Keys" and h < 500 then
				continue
			end
			local touch = input == "Touch"
			local root = Kit.Box({ Name = "Root", Size = roblox.UDim2.fromOffset(w, h) })
			local view = BuildView.new(root, nothing)
			view.Apply(build, input)
			view.SetTools(Words.Tools(kingdom, "LeftShoulder"), "Place", true, true)
			view.SetGoods(Words.Bar(kingdom, build.GoodsShown))
			where = `plans {w}x{h} {input}`
			-- A new player: no key of planning anywhere
			view.SetCorner(false, false, 0, false)
			view.SetMode("Hold")
			view.SetHold({
				Card = Feed.Card(village, "House", "LeftShoulder", nil),
				Status = "Tap where it goes, then build.",
				Good = true,
				CanTurn = true,
				CanPlace = true,
				Place = "Build here",
				Keys = not touch,
			})
			for _, name in { "/Check$", "/Plans$", "/Hold/Plan$", "/Hold/Row$" } do
				check(has(root, w, h, name) == nil, `{where}: a new player has no key {name}`)
			end
			-- Every key at once: turn, row, place, plan, back; with the services, and with what a market reaches
			view.SetCorner(true, false, 12, true)
			for _, rowing in { false, true } do
				view.SetHold({
					Card = Feed.Card(kingdom, "House", "LeftShoulder", nil),
					Status = "8 in a row: 6 built now, 2 planned.",
					Good = true,
					CanTurn = true,
					CanPlace = true,
					Place = "Plan it",
					Keys = not touch,
					Plan = true,
					Row = true,
					Rowing = rowing,
					Services = Check.Services(kingdom, { Market = true, Tavern = true }),
				})
				sweep(`{where} hold, all keys`, root, w, h)
				readable(`{where} hold, all keys`, root, w, h)
				for _, name in { "/Check$", "/Plans$", "/Hold/Plan$", "/Hold/Row$", "/Hold/Place$", "/Hold/PutBack$" } do
					check(has(root, w, h, name) ~= nil, `{where}: the key {name} is there`)
				end
			end
			view.SetHold({
				Card = Feed.Card(kingdom, "Market", "LeftShoulder", nil),
				Status = "Tap where it goes, then build.",
				Good = true,
				CanTurn = true,
				CanPlace = true,
				Place = "Build here",
				Keys = not touch,
				Plan = true,
				Reach = Check.ReachText({ Homes = { 1, 2, 3, 4, 5, 6, 7, 8 }, Fresh = 5 }),
			})
			sweep(`{where} hold a market`, root, w, h)
			readable(`{where} hold a market`, root, w, h)
			local said = false
			for _, entry in Stub.Rects(root, w, h) do
				if entry.Object:IsA("TextLabel") and entry.Object.Text == "Reaches 8 homes, 5 of them new." then
					said = true
					inside(`{where}: the reach`, entry.Path, entry, w, h)
				end
			end
			check(said, `{where}: what a market reaches is written`)
			-- A planned building's card, that can be built and that can't
			view.SetMode("Plan")
			for _, can in { true, false } do
				local cost = Words.KindCost(village, "Sawmill")
				view.SetPlan({
					Title = "Planned: Mushroom Cellar",
					Text = "We need 12 more planks and 30 more wood. Then it is built.",
					Cost = cost,
					CanBuild = can,
				})
				sweep(`{where} plan card`, root, w, h)
				readable(`{where} plan card`, root, w, h)
			end
			-- The list
			view.SetMode("Plans")
			for _, waits in { true, false } do
				view.SetPlans({
					Count = 60,
					Waits = waits,
					Cost = Words.Cost(village, { Wood = 1200, Planks = 240, Stone = 300 }, 6000),
					Text = if waits
						then "Laid out and waiting. Press Build them when you are ready."
						else "Built one by one, as the goods come in.",
				})
				sweep(`{where} plans list`, root, w, h)
				readable(`{where} plans list`, root, w, h)
				local go = has(root, w, h, "/Plans/Go$")
				check(go ~= nil, `{where}: the list has its key`)
				local written = false
				for _, entry in Stub.Rects(root, w, h) do
					local object = entry.Object
					local label = object:IsA("TextLabel") or object:IsA("TextButton")
					if
						go
						and string.find(entry.Path, go.Path, 1, true) == 1
						and label
						and object.Text == (if waits then "Build them" else "Wait")
					then
						written = true
					end
				end
				check(written, `{where}: the key of the list says {if waits then "Build them" else "Wait"}`)
			end
			-- Check mode: three problems, one, none
			view.SetMode("Check")
			view.SetCorner(true, true, 3, false)
			local three = {
				{ Id = 1, Name = "Mushroom Cellar", Text = "Waiting for wood", Icon = "Wood", Look = "Waiting" },
				{ Id = 2, Name = "Weaver", Text = "No road", Icon = "Road", Look = "Stopped" },
				{ Id = 3, Name = "Rain Barrel", Text = "Bad weather", Icon = "Outside", Look = "Slow" },
			}
			for count = 3, 0, -1 do
				local problems = {}
				for index = 1, count do
					problems[index] = three[index]
				end
				view.SetCheck({
					Title = "Check: Left Shoulder",
					Text = "2 fine, 2 slow, 1 stands still, 1 broken, 1 being built.",
					Problems = problems,
				})
				sweep(`{where} check with {count}`, root, w, h)
				readable(`{where} check with {count}`, root, w, h)
				local found = 0
				for _, key in keysOf(root, w, h) do
					found += if string.find(key.Path, "/Check/Problem%d$") then 1 else 0
				end
				same(found, count, `{where}: a key for each problem`)
			end
			-- The Move key of a building's card
			view.SetMode("Building")
			for _, building in village.Buildings do
				view.SetBuilding(Feed.Inspect(village, building, Feed.RepairWood(village, building), false))
				check(has(root, w, h, "/Building/Move$") ~= nil, `{where}: a {building.Kind} can be moved`)
				sweep(`{where} card of a {building.Kind} with the corner keys`, root, w, h)
			end
		end
	end
end

-- What is said about a place on the view (the words under the thing in hand, "3 in a row", the key that lays a floor,
-- the hints of the first minutes) stands on no key, at every size and wherever the place is
do
	local Marks = ui("CityMarks")
	local function rectOf(root, w, h, path)
		for _, entry in Stub.Rects(root, w, h) do
			if entry.Path == path and entry.Object.Visible then
				return entry
			end
		end
		return nil
	end
	local worst = 0
	local hands, crossed = 0, 0
	for _, size in SIZES do
		local w, h = size[1], size[2]
		local build = Layout.Build(w, h)
		local taken = Marks.Taken(build)
		check(#taken >= 6, `{w}x{h}: keys lie on the view: {#taken}`)
		-- In the first minutes, when the hints are shown, there are only undo, redo and the whole view
		local early = Marks.Taken(build, {})
		same(#early, #build.Corner, `{w}x{h}: the keys that are always there`)
		local root = Kit.Box({ Name = "Root", Size = roblox.UDim2.fromOffset(w, h) })
		local marks = Marks.new(root, function() end)
		marks.Apply(build.Free, "Touch", taken)
		local free = build.Free
		local function clear(where, path, keys)
			local box = rectOf(root, w, h, path)
			check(box ~= nil, `{where}: {path} is shown`)
			if box == nil then
				return
			end
			check(
				box.X >= free.X - 0.5
					and box.Y >= free.Y - 0.5
					and box.X + box.W <= free.X + free.W + 0.5
					and box.Y + box.H <= free.Y + free.H + 0.5,
				`{where}: {path} leaves the view: {box.X} {box.Y} {box.W} {box.H} in {free.X} {free.Y} {free.W} {free.H}`
			)
			for index, key in keys or taken do
				if Layout.Overlap(box, key) then
					worst += 1
					if worst <= 8 then
						check(false, `{where}: {path} lies over key {index} of the view`)
					end
				end
			end
		end
		-- The thing in hand, everywhere on the view, also right under the keys
		local places = {}
		for _, key in taken do
			table.insert(places, Vector2.new(key.X + key.W / 2, key.Y + key.H / 2))
		end
		for x = 0, 6 do
			for y = 0, 4 do
				table.insert(places, Vector2.new(free.X + free.W * x / 6, free.Y + free.H * y / 4))
			end
		end
		for index, at in places do
			local where = `{w}x{h} place {index}`
			marks.SetFootprint({
				Low = at - Vector2.new(30, 30),
				High = at + Vector2.new(30, 30),
				Plate = true,
				Good = false,
				Text = "No floor here.",
				Help = { Icon = "Floor", Text = "Put a floor here" },
			})
			-- Where the view is small and full of keys the key alone is shown: it says what to do
			if rectOf(root, w, h, "/Marks/Reason") then
				clear(where, "/Marks/Reason")
			end
			clear(where, "/Marks/Help")
			marks.SetFootprint({
				Low = at - Vector2.new(30, 30),
				High = at + Vector2.new(30, 30),
				Plate = false,
				Good = true,
				Text = "12 in a row",
			})
			clear(where, "/Marks/Reason")
			marks.SetFootprint(nil)
			marks.SetTaken(early)
			marks.SetHint("These are your caves. Drag over the rock, and your people dig!", at, 0)
			clear(where, "/Marks/Hint", early)
			marks.SetHint(nil, nil, 0)
			-- The hand strokes down to the left from there: the words stay off its way where there is room
			local way = marks.HandWay({ at, at + Vector2.new(-50, 40) })
			marks.SetHint("These are your caves. Drag over the rock, and your people dig!", at, 0, nil, way)
			clear(where, "/Marks/Hint", early)
			local words = rectOf(root, w, h, "/Marks/Hint")
			hands += 1
			if
				words.X < way.X + way.W
				and way.X < words.X + words.W
				and words.Y < way.Y + way.H
				and way.Y < words.Y + words.H
			then
				crossed += 1
			end
			marks.SetHint(nil, nil, 0)
			-- And clear of the request while it is unfolded
			if build.HeaderOpen then
				marks.SetHint("These are your caves. Drag over the rock, and your people dig!", at, 0, build.HeaderOpen)
				clear(where, "/Marks/Hint", { build.HeaderOpen })
				marks.SetHint(nil, nil, 0)
			end
			marks.SetTaken(taken)
		end
		marks.SetTaken(early)
		marks.SetHint("These are your caves. Drag over the rock, and your people dig!", nil, 0)
		clear(`{w}x{h} without a place`, "/Marks/Hint", early)
	end
	same(worst, 0, "words that lie over a key of the view")
	check(crossed <= hands * 0.15, `the hint is nearly always off the hand's way: {crossed} of {hands} times not`)
	print(`Hint: {crossed} of {hands} times in the hand's way`)
end

-- The city view of the open districts ------------------------------------------------------------------------------------------

-- At every size and in every state: the city has the screen, nothing lies over anything else, everything can be read
do
	local Check, Sight = ui("CityCheck"), ui("CitySight")
	local Asked = { Kind = "Bakery", Icon = "House", Text = "Wanted: Bakery" }
	-- The share of the screen that no key and no panel covers, looked up every four pixels
	local function freeShare(root, w, h)
		local solid = {}
		for _, entry in Stub.Rects(root, w, h) do
			local object = entry.Object
			local top = string.match(entry.Path, "^/([^/]+)$")
			local panel = top ~= nil and object:IsA("Frame") and object.BackgroundTransparency < 0.5
			if (panel or object:IsA("TextButton")) and entry.W > 0 then
				table.insert(solid, entry)
			end
		end
		local free, all = 0, 0
		for y = 2, h - 1, 4 do
			for x = 2, w - 1, 4 do
				all += 1
				local open = true
				for _, box in solid do
					if x >= box.X and x < box.X + box.W and y >= box.Y and y < box.Y + box.H then
						open = false
						break
					end
				end
				free += if open then 1 else 0
			end
		end
		return free / all
	end
	local function readable(where, root, w, h)
		for _, entry in Stub.Rects(root, w, h) do
			local object = entry.Object
			if object:IsA("TextLabel") and object.Text ~= "" then
				check(object.TextSize >= 11, `{where}: {entry.Path} is written at {object.TextSize} px`)
				check(not string.find(object.Text, "\u{2014}"), `{where}: {entry.Path} has a long dash`)
			end
		end
	end
	local three = {
		{ Id = 1, Name = "3 Mushroom Cellars", Text = "Needs bricks", Icon = "Bricks", Look = "Waiting" },
		{ Id = 2, Name = "Weaver", Text = "No road", Icon = "Road", Look = "Stopped" },
		{ Id = 3, Name = "2 Rain Barrels", Text = "Bad weather", Icon = "Outside", Look = "Slow" },
	}
	-- Floors above each other in a cave: the keys at the side, and the golem cut open
	for _, size in SIZES do
		local w, h = size[1], size[2]
		for floors = 0, 3 do
			local city = Layout.City(w, h, 1 + #Words.Tools(kingdom, "Chest"), floors)
			local where = `city {w}x{h} with {floors} floors`
			check((city.Floors ~= nil) == (floors > 0), `{where}: keys only where there are floors`)
			local fixed = {
				Goods = city.Goods,
				Done = city.Done,
				Header = city.Header,
				Tools = city.Tools,
				Undo = city.Corner[1],
				Redo = city.Corner[2],
				Whole = city.Corner[3],
				North = city.Compass,
				Check = city.Check,
				Plans = city.Plans,
				Digging = city.Digging,
				Floors = city.Floors,
			}
			apart(where, fixed)
			inside(where, "Map", city.Rooms.Map, w, h)
			local texts = { "The ceiling is too low there. Raise it to 12 blocks.", "Above", "You are here" }
			local list = {}
			for number = floors, 1, -1 do
				local new = number == floors and number > 1
				table.insert(list, {
					Id = if number == 1 then "Chest" else `Chest{number}`,
					Number = number,
					Look = if new then "New" elseif number == 1 then "Here" else "Open",
					Text = texts[if new then 1 elseif number == 1 then 3 else 2],
					Can = not new,
				})
			end
			local places = Feed.Places(kingdom, nil)
			for _, place in places do
				if place.Id == "Chest" and floors > 1 then
					place.Floors = list
				elseif floors > 1 and GridConfig.Grids[place.Id].Kind ~= "Deck" then
					place.Floors = {
						{ Id = `{place.Id}2`, Number = 2, Look = "New", Text = "", Can = true },
						{ Id = place.Id, Number = 1, Look = "Open", Text = "", Can = true },
					}
				end
			end
			local root = Kit.Box({ Name = "Root", Size = roblox.UDim2.fromOffset(w, h) })
			local asked = {}
			local view = BuildView.new(
				root,
				setmetatable({
					NewFloor = function(id)
						asked[id] = "New"
					end,
					Go = function(id)
						asked[id] = "Go"
					end,
				}, {
					__index = function()
						return function() end
					end,
				})
			)
			view.Apply(city, "Touch")
			view.SetGoods(Words.Bar(kingdom, city.GoodsShown))
			view.SetHeader("Chest", "Flour, water, fire: a bakery!", 0.3, "3 of 9", Asked)
			view.SetCorner(true, false, 12, false)
			view.SetTools(Words.Tools(kingdom, "Chest"), "Place", true, true)
			view.SetPlaces(places, "Chest")
			view.SetFloors(list)
			view.SetMode("Look")
			sweep(`{where} look`, root, w, h)
			readable(`{where} look`, root, w, h)
			for _, key in keysOf(root, w, h) do
				if string.find(key.Path, "^/Floors/") then
					Stub.Tap(key.Object)
				end
			end
			if floors > 1 then
				same(asked[`Chest{floors}`], "New", `{where}: the highest asks for a new floor`)
				same(asked.Chest, nil, `{where}: a tap on where one is does nothing`)
			end
			view.SetMode("Map")
			sweep(`{where} golem`, root, w, h)
			readable(`{where} golem`, root, w, h)
			table.clear(asked)
			for _, key in keysOf(root, w, h) do
				if string.find(key.Path, "^/Panel/Map/") then
					Stub.Tap(key.Object)
				end
			end
			for _, place in places do
				if place.Open then
					check(asked[place.Id] == "Go" or place.Id == "Chest", `{where}: the golem leads to {place.Id}`)
				end
			end
		end
	end
	for _, size in SIZES do
		local w, h = size[1], size[2]
		local phone = math.min(w, h) <= 500
		local city = Layout.City(w, h)
		local where = `city {w}x{h}`
		check(city.City == true and city.Rooms ~= nil, `{where}: a city view`)
		check(city.Free.W * city.Free.H >= w * h * 0.54, `{where}: the city is seen on nearly all of it`)
		local fixed = {
			Figure = city.Figure,
			Goods = city.Goods,
			Done = city.Done,
			Header = city.Header,
			Tools = city.Tools,
			Undo = city.Corner[1],
			Redo = city.Corner[2],
			Whole = city.Corner[3],
			North = city.Compass,
			Check = city.Check,
			Plans = city.Plans,
			Digging = city.Digging,
		}
		apart(where, fixed)
		for name, box in fixed do
			inside(where, name, box, w, h)
			check(name == "Digging" or (box.W >= TAP and box.H >= TAP), `{where}: {name} is too small`)
		end
		check(not Layout.Overlap(city.HeaderOpen, city.Tools), `{where}: the unfolded request leaves the tools free`)
		for name, room in city.Rooms do
			inside(where, name, room, w, h)
			for key, box in fixed do
				-- Some take the place of the tools; the golem to tap and a card down the side that of the plans' line
				local taken = key == "Tools" or key == "Plans" or key == "Digging"
				check(taken or not Layout.Overlap(room, box), `{where}: the room {name} lies over {key}`)
			end
		end
		for _, name in { "Building", "BuildingLeft" } do
			local room = city.Rooms[name]
			check(
				room.W <= w * 0.36 or room.H <= math.max(h * 0.4, 136) + 0.5,
				`{where}: a building's card is small: {room.W}x{room.H}`
			)
		end
		same(#Layout.ToolSpots(city, 5), 5, `{where}: a place for every tool`)

		local shares = {}
		for _, input in if h < 500 then { "Touch" } else { "Touch", "Keys" } do
			local touch = input == "Touch"
			local root = Kit.Box({ Name = "Root", Size = roblox.UDim2.fromOffset(w, h) })
			local view = BuildView.new(root, nothing)
			view.Apply(city, input)
			local function state(name, least)
				local label = `{where} {input} {name}`
				sweep(label, root, w, h)
				readable(label, root, w, h)
				local share = freeShare(root, w, h)
				shares[name] = math.min(shares[name] or 1, share)
				if phone and least then
					check(share >= least, `{label}: {math.floor(share * 100)}% of the screen is free`)
				end
			end
			view.SetGoods(Words.Bar(kingdom, city.GoodsShown))
			view.SetPlaces(Feed.Places(kingdom, nil), "LeftShoulder")
			view.SetHeader("Left Shoulder", "Flour, water, fire: a bakery! It needs Crafters.", 0.3, "3 of 9", Asked)
			view.SetCorner(true, false, 12, false)
			view.SetMode("Look")
			view.SetTools(Words.Tools(kingdom, "LeftShoulder"), "Place", true, true)
			same(#keysOf(root:FindFirstChild("Tools"), w, h), 5, `{where}: Build and four brushes`)
			state("basic", 0.65)
			check(root:FindFirstChild("Panel").Visible == false, `{where}: no panel is open`)
			view.OpenHeader(true)
			check(root:FindFirstChild("Header"):FindFirstChild("ShowMe").Visible, `{where}: unfolded it says Show me`)
			state("request open")
			view.OpenHeader(false)
			for _, info in Words.Groups do
				view.SetMode("Cards")
				view.SetCards(
					Feed.Cards(kingdom, info.Id, "LeftShoulder", "Bakery"),
					info.Id,
					Words.OpenGroups(kingdom),
					nil
				)
				state("tiles")
			end
			check(#view.Order() > 0, `{where}: tiles to choose from`)
			view.SetMode("Hold")
			for _, kind in { "House", "Market", "Bakery" } do
				view.SetHold({
					Card = Feed.Card(kingdom, kind, "LeftShoulder", nil),
					Status = if kind == "Bakery" then "A road runs there." else "Tap where it goes, then build.",
					Good = kind ~= "Bakery",
					CanTurn = true,
					CanPlace = kind ~= "Bakery",
					Place = if kind == "House" then "Plan it" else "Build here",
					Keys = not touch,
					Plan = true,
					Row = kind == "House",
					Reach = if kind == "Market" then "Reaches 8 homes, 5 of them new." else nil,
					Services = if kind == "House" then Check.Services(kingdom, { Market = true }) else nil,
				})
				state("in hand", 0.55)
				local said = false
				for _, entry in Stub.Rects(root, w, h) do
					local object = entry.Object
					if object:IsA("TextLabel") and string.find(entry.Path, "^/Panel/Hold/") then
						said = said
							or (kind == "Bakery" and string.find(object.Text, "^A road runs there") ~= nil)
							or (kind == "Market" and string.find(object.Text, "8 homes, 5") ~= nil)
					end
				end
				check(said or kind == "House", `{where}: the bar says what the place of a {kind} is like`)
			end
			-- Three prices, with all of it there and with none: on one line, inside the panel, clear of the words beside it
			local poor = table.clone(kingdom)
			poor.Goods = {}
			for _, kind in { "OreMine", "Barracks", "Keep" } do
				for _, town in { kingdom, poor } do
					view.SetHold({
						Card = Feed.Card(town, kind, "LeftShoulder", nil),
						Status = "Tap where it goes, then build.",
						Good = true,
						CanTurn = true,
						CanPlace = true,
						Place = "Build here",
						Keys = not touch,
					})
					state("in hand, three prices", 0.55)
					local top, words, numbers = nil, nil, 0
					for _, entry in Stub.Rects(root, w, h) do
						if string.find(entry.Path, "^/Panel/Hold/Status$") then
							words = entry
						end
					end
					for _, entry in Stub.Rects(root, w, h) do
						local object = entry.Object
						if
							object:IsA("TextLabel")
							and string.find(entry.Path, "^/Panel/Hold/About/")
							and string.find(object.Text, "^[%d%.,k/ ]+$")
						then
							numbers += 1
							top = top or entry.Y
							check(entry.Y == top, `{where}: the price of a {kind} is one line`)
							inside(`{where}: the price of a {kind}`, entry.Path, entry, w, h)
							check(
								words == nil or not Layout.Overlap(entry, words),
								`{where}: the price of a {kind} lies on the words`
							)
						end
					end
					check(numbers >= 3, `{where}: the price of a {kind} is told: {numbers}`)
				end
			end
			view.SetMode("Paint")
			for _, tool in Words.Tools(kingdom, "LeftShoulder") do
				view.SetTools(Words.Tools(kingdom, "LeftShoulder"), tool, true, true)
				view.SetPaint(Feed.Paint(kingdom, tool, 12, nil, touch, 2))
				state("brush", 0.55)
				check(root:FindFirstChild("Tools").Visible, `{where}: with a brush in hand the others stay in reach`)
			end
			view.SetMode("Building")
			for _, town in { village, kingdom } do
				for _, building in town.Buildings do
					for _, left in { true, false } do
						view.SetSide(left)
						view.SetBuilding(Feed.Inspect(town, building, nil, false))
						state("building")
					end
				end
			end
			view.SetMode("Plan")
			view.SetPlan({
				Title = "Planned: House",
				Text = "Soon.",
				Cost = Words.KindCost(village, "House"),
				CanBuild = true,
			})
			state("plan")
			view.SetMode("Plans")
			view.SetPlans({ Count = 12, Waits = false, Cost = {}, Text = "Built one by one." })
			state("plans")
			view.SetMode("Check")
			for count = 3, 0, -1 do
				local problems = {}
				for index = 1, count do
					problems[index] = three[index]
				end
				view.SetCheck({ Title = "Check: Left Shoulder", Text = "9 fine, 2 slow.", Problems = problems })
				state("check")
			end
			view.SetMode("Map")
			state("map")
			view.SetMode("Look")
			state("basic", 0.65)
			-- And back into a cave: everything as it was there
			view.Apply(Layout.Build(w, h), input)
			view.SetMode("Cards")
			view.SetCards(Feed.Cards(kingdom, "Homes", "Chest", nil), "Homes", Words.OpenGroups(kingdom), nil)
			sweep(`{where} back in a cave`, root, w, h)
		end
		local function percent(name)
			return `{name} {math.floor(shares[name] * 100)}%`
		end
		print(
			`  free at {w}x{h}: {percent("basic")}, {percent("in hand")}, {percent("brush")}, {percent("tiles")}, {percent(
				"building"
			)}, {percent("request open")}`
		)
	end

	-- The same trouble at several buildings is one key, which leads from one to the next
	local town = States.Village()
	for index = 1, 3 do
		States.Building(town, "House", "LeftShoulder", 12 + index * 3, 13, { Work = 0, Lacks = "Road" })
	end
	States.Building(town, "Bakery", "LeftShoulder", 12, 18, { Work = 0.5, Lacks = "Workers" })
	States.Building(town, "Bakery", "LeftShoulder", 17, 18, { Work = 0.5, Lacks = "Workers" })
	local report = Check.Report(town, "LeftShoulder")
	local texts, houses = {}, nil
	for _, problem in report.Problems do
		local key = `{problem.Name}/{problem.Text}`
		check(texts[key] == nil, `no two keys read the same: {key}`)
		texts[key] = true
		houses = if problem.Name == "3 Houses" then problem else houses
	end
	same(#report.Problems, 3, "three different problems")
	check(houses ~= nil and houses.Text == "No road", "three houses without a road are one of them")
	if houses then
		same(#houses.Ids, 3, "all three are behind the key")
		local at, been = nil, {}
		for _ = 1, 3 do
			at = Check.Next(houses, at)
			been[at] = true
		end
		same(at, houses.Ids[3], "pressed three times it has led to the third")
		check(been[houses.Ids[1]] and been[houses.Ids[2]], "by way of the other two")
		same(Check.Next(houses, at), houses.Id, "and then to the first again")
		same(Check.Next(houses, -5), houses.Id, "one that is mended meanwhile: from the first")
	end
	same(Check.Many("Bakery", 2), "2 Bakeries", "many bakeries")
	same(Check.Many("Barracks", 2), "2 Barracks", "many barracks")
	same(Check.Many("House", 1), "House", "one house")

	-- Pointing at bodies: from low down and from high up, from all sides, the building whose body is met first
	local Vector3 = roblox.Vector3
	local CELL_SIZE = config("GridConfig").Cell
	local CityConfig = config("CityConfig")
	for _, id in { "LeftShoulder", "RightShoulder", "Back", "Crown" } do
		local place = States.New()
		local shape = Grid.Of(id)
		local first = States.Building(place, "House", id, shape.Columns // 2, shape.Rows // 2)
		local low, high = Sight.Body(id, "House", first.Plot, 0)
		check(high.Y - low.Y > CELL_SIZE and high.X > low.X and high.Z > low.Z, `{id}: a house has a body`)
		for pitch = 14, 80, 11 do
			for yaw = 0, 315, 45 do
				local p, y = math.rad(pitch), math.rad(yaw)
				if shape.Kind == "Deck" and config("GridConfig").Grids[id].Shelf and math.cos(y) < 0.1 then
					continue -- from uphill the terrace above truly hides it
				end
				local back = Vector3.new(math.sin(y) * math.cos(p), math.sin(p), math.cos(y) * math.cos(p))
				local wall = Vector3.new((low.X + high.X) / 2, low.Y + (high.Y - low.Y) * 0.8, (low.Z + high.Z) / 2)
				local hit = Sight.Building(place, id, wall + back * 6, -back)
				same(hit and hit.Id, first.Id, `{id}: the upper wall of a house from {pitch} degrees, turned {yaw}`)
				local over = wall + Vector3.new(0, CityConfig.House.Fit.H * CELL_SIZE * 1.5, 0)
				if pitch < 20 then
					-- Over its roof, far behind which the ground is met
					local none = Sight.Building(place, id, over + back * 6, -back)
					check(none == nil, `{id}: over the roof nothing is met`)
				end
			end
		end
	end
	local street = States.New()
	local front = States.Building(street, "House", "LeftShoulder", 10, 14)
	local behind = States.Building(street, "House", "LeftShoulder", 10, 8)
	local a, b = Sight.Body("LeftShoulder", "House", behind.Plot, 0)
	local middle = (a + b) / 2
	local toFront = Grid.Place("LeftShoulder", front.Plot) - Grid.Place("LeftShoulder", behind.Plot)
	local along = -(toFront + Vector3.new(0, 0.02, 0)).Unit
	same(Sight.Building(street, "LeftShoulder", middle - along * 8, along).Id, front.Id, "the one in front is meant")

	-- The grid: around the hand only, on free ground
	local column, row = 12, 12
	local lines = Sight.Lines(street, "LeftShoulder", column, row, 5)
	check(#lines >= 10 and #lines <= 80, `a few soft lines: {#lines}`)
	local center = Grid.Place("LeftShoulder", Grid.Cell("LeftShoulder", column, row))
	for _, line in lines do
		for _, place in { line.From, line.To } do
			local away = Vector3.new(place.X - center.X, 0, place.Z - center.Z)
			check(away.Magnitude <= 6.5 * CELL_SIZE, "a line stays near the hand")
		end
	end

	-- Signs thin out from far away, but trouble stays
	check(Sight.ShowsSign("Rise", false, false) and not Sight.ShowsSign("Rise", true, false), "small signs go first")
	check(
		Sight.ShowsSign("Broken", true, false) and Sight.ShowsSign("Fine", true, true),
		"trouble, and check mode, stay"
	)
	check(Sight.SignSize("Broken", 60, false) <= 24, "no sign is large")
	check(Sight.SignSize("Broken", 10, true) < Sight.SignSize("Broken", 32, false), "and smaller from far away")
end

print(`UI: {passed} checks passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
