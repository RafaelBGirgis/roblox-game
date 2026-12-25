-- How many parts a cavern costs (CAVERNS.md: a full Chest within 700 without its buildings), and that a stroke of digging
-- changes few of them. Draws the Chest as CavernLand does, from caverns made up here, so it runs whatever GridConfig.Caverns
-- says. Run from the town folder: lune run tests/cavern_parts.luau
local process = require("@lune/process")
local Loader = require("./roblox_loader")

Loader.Caverns(true) -- so that the real Chest can be drawn as well, roads and all

-- The client's modules ask with WaitForChild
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
Loader.Environment.typeof = typeof

local CavernLand = Loader.Require("src/client/City/CavernLand.luau")
local GolemConfig = Loader.Require("src/shared/Config/GolemConfig.luau")
local Kit = Loader.Require("src/client/Town/Kit.luau")
local Land = Loader.Require("src/client/City/Land.luau")

local COLUMNS, ROWS = 48, 44
local LIMIT = 700
local HEART = { C1 = 21, R1 = 19, C2 = 28, R2 = 26, Level = 1 }
local MOUTH = 24
local ROCKS = { "Heartstone", "Greystone", "Claybank", "Rootrock" }

local failures = {}
local function check(name, ok, detail)
	print(`{if ok then "ok   " else "FAIL "} {name}{if detail then ": " .. detail else ""}`)
	if not ok then
		table.insert(failures, name)
	end
end

