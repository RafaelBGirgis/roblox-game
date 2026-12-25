-- Pictures of a cavern (CAVERNS.md) without Roblox Studio: the Chest as a wide floor in the rock with a small city in it,
-- drawn by the real CityRenderer (CavernLand, the buildings) and CityPeople on a stage host at 6 studs a cell, with the box
-- hero of hero.luau standing in a street. Writes scenes and shots for cavern.html, drawn by cavern.mjs.
--   lune run tests/preview/cavern.luau /tmp/cavern
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Loader = require("../roblox_loader")

Loader.Caverns(true) -- CAVERNS.md, "Running with the switch on"

-- The meshes as the game has them: templates out of the packed shapes of server/Sculpture. BARE=1 shows what stands in for
-- them until they are there. A part says by its attribute which shape it is.
local modelled = {}
do
	local Sculpture = Loader.Require("src/server/Sculpture/init.luau")
	local set = "Cavern"
	local templates = {}
	for _, file in fs.readDir(`src/server/Sculpture/{set}`) do
		local name = string.match(file, "^(.+)_1%.luau$")
		if name then
			local texts = {}
			while fs.isFile(`src/server/Sculpture/{set}/{name}_{#texts + 1}.luau`) do
				table.insert(texts, Loader.Require(`src/server/Sculpture/{set}/{name}_{#texts + 1}.luau`))
			end
			local shape = Sculpture.Unpack(Sculpture.Decode(table.concat(texts)))
			local out = { points = {}, normals = {}, colors = {}, faces = shape.Triangles }
			local low, high = shape.Points[1], shape.Points[1]
			for _, point in shape.Points do
				low, high = low:Min(point), high:Max(point)
			end
			for index, point in shape.Points do
				local at, normal, color = point / (high - low), shape.Normals[index], shape.Colors[index]
				out.points[index] = { at.X, at.Y, at.Z }
				-- For the box that is stretched to the part's size again
				local bent = normal * (high - low)
				out.normals[index] = { bent.X, bent.Y, bent.Z }
				out.colors[index] = { color.R, color.G, color.B }
			end
			modelled[name] = out
			local template = roblox.Instance.new("MeshPart")
			template.Name = name
			template:SetAttribute("Mesh", name)
			templates[name] = template
		end
	end
	local bare = process.env.BARE == "1"
	Loader.Replace("src/shared/Meshes.luau", {
		Get = function(_, name)
			return if bare then nil else templates[name]
		end,
		When = function() end,
	})
end
local Rig = require("./golem_rig")
local City = require("./cavern_city")

local CFrame, Vector3, Instance, Color3 = roblox.CFrame, roblox.Vector3, roblox.Instance, roblox.Color3
local out = process.args[1] or "/tmp/cavern"
local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local SCALE = 6 / GridConfig.Cell -- HERO.md: a cell is 6 studs
local ROBLOX_LIGHT = 60 -- studs: a PointLight's Range cannot be more in Roblox

-- What Lune lacks (as hero.luau) ---------------------------------------------------------------------------------------

