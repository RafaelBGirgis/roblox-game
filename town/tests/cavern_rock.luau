-- The rock around a cavern's floor (client/City/CavernLand) is closed: a wall stands before every cell of rock that touches
-- floor, at every level of detail; no wall stands on floor further than its foot; and the meshes take the place of what
-- stands in for them. Runs whatever GridConfig.Caverns says. Run from the town folder: lune run tests/cavern_rock.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Loader = require("./roblox_loader")

Loader.Caverns(true)
local shared = Loader.Environment.game:GetService("ReplicatedStorage").Shared
Loader.Environment.game = {
	GetService = function(_, name)
		return if name == "ReplicatedStorage"
			then {
				Shared = shared,
				WaitForChild = function()
					return shared
				end,
			}
			else {}
	end,
}
-- The meshes: none at first, then all at once
local there, waiting = false, {}
Loader.Replace("src/shared/Meshes.luau", {
	Get = function(_, name)
		if not there then
			return nil
		end
		local mesh = roblox.Instance.new("MeshPart")
		mesh.Name = name
		return mesh
	end,
	When = function(_, callback)
		table.insert(waiting, callback)
	end,
})

local CavernLand = Loader.Require("src/client/City/CavernLand.luau")
local CavernStyle = Loader.Require("src/shared/Config/CavernStyle.luau")
local City = require("./preview/cavern_city")
local GolemConfig = Loader.Require("src/shared/Config/GolemConfig.luau")
local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local CarveConfig = Loader.Require("src/shared/Config/CarveConfig.luau")
local Kit = Loader.Require("src/client/Town/Kit.luau")
local MeshConfig = Loader.Require("src/shared/Config/MeshConfig.luau")

local CELL = GridConfig.Cell
local COLUMNS, ROWS = 48, 44
local failures = 0
local function check(name, ok, detail)
	print(`{if ok then "ok   " else "FAIL "} {name}{if detail then ": " .. detail else ""}`)
	failures += if ok then 0 else 1
end

local function cavern(cells, town)
	return {
		Id = "Chest",
		Columns = COLUMNS,
		Rows = ROWS,
		Cells = cells,
		TownId = town,
		Kind = GolemConfig.Kinds.Fieldstone,
		Taken = {},
		Rock = function()
			return "Greystone", 1
		end,
		Mouths = { 24 },
	}
end
local function made(dug)
	local cells = {}
	for row = 1, ROWS do
		for column = 1, COLUMNS do
			table.insert(cells, if (column == 24 and row < 22) or dug(column, row) then "." else "0")
		end
	end
	return table.concat(cells)
end

local WALLS = { Cliff1 = true, Cliff2 = true, Cliff3 = true, Nose = true }
local CASES = {
	{ "the city of the pictures", City.Cells(COLUMNS, ROWS, GridConfig.Heart) },
	{
		"a ragged half",
		made(function(column, row)
			local edge = 24 + 5 * math.sin(row * 0.7) + 3 * math.sin(row * 1.9 + 1)
			return column < edge and not (column % 11 == 5 and row % 9 == 4)
		end),
	},
	{
		"holes and pillars",
		made(function(column, row)
			return Kit.Hash(column * 3.1 + row * 57.7) > 0.45
		end),
	},
	{
		"one cell",
		made(function()
			return false
		end),
	},
}

