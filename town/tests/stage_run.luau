-- The hero's stage with caverns (HERO.md and CAVERNS.md together): GridConfig.Caverns is on here, whatever the repository
-- says. The real CityRenderer and CityPeople on a stage and on golems, without Roblox Studio: what is drawn where, that nothing
-- of a cavern is on a body but the lit hollow of the chest, and that people walk on floor and never through rock.
--   lune run tests/stage_run.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

require("./roblox_loader").Caverns(true)
local Rig = require("./preview/golem_rig")

local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance
local Loader, Golem = Rig.Loader, Rig.Golem
local ME, OTHER = 7, 9
local SCALE = 4

local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then
		passed += 1
	else
		failed += 1
	end
	print(`{if ok then "PASS" else "FAIL"}  {name}{if detail then `  ({detail})` else ""}`)
end

math.randomseed(11)
local dice = {
	NextNumber = function(_, a, b)
		return if a then a + math.random() * (b - a) else math.random()
	end,
	NextInteger = function(_, a, b)
		return math.random(a, b)
	end,
}

-- What Lune lacks, as in preview/city_smoke -------------------------------------------------------------------------

local clock = 100
local world = Instance.new("Folder")
local camera = { CFrame = CFrame.new(0, 0, -40), FieldOfView = 50, ViewportSize = roblox.Vector2.new(1280, 720) }
Loader.Environment.os = {
	clock = function()
		return clock
	end,
}
Loader.Environment.Random = {
	new = function()
		return dice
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

-- The stage makes real parts in the workspace; the renderer asks it only for the camera and the night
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
local CityConfig = Loader.Require("src/shared/Config/CityConfig.luau")
local Grid = Loader.Require("src/shared/Grid.luau")
local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local Inside = Loader.Require("src/shared/Inside.luau")
local CavernStyle = Loader.Require("src/shared/Config/CavernStyle.luau")
local InsideConfig = Loader.Require("src/shared/Config/InsideConfig.luau")
local KingdomMaker = Loader.Require("src/shared/Sim/KingdomMaker.luau")
local KingdomSim = Loader.Require("src/shared/Sim/KingdomSim.luau")
local LandStyle = Loader.Require("src/shared/Config/LandStyle.luau")
local People = Loader.Require("src/shared/Config/CityPeopleConfig.luau")
local Walks = Loader.Require("src/client/City/Walks.luau")

assert(GridConfig.Caverns, "this run is about caverns")
local CAVERNS = { "Chest", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Skull" }
local CELL = GridConfig.Cell

local function kingdom(id)
	local state = KingdomMaker.OldMoss(id, "Test", 5)
	for grid in GridConfig.Grids do
		state.Open[grid] = not Grid.Shape(grid).Storey -- those open by their stairs, see storey_run (STOREYS.md)
	end
	return state
end

-- 1. Walks ----------------------------------------------------------------------------------------------------------

local OPEN = { ["."] = true, ["r"] = true }
local function isFloor(state, id, x, z)
	local cell = Grid.CellAt(id, Vector3.new(x, 0, z))
	return cell ~= nil and OPEN[string.sub(state.Land[id].Cells, cell, cell)] == true, cell
end
do
	local fresh = KingdomSim.new(5, "New")
	local dry, wet = 0, 0
	for name, state in { New = fresh, Moss = kingdom(5) } do
		local town = Walks.Town()
		Walks.Update(town, state, 99)
		Walks.MakePlan(town, state)
		local stairs, off, lost, arrived, seen, spots = 0, 0, 0, 0, 0, 0
		for _, id in CAVERNS do
			local graph = town.Graphs[id]
			if graph == nil then
				continue
			end
			local owner = Grid.Owner(id, state.Buildings)
			local walkable = Inside.Walkable(state, id)
			for _, cell in graph.Ground do
				local letter = string.sub(state.Land[id].Cells, cell, cell)
				if not OPEN[letter] or (owner[cell] and owner[cell].Kind ~= "Gatehouse") then
					off += 1
				end
				seen += if walkable[cell] then 1 else 0
				for _, near in graph.Links[cell] do
					stairs += if Walks.Kind(graph, cell, near) == "Walk" then 0 else 1
				end
			end
			-- Every place people stand at is on floor or in the building it belongs to
			local lists = { graph.Uses }
			for _, list in graph.Works do
				table.insert(lists, list)
			end
			for _, list in graph.Guards do
				table.insert(lists, list)
			end
			local doors = {}
			for _, door in graph.Doors do
				table.insert(doors, door)
			end
			table.insert(lists, doors)
			for _, list in lists do
				for _, spot in list do
					local fine, cell = isFloor(state, id, spot.X, spot.Z)
					if not fine and not (cell and owner[cell] and owner[cell].Id == spot.Id) then
						spots += 1
					end
				end
			end
			local goals = {}
			for _, bag in town.Plan[id] do
				for _, errand in bag.List do
					table.insert(goals, errand)
				end
			end
			for _, spot in graph.Ways do
				table.insert(
					goals,
					{ From = spot, To = Walks.Around(Walks.New(graph, spot.Cell, 0.5), spot.Cell, dice) }
				)
			end
			for n = 1, math.min(80, #goals) do
				local errand = goals[math.random(#goals)]
				local w = Walks.New(graph, graph.Ground[1], math.random())
				Walks.Emerge(w, graph, errand.From or graph.Ways[next(graph.Ways)], errand.To)
				local now, result = 0, nil
				while now < 200 and result == nil do
					now += 1 / 30
					result = Walks.Step(w, "Live", now, 1 / 30, People.Walk)
					if w.Mode == "Go" then
						off += if isFloor(state, id, w.X, w.Z) then 0 else 1
					end
				end
				if result == "Lost" or result == nil then
					lost += 1
				else
					arrived += 1
				end
			end
		end
		check(
			`{name}: people walk on all open floor of the caverns`,
			seen > 0 and off == 0,
			`{seen} cells, {off} steps off it`
		)
		check(`{name}: a cavern has no stairs in it`, stairs == 0, `{stairs}`)
		check(`{name}: nobody works, waits or stands guard in rock`, spots == 0, `{spots} places`)
		check(`{name}: everybody arrives`, lost == 0 and arrived > 0, `{arrived} arrived, {lost} lost`)

		-- Water and walls are not painted in a cavern, on rock least of all
		for _, id in CAVERNS do
			for cell = 1, Grid.Count(id), 5 do
				for _, tool in { "Water", "Wall" } do
					wet += if Grid.CanPaint(state, id, cell, tool) then 1 else 0
				end
				dry += 1
			end
		end
	end
	check("no water and no kingdom wall can be painted in a cavern", wet == 0, `{dry} cells tried`)

	-- Digging: they stand on floor before the rock that is marked, looking at it, and go on when it is gone
	local town = Walks.Town()
	Walks.Update(town, fresh, 99)
	local graph = town.Graphs.Chest
	local marks = {}
	for cell = 1, Grid.Count("Chest") do
		if #marks < 9 and Grid.CanPaint(fresh, "Chest", cell, "Dig") and cell % 5 == 0 then
			table.insert(marks, cell)
		end
	end
	fresh.Marks = { Chest = marks }
	local places = Walks.DigPlaces(graph, fresh)
	local wrong = 0
	for _, place in places do
		local fine = isFloor(fresh, "Chest", place.X, place.Z)
		local ahead = CFrame.Angles(0, place.Yaw, 0).LookVector * CELL * 0.6
		local before = Grid.CellAt("Chest", Vector3.new(place.X + ahead.X, 0, place.Z + ahead.Z))
		wrong += if fine and before == place.Rock then 0 else 1
	end
	check(
		"diggers stand on the floor and face their rock",
		#places == #marks and wrong == 0,
		`{#places} of {#marks}, {wrong} wrong`
	)
	local w = Walks.New(graph, places[1].Cell, 0.3)
	Walks.Send(w, places[1])
	fresh.Land.Chest.Cells = Grid.Set(fresh.Land.Chest.Cells, places[1].Rock, ".")
	local after = Walks.Build("Chest", fresh.Land.Chest.Cells, fresh.Buildings)
	check("when the rock is dug they need another", not Walks.Adapt(w, after))
end

-- 2. The renderer --------------------------------------------------------------------------------------------------------

local towns, crowd = Instance.new("Folder"), Instance.new("Folder")
towns.Name, crowd.Name = "Cities", "People"
towns.Parent, crowd.Parent = world, world
Renderer.Start(towns)
Renderer.SetQuality("High")
CityPeople.Start(Renderer, crowd)
CityPeople.SetQuality("High")

local over = 0
local function run(seconds)
	for _ = 1, math.ceil(seconds * 30) do
		clock += 1 / 30
		Renderer.Step(1 / 30)
		CityPeople.Step(1 / 30)
		for _, id in { ME, OTHER } do
			local parts, limit = Renderer.Count(id)
			over = math.max(over, parts - limit)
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
local function partsOf(folder)
	local list = {}
	for _, thing in folder:GetDescendants() do
		if thing:IsA("BasePart") then
			table.insert(list, thing)
		end
	end
	return list
end
local function lookAt(eye, at)
	camera.CFrame = Loader.Environment.CFrame.lookAt(eye, at)
end
local function outside(parts, low, high)
	local count, first = 0, nil
	for _, part in parts do
		local at = solve(part).Position
		if at.X < low.X or at.X > high.X or at.Y < low.Y or at.Y > high.Y or at.Z < low.Z or at.Z > high.Z then
			count += 1
			first = first or `{part.Name} at {at}`
		end
	end
	return count, first
end

local ORIGIN = Inside.Origin(2)
local state = kingdom(ME)
local stage = Stage.Build(ORIGIN, ME)
stage.UpperTorso.AssemblyLinearVelocity = Vector3.zero -- lune knows it but has no value for it
Renderer.SetState(stage, state)
CityPeople.SetState(stage, state)

for name, at in Inside.PartFrames() do
	local part = stage:FindFirstChild(name)
	if part == nil or (part.CFrame.Position - ORIGIN - at).Magnitude > 0.01 or not part.Anchored then
		check(`the stage holds {name}`, false)
	end
end

-- The rock around it, the slopes at its rim that fall away outwards, and their depth
local around = Vector3.new(1, 0, 1) * (CavernStyle.Margin + CavernStyle.Mesh.Slope.Deep) * InsideConfig.Cell
local under = Vector3.new(0, 8 + CavernStyle.Mesh.Slope.High * InsideConfig.Cell, 0)
for _, id in CAVERNS do
	local low, high = Inside.Room(id)
	local middle = ORIGIN + (low + high) / 2
	Renderer.SetFocus(id)
	lookAt(
		ORIGIN + Vector3.new((low.X + high.X) / 2, low.Y + 200, high.Z + 60),
		Vector3.new(middle.X, ORIGIN.Y + low.Y, middle.Z)
	)
	run(12)
	local folder = towns:FindFirstChild(`City_{ME}`)
	local drawn = partsOf(folder)
	local count, first = outside(drawn, ORIGIN + low - around - under, ORIGIN + high + around)
	local houses, stood = 0, 0
	for _, building in state.Buildings do
		if building.Grid == id then
			houses += 1
			local model = Renderer.BuildingModel(ME, building.Id)
			if model then
				local base = model.PrimaryPart
				local at = (solve(base) * base.PivotOffset).Position - ORIGIN
				stood += if (at - Inside.Place(id, building.Plot)).Magnitude < 0.5 then 1 else 0
			end
		end
	end
	check(
		`{id} is drawn on the stage where Shared/Inside has it, and nothing else`,
		#drawn > 40 and count == 0,
		`{#drawn} parts, {count} elsewhere {first or ""}`
	)
	check(`{id}: its houses stand on their plots`, houses > 0 and stood == houses, `{stood} of {houses}`)
	local cell = Grid.Cell(id, 5, 5)
	local place = Renderer.CellCFrame(stage, id, cell)
	check(
		`{id}: the renderer and Shared/Inside agree on a cell`,
		place ~= nil and (place.Position - ORIGIN - Inside.Place(id, cell)).Magnitude < 0.01
	)
	local folk = partsOf(crowd)
	local lost, who = outside(
		folk,
		ORIGIN + low - around - Vector3.new(0, 3, 0),
		ORIGIN + low + (high - low) * Vector3.new(1, 0, 1) + around + Vector3.new(0, 30, 0)
	)
	check(`{id}: people are in it`, #folk > 10 and lost == 0, `{#folk} parts, {lost} elsewhere {who or ""}`)
end
check("never more parts than allowed", over <= 0, `{over}`)

-- Real lights, and windows that are lit by day
do
	Renderer.SetFocus("Chest")
	lookAt(ORIGIN + Inside.Frame("Chest") + Vector3.new(0, 90, 60), ORIGIN + Inside.Frame("Chest"))
	run(10)
	local lights = 0
	for _, thing in towns:GetDescendants() do
		lights += if thing:IsA("PointLight") then 1 else 0
	end
	check("the heart and the lamps give light", lights >= 3, `{lights}`)
	-- Pointing at the floor and at the rock
	local wrong, tried = 0, 0
	local cells = state.Land.Chest.Cells
	local owner = Grid.Owner("Chest", state.Buildings)
	for cell = 1, #cells, 7 do
		local rock = string.sub(cells, cell, cell) == "0"
		local column, row = Grid.At("Chest", cell)
		-- Nothing of rock or houses just before it, or that is pointed at rightly
		local free = owner[cell] == nil
		for near = 1, 4 do
			local other = if row + near <= 44 then Grid.Cell("Chest", column, row + near) else nil
			free = free and (rock or other == nil or (owner[other] == nil and string.sub(cells, other, other) ~= "0"))
			free = free and (not rock or other == nil or string.sub(cells, other, other) == "0")
		end
		if not free then
			continue
		end
		tried += 1
		local at = ORIGIN + Inside.Place("Chest", cell) + Vector3.new(0, if rock then 3.6 * 6 - 0.1 else 0, 0)
		local eye = at + Vector3.new(0, 100, 60)
		local grid, there = Renderer.Pick({ Origin = eye, Direction = at - eye }, stage)
		wrong += if grid == "Chest" and there == cell then 0 else 1
	end
	check("a pointer finds the cell it is on", tried > 30 and wrong == 0, `{wrong} of {tried} wrong`)
	Renderer.Ghost(stage, "House", "Chest", Grid.Cell("Chest", 24, 12), 0, true)
	local ghost = towns:FindFirstChild("Ghost")
	check(
		"a ghost stands in the cavern",
		ghost ~= nil
			and (solve(ghost.PrimaryPart).Position - ORIGIN - Inside.Place("Chest", Grid.Cell("Chest", 24, 12))).Magnitude
				< 40
	)
	Renderer.ClearGhost()
	-- Chalk, and the cell that is being dug
	local marks = {}
	for cell = 1, #cells do
		if #marks < 6 and Grid.CanPaint(state, "Chest", cell, "Dig") then
			table.insert(marks, cell)
		end
	end
	state.Marks = { Chest = marks }
	state.Digging = if marks[1] then { Grid = "Chest", Cell = marks[1], Share = 0.4 } else nil
	Renderer.SetState(stage, state)
	CityPeople.SetState(stage, state)
	run(3)
	local folder = towns:FindFirstChild(`City_{ME}`)
	check(
		"marks and the cell being dug are shown",
		#marks > 0 and folder:FindFirstChild("Marks") ~= nil and folder:FindFirstChild("Digging") ~= nil,
		`{#marks}`
	)
end

-- On a deck the caverns below it are not drawn
Renderer.SetFocus("LeftShoulder")
do
	local at = ORIGIN + Inside.Place("LeftShoulder", Grid.Cell("LeftShoulder", 15, 17))
	lookAt(at + Vector3.new(0, 90, 70), at)
	run(6)
	local seen = {}
	for _, id in CAVERNS do
		if Renderer.IsSeen(stage, id) then
			table.insert(seen, id)
		end
	end
	check(
		"on the shoulder no cavern is drawn",
		#seen == 0 and Renderer.IsSeen(stage, "LeftShoulder"),
		table.concat(seen, ", ")
	)
end
Renderer.SetFocus(nil)
Renderer.Remove(ME)
CityPeople.Remove(ME)
stage:Destroy()

-- 3. On bodies ------------------------------------------------------------------------------------------------------------

local function golem(id, x, kind)
	local host = Rig.Body(SCALE, Rig.Poses.Idle, CFrame.new(x, 0, 0))
	host:SetAttribute("TownId", id)
	host:SetAttribute("BodyScale", SCALE)
	Golem.Dress(host, SCALE, kind, 7)
	host:SetAttribute("ChestDoor", 100)
	host.UpperTorso.AssemblyLinearVelocity = Vector3.zero -- lune knows it but has no value for it
	host.Parent = world
	return host
end
for index, one in { { ME, "own" }, { OTHER, "another's" } } do
	local host = golem(one[1], index * 300, "Fieldstone")
	local own = kingdom(one[1])
	own.Marks, own.Flood = { Chest = { 3, 4, 5 } }, 0.6
	own.Digging = { Grid = "Chest", Cell = 3, Share = 0.5 }
	Renderer.SetState(host, own)
	CityPeople.SetState(host, own)
	local at = Vector3.new(index * 300, 0, 0)
	for _, eye in { Vector3.new(-6, 4, -30), Vector3.new(5, 8, 24), Vector3.new(0, -3, -14) } do
		lookAt(at + eye, at)
		run(5)
	end
	local chest = host.UpperTorso
	local folder = towns:FindFirstChild(`City_{one[1]}`)
	local mouth = folder:FindFirstChild("Chest")
	local cave = GridConfig.Caves.Chest
	local parts, far = if mouth then partsOf(mouth) else {}, 0
	for _, part in parts do
		local place = chest.CFrame:PointToObjectSpace(solve(part).Position) / SCALE
		local from = place - cave.Center
		far += if math.abs(from.X) <= 0.95
				and from.Y >= -0.05
				and from.Y <= 1.9
				and math.abs(from.Z) <= 0.65
			then 0
			else 1
	end
	check(
		`{one[2]} golem: behind the chest's doors is a small lit hollow`,
		#parts >= 8 and #parts <= LandStyle.ChestMouth.Cost and far == 0,
		`{#parts} parts, {far} elsewhere`
	)
	local lights = 0
	for _, thing in mouth:GetDescendants() do
		lights += if thing:IsA("PointLight") then 1 else 0
		-- Only the core that everything hangs on is there without being seen
		if thing:IsA("BasePart") and thing.Transparency > 0 and thing.Size.X > 0.06 * SCALE then
			far += 1
		end
	end
	check(`{one[2]} golem: with one light, and nothing to see through`, lights == 1 and far == 0, `{lights} lights`)
	local other, houses = {}, 0
	for _, id in CAVERNS do
		if id ~= "Chest" and folder:FindFirstChild(id) then
			table.insert(other, id)
		end
		if Renderer.DoorGoal(host, id) > 0 and id ~= "Chest" then
			table.insert(other, `{id} opens`)
		end
		if Renderer.IsSeen(host, id) or Renderer.CellCFrame(host, id, 1) ~= nil then
			table.insert(other, `{id} counts as seen`)
		end
	end
	for _, building in own.Buildings do
		if GridConfig.Grids[building.Grid].Kind == "Cavern" and Renderer.BuildingModel(one[1], building.Id) then
			houses += 1
		end
	end
	check(
		`{one[2]} golem: nothing else of a cavern is on it`,
		#other == 0
			and houses == 0
			and folder:FindFirstChild("Marks") == nil
			and folder:FindFirstChild("Digging") == nil,
		`{houses} houses, {table.concat(other, ", ")}`
	)
	local model
	for _, building in own.Buildings do
		model = model or (building.Grid == "LeftShoulder" and Renderer.BuildingModel(one[1], building.Id))
	end
	check(
		`{one[2]} golem: its decks are as ever`,
		model ~= nil and model ~= false and folder:FindFirstChild("LeftShoulder") ~= nil
	)
	-- Nobody and nothing floats: all people are close to the body
	local body = 0
	lookAt(at + Vector3.new(-12, 12, -10), at + Vector3.new(-5, 4, 0))
	run(8)
	for _, part in partsOf(crowd) do
		body = math.max(body, (solve(part).Position - at).Magnitude)
	end
	check(
		`{one[2]} golem: its people are on its decks`,
		body < 6 * SCALE,
		string.format("%.1f studs away at most", body)
	)
	local from = at + Vector3.new(0, -2, -30)
	local grid = Renderer.Pick({ Origin = from, Direction = Vector3.new(0, 0, 1) }, host)
	check(`{one[2]} golem: a pointer finds no cavern on it`, grid == nil or GridConfig.Grids[grid].Kind == "Deck")
	Renderer.Ghost(host, "House", "Chest", 5, 0, true)
	check(`{one[2]} golem: no ghost either`, towns:FindFirstChild("Ghost") == nil)
	-- A growing body takes the hollow along
	host:SetAttribute("BodyScale", SCALE * 1.2)
	run(1)
	Renderer.Remove(one[1])
	CityPeople.Remove(one[1])
	host:Destroy()
end
-- 4. Rock before the camera: seen through, and only that ----------------------------------------------------------------

do
	local NearWall = Loader.Require("src/client/Inside/NearWall.luau")
	local InsideCamera = Loader.Require("src/shared/InsideCamera.luau")
	for name, state in { New = KingdomSim.new(ME, "New"), Moss = kingdom(ME) } do
		local stage = Stage.Build(Vector3.zero, ME)
		Renderer.SetQuality("High")
		Renderer.SetState(stage, state)
		Renderer.SetFocus("Chest")
		local low, high = Inside.Room("Chest")
		local area = { Low = low, High = high, Wall = false, Out = -1 }
		-- Over the near end of the open floor, where a wall hides most
		local near = nil
		for cell in Inside.Walkable(state, "Chest") do
			local place = Inside.Place("Chest", cell)
			near = if near == nil or place.Z > near.Z then place else near
		end
		local view = InsideCamera.Start(area, near, 110)
		local eye, focus = InsideCamera.Pose(area, view, low.Y)
		lookAt(eye, focus)
		run(4)
		local land = Renderer.LandModel(ME, "Chest")
		check(`{name}: the cavern's land is drawn`, land ~= nil)
		local parts, boxes = {}, {}
		for _, part in land:GetDescendants() do
			-- The roof is not to be seen from above, so it hides nothing
			if part:IsA("BasePart") and part.Transparency < 1 then
				table.insert(parts, part)
				table.insert(boxes, { Part = part, Frame = solve(part) })
			end
		end
		local function hidden(solid)
			local count, all = 0, 0
			for cell in Inside.Walkable(state, "Chest") do
				local place = Inside.Place("Chest", cell)
				if math.abs(place.X - near.X) < 90 and near.Z - place.Z < 60 then
					all += 1
					for _, box in boxes do
						if
							solid(box.Part, box.Frame)
							and NearWall.Crosses(box.Frame, box.Part.Size, eye, place + Vector3.new(0, 2, 0))
						then
							count += 1
							break
						end
					end
				end
			end
			return count / all, all
		end
		-- The heart with its ribs, and the lamps, stand in the open and may be before a street
		local function heart(frame, part)
			local at = frame.Position - Inside.Frame("Chest")
			if part.Name == "Rubble" then
				return false -- a heap at the foot of the rock, which comes close in a new golem
			end
			return part.Name == "Lit" or math.max(math.abs(at.X), math.abs(at.Z)) < 4.5 * InsideConfig.Cell
		end
		local clear, wrong = {}, 0
		for _, box in boxes do
			clear[box.Part] = NearWall.Hides(state, "Chest", box.Frame, box.Part.Size, eye)
			wrong += if clear[box.Part] and heart(box.Frame, box.Part) then 1 else 0
		end
		local before = hidden(function(part, frame)
			return not heart(frame, part)
		end)
		local after, all = hidden(function(part, frame)
			return not heart(frame, part) and not clear[part]
		end)
		local faded = 0
		for _, on in clear do
			faded += if on then 1 else 0
		end
		check(
			`{name}: rock before the camera does not hide the last streets`,
			after < 0.12 and after <= before and wrong == 0,
			string.format(
				"%.2f of %d cells hidden, %.2f without it; %d of %d parts seen through",
				after,
				all,
				before,
				faded,
				#parts
			)
		)
		Renderer.Remove(ME)
		CityPeople.Remove(ME)
		stage:Destroy()
	end
end

-- 5. Soldiers who board, shots and the build screen's ground --------------------------------------------------------------

do
	local Places = Loader.Require("src/client/Boarding/BoardingPlaces.luau")
	local Sim = Loader.Require("src/shared/Sim/BoardingSim.luau")
	local CityMath = Loader.Require("src/client/Ui/CityMath.luau")
	local stage = Stage.Build(Vector3.new(0, 3000, 0), ME)
	local body = Instance.new("Model")
	body:SetAttribute("BodyScale", SCALE)
	for _, grid in GridConfig.Grids do
		if body:FindFirstChild(grid.BodyPart) == nil then
			local part = Instance.new("Part")
			part.Name = grid.BodyPart
			part.CFrame = CFrame.new(0, 50, 0)
			part.Parent = body
		end
	end
	body.Parent = world
	local cave = GridConfig.Caves.Chest
	local out, off, nodes, limbs = 0, 0, 0, 0
	for _, id in CAVERNS do
		for cell = 1, Grid.Count(id), 7 do
			local node = Sim.Node(id, cell)
			local on = Places.Frame(body, node, SCALE)
			local at = (on.Position - Vector3.new(0, 50, 0)) / SCALE - GridConfig.Caves[id].Center
			nodes += 1
			if id == "Chest" then
				local style = LandStyle.ChestMouth
				local inside = math.abs(at.X) < cave.Columns * CELL / 2 - style.Thick
					and at.Y >= style.Thick - 1e-3
					and at.Y < 0.3
					and at.Z > style.Front
					and at.Z < style.Back
				out += if inside then 0 else 1
			else
				limbs += if at.Magnitude < 1.2 then 0 else 1
			end
			local there = Places.Frame(stage, node, Inside.Scale)
			local place = Vector3.new(0, 3000, 0) + Inside.Place(id, cell)
			off += if (there.Position - place).Magnitude < 0.05 then 0 else 1
		end
	end
	check("who boards a golem walks in the lit hollow of its chest", out == 0, `{out} of {nodes} places outside`)
	check("in the limbs they stay in the stone", limbs == 0, `{limbs}`)
	check("on the stage they walk where the cavern is", off == 0, `{off}`)
	local lost = 0
	for _, id in CAVERNS do
		lost += if CityMath.Base(body, id, SCALE) == nil and CityMath.Base(stage, id, Inside.Scale) then 0 else 1
		local mouth = Grid.Mouth(body, id)
		local far = (mouth.Position - Vector3.new(0, 50, 0) - GridConfig.Caves[id].Center * SCALE).Magnitude
		lost += if far < 0.01 then 0 else 1
	end
	check("the build screen looks at caverns on the stage only, shots leave by the mouth", lost == 0, `{lost}`)
	check("a deck has no mouth", Grid.Mouth(body, "Back") == nil and CityMath.Base(body, "Back", SCALE) ~= nil)
	body:Destroy()
	stage:Destroy()
end

check("never more parts than allowed on bodies", over <= 0, `{over}`)

print(`stage_run: {passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
