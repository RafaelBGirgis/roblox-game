-- Pictures of a kingdom on the golem: writes scenes for page.html, drawn by land.mjs, and prints how many parts it takes.
--   lune run tests/preview/land.luau /tmp/land
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Rig = require("./golem_rig")
local Maps = require("./land_maps")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local Loader, Golem = Rig.Loader, Rig.Golem
local out = process.args[1] or "/tmp/land"
local SCALE, GROUND = 4, -15.3

local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
if GridConfig.Grids.Back.Center.Z < 1 then
	-- Until GridConfig says so: all of the back's terraces have to lie outside the golem
	GridConfig = table.clone(GridConfig)
	GridConfig.Grids = table.clone(GridConfig.Grids)
	GridConfig.Grids.Back = table.clone(GridConfig.Grids.Back)
	GridConfig.Grids.Back.Center = Vector3.new(0, 0.35, 1.19)
	Loader.Replace("src/shared/Config/GridConfig.luau", GridConfig)
	print("note: the back's Center was moved out to 1.19")
end
local Grid = Loader.Require("src/shared/Grid.luau")
local CityConfig = Loader.Require("src/shared/Config/CityConfig.luau")
local CaveLand = Loader.Require("src/client/City/CaveLand.luau")
local DeckLand = Loader.Require("src/client/City/DeckLand.luau")
local Models = Loader.Require("src/client/City/Models/init.luau")
local Kit = Loader.Require("src/client/Town/Kit.luau")

local function write(list, part, at, night)
	local c, material = part.Color, part.Material.Name
	if part:GetAttribute("Window") and night then
		c, material = roblox.Color3.fromRGB(255, 160, 70), "Neon"
	end
	table.insert(list, {
		shape = if part:IsA("WedgePart")
			then "Wedge"
			elseif part:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid"
			else part.Shape.Name,
		size = { part.Size.X, part.Size.Y, part.Size.Z },
		cf = { at:GetComponents() },
		color = { c.R, c.G, c.B },
		material = material,
		transparency = part.Transparency,
		shadow = part.CastShadow,
		heart = part.Name == "Heart" or nil,
	})
end

local function scene(options)
	local list, counts = {}, { land = 0, buildings = 0 }
	local kind = options.Kind or "Fieldstone"
	local state, problems = Maps.State(Grid, CityConfig, options.Land or Maps.Full)
	if options.Level == 4 and options.Night == nil then
		for _, problem in problems do
			print("  !", problem)
		end
	end
	state.Golem = kind
	local hidden = {}
	for _, id in options.Hidden or {} do
		hidden[id] = true
	end
	local model = Rig.Body(SCALE, options.Pose or Rig.Poses.Idle, CFrame.new(0, GROUND + 3 * SCALE, 0))
	Golem.Dress(model, SCALE, kind, 7)
	Golem.SetDoors(Golem.Doors(model.Golem), SCALE, 1)
	for id, grid in GridConfig.Grids do
		if grid.Kind == "Cave" and not hidden[id] and state.Open[id] then
			local carrier = model:FindFirstChild(grid.BodyPart)
			Golem.SetDoors(CaveLand.Doors(model.Golem, carrier, id, SCALE), SCALE, options.Door or 1)
		end
	end
	for _, item in Rig.Solve(model) do
		write(list, item.Part, item.At)
	end
	for id, grid in GridConfig.Grids do
		if hidden[id] or not state.Open[id] then
			continue
		end
		local level = if id == options.Focus then options.FocusLevel or 4 else options.Level or 3
		local carrier = model:FindFirstChild(grid.BodyPart).CFrame
		local taken = {}
		for cell, building in Grid.Owner(id, state.Buildings) do
			taken[cell] = building.Kind
		end
		local view = {
			Id = id, Cells = state.Land[id].Cells, Found = state.Land[id].Found, Golem = kind, TownId = 7, Taken = taken,
			Paved = options.Paved == true,
		}
		local b = Kit.Sketch()
		local origin
		if grid.Kind == "Cave" then
			CaveLand.Draw(b, view, level)
			origin = CaveLand.Turn(id)
		else
			DeckLand.Draw(b, view, level)
			origin = CFrame.new(grid.Center)
		end
		local handle = Kit.Build(b, id, SCALE, (carrier.Rotation + carrier.Position / SCALE) * origin, nil)
		Kit.SetNight(handle, options.Night == true)
		counts.land += #handle.Items
		counts[id] = #handle.Items
		for _, item in handle.Items do
			write(list, item.Part, item.Part.CFrame)
		end
		for _, building in state.Buildings do
			if building.Grid ~= id then
				continue
			end
			local detail = if id == options.Focus then "Full" else options.Detail or "Simple"
			local house = Models.Build(
				building.Kind, building.Level, detail, building.Id, GridConfig.Cell * SCALE, grid.Kind
			)
			local facing = Grid.Facing(id, building.Turn)
			local place = carrier
				* CFrame.new(Grid.Place(id, building.Plot) * SCALE)
				* CFrame.Angles(0, math.atan2(-facing.X, -facing.Z), 0)
			for _, part in house:GetDescendants() do
				if part:IsA("BasePart") then
					counts.buildings += 1
					write(list, part, place * part.CFrame, options.Night)
				end
			end
		end
	end
	return { parts = list, counts = counts }
end

local scenes = {
	full = scene({ Level = 4, Detail = "Full", Paved = true }),
	night = scene({ Level = 4, Detail = "Full", Paved = true, Night = true }),
	medium = scene({ Level = 2, Detail = "Simple" }),
	low = scene({ Level = 1, Detail = "Block" }),
	clay = scene({ Level = 3, Detail = "Simple", Kind = "Clay" }),
	slate = scene({ Level = 3, Detail = "Simple", Kind = "Slate" }),
	shut = scene({ Level = 3, Detail = "Simple", Hidden = { "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Skull" } }),
	empty = scene({ Level = 4, Land = {
		Chest = Maps.Full.Chest,
		LeftShoulder = { "...............", "...............", "...............", "...............", "...............", "...............",
			"...............", "...............", "...............", "...............", "...............", "...............", "...............",
			"...............", "...............", "...............", "..............." },
	} }),
}
fs.writeDir(out)
fs.writeFile(out .. "/scenes.json", serde.encode("json", scenes))
for name, made in scenes do
	local line = {}
	for key, count in made.counts do
		table.insert(line, `{key} {count}`)
	end
	table.sort(line)
	print(name, table.concat(line, ", "))
end