for _, case in CASES do
	local cells = case[2]
	local function open(column, row)
		if column < 1 or column > COLUMNS or row < 1 or row > ROWS then
			return column == 24 and row < 1 and row >= 1 - CavernStyle.Mouth.Long
		end
		return string.sub(cells, (row - 1) * COLUMNS + column, (row - 1) * COLUMNS + column) ~= "0"
	end
	for level = 1, 4 do
		local bare, worst, edges, buried = 0, "", 0, 0
		for town = 1, 3 do
			local b = Kit.Sketch()
			CavernLand.Sketch(b, cavern(cells, town * 1571), level)
			local walls, balls = {}, {}
			for _, spec in b.Specs do
				-- What hangs from the roof higher than the lowest ceiling's edge stands on no floor
				local hangs = spec.At.Position.Y - spec.Size.Y / 2 > (CarveConfig.Ceilings[1] - 1.5) * CELL
				if WALLS[spec.Shape] and not hangs then
					table.insert(walls, spec)
				end
			end
			-- Is a place, in cells, in a wall: `deep` cells or more behind the line where rock and floor meet, `less` cells
			-- from its ends and its back?
			local function within(column, row, deep, less)
				local x, z = (column - (COLUMNS + 1) / 2) * CELL, (row - (ROWS + 1) / 2) * CELL
				for _, spec in walls do
					-- Quickly past what is far away
					local ball = balls[spec]
					if ball == nil then
						ball = { spec.At.Position.X, spec.At.Position.Z, (spec.Size.Magnitude / 2 + CELL) ^ 2 }
						balls[spec] = ball
					end
					if (x - ball[1]) ^ 2 + (z - ball[2]) ^ 2 > ball[3] then
						continue
					end
					local at = spec.At:PointToObjectSpace(roblox.Vector3.new(x, spec.At.Position.Y, z))
					if spec.Shape == "Nose" then
						-- A round pier
						if at.X ^ 2 + at.Z ^ 2 <= (spec.Size.X / 2 - less * CELL) ^ 2 then
							return true, spec
						end
						continue
					end
					local wall = CavernStyle.Mesh.Wall
					local foot = wall.Front / (wall.Front + wall.Back) * spec.Size.Z / CELL
					if
						math.abs(at.X) <= spec.Size.X / 2 - less * CELL
						and at.Z >= -spec.Size.Z / 2 + (foot + deep) * CELL
						and at.Z <= spec.Size.Z / 2 - less * CELL
					then
						return true, spec
					end
				end
				return false
			end
			for row = 1, ROWS do
				for column = 1, COLUMNS do
					if open(column, row) then
						if level >= 3 and case[1] ~= "holes and pillars" and within(column, row, 0.4, 0.4) then
							buried += 1
							if process.env.TELL then
								local _, spec = within(column, row, 0.4, 0.4)
								print("buried", town, column, row, spec.Key, spec.Shape, spec.Size / CELL)
							end
						end
						continue
					end
					for _, side in { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } } do
						if open(column + side[1], row + side[2]) then
							edges += 1
							if not within(column, row, -0.5, -0.1) then
								bare += 1
								if process.env.TELL then
									print("bare", town, column, row, side[1], side[2])
								end
								worst = `column {column}, row {row}, town {town}`
							end
						end
					end
				end
			end
		end
		check(`{case[1]}, level {level}: a wall before all rock`, bare == 0, `{bare} of {edges} open {worst}`)
		check(`{case[1]}, level {level}: no floor deep under a wall`, buried == 0, `{buried} cells`)
	end
end

