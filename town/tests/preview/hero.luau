-- Pictures of what the hero sees inside the golem (HERO.md), without Roblox Studio: a kingdom as a simulated player leaves
-- it after a while, drawn by the real CityRenderer and CityPeople on a "stage" host whose BodyScale makes a cell 6 studs, with
-- a hero of 5 studs standing in it. Writes scenes and shots for hero.html, drawn by hero.mjs.
--   lune run tests/preview/hero.luau /tmp/hero [minutes the simulated player plays, default 75]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Rig = require("./golem_rig")

local CFrame, Vector3, Instance, Color3 = roblox.CFrame, roblox.Vector3, roblox.Instance, roblox.Color3
local Loader = Rig.Loader
local out = process.args[1] or "/tmp/hero"
local minutes = tonumber(process.args[2]) or 75

local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local SCALE = 6 / GridConfig.Cell -- HERO.md: a cell is 6 studs
local ROBLOX_LIGHT = 60 -- studs: a PointLight's Range cannot be more in Roblox

-- What Lune lacks (as city_smoke.luau and people.luau) -----------------------------------------------------------------

local clock = 100
math.randomseed(3) -- the people walk the same ways every time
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
local PATH = "src/client/City/CityRenderer.luau"
do
	local own = table.clone(Loader.Environment)
	own.script = shared.Shared.Parent.client.City.CityRenderer
	own.require = function(target)
		return Loader.Require(target.__path)
	end
	-- Lune knows this property but cannot give it a value
	local source = fs.readFile(PATH):gsub("part%.AssemblyLinearVelocity", "TestVelocity()")
	own.TestVelocity = function()
		return Vector3.zero
	end
	Loader.Replace(PATH, luau.load(source, { debugName = PATH, environment = own, injectGlobals = true })())
end
local Renderer = Loader.Require(PATH)
local Grid = Loader.Require("src/shared/Grid.luau")
local CityConfig = Loader.Require("src/shared/Config/CityConfig.luau")
local GolemConfig = Loader.Require("src/shared/Config/GolemConfig.luau")
local Inner = Loader.Require("src/shared/Inner.luau")
local CityPeople = Loader.Require("src/client/City/CityPeople.luau")

-- The kingdom ----------------------------------------------------------------------------------------------------------

