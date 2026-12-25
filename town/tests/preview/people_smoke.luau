-- Checks the people of the kingdom without Roblox Studio. Run from the town folder: lune run tests/preview/people_smoke.luau
-- 1. Walks: ways, errands and walkers, in a full kingdom and in random caves. 2. CityPeople: budgets, what is seen, time.
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Rig = require("./golem_rig")
local Sample = require("./people_town")
local Maps = require("./land_maps")

local Loader = Rig.Loader
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local Grid, GridConfig = Sample.Grid, Sample.GridConfig
local People = Loader.Require("src/shared/Config/CityPeopleConfig.luau")
local Walks = Loader.Require("src/client/City/Walks.luau")
local CELL = GridConfig.Cell

local failures = 0
local function check(name, ok, detail)
	failures += if ok then 0 else 1
	print(`{if ok then "PASS" else "FAIL"}  {name}  ({detail or ""})`)
end

math.randomseed(5)
local dice = {
	NextNumber = function(_, a, b)
		return if a then a + math.random() * (b - a) else math.random()
	end,
	NextInteger = function(_, a, b)
		return math.random(a, b)
	end,
}

local state = Sample.Full()
if process.args[1] == "maps" then
	for id in GridConfig.Grids do
		print(id .. "\n" .. Sample.Map(state, id))
	end
end
print("no room for" .. (Sample.Left or " nothing"))

-- Ways ------------------------------------------------------------------------------------------------------------
local town = Walks.Town()
local start = os.clock()
local _, more = Walks.Update(town, state, 10)
local built = os.clock() - start
start = os.clock()
Walks.MakePlan(town, state)
local planned = os.clock() - start
print(
	string.format(
		"      ways of ten districts %.1f ms, a plan for %d buildings %.1f ms",
		built * 1000,
		#state.Buildings,
		planned * 1000
	)
)
check("all districts have ways", not more)

-- Until Shared/Grid knows floors: with them taken out people reach the same doors
local plain = table.clone(state)
plain.Land = table.clone(state.Land)
if not Grid.IsDug then
	for id, land in state.Land do
		plain.Land[id] = { Cells = string.gsub(land.Cells, "2", "1") .. "", Found = land.Found }
	end
end
local reach = Grid.Reach(plain)
local cut, doors = {}, 0
for _, building in state.Buildings do
	local graph = town.Graphs[building.Grid]
	-- Nobody goes into a lantern
	if Sample.CityConfig[building.Kind].Decor or building.Kind == "Lantern" or building.Kind == "Gatehouse" then
		continue
	end
	local door = graph.Doors[building.Id]
	doors += if door then 1 else 0
	if (door ~= nil) ~= (reach[building.Id] ~= nil) then
		table.insert(cut, `{building.Grid} {building.Kind}`)
	end
