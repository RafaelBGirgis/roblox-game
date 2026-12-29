-- Checks the caves without Roblox Studio. Run from the town folder: lune run tests/preview/cave_smoke.luau
-- Many random caves, dug and filled cell by cell the way players do it: redrawing gives the same rock as drawing anew
-- and touches little; hollows are free of rock and rock has no holes; part counts; and everything allowed inside
-- keeps to its Fit at every level of detail.
local roblox = require("@lune/roblox")
local Rig = require("./golem_rig")
local Maps = require("./cave_maps")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local Loader = Rig.Loader
local BuildingConfig = Loader.Require("src/shared/Config/BuildingConfig.luau")
local Cave = Loader.Require("src/shared/Cave.luau")
local CaveRock = Loader.Require("src/client/Town/CaveRock.luau")
local Kit = Loader.Require("src/client/Town/Kit.luau")
local BuildingModels = Loader.Require("src/client/Town/BuildingModels.luau")

local SHAPE = Cave.Shape("Chest")
local CX, CY = SHAPE.Cell.X, SHAPE.Cell.Y
local failures = 0
local function check(name, ok, detail)
	failures += if ok then 0 else 1
	print(`{if ok then "PASS" else "FAIL"}  {name}  ({detail or ""})`)
end

local function sketch(dug, level)
	local b = Kit.Sketch()
	CaveRock.Draw(b, "Chest", { TownId = 11, Dug = dug, Taken = {} }, level)
	Kit.Reduce(b, level)
	return b
end

-- Half the width and height of a shape as it stands
local function reach(spec)
	local cf, half = spec.At, spec.Size / 2
	if spec.Shape == "Ellipsoid" or spec.Shape == "Ball" then
		local function along(axis)
			return math.sqrt(
				(cf.RightVector[axis] * half.X) ^ 2
					+ (cf.UpVector[axis] * half.Y) ^ 2
					+ (cf.LookVector[axis] * half.Z) ^ 2
			)
		end
		return along("X"), along("Y")
	end
	local function along(axis)
		return math.abs(cf.RightVector[axis]) * half.X
			+ math.abs(cf.UpVector[axis]) * half.Y
			+ math.abs(cf.LookVector[axis]) * half.Z
	end
	return along("X"), along("Y")
end

-- Is the point (as deep as the houses stand) inside a piece of rock?
local function solid(specs, x, y)
	local at = Vector3.new(x, y, 0.1)
	for _, spec in specs do
		if spec.Shape == "Block" and spec.Size.Z > 0.3 and spec.Size.Y > 0.03 and spec.Material ~= nil then
			local p, half = spec.At:PointToObjectSpace(at), spec.Size / 2
			if math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z then
				return true
			end
		end
	end
	return false
end

-- Rock and hollow are where the grid says, but for the bit that rounding takes and gives
local function looksRight(dug, level)
	local specs = sketch(dug, level).Specs
	for row = 1, SHAPE.Rows do
		for column = 1, SHAPE.Columns do
			local open = Cave.IsOpen(SHAPE, dug, column, row)
			local mx, my = (column - (SHAPE.Columns + 1) / 2) * CX, (row - 0.5) * CY
			for _, spot in
				if open
					then { { 0, 0 }, { 0, -0.4 }, { 0.3, 0 }, { -0.3, 0 }, { 0, 0.25 } }
					else { { 0, 0 }, { 0.25, 0.1 }, { -0.25, -0.1 }, { 0, 0.3 }, { 0, -0.25 } }
			do
				if solid(specs, mx + spot[1] * CX, my + spot[2] * CY) == open then
					return false,
						`level {level}, cell {column}, {row} should be {if open then "open" else "rock"} at {spot[1]}, {spot[2]}\n{dug}`
				end
			end
		end
	end
	return true
end

local function same(handle, b)
	local want = {}
	for _, spec in b.Specs do
		want[spec.Key] = spec
	end
	local count = 0
	for _, item in handle.Items do
		local spec = want[item.Spec.Key]
		count += 1
		if
			spec == nil
			or (item.Part.Size - spec.Size * handle.Scale).Magnitude > 1e-3
			or item.Part.CFrame.Position:FuzzyEq(spec.At.Position * handle.Scale, 1e-3) == false
			or item.Part.Material ~= (if spec.Tag == "Lit"
				then roblox.Enum.Material.Neon
				else spec.Material or roblox.Enum.Material.SmoothPlastic)
			or item.Part.Parent ~= handle.Model
		then
			return false
		end
	end
	return count == #b.Specs and #handle.Model:GetChildren() == count
