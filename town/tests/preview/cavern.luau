-- Pictures of a cavern (CAVERNS.md) without Roblox Studio: the Chest as a wide floor in the rock with a small city in it,
-- drawn by the real CityRenderer (CavernLand, the buildings from Blender) and CityPeople on a stage host at 6 studs a cell, with
-- Bram the Mason (set CityHero) standing in a street. Writes scenes and shots for cavern.html, drawn by cavern.mjs.
--   lune run tests/preview/cavern.luau /tmp/cavern
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Loader = require("../roblox_loader")

Loader.Caverns(true) -- CAVERNS.md, "Running with the switch on"

-- The meshes as the game has them: templates out of the packed shapes of server/Sculpture, the cavern's and the city's. BARE=1
-- shows what stands in for them until they are there. A part says by its attribute which shape it is.
local modelled, used = {}, {}
do
	local Sculpture = Loader.Require("src/server/Sculpture/init.luau")
	local sets = {}
	local function read(set)
		local folder = roblox.Instance.new("Folder")
		folder.Name = set
		sets[set] = folder
		for _, file in fs.readDir(`src/server/Sculpture/{set}`) do
			local name = string.match(file, "^(.+)_1%.luau$")
			if name == nil or not fs.isFile(`src/server/Sculpture/{set}/{name}_1.luau`) then
				continue
			end
			-- "House_1_1.luau" may be the first piece of "House_1" or the start of another name
			local texts = {}
			while fs.isFile(`src/server/Sculpture/{set}/{name}_{#texts + 1}.luau`) do
				table.insert(texts, Loader.Require(`src/server/Sculpture/{set}/{name}_{#texts + 1}.luau`))
			end
			local fine, shape = pcall(function()
				return Sculpture.Unpack(Sculpture.Decode(table.concat(texts)))
			end)
			if not fine then
				print(`  {set}/{name}: {shape}`)
				continue
			end
			local out = { points = {}, normals = {}, colors = {}, faces = shape.Triangles }
			local low, high = shape.Points[1], shape.Points[1]
			for _, point in shape.Points do
				low, high = low:Min(point), high:Max(point)
			end
			local box = (high - low):Max(roblox.Vector3.one * 1e-4)
			for index, point in shape.Points do
				local at, normal, color = point / box, shape.Normals[index], shape.Colors[index]
				out.points[index] = { at.X, at.Y, at.Z }
				-- For the box that is stretched to the part's size again
				local bent = normal * box
				out.normals[index] = { bent.X, bent.Y, bent.Z }
				out.colors[index] = { color.R, color.G, color.B }
			end
			modelled[`{set}/{name}`] = out
			local template = roblox.Instance.new("MeshPart")
			template.Name = name
			template:SetAttribute("Mesh", `{set}/{name}`)
			template.Parent = folder
		end
	end
	for _, set in fs.readDir("src/server/Sculpture") do
		if set == "Cavern" or string.sub(set, 1, 4) == "City" then
			read(set)
		end
	end
	local bare = process.env.BARE == "1"
	Loader.Replace("src/shared/Meshes.luau", {
		Get = function(set, name)
			return if bare or sets[set] == nil then nil else sets[set]:FindFirstChild(name)
		end,
		Find = function(set)
			return if bare then nil else sets[set]
		end,
		When = function(set, callback)
			if not bare and sets[set] then
				callback(sets[set])
			end
		end,
		Want = function() end,
	})
