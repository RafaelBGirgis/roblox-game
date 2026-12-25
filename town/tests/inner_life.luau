-- The creatures of the caves (client/City/InnerLife) on the real drawing of the caves: never in the rock, never more parts
-- than allowed, the same for the same town, nothing left behind, and cheap.
--     cd town && lune run tests/inner_life.luau [folder for a picture: scenes.json and shots.json for preview/inner.mjs]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Rig = require("./preview/golem_rig")

local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance
local Loader = Rig.Loader

local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local Grid = Loader.Require("src/shared/Grid.luau")
local Inner = Loader.Require("src/shared/Inner.luau")
local InnerStyle = Loader.Require("src/shared/Config/InnerStyle.luau")
local CaveLand = Loader.Require("src/client/City/CaveLand.luau")
local InnerLife = Loader.Require("src/client/City/InnerLife.luau")
local Kit = Loader.Require("src/client/Town/Kit.luau")

local CELL = GridConfig.Cell
local NAMES = { Moth = true, Snail = true, Fish = true }
local out = process.args[1]

local failed, passed = 0, 0
local function check(fine, message)
	if fine then
		passed += 1
	else
		failed += 1
		print("FAIL  " .. message)
	end
end

local random = 1
local function chance()
	random = (random * 1103515245 + 12345) % 2147483648
	return random / 2147483648
end

-- A cave with hollows here and there, every place found and dug, and a few houses
local function viewOf(id, townId, holes)
	local grid = GridConfig.Grids[id]
	local cells = Grid.Start(id)
	local found, taken = {}, {}
	local function dig(left, bottom, right, top, floor)
		for row = bottom, top do
			for column = left, right do
				if Grid.Within(id, column, row) then
					cells = Grid.Set(cells, Grid.Cell(id, column, row), if floor and row == bottom then "2" else "1")
				end
			end
		end
	end
	for _, spot in Inner.Spots(townId, id) do
		found[spot.Key] = true
		dig(spot.Left - 2, spot.Bottom, spot.Right + 2, spot.Top + 1, false)
	end
	for _ = 1, holes do
		local left, bottom = math.floor(chance() * grid.Columns) + 1, math.floor(chance() * grid.Rows) + 1
		dig(left, bottom, left + math.floor(chance() * 7), bottom + math.floor(chance() * 4), chance() < 0.3)
	end
	for cell = 1, #cells do
		if string.sub(cells, cell, cell) ~= "0" and chance() < 0.04 then
			taken[cell] = "Hut"
		end
	end
	return {
		Id = id,
		Cells = cells,
		Found = "",
		Golem = "Fieldstone",
		TownId = townId,
		Taken = taken,
		Paved = true,
		Inner = { Found = found, Heart = 1 },
	}
end

local function build(view, level, scale, carrier)
	local b = Kit.Sketch()
	b.Detail = level
	CaveLand.Draw(b, view, level)
	Kit.Reduce(b, level)
	local handle = Kit.Build(b, view.Id, scale, CaveLand.Turn(view.Id), carrier)
	return handle, b
end

local function creatures(handle)
	local list = {}
	for _, part in handle.Model:GetChildren() do
		if NAMES[part.Name] then
			table.insert(list, part)
		end
	end
	return list
end

-- Where a creature's part is in the cave's space, in body units: by its weld alone
local function placeOf(handle, part)
	local weld = part:FindFirstChildOfClass("Weld")
	assert(weld and weld.Part0 == handle.Root.Part and weld.Part1 == part, "not welded to the root")
	local at = handle.Root.Spec.At
	local c0 = weld.C0
	return at * (c0.Rotation + c0.Position / handle.Scale)
end

-- The rock, planks and beams that a point may not be in
local function solids(sketch)
	local list = {}
	for _, spec in sketch.Specs do
		if (spec.Shape == "Block" or spec.Shape == "Wedge") and (spec.Transparency or 0) == 0 and spec.Tag ~= "Lit" then
			table.insert(list, { Inverse = spec.At:Inverse(), Half = spec.Size / 2, Wedge = spec.Shape == "Wedge" })
		end
	end
	return list
end

local function inside(list, point)
	for _, solid in list do
		local p = solid.Inverse * point
		local h = solid.Half
		if math.abs(p.X) < h.X and math.abs(p.Y) < h.Y and math.abs(p.Z) < h.Z then
			if not solid.Wedge or p.Y / h.Y < p.Z / h.Z then
				return true
			end
		end
	end
	return false
end

