-- Pictures of a kingdom on the golem: writes scenes for page.html, drawn by land.mjs, and prints how many parts it takes.
--   lune run tests/preview/land.luau /tmp/land [scene...]
-- Every scene also brings the cameras a player builds its decks with: land.mjs draws them as moat_buildCrown and so on.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Stage = require("./mesh_stage")
-- The golem, the land and the city wear their meshes, as in the game; PARTS=1 shows what stands there without them
Stage.Install(require("../roblox_loader"), if process.env.PARTS and process.env.PARTS ~= "" then {} else nil)
local Rig = require("./golem_rig")
local Maps = require("./land_maps")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local Loader, Golem = Rig.Loader, Rig.Golem
local out = process.args[1] or "/tmp/land"
local SCALE, GROUND = 4, -15.3

local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local Grid = Loader.Require("src/shared/Grid.luau")
local CityUiConfig = Loader.Require("src/shared/Config/CityUiConfig.luau")
local CityConfig = Loader.Require("src/shared/Config/CityConfig.luau")
local CaveLand = Loader.Require("src/client/City/CaveLand.luau")
local LimbDoors = Loader.Require("src/client/City/LimbDoors.luau")
local DeckLand = Loader.Require("src/client/City/DeckLand.luau")
local Mountain = Loader.Require("src/client/City/Mountain.luau")
local Models = Loader.Require("src/client/City/Models/init.luau")
local BodyConfig = Loader.Require("src/shared/Config/BodyConfig.luau")
local LandStyle = Loader.Require("src/shared/Config/LandStyle.luau")
local LinkConfig = Loader.Require("src/shared/Config/LinkConfig.luau")
local LinkShapes = Loader.Require("src/client/City/LinkShapes.luau")
local GolemMass = Loader.Require("src/shared/GolemMass.luau")
local MassMeshData = Loader.Require("src/shared/Config/MassMeshData/init.luau")
local KingdomMaker = Loader.Require("src/shared/Sim/KingdomMaker.luau")
local Kit = Loader.Require("src/client/Town/Kit.luau")

local used = {} -- meshes that some scene shows
local shots = if fs.isFile(out .. "/shots.json") then serde.decode("json", fs.readFile(out .. "/shots.json")) else {}

local function write(list, part, at, night, on)
	local c, material = part.Color, part.Material.Name
	local mesh = part:GetAttribute("Mesh")
	if mesh then
		used[mesh] = true
	end
	if part.Transparency >= 1 then
		return
	end
	if part:GetAttribute("Window") and night then
		c, material = roblox.Color3.fromRGB(255, 160, 70), "Neon"
	end
	table.insert(list, {
		shape = if mesh
			then `Mesh:{mesh}`
			elseif part:GetAttribute("Rock") then part:GetAttribute("Rock")
			elseif part:IsA("WedgePart") then "Wedge"
			elseif part:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid"
			else part.Shape.Name,
		size = { part.Size.X, part.Size.Y, part.Size.Z },
		cf = { at:GetComponents() },
		color = { c.R, c.G, c.B },
		material = material,
		transparency = part.Transparency,
		shadow = part.CastShadow,
		heart = part.Name == "Heart" or nil,
		on = on, -- the district it belongs to, or the rock that carries one
	})
end

