-- Runs the real CityRenderer against a pretend client, without Roblox Studio: budgets at every quality, what is seen from
-- where, patches, painting, damage, building, growing, respawning, picking and ghosts, with times. It also writes what the
-- renderer has put into the world from several cameras to scenes.json, for city.mjs.
--   lune run tests/preview/city_smoke.luau [out folder]
-- The mountains begin without their meshes, which arrive after the first picture; PARTS=1 goes on without them.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Stage = require("./mesh_stage")
Stage.Install(require("../roblox_loader"), {})
local Rig = require("./golem_rig")
local Maps = require("./land_maps")

local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance
local Loader, Golem = Rig.Loader, Rig.Golem
local out = process.args[1]
local ME, OTHER = 7, 9
local SCALE, GROUND = 4, -15.3

local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")

-- What Lune lacks --------------------------------------------------------------------------------------------------

local clock = 100
local velocity = Vector3.zero
local camera = { CFrame = CFrame.new(0, 0, -40), FieldOfView = 60, ViewportSize = roblox.Vector2.new(1280, 900) }
local world = Instance.new("Folder")
local night = false
Loader.Environment.workspace = {
	CurrentCamera = camera,
	GetAttribute = function(_, name)
		return name == "IsNight" and night
	end,
}
Loader.Environment.os = {
	clock = function()
		return clock
	end,
}
Loader.Environment.Ray = {
	new = function(origin, direction)
		return { Origin = origin, Direction = direction }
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
local PATH = "src/client/City/CityRenderer.luau"
do
	local node = shared.Shared.Parent.client.City.CityRenderer
	local own = table.clone(Loader.Environment)
	own.script = node
	own.require = function(target)
		return Loader.Require(target.__path)
	end
	-- Lune knows this property but cannot give it a value
	local source = fs.readFile(PATH):gsub("part%.AssemblyLinearVelocity", "TestVelocity()")
	own.TestVelocity = function()
		return velocity
	end
	Loader.Replace(PATH, luau.load(source, { debugName = PATH, environment = own, injectGlobals = true })())
end
local Renderer = Loader.Require(PATH)
local Grid = Loader.Require("src/shared/Grid.luau")
local CityConfig = Loader.Require("src/shared/Config/CityConfig.luau")
local LandStyle = Loader.Require("src/shared/Config/LandStyle.luau")
local CaveLand = Loader.Require("src/client/City/CaveLand.luau")
local LimbDoors = Loader.Require("src/client/City/LimbDoors.luau")

-- Helpers ------------------------------------------------------------------------------------------------------------

local function makeHost(id, x, pose)
	local host = Rig.Body(SCALE, pose or Rig.Poses.Idle, CFrame.new(x, GROUND + 3 * SCALE, 0))
	host:SetAttribute("TownId", id)
	host:SetAttribute("BodyScale", SCALE)
	Golem.Dress(host, SCALE, "Fieldstone", 7)
	host:SetAttribute("ChestDoor", 100)
	host.Parent = world
	return host
end

local towns = Instance.new("Folder")
towns.Name = "Cities"
towns.Parent = world

local slowest, worstFrame = 0, 0
local over = 0 -- parts more than allowed, in the worst frame of all
local function run(seconds)
	slowest = 0
	for _ = 1, math.ceil(seconds * 60) do
		clock += 1 / 60
		local begun = os.clock()
		Renderer.Step(1 / 60)
		slowest = math.max(slowest, os.clock() - begun)
		for _, id in { ME, OTHER } do
			local parts, limit = Renderer.Count(id)
			over = math.max(over, parts - limit)
		end
	end
end

local function timed(action)
	local begun = os.clock()
	action()
	return (os.clock() - begun) * 1000
end

-- Parts really in the world. Every one must hang on the body, and weigh and stop nothing.
local function count(id)
	local total = 0
	local folder = towns:FindFirstChild(`City_{id}`)
	for _, thing in if folder then folder:GetDescendants() else {} do
		if thing:IsA("BasePart") then
			total += 1
			assert(thing:FindFirstChildOfClass("Weld"), `{thing:GetFullName()} would fall off`)
			assert(
				not thing.CanCollide
					and not thing.CanQuery
					and not thing.CanTouch
					and thing.Massless
					and not thing.Anchored
			)
		end
	end
	return total
end

local function solve(part)
	local link = part:FindFirstChild("Stand") or part:FindFirstChildOfClass("Weld")
	if link == nil or link.Part0 == nil then
		return part.CFrame
	end
	return solve(link.Part0) * link.C0 * link.C1:Inverse()
end

local function look(eye, at)
	camera.CFrame = Loader.Environment.CFrame.lookAt(eye, at)
end
local FRONT = { Vector3.new(-13, 7, -33), Vector3.new(0, -4, 0) }
local BEHIND = { Vector3.new(12, 9, 34), Vector3.new(0, -3, 1) }

local scenes = {}
local function openLimbs(host)
	for id in GridConfig.Shells do
		local goal = Renderer.DoorGoal(host, id) / 100
		if goal > 0 then
			local doors = LimbDoors.new(host, id, SCALE)
			assert(#doors.Stones > 0, `nothing opens for {id}`)
			LimbDoors.Set(doors, SCALE, goal)
		end
	end
end
local function snap(name, host, options)
	if out == nil then
		return
	end
	options = options or {}
	local list = {}
	local function write(part, at)
		local c = part.Color
		table.insert(list, {
			shape = if part:IsA("WedgePart")
				then "Wedge"
				elseif part:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid"
				else part.Shape.Name,
			size = { part.Size.X, part.Size.Y, part.Size.Z },
			cf = { at:GetComponents() },
			color = { c.R, c.G, c.B },
			material = part.Material.Name,
			transparency = part.Transparency,
			shadow = part.CastShadow,
			heart = part.Name == "Heart" or nil,
		})
	end
	-- The golem's own stones, open where the renderer says so. A fresh shell each time, as the doors go by where they are
	Golem.Dress(host, SCALE, options.Kind or "Fieldstone", 7)
	Golem.SetDoors(Golem.Doors(host.Golem), SCALE, 1)
	openLimbs(host)
	for _, item in Rig.Solve(host) do
		write(item.Part, item.At)
	end
	for _, thing in towns:GetDescendants() do
		if thing:IsA("BasePart") then
			write(thing, solve(thing))
		end
	end
	local eye, middle = camera.CFrame.Position, camera.CFrame.Position + camera.CFrame.LookVector * 10
	scenes[name] = {
		parts = list,
		view = {
			eye = { eye.X, eye.Y, eye.Z },
			look = { middle.X, middle.Y, middle.Z },
			fov = camera.FieldOfView,
			night = night,
			inside = options.Inside ~= false,
			width = 1280,
			height = 900,
		},
	}
end

-- A whole kingdom ------------------------------------------------------------------------------------------------------

Renderer.Start(towns)
local state, problems = Maps.State(Grid, CityConfig, Maps.Full, ME)
for _, problem in problems do
	print("  !", problem)
end
-- More houses and small things wherever there is room, until there are 400 buildings
local MORE =
	{ "House", "Tree", "Flowerbed", "Lantern", "Bench", "Fern", "House", "Banner", "Tree", "Statue", "Flowerbed" }
local fill = 0
for each = 1, 1600 do
	for _, id in { "LeftShoulder", "RightShoulder", "Back", "Crown", "Chest" } do
		local count = Grid.Count(id)
		if each <= count and #state.Buildings < 400 then
			local cell = each * 101 % count + 1
			local kind = if id == "Chest" then "House" else MORE[each % #MORE + 1]
			if Grid.Fits(state, id, kind, cell, 0) then
				fill += 1
				table.insert(state.Buildings, {
					Id = state.NextId,
					Kind = kind,
					Grid = id,
					Plot = cell,
					Turn = 0,
					Level = 1 + each % 2,
					Health = 1,
					Progress = 1,
					Work = 1,
				})
				state.NextId += 1
			end
		end
	end
end
print(`{#state.Buildings} buildings, {fill} of them put in at random`)

local host = makeHost(ME, 0)
Renderer.SetQuality("High")
look(table.unpack(FRONT))
Renderer.SetState(host, state)
run(4)

-- The meshes of the mountains arrive: they are drawn again by themselves, each as one part
if not process.env.PARTS then
	local function grounds()
		local meshes = 0
		for _, part in towns:FindFirstChild(`City_{ME}`):GetDescendants() do
			local name = part:GetAttribute("Mesh")
			if name == "LandMountains/LeftShoulder" or name == "LandMountains/Crown" then
				meshes += 1
			end
		end
		return meshes, count(ME)
	end
	local meshes, before = grounds()
	assert(meshes == 0, "no mesh is there yet")
	Stage.Arrive("LandMountains")
	run(4)
	local arrived, after = grounds()
	assert(arrived == 2, `{arrived} of 2 mountains were drawn again when their meshes came`)
	print(`the mountains' meshes arrived: {before} parts before, {after} after`)
end

local function check(label, id)
	local real = count(id or ME)
	local counted, limit = Renderer.Count(id or ME)
	assert(real == counted, `{label}: {real} parts in the world, {counted} counted`)
	assert(real <= limit, `{label}: {real} parts, only {limit} allowed`)
	worstFrame = math.max(worstFrame, slowest * 1000)
	print(string.format("%-28s %4d of %4d parts, slowest frame %.1f ms", label, real, limit, slowest * 1000))
	return real
end

local CAMERAS = {
	front = { FRONT[1], FRONT[2], 42 },
	back = { BEHIND[1], BEHIND[2], 42 },
	top = { Vector3.new(-7, 24, -15), Vector3.new(0, 1, 0), 40 },
	chest = { Vector3.new(-1.4, -1.2, -18), Vector3.new(0, -4, 0), 30, "Chest" },
	crown = { Vector3.new(-5, 14, -13), Vector3.new(0, 5, 0), 34, "Crown" },
	left = { Vector3.new(-14, 9, -10), Vector3.new(-5.4, 0.8, 0), 34, "LeftShoulder" },
	right = { Vector3.new(13, 9, -11), Vector3.new(5.4, 0.8, 0), 34, "RightShoulder" },
	terraces = { Vector3.new(5, 5, 21), Vector3.new(0, -3.5, 5), 38, "Back" },
	arm = { Vector3.new(-9, -4, -13), Vector3.new(-6.6, -5.6, 0), 28, "LeftArm" },
	leg = { Vector3.new(-3, -9, -14), Vector3.new(-1.6, -10.4, 0), 30, "LeftLeg" },
	skull = { Vector3.new(2.5, 5, 15), Vector3.new(0, 2.6, 0), 28, "Skull" },
}
local ORDER = { "front", "back", "top", "chest", "crown", "left", "right", "terraces", "arm", "leg", "skull" }
for _, name in { "High", "Medium", "Low" } do
	Renderer.SetQuality(name)
	for _, shot in ORDER do
		local eye, at, fov, grid = table.unpack(CAMERAS[shot])
		camera.FieldOfView = fov
		look(eye, at)
		Renderer.SetFocus(grid)
		run(3)
		check(`{name} {shot}`)
		snap(`{name}_{shot}`, host)
	end
end
night = true
Renderer.SetQuality("High")
for _, shot in { "front", "back", "top", "crown", "chest" } do
	local eye, at, fov, grid = table.unpack(CAMERAS[shot])
	camera.FieldOfView = fov
	look(eye, at)
	Renderer.SetFocus(grid)
	run(9)
	snap(`night_{shot}`, host)
end
night = false
camera.FieldOfView = 60

-- Seeing ---------------------------------------------------------------------------------------------------------------

local function first(grid, kind)
	for _, building in state.Buildings do
		if building.Grid == grid and (kind == nil or building.Kind == kind) then
			return building
		end
	end
	return error(`no {kind} in {grid}`)
end
Renderer.SetFocus(nil)
look(table.unpack(FRONT))
run(3)
assert(Renderer.IsSeen(host, "Chest") and not Renderer.IsSeen(host, "Back") and not Renderer.IsSeen(host, "Skull"))
-- Outside the inside view arms, legs and skull are solid rock
for id in GridConfig.Shells do
	assert(Renderer.DoorGoal(host, id) == 0 and not Renderer.IsSeen(host, id), `{id} is shut`)
end
Renderer.SetFocus("Crown")
run(0.5)
assert(not Renderer.IsSeen(host, "LeftArm"), "planning on a deck is no inside view")
Renderer.SetFocus("Chest")
run(1)
for _, id in { "LeftArm", "RightArm", "LeftLeg", "RightLeg" } do
	assert(Renderer.DoorGoal(host, id) == 100 and Renderer.IsSeen(host, id), `{id} opens in the inside view`)
end
assert(Renderer.DoorGoal(host, "Skull") == 0, "nobody looks at its back")
Renderer.SetFocus(nil)
run(0.3)
assert(Renderer.DoorGoal(host, "LeftArm") == 0 and Renderer.IsSeen(host, "LeftArm"), "the arm's stone is still closing")
run(1.5)
assert(not Renderer.IsSeen(host, "LeftArm"), "and then nothing is drawn in it")
local inside = first("Chest")
local model = Renderer.BuildingModel(ME, inside.Id)
assert(model, "a building in the chest is seen from the front")
look(table.unpack(BEHIND))
run(0.3)
assert(not Renderer.IsSeen(host, "Chest") and Renderer.IsSeen(host, "Back") and not Renderer.IsSeen(host, "Skull"))
assert(Renderer.BuildingModel(ME, inside.Id) == nil and model.Parent == nil, "out of the world")
look(table.unpack(FRONT))
run(0.3)
assert(Renderer.BuildingModel(ME, inside.Id) == model, "the same model comes back")
host:SetAttribute("ChestDoor", 0)
run(0.5)
assert(Renderer.IsSeen(host, "Chest"), "the doors are still closing")
assert(Renderer.DoorGoal(host, "LeftArm") == 0, "the limbs close as well")
run(1)
assert(not Renderer.IsSeen(host, "Chest") and not Renderer.IsSeen(host, "LeftArm"))
-- Nothing is built for what nobody sees
run(3)
local shut = count(ME)
inside.Health = 0.2
Renderer.Patch(host, { Buildings = { table.clone(inside) } })
run(2)
assert(count(ME) == shut, "what nobody sees is not built")
host:SetAttribute("ChestDoor", 100)
run(3)
assert(Renderer.BuildingModel(ME, inside.Id) ~= model, "caught up with the damage")
inside.Health = 1
Renderer.Patch(host, { Buildings = { table.clone(inside) } })
run(2)
check("after hiding")

-- Painting -------------------------------------------------------------------------------------------------------------

local function parts(grid)
	local list = {}
	for _, thing in towns:FindFirstChild(`City_{ME}`):FindFirstChild(grid):GetDescendants() do
		if thing:IsA("BasePart") then
			local at = solve(thing).Position
			local key =
				string.format("%s %.3f %.3f %.3f %s", tostring(thing.Size), at.X, at.Y, at.Z, tostring(thing.Color))
			list[key] = (list[key] or 0) + 1
		end
	end
	return list
end
local function changes(old, new)
	local total = 0
	for key, number in new do
		total += math.max(0, number - (old[key] or 0))
	end
	for key, number in old do
		total += math.max(0, number - (new[key] or 0))
	end
	return total
end
-- The nearest cell with this letter that no building is on or beside
local function cellNear(grid, column, row, letter)
	local owner = Grid.Owner(grid, state.Buildings)
	local best, least = nil, math.huge
	for cell = 1, Grid.Count(grid) do
		local c, r = Grid.At(grid, cell)
		local far = math.abs(c - column) + math.abs(r - row)
		local alone = not owner[cell] and not owner[cell + 1] and not owner[cell - 1]
		if
			far < least
			and alone
			and not Grid.IsWay(grid, cell)
			and string.sub(state.Land[grid].Cells, cell, cell) == letter
		then
			best, least = cell, far
		end
	end
	return best
end
local function stroke(grid, cell, letter)
	Renderer.SetFocus(grid)
	run(2)
	local before = parts(grid)
	local land = { Cells = Grid.Set(state.Land[grid].Cells, cell, letter), Found = state.Land[grid].Found }
	state.Land[grid] = land
	clock += 0.2
	Renderer.Patch(host, { Land = { [grid] = land } })
	run(0.5)
	local ms = slowest * 1000
	local changed = changes(before, parts(grid))
	print(string.format("%s, one cell '%s': %d parts changed, slowest frame %.2f ms", grid, letter, changed, ms))
	return changed, ms
end
local worst = 0
for _, one in
	{
		{ "Chest", 27, 22, "1", "0" },
		{ "Chest", 16, 24, "1", "0" },
		{ "Chest", 12, 25, "0", "1" },
		{ "Chest", 25, 22, "1", "2" },
		{ "Chest", 26, 22, "1", "2" },
		-- In the valley: water is not painted on a hill
		{ "LeftShoulder", 16, 22, ".", "w" },
		{ "LeftShoulder", 16, 23, ".", "w" },
		-- A land from before that rule: water on a hill is still drawn, running down it
		{ "LeftShoulder", 8, 9, ".", "w" },
		{ "LeftShoulder", 26, 28, ".", "r" },
		{ "Crown", 6, 16, ".", "r" },
		{ "RightShoulder", 9, 32, ".", "#" },
		{ "RightShoulder", 10, 32, ".", "#" },
	}
do
	local grid, column, row, from, to = table.unpack(one)
	local changed, ms = stroke(grid, cellNear(grid, column, row, from), to)
	assert(changed > 0 and changed < 60, `{grid}: {changed} parts for one cell`)
	worst = math.max(worst, ms)
end
print(string.format("the slowest frame while painting took %.2f ms", worst))
check("after painting")

-- Marks: chalk around what is to be dug, and the cell they work on
Renderer.SetFocus("Chest")
look(Vector3.new(-1.4, -1.2, -18), Vector3.new(0, -4, 0))
run(3)
Maps.Mark(Grid, state)
local free = count(ME)
Renderer.Patch(host, { Marks = state.Marks, Digging = state.Digging, DigRate = state.DigRate })
run(1)
check("with marks")
local folder = towns:FindFirstChild(`City_{ME}`)
assert(folder:FindFirstChild("Marks") and folder:FindFirstChild("Digging"), "chalk and the cell being dug are shown")
print(`marks: {#folder.Marks:GetChildren()} parts, digging {#folder.Digging:GetChildren()}; {free} parts before`)
snap("marks", host)
-- Ragged marks stay within their share
local ragged = {}
for cell = 1, Grid.Count("Chest") do
	if #ragged < 600 and Grid.At("Chest", cell) % 2 == 0 and string.sub(state.Land.Chest.Cells, cell, cell) == "0" then
		table.insert(ragged, cell)
	end
end
Renderer.Patch(host, { Marks = { Chest = ragged } })
run(1)
check("ragged marks")
assert(#folder.Marks:GetChildren() <= 50, "few parts for marks")
-- Dug at last: the chalk goes with the cell
Renderer.Patch(host, { Marks = {}, Cleared = { "Digging" } })
run(1)
assert(folder:FindFirstChild("Marks") == nil and folder:FindFirstChild("Digging") == nil, "nothing is left of them")
Renderer.Guess(host, "Chest", { cellNear("Chest", 5, 27, "0") }, "Dig")
run(0.3)
assert(folder:FindFirstChild("Marks"), "a mark shows at once")
run(2.5)
assert(folder:FindFirstChild("Marks") == nil, "and goes when the server is silent")
look(table.unpack(FRONT))

-- A guess shows at once and goes back when the server is silent
Renderer.SetFocus("LeftShoulder")
run(2)
local before = parts("LeftShoulder")
Renderer.Guess(host, "LeftShoulder", { cellNear("LeftShoulder", 12, 27, ".") }, "Water")
run(0.2)
assert(changes(before, parts("LeftShoulder")) > 0, "shown at once")
run(2.5)
assert(changes(before, parts("LeftShoulder")) == 0, "taken back")

-- Buildings --------------------------------------------------------------------------------------------------------------

local home = first("LeftShoulder", "House")
local neighbour = first("LeftShoulder", "GrainFarm")
local other = Renderer.BuildingModel(ME, neighbour.Id)
Renderer.SetState(host, state)
run(1)
assert(Renderer.BuildingModel(ME, neighbour.Id) == other, "the same state changes nothing")
home.Level = home.Level % 4 + 1
Renderer.Patch(host, { Buildings = { table.clone(home) }, Coins = 3 })
run(1)
assert(Renderer.BuildingModel(ME, neighbour.Id) == other, "the neighbours stay")
local gone = Renderer.BuildingModel(ME, home.Id)
Renderer.Patch(host, { Removed = { home.Id } })
run(1)
assert(Renderer.BuildingModel(ME, home.Id) == nil and gone.Parent == nil)
home.Progress = 0.3
Renderer.Patch(host, { Buildings = { table.clone(home) } })
run(1)
local site = count(ME)
home.Progress = 1
Renderer.Patch(host, { Buildings = { table.clone(home) } })
run(1)
print(`a house under construction: {site} parts in all, finished {count(ME)}`)
state.Flood = 0.8
Renderer.Patch(host, { Flood = 0.8 })
run(1)
check("in a flood")
Renderer.Patch(host, { Flood = 0 })
run(1)

-- Picking ------------------------------------------------------------------------------------------------------------------

local function pick(id, cell, up)
	local at = Renderer.CellCFrame(host, id, cell) * CFrame.new(0, up or 0, 0)
	local eye = camera.CFrame.Position
	return Renderer.Pick({ Origin = eye, Direction = at.Position - eye }, host)
end
local grid, cell = pick("LeftShoulder", cellNear("LeftShoulder", 12, 20, "."))
print("picked", grid, if cell then Grid.At(grid, cell) else nil)
look(Vector3.new(-6, 22, -6), Vector3.new(-5.4, 0.8, 0))
run(1)
-- On a mountain a cell may lie behind the slope before it: then the line from the eye meets that first, and exactly the
-- cell it meets there has to be picked. Worked out here by walking along the line.
local function meets(id, cell)
	local config = GridConfig.Grids[id]
	local up = Renderer.CellCFrame(host, id, 1).UpVector
	-- Three cells give the deck's own axes, one cell long, in studs
	local function flat(each)
		return Renderer.CellCFrame(host, id, each).Position - up * (Grid.Rise(id, Grid.At(id, each)) * SCALE)
	end
	local a = Grid.Cell(id, config.Columns // 2, config.Rows // 2)
	local origin = flat(a)
	local x, z = flat(a + 1) - origin, flat(a + config.Columns) - origin
	local column0, row0 = Grid.At(id, a)
	local eye = camera.CFrame.Position
	local target = Renderer.CellCFrame(host, id, cell).Position
	local count = 1500
	for index = 0, count do
		local place = eye:Lerp(target, index / count) - origin
		local column, row = column0 + place:Dot(x) / x:Dot(x), row0 + place:Dot(z) / z:Dot(z)
		local c, r = math.floor(column + 0.5), math.floor(row + 0.5)
		if c >= 1 and c <= config.Columns and r >= 1 and r <= config.Rows then
			local here = Grid.Cell(id, c, r)
			if
				here ~= cell
				and string.sub(Grid.Start(id), here, here) ~= "x"
				and place:Dot(up) / SCALE < Grid.Rise(id, column, row) - 1e-4
			then
				return here
			end
		end
	end
	return cell
end
local wrong, hidden = 0, 0
for _, id in { "LeftShoulder", "Crown" } do
	for each = 1, Grid.Count(id) do
		if string.sub(Grid.Start(id), each, each) ~= "x" and Grid.BuildingAt(id, state.Buildings, each) == nil then
			local found, there, building = pick(id, each)
			local expected = meets(id, each)
			hidden += if expected ~= each then 1 else 0
			if building == nil and (found ~= id or there ~= expected) then
				wrong += 1
			end
		end
	end
end
print(`picking every free cell of two mountains: {wrong} wrong, {hidden} of them lie behind the slope`)
assert(wrong < 10, `{wrong} cells were picked wrongly`) -- some lie behind the head's rim
local _, _, building = pick("LeftShoulder", neighbour.Plot, 0.3)
assert(building == neighbour.Id, "a building is picked")
look(Vector3.new(0, -4, -20), Vector3.new(0, -4, 0))
run(1)
for each = 1, Grid.Count("Chest"), 7 do
	local rock = string.sub(state.Land.Chest.Cells, each, each) == "0"
	local spot = host.UpperTorso.CFrame * CFrame.new(CaveLand.Spot("Chest", each) * SCALE)
	if rock then
		local eye = camera.CFrame.Position
		local found, there = Renderer.Pick({ Origin = eye, Direction = spot.Position - eye }, host)
		assert(
			found == "Chest" and math.abs(there - each) <= GridConfig.Grids.Chest.Columns + 2,
			`rock {each} was picked as {found} {there}`
		)
	end
end

-- Ghosts -------------------------------------------------------------------------------------------------------------------

Renderer.Ghost(host, "House", "LeftShoulder", Grid.Cell("LeftShoulder", 5, 7), 1, true)
local ghost = towns:FindFirstChild("Ghost")
assert(ghost and ghost.PrimaryPart)
local ms = timed(function()
	Renderer.Ghost(host, "House", "LeftShoulder", Grid.Cell("LeftShoulder", 6, 7), 2, false)
end)
assert(towns:FindFirstChild("Ghost") == ghost and ms < 2, "a ghost only moves")
Renderer.Ghost(host, "House", "Crown", Grid.Cell("Crown", 9, 9), 0, true)
Renderer.ClearGhost()
assert(towns:FindFirstChild("Ghost") == nil)

-- The body grows, and is replaced ------------------------------------------------------------------------------------------

Renderer.SetFocus(nil)
look(table.unpack(FRONT))
run(3)
local grown = first("LeftShoulder")
local standing = Renderer.BuildingModel(ME, grown.Id).PrimaryPart
local at, size = solve(standing).Position, standing.Size.X
for _, part in host:GetChildren() do
	if part:IsA("BasePart") then
		part.Size *= 1.5
		part.CFrame = part.CFrame.Rotation + part.CFrame.Position * 1.5
	end
end
host:SetAttribute("BodyScale", SCALE * 1.5)
run(1 / 60)
print(string.format("growing the body: %.1f ms", slowest * 1000))
run(0.5) -- the parts of the houses follow over a few frames
assert((solve(standing).Position - at * 1.5).Magnitude < 0.02, "a building stands where it belongs on the bigger body")
assert(math.abs(standing.Size.X - size * 1.5) < 0.01)
run(1)
check("on a bigger body")
host:Destroy()
run(0.2)
host = makeHost(ME, 0)
Renderer.SetState(host, state)
run(4)
check("after respawning")

-- A sculpted golem ---------------------------------------------------------------------------------------------------------

-- Its shell comes later than the first picture of the land and brings its own rock under the decks: then the land draws
-- itself again without earth, boulders and drips. Grass, roads and the meadow over the rim (lips) stay as they are.
do
	local DeckLand = Loader.Require("src/client/City/DeckLand.luau")
	local Kit = Loader.Require("src/client/Town/Kit.luau")
	local SKIRT = { earth = true, rim = true, moss = true, hair = true, roots = true }
	-- Parts of a deck by the first letters of their keys
	local function kinds(id, level, sculpted, meshed)
		local b = Kit.Sketch()
		DeckLand.Draw(b, {
			Id = id,
			Cells = state.Land[id].Cells,
			Found = "",
			TownId = ME,
			Taken = {},
			Paved = true,
			Stands = {},
			Sculpted = sculpted,
			Meshed = meshed,
		}, level)
		local found = {}
		for _, spec in b.Specs do
			local kind = string.match(spec.Key, "^%a+")
			found[kind] = (found[kind] or 0) + 1
		end
		return found
	end
	local skirts = {}
	for _, id in { "LeftShoulder", "RightShoulder", "Crown", "Back" } do
		skirts[id] = {}
		for level = 1, 4 do
			local plain, bare = kinds(id, level, false), kinds(id, level, true)
			local gone = 0
			for kind, number in plain do
				if SKIRT[kind] then
					assert(bare[kind] == nil, `{id}, level {level}: a sculpted golem still has {kind}`)
					gone += number
				else
					assert(bare[kind] == number, `{id}, level {level}: {bare[kind] or 0} of {number} {kind} are left`)
				end
			end
			assert(
				gone > 0 and plain.root and (plain.g or plain.slabs) and (level < 2 or plain.lip),
				`{id}, level {level}: too little`
			)
			-- With its mesh a mountain is that one part, whatever golem is under it
			if GridConfig.Mountains[id] then
				local meshed, under = kinds(id, level, false, true), kinds(id, level, true, true)
				assert(under.earth == nil, `{id}, level {level}: earth in a sculpted golem`)
				for kind in { slabs = 1, base = 1, lip = 1, rim = 1, moss = 1, hair = 1, roots = 1 } do
					assert(meshed[kind] == nil and under[kind] == nil, `{id}, level {level}: {kind} beside the mesh`)
				end
				assert(meshed.land == 1 and under.land == 1 and meshed.root == 1, `{id}, level {level}: one mesh`)
			end
			skirts[id][level] = gone
			if GridConfig.Mountains[id] and not process.env.PARTS then
				skirts[id][level] = kinds(id, level, false, true).earth
			end
		end
	end
	-- The renderer notices the shell by itself
	for _, id in { "LeftShoulder", "Crown" } do
		host.Golem:SetAttribute("Sculpted", nil)
		Renderer.SetFocus(id)
		run(4)
		local before = parts(id)
		host.Golem:SetAttribute("Sculpted", true)
		run(1)
		local after = parts(id)
		local gone, new = 0, 0
		for key, number in before do
			gone += math.max(0, number - (after[key] or 0))
		end
		for key, number in after do
			new += math.max(0, number - (before[key] or 0))
		end
		assert(new == 0, `{id}: {new} parts look different under a sculpted shell`)
		assert(table.find(skirts[id], gone), `{id}: {gone} parts went under a sculpted shell`)
		print(`{id} under a sculpted shell: {gone} parts of earth, boulders and drips went, nothing else changed`)
	end
	check("under a sculpted shell")
	host.Golem:SetAttribute("Sculpted", nil)
	Renderer.SetFocus(nil)
	run(3)
end

-- Other golems ---------------------------------------------------------------------------------------------------------------

local neighbourState = Maps.State(Grid, CityConfig, Maps.Full, OTHER)
local second = makeHost(OTHER, 40)
Renderer.SetState(second, neighbourState)
look(Vector3.new(30, 6, -34), Vector3.new(40, -4, 0))
for _, name in { "High", "Medium", "Low" } do
	Renderer.SetQuality(name)
	run(4)
	check(`{name}, another golem`, OTHER)
	check(`{name}, own at the same time`)
	snap(`{name}_other`, second)
end
look(Vector3.new(30, 6, -400), Vector3.new(40, -4, 0))
run(3)
check("another golem far away", OTHER)
Renderer.Remove(OTHER)
assert(towns:FindFirstChild(`City_{OTHER}`) == nil)

-- Water shows -------------------------------------------------------------------------------------------------------------
-- Every cell of level water must show water to the camera a player builds with (CityUiConfig.Views): nothing of the golem
-- under the deck may lie over it (its moss mats once hid every river), and banks and cut corners must leave a stream one
-- cell wide open. Looked at along the camera's own line, at five places in every cell.
do
	local DeckLand = Loader.Require("src/client/City/DeckLand.luau")
	local CityUiConfig = Loader.Require("src/shared/Config/CityUiConfig.luau")
	local Kit = Loader.Require("src/client/Town/Kit.luau")
	local COLORS = LandStyle.Colors
	local wet = { [tostring(COLORS.Shallow)] = true, [tostring(COLORS.Foam)] = true }
	wet[tostring(COLORS.Shallow:Lerp(COLORS.Foam, 0.5))] = true

	-- A shape as the ray sees it: a box, or the ball inside it. Drums and wedges count as their boxes: more hides than less
	local function solid(frame, size, round, water, name)
		return {
			Inverse = frame:Inverse(),
			Half = size / 2,
			Round = round,
			Water = water,
			Name = name,
			X = frame.X,
			Y = frame.Y,
			Z = frame.Z,
			Reach = size.Magnitude / 2,
		}
	end
	-- How far along the ray it is met, or nil
	local function meet(one, from, way)
		local o, d, half = one.Inverse * from, one.Inverse.Rotation * way, one.Half
		if one.Round then
			o, d = o / half, d / half
			local a, b, c = d:Dot(d), o:Dot(d), o:Dot(o) - 1
			local root = b * b - a * c
			return if root < 0 then nil else (-b - math.sqrt(root)) / a
		end
		local near, far = -math.huge, math.huge
		for _, axis in { "X", "Y", "Z" } do
			local at, by, reach = o[axis], d[axis], half[axis]
			if math.abs(by) < 1e-9 then
				if math.abs(at) > reach then
					return nil
				end
			else
				local a, z = (-reach - at) / by, (reach - at) / by
				near, far = math.max(near, math.min(a, z)), math.min(far, math.max(a, z))
			end
		end
		return if near <= far and far > 0 then near else nil
	end

	local stones = {} -- by kind of golem and deck: what the body has there, in body units from the deck's middle
	local function stonesOf(kind, id)
		local key = kind .. id
		if stones[key] == nil then
			local model = Rig.Body(SCALE, Rig.Poses.Rest, CFrame.new())
			Golem.Dress(model, SCALE, kind, 7)
			local grid = GridConfig.Grids[id]
			local middle = model:FindFirstChild(grid.BodyPart).CFrame * CFrame.new(grid.Center * SCALE)
			local list = {}
			for _, item in Rig.Solve(model) do
				local at = middle:ToObjectSpace(item.At)
				local part = item.Part
				local round = part:FindFirstChildOfClass("SpecialMesh") ~= nil
					or (part:IsA("Part") and part.Shape.Name == "Ball")
				table.insert(
					list,
					solid(at.Rotation + at.Position / SCALE, part.Size / SCALE, round, false, `the golem's {part.Name}`)
				)
			end
			stones[key] = list
		end
		return stones[key]
	end

	-- The share of the looks at level water that show water, the cells that show none, and what hides the most
	local function showing(state, kind, id, level, meshed)
		local grid = GridConfig.Grids[id]
		local taken = {}
		for cell, building in Grid.Owner(id, state.Buildings) do
			taken[cell] = building.Kind
		end
		local b = Kit.Sketch()
		DeckLand.Draw(b, {
			Id = id,
			Cells = state.Land[id].Cells,
			Found = state.Land[id].Found,
			Golem = kind,
			TownId = ME,
			Taken = taken,
			Paved = false,
			Stands = {},
			Meshed = meshed,
		}, level)
		local solids = table.clone(stonesOf(kind, id))
		for _, spec in b.Specs do
			-- Not what stands tall on the land (DeckLand's keys "v": what grows, "m" and "t": walls and their towers): a
			-- tree or a tower may stand before a stream
			local grown = string.find(spec.Key or "", "^[vt]%d") ~= nil
				or string.find(spec.Key or "", "^m[XZq]?%d") ~= nil
			if spec.Level <= level and (spec.Until == nil or spec.Until >= level) and not grown then
				-- Ripples and water lilies (keys "r") lie on it
				local water = spec.Tag == "Water"
					or wet[tostring(spec.Color)] == true
					or string.find(spec.Key or "", "^r%d") ~= nil
				local round = spec.Shape == "Ball" or spec.Shape == "Ellipsoid"
				local size, name = spec.Size, spec.Key or "land"
				local mesh = tostring(spec.Shape)
				if mesh == id then
					continue -- the slope itself: looked at below, by Grid.Rise
				elseif string.find(mesh, "^Stream") then
					-- A mesh of water between two banks
					local look = LandStyle.Mountain
					local wide = look.StreamWide * GridConfig.Cell
					local top = look.WaterTop - (look.StreamOver - size.Y / 2)
					local deep = top + size.Y / 2
					local flat = Vector3.new(wide, deep, size.Z)
					table.insert(solids, solid(spec.At * CFrame.new(0, top - deep / 2, 0), flat, false, true, name))
					local bank = Vector3.new(0.1 * GridConfig.Cell, size.Y, size.Z) -- its crest
					for side = -1, 1, 2 do
						local at = spec.At * CFrame.new(side * (wide / 2 + look.BankOut * GridConfig.Cell), 0, 0)
						table.insert(solids, solid(at, bank, false, false, `{name} bank`))
					end
					continue
				end
				table.insert(solids, solid(spec.At, spec.Size, round, water, spec.Key or "land"))
			end
		end
		local view = CityUiConfig.Views[id]
		local yaw, pitch = math.rad(view.Yaw), math.rad(view.Pitch)
		local way = -Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
		local looks, seen, blind, hiders = 0, 0, {}, {}
		local hidden, strange = 0, 0
		for cell = 1, Grid.Count(id) do
			if string.sub(state.Land[id].Cells, cell, cell) ~= "w" or Grid.OnHill(id, cell) then
				continue
			end
			local column, row = Grid.At(id, cell)
			local any = false
			-- The last four are only for a cell that shows none at the others: round a bend the stream goes past its middle
			local five = { { 0, 0 }, { -0.3, 0 }, { 0.3, 0 }, { 0, -0.3 }, { 0, 0.3 } }
			local corners = { { -0.28, -0.28 }, { 0.28, -0.28 }, { -0.28, 0.28 }, { 0.28, 0.28 } }
			for index = 1, 9 do
				local by = five[index] or corners[index - 5]
				if index > 5 and any then
					break
				end
				local place = Vector3.new(
					(column + by[1] - (grid.Columns + 1) / 2) * GridConfig.Cell,
					-- The water's surface: on a mountain it lies on the slope
					if GridConfig.Mountains[id]
						then Grid.Rise(id, column + by[1], row + by[2]) + LandStyle.Mountain.WaterTop
						else LandStyle.WaterTop + Grid.Rise(id, column, row),
					(row + by[2] - (grid.Rows + 1) / 2) * GridConfig.Cell
				)
				-- Not from behind the mountain (Grid.Rise): that hides it from this camera, whatever is drawn. Everything
				-- else must show: nothing that DeckLand adds to the slope may hide water.
				local behind = false
				for back = 1, 160 do
					local at = place - way * (back * GridConfig.Cell * 0.1)
					local c = at.X / GridConfig.Cell + (grid.Columns + 1) / 2
					local r = at.Z / GridConfig.Cell + (grid.Rows + 1) / 2
					if
						math.max(math.abs(c - column), math.abs(r - row)) > 0.5
						and at.Y < Grid.Rise(id, c, r) - 1e-4
					then
						behind = true
						break
					end
				end
				if behind then
					hidden += if index > 5 then 0 else 1
					any = true
					continue
				end
				local from = place - way * 2
				local nearest, first = math.huge, nil
				for _, one in solids do
					-- Only what lies near the line
					local x, y, z = one.X - from.X, one.Y - from.Y, one.Z - from.Z
					local along = x * way.X + y * way.Y + z * way.Z
					if x * x + y * y + z * z - along * along > one.Reach * one.Reach then
						continue
					end
					local far = meet(one, from, way)
					if far and far < nearest then
						nearest, first = far, one
					end
				end
				if index > 5 then
					any = first ~= nil and first.Water
					continue
				end
				looks += 1
				if first and first.Water then
					seen += 1
					any = true
				else
					local name = if first then string.match(first.Name, "^%a[%a' ]*") or first.Name else "nothing"
					hiders[name] = (hiders[name] or 0) + 1
					-- Its own water's banks (keys "w", "b" and "c") are the shape of a stream; the rest has no business there
					strange += if name == "w" or name == "b" or name == "c" then 0 else 1
				end
			end
			if not any then
				table.insert(blind, `{column},{row}`)
			end
		end
		local worst, most = "", 0
		for name, times in hiders do
			if times > most then
				worst, most = name, times
			end
		end
		return if looks > 0 then seen / looks else 1,
			blind,
			`{worst} hides {most} of {looks}`,
			hidden,
			looks + hidden,
			strange / math.max(looks, 1)
	end

	local narrow = Maps.State(Grid, CityConfig, Maps.Moat(1))
	local broad = Maps.State(Grid, CityConfig, Maps.Full)
	local cases = {} -- a stream bends round corners, so some places in its cells are its own bank
	for level = 1, 4 do
		table.insert(
			cases,
			{ State = narrow, Kind = "Fieldstone", Level = level, Least = 0.55, Name = "one cell wide" }
		)
	end
	for kind in Rig.Config.Kinds do
		table.insert(cases, { State = narrow, Kind = kind, Level = 3, Least = 0.55, Name = "one cell wide" })
		-- Broad water has a broad bank, and its corners are cut further
		table.insert(cases, { State = broad, Kind = kind, Level = 4, Least = 0.6, Name = "a grown kingdom" })
	end
	for _, case in table.clone(cases) do
		local other = table.clone(case)
		other.Meshed, other.Name = true, `{case.Name}, sculpted`
		table.insert(cases, other)
	end
	local lowest, behindMost = 1, 0
	for _, case in cases do
		for _, id in { "Crown", "LeftShoulder", "RightShoulder" } do
			local share, blind, why, hidden, all, strange = showing(case.State, case.Kind, id, case.Level, case.Meshed)
			behindMost = math.max(behindMost, hidden / math.max(all, 1))
			local label = `{case.Name}, {case.Kind}, level {case.Level}, {id}`
			assert(
				share >= case.Least,
				string.format("%s: water shows in %.0f%% of its places (%s)", label, share * 100, why)
			)
			assert(strange <= 0.12, string.format("%s: other land covers %.0f%% of the water", label, strange * 100))
			-- From afar the pieces are long, and a bank on the far side of the mountain may cover a cell or two behind it.
			-- In broad water a cut corner may cover a whole cell. A sculpted slope has no steps for a stream to lie in, so where
			-- a road crosses it, seen from further off, the banks of the two cells beside the bridge may meet over it
			assert(
				case.State ~= narrow
					or #blind
						<= (if case.Level < 2 then 4 elseif not case.Meshed then 0 elseif case.Level == 2 then 2 else 1),
				`{label}: no water shows in {#blind} cells: {table.concat(blind, " ", 1, math.min(#blind, 8))} ({why})`
			)
			lowest = math.min(lowest, share)
			if process.env.WATER then
				print(string.format("  %s: %.0f%% (%s)", label, share * 100, why))
			end
		end
	end
	print(string.format("water shows from the building camera: %.0f%% of every stream's places at least", lowest * 100))
	print(string.format("  not counted: places behind the slope, %.0f%% of a deck's water at most", behindMost * 100))
end

if out then
	fs.writeDir(out)
	fs.writeFile(out .. "/scenes.json", serde.encode("json", scenes))
end
print(string.format("the slowest frame of all with a full kingdom took %.1f ms", worstFrame))
print(`the worst single frame had {over} parts too many`)
assert(over == 0, "the limit holds in every single frame")
print("city_smoke: all good")
