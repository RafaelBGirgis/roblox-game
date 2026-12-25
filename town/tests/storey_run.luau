-- Floors above each other (STOREYS.md, "Seeing it"), without Roblox: how many parts a storey costs and that none of it is
-- where there is no floor; a hero that walks from the Chest up to its storeys and back over what Shared/Inside gives him
-- to stand on, and against every railing; and the real CityRenderer: which floors are there, the pane that dims those below,
-- the rock that goes up to the ceiling, and that all is as it was afterwards.
--   lune run tests/storey_run.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Loader = require("./roblox_loader")
Loader.Caverns(true)
local City = require("./preview/cavern_city")
local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance

local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then
		passed += 1
	else
		failed += 1
	end
	print(`{if ok then "PASS" else "FAIL"}  {name}{if detail then `  ({detail})` else ""}`)
end

-- What Lune lacks, as in stage_run -----------------------------------------------------------------------------------

math.randomseed(5)
local clock, ME = 100, 7
local world = Instance.new("Folder")
local camera = { CFrame = CFrame.new(0, 0, -40), FieldOfView = 50, ViewportSize = roblox.Vector2.new(1280, 720) }
Loader.Environment.os = {
	clock = function()
		return clock
	end,
}
Loader.Environment.Random = {
	new = function()
		return {
			NextNumber = function(_, a, b)
				return if a then a + math.random() * (b - a) else math.random()
			end,
			NextInteger = function(_, a, b)
				return math.random(a, b)
			end,
		}
	end,
}
local shared = Loader.Environment.game:GetService("ReplicatedStorage")
Loader.Environment.game = {
	GetService = function(_, name)
		if name == "ReplicatedStorage" then
			return shared
		elseif name == "Players" then
			return { LocalPlayer = { UserId = ME } }
		end
		return { RenderStepped = { Connect = function() end } }
	end,
}
local function pivotOf(model)
	local base = model.PrimaryPart
	return base.CFrame * base.PivotOffset
end
roblox.implementMethod("Model", "GetPivot", pivotOf)
roblox.implementMethod("Model", "PivotTo", function(model, to)
	local before = pivotOf(model):Inverse()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CFrame = to * before * part.CFrame
		end
	end
end)
Loader.Replace("src/client/Town/Crumble.luau", { Step = function() end, Cell = function() end })
Loader.Environment.workspace = world
local Stage = Loader.Require("src/client/Inside/Stage.luau")
Loader.Environment.workspace = {
	BulkMoveTo = function(_, parts, places)
		for index, part in parts do
			part.CFrame = places[index]
		end
	end,
	CurrentCamera = camera,
	GetAttribute = function() end,
}
local PATH = "src/client/City/CityRenderer.luau"
do
	local own = table.clone(Loader.Environment)
	own.script = shared.Shared.Parent.client.City.CityRenderer
	own.require = function(target)
		return Loader.Require(target.__path)
	end
	local source = fs.readFile(PATH):gsub("part%.AssemblyLinearVelocity", "TestVelocity()")
	own.TestVelocity = function()
		return Vector3.zero
	end
	Loader.Replace(PATH, luau.load(source, { debugName = PATH, environment = own, injectGlobals = true })())
end
local Renderer = Loader.Require(PATH)
local CityPeople = Loader.Require("src/client/City/CityPeople.luau")
local Carve = Loader.Require("src/shared/Carve.luau")
local CityConfig = Loader.Require("src/shared/Config/CityConfig.luau")
local CityMath = Loader.Require("src/client/Ui/CityMath.luau")
local Grid = Loader.Require("src/shared/Grid.luau")
local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local Inside = Loader.Require("src/shared/Inside.luau")
local InsideConfig = Loader.Require("src/shared/Config/InsideConfig.luau")
local InsideGround = Loader.Require("src/shared/InsideGround.luau")
local KingdomSim = Loader.Require("src/shared/Sim/KingdomSim.luau")
local Kit = Loader.Require("src/client/Town/Kit.luau")
local Land = Loader.Require("src/client/City/Land.luau")
local StoreyConfig = Loader.Require("src/shared/Config/StoreyConfig.luau")
local StoreyLand = Loader.Require("src/client/City/StoreyLand.luau")
local StoreyShape = Loader.Require("src/shared/StoreyShape.luau")
local Walks = Loader.Require("src/client/City/Walks.luau")