local function scene(options)
	local list, counts = {}, { land = 0, buildings = 0 }
	local kind = options.Kind or "Fieldstone"
	local state, problems
	if options.Moss then
		state, problems = KingdomMaker.OldMoss(-1, "Old Moss", 4), {}
		if options.Shots then
			state = require("./city_town")(Loader)
		elseif options.Shelves then
			state = KingdomMaker.Finished(-1, "Old Moss")
		elseif options.Bare then
			state.Buildings = {}
		end
	else
		state, problems = Maps.State(Grid, CityConfig, options.Land or Maps.Full)
	end
	if options.Level == 4 and options.Night == nil then
		for _, problem in problems do
			print("  !", problem)
		end
	end
	state.Golem = kind
	if options.Marks then
		Maps.Mark(Grid, state)
	end
	local hidden = {}
	for _, id in options.Hidden or {} do
		hidden[id] = true
	end
	local high = if options.Pose == Rig.Poses.Sit then BodyConfig.SitUnits else 3
	local model = Rig.Body(SCALE, options.Pose or Rig.Poses.Idle, CFrame.new(0, GROUND + high * SCALE, 0))
	Golem.Dress(model, SCALE, kind, 7)
	if options.Shelves or next(state.Mass or {}) ~= nil then
		GolemMass.Show(model, SCALE, options.Shelves or state.Mass)
		for id, grid in GridConfig.Grids do
			if options.Shelves and grid.Pack then
				state.Open[id] = options.Shelves[grid.Pack.Part] >= grid.Pack.Level
			end
		end
	end
	Golem.SetDoors(Golem.Doors(model.Golem), SCALE, 1)
	for id, grid in GridConfig.Grids do
		if grid.Kind == "Cave" and id ~= "Chest" and not hidden[id] and state.Open[id] then
			LimbDoors.Set(LimbDoors.new(model, id, SCALE), SCALE, options.Door or 1, true)
		end
	end
	for _, item in if options.Town then {} else Rig.Solve(model) do
		local rock = string.match(item.Part.Name, "^Mass.+")
		write(list, item.Part, item.At, false, rock)
	end
	for id, grid in GridConfig.Grids do
		if hidden[id] or not (state.Open[id] or GridConfig.Mountains[id] and not grid.Pack) then
			continue
		end
		local level = if id == options.Focus then options.FocusLevel or 4 else options.Level or 3
		local carrier = model:FindFirstChild(grid.BodyPart).CFrame
		local taken = {}
		for cell, building in Grid.Owner(id, state.Buildings) do
			taken[cell] = building.Kind
		end
		local view = {
			Id = id,
			Cells = state.Land[id].Cells,
			Found = state.Land[id].Found,
			Golem = kind,
			TownId = 7,
			Taken = taken,
			Paved = options.Paved == true,
			Stands = {},
			Lower = id ~= "BackCliff3",
			Inner = { Found = {}, Heart = 3 },
			Sculpted = model.Golem:GetAttribute("Sculpted") == true,
			Meshed = Mountain.Meshed(),
			Gates = {},
		}
		for link in state.Links or {} do
			for _, place in { Grid.LinkEnds(link) } do
				if LinkConfig.Links[link].Look == "Gate" and place.Grid == id then
					table.insert(view.Gates, place.Cell)
				end
			end
		end
		for _, building in state.Buildings do
			if building.Grid == id then
				local cells = Grid.Footprint(id, building.Kind, building.Plot, building.Turn)
				local c1, r1 = Grid.At(id, cells[1])
				local c2, r2 = Grid.At(id, cells[#cells])
				table.insert(view.Stands, { C1 = c1, C2 = c2, R1 = r1, R2 = r2, Plot = building.Plot })
			end
		end
		local b = Kit.Sketch()
		local origin
		if grid.Kind == "Cave" then
			CaveLand.Draw(b, view, level)
			origin = CaveLand.Turn(id)
		else
			DeckLand.Draw(b, view, level)
			origin = CFrame.new(grid.Center)
		end
		if process.env.BREAK == id then
			local n = {}
			for _, spec in b.Specs do
				local k = string.match(tostring(spec.Key), "^%a+") or "?"
				n[k] = (n[k] or 0) + 1
			end
			local l = {}
			for k, v in n do
				table.insert(l, k .. "=" .. v)
			end
			table.sort(l)
			print("BREAK", level, table.concat(l, " "))
		end
		local handle = Kit.Build(b, id, SCALE, (carrier.Rotation + carrier.Position / SCALE) * origin, nil)
		Kit.SetNight(handle, options.Night == true)
		counts.land += #handle.Items
		counts[id] = #handle.Items
		for _, item in handle.Items do
			write(list, item.Part, item.Part.CFrame, false, id)
		end
		if options.Marks and state.Marks[id] then
			local marks = {}
			for _, cell in state.Marks[id] do
				marks[cell] = true
			end
			local m = Kit.Sketch()
			CaveLand.Marks(m, view, marks, 48)
			local d = Kit.Sketch()
			CaveLand.Digging(d, id, state.Digging.Cell, 2)
			table.remove(d.Specs, 1)
			table.move(d.Specs, 1, #d.Specs, #m.Specs + 1, m.Specs)
			local drawn = Kit.Build(m, "Marks", SCALE, (carrier.Rotation + carrier.Position / SCALE) * origin, nil)
			counts.marks = #drawn.Items
			for _, item in drawn.Items do
				write(list, item.Part, item.Part.CFrame)
			end
		end
		for _, building in state.Buildings do
			if building.Grid ~= id then
				continue
			end
			local detail = if id == options.Focus then "Full" else options.Detail or "Simple"
			local house =
				Models.Build(building.Kind, building.Level, detail, building.Id, GridConfig.Cell * SCALE, grid.Kind)
			local facing = Grid.Facing(id, building.Turn)
			local place = carrier
				* CFrame.new(Grid.Stand(id, building.Kind, building.Plot, building.Turn) * SCALE)
				* CFrame.Angles(0, math.atan2(-facing.X, -facing.Z), 0)
			for _, part in house:GetDescendants() do
				if part:IsA("BasePart") then
					counts.buildings += 1
					write(list, part, place * part.CFrame, options.Night, id)
				end
			end
		end
	end
	-- The steps from shelf to shelf, which stay on one part of the body
	for link in if options.Shelves or options.Shots then state.Links or {} else {} do
		local config = LinkConfig.Links[link]
		if not config.Own or config.Look ~= "Stairs" or not state.Open[config.A] or not state.Open[config.B] then
			continue
		end
		local a, b = Grid.LinkEnds(link)
		local part = model:FindFirstChild(GridConfig.Grids[config.A].BodyPart).CFrame
		local sketch = Kit.Sketch()
		LinkShapes.Stairs(sketch, { Grid.Place(a.Grid, a.Cell), Grid.Place(b.Grid, b.Cell) }, 1)
		for _, item in Kit.Build(sketch, link, SCALE, part.Rotation + part.Position / SCALE, nil).Items do
			write(list, item.Part, item.Part.CFrame, false, config.A)
		end
	end
	-- The links between the towns, as LinkShapes draws them (options.Links: draws them into a sketch on the torso)
	if options.Links then
		local b = Kit.Sketch()
		options.Links(b, Rig.Golem.Frames(options.Pose or Rig.Poses.Idle))
		local torso = model.UpperTorso.CFrame
		local handle = Kit.Build(b, "Links", SCALE, torso.Rotation + torso.Position / SCALE, nil)
		counts.links = #handle.Items
		for _, item in handle.Items do
			write(list, item.Part, item.Part.CFrame)
		end
	end
	-- The camera a player builds with (CityUiConfig.Views), as it opens a deck: cells DeckPixels wide in a picture 900 high
	local views = {}
	local fov = CityUiConfig.DeckFieldOfView
	for id, grid in GridConfig.Grids do
		if grid.Kind == "Deck" and not grid.Shelf and state.Open[id] then
			local middle = model:FindFirstChild(grid.BodyPart).CFrame * CFrame.new(grid.Center * SCALE)
			local view = CityUiConfig.Views[id]
			for name, pixels in { [""] = CityUiConfig.DeckPixels, Far = CityUiConfig.DeckPixels * 0.6 } do
				local far = GridConfig.Cell * SCALE / pixels * 450 / math.tan(math.rad(fov / 2))
				local yaw, pitch = math.rad(view.Yaw), math.rad(view.Pitch)
				local eye = middle.Position
					+ Vector3.new(
							math.sin(yaw) * math.cos(pitch),
							math.sin(pitch),
							-math.cos(yaw) * math.cos(pitch)
						)
						* far
				views[`build{id}{name}`] =
					{ eye = { eye.X, eye.Y, eye.Z }, look = { middle.X, middle.Y, middle.Z }, fov = fov }
			end
		end
	end
	-- What cityview.luau has seen: its cameras, and the thing in hand as City/CityRenderer.Ghost draws it
	for name, shot in if options.Shots then shots else {} do
		local carrier = model:FindFirstChild(GridConfig.Grids[shot.grid].BodyPart).CFrame
		local at = CFrame.new(table.unpack(shot.camera))
		local camera = carrier * (at.Rotation + at.Position * SCALE)
		local eye, look = camera.Position, camera.Position + camera.LookVector * 10
		local extra = {}
		local ghost = shot.ghost
		if ghost then
			local cell = GridConfig.Cell * SCALE
			local house = Models.Build(ghost.kind, 1, "Simple", 1, cell, "Deck")
			local facing = Grid.Facing(shot.grid, ghost.turn)
			local place = carrier
				* CFrame.new(Grid.Place(shot.grid, ghost.plot) * SCALE)
				* CFrame.Angles(0, math.atan2(-facing.X, -facing.Z), 0)
			local color = if ghost.good then LandStyle.Colors.Good else LandStyle.Colors.Bad
			for _, part in house:GetDescendants() do
				if part:IsA("BasePart") then
					part.Color, part.CastShadow, part.Transparency = color, false, 0.4
					write(extra, part, place * part.CFrame)
				end
			end
			local fit = CityConfig[ghost.kind].Fit
			local plate = roblox.Instance.new("Part")
			plate.Size = Vector3.new(fit.W, 0.12, fit.D) * cell
			plate.Color, plate.CastShadow, plate.Transparency = color, false, 0.35
			write(extra, plate, place * CFrame.new(0, 0.012 * SCALE, 0))
		end
		-- The shelves over the one that is planned (City/CityRenderer), and the steps down to it
		local hide, pack = {}, GridConfig.Grids[shot.grid].Pack
		if pack then
			for id, grid in GridConfig.Grids do
				if grid.Pack and grid.Pack.Part == pack.Part and grid.Pack.Level < pack.Level then
					table.insert(hide, id)
				end
			end
			for rock, data in MassMeshData[kind] do
				if string.find(rock, `^Mass{pack.Part}`) and (data.Level or 9) < pack.Level then
					table.insert(hide, rock)
				end
			end
		end
		views[name] = {
			hide = if #hide > 0 then hide else nil,
			eye = { eye.X, eye.Y, eye.Z },
			look = { look.X, look.Y, look.Z },
			fov = shot.fov,
			width = shot.width,
			height = shot.height,
			near = shot.near * SCALE,
			extra = if ghost then extra else nil,
		}
	end
	return { bright = true, parts = list, counts = counts, views = views }
end

local only = { table.unpack(process.args, 2) }
local function wanted(name)
	return #only == 0 or table.find(only, name) ~= nil
end
local function links(b, frames)
	local Shapes = Loader.Require("src/client/City/LinkShapes.luau")
	local head = frames.UpperTorso:Inverse() * frames.Head
	local function on(id, column, row)
		local place = Grid.Place(id, Grid.Cell(id, column, row))
		return if id == "Crown" then head * place else place
	end
	local Config = Loader.Require("src/shared/Config/LinkConfig.luau")
	for id, link in Config.Links do
		local from, to = on(link.A, link.ColumnA, link.RowA), on(link.B, link.ColumnB, link.RowB)
		local level = if string.find(id, "Right") then 2 else 1
		if link.Look == "Bridge" then
			Shapes.Bridge(b, from, to, level)
		else
			Shapes.Stairs(b, { from, to }, level)
		end
	end
end
local makers = {
	moat = { Level = 4, Detail = "Full", Land = Maps.Moat(1), Paved = true },
	moat3 = { Level = 3, Detail = "Full", Land = Maps.Moat(1), Paved = true },
	moat2 = { Level = 2, Detail = "Simple", Land = Maps.Moat(1) },
	moat1 = { Level = 1, Detail = "Block", Land = Maps.Moat(1) },
	moatWide = { Level = 4, Detail = "Full", Land = Maps.Moat(2), Paved = true },
	moss = { Level = 3, Detail = "Full", Moss = true, Paved = true },
	mossLow = { Level = 1, Detail = "Block", Moss = true },
	hills = { Level = 4, Detail = "Full", Moss = true, Bare = true, Paved = true },
	hills3 = { Level = 3, Detail = "Simple", Moss = true, Bare = true, Paved = true },
	hills2 = { Level = 2, Detail = "Simple", Moss = true, Bare = true, Paved = true },
	hills1 = { Level = 1, Detail = "Simple", Moss = true, Bare = true, Paved = true },
	hills0 = { Level = 0, Detail = "Simple", Moss = true, Bare = true, Paved = true },
	full = { Level = 4, Detail = "Full", Paved = true },
	-- What the player sees while building: the golem sits, the district in view is drawn best (cityview.luau)
	city = { Level = 4, Detail = "Full", Moss = true, Paved = true, Pose = Rig.Poses.Sit, Shots = true },
	night = { Level = 4, Detail = "Full", Paved = true, Night = true },
	medium = { Level = 2, Detail = "Simple" },
	low = { Level = 1, Detail = "Block" },
	clay = { Level = 3, Detail = "Simple", Kind = "Clay" },
	slate = { Level = 3, Detail = "Simple", Kind = "Slate" },
	shut = { Level = 3, Detail = "Simple", Hidden = { "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Skull" } },
	empty = { Level = 4, Land = Maps.Empty },
	linked = {
		Links = links,
		Level = 4,
		Detail = "Full",
		Moss = true,
		Paved = true,
		Hidden = { "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Skull" },
	},
	outside = {
		Level = 4,
		Detail = "Full",
		Moss = true,
		Paved = true,
		Hidden = { "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Skull" },
	},
	-- The finished kingdom with rock on every part: all shelves, and only the uppermost
	shelves = {
		Level = 4,
		Detail = "Full",
		Moss = true,
		Paved = true,
		Shelves = { LeftArm = 8, RightArm = 8, LeftLeg = 8, RightLeg = 8, Belly = 8, Head = 8, Back = 8 },
	},
	shelvesFar = { -- from afar: the least land
		Level = 0,
		Detail = "Simple",
		Moss = true,
		Paved = true,
		Shelves = { LeftArm = 8, RightArm = 8, LeftLeg = 8, RightLeg = 8, Belly = 8, Head = 8, Back = 8 },
	},
	shelf1 = {
		Level = 4,
		Detail = "Full",
		Moss = true,
		Paved = true,
		Shelves = { LeftArm = 2, RightArm = 2, LeftLeg = 2, RightLeg = 2, Belly = 2, Head = 2, Back = 2 },
	},
	marks = { Level = 4, Focus = "Chest", Marks = true },
	-- Without the golem's own stones, at rest, for art/golem/render.py
	town = { Level = 4, Detail = "Full", Moss = true, Paved = true, Town = true, Pose = Rig.Poses.Rest },
}
-- Only the scenes named after the folder, or all of them
local scenes = {}
for name, options in makers do
	if wanted(name) then
		scenes[name] = scene(options)
	end
end
fs.writeDir(out)
fs.writeFile(out .. "/scenes.json", serde.encode("json", scenes))
fs.writeFile(out .. "/meshes.json", serde.encode("json", Stage.Shapes(used)))
for name, made in scenes do
	local line = {}
	for key, count in made.counts do
		table.insert(line, `{key} {count}`)
	end
	table.sort(line)
	print(name, table.concat(line, ", "))
end