-- A simulated player from birth on (tests/kingdom_bot.luau), then a few things by hand that a player who cares for looks
-- would have: lamps, a narrow way up with a ladder, an arm that is lived in, hidden places dug free.
local harness = {
	load = function(path)
		return Loader.Require(`src/shared/{path}.luau`)
	end,
}
local began = os.clock()
local state = require("../kingdom_bot")(harness)({ minutes = minutes, jumpEvery = 60, jump = 0.5 }).State
me.UserId = state.TownId
print(string.format("%d minutes played in %.0f s: %d buildings", minutes, os.clock() - began, #state.Buildings))

local function owned(id)
	return Grid.Owner(id, state.Buildings)
end

-- Digs a box of a cave, leaving alone what is built on, the heart and the ways. Finds what is hidden there.
local function dig(id, left, bottom, right, top, letter)
	local own = owned(id)
	local cells = state.Land[id].Cells
	for row = bottom, top do
		for column = left, right do
			if Grid.Within(id, column, row) then
				local cell = Grid.Cell(id, column, row)
				if not own[cell] and not Grid.IsWay(id, cell) and not Grid.IsHeart(id, cell) then
					local was = string.sub(cells, cell, cell)
					if was == "0" or letter == "2" then
						cells = Grid.Set(cells, cell, letter or "1")
					end
				end
			end
		end
	end
	state.Land[id].Cells = cells
end

local function put(id, kind, column, row, level)
	local plot = Grid.Cell(id, column, row)
	local fits, why = Grid.Fits(state, id, kind, plot, 0)
	if not fits then
		print(`  no {kind} in {id} at {column}, {row}: {why}`)
		return false
	end
	table.insert(state.Buildings, {
		Id = state.NextId,
		Kind = kind,
		Grid = id,
		Plot = plot,
		Turn = 0,
		Level = level or 1,
		Health = 1,
		Progress = 1,
		Work = 1,
	})
	state.NextId += 1
	return true
end

state.Open.LeftArm = true

require("./hero_dress")(dig, put)

-- Hidden places: those the digging has reached are found, as Inner.Unearth would have done
local inner = Inner.Of(state)
local found = 0
for _, id in Inner.Caves do
	for _, spot in Inner.Spots(state.TownId, id) do
		for _, cell in spot.Cells do
			if Grid.IsDug(state.Land[id].Cells, cell) then
				inner.Found[spot.Key] = true
			end
		end
		if inner.Found[spot.Key] then
			found += 1
			local own = owned(id)
			for _, cell in spot.Cells do
				if not own[cell] and string.sub(state.Land[id].Cells, cell, cell) == "0" then
					state.Land[id].Cells = Grid.Set(state.Land[id].Cells, cell, "1")
				end
			end
		end
	end
end
inner.Heart = math.max(inner.Heart, 2)

-- Lamps under the ceilings, a few cells apart
local lamps = 0
for _, id in { "Chest", "LeftArm" } do
	local grid = GridConfig.Grids[id]
	for row = grid.Rows, 1, -1 do
		for column = 2, grid.Columns - 1 do
			if (column + row * 3) % 7 == 0 and lamps < 22 then
				local plot = Grid.Cell(id, column, row)
				if Grid.Fits(state, id, "CaveLamp", plot, 0) then
					lamps += if put(id, "CaveLamp", column, row) then 1 else 0
				end
			end
		end
	end
end
print(`{found} hidden places found, {lamps} lamps hung, {#state.Buildings} buildings`)

local function map(id)
	local config, owner = GridConfig.Grids[id], owned(id)
	for index = 1, config.Rows do
		local row = if config.Kind == "Cave" then config.Rows + 1 - index else index
		local line = string.format("  %2d ", row)
		for column = 1, config.Columns do
			local cell = Grid.Cell(id, column, row)
			local b = owner[cell]
			local ground = string.sub(state.Land[id].Cells, cell, cell)
			line ..= if b
				then (if b.Kind == "House" then tostring(b.Level) else string.sub(b.Kind, 1, 1))
				elseif config.Kind == "Cave" then (if ground == "1" then " " elseif ground == "2" then "_" else ":")
				elseif ground == "r" then "="
				else ground
		end
		print(line)
	end
end
for _, id in { "Chest", "LeftArm", "LeftShoulder" } do
	print(id)
	map(id)
end

-- The stage -------------------------------------------------------------------------------------------------------------

-- The golem's body parts as on a golem that stands upright, unseen; nothing else of the golem is there
local host = Rig.Body(SCALE, Rig.Poses.Rest, CFrame.identity)
host:SetAttribute("TownId", state.TownId)
host:SetAttribute("BodyScale", SCALE)
host:SetAttribute("ChestDoor", 100)
host.UpperTorso.AssemblyLinearVelocity = Vector3.zero -- the golem rests while its player is inside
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
	if part.Transparency >= 1 then
		return
	end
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
-- Bram the Mason, hero of the Fieldstone golem: grey cloak, trowel, moss on the hat. R15 proportions, 5 studs to the
-- top of the head; `at` is the ground under the feet, looking along its LookVector.
local function hero(list, at)
	local skin, tunic, cloak = rgb(236, 196, 158), rgb(150, 156, 164), rgb(134, 138, 146)
	local trousers, boots, hat = rgb(104, 88, 76), rgb(66, 54, 50), rgb(140, 134, 128)
	local function b(x, y, z, sx, sy, sz, color, turn, more)
		box(list, Vector3.new(sx, sy, sz), at * CFrame.new(x, y, z) * (turn or CFrame.identity), color, more)
	end
	for _, side in { -1, 1 } do
		b(side * 0.5, 0.2, -0.05, 0.95, 0.4, 1.1, boots)
		b(side * 0.5, 1.2, 0, 0.9, 1.6, 0.9, trousers)
		-- Arms: the right one holds the trowel a little forward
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
	b(0, 2.15, -0.02, 2.06, 0.3, 1.06, rgb(70, 54, 44)) -- belt
	b(0, 4.6, 0, 1.2, 1.2, 1.2, skin)
	-- The cloak hangs from the shoulders to the calves, a little wider at the hem
	b(0, 2.5, 0.62, 2.3, 3, 0.22, cloak, CFrame.Angles(math.rad(-5), 0, 0))
	b(0, 1.15, 0.78, 2.6, 0.5, 0.22, cloak:Lerp(Color3.new(0, 0, 0), 0.15), CFrame.Angles(math.rad(-5), 0, 0))
	b(0, 3.98, 0.1, 2.5, 0.3, 1.3, cloak:Lerp(Color3.new(1, 1, 1), 0.08)) -- over the shoulders
	-- The hat: a wide brim, a soft crown, moss
	b(0, 5.25, 0, 2.3, 0.14, 2.3, hat)
	b(0, 5.62, 0.05, 1.25, 0.62, 1.25, hat:Lerp(Color3.new(1, 1, 1), 0.06))
	b(0.3, 5.36, 0.5, 0.9, 0.16, 0.8, rgb(96, 148, 70))
	b(-0.25, 5.96, -0.1, 0.6, 0.12, 0.7, rgb(120, 170, 84))
end

local scenes, shots, counts = {}, {}, {}

-- Every part of the people as they are now; with `tell`, where they stand in that grid
local function gather(tell)
	local list, where = {}, {}
	for _, thing in crowd:GetDescendants() do
		if thing:IsA("BasePart") then
			local at = solve(thing)
			write(list, thing, at)
			if tell and thing.Size.Y > 1.5 then
				local carrier = host[GridConfig.Grids[tell].BodyPart]
				local cell = Grid.CellAt(tell, carrier.CFrame:PointToObjectSpace(at.Position) / SCALE)
				if cell then
					local column, row = Grid.At(tell, cell)
					where[row] = (where[row] or "") .. ` {column}`
				end
			end
		end
	end
	for row, text in where do
		print(`    people in row {row}: columns{text}`)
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

-- The middle of a cell's floor on the stage, as Grid.Look gives it: looks out of a cave
local function floor(id, column, row)
	return Grid.Look(host, id, Grid.Cell(id, column, row), 0)
end

-- Lets the real renderer and the real people draw what a camera at `eye` sees, and keeps every part of it
local function scene(name, focus, eye, look, seconds, sky)
	camera.CFrame = Loader.Environment.CFrame.lookAt(eye, look)
	Renderer.SetFocus(focus)
	CityPeople.SetFocus(focus)
	Renderer.SetState(host, state)
	CityPeople.SetState(host, state)
	run(seconds or 8)
	local list, lights = {}, {}
	local land = 0
	for _, thing in towns:GetDescendants() do
		if thing:IsA("BasePart") then
			land += 1
			write(list, thing, solve(thing))
		elseif thing:IsA("PointLight") and thing.Enabled then
			local at = solve(thing.Parent).Position
			table.insert(lights, {
				at = { at.X, at.Y, at.Z },
				color = { thing.Color.R, thing.Color.G, thing.Color.B },
				range = math.min(thing.Range, ROBLOX_LIGHT),
				asked = thing.Range,
				brightness = thing.Brightness,
			})
		end
	end
	local folk = gather(focus)
	-- The golem's own heart, which the stage must bring along: nothing of the golem's stones is there
	local heart = GridConfig.Heart
	local middle = floor("Chest", (heart.Left + heart.Right) // 2, heart.Bottom)
		* CFrame.new(3, (heart.Top - heart.Bottom + 1) * 3, 0.26 * SCALE)
	local glow = GolemConfig.Kinds[state.Golem or "Fieldstone"].Glow
	box(
		list,
		Vector3.one * 0.23 * SCALE,
		middle * CFrame.Angles(math.rad(45), 0, math.rad(35.3)),
		glow,
		{ material = "Neon", shadow = false }
	)
	table.insert(lights, {
		at = { middle.X, middle.Y, middle.Z - 0.2 * SCALE },
		color = { glow.R, glow.G, glow.B },
		range = ROBLOX_LIGHT,
		asked = ROBLOX_LIGHT,
		brightness = 3,
		heart = true,
	})
	local seen = {}
	for id in GridConfig.Grids do
		if Renderer.IsSeen(host, id) then
			table.insert(seen, id)
		end
	end
	table.sort(seen)
	local counted, limit = Renderer.Count(state.TownId)
	local walkers = CityPeople.Count()
	print(
		`{name}: {land} parts of land and buildings ({counted} counted, {limit} allowed), {#folk} parts of {walkers} people, {#lights} lights; in sight: {table.concat(
			seen,
			" "
		)}`
	)
	scenes[name] = { parts = list, people = folk, lights = lights, sky = sky or false }
	counts[name] = { Land = #list, Lights = #lights }
end

-- Turns about Y from looking along -Z: out of a cave, or to the front of a deck
local TURN = { left = math.pi / 2, right = -math.pi / 2, into = math.pi, out = 0 }

-- A follow camera behind the hero. `at`: cell (column, row) and how far out of the rock from the middle of the rooms (studs).
-- `face`: which way the hero looks, seen from outside the cave (left is -X); `back`, `up`: where the camera is behind it.
local function shot(name, from, options)
	local id = options.Grid
	local ground = floor(id, options.Column, options.Row)
	-- Grid.Look faces out of a cave (-Z): `out` studs towards the opening, `along` studs to the side
	local feet = ground * CFrame.new(options.Along or 0, options.Lift or 0, -(options.Out or 0))
	local facing = CFrame.new(feet.Position) * CFrame.Angles(0, TURN[options.Face] or options.Face or 0, 0)
	local extra = {}
	hero(extra, facing)
	local head = facing * CFrame.new(0, 4.5, 0)
	local eye = head * CFrame.new(options.Side or 0, options.Up or 3.5, options.Back or 13)
	local look = head * CFrame.new(options.LookSide or 0, options.LookUp or 0, -(options.Ahead or 12))
	if options.Eye then
		eye, look = CFrame.new(options.Eye), CFrame.new(options.Look)
	end
	-- The people look as good as they do for a camera that is where this one is
	local people = nil
	if not options.Eye then
		camera.CFrame = Loader.Environment.CFrame.lookAt(eye.Position, look.Position)
		for _ = 1, 120 do
			clock += 1 / 60
			CityPeople.Step(1 / 60)
		end
		people = gather(nil)
		if #people == 0 then
			-- CityPeople puts everybody away for a camera this deep in the rock: the picture shows them as the camera in
			-- front of the cave had them
			print(`  {name}: the people are put away for this camera`)
			people = nil
		end
	end
	local walkers = CityPeople.Count()
	local scenery = counts[from]
	print(
		`  {name}: {scenery.Land} parts of land and buildings, {#(people or scenes[from].people)} parts of {walkers} people, {#extra} of the hero, {scenery.Lights} lights`
	)
	shots[name] = {
		scene = from,
		people = people,
		eye = { eye.X, eye.Y, eye.Z },
		look = { look.X, look.Y, look.Z },
		fov = options.Fov or 70,
		extra = extra,
		hero = { feet.X, feet.Y, feet.Z },
	}
end

-- The chest: the camera of the plan view stands in front of the open chest, and the renderer draws for it
local chest = GridConfig.Grids.Chest
local chestMiddle = (floor("Chest", 20, 1) * CFrame.new(3, chest.Rows * 3, 0)).Position
local planEye = chestMiddle + Vector3.new(0, 0, -230)
scene("chest", "Chest", planEye, chestMiddle, 45)

local views = require("./hero_views")
views.Chest(shot, { Eye = planEye, Look = chestMiddle })
do
	-- Does the real renderer still draw the chest for a camera that is inside it?
	local inside = shots["hero-in-the-great-hall"]
	camera.CFrame =
		Loader.Environment.CFrame.lookAt(Vector3.new(table.unpack(inside.eye)), Vector3.new(table.unpack(inside.look)))
	run(3)
	local parts = Renderer.Count(state.TownId)
	print(
		`  with the camera in the great hall the renderer has the chest {if Renderer.IsSeen(host, "Chest")
			then "in sight"
			else "out of sight"}, {parts} parts`
	)
end

-- The left shoulder under the sky, and the arm below it
local shoulder = GridConfig.Grids.LeftShoulder
local deck = floor("LeftShoulder", shoulder.Columns // 2, shoulder.Rows // 2).Position
scene("shoulder", "LeftShoulder", deck + Vector3.new(-40, 140, -190), deck, 10, true)
views.Shoulder(shot)
local arm = GridConfig.Grids.LeftArm
local armMiddle = (floor("LeftArm", arm.Columns // 2, 1) * CFrame.new(3, arm.Rows * 3, 0)).Position
scene("arm", "LeftArm", armMiddle + Vector3.new(0, 10, -95), armMiddle, 10)
views.Arm(shot, { Eye = armMiddle + Vector3.new(30, 10, -95), Look = armMiddle })

if not fs.isDir(out) then
	fs.writeDir(out)
end
fs.writeFile(out .. "/scenes.json", serde.encode("json", scenes))
fs.writeFile(out .. "/shots.json", serde.encode("json", shots))