end
check("people get to every building that Grid.Reach reaches", #cut == 0, `{doors} doors {table.concat(cut, ", ")}`)

local kinds, legs = {}, 0
for _, bags in town.Plan do
	for kind, bag in bags do
		kinds[kind] = (kinds[kind] or 0) + #bag.List
		legs += #bag.List
	end
end
local list = {}
for kind, count in kinds do
	table.insert(list, `{kind} {count}`)
end
table.sort(list)
check(
	"there is work of every kind",
	kinds.Carry and kinds.Work and kinds.Shop and kinds.Serve and kinds.Child and kinds.Herd and kinds.Visit,
	table.concat(list, ", ")
)

-- Walkers: smooth, on the ways, and always arriving -----------------------------------------------------------------
local jumps, off, lost, arrived, slow = 0, 0, 0, 0, 0
-- On the mountains feet are on the slope, wherever they walk: how far off the road, a bridge or the grass at worst. Only
-- on the short way up to a building's floor are they over it, and never under it
local LandStyle = Loader.Require("src/shared/Config/LandStyle.luau")
local feet, feetAt, sunk, climbed, sloped = 0, "", 0, 0, 0
local function footing(id, graph, w)
	local over = w.Y - Grid.Ground(id, w.X, w.Z)
	local house = w.Mode ~= "Go" and w.At.House
	if w.Mode ~= "Go" and w.At.Act ~= "Door" and not house and (w.At.Deep > 0 or w.Mode == "Stay") then
		return -- down a tunnel or a rope
	end
	sloped += 1
	sunk = math.max(sunk, LandStyle.RoadTop - over)
	if house then
		climbed = math.max(climbed, over - LandStyle.RoadTop)
		return
	end
	local low, high = LandStyle.RoadTop, LandStyle.RoadTop
	for _, cell in { w.Cell, w.Next } do
		high = math.max(high, graph.Lift[cell])
	end
	if
		w.Mode == "Go"
		and w.Next ~= w.Cell
		and graph.Lift[w.Cell] == graph.Lift[w.Next]
		and w.After > 0
		and graph.Lift[w.After] == graph.Lift[w.Cell]
		and graph.Lift[w.Before] == graph.Lift[w.Cell]
	then
		low = high
	end
	local wrong = math.max(low - over, over - high)
	if wrong > feet then
		feet, feetAt = wrong, `{id} {w.Mode} {w.At.Act}`
	end
end
local worst, where = 0, ""
for id, bags in town.Plan do
	local graph = town.Graphs[id]
	for kind, bag in bags do
		for n = 1, 40 do
			local errand = bag.List[math.random(#bag.List)]
			if errand.From == nil then
				continue
			end
			local w = Walks.New(graph, graph.Ground[1], math.random())
			Walks.Emerge(w, graph, errand.From, errand.To)
			local now, result = 0, nil
			local dt = 1 / 60
			local before = Vector3.new(w.X, w.Y, w.Z)
			while now < 200 do
				now += dt
				result = Walks.Step(w, "Live", now, dt, People.Walk)
				local at = Vector3.new(w.X, w.Y, w.Z)
				local far = (at - before).Magnitude
				if graph.Slope then
					footing(id, graph, w)
				end
				if far > worst then
					worst, where = far, `{id} {kind} {w.Mode} {w.Kind}`
				end
				if
					process.args[1] == "jumps"
					and far > People.Walk * dt * 2
					and w.Kind ~= "Hop"
					and math.random() < 0.004
				then
					print(id, kind, w.Mode, w.Kind, w.Share, w.Off, far / (People.Walk * dt), at - before, w.At.Act)
				end
				jumps += if far > (if w.Kind == "Hop" then 0.0085 else People.Walk * dt * 2.4) then 1 else 0
				before = at
				if w.Mode == "Go" then
					local cell = if graph.Cave then Walks.CellAt(graph, w.X, w.Y + 0.002) else Grid.CellAt(id, at)
					off += if cell == nil or graph.Foot[cell] == 0 then 1 else 0
				end
				if result then
					break
				end
			end
			if result == "Lost" then
				lost += 1
			elseif result then
				arrived += 1
			else
				slow += 1
			end
		end
	end
end
check("everybody arrives", lost == 0 and slow == 0, `{arrived} arrived, {lost} lost, {slow} still under way`)
check("nobody jumps", jumps == 0, string.format("%d jumps, the longest step %.4f units: %s", jumps, worst, where))
check("nobody leaves the ways", off == 0, `{off} steps`)
check(
	"feet are on the slope",
	sloped > 1000 and feet <= 0.003 and sunk <= 0.003,
	string.format(
		"%d looks, %.4f units off at most (%s), %.4f in the ground, %.3f up to a door over it",
		sloped,
		feet,
		feetAt,
		sunk,
		climbed
	)
)
do
	-- Uphill they are slower than on the level, downhill hardly
	local graph = Walks.Build("LeftShoulder", string.gsub(Grid.Start("LeftShoulder"), "%.", "r"), {})
	local function seconds(from, to)
		local w = Walks.New(graph, from, 0.5)
		Walks.Send(w, {
			Act = "Idle",
			Cell = to,
			X = graph.X[to],
			Y = graph.Y[to],
			Z = graph.Z[to],
			Yaw = 0,
			Deep = 0,
			Id = 0,
			Side = 0,
			Busy = false,
		})
		local now = 0
		while w.Mode == "Go" and now < 60 do
			now += 1 / 60
			Walks.Step(w, "Live", now, 1 / 60, People.Walk)
		end
		return now
	end
	local low, high = Grid.Cell("LeftShoulder", 6, 17), Grid.Cell("LeftShoulder", 14, 17)
	local level = 8 * CELL / People.Walk
	local up, down = seconds(low, high) / level, seconds(high, low) / level
	check(
		"uphill takes longer",
		up > 1.6 and up < 2.6 and down > 1 and down < 1.5,
		string.format("%.2f times as long, down %.2f", up, down)
	)
end

-- Digging under their feet --------------------------------------------------------------------------------------------
local inRock, stuck = 0, 0
for round = 1, 12 do
	local cells = Grid.Start("Chest")
	local land = Sample.Empty(9)
	local graph = Walks.Build("Chest", cells, {})
	local crowd = {}
	for i = 1, 12 do
		local w = Walks.New(graph, graph.Ground[math.random(#graph.Ground)], math.random())
		Walks.PutAt(w, graph, Walks.Around(w, graph.Ground[math.random(#graph.Ground)], dice), 0, dice)
		crowd[i] = w
	end
	local now = 0
	for change = 1, 120 do
		local cell = math.random(#cells)
		for _ = 1, 60 do
			local tool = if math.random() < 0.7 then "Dig" else "Fill"
			if Grid.CanPaint(land, "Chest", cell, tool) then
				cells = Grid.Set(cells, cell, if tool == "Dig" then "1" else "0")
				break
			end
			cell = math.random(#cells)
		end
		land.Land.Chest.Cells = cells
		graph = Walks.Build("Chest", cells, {})
		for _, w in crowd do
			if not Walks.Adapt(w, graph) then
				Walks.Stroll(w, dice)
			end
		end
		Walks.Notice(crowd, graph, { cell }, true, now, dice, function() end)
		for _ = 1, 20 do
			now += 1 / 30
			for _, w in crowd do
				local result = Walks.Step(w, "Live", now, 1 / 30, People.Walk)
				if result then
					Walks.Stroll(w, dice)
				end
				if
					w.Mode ~= "Escape"
					and w.Mode ~= "Drop"
					and graph.Foot[Walks.CellAt(graph, w.X, w.Y + 0.002)] == 0
				then
					inRock += 1
				end
			end
		end
	end
	for _, w in crowd do
		stuck += if w.X ~= w.X then 1 else 0
	end
end
check("nobody is in the rock while it is dug and filled", inRock == 0 and stuck == 0, `{inRock} steps`)

-- CityPeople --------------------------------------------------------------------------------------------------------
local clock = 100
Loader.Environment.os = setmetatable({
	clock = function()
		return clock
	end,
}, { __index = os })
Loader.Environment.workspace = {
	BulkMoveTo = function() end, -- one call into the engine, not measured here
	GetAttribute = function() end,
	CurrentCamera = { CFrame = CFrame.new() },
}
local real = Loader.Environment.game.GetService
Loader.Environment.game = {
	GetService = function(self, name)
		return if name == "Players" then { LocalPlayer = { UserId = 7 } } else real(self, name)
	end,
}
Loader.Environment.Random = {
	new = function()
		return dice
	end,
}
local CityPeople = Loader.Require("src/client/City/CityPeople.luau")
local SCALE = 5
local host = Rig.Body(SCALE, Rig.Poses.Idle, CFrame.new())
host:SetAttribute("BodyScale", SCALE)
host:SetAttribute("ChestDoor", 100)
host.UpperTorso.AssemblyLinearVelocity = Vector3.zero -- lune knows it but has no value for it
local folder = roblox.Instance.new("Folder")
CityPeople.Start(nil, folder)
CityPeople.SetState(host, state)

local function lookAt(id, far, up)
	local part = host[GridConfig.Grids[id].BodyPart]
	local middle = part.CFrame * (Grid.Place(id, (Grid.Count(id) + 1) // 2) * SCALE)
	local out = if GridConfig.Grids[id].Faces == "Back" then 1 else -1
	Loader.Environment.workspace.CurrentCamera.CFrame =
		Loader.Environment.CFrame.lookAt(middle + Vector3.new(0, up, out * far) * SCALE, middle)
end

local function run(seconds, seen)
	local spent, frames, most = 0, 0, 0
	local peopleMost, partsMost, ladders = 0, 0, 0
	for _ = 1, seconds * 60 do
		clock += 1 / 60
		local t = os.clock()
		CityPeople.Step(1 / 60)
		t = os.clock() - t
		spent += t
		frames += 1
		most = math.max(most, t)
		local people, parts, rungs = CityPeople.Count()
		peopleMost, partsMost, ladders =
			math.max(peopleMost, people), math.max(partsMost, parts), math.max(ladders, rungs)
		if seen then
			seen()
		end
	end
	return spent / frames * 1000, most * 1000, peopleMost, partsMost, ladders
end

for name, budget in People.Quality do
	CityPeople.SetQuality(name)
	for _, view in { { "LeftShoulder", 2.6, 1.8 }, { "Chest", 3, 0.4 }, { "Crown", 2.4, 2 }, { "Chest", 9, 1 } } do
		lookAt(view[1], view[2], view[3])
		run(1)
		local mean, most, people, parts, ladders = run(20)
		local children = #folder:GetChildren()
		check(
			`{name}, {view[1]} from {view[2]}`,
			parts <= budget.Parts
				and people <= budget.People
				and ladders <= budget.Ladders
				and people >= math.min(8, budget.People),
			string.format(
				"%d people, %d parts, %d in ladders, %.2f ms a frame in lune, %.1f at most, %d in the folder",
				people,
				parts,
				ladders,
				mean,
				most,
				children
			)
		)
	end
end

-- Sixty at once, more than are ever shown. Other programs on this computer make the mean waver: the middle
-- frame is what a frame costs, the mean and the slowest twentieth are printed with it
do
	local high = People.Quality.High
	local before = table.clone(high)
	high.People, high.Parts, high.Full = 60, 180, 30
	CityPeople.SetQuality("High")
	lookAt("LeftShoulder", 3, 2.2)
	run(1)
	local times = {}
	local sum = 0
	for _ = 1, 60 * 30 do
		clock += 1 / 60
		local t = os.clock()
		CityPeople.Step(1 / 60)
		t = (os.clock() - t) * 1000
		sum += t
		table.insert(times, t)
	end
	table.sort(times)
	local people, parts = CityPeople.Count()
	local middle = times[#times // 2]
	-- Where every part goes is worked out here now, and no longer by the engine through joints, which this could not see
	check(
		"sixty people take under 0.75 milliseconds in the middle frame",
		middle < 0.75 and people >= 55,
		string.format(
			"%d people, %d parts, middle %.2f ms, mean %.2f, slowest twentieth over %.2f, slowest %.1f",
			people,
			parts,
			middle,
			sum / #times,
			times[#times * 19 // 20],
			times[#times]
		)
	)
	high.People, high.Parts, high.Full = before.People, before.Parts, before.Full
end

-- Marks in the rock: people come with picks, dig as long as there is rock and carry rubble away
do
	Maps.Mark(Grid, state)
	CityPeople.SetState(host, state)
	lookAt("Chest", 3, 0.4)
	local digging, carrying, slowest = 0, 0, 0 -- seconds of work, people at once, ms
	local marks = state.Marks.Chest
	local first = #marks
	for second = 1, 90 do
		local _, most = run(1, function()
			local _, _, kinds = CityPeople.Look(7)
			digging += (kinds["Digging"] or 0) / 60
			carrying = math.max(carrying, kinds["Dig Home"] or 0)
		end)
		slowest = math.max(slowest, most)
		-- One cell a second, always one that is open to a side
		for index, cell in marks do
			if Grid.CanPaint(state, "Chest", cell, "Dig") then
				state.Land.Chest =
					{ Cells = Grid.Set(state.Land.Chest.Cells, cell, "1"), Found = state.Land.Chest.Found }
				state.Marks = { Chest = table.clone(marks) }
				marks = state.Marks.Chest
				table.remove(marks, index)
				state.Digging = if marks[1] then { Grid = "Chest", Cell = marks[1], Share = 0.5 } else nil
				break
			end
		end
		CityPeople.SetState(host, state)
	end
	check(
		"diggers come to the marks and carry rubble away",
		digging >= 15 and carrying >= 1 and #marks < first,
		string.format(
			"they dig %d seconds, %d carry at once, %d of %d cells left, slowest frame %.1f ms",
			digging,
			carrying,
			#marks,
			first,
			slowest
		)
	)
	state.Marks, state.Digging = {}, nil
end

-- Things that happen
CityPeople.SetQuality("High")
lookAt("LeftShoulder", 2.6, 1.8)
run(2)
CityPeople.Event(7, { Kind = "Quake", Amount = 1 })
run(5)
CityPeople.Event(7, { Kind = "TierUp" })
run(5)
state.Festival = "RainDance"
CityPeople.SetState(host, state)
run(15)
state.Festival = nil
state.Expeditions = { { Id = 900, Place = "Cave", People = 3, Seconds = 900, Left = 900, Brings = { Wood = 20 } } }
CityPeople.SetState(host, state)
run(40)
state.Expeditions[1].Left = 0
CityPeople.SetState(host, state)
run(40)
state.Flood = 0.8
Loader.Environment.workspace.GetAttribute = function(_, name)
	return if name == "RainCloudPosition" then Vector3.zero else nil
end
CityPeople.SetState(host, state)
run(10)
local small = Sample.Empty(7)
CityPeople.SetState(host, small)
lookAt("Chest", 3, 0.4)
run(10)
check("a new golem has people too", CityPeople.Count() >= 2, `{CityPeople.Count()}`)
CityPeople.Remove(7)
check("nothing is left behind", #folder:GetChildren() == 0, `{#folder:GetChildren()}`)
if failures > 0 then
	error(`{failures} failed`)
end