end

local most = { 0, 0, 0, 0 }
local touchedMost, touchedSum, digs = 0, 0, 0
local right, redrawn, why = true, true, nil
for seed = 1, 14 do
	math.randomseed(seed)
	local dug = Cave.Start(SHAPE)
	local handles = {}
	for level = 1, 4 do
		handles[level] = Kit.Build(sketch(dug, level), "Rock", 4, CFrame.new(), nil)
	end
	local head = { 6, 9 }
	for step = 1, 90 do
		-- A digger who wanders, and sometimes fills a cell behind him
		local column = math.clamp(head[1] + math.random(-1, 1), 1, SHAPE.Columns)
		local row = math.clamp(head[2] + (if math.random() < 0.55 then math.random(-1, 1) else 0), 1, SHAPE.Rows)
		local cell = Cave.Cell(SHAPE, column, row)
		local changed = false
		if Cave.IsOpen(SHAPE, dug, column, row) then
			head = { column, row }
			if math.random() < 0.12 and Cave.CanFill(SHAPE, dug, {}, "Chest", cell) then
				dug, changed = Cave.Set(dug, cell, false), true
			end
		elseif Cave.CanDig(SHAPE, dug, {}, "Chest", cell) then
			dug, changed = Cave.Set(dug, cell, true), true
			head = { column, row }
		end
		if changed then
			for level = 1, 4 do
				local b = sketch(dug, level)
				most[level] = math.max(most[level], #b.Specs)
				local touched = Kit.Redraw(handles[level], b)
				if level == 3 then
					touchedMost, touchedSum, digs = math.max(touchedMost, touched), touchedSum + touched, digs + 1
				end
			end
			if step % 9 == 0 then
				for level = 1, 4 do
					redrawn = redrawn and same(handles[level], sketch(dug, level))
					local ok, problem = looksRight(dug, level)
					right, why = right and ok, why or problem
				end
			end
		end
	end
end
check("redrawing gives the same as drawing anew", redrawn)
check("rock and hollows are where they were dug", right, why)
check(
	"a dig touches little",
	touchedSum / digs < 30,
	`{math.floor(touchedSum / digs)} parts on average, {touchedMost} at most, at medium`
)
check(
	"parts",
	most[1] <= 40 and most[2] <= 130,
	`at most {table.concat(most, ", ")} from level 1 to 4 in caves dug at random`
)
for name, map in Maps do
	if type(map) == "table" then
		local dug, counts = Maps.Dug(map.Rock), {}
		for level = 1, 4 do
			counts[level] = #sketch(dug, level).Specs
			local ok, problem = looksRight(dug, level)
			if not ok then
				check(name, false, problem)
			end
		end
		print(`      {name}: {table.concat(counts, ", ")} parts from level 1 to 4`)
	end
end

-- What may stand inside keeps to its Fit
for kind, config in BuildingConfig do
	if config.Place == "Outside" then
		continue
	end
	local fit = config.Fit or { W = 3, H = 3 }
	local wide, low, high = 0, math.huge, -math.huge
	for level = 1, 4 do
		for _, look in { {}, { Progress = 0.4 }, { Progress = 0.9 } } do
			look.Level, look.Inside = level, true
			for _, spec in BuildingModels.Sketch(kind, look).Specs do
				if (spec.Transparency or 0) < 0.7 then
					local x, y = reach(spec)
					wide = math.max(wide, math.abs(spec.At.Position.X) + x)
					low, high = math.min(low, spec.At.Position.Y - y), math.max(high, spec.At.Position.Y + y)
				end
			end
		end
	end
	local floor, roof = 0, fit.H * CY
	if config.Hangs then
		floor, roof = CY - fit.H * CY, CY
	end
	check(
		`{kind} fits`,
		wide <= fit.W * CX / 2 + 0.035 and low >= floor - 0.11 and high <= roof + (if config.Hangs then 0.01 else -0.01),
		string.format(
			"%d x %d: %.2f of %.2f wide, %.2f to %.2f of %.2f to %.2f",
			fit.W,
			fit.H,
			wide * 2,
			fit.W * CX,
			low,
			high,
			floor,
			roof
		)
	)
end

if failures > 0 then
	error(`{failures} failed`)
end