local clock = 100
math.randomseed(3)
local camera = { CFrame = CFrame.new(0, 0, -300), FieldOfView = 70, ViewportSize = roblox.Vector2.new(1600, 1000) }
local world = Instance.new("Folder")
Loader.Environment.workspace = {
	CurrentCamera = camera,
	GetAttribute = function()
		return nil
	end,
}
Loader.Environment.os = setmetatable({
	clock = function()
		return clock
	end,
}, { __index = os })
Loader.Environment.Ray = {
	new = function(origin, direction)
		return { Origin = origin, Direction = direction }
	end,
}
local dice = {
	NextNumber = function(_, a, b)
		return if a then a + math.random() * (b - a) else math.random()
	end,
	NextInteger = function(_, a, b)
		return math.random(a, b)
	end,
}
Loader.Environment.Random = {
	new = function()
		return dice
	end,
}
local me = { UserId = 7 }
local shared = Loader.Environment.game:GetService("ReplicatedStorage")
Loader.Environment.game = {
	GetService = function(_, name)
		if name == "ReplicatedStorage" then
			return shared
		elseif name == "Players" then
			return { LocalPlayer = me }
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
local CavernLand = Loader.Require("src/client/City/CavernLand.luau")
CavernLand.SetView("Foot")
local LEVEL = tonumber(process.env.LEVEL or "")
if LEVEL then
	-- LEVEL=1 to 3: the cavern's land as phones get it, whatever there is room for here
	local plain = table.clone(CavernLand)
	plain.Draw = function(b, view, _, memo)
		b.Detail = LEVEL
		CavernLand.Draw(b, view, LEVEL, memo)
	end
	plain.Glows = function(b, view)
		return CavernLand.Glows(b, view, LEVEL)
	end
	Loader.Replace("src/client/City/CavernLand.luau", plain)
end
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
local Grid = Loader.Require("src/shared/Grid.luau")
local CityConfig = Loader.Require("src/shared/Config/CityConfig.luau")
local KingdomSim = Loader.Require("src/shared/Sim/KingdomSim.luau")
local CityPeople = Loader.Require("src/client/City/CityPeople.luau")

-- The kingdom ----------------------------------------------------------------------------------------------------------

local state = KingdomSim.new(4711, "Cavern")
me.UserId = state.TownId
local chest = GridConfig.Grids.Chest
local columns, rows = chest.Columns, chest.Rows

local function put(kind, column, row, turn, level)
	local plot = Grid.Cell("Chest", column, row)
	turn = Grid.BestTurn(state, "Chest", kind, plot, turn or 0)
	local fits, why = Grid.Fits(state, "Chest", kind, plot, turn)
	if not fits then
		print(`  no {kind} at {column}, {row}: {why}`)
		return false
	end
	table.insert(state.Buildings, {
		Id = state.NextId,
		Kind = kind,
		Grid = "Chest",
		Plot = plot,
		Turn = turn,
		Level = level or 1,
		Health = 1,
		Progress = 1,
		Work = 1,
	})
	state.NextId += 1
	return true
end

do
	-- The ways out are roads, whatever is dug (Grid.Valid)
	local cells = City.Cells(columns, rows, GridConfig.Heart)
	for cell = 1, columns * rows do
		if Grid.IsWay("Chest", cell) then
			cells = Grid.Set(cells, cell, "r")
		end
	end
	assert(Grid.Valid("Chest", cells), "the city's cells are not a cavern's")
	state.Land.Chest.Cells = cells
end
City.Build(put, CityConfig)
state.Tier = 3
state.Marks = state.Marks or {}
state.Marks.Chest = {}
for _, at in City.Marks do
	table.insert(state.Marks.Chest, Grid.Cell("Chest", at[1], at[2]))
end
state.Digging = { Grid = "Chest", Cell = Grid.Cell("Chest", City.Digging[1], City.Digging[2]), Share = 0.6 }
print(`{#state.Buildings} buildings`)

local owner = Grid.Owner("Chest", state.Buildings)
for row = 1, rows do
	local line = string.format("  %2d ", row)
	for column = 1, columns do
		local cell = Grid.Cell("Chest", column, row)
		local b = owner[cell]
		local ground = string.sub(state.Land.Chest.Cells, cell, cell)
		line ..= if b then string.sub(b.Kind, 1, 1) elseif ground == "0" then ":" elseif ground == "r" then "=" else " "
	end
	print(line)
end

-- The stage -------------------------------------------------------------------------------------------------------------

local host = Rig.Body(SCALE, Rig.Poses.Rest, CFrame.identity)
host:SetAttribute("TownId", state.TownId)
host:SetAttribute("BodyScale", SCALE)
host:SetAttribute("ChestDoor", 100)
host.UpperTorso.AssemblyLinearVelocity = Vector3.zero
host:SetAttribute("Stage", true) -- caverns are drawn on the hero's stage alone
do
	local floor = Loader.Environment.Instance.new("Part")
	floor.Name = Loader.Require("src/shared/Inside.luau").Carrier("Chest")
	floor.Size, floor.CFrame, floor.Transparency = Vector3.one, CFrame.identity, 1
	floor.Parent = host
end
host.Parent = world

local towns = Instance.new("Folder")
towns.Name = "Cities"
towns.Parent = world
local crowd = Instance.new("Folder")
crowd.Name = "People"
crowd.Parent = world
Renderer.Start(towns)
Renderer.SetQuality("High")
CityPeople.Start(nil, crowd)
CityPeople.SetQuality("High")

local function solve(part)
	local link = part:FindFirstChild("Stand") or part:FindFirstChildOfClass("Weld")
	if link == nil or link.Part0 == nil then
		return part.CFrame
	end
	return solve(link.Part0) * link.C0 * link.C1:Inverse()
end

local function write(list, part, at)
	local special = part:FindFirstChildOfClass("SpecialMesh")
	if part.Transparency >= 1 or (special and special.Scale.X == 0) then
		return
	end
	local c = part.Color
	table.insert(list, {
		shape = if part:GetAttribute("Mesh")
			then part:GetAttribute("Mesh")
			elseif part:GetAttribute("Rock") then part:GetAttribute("Rock")
			elseif part:IsA("WedgePart") then "Wedge"
			elseif part:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid"
			else part.Shape.Name,
		size = { part.Size.X, part.Size.Y, part.Size.Z },
		cf = { at:GetComponents() },
		color = { c.R, c.G, c.B },
		material = part.Material.Name,
		transparency = part.Transparency,
		shadow = part.CastShadow,
		roof = part.Name == "Roof" and part:GetAttribute("Mesh") ~= nil or nil, -- of a cavern: only in pictures on foot
	})
end

local function box(list, size, at, color, more)
	local item = {
		shape = "Block",
		size = { size.X, size.Y, size.Z },
		cf = { at:GetComponents() },
		color = { color.R, color.G, color.B },
		material = "SmoothPlastic",
		transparency = 0,
		shadow = true,
	}
	for key, value in more or {} do
		item[key] = value
	end
	table.insert(list, item)
end

local rgb = Color3.fromRGB
-- Bram the Mason, as in hero.luau: R15 proportions, 5 studs to the top of the head; `at` is the ground under the feet
local function hero(list, at)
	local skin, tunic, cloak = rgb(236, 196, 158), rgb(150, 156, 164), rgb(134, 138, 146)
	local trousers, boots, hat = rgb(104, 88, 76), rgb(66, 54, 50), rgb(140, 134, 128)
	local function b(x, y, z, sx, sy, sz, color, turn, more)
		box(list, Vector3.new(sx, sy, sz), at * CFrame.new(x, y, z) * (turn or CFrame.identity), color, more)
	end
	for _, side in { -1, 1 } do
		b(side * 0.5, 0.2, -0.05, 0.95, 0.4, 1.1, boots)
		b(side * 0.5, 1.2, 0, 0.9, 1.6, 0.9, trousers)
		local swing = CFrame.Angles(math.rad(if side == 1 then 24 else -6), 0, 0)
		local shoulder = at * CFrame.new(side * 1.45, 3.9, 0) * swing
		box(list, Vector3.new(0.85, 1.3, 0.85), shoulder * CFrame.new(0, -0.65, 0), tunic)
		box(list, Vector3.new(0.8, 0.7, 0.8), shoulder * CFrame.new(0, -1.6, 0), skin)
		if side == 1 then
			box(list, Vector3.new(0.16, 0.16, 0.7), shoulder * CFrame.new(0, -1.95, -0.5), rgb(120, 82, 50))
			box(list, Vector3.new(0.5, 0.06, 0.8), shoulder * CFrame.new(0, -1.95, -1.2), rgb(196, 200, 206))
		end
	end
	b(0, 3, 0, 2, 2, 1, tunic)
	b(0, 2.15, -0.02, 2.06, 0.3, 1.06, rgb(70, 54, 44))
	b(0, 4.6, 0, 1.2, 1.2, 1.2, skin)
	b(0, 2.5, 0.62, 2.3, 3, 0.22, cloak, CFrame.Angles(math.rad(-5), 0, 0))
	b(0, 1.15, 0.78, 2.6, 0.5, 0.22, cloak:Lerp(Color3.new(0, 0, 0), 0.15), CFrame.Angles(math.rad(-5), 0, 0))
	b(0, 3.98, 0.1, 2.5, 0.3, 1.3, cloak:Lerp(Color3.new(1, 1, 1), 0.08))
	b(0, 5.25, 0, 2.3, 0.14, 2.3, hat)
	b(0, 5.62, 0.05, 1.25, 0.62, 1.25, hat:Lerp(Color3.new(1, 1, 1), 0.06))
	b(0.3, 5.36, 0.5, 0.9, 0.16, 0.8, rgb(96, 148, 70))
	b(-0.25, 5.96, -0.1, 0.6, 0.12, 0.7, rgb(120, 170, 84))
end

local scenes, shots = {}, {}

local function gather()
	local list = {}
	for _, thing in crowd:GetDescendants() do
		if thing:IsA("BasePart") then
			write(list, thing, solve(thing))
		end
	end
	return list
end

local function run(seconds)
	for _ = 1, math.ceil(seconds * 60) do
		clock += 1 / 60
		Renderer.Step(1 / 60)
		CityPeople.Step(1 / 60)
	end
end

-- The middle of a cell's floor on the stage; columns and rows may be fractions
local origin = Grid.Look(host, "Chest", Grid.Cell("Chest", 1, 1), 0).Position
local function floor(column, row)
	return origin + Vector3.new((column - 1) * 6, 0, (row - 1) * 6)
end

local function scene(name, eye, look, seconds, fresh)
	camera.CFrame = Loader.Environment.CFrame.lookAt(eye, look)
	Renderer.SetFocus("Chest")
	CityPeople.SetFocus("Chest")
	local shown = state
	if fresh then
		-- A golem that has just been born: nothing dug, nothing built
		shown = KingdomSim.new(state.TownId, "Cavern")
	end
	Renderer.SetState(host, shown)
	CityPeople.SetState(host, shown)
	run(seconds or 8)
	local list, lights = {}, {}
	local land, kinds = 0, {}
	for _, thing in towns:GetDescendants() do
		local model = thing:FindFirstAncestorOfClass("Model")
		local key = if model then model.Name else "?"
		if key ~= "Chest" and GridConfig.Grids[key] then
			-- The decks are drawn where the golem has them, which is in the way here: a cavern is bigger on the inside,
			-- and the stage will give each its own place (Inside.Frame)
			continue
		end
		if thing:IsA("BasePart") then
			land += 1
			kinds[key] = (kinds[key] or 0) + 1
			write(list, thing, solve(thing))
		elseif thing:IsA("PointLight") and thing.Enabled then
			local at = solve(thing.Parent).Position
			table.insert(lights, {
				at = { at.X, at.Y, at.Z },
				color = { thing.Color.R, thing.Color.G, thing.Color.B },
				range = math.min(thing.Range, ROBLOX_LIGHT),
				brightness = thing.Brightness,
				heart = thing.Range >= ROBLOX_LIGHT,
			})
		end
	end
	local folk = gather()
	local counted, limit = Renderer.Count(state.TownId)
	print(
		`{name}: {land} parts ({kinds.Chest or 0} of them the cavern's land; {counted} counted, {limit} allowed), {#folk} parts of {CityPeople.Count()} people, {#lights} lights; chest {if Renderer.IsSeen(
				host,
				"Chest"
			)
			then "in sight"
			else "out of sight"}`
	)
	scenes[name] = { parts = list, people = folk, lights = lights }
end

-- The view from above: `tilt` degrees down, from the front, `far` studs from what it looks at
local function above(column, row, far, tilt, turn)
	local look = floor(column, row)
	local angle, around = math.rad(tilt or 55), math.rad(turn or 0)
	local eye = look
		+ Vector3.new(math.sin(around) * math.cos(angle), math.sin(angle), -math.cos(around) * math.cos(angle))
			* far
	return eye, look
end

local function shot(name, from, eye, look, options)
	local extra = {}
	local facing = CFrame.new(floor(options.Column, options.Row)) * CFrame.Angles(0, options.Face or 0, 0)
	hero(extra, facing)
	if options.Behind then
		local head = facing * CFrame.new(0, 4.5, 0)
		eye = (head * CFrame.new(options.Side or 2.5, options.Up or 3.5, options.Behind)).Position
		look = (head * CFrame.new(options.LookSide or 0, options.LookUp or 0, -(options.Ahead or 14))).Position
	end
	shots[name] = {
		scene = from,
		eye = { eye.X, eye.Y, eye.Z },
		look = { look.X, look.Y, look.Z },
		fov = options.Fov or 40,
		extra = extra,
		foot = options.Behind ~= nil,
	}
end

-- The planning view (Ui/CityOrbit) as it opens, turned, and near enough to build
local function plans()
	local CityOrbit = Loader.Require("src/client/Ui/CityOrbit.luau")
	local size = roblox.Vector2.new(1440, 900)
	for name, how in { ["plan-opens"] = { 0, 0 }, ["plan-turned"] = { 100, 0 }, ["plan-near"] = { 20, 0.45 } } do
		local orbit = CityOrbit.new("Chest", { Size = size, Center = size / 2, Free = size * 0.9, Scale = 1 })
		CityOrbit.Turn(orbit, how[1], 0)
		if how[2] > 0 then
			CityOrbit.Zoom(orbit, how[2])
		end
		CityOrbit.Settle(orbit)
		local middle = floor(24.5, 22.5)
		local at = CityOrbit.Frame(orbit)
		local eye = middle + at.Position * SCALE
		shot(name, "cavern", eye, eye + at.LookVector * 50, { Column = 24, Row = 12.3 })
	end
end

local fine, problem = xpcall(function()
	City.Shots({ Scene = scene, Shot = shot, Above = above, Floor = floor, State = state, Grid = Grid, Run = run })
	plans()
end, debug.traceback)
assert(fine, problem)

if not fs.isDir(out) then
	fs.writeDir(out)
end
fs.writeFile(out .. "/meshes.json", serde.encode("json", modelled))
fs.writeFile(out .. "/scenes.json", serde.encode("json", scenes))
fs.writeFile(out .. "/shots.json", serde.encode("json", shots))