-- The same for what is dug freely, nook by nook (CARVING.md), as the renderer draws it: along the whole line of Carve.Outline
-- a wall behind it and none far before it; a roof over all open floor, and never lower than its level says
local Carve = Loader.Require("src/shared/Carve.luau")
do
	local V3 = roblox.Vector3
	local function drawn(town, rock)
		local cells = Carve.Cells("Chest", rock, string.rep("0", COLUMNS * ROWS))
		local b = Kit.Sketch()
		CavernLand.Draw(
			b,
			{ Id = "Chest", Cells = cells, Rock = rock, Found = "", TownId = town, Taken = {}, Paved = false },
			4,
			nil
		)
		return b
	end
	-- A point in columns and rows from the grid's corner, `high` cells over the floor, as a part has it: from -1 to 1
	local FAR = V3.new(9, 9, 9)
	local around = {} -- a quick answer for what is far away
	local function inside(spec, x, y, high)
		local ball = around[spec]
		if ball == nil then
			local middle = spec.At.Position / CELL
			ball = { middle.X + COLUMNS / 2, middle.Z + ROWS / 2, (spec.Size.Magnitude / 2 / CELL + 0.5) ^ 2 }
			around[spec] = ball
		end
		if (x - ball[1]) ^ 2 + (y - ball[2]) ^ 2 > ball[3] then
			return FAR
		end
		local at = spec.At:PointToObjectSpace(V3.new((x - COLUMNS / 2) * CELL, high * CELL, (y - ROWS / 2) * CELL))
		return at / (spec.Size / 2)
	end
	local function free(seed)
		-- Strokes of the brush all over the rock, some of them raised again
		local rock = Carve.Start("Chest")
		for stroke = 1, 26 do
			local function dice(i)
				return Kit.Hash(seed * 7.7 + stroke * 3.3 + i)
			end
			local from = roblox.Vector2.new(4 + dice(1) * 40, 4 + dice(2) * 36)
			local to = from + roblox.Vector2.new(dice(3) * 16 - 8, dice(4) * 16 - 8)
			local nooks = Carve.Stroke("Chest", { from, to }, 1 + math.floor(dice(5) * #CarveConfig.Radius))
			local level = 1 + math.floor(dice(6) * 4)
			rock = Carve.Set(rock, nooks, level)
		end
		return rock
	end
	local city = select(2, City.Land(COLUMNS, ROWS, GridConfig.Heart))
	for _, case in
		{
			{ "a new golem", Carve.Start("Chest") },
			{ "the city, freely carved", city },
			{ "strokes all over", free(1) },
			{ "other strokes", free(2) },
		}
	do
		local rock = case[2]
		check(`{case[1]}: the rules know this rock`, Carve.Valid("Chest", rock))
		for town = 1, 4 do
			local b = drawn(if town == 1 then 4711 else town * 1571, rock)
			local walls, roofs = {}, {}
			for _, spec in b.Specs do
				local overhead = string.sub(spec.Key or "", 1, 1) == "v"
				if overhead and spec.Tag == "Roof" and spec.Shape ~= "Spire" and spec.Shape ~= "Block" then
					table.insert(roofs, spec)
				elseif not overhead and WALLS[spec.Shape] then
					table.insert(walls, spec)
				end
			end
			local bare, places, deep, first = 0, 0, 0, ""
			for _, line in Carve.Outline("Chest", rock) do
				for index, from in line.Points do
					local to = line.Points[index % #line.Points + 1]
					local along = to - from
					local steps = math.max(1, math.ceil(along.Magnitude / 0.4))
					for step = 0, steps - 1 do
						local on = from:Lerp(to, (step + 0.5) / steps)
						-- Where the way out goes on under the edge it is dark
						if on.X < 0 or on.X > COLUMNS or on.Y < 0 or on.Y > ROWS then
							continue
						end
						local right = roblox.Vector2.new(-along.Y, along.X).Unit
						local behind = on - right * 0.3
						places += 1
						local held = false
						for _, spec in walls do
							-- At a thin tip the wall may stand a little further back
							for _, back in { 0.3, 0.6 } do
								local at = inside(spec, on.X - right.X * back, on.Y - right.Y * back, 1.5)
								held = held or math.max(math.abs(at.X), math.abs(at.Z)) <= 1.02
							end
						end
						if not held and not Carve.Inside("Chest", rock, behind.X, behind.Y) then
							bare += 1
							if process.env.TELL then
								print("bare", on, behind)
							end
							first = string.format("%.1f, %.1f", on.X, on.Y)
						end
					end
				end
			end
			-- As above for cells: 0.4 cells or more behind the line where rock and floor meet, and as far from a wall's ends
			for cell = 1, COLUMNS * ROWS do
				if Carve.CeilingAt("Chest", rock, cell) == 0 then
					continue
				end
				local x, y = (cell - 1) % COLUMNS + 0.5, (cell - 1) // COLUMNS + 0.5
				for _, spec in walls do
					local at = inside(spec, x, y, spec.At.Position.Y / CELL)
					local half = spec.Size / 2 / CELL
					local covers
					if spec.Shape == "Nose" then
						covers = (at.X * half.X) ^ 2 + (at.Z * half.Z) ^ 2 <= (math.min(half.X, half.Z) - 0.4) ^ 2
					else
						local foot = CavernStyle.Mesh.Wall
						local line = foot.Front / (foot.Front + foot.Back) * 2 * half.Z - half.Z
						covers = math.abs(at.X) * half.X <= half.X - 0.4
							and at.Z * half.Z >= line + 0.4
							and at.Z * half.Z <= half.Z - 0.4
					end
					if covers then
						deep += 1
						if process.env.TELL then
							print("deep", x, y, spec.Key, spec.Shape, half * 2)
						end
					end
				end
			end
			check(`{case[1]}, town {town}: a wall all along the line`, bare == 0, `{bare} of {places} open {first}`)
			check(`{case[1]}, town {town}: no floor deep under a wall`, deep == 0, `{deep} cells`)
			local under, low, all = 0, 0, 0
			for nook = 1, #rock do
				local level = Carve.LevelAt(rock, nook)
				if level == 0 then
					continue
				end
				all += 1
				local x, y = Carve.Middle("Chest", nook)
				local ceiling = CarveConfig.Ceilings[level]
				local covered = false
				for _, spec in roofs do
					local at = inside(spec, x, y, spec.At.Position.Y / CELL)
					if math.abs(at.X) <= 1 and math.abs(at.Z) <= 1 then
						covered = true
						-- Plates bulge down half a cell. Rock that belongs to a wall or a step may stand out over the line.
						if string.match(spec.Shape, "^Roof") and spec.At.Position.Y / CELL < ceiling - 1 then
							local reach = (math.abs(at.X) ^ 3 + math.abs(at.Z) ^ 3) ^ (1 / 3)
							local over = (1 - reach) * spec.Size.X / 2 > 0.75 * CELL
							low += if over then 1 else 0
							if over and process.env.TELL then
								print(
									"low",
									x,
									y,
									level,
									spec.Key,
									spec.At.Position / CELL,
									spec.Size / CELL,
									at,
									reach
								)
							end
						end
					end
				end
				under += if covered then 0 else 1
			end
			check(`{case[1]}, town {town}: a roof over all floor`, under == 0, `{under} of {all} nooks bare`)
			check(`{case[1]}, town {town}: no roof lower than it should be`, low == 0, `{low} nooks`)
		end
	end
end

-- What stands in goes when the meshes come, in place and on welds of its own
do
	local body = roblox.Instance.new("Part")
	body.CFrame = roblox.CFrame.new(10, 20, 30)
	local b = Kit.Sketch()
	b.Detail = 4
	CavernLand.Sketch(b, cavern(CASES[1][2], 4711), 4)
	local handle = Kit.Build(b, "Chest", 130, roblox.CFrame.new(), body)
	CavernLand.Light(handle, {}, 130)
	local function count(what)
		local n = 0
		for _, item in handle.Items do
			n += if what(item) then 1 else 0
		end
		return n
	end
	local function modelled(item)
		return MeshConfig.Shapes[item.Spec.Shape] ~= nil
	end
	local function roofs(shown)
		return count(function(item)
			return item.Spec.Tag == "Roof" and (item.Part.Transparency == 0) == shown
		end)
	end
	local before = {}
	for index, item in handle.Items do
		before[index] = { item.Part.CFrame, item.Part.Size, item.Weld and item.Weld.C0 }
	end
	check("parts stand in before the meshes are there", count(function(item)
		return item.Part:IsA("MeshPart")
	end) == 0)
	check("no roof from above", roofs(true) == 0 and roofs(false) > 0)
	there = true
	for _, callback in waiting do
		callback()
	end
	check("then every one of them is a mesh", count(function(item)
		return modelled(item) ~= item.Part:IsA("MeshPart")
	end) == 0)
	local moved = 0
	for index, item in handle.Items do
		local was = before[index]
		if
			item.Part.CFrame ~= was[1]
			or item.Part.Size ~= was[2]
			or (item.Weld and (item.Weld.C0 ~= was[3] or item.Weld.Part1 ~= item.Part))
			or item.Part.Parent ~= handle.Model
		then
			moved += 1
		end
	end
	check("and nothing has moved", moved == 0, `{moved}`)
	CavernLand.SetView("Foot")
	check("a roof for the hero on foot", roofs(false) == 0 and roofs(true) > 0)
	CavernLand.SetView("Above")
	check("which goes again", roofs(true) == 0)
end

print(`cavern_rock: {failures} failures`)
process.exit(if failures > 0 then 1 else 0)
