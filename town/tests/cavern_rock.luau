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
			local walls = {}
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
