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
local Strokes, Warn, Land = ui("CityStrokes"), ui("CityWarn"), ui("CityLand")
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
				local digs = table.find({ "Dig", "Unmark", "Fill", "Floor" }, goal.Tool) ~= nil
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
	state.Marks, state.DigRate = { [id] = { 1, 2, 3 }, LeftArm = { 4 } }, 0.5
	same(Words.Digging(state), "4 squares left, about 8 s", "how long it takes")
	state.DigRate = 0
	check(string.find(Words.Digging(state), "nobody") ~= nil, "nobody to dig")
	state.Marks = nil
	same(Words.Digging(state), nil, "nothing to dig")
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
		local info, wrong = Grid.Of(id), 0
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
				Outside = hud.Build,
				Inside = hud.Inside,
				Jump = hud.Jump,
				Stick = hud.Stick,
			}
			if castle then
				boxes.Castle = hud.Castle
			end
			same(hud.Inside.Y, hud.Build.Y, `{where}: the two ways stand side by side`)
			check(not Layout.Overlap(hud.Hint, hud.Inside), `{where}: the hint covers the key it shows`)
			inside(where, "Hint", hud.Hint, w, h)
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

print(`UI: {passed} checks passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
