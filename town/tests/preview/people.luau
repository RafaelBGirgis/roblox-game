-- Pictures of the tiny people in a full kingdom: runs CityPeople for a while under several cameras and writes scenes for
-- page.html, drawn by people.mjs.
--   lune run tests/preview/people.luau /tmp/people-preview
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Rig = require("./golem_rig")
local Sample = require("./people_town")
local Maps = require("./land_maps")

local Loader = Rig.Loader
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local out = process.args[1] or "/tmp/people-preview"
local SCALE = 5
local GROUND = -15.3 -- of page.html

local clock = 1000
local camera = { CFrame = CFrame.new() }
Loader.Environment.os = setmetatable({
	clock = function()
		return clock
	end,
}, { __index = os })
local cloud = nil
Loader.Environment.workspace = {
	BulkMoveTo = function(_, parts, places)
		for index, part in parts do
			part.CFrame = places[index]
		end
	end,
	GetAttribute = function(_, name)
		return if name == "RainCloudPosition" then cloud else nil
	end,
	CurrentCamera = camera,
}
local game = Loader.Environment.game
Loader.Environment.game = {
	GetService = function(_, name)
		return if name == "Players" then { LocalPlayer = { UserId = 7 } } else game:GetService(name)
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

local Grid, GridConfig = Sample.Grid, Sample.GridConfig
local Kit = Loader.Require("src/client/Town/Kit.luau")
local CaveLand = Loader.Require("src/client/City/CaveLand.luau")
local DeckLand = Loader.Require("src/client/City/DeckLand.luau")
local Models = Loader.Require("src/client/City/Models/init.luau")
local CityPeople = Loader.Require("src/client/City/CityPeople.luau")
local Walks = Loader.Require("src/client/City/Walks.luau")

local function write(list, part, place, body)
	local c = part.Color
	table.insert(list, {
		shape = if part:IsA("WedgePart")
			then "Wedge"
			elseif part:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid"
			else part.Shape.Name,
		size = { part.Size.X, part.Size.Y, part.Size.Z },
		cf = { place:GetComponents() },
		color = { c.R, c.G, c.B },
		material = part.Material.Name,
		transparency = part.Transparency,
		shadow = part.CastShadow,
		body = body,
	})
end

local state = Sample.Full()
if Sample.Left then
	print("no room for" .. Sample.Left)
end

local function solve(part)
	local weld = part:FindFirstChildOfClass("Weld")
	return if weld and weld.Part0 then solve(weld.Part0) * weld.C0 * weld.C1:Inverse() else part.CFrame
end

local scenes = {}
local function scene(name, options)
	math.randomseed(options.Seed or 3)
	local list, labels = {}, {}
	local host = Rig.Body(SCALE, options.Pose or Rig.Poses.Idle, CFrame.new(0, GROUND + 3 * SCALE, 0))
	host:SetAttribute("BodyScale", SCALE)
	host:SetAttribute("ChestDoor", 100)
	host.UpperTorso.AssemblyLinearVelocity = Vector3.new(if options.Rest then 0 else 20, 0, 0)
	Rig.Golem.Dress(host, SCALE, "Fieldstone", 7)
	-- The body here cannot open its limbs: for a look into one it is left away
	if not options.Bare then
		for _, item in Rig.Solve(host, 100) do
			write(list, item.Part, item.At, true)
		end
	end
	for _, id in options.Grids do
		local config = GridConfig.Grids[id]
		local body = host[config.BodyPart].CFrame
		local origin = body.Rotation + body.Position / SCALE
		local b = Kit.Sketch()
		local taken = {}
		local owner = Grid.Owner(id, state.Buildings)
		for cell, building in owner do
			taken[cell] = building.Kind
		end
		local view = {
			Id = id,
			Cells = state.Land[id].Cells,
			Found = state.Land[id].Found,
			Taken = taken,
			Golem = "Fieldstone",
			TownId = 7,
			Paved = id == "Crown",
		}
		local draw = if config.Kind == "Cave" then CaveLand.Draw else DeckLand.Draw
		draw(b, view, 4)
		if state.Marks[id] then
			local chalk = {}
			for _, cell in state.Marks[id] do
				chalk[cell] = true
			end
			CaveLand.Marks(b, view, chalk, 48)
		end
		Kit.Reduce(b, 4)
		if config.Kind == "Cave" then
			origin *= CaveLand.Turn(id)
		else
			origin *= CFrame.new(config.Center)
		end
		local land = Kit.Build(b, id, SCALE, origin, nil)
		for _, item in land.Items do
			write(list, item.Part, item.Part.CFrame)
		end
		for _, building in state.Buildings do
			if building.Grid ~= id then
				continue
			end
			local model =
				Models.Build(building.Kind, building.Level, "Full", building.Id, GridConfig.Cell * SCALE, config.Kind)
			local place = Grid.Look(host, id, building.Plot, building.Turn)
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					write(list, part, place * part.CFrame)
				end
			end
		end
	end
	local folder = roblox.Instance.new("Folder")
	CityPeople.Start(nil, folder)
	CityPeople.SetQuality(options.Quality or "High")
	camera.CFrame = Loader.Environment.CFrame.lookAt(
		Vector3.new(table.unpack(options.Eye)),
		Vector3.new(table.unpack(options.Look))
	)
	cloud = if options.Rain then Vector3.zero else nil
	state.Festival = options.Festival
	state.Expeditions = {}
	CityPeople.SetState(host, state)
	if options.Before then
		for _ = 1, 60 * 5 do
			clock += 1 / 60
			CityPeople.Step(1 / 60)
		end
		options.Before(host)
	end
	for _ = 1, 60 * (options.Seconds or 12) do
		clock += 1 / 60
		CityPeople.Step(1 / 60)
	end
	local people, parts, ladders = CityPeople.Count()
	for _, part in folder:GetDescendants() do
		if part:IsA("BasePart") then
			write(list, part, solve(part))
			local sign = part:FindFirstChild("Name")
			if sign then
				local at = solve(part).Position + sign.StudsOffsetWorldSpace
				local c = sign:FindFirstChildOfClass("TextLabel")
				table.insert(labels, {
					text = c.Text,
					color = { c.TextColor3.R, c.TextColor3.G, c.TextColor3.B },
					at = { at.X, at.Y, at.Z },
				})
			end
		end
	end
	for _, hook in host:GetDescendants() do
		if hook:IsA("Attachment") and hook.Name == "Thought" then
			local at = hook.Parent.CFrame * hook.Position
			table.insert(labels, {
				text = hook.Thought.Cloud:FindFirstChildOfClass("TextLabel").Text,
				color = { 1, 1, 1 },
				at = { at.X, at.Y + 0.25, at.Z },
			})
		end
	end
	print(name, people .. " people", parts .. " parts", ladders .. " in ladders")
	local weights, counts, kinds = CityPeople.Look(7)
	print("      ", serde.encode("json", counts), serde.encode("json", kinds))
	CityPeople.Remove(7)
	scenes[name] = {
		parts = list,
		labels = labels,
		eye = options.Eye,
		look = options.Look,
		fov = options.Fov or 40,
		inside = options.Inside,
	}
end

-- The golem's soles are at -15.3, 5 studs to the unit: shoulders at 4.9 or so, x -6.8 and 6.8
local host = Rig.Body(SCALE, Rig.Poses.Idle, CFrame.new(0, GROUND + 3 * SCALE, 0))
local function middle(id)
	local at = (Grid.Place(id, 1) + Grid.Place(id, Grid.Count(id))) / 2
	return host[GridConfig.Grids[id].BodyPart].CFrame * (at * SCALE)
end
local function from(id, x, y, z)
	local m = middle(id)
	return { m.X + x, m.Y + y, m.Z + z }, { m.X, m.Y, m.Z }
end
local function view(name, id, x, y, z, more)
	local options = more or {}
	options.Eye, options.Look = from(id, x, y, z)
	options.Grids = options.Grids or { id }
	scene(name, options)
end

local only = process.args[2]
local list = {
	fields = function(name)
		view(name, "LeftShoulder", -4, 7, -8)
	end,
	close = function(name)
		view(name, "LeftShoulder", -5, 4.5, 1, { Fov = 34 })
	end,
	drill = function(name)
		view(name, "RightShoulder", 0.5, 5.5, -6, { Fov = 40 })
	end,
	chest = function(name)
		view(name, "Chest", -1, 1.4, -13, { Inside = true, Fov = 40 })
	end,
	chestClose = function(name)
		view(name, "Chest", 0.6, -0.4, -9, { Inside = true, Fov = 30 })
	end,
	diggers = function(name)
		Maps.Mark(Grid, state)
		local at = host.UpperTorso.CFrame * (Grid.Place("Chest", Grid.Cell("Chest", 10, 23)) * SCALE)
		scene(name, {
			Grids = { "Chest" },
			Eye = { at.X + 1.2, at.Y + 0.7, at.Z - 5.5 },
			Look = { at.X, at.Y, at.Z },
			Inside = true,
			Fov = 34,
			Seconds = 14,
		})
		state.Marks, state.Digging = {}, nil
	end,
	back = function(name)
		view(name, "Back", 3, 4, 11)
	end,
	crown = function(name)
		view(name, "Crown", -4, 7, -9)
	end,
	ladder = function(name)
		view(name, "Back", 1.5, 1, 7, { Fov = 26 })
	end,
	medium = function(name)
		view(name, "LeftShoulder", -4, 7, -8, { Quality = "Medium" })
	end,
	low = function(name)
		view(name, "LeftShoulder", -4, 7, -8, { Quality = "Low" })
	end,
	arm = function(name)
		view(name, "LeftArm", 0, 0.5, -6, { Pose = Rig.Poses.Walk, Inside = true, Bare = true })
	end,
	quake = function(name)
		view(name, "LeftShoulder", -1.5, 3.4, -5, {
			Seconds = 1.2,
			Fov = 34,
			Before = function()
				CityPeople.Event(7, { Kind = "Quake", Amount = 1 })
			end,
		})
	end,
	rain = function(name)
		view(name, "RightShoulder", 2, 4, -6, { Rain = true, Fov = 34 })
	end,
	festival = function(name)
		view(name, "RightShoulder", 2, 4, -6, { Festival = "RainDance", Fov = 34, Seconds = 25 })
	end,
	whole = function(name)
		scene(name, {
			Grids = {
				"Chest",
				"LeftShoulder",
				"RightShoulder",
				"Crown",
				"LeftArm",
				"RightArm",
				"LeftLeg",
				"RightLeg",
			},
			Eye = { -9, 9, -34 },
			Look = { 0, 0, 0 },
			Fov = 42,
			Inside = true,
		})
	end,
	expedition = function(name)
		local town = Walks.Town()
		Walks.Update(town, state, 10)
		local exit, id
		for _, building in state.Buildings do
			if building.Kind == "WayfarersHall" then
				id = building.Grid
				local graph = town.Graphs[id]
				exit = Walks.Exit(graph, graph.Doors[building.Id])
			end
		end
		local at = host.UpperTorso.CFrame * (Vector3.new(exit.X, exit.Y, exit.Z) * SCALE)
		print("       over the edge at", exit.X, exit.Z, "from", Grid.At(id, exit.Cell))
		scene(name, {
			Grids = { id },
			Eye = { at.X - 5, at.Y + 1.5, at.Z - 3 },
			Look = { at.X, at.Y - 0.4, at.Z },
			Fov = 34,
			Seconds = 6.5,
			Before = function(golem)
				state.Expeditions =
					{ { Id = 5, Place = "Cave", People = 4, Seconds = 900, Left = 900, Brings = { Wood = 20 } } }
				CityPeople.SetState(golem, state)
			end,
		})
	end,
	coming = function(name)
		view(name, "RightShoulder", 5, 4.5, 1, {
			Seconds = 11,
			Before = function(golem)
				state.Expeditions =
					{ { Id = 5, Place = "Cave", People = 4, Seconds = 900, Left = 900, Brings = { Wood = 20 } } }
				CityPeople.SetState(golem, state)
				clock += 1 / 60
				CityPeople.Step(1 / 60)
				state.Expeditions[1].Left = 0
				CityPeople.SetState(golem, state)
			end,
		})
	end,
}
for name, make in list do
	if only == nil or string.find(only, name, 1, true) then
		make(name)
	end
end
fs.writeDir(out)
fs.writeFile(out .. "/scenes.json", serde.encode("json", scenes))