local STOREYS = { "Chest2", "Chest3", "LeftArm2", "RightArm2", "LeftLeg2", "RightLeg2", "Skull2" }
local STUDS = InsideConfig.Cell

-- Kingdoms ----------------------------------------------------------------------------------------------------------------

-- A cavern dug out altogether, as high as can be, with all its storeys floored from wall to wall
local function full(over)
	local state = KingdomSim.new(ME, "Test")
	local count = Grid.Count(over)
	local cells = string.rep(".", count)
	for cell = 1, count do
		if Grid.IsWay(over, cell) and string.sub(Grid.Start(over), cell, cell) == "r" then
			cells = Grid.Set(cells, cell, "r")
		end
	end
	state.Open[over] = true
	state.Land[over].Cells, state.Land[over].Rock = cells, string.rep("4", count * 4)
	for _, id in Grid.Storeys(over) do
		if StoreyShape.Is(id) then
			state.Open[id] = true
			local floor = string.gsub(Grid.Start(id), "x", ".")
			for cell = 1, count do
				if (Grid.IsWell(id, cell) and not Grid.IsWay(id, cell)) or Grid.IsHeart(over, cell) then
					floor = Grid.Set(floor, cell, "x")
				end
			end
			state.Land[id].Cells = floor
		end
	end
	return state
end

-- The city of the pictures, with a floor over a part of it
local function city()
	local state = KingdomSim.new(ME, "Test")
	local shape = Grid.Shape("Chest")
	local cells, rock = City.Land(shape.Columns, shape.Rows, GridConfig.Heart)
	for cell = 1, shape.Count do
		if Grid.IsWay("Chest", cell) and string.sub(Grid.Start("Chest"), cell, cell) == "r" then
			cells = Grid.Set(cells, cell, "r")
		end
	end
	state.Land.Chest.Cells, state.Land.Chest.Rock = cells, rock
	state.Open.Chest2 = true
	state.Land.Chest2.Cells = City.Storey(shape.Columns, shape.Rows, rock, Grid.Start("Chest2"), StoreyConfig.Needs[2])
	local function builder(id)
		return function(kind, column, row, turn, level)
			local plot = Grid.Cell(id, column, row)
			turn = Grid.BestTurn(state, id, kind, plot, turn or 0)
			if Grid.Fits(state, id, kind, plot, turn) then
				table.insert(state.Buildings, {
					Id = state.NextId,
					Kind = kind,
					Grid = id,
					Plot = plot,
					Turn = turn,
					Level = level or 1,
					Health = 1,
					Progress = 1,
					Work = 1,
				})
				state.NextId += 1
			end
		end
	end
	City.BuildStorey(builder("Chest2"))
	City.Build(builder("Chest"), CityConfig)
	state.Tier = 3
	return state
end

local whole, town = full("Chest"), city()
for name, state in { whole = whole, town = town } do
	for _, id in { "Chest", "Chest2" } do
		check(`{name}, {id}: cells the rules allow`, Grid.Valid(id, state.Land[id].Cells))
	end
end

-- 1. Parts -------------------------------------------------------------------------------------------------------------------

local function draw(state, id, level, memo)
	local input = StoreyShape.Read(state, id)
	local b = Kit.Sketch()
	local view = {
		Id = id,
		Cells = input.Cells,
		Rock = input.Rock,
		Found = "",
		TownId = ME,
		Taken = {},
		Paved = false,
		Below = input.Below,
	}
	local thread = coroutine.create(StoreyLand.Draw) -- with a memo it rests now and then
	repeat
		local fine, problem = coroutine.resume(thread, b, view, level, memo)
		assert(fine, problem)
	until coroutine.status(thread) == "dead"
	if memo then
		Land.Done(b, memo)
	end
	local keys, twice = {}, nil
	for _, spec in b.Specs do
		if spec.Key == nil or keys[spec.Key] then
			twice = spec.Key or "(no key)"
		end
		keys[spec.Key or ""] = spec
	end
	return b.Specs, keys, twice
end

-- By level of detail: of a floor from wall to wall, and of one with streets, lamps and an edge that goes in and out
local MOST = { 60, 90, 120, 120 }
local MOST_CITY = { 60, 110, 145, 165 }
for _, case in
	{
		{ "Chest2 all floor", whole, "Chest2" },
		{ "Chest3 all floor", whole, "Chest3" },
		{ "the city's Chest2", town, "Chest2", MOST_CITY },
	}
