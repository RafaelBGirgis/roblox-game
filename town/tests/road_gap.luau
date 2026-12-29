-- The road that is offered with a building in hand (Ui/CityGap.Missing), in a new town whose heart lies in a cavern: it is
-- offered at all, and once it is laid the building is joined to the town.
--   lune run tests/road_gap.luau
local process = require("@lune/process")
require("./roblox_loader").Caverns(true)
local Loader = require("./ui_stub").Loader

local CityGap = Loader.Require("src/client/Ui/CityGap.luau")
local Grid = Loader.Require("src/shared/Grid.luau")
local KingdomSim = Loader.Require("src/shared/Sim/KingdomSim.luau")

local failed = 0
local function check(ok, what)
	print(`{if ok then "PASS" else "FAIL"}  {what}`)
	failed += if ok then 0 else 1
end

for _, id in { "Chest", "LeftShoulder", "Chest2" } do
	local offered, joined, most, words = 0, 0, 0, 0
	local state = KingdomSim.new(1, "Tester")
	state.Open[id] = true
	if id == "Chest2" then
		-- A second floor that lies everywhere: the way to the heart goes down its stairs
		state.Land[id] = { Cells = string.gsub(Grid.Start(id), "x", "."), Found = Grid.Searched(id) }
		for cell = 1, Grid.Count(id) do
			local way = Grid.WayTo(id, cell)
			if way and way.Grid == "Chest" then
				state.Land.Chest.Cells = Grid.Set(state.Land.Chest.Cells, way.Cell, "r")
			end
		end
	end
	-- A new cavern has no room for a house away from its road: all of it is dug
	local before, house = string.gsub(state.Land[id].Cells, "0", "."), nil
	state.Land[id].Cells = before
	for cell = 1, Grid.Count(id), 3 do
		if not Grid.Fits(state, id, "House", cell, 0) then
			continue
		end
		house = { Id = 9001, Kind = "House", Grid = id, Plot = cell, Turn = 0, Level = 1, Progress = 1 }
		table.insert(state.Buildings, house)
		local gap = CityGap.Find(state, house)
		local cells = CityGap.Missing(state, house, 3)
		if cells then
			offered += 1
			most = math.max(most, #cells)
			words += if string.find(CityGap.Words(house, gap), `{#cells} square`, 1, true) then 1 else 0
			local laid = before
			for _, one in cells do
				laid = Grid.Set(laid, one, "r")
			end
			state.Land[id].Cells = laid
			joined += if Grid.Reach(state)[house.Id] ~= nil then 1 else 0
			state.Land[id].Cells = before
		end
		table.remove(state.Buildings)
	end
	check(offered > 0 and most == 3, `{id}: a road is offered up to three squares away  ({offered} places)`)
	check(joined == offered, `{id}: once laid it joins the house  ({joined} of {offered})`)
	check(words == offered, `{id}: the words count the same squares`)
end

-- The first house of a new town stands where rock hides at most a corner of it from the city view, and one square is said as one
do
	local state = KingdomSim.new(1, "Tester")
	local columns = Grid.Of("Chest").Columns
	local plot, turn, _, dig = Grid.FindRoom(state, "Chest", "House")
	local open = state.Land.Chest.Cells
	for _, cell in dig do
		open = Grid.Set(open, cell, ".")
	end
	local hidden = 0
	for _, cell in Grid.Footprint("Chest", "House", plot, turn) do
		hidden += if string.sub(open, cell + 1, cell + 1) == "0" then 1 else 0
		hidden += if string.sub(open, cell - columns, cell - columns) == "0" then 1 else 0
	end
	check(hidden <= 1, `the first house is in view, but for a corner  ({hidden} squares of rock before it)`)
	-- On the shoulder the gate into the chest (column 25, row 18) stood before it, seen from 30 degrees aslant
	local shoulder = Grid.FindRoom(state, "LeftShoulder", "House")
	local wide = Grid.Of("LeftShoulder").Columns
	local column, row = (shoulder - 1) % wide + 1, (shoulder - 1) // wide + 1
	check(row <= 18 or math.abs(column - 26) >= 3, `the first house outside is not behind the gate  ({column}, {row})`)
	-- The other shoulder has a second gate, to the arm: before any way leads there, the first house waits at the one to the chest
	state.Open.RightShoulder = true
	local other = Grid.FindRoom(state, "RightShoulder", "House")
	local side = (other - 1) % Grid.Of("RightShoulder").Columns + 1
	check(side <= 12, `the first house on the other shoulder stands by the way into the chest  (column {side})`)
	local house = { Id = 1, Kind = "House", Grid = "Chest", Plot = plot, Turn = turn, Level = 1, Progress = 1 }
	local gap = { Kind = "Door", Grid = "Chest", Cells = { 1 }, Tool = "Dig", More = 0 }
	check(string.find(CityGap.Words(house, gap), "1 square of rock is in the way", 1, true) ~= nil, "one square is")
end

-- "Show me" for a way into a district (Ui/CityWords.Goal, Join): each step can be done, the steps end at the district, and a
-- square of rock left in the middle of a finished way is the next step
do
	local Words = Loader.Require("src/client/Ui/CityWords.luau")
	local CityLand = Loader.Require("src/client/Ui/CityLand.luau")
	local Requests = Loader.Require("src/shared/Config/KingdomRequestConfig.luau")
	for id, request in Requests do
		local to = string.match(request.Goal, "^Join:(%w+)$")
		if to == nil then
			continue
		end
		local state = KingdomSim.new(3, "Tester")
		for _, each in Grid.Ids do
			if Grid.Of(each).Kind ~= "Shelf" and not string.find(each, "%d") and not string.find(each, "Cliff") then
				state.Open[each] = true
			end
		end
		state.Request = { Id = 1, Kind = id, Progress = 0 }
		local steps, squares, bad, said, last = 0, 0, 0, true, nil
		local function walk()
			while not Grid.Reached(state)[to] and steps < 12 do
				local goal = Words.Goal(state, request)
				if goal == nil or goal.Cells == nil or #goal.Cells == 0 then
					break
				end
				steps += 1
				said = said and goal.Step ~= last and string.find(goal.Way, `{#goal.Cells} square`, 1, true) ~= nil
				last = goal.Step
				for _, cell in goal.Cells do
					squares += 1
					bad += if CityLand.CanPaint(state, goal.Grid, cell, goal.Tool) then 0 else 1
				end
				local land = state.Land[goal.Grid] or { Cells = Grid.Start(goal.Grid), Found = Grid.Start(goal.Grid) }
				local cells = land.Cells
				for _, cell in goal.Cells do
					cells = Grid.Set(cells, cell, if goal.Tool == "Dig" then "." else "r")
				end
				state.Land[goal.Grid] = { Cells = cells, Found = land.Found }
			end
			return Grid.Reached(state)[to] == true
		end
		local first = Words.Goal(state, request)
		check(walk(), `{id}: followed step by step it reaches {to}  ({steps} steps, {squares} squares; "{first.Way}")`)
		check(bad == 0, `{id}: every square shown can be dug or drawn  ({bad} can't)`)
		check(said, `{id}: the words count the squares, and each step is another one`)
		if first.Cells and first.Tool == "Dig" and #first.Cells > 2 then
			local cell = first.Cells[math.ceil(#first.Cells / 2)]
			local land = state.Land[first.Grid]
			land.Cells = Grid.Set(land.Cells, cell, "0")
			local goal = Words.Goal(state, request)
			if not Grid.Reached(state)[to] then
				check(goal.Cells and #goal.Cells == 1, `{id}: a square of rock left out is what is shown next`)
				state.Marks = { [first.Grid] = { cell } }
				goal = Words.Goal(state, request)
				check(
					goal.Cells and #goal.Cells == 0 and string.find(goal.Way, "are digging"),
					`{id}: once marked, it says so`
				)
			end
		end
	end
end

-- Squares of a floor that are marked and will be laid on from the stairs are not out of reach (Ui/CityReach)
do
	local CityReach = Loader.Require("src/client/Ui/CityReach.luau")
	local state = KingdomSim.new(1, "Tester")
	state.Open.Chest2 = true
	state.Land.Chest2 = { Cells = Grid.Start("Chest2"), Found = Grid.Searched("Chest2") }
	local land = state.Land.Chest
	land.Cells, land.Rock = string.gsub(land.Cells, "0", "."), string.rep("4", Grid.Count("Chest") * 4)
	local beside = {}
	for cell = 1, Grid.Count("Chest2") do
		if Grid.CanPaint(state, "Chest2", cell, "Floor") then
			table.insert(beside, cell)
		end
	end
	state.Marks = { Chest2 = beside }
	check(#beside > 0 and CityReach.Count(state).Stuck == 0, `floor beside the stairs is in reach  ({#beside} squares)`)
end
-- The place that is offered for a building in hand: where rock is in its way there, the hand offers to have it dug
do
	local CityCarve = Loader.Require("src/client/Ui/CityCarve.luau")
	local state = KingdomSim.new(2, "Tester")
	state.Open.Chest = true
	state.Goods.Wood, state.Goods.Bricks = 500, 500
	local shut, offered = 0, 0
	for turn = 1, 12 do
		local plot, face, roads, rock = Grid.FindRoom(state, "Chest", "House")
		if plot == nil then
			break
		end
		if rock and #rock > 0 then
			shut += 1
			local fits = Grid.Fits(state, "Chest", "House", plot, face)
			local room = CityCarve.Room(state, "Chest", "House", plot, face, 1)
			offered += if fits or room ~= nil then 1 else 0
			KingdomSim.DigNow(state, "Chest", rock)
		end
		KingdomSim.Paint(state, "Chest", roads, "Road")
		table.insert(
			state.Buildings,
			{ Id = 9100 + turn, Kind = "House", Grid = "Chest", Plot = plot, Turn = face, Level = 1, Progress = 1 }
		)
	end
	check(shut > 3, `a full chest: rock is in the way  ({shut} times)`)
	check(offered == shut, `and the digging is offered  ({offered} of {shut})`)
end

process.exit(if failed == 0 then 0 else 1)
