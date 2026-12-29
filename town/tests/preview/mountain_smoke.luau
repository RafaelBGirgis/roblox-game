-- The mountains of shoulders and crown (art/land/mountains.py, client/City/Mountain): the packed meshes still match the
-- slope the game walks and builds on (Grid.Rise), nothing sticks out past a deck's rim, and lanes, streams and houses lie
-- on it, with the meshes and without. When this fails after a change to GridConfig, make the meshes again:
--   lune run tests/preview/heights_dump.luau /tmp/heights.json && python3 art/land/mountains.py /tmp/heights.json
--   lune run tests/preview/mountain_smoke.luau
local roblox = require("@lune/roblox")
local Stage = require("./mesh_stage")
Stage.Install(require("../roblox_loader"))
local Rig = require("./golem_rig")
local Maps = require("./land_maps")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local Loader = Rig.Loader
local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local Data = Loader.Require("src/shared/Config/LandMeshData.luau")
local CityConfig = Loader.Require("src/shared/Config/CityConfig.luau")
local Grid = Loader.Require("src/shared/Grid.luau")
local DeckLand = Loader.Require("src/client/City/DeckLand.luau")
local Kit = Loader.Require("src/client/Town/Kit.luau")

local CELL, PAST, NEAR = GridConfig.Cell, 0.3, 0.003
local DECKS = { "LeftShoulder", "RightShoulder", "Crown", "Back" }

-- How far a place lies outside the deck; less than 0 inside
local function past(id, x, z)
	local grid = GridConfig.Grids[id]
	local w, d = grid.Columns * CELL / 2, grid.Rows * CELL / 2
	if id == "Crown" then
		return math.sqrt(x * x + z * z) - w
	end
	local dx, dz = math.max(math.abs(x) - w, 0), math.max(math.abs(z) - d, 0)
	return math.sqrt(dx * dx + dz * dz)
end
local function cellsAt(id, x, z)
	local grid = GridConfig.Grids[id]
	return x / CELL + (grid.Columns + 1) / 2, z / CELL + (grid.Rows + 1) / 2
end
local function isLand(id, column, row)
	local grid = GridConfig.Grids[id]
	return column >= 1
		and column <= grid.Columns
		and row >= 1
		and row <= grid.Rows
		and string.sub(Grid.Start(id), Grid.Cell(id, column, row), Grid.Cell(id, column, row)) ~= "x"
end

-- The meshes ---------------------------------------------------------------------------------------------------------