do
	local counts, before = {}, 0
	for level = 0, 4 do
		local specs, _, twice = draw(case[2], case[3], level)
		check(`{case[1]}, level {level}: every shape has its own key`, twice == nil, twice)
		check(
			`{case[1]}, level {level}: few parts, and no fewer than from further away`,
			#specs <= ((case[4] or MOST)[level] or 40) and #specs >= before,
			`{#specs}`
		)
		before = #specs
		table.insert(counts, tostring(#specs))
		if process.env.TELL then
			local kinds = {}
			for _, spec in specs do
				local kind = string.match(spec.Key, "^%a+")
				kinds[kind] = (kinds[kind] or 0) + 1
			end
			for kind, count in kinds do
				print("      ", kind, count)
			end
		end
	end
	print(`     {case[1]}: {table.concat(counts, ", ")} parts at levels 0 to 4`)
end

-- No plank, beam or post over a cell without a floor, and planks over all others
do
	local rng = 17
	local function roll()
		rng = (rng * 1103515245 + 12345) % 2147483648
		return rng / 2147483648
	end
	local holes = full("Chest")
	local shape = Grid.Shape("Chest2")
	for _ = 1, 60 do
		local c1, r1 = math.floor(roll() * 46) + 1, math.floor(roll() * 42) + 1
		for row = r1, math.min(44, r1 + math.floor(roll() * 5)) do
			for column = c1, math.min(48, c1 + math.floor(roll() * 5)) do
				local cell = Grid.Cell("Chest2", column, row)
				if string.sub(Grid.Start("Chest2"), cell, cell) == "x" then
					holes.Land.Chest2.Cells = Grid.Set(holes.Land.Chest2.Cells, cell, "x")
				end
			end
		end
	end
	for name, state in { ["with holes"] = holes, ["the city"] = town } do
		for level = 1, 4 do
			local covered, wrong = {}, 0
			for _, spec in (draw(state, "Chest2", level)) do
				if not string.match(spec.Key, "^s%d+%.%d+") then
					continue
				end
				local at, size = spec.At.Position / GridConfig.Cell, spec.Size / GridConfig.Cell
				for row = math.floor(at.Z + 22 - size.Z / 2 + 1.5), math.floor(at.Z + 22 + size.Z / 2 + 0.5) do
					for column = math.floor(at.X + 24 - size.X / 2 + 1.5), math.floor(at.X + 24 + size.X / 2 + 0.5) do
						covered[(row - 1) * shape.Columns + column] = true
					end
				end
			end
			local count = 0
			for cell = 1, shape.Count do
				local floor = string.sub(state.Land.Chest2.Cells, cell, cell) ~= "x" and not Grid.IsWell("Chest2", cell)
				wrong += if floor == (covered[cell] == true) then 0 else 1
				count += if floor then 1 else 0
			end
			check(
				`{name}, level {level}: planks where there is floor and nowhere else`,
				wrong == 0 and count > 0,
				`{wrong} wrong of {count}`
			)
		end
	end
end

-- Posts stand on free ground only
do
	local input = StoreyShape.Read(town, "Chest2")
	local shape = StoreyShape.Of(input)
	local owner, wrong = Grid.Owner("Chest", town.Buildings), 0
	for _, post in shape.Posts do
		local cell = Grid.Cell("Chest", math.ceil(post.X), math.ceil(post.Z))
		if
			owner[cell]
			or string.sub(town.Land.Chest.Cells, cell, cell) ~= "."
			or post.Foot ~= -StoreyConfig.High[2]
		then
			wrong += 1
		end
	end
	check(
		"posts keep off houses, roads and rock",
		#shape.Posts > 5 and wrong == 0,
		`{#shape.Posts} posts, {wrong} wrong`
	)
end

-- Laying one cell more changes few shapes, and drawing again none
do
	local memo = Land.Memo()
	local _, first = draw(town, "Chest2", 4, memo)
	local _, again = draw(town, "Chest2", 4, memo)
	local moved = 0
	for key, spec in again do
		moved += if first[key] == spec then 0 else 1
	end
	check("drawn again, every shape is the very same but for its stairs' root", moved <= 1, `{moved} differ`)
	local cells = town.Land.Chest2.Cells
	town.Land.Chest2.Cells = Grid.Set(cells, Grid.Cell("Chest2", 24, 19), ".")
	local _, more = draw(town, "Chest2", 4, memo)
	town.Land.Chest2.Cells = cells
	local changed = 0
	for key, spec in more do
		changed += if again[key] == spec then 0 else 1
	end
	check("a cell laid changes few shapes", changed > 0 and changed <= 30, `{changed}`)
end

-- 2. The hero ----------------------------------------------------------------------------------------------------------------

-- A body of an R15 hero: his hip carries him over anything lower than KNEE, and what is between there and his head stops him
local KNEE, HEAD, HALF = 1.6, 5.2, 1
local ROOM = 12 -- studs
local function boxesOf(state, over)
	local list = {}
	for _, id in Grid.Storeys(over) do
		if id == over or state.Open[id] then
			for _, box in Inside.Solids(state, id) do
				local right = box.Right or Vector3.new(math.cos(box.Turn or 0), 0, -math.sin(box.Turn or 0))
				local up = box.Up or Vector3.new(0, 1, 0)
				table.insert(list, {
					Key = `{id}:{box.Key}`,
					Kind = box.Kind,
					At = box.Center,
					Half = box.Size / 2,
					Right = right,
					Up = up,
					Back = right:Cross(up),
					Far = box.Size.Magnitude / 2,
				})
			end
		end
	end
	-- By where they are, so that not all are asked at every step
	local near = {}
	for _, box in list do
		local far = box.Far + HALF + 0.1
		for a = (box.At.X - far) // ROOM, (box.At.X + far) // ROOM do
			for b = (box.At.Z - far) // ROOM, (box.At.Z + far) // ROOM do
				local key = a * 4096 + b
				near[key] = near[key] or {}
				table.insert(near[key], box)
			end
		end
	end
	return near
end
local function around(near, x, z)
	return near[(x // ROOM) * 4096 + z // ROOM] or {}
end
-- The highest ground under a place that is no higher than `most`
local function groundAt(list, x, z, most)
	local best, which = -math.huge, nil
	for _, box in around(list, x, z) do
		local dx, dz = x - box.At.X, z - box.At.Z
		if box.Up.Y < 0.5 or dx * dx + dz * dz > box.Far * box.Far then
			continue
		end
		-- Straight down onto the top face
		local top = box.At + box.Up * box.Half.Y
		local y = top.Y - ((x - top.X) * box.Up.X + (z - top.Z) * box.Up.Z) / box.Up.Y
		local from = Vector3.new(x, y, z) - box.At
		if
			math.abs(from:Dot(box.Right)) <= box.Half.X + 1e-3
			and math.abs(from:Dot(box.Back)) <= box.Half.Z + 1e-3
			and y <= most
			and y > best
		then
			best, which = y, box
		end
	end
	return best, which
end
local function stopped(list, x, y, z)
	for _, box in around(list, x, z) do
		local far = box.Far + HALF
		if math.abs(x - box.At.X) > far or math.abs(z - box.At.Z) > far then
			continue
		end
		for turn = 0, 7 do
			for _, up in { KNEE, 2.4, 3.4, 4.4, HEAD } do
				local angle = turn * math.pi / 4
				local from = Vector3.new(x + math.cos(angle) * HALF, y + up, z + math.sin(angle) * HALF) - box.At
				if
					math.abs(from:Dot(box.Right)) < box.Half.X
					and math.abs(from:Dot(box.Up)) < box.Half.Y
					and math.abs(from:Dot(box.Back)) < box.Half.Z
				then
					return box
				end
			end
		end
	end
	return nil
end
-- Walks straight on in short steps. Says where he got, the highest step he took and what stopped him
local function go(list, at, to)
	local lip = 0
	while true do
		local left = Vector3.new(to.X - at.X, 0, to.Z - at.Z)
		if left.Magnitude < 0.15 then
			return at, lip, nil
		end
		local step = left.Unit * 0.12
		local x, z = at.X + step.X, at.Z + step.Z
		local y = groundAt(list, x, z, at.Y + KNEE)
		local wall = stopped(list, x, math.max(y, at.Y - KNEE), z)
		if wall then
			return at, lip, wall
		end
		lip = math.max(lip, math.abs(y - at.Y))
		if y < at.Y - KNEE then
			return Vector3.new(x, y, z), lip, { Key = `a fall of {at.Y - y}` }
		end
		at = Vector3.new(x, y, z)
	end
end

local STEP = InsideConfig.Hero and InsideConfig.Hero.StepHigh or 1
for _, id in STOREYS do
	local over = GridConfig.Grids[id].Over
	local state = full(over)
	local list = boxesOf(state, over)
	local stairs, frame = StoreyShape.Stairs(id), Inside.Frame(id)
	local grid = GridConfig.Grids[id]
	local x0, z0 = frame.X - grid.Columns / 2 * STUDS, frame.Z - grid.Rows / 2 * STUDS
	local x, z = x0 + stairs.X * STUDS, z0 + stairs.Z * STUDS
	local low, high = Inside.Level(stairs.From), Inside.Level(id)
	-- Before the way in, round the middle, and off onto the landing
	local path = { Vector3.new(x + stairs.Side * STUDS * 1.5, low, z + stairs.Way * STUDS * 0.5) }
	for quarter = 1, 31 do
		local outX, outZ = StoreyShape.Around(stairs, quarter * math.pi / 8)
		if quarter >= 2 and quarter <= 30 then
			table.insert(path, Vector3.new(x + outX * 0.62 * STUDS, 0, z + outZ * 0.62 * STUDS))
		end
	end
	table.insert(path, Vector3.new(x + stairs.Side * STUDS * 1.5, 0, z - stairs.Way * STUDS * 0.5))
	local function walk(points, now)
		local at, most, changes = points[1], 0, 0
		at = Vector3.new(at.X, groundAt(list, at.X, at.Z, now + 1), at.Z)
		local here = Inside.GridAt(at + Vector3.new(0, 3, 0), state, nil)
		local start = here
		for index = 2, #points do
			local lip, wall
			at, lip, wall = go(list, at, points[index])
			most = math.max(most, lip)
			local there = Inside.GridAt(at + Vector3.new(0, 3, 0), state, here)
			changes += if there == here then 0 else 1
			here = there
			if wall then
				return at, most, `{wall.Key} at point {index}`, start, here, changes
			end
		end
		return at, most, nil, start, here, changes
	end
	local at, lip, wall, from, to, changes = walk(path, low)
	check(
		`{id}: a hero walks up its stairs`,
		wall == nil and math.abs(at.Y - high) < 0.05 and lip <= STEP,
		`{string.format("%.1f of %.1f studs up, steps of %.2f", at.Y - low, high - low, lip)}{if wall
			then ", " .. wall
			else ""}`
	)
	check(
		`{id}: the grid he is on follows, once`,
		from == stairs.From and to == id and changes == 1,
		`{from} to {to}, {changes}`
	)
	local back = {}
	for index = #path, 1, -1 do
		table.insert(back, path[index])
	end
	at, lip, wall, from, to, changes = walk(back, high)
	check(
		`{id}: and down again`,
		wall == nil and math.abs(at.Y - low) < 0.05 and lip <= STEP,
		`{string.format("steps of %.2f", lip)}{if wall then ", " .. wall else ""}`
	)
	check(
		`{id}: the grid follows down, once`,
		from == id and to == stairs.From and changes == 1,
		`{from} to {to}, {changes}`
	)
end

-- He walks in every direction from everywhere, and never falls off, through the floor or out of the cavern
do
	local list = boxesOf(town, "Chest")
	local level = Inside.Level("Chest2")
	local tried, fell, first = 0, 0, nil
	local floor = StoreyShape.Floor("Chest2", town.Land.Chest2.Cells)
	local owner = Grid.Owner("Chest2", town.Buildings)
	for cell = 1, Grid.Count("Chest2"), 5 do
		if not floor[cell] or owner[cell] then
			continue
		end
		local from = Inside.Place("Chest2", cell)
		for turn = 0, 7 do
			local angle = turn * math.pi / 4 + cell
			local far = from + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 400
			local at, _, wall = go(list, from, far)
			tried += 1
			-- On the stairs one gets down, and nowhere else
			local there = Grid.CellAt("Chest2", (at - Inside.Frame("Chest2")) / Inside.Scale)
			local onStairs = there ~= nil and Grid.IsWell("Chest2", there)
			if wall == nil or string.find(wall.Key, "a fall", 1, true) or (at.Y < level - 0.1 and not onStairs) then
				fell += 1
				first = first or `cell {cell}, turn {turn}: {if wall then wall.Key else "out"} at {at}`
			end
		end
	end
	check(
		"nobody walks off a storey, through its floor or out of the rock",
		tried > 100 and fell == 0,
		`{fell} of {tried} {first or ""}`
	)
end

-- A house that is built where he stands, and the floors as InsideController asks for them
do
	local house = nil
	for _, building in town.Buildings do
		house = house or (if building.Grid == "Chest2" then building else nil)
	end
	local inside = Inside.Place("Chest2", house.Plot) + Vector3.new(0, 3, 0)
	local free = Inside.Unstick(town, "Chest2", inside)
	local cell = if free then Inside.CellAt("Chest2", free) else nil
	check(
		"whoever stands where a house is built up there is put beside it, on the same floor",
		free ~= nil and math.abs(free.Y - Inside.Level("Chest2")) < 0.01 and Inside.Walkable(town, "Chest2")[cell],
		tostring(free)
	)
	local place = Inside.Place("Chest2", Grid.Cell("Chest2", 24, 17)) + Vector3.new(0, 3, 0)
	check("on open floor he is left alone", Inside.Unstick(town, "Chest2", place) == nil)
	check("a place on a storey is on it", Inside.GridAt(place, town, "Chest") == "Chest2")
	check(
		"under it is the cavern",
		Inside.GridAt(place - Vector3.new(0, StoreyConfig.High[2] * STUDS, 0), town) == "Chest"
	)
	local grids = {}
	for _, id in InsideGround.Grids(town, "Chest") do
		grids[id] = true
	end
	check("the ground a hero gets has all open floors of the cavern", grids.Chest and grids.Chest2 and not grids.Chest3)
	check(
		"there is air for a hero under a storey, and over it",
		Inside.Headroom(town, "Chest", Grid.Cell("Chest", 16, 20)) == StoreyConfig.High[2]
			and Inside.Headroom(town, "Chest2", Grid.Cell("Chest2", 16, 20)) >= 2
	)
end

-- People walk on floor, and through none
do
	local walks = Walks.Town()
	Walks.Update(walks, town, 99)
	Walks.MakePlan(walks, town)
	local graph = walks.Graphs.Chest2
	local off = 0
	for _, cell in if graph then graph.Ground else {} do
		-- The cell of the stairs' way is where they go down
		off += if Grid.IsWay("Chest2", cell)
				or string.sub(town.Land.Chest2.Cells, cell, cell) ~= "x" and not Grid.IsWell("Chest2", cell)
			then 0
			else 1
	end
	check(
		"people walk on the storey, and only where it has a floor",
		graph ~= nil and #graph.Ground > 50 and off == 0,
		`{if graph then #graph.Ground else 0} cells, {off} off it`
	)
end

-- 3. The renderer ----------------------------------------------------------------------------------------------------------

local towns, crowd = Instance.new("Folder"), Instance.new("Folder")
towns.Name, crowd.Name = "Cities", "People"
towns.Parent, crowd.Parent = world, world
Renderer.Start(towns)
Renderer.SetQuality("High")
CityPeople.Start(Renderer, crowd)
CityPeople.SetQuality("High")
local ORIGIN = Inside.Origin(2)
local most, allowed = 0, 0
local function run(seconds)
	for _ = 1, math.ceil(seconds * 30) do
		clock += 1 / 30
		Renderer.Step(1 / 30)
		CityPeople.Step(1 / 30)
		local parts, limit = Renderer.Count(ME)
		if parts - limit > most - allowed or most == 0 then
			most, allowed = parts, limit
		end
	end
end
local function solve(part)
	local link = part:FindFirstChild("Stand") or part:FindFirstChildOfClass("Weld")
	if link == nil or link.Part0 == nil then
		return part.CFrame
	end
	return solve(link.Part0) * link.C0 * link.C1:Inverse()
end
local function folderOf()
	return towns:FindFirstChild(`City_{ME}`)
end
local function find(name)
	return folderOf():FindFirstChild(name)
end
-- Everything that is seen of a model, as text
local function dump(model)
	local lines = {}
	for _, thing in model:GetDescendants() do
		if thing:IsA("BasePart") then
			local at = solve(thing).Position
			table.insert(
				lines,
				string.format(
					"%s %.2f %.2f %.2f %.2f %s",
					thing.Name,
					at.X,
					at.Y,
					at.Z,
					thing.Transparency,
					thing.Color:ToHex()
				)
			)
		end
	end
	table.sort(lines)
	return table.concat(lines, "\n")
end
local function highest(model)
	local top = -math.huge
	for _, thing in model:GetDescendants() do
		if thing:IsA("BasePart") and thing.Transparency < 1 then
			top = math.max(top, solve(thing).Position.Y)
		end
	end
	return top
end

local three = city()
three.Open.Chest3 = true -- its landing alone
local stage = Stage.Build(ORIGIN, ME)
stage.UpperTorso.AssemblyLinearVelocity = Vector3.zero
Renderer.SetState(stage, three)
CityPeople.SetState(stage, three)
do
	local at = ORIGIN + Inside.Frame("Chest")
	camera.CFrame = Loader.Environment.CFrame.lookAt(at + Vector3.new(0, 220, -150), at)
end
local function seen()
	local list = {}
	for _, id in { "Chest", "Chest2", "Chest3" } do
		if Renderer.IsSeen(stage, id) then
			table.insert(list, id)
		end
	end
	return table.concat(list, " ")
end

Renderer.SetView("Above")
Renderer.SetFocus("Chest")
run(12)
check("from above, looking at the cavern: no storey is there", seen() == "Chest", seen())
check(
	"only the foot of its stairs",
	find("StairsChest2") ~= nil and find("StairsChest3") == nil and find("Shade") == nil
)
local before, tall = dump(find("Chest")), highest(find("Chest"))

Renderer.SetFocus("Chest2")
run(12)
check("looking at Chest2: it and the cavern, not Chest3", seen() == "Chest Chest2", seen())
local shade = find("Shade")
local pane = if shade then shade:FindFirstChild("Shade") else nil
check("what is below is dimmed by one pane", pane ~= nil and pane.Transparency > 0 and pane.Transparency < 1)
if pane then
	local y = solve(pane).Position.Y - ORIGIN.Y
	check("which lies right under the floor", y < Inside.Level("Chest2") and y > Inside.Level("Chest2") - STUDS, `{y}`)
end
check(
	"the rock goes up to its ceiling",
	highest(find("Chest")) > tall + 5,
	`{highest(find("Chest"))} instead of {tall}`
)
check("the stairs to Chest3 begin on it", find("StairsChest3") ~= nil and find("StairsChest2") == nil)
do
	local overlays, parts = 0, 0
	for _, thing in shade:GetDescendants() do
		overlays += if thing:IsA("BasePart") and thing.Transparency < 1 then 1 else 0
	end
	for _, thing in find("Chest2"):GetDescendants() do
		parts += if thing:IsA("BasePart") then 1 else 0
	end
	check("the pane is one part", overlays == 1, `{overlays}`)
	print(`     Chest2 of the city, as the renderer draws it: {parts} parts`)
end
-- A pointer finds its floor, and not what lies dimmed under it
do
	local wrong, tried = 0, 0
	local owner = Grid.Owner("Chest2", three.Buildings)
	for cell = 1, Grid.Count("Chest2"), 11 do
		local column, row = Grid.At("Chest2", cell)
		local free = true
		for near = 0, 4 do
			local other = if row - near >= 1 then Grid.Cell("Chest2", column, row - near) else nil
			free = free and (other == nil or owner[other] == nil)
		end
		if free then
			tried += 1
			local at = ORIGIN + Inside.Place("Chest2", cell)
			local eye = at + Vector3.new(0, 120, -70)
			local grid, there = Renderer.Pick({ Origin = eye, Direction = at - eye }, stage)
			wrong += if grid == "Chest2" and there == cell then 0 else 1
		end
	end
	check("a pointer finds the cell of the storey it is on", tried > 50 and wrong == 0, `{wrong} of {tried} wrong`)
	local cell = Grid.Cell("Chest2", 24, 17)
	local place = Renderer.CellCFrame(stage, "Chest2", cell)
	check(
		"the renderer and Shared/Inside agree on it",
		place ~= nil and (place.Position - ORIGIN - Inside.Place("Chest2", cell)).Magnitude < 0.01
	)
	local base = CityMath.Base(stage, "Chest2", Inside.Scale)
	check(
		"and so does the planning view",
		base ~= nil
			and (base * (Grid.Place("Chest2", cell) * Inside.Scale) - ORIGIN - Inside.Place("Chest2", cell)).Magnitude
				< 0.01
	)
end
-- Its houses stand on it
do
	local houses, stood = 0, 0
	for _, building in three.Buildings do
		if building.Grid == "Chest2" then
			houses += 1
			local model = Renderer.BuildingModel(ME, building.Id)
			if model then
				local at = (solve(model.PrimaryPart) * model.PrimaryPart.PivotOffset).Position - ORIGIN
				stood += if (at - Inside.Place("Chest2", building.Plot)).Magnitude < 0.5 then 1 else 0
			end
		end
	end
	check("its houses stand on it", houses > 4 and stood == houses, `{stood} of {houses}`)
end

Renderer.SetFocus("Chest3")
run(12)
check("looking at Chest3: all three", seen() == "Chest Chest2 Chest3", seen())

Renderer.SetFocus("Chest")
run(12)
check(
	"back at the cavern all is as it was",
	dump(find("Chest")) == before and find("Shade") == nil and seen() == "Chest",
	seen()
)

Renderer.SetView("Foot")
run(12)
check(
	"on foot every floor is there, and nothing is dimmed",
	seen() == "Chest Chest2 Chest3" and find("Shade") == nil,
	seen()
)
check("with whole stairs", find("StairsChest2") == nil and find("StairsChest3") == nil)
Renderer.SetView("Above")
run(12)
check("and from above it is as it was once more", dump(find("Chest")) == before)
check("never more parts than allowed", most <= allowed, `{most} of {allowed}`)
do
	local lights = 0
	Renderer.SetFocus("Chest2")
	run(12)
	for _, thing in folderOf():GetDescendants() do
		lights += if thing:IsA("PointLight") and thing.Enabled then 1 else 0
	end
	print(`     lights with Chest2 in focus: {lights}`)
end
-- What is marked for floor, and the cell that is being laid
do
	local cell = Grid.Cell("Chest2", 24, 19)
	three.Marks = { Chest2 = { cell, cell + 48, cell + 96 } }
	three.Digging = { Grid = "Chest2", Cell = cell, Share = 0.6 }
	Renderer.SetState(stage, three)
	run(3)
	local marks, laying = find("Marks"), find("Digging")
	local wide = if marks then marks:FindFirstChild("Mark") else nil
	check(
		"floor that is marked shows as pale planks",
		wide ~= nil
			and wide.Transparency > 0
			and math.abs(solve(wide).Position.Y - ORIGIN.Y - Inside.Level("Chest2")) < 2
	)
	check("and the cell they lay grows plank by plank", laying ~= nil and #laying:GetChildren() >= 3)
	three.Marks, three.Digging = nil, nil
	Renderer.SetState(stage, three)
	run(3)
	check("which go with the marks", find("Marks") == nil and find("Digging") == nil)
end
-- The rock shows its face alone: it changes with the heading of the camera
do
	local function shown()
		local count, all = 0, 0
		for _, thing in find("Chest"):GetDescendants() do
			if thing:IsA("BasePart") and thing.Name == "Roof" then
				all += 1
				count += if thing.Transparency < 1 then 1 else 0
			end
		end
		return count, all
	end
	local front, all = shown()
	check("from above a part of the rock over the cliffs is shown", front > 0 and front < all, `{front} of {all}`)
end
Renderer.SetFocus("Skull")
run(6)
check(
	"in another cavern nothing of these floors is left",
	seen() == "" and find("Shade") == nil and find("StairsChest3") == nil
)
Renderer.SetFocus("LeftShoulder")
run(4)
check("on the shoulder none of them is there", seen() == "", seen())

-- The game turns its quality down while a storey is looked at: the finer rock must make way for the houses
do
	Renderer.SetQuality("Medium")
	Renderer.SetFocus("Chest")
	run(8)
	Renderer.SetFocus("Chest2")
	run(8)
	Renderer.SetQuality("Low")
	run(8)
	local houses = 0
	for _, building in three.Buildings do
		houses += if Renderer.BuildingModel(ME, building.Id) then 1 else 0
	end
	local parts, limit = Renderer.Count(ME)
	check("on Low its houses are still there", houses == #three.Buildings, `{houses} of {#three.Buildings}`)
	check("within what Low allows", parts <= limit, `{parts} of {limit}`)
end

print(`storey_run: {passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