end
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
-- The stage makes real parts in the workspace; the renderer asks it only for the camera and the night
Loader.Environment.workspace = world
local Stage = Loader.Require("src/client/Inside/Stage.luau")
Loader.Environment.workspace = {
	CurrentCamera = camera,
	BulkMoveTo = function(_, parts, places)
		for index, part in parts do
			part.CFrame = places[index]
		end
	end,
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

local ground = "Chest"
local function put(kind, column, row, turn, level)
	local plot = Grid.Cell(ground, column, row)
	turn = Grid.BestTurn(state, ground, kind, plot, turn or 0)
	local fits, why = Grid.Fits(state, ground, kind, plot, turn)
	if not fits then
		print(`  no {kind} at {column}, {row}: {why}`)
		return false
	end
	table.insert(state.Buildings, {
		Id = state.NextId,
		Kind = kind,
		Grid = ground,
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
	local cells, rock = City.Land(columns, rows, GridConfig.Heart)
	state.Land.Chest.Rock = rock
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
-- What is marked, by nooks (CARVING.md), and where they are at work
state.Carving = { Chest = City.Dig(columns, rows) }
state.Raising = { Chest = City.Raise(columns, rows) }
do
	local nook = state.Carving.Chest[1]
	local column, row = (nook - 1) % (columns * 2) + 1, (nook - 1) // (columns * 2) + 1
	state.Digging =
		{ Grid = "Chest", Nook = nook, Cell = Grid.Cell("Chest", (column + 1) // 2, (row + 1) // 2), Share = 0.6 }
end
print(`{#state.Buildings} buildings`)
-- The same kingdom for cavernview.luau, as a piece of Luau: its lists have holes and numbers for keys
local function text(value)
	if type(value) ~= "table" then
		return if type(value) == "string" then string.format("%q", value) else tostring(value)
	end
	local parts = {}
	for key, inner in value do
		table.insert(parts, `[{text(key)}]={text(inner)}`)
	end
	return "{" .. table.concat(parts, ",") .. "}"
end
do
	if not fs.isDir(out) then
		fs.writeDir(out)
	end
	fs.writeFile(out .. "/state.luau", "return " .. text(state))
	-- STROKES=1: with the strokes that cavernview.luau draws on it, as the renderer shows them under the finger
	if process.env.STROKES == "1" then
		local Carve = Loader.Require("src/shared/Carve.luau")
		local rock = Carve.Rock("Chest", state.Land.Chest)
		for list, places in { [state.Carving.Chest] = City.Strokes.Dig, [state.Raising.Chest] = City.Strokes.Raise } do
			local line = {}
			for index, place in places do
				line[index] = roblox.Vector2.new(place[1] - 0.5, place[2] - 0.5)
			end
			for _, nook in Carve.Stroke("Chest", line, 2) do
				local level = Carve.LevelAt(rock, nook)
				if (level == 0) == (list == state.Carving.Chest) and level < 4 and table.find(list, nook) == nil then
					table.insert(list, nook)
				end
			end
		end
	end
end

-- The same city with a timber floor over a part of it (STOREYS.md): scenes of their own
local low, tall = state, table.clone(state)
do
	tall.Open, tall.Land, tall.Buildings = table.clone(state.Open), table.clone(state.Land), {}
	tall.Carving, tall.Raising, tall.Digging = {}, {}, nil
	tall.Open.Chest2 = true
	tall.Land.Chest2 = {
		Cells = City.Storey(
			columns,
			rows,
			state.Land.Chest.Rock,
			Grid.Start("Chest2"),
			Loader.Require("src/shared/Config/StoreyConfig.luau").Needs[2]
		),
		Found = "",
	}
	print("the second floor")
	state, ground = tall, "Chest2"
	City.BuildStorey(put)
	ground = "Chest"
	City.Build(put, CityConfig) -- without what is too high for the floor over it
	if process.env.STROKES == "1" then
		-- A corner without its floor yet, where cavernview.luau draws one with the brush
		local laid = City.Strokes.Floor
		local marks = {}
		for row = laid[1][2], laid[2][2] do
			for column = laid[1][1], laid[2][1] do
				local cell = Grid.Cell("Chest2", column, row)
				if string.sub(tall.Land.Chest2.Cells, cell, cell) == "." then
					tall.Land.Chest2.Cells = Grid.Set(tall.Land.Chest2.Cells, cell, "x")
					table.insert(marks, cell)
				end
			end
		end
		fs.writeFile(out .. "/tall.luau", "return " .. text(tall)) -- for cavernview.luau
		tall.Marks = { Chest2 = marks }
	end
	state = low
	for row = 1, rows do
		local first = (row - 1) * columns
		local line = string.sub(tall.Land.Chest2.Cells, first + 1, first + columns)
		if string.find(line, "[r%.]") then
			print(string.format("  %2d ", row) .. line)
		end
	end
end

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

local host = Stage.Build(Vector3.zero, state.TownId)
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

local function write(list, part, at, roof)
	local special = part:FindFirstChildOfClass("SpecialMesh")
	if part.Transparency >= 1 or (special and special.Scale.X == 0) then
		return
	end
	local c = part.Color
	local mesh = part:GetAttribute("Mesh")
	if mesh then
		used[mesh] = modelled[mesh]
	end
	table.insert(list, {
		shape = if part:GetAttribute("Mesh")
			then mesh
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
		roof = roof or nil, -- of a cavern: only in pictures on foot
	})
end

-- Bram the Mason as he was modelled (art/city), standing; `at` is the ground under the feet
local Meshed = Loader.Require("src/client/City/Models/Meshed.luau")
local function hero(list, at)
	local model = Meshed.Figure("HeroBram_1_1", 6)
	assert(model, "Bram is not there")
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			write(list, part, at * part.CFrame)
		end
	end
end

local NearWall = Loader.Require("src/client/Inside/NearWall.luau")
local WALL = Loader.Require("src/shared/Config/InsideConfig.luau").Above.NearWall
local scenes, shots = {}, {}
local drawn = {} -- by scene: the cavern's own parts, for the rock that is seen through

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
local origin = Loader.Require("src/shared/Inside.luau").Place("Chest", Grid.Cell("Chest", 1, 1))
local function floor(column, row)
	return origin + Vector3.new((column - 1) * 6, 0, (row - 1) * 6)
end

-- `storey`: "Foot" or "Above" on the second floor of the other kingdom; as it is, without what the other view hides
local function scene(name, eye, look, seconds, fresh, storey)
	camera.CFrame = Loader.Environment.CFrame.lookAt(eye, look)
	local work = if storey then "Chest2" else "Chest"
	if storey then
		Renderer.SetView(storey)
	end
	Renderer.SetFocus(work)
	CityPeople.SetFocus(work)
	local shown = state
	if fresh then
		-- A golem that has just been born: nothing dug, nothing built
		shown = KingdomSim.new(state.TownId, "Cavern")
	elseif storey then
		shown = tall
	end
	Renderer.SetState(host, shown)
	CityPeople.SetState(host, shown)
	run(seconds or 8)
	local list, lights = {}, {}
	-- What goes when the view from above comes on (CavernLand.SetView)
	local visible = {}
	for _, thing in towns:GetDescendants() do
		if thing:IsA("BasePart") and thing.Transparency < 1 then
			table.insert(visible, thing)
		end
	end
	if storey == nil then
		CavernLand.SetView("Above")
	end
	for _, thing in towns:GetDescendants() do
		thing:SetAttribute("Overhead", nil) -- from another scene: a part that is left over is used again
	end
	for _, thing in visible do
		if thing.Transparency >= 1 then
			thing:SetAttribute("Overhead", true)
		end
	end
	-- And what comes while the levels of the ceiling are asked for
	CavernLand.ShowCeilings(storey == nil)
	run(0.2)
	local tint = {}
	for _, thing in towns:GetDescendants() do
		if thing:IsA("BasePart") and thing:FindFirstAncestor("Ceilings") then
			write(tint, thing, solve(thing))
		end
	end
	CavernLand.ShowCeilings(false)
	Renderer.SetView(storey or "Foot")
	run(0.2)
	local land, kinds = 0, {}
	local mine = {}
	for _, thing in towns:GetDescendants() do
		local model = thing:FindFirstAncestorOfClass("Model")
		local key = if model then model.Name else "?"
		if key ~= "Chest" and GridConfig.Grids[key] and not (storey and key == "Chest2") then
			-- The decks are drawn where the golem has them, which is in the way here: a cavern is bigger on the inside,
			-- and the stage will give each its own place (Inside.Frame)
			continue
		end
		if thing:IsA("BasePart") then
			if
				process.env.SWEEP
				and thing:GetAttribute("Overhead")
				and math.max(thing.Size.X, thing.Size.Z) > 40 * 6
			then
				continue -- the dark box behind everything would hide the holes
			end
			land += 1
			kinds[key] = (kinds[key] or 0) + 1
			local before = #list
			write(list, thing, solve(thing), thing:GetAttribute("Overhead"))
			if (key == "Chest" or key == "Chest2") and #list > before then
				table.insert(mine, {
					Index = #list - 1,
					Name = thing.Name,
					Frame = solve(thing),
					Size = thing.Size,
					Roof = thing:GetAttribute("Overhead"),
				})
			end
		elseif thing:IsA("PointLight") and thing.Enabled then
			local at = solve(thing.Parent).Position
			table.insert(lights, {
				at = { at.X, at.Y, at.Z },
				color = { thing.Color.R, thing.Color.G, thing.Color.B },
				range = math.min(thing.Range, ROBLOX_LIGHT),
				brightness = thing.Brightness,
				roof = thing.Parent:GetAttribute("Overhead"),
			})
		end
	end
	local folk = gather()
	if process.env.TELL then
		local kinds = {}
		for _, item in towns:FindFirstChild("Chest", true):GetChildren() do
			local key = item:GetAttribute("Mesh") or item.Name
			kinds[key] = (kinds[key] or 0) + 1
		end
		for key, count in kinds do
			print("   ", key, count)
		end
	end
	local counted, limit = Renderer.Count(state.TownId)
	print(
		`{name}: {land} parts ({kinds.Chest or 0} of them the cavern's land, {kinds.Chest2 or 0} the storey's; {counted} counted, {limit} allowed), {#folk} parts of {CityPeople.Count()} people, {#lights} lights; chest {if Renderer.IsSeen(
				host,
				"Chest"
			)
			then "in sight"
			else "out of sight"}`
	)
	drawn[name] = { Parts = mine, State = shown }
	scenes[name] = { parts = list, people = folk, lights = lights, tint = tint }
	print(`  {#tint} parts for the levels of the ceiling`)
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
	local on = options.On or "Chest"
	local under = floor(options.Column, options.Row) + Vector3.new(0, Grid.HighOf(on) * 6, 0)
	local facing = CFrame.new(under) * CFrame.Angles(0, options.Face or 0, 0)
	hero(extra, facing)
	if options.Behind then
		local head = facing * CFrame.new(0, 4.5, 0)
		eye = (head * CFrame.new(options.Side or 2.5, options.Up or 3.5, options.Behind)).Position
		look = (head * CFrame.new(options.LookSide or 0, options.LookUp or 0, -(options.Ahead or 14))).Position
	end
	-- What NearWall sees through, as in the game
	local clear = {}
	local head = facing.Position + Vector3.new(0, 4.5, 0)
	for _, part in drawn[from].Parts do
		local own = part.Frame
		if
			math.max(part.Size.X, part.Size.Z) <= WALL.Roof
			and own.Position.Y - facing.Position.Y + part.Size.Magnitude / 2 >= WALL.Low
			and (
				if options.Behind
					then NearWall.Blocks(drawn[from].State, on, part.Name, own, part.Size, eye, head)
					else not part.Roof and part.Name ~= "Storey" and NearWall.Hides(
						drawn[from].State,
						on,
						own,
						part.Size,
						eye
					)
			)
		then
			table.insert(clear, part.Index)
		end
	end
	shots[name] = {
		scene = from,
		clear = clear,
		eye = { eye.X, eye.Y, eye.Z },
		look = { look.X, look.Y, look.Z },
		fov = options.Fov or 40,
		extra = extra,
		foot = options.Behind ~= nil,
		ceilings = options.Ceilings,
		hero = {
			under.X,
			under.Y,
			under.Z,
		},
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

-- SWEEP=1: looks from everywhere on the floor in all directions, for HOLES=1 of cavern.mjs
if process.env.SWEEP == "1" then
	shots = {}
	local cells = state.Land.Chest.Cells
	local count = 0
	for cell = 1, #cells, 23 do
		if string.find(".r", string.sub(cells, cell, cell), 1, true) then
			count += 1
			local column, row = (cell - 1) % columns + 1, (cell - 1) // columns + 1
			local eye = floor(column, row) + Vector3.new(0, 7, 0)
			for turn = 1, 4 do
				local angle = turn * math.pi / 2 + count * 0.7
				local look = eye + Vector3.new(math.cos(angle), if turn % 2 == 0 then 0.65 else 0.1, math.sin(angle))
				shots[string.format("sweep-%02d-%d-at-%d-%d", count, turn, column, row)] = {
					scene = "cavern",
					eye = { eye.X, eye.Y, eye.Z },
					look = { look.X, look.Y, look.Z },
					fov = 85,
					foot = true,
					hero = { eye.X, 0, eye.Z },
				}
			end
		end
	end
end
if not fs.isDir(out) then
	fs.writeDir(out)
end
fs.writeFile(out .. "/meshes.json", serde.encode("json", used))
-- The light the game sets under the stone (Inside/InsideLight)
local LIGHT = Loader.Require("src/shared/Config/InsideConfig.luau").Light
local function plain(value)
	if type(value) == "table" then
		local copy = {}
		for key, inner in value do
			copy[key] = plain(inner)
		end
		return copy
	end
	return if typeof(value) == "Color3" then { value.R, value.G, value.B } else value
end
local looks = plain(LIGHT)
looks.Clear, looks.ClearAbove = WALL.Clear, WALL.ClearAbove
fs.writeFile(out .. "/light.json", serde.encode("json", looks))
fs.writeFile(out .. "/scenes.json", serde.encode("json", scenes))
fs.writeFile(out .. "/shots.json", serde.encode("json", shots))