local function shapeOf(view)
	local grid = GridConfig.Grids[view.Id]
	-- The face from CaveLand itself, the wall from the wall it draws
	local center = grid.Center
	local out = if grid.Faces == "Back" then -1 else 1
	local function face(y)
		local row = math.clamp(math.floor(y / CELL) + 1, 1, grid.Rows)
		local a = (CaveLand.Spot(view.Id, Grid.Cell(view.Id, 1, row)).Z - center.Z) * out
		local other = math.clamp(row + (if y / CELL - (row - 0.5) > 0 then 1 else -1), 1, grid.Rows)
		local b = (CaveLand.Spot(view.Id, Grid.Cell(view.Id, 1, other)).Z - center.Z) * out
		return math.min(a, b) -- the nearer of the two: stricter
	end
	return grid, face
end

-- Every creature's part: in a cell that is open and not built on, behind the face, before the wall, and in no solid shape
local function sound(name, handle, view, rocks, wall)
	local grid, face = shapeOf(view)
	local fine, problem = true, ""
	for _, part in creatures(handle) do
		local place = placeOf(handle, part)
		local p = place.Position
		if p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z or part.Size.X ~= part.Size.X then
			return false, `{name}: {part.Name} is nowhere (NaN)`
		end
		local size = part.Size / handle.Scale
		for corner = 0, 8 do
			local point = if corner == 8
				then p
				else place * Vector3.new(
					(if corner % 2 == 0 then -1 else 1) * size.X * 0.45,
					(if corner // 2 % 2 == 0 then -1 else 1) * size.Y * 0.45,
					(if corner // 4 == 0 then -1 else 1) * size.Z * 0.45
				)
			local column = math.floor(point.X / CELL + grid.Columns / 2) + 1
			local row = math.floor(point.Y / CELL) + 1
			local real = if grid.Faces == "Back" then grid.Columns + 1 - column else column
			if not Grid.Within(view.Id, real, row) then
				fine, problem = false, `{part.Name} outside the cave`
			else
				local cell = Grid.Cell(view.Id, real, row)
				if string.sub(view.Cells, cell, cell) == "0" then
					fine, problem = false, `{part.Name} in the rock of cell {real},{row}`
				elseif view.Taken[cell] then
					fine, problem = false, `{part.Name} in a building at {real},{row}`
				elseif point.Z < face(point.Y) or point.Z > wall then
					fine, problem = false, `{part.Name} at depth {point.Z}, outside {face(point.Y)}..{wall}`
				elseif inside(rocks, point) then
					fine, problem = false, `{part.Name} inside a shape at {real},{row} ({point})`
				end
			end
		end
	end
	return fine, `{name}: {problem}`
end

local function wallOf(view)
	local grid = GridConfig.Grids[view.Id]
	local LandStyle = Loader.Require("src/shared/Config/LandStyle.luau")
	local back = if view.Id == "Chest" then 0.36 else grid.Depth / 2 - 0.04
	return math.min(LandStyle.Rock.Wall, back - 0.02)
end

local carrier = Instance.new("Part")
carrier.CFrame = CFrame.new(3, 5, -2) * CFrame.Angles(0.3, 1, 0)

local kinds = { Moth = 0, Snail = 0, Fish = 0 }
local steps, spent = 0, 0
local pictured = false
for _, townId in { 7, 12, 4031 } do
	for _, id in Inner.Caves do
		for level = 1, 4 do
			random = townId * 31 + level
			local name = `{id} of {townId} at level {level}`
			local view = viewOf(id, townId, 14)
			local handle, sketch = build(view, level, 4, carrier)
			local rocks, wall = solids(sketch), wallOf(view)
			local own = #handle.Items
			local most = InnerStyle.Life.Most[level]
			most = if id == "Chest" then most else most // 2

			local now = townId * 3.7
			local fine, problem = true, ""
			for step = 1, if level < 3 then 4 else 150 do
				now += 1 / 11
				local began = os.clock()
				InnerLife.Step(id, handle, view, level, now)
				if step > 1 then
					spent += os.clock() - began
					steps += 1
				end
				if fine then
					fine, problem = sound(name, handle, view, rocks, wall)
				end
			end
			check(fine, problem)
			local parts = creatures(handle)
			check(#parts <= most, `{name}: {#parts} parts, {most} allowed`)
			check(#handle.Model:GetChildren() == own + #parts, `{name}: something else was added`)
			check(#handle.Items == own, `{name}: the cave's own shapes were touched`)
			if level == 4 then
				check(#parts > 0, `{name}: nobody lives here`)
			end
			if level < 3 then
				check(#parts == 0, `{name}: creatures from far away`)
			end
			for _, part in parts do
				kinds[part.Name] += 1
				check(
					not part.CanCollide
						and not part.CanQuery
						and not part.CanTouch
						and part.Massless
						and not part.Anchored,
					`{name}: {part.Name} is in the way`
				)
			end

			-- The same on another screen
			local twin = build(view, level, 4, carrier)
			InnerLife.Step(id, twin, view, level, now)
			local same = #creatures(twin) == #parts
			for index, part in creatures(twin) do
				local other = parts[index]
				same = same
					and other ~= nil
					and other.Name == part.Name
					and (placeOf(twin, part).Position - placeOf(handle, other).Position).Magnitude < 1e-5
			end
			check(same, `{name}: differs between two screens`)
			InnerLife.Drop(twin)
			Kit.Destroy(twin)

			-- A golem that grows
			local before = {}
			for index, part in parts do
				before[index] = part.Size
			end
			Kit.SetScale(handle, 6)
			InnerLife.Step(id, handle, view, level, now)
			fine, problem = sound(name .. " grown", handle, view, rocks, wall)
			check(fine, problem)
			for index, part in parts do
				check(
					(part.Size - before[index] * 1.5).Magnitude < 1e-3,
					`{name}: {part.Name} did not grow: {before[index]} to {part.Size}`
				)
			end

			if out and not pictured and id == "Chest" and level == 4 then
				pictured = true
				local list = {}
				local function write(part, cf)
					local c = part.Color
					table.insert(list, {
						shape = if part:IsA("WedgePart")
							then "Wedge"
							elseif part:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid"
							else part.Shape.Name,
						size = { part.Size.X, part.Size.Y, part.Size.Z },
						cf = { cf:GetComponents() },
						color = { c.R, c.G, c.B },
						material = part.Material.Name,
						transparency = part.Transparency,
						shadow = part.CastShadow,
					})
				end
				local scale = handle.Scale
				for _, item in handle.Items do
					local at = item.Spec.At
					write(item.Part, at.Rotation + at.Position * scale)
				end
				local shots = {}
				local high = 40 * CELL * scale
				shots.Life = {
					"Life",
					{ inside = true, eye = { 0, high * 0.62, -high * 2.1 }, look = { 0, high / 2, 0 }, fov = 32 },
				}
				local seen = {}
				for _, part in parts do
					local place = placeOf(handle, part)
					write(part, place.Rotation + place.Position * scale)
					if not seen[part.Name] then
						seen[part.Name] = true
						local p = place.Position * scale
						shots[`Life_{part.Name}`] = {
							"Life",
							{ inside = true, eye = { p.X + 0.3, p.Y + 0.35, -2.6 }, look = { p.X, p.Y, 0 }, fov = 20 },
						}
					end
				end
				fs.writeDir(out)
				fs.writeFile(out .. "/scenes.json", serde.encode("json", { Life = { parts = list } }))
				fs.writeFile(out .. "/shots.json", serde.encode("json", shots))
			end

			-- Everything filled in again but the first hollows: whoever lived elsewhere moves
			local less = table.clone(view)
			local cells = Grid.Start(id)
			for _, spot in Inner.Spots(townId, id) do
				for _, cell in spot.Cells do
					cells = Grid.Set(cells, cell, "1")
				end
			end
			less.Cells, less.Taken = cells, {}
			local lessHandle, lessSketch = build(less, level, 6, carrier)
			Kit.Destroy(lessHandle)
			InnerLife.Step(id, handle, less, level, now)
			fine, problem = sound(name .. " filled in", handle, less, solids(lessSketch), wall)
			check(fine, problem)
			check(#creatures(handle) <= most, `{name}: too many parts after filling in`)

			-- Seen from farther away, then taken down
			InnerLife.Step(id, handle, less, 2, now)
			check(#creatures(handle) == 0, `{name}: creatures stay when the cave is far away`)
			InnerLife.Step(id, handle, view, level, now)
			InnerLife.Drop(handle)
			check(#creatures(handle) == 0, `{name}: parts left after Drop`)
			check(#handle.Model:GetChildren() == own, `{name}: the model is not as it was`)
			InnerLife.Drop(handle) -- twice does no harm
			Kit.Destroy(handle)
		end
	end
end

check(kinds.Moth > 0 and kinds.Snail > 0 and kinds.Fish > 0, `some kind never shows: {serde.encode("json", kinds)}`)
local each = spent / math.max(steps, 1) * 1e6
print(`{each // 0.1 / 10} microseconds a step for one cave ({steps} steps), in Lune; the checks are not counted`)
check(each < 200, `a step takes {each} microseconds`)
print(`moths {kinds.Moth}, snails {kinds.Snail}, fish {kinds.Fish} (parts)`)
print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