-- `dug(column, row)`: whether the cell is open; streets run on every `street`-th row and column of what is dug
local function cavern(dug, street)
	local cells = {}
	for row = 1, ROWS do
		for column = 1, COLUMNS do
			local inHeart = column >= HEART.C1 and column <= HEART.C2 and row >= HEART.R1 and row <= HEART.R2
			local way = column == MOUTH and row < HEART.R1
			local open = inHeart or way or dug(column, row)
			local road = way or (not inHeart and street > 0 and (column % street == 0 or row % street == 0))
			table.insert(cells, if not open then "0" elseif road then "r" else ".")
		end
	end
	return {
		Id = "Chest",
		Columns = COLUMNS,
		Rows = ROWS,
		Cells = table.concat(cells),
		TownId = 4711,
		Kind = GolemConfig.Kinds.Fieldstone,
		Taken = {},
		Rock = function(column, row)
			return ROCKS[(column // 9 + row // 7) % #ROCKS + 1], 1 + (math.abs(row - 22) // 10) % 3
		end,
		Heart = HEART,
		Mouths = { MOUTH },
	}
end

local function round(column, row)
	return (column - 24.5) ^ 2 + (row - 22.5) ^ 2 < 4.6 ^ 2
end
-- Half of it, with an uneven border and a few pillars left standing
local function half(column, row)
	local edge = 24 + 5 * math.sin(row * 0.7) + 3 * math.sin(row * 1.9 + 1)
	return round(column, row) or (column < edge and not (column % 11 == 5 and row % 9 == 4))
end
local function all()
	return true
end

local function draw(made, level, memo)
	local b = Kit.Sketch()
	-- With a memo the drawing rests now and then. Lune ends a script whose main thread rests, without a word and with exit
	-- code 0, so it is drawn in a thread of its own.
	local thread = coroutine.create(CavernLand.Sketch)
	repeat
		local fine, problem = coroutine.resume(thread, b, made, level, memo)
		assert(fine, problem)
	until coroutine.status(thread) == "dead"
	if memo then
		Land.Done(b, memo)
	end
	return b
end

local function keysOf(b)
	local keys, twice = {}, nil
	for _, spec in b.Specs do
		if spec.Key == nil or keys[spec.Key] then
			twice = spec.Key or "(no key)"
		end
		keys[spec.Key or ""] = spec
	end
	return keys, twice
end

for _, case in { { "a new cavern", round, 0 }, { "half dug", half, 7 }, { "all dug", all, 7 } } do
	local made = cavern(case[2], case[3])
	local line = {}
	for level = 1, 4 do
		local b = draw(made, level)
		table.insert(line, `{#b.Specs}`)
		local _, twice = keysOf(b)
		check(`{case[1]}, level {level}: every shape has its own key`, twice == nil, twice)
		check(`{case[1]}, level {level}: within {LIMIT} parts`, #b.Specs <= LIMIT, `{#b.Specs}`)
		check(`{case[1]}, level {level}: the ground is the first shape`, b.Specs[1].Key == "ground.1", b.Specs[1].Key)
	end
	print(`     {case[1]}: {table.concat(line, ", ")} parts at levels 1 to 4 (no roads: they are a deck's)`)
end

-- The real thing: the Chest as the rules have it, drawn as the renderer draws it, with a deck's roads
do
	local Grid = Loader.Require("src/shared/Grid.luau")
	local shape = Grid.Shape("Chest")
	check("the Chest is the size this test draws", shape.Cavern and shape.Columns == COLUMNS and shape.Rows == ROWS)
	local function real(name, cells)
		for cell = 1, shape.Count do
			if Grid.IsWay("Chest", cell) then
				cells = Grid.Set(cells, cell, "r")
			end
		end
		check(`{name}: cells the rules allow`, Grid.Valid("Chest", cells))
		local view = { Id = "Chest", Cells = cells, Found = "", TownId = 4711, Taken = {}, Paved = false }
		local b = Kit.Sketch()
		CavernLand.Draw(b, view, 4, nil)
		local _, twice = keysOf(b)
		check(`{name}: every shape has its own key`, twice == nil, twice)
		check(`{name}: within {LIMIT} parts`, #b.Specs <= LIMIT, `{#b.Specs}`)
	end
	real("a new golem's Chest", Grid.Start("Chest"))
	real("the whole Chest dug, a street every seventh cell", cavern(all, 7).Cells)
	real("the Chest half dug, with streets", cavern(half, 7).Cells)
end

-- Digging one cell at the border changes a handful of shapes, and drawing again without a change none
do
	local memo = Land.Memo()
	local before = cavern(half, 7)
	local first = keysOf(draw(before, 4, memo))
	local again = keysOf(draw(before, 4, memo))
	local moved = 0
	for key, spec in again do
		moved += if first[key] == spec then 0 else 1
	end
	check("drawn again, every shape is the very same", moved == 0, `{moved} differ`)
	local after = cavern(function(column, row)
		return half(column, row) or (column == 32 and row == 30) or (column == 33 and row == 30)
	end, 7)
	local second = keysOf(draw(after, 4, memo))
	local changed = 0
	for key, spec in second do
		changed += if again[key] == spec then 0 else 1
	end
	for key in again do
		changed += if second[key] == nil then 1 else 0
	end
	check("the stroke lies in the rock", after.Cells ~= before.Cells)
	check("a stroke of digging changes few shapes", changed > 0 and changed <= 40, `{changed}`)
end

-- The same for free digging (CARVING.md): a stroke of nooks at the wall of the city that the pictures show, and a part of its
-- ceiling raised by a level
do
	local Carve = Loader.Require("src/shared/Carve.luau")
	local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
	local City = require("./preview/cavern_city")
	local cells, city = City.Land(COLUMNS, ROWS, GridConfig.Heart)
	local memo = Land.Memo()
	local function real(rock)
		local view = {
			Id = "Chest",
			Cells = Carve.Cells("Chest", rock, cells),
			Rock = rock,
			Found = "",
			TownId = 4711,
			Taken = {},
			Paved = false,
		}
		local b = Kit.Sketch()
		local thread = coroutine.create(CavernLand.Draw)
		repeat
			local fine, problem = coroutine.resume(thread, b, view, 4, memo)
			assert(fine, problem)
		until coroutine.status(thread) == "dead"
		Land.Done(b, memo)
		return keysOf(b), #b.Specs, CavernLand.Glows(b, view, 4)
	end
	local function differ(one, other)
		local count = 0
		for key, spec in other do
			count += if one[key] == spec then 0 else 1
		end
		for key in one do
			count += if other[key] == nil then 1 else 0
		end
		return count
	end
	local before, count, glows = real(city)
	check(`the city, freely carved, with its roads: within {LIMIT} parts`, count <= LIMIT, `{count}`)
	local lights = 0
	for _ in glows do
		lights += 1
	end
	check("its lights: the heart and six more at most", lights <= 7, `{lights}`)
	check("drawn again nothing changes", differ(before, (real(city))) == 0)
	-- What one nook more changes is what counts: the workers dig one after the other
	local dig = City.Dig(COLUMNS, ROWS)
	local dug = differ(before, (real(Carve.Set(city, { dig[1] }, 2))))
	check("a nook of digging changes few shapes", dug <= 40, `{dug}`)
	real(city)
	local some = {}
	for index = 1, math.min(#dig, 8) do
		some[index] = dig[index]
	end
	dug = differ(before, (real(Carve.Set(city, some, 2))))
	check("a short stroke of digging changes few shapes", dug <= 40, `{dug}`)
	local whole = differ(before, (real(Carve.Set(city, dig, 2))))
	real(city)
	local raised = differ(before, (real(Carve.Set(city, City.Raise(COLUMNS, ROWS), 2))))
	check("raising a part of the ceiling changes few shapes", raised > 0 and raised <= 40, `{raised}`)
	print(`     the whole marked bay of {#dig} nooks at once: {whole} shapes`)
end

-- The lights: the heart and a few lamps
do
	local made = cavern(all, 7)
	local b = draw(made, 4)
	local glows = CavernLand.Glows(b, { Id = "Chest", Golem = "Fieldstone" }, 4)
	local count, heart = 0, false
	for key in glows do
		count += 1
		heart = heart or key == "heart.1"
	end
	check("the heart has a light, and no more than six lamps", heart and count <= 7, `{count} lights`)
end

print(`cavern_parts: {#failures} failures`)
process.exit(if #failures > 0 then 1 else 0)
