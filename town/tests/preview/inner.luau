-- Pictures of the caves with their rock, hints and hidden places: writes scenes for page.html, drawn by inner.mjs.
--   lune run tests/preview/inner.luau /tmp/inner [townId]
-- "found": every place dug out. "hints": a hollow beside each place, nothing found. "part": one cell of each place dug.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Rig = require("./golem_rig")
local Maps = require("./land_maps")

local CFrame = roblox.CFrame
local Loader = Rig.Loader
local out = process.args[1] or "/tmp/inner"
local townId = tonumber(process.args[2]) or 7
local SCALE = 4

local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local Grid = Loader.Require("src/shared/Grid.luau")
local CityConfig = Loader.Require("src/shared/Config/CityConfig.luau")
local Inner = Loader.Require("src/shared/Inner.luau")
local CaveLand = Loader.Require("src/client/City/CaveLand.luau")
local Kit = Loader.Require("src/client/Town/Kit.luau")

local scenes, shots = {}, {}

local function write(list, part)
	local c = part.Color
	table.insert(list, {
		shape = if part:GetAttribute("Rock")
			then part:GetAttribute("Rock")
			elseif part:IsA("WedgePart") then "Wedge"
			elseif part:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid"
			else part.Shape.Name,
		size = { part.Size.X, part.Size.Y, part.Size.Z },
		cf = { part.CFrame:GetComponents() },
		color = { c.R, c.G, c.B },
		material = part.Material.Name,
		transparency = part.Transparency,
		shadow = part.CastShadow,
	})
end

-- One cave by itself, upright with its opening towards -Z
local function cave(name, id, mode, level, golem, heart)
	local state = Maps.State(Grid, CityConfig, { Chest = Maps.Empty.Chest }, townId)
	local grid = GridConfig.Grids[id]
	local cells = Grid.Start(id)
	local found = {}
	for _, spot in Inner.Spots(townId, id) do
		if mode == "hints" then
			for column = spot.Left - 1, spot.Right + 1 do
				local row = spot.Bottom - 1
				if Grid.Within(id, column, row) then
					cells = Grid.Set(cells, Grid.Cell(id, column, row), "1")
				end
			end
		else
			found[spot.Key] = true
			for index, cell in spot.Cells do
				if mode == "found" or index == 1 or spot.Id == "OldChamber" then
					cells = Grid.Set(cells, cell, "1")
				end
			end
		end
	end
	local b = Kit.Sketch()
	CaveLand.Draw(b, {
		Id = id,
		Cells = cells,
		Found = "",
		Golem = golem or "Fieldstone",
		TownId = state.TownId,
		Taken = {},
		Paved = true,
		Inner = { Found = found, Heart = heart or 0 },
	}, level)
	local handle = Kit.Build(b, id, SCALE, CFrame.identity, nil)
	local list = {}
	for _, item in handle.Items do
		assert(item.Part.CFrame.X == item.Part.CFrame.X, `{name}: {item.Spec.Key} went nowhere`)
		write(list, item.Part)
	end
	if id == "Chest" then
		-- The golem's own heart
		local ball = roblox.Instance.new("Part")
		ball.Size = roblox.Vector3.one * 0.23 * SCALE
		ball.CFrame = CFrame.new(0, 1.46 * SCALE, 0.26 * SCALE) * CFrame.Angles(math.rad(45), 0, math.rad(35.3))
		ball.Color = Rig.Loader.Require("src/shared/Config/GolemConfig.luau").Kinds[golem or "Fieldstone"].Glow
		ball.Material = roblox.Enum.Material.Neon
		write(list, ball)
	end
	scenes[name] = { parts = list }
	local wide, high = grid.Columns * GridConfig.Cell * SCALE, grid.Rows * GridConfig.Cell * SCALE
	shots[name] =
		{ name, { inside = true, eye = { 0, high * 0.62, -high * 2.1 }, look = { 0, high / 2, 0 }, fov = 32 } }
	if mode == "found" and level == 4 and golem == nil then
		-- Each kind of place from close by
		for _, spot in Inner.Spots(townId, id) do
			local column = (spot.Left + spot.Right) / 2
			column = if grid.Faces == "Back" then grid.Columns + 1 - column else column
			local x = (column - (grid.Columns + 1) / 2) * GridConfig.Cell * SCALE
			local y = (spot.Bottom + spot.Top - 1) / 2 * GridConfig.Cell * SCALE
			local close = `{spot.Id}_{id}`
			if shots[close] == nil then
				shots[close] =
					{ name, { inside = true, eye = { x + 0.4, y + 0.5, -3.6 }, look = { x, y, 0 }, fov = 26 } }
			end
		end
	end
	print(`{name}: {#handle.Items} parts`)
	return wide
end

for _, id in Inner.Caves do
	cave(`{id}_found`, id, "found", 4, nil, 3)
	cave(`{id}_hints`, id, "hints", 4)
end
cave("Chest_part", "Chest", "part", 4, nil, 0)
cave("Chest_medium", "Chest", "found", 3, "Clay", 1)
cave("Chest_low", "Chest", "found", 2, "Slate", 5)
cave("Chest_far", "Chest", "found", 1, "Fieldstone", 5)
fs.writeDir(out)
fs.writeFile(out .. "/scenes.json", serde.encode("json", scenes))
fs.writeFile(out .. "/shots.json", serde.encode("json", shots))