local points = {}
for _, id in DECKS do
	local mesh, data = Stage.Read("LandMountains", id), Data[id]
	assert(#mesh.Triangles >= 2000 and #mesh.Triangles <= 4000, `{id}: {#mesh.Triangles} triangles`)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	local out, list = 0, {}
	for index, point in mesh.Points do
		low, high = low:Min(point), high:Max(point)
		list[index] = point + data.At
		out = math.max(out, past(id, list[index].X, list[index].Z))
	end
	points[id] = list
	assert((high - low - data.Size).Magnitude < 1e-3, `{id}: LandMeshData has another size`)
	assert((high + low).Magnitude < 1e-3, `{id}: not in the middle`)
	assert(out <= PAST, `{id}: {out} beyond the rim`)
	-- The drawn ground over every cell, at its middle and between it and the next ones: looked up in the triangles
	local boxes = {}
	for _, triangle in mesh.Triangles do
		local a, b, c = list[triangle[1]], list[triangle[2]], list[triangle[3]]
		local area = (b.X - a.X) * (c.Z - a.Z) - (b.Z - a.Z) * (c.X - a.X)
		if math.abs(area) > 1e-9 then
			local c1, r1 = cellsAt(id, math.min(a.X, b.X, c.X), math.min(a.Z, b.Z, c.Z))
			local c2, r2 = cellsAt(id, math.max(a.X, b.X, c.X), math.max(a.Z, b.Z, c.Z))
			for column = math.floor(c1), math.ceil(c2) do
				for row = math.floor(r1), math.ceil(r2) do
					local key = row * 1000 + column
					boxes[key] = boxes[key] or {}
					table.insert(boxes[key], { a, b, c, area })
				end
			end
		end
	end
	local grid = GridConfig.Grids[id]
	local off, looks = 0, 0
	for row = 1, grid.Rows do
		for column = 1, grid.Columns do
			for _, by in { { 0, 0 }, { 0.5, 0 }, { 0, 0.5 }, { 0.5, 0.5 }, { 0.25, 0.75 } } do
				local whole = isLand(id, column, row)
					and (by[1] == 0 or isLand(id, column + 1, row))
					and (by[2] == 0 or isLand(id, column, row + 1))
					and (by[1] == 0 or by[2] == 0 or isLand(id, column + 1, row + 1))
				if not whole then
					continue
				end
				local x, z =
					(column + by[1] - (grid.Columns + 1) / 2) * CELL, (row + by[2] - (grid.Rows + 1) / 2) * CELL
				local top = -math.huge
				for _, t in boxes[row * 1000 + column] or {} do
					local a, b, c, area = t[1], t[2], t[3], t[4]
					local u = ((x - a.X) * (c.Z - a.Z) - (z - a.Z) * (c.X - a.X)) / area
					local v = ((b.X - a.X) * (z - a.Z) - (b.Z - a.Z) * (x - a.X)) / area
					if u > -1e-4 and v > -1e-4 and u + v < 1 + 1e-4 then
						top = math.max(top, a.Y + (b.Y - a.Y) * u + (c.Y - a.Y) * v)
					end
				end
				looks += 1
				off = math.max(off, math.abs(top - Grid.Rise(id, column + by[1], row + by[2])))
			end
		end
	end
	assert(off <= NEAR, `{id}: the drawn ground is {off} off Grid.Rise: run art/land/mountains.py again`)
	print(
		string.format(
			"%s: %d triangles, %.3f past the rim, ground within %.4f of Grid.Rise at %d places",
			id,
			#mesh.Triangles,
			out,
			off,
			looks
		)
	)
end
-- The right one is the left one in a mirror
local left = {}
for _, point in points.LeftShoulder do
	left[string.format("%.2f %.2f %.2f", -point.X, point.Y, point.Z):gsub("%-0%.00", "0.00")] = true
end
local missing = 0
for _, point in points.RightShoulder do
	missing += if left[string.format("%.2f %.2f %.2f", point.X, point.Y, point.Z):gsub("%-0%.00", "0.00")] then 0 else 1
end
assert(missing < #points.RightShoulder * 0.01, `{missing} corners of the right shoulder are not the left one's`)

-- What is drawn ------------------------------------------------------------------------------------------------------

local function draw(state, id, level, meshed)
	local view = {
		Id = id,
		Cells = state.Land[id].Cells,
		Found = state.Land[id].Found,
		Golem = "Fieldstone",
		TownId = 7,
		Taken = {},
		Paved = false,
		Stands = {},
		Sculpted = true,
		Meshed = meshed,
	}
	for cell, building in Grid.Owner(id, state.Buildings) do
		view.Taken[cell] = building.Kind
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
	DeckLand.Draw(b, view, level)
	return b.Specs
end

local LANDS = {
	{ "full kingdom", Maps.State(Grid, CityConfig, Maps.Full) },
	{ "moat", Maps.State(Grid, CityConfig, Maps.Moat(1)) },
	{ "broad moat", Maps.State(Grid, CityConfig, Maps.Moat(2)) },
}
for _, land in LANDS do
	local name, state = land[1], land[2]
	for _, meshed in { true, false } do
		for _, id in DECKS do
			local counts = {}
			for level = 0, 4 do
				local number = 0
				for _, spec in draw(state, id, level, meshed) do
					if spec.Level > math.max(level, 1) or (spec.Until and spec.Until < level) then
						continue
					end
					number += 1
					local kind = string.match(spec.Key or "", "^%a+") or "?"
					local at, half = spec.At, spec.Size / 2
					local label = `{name}, {id}, level {level}, meshed {meshed}: {kind} ({spec.Shape})`
					-- Nothing past the rim: round things by their sides, everything else by its corners
					if spec.Shape ~= id then
						for x = -1, 1, 2 do
							for y = -1, 1, 2 do
								for z = -1, 1, 2 do
									local round = spec.Shape == "Ball" or spec.Shape == "Ellipsoid"
									local shrink = if round then 0.58 elseif spec.Shape == "Cylinder" then 0.708 else 1
									local corner = at * (half * Vector3.new(x, y, z) * shrink)
									local far = past(id, corner.X, corner.Z)
									assert(far <= PAST, `{label} is {far} past the rim`)
								end
							end
						end
					end
					-- Lanes and water lie on the slope: their top over the ground at both ends, neither sunk nor in the air
					if kind == "p" or kind == "w" then
						for z = -0.45, 0.46, 0.45 do
							local top = at * Vector3.new(0, half.Y, z * spec.Size.Z)
							local column, row = cellsAt(id, top.X, top.Z)
							local over = top.Y - Grid.Rise(id, column, row)
							local most = if level >= 3 then 0.03 else 0.075
							assert(over > -0.004 and over < most, `{label}: {over} over the ground`)
						end
					end
				end
				counts[level + 1] = number
			end
			print(
				string.format(
					"%-13s %-13s %s parts at levels 0-4: %s",
					name,
					id,
					if meshed then "mesh" else "none",
					table.concat(counts, " ")
				)
			)
		end
	end
end
-- Without the meshes: the slabs together are the ground as well, close by
for _, id in DECKS do
	local grid, slabs = GridConfig.Grids[id], {}
	for _, spec in draw(LANDS[2][2], id, 4, false) do
		if string.find(spec.Key or "", "^slabs") then
			table.insert(slabs, spec)
		end
	end
	local over, under = -math.huge, math.huge
	for cell = 1, Grid.Count(id) do
		local column, row = Grid.At(id, cell)
		if not isLand(id, column, row) then
			continue
		end
		local x, z = (column - (grid.Columns + 1) / 2) * CELL, (row - (grid.Rows + 1) / 2) * CELL
		local top = -math.huge
		for _, spec in slabs do
			local up = spec.At.UpVector
			local from = spec.At.Position + up * (spec.Size.Y / 2)
			local y = from.Y - ((x - from.X) * up.X + (z - from.Z) * up.Z) / up.Y
			local here = spec.At:Inverse() * Vector3.new(x, y, z)
			if math.abs(here.X) <= spec.Size.X / 2 and math.abs(here.Z) <= spec.Size.Z / 2 then
				top = math.max(top, y)
			end
		end
		local off = top - Grid.Rise(id, column, row)
		over, under = math.max(over, off), math.min(under, off)
	end
	print(string.format("%s without its mesh: %d slabs, %.3f to %.3f over the slope", id, #slabs, under, over))
	-- Two slabs that lean apart overlap by up to half a cell where a spur bends
	assert(under > -0.02 and over < 0.025, `{id}: the slabs are not the ground`)
end
-- His own rock, for every kind: nowhere above the ground of a town, and all round the rim as high as the meadow there, so
-- that no edge of the land lies on top of him
local Bodies = Loader.Require("src/shared/Config/GolemMeshData/init.luau")
local Frames = { UpperTorso = { "LeftShoulder", "RightShoulder", "Back" }, Head = { "Crown" } }
for kind, body in Bodies do
	for part, decks in Frames do
		local mesh = Stage.Read(`Golem{kind}`, part)
		for _, id in decks do
			local center = GridConfig.Grids[id].Center
			local poke, around, met = 0, {}, 0
			for _, point in mesh.Points do
				local at = point + body[part].At
				local x, z = at.X - center.X, at.Z - center.Z
				local column, row = cellsAt(id, x, z)
				local inside = isLand(id, math.round(column), math.round(row))
				local gap = Grid.Ground(id, at.X, at.Z) - at.Y
				if inside then
					if gap < 0.5 then
						poke = math.max(poke, -gap)
					end
				elseif math.abs(gap) < 0.12 then
					-- Which way from the middle of the deck, in 48 parts
					local way = math.floor((math.atan2(z, x) / math.pi + 1) * 24) % 48
					local out = past(id, x, z)
					if out < 0.2 or id == "Back" then
						around[way] = true
					end
				end
			end
			for _ in around do
				met += 1
			end
			print(string.format("%s %s: rock %.3f over the ground, meets it on %d of 48 sides", kind, id, poke, met))
			assert(poke < 0.015, `{kind}: rock comes through the ground of {id}`)
			-- A big flat stone may have no corner of its mesh on a side
			assert(met >= 36, `{kind}: the land of {id} lies on top of him`)
		end
	end
end
print("mountain_smoke: all good")
