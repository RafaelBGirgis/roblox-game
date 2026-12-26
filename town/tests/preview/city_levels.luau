-- The kinds that can be raised (CityConfig[kind].Levels), at every level, level of detail and place: checks that each
-- builds, that every level looks different, stays in its footprint and under its height limit, and keeps to the part
-- budget. Writes one scene a kind for the picture sheets of city_levels.mjs.
--   lune run tests/preview/city_levels.luau /tmp/looks [first.json]     (python3 tests/run.py city_levels: the checks alone)
-- With a second argument it also writes what level 1 (and the Keep's levels 2 to 4) are made of, or compares them with
-- that file if it exists already: what stood before the levels came is not to change.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Rig = require("./golem_rig")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local Loader = Rig.Loader
local out = process.args[1] -- without it nothing is written: tests/city_levels.luau
local CityConfig = Loader.Require("src/shared/Config/CityConfig.luau")
local CityStyle = Loader.Require("src/shared/Config/CityStyle.luau")
local Models = Loader.Require("src/client/City/Models/init.luau")
local CELL = 0.4
local SLACK = 0.02
local DETAILS = { "Full", "Simple", "Block" }
-- Parts: what level 1 may have (as city_b checks it), and how much more a raised building may have at Full
local FIRST = { Full = 22, Simple = 5, Block = 2 }
local FIRST_KEEP = 45
local MORE = 1.4
local KEEP_MORE = 1.2
-- On a deck a raised building is at most this many times as high as level 1; in a cave Fit.H is the ceiling
local HIGHER = 1.6
local SEEDS = { 1, 2, 3, 7 }

local kinds = {}
for kind, entry in CityConfig do
	if entry.Levels then
		table.insert(kinds, kind)
	end
end
table.sort(kinds, function(a, b)
	return CityConfig[a].Order < CityConfig[b].Order
end)
assert(#kinds == 10, `expected ten kinds with levels, found {#kinds}`)

local problems, count = {}, 0
local function complain(text)
	text = text:gsub(" seed %d+", "") -- once for all seeds
	if not problems[text] then
		problems[text] = true
		count += 1
	end
end

local function shapeOf(part)
	if part:IsA("WedgePart") then
		return "Wedge"
	elseif part.Shape.Name == "Cylinder" then
		return "Cylinder"
	elseif part.Shape.Name == "Ball" then
		return "Ball"
	elseif part:FindFirstChildOfClass("SpecialMesh") then
		return "Ellipsoid"
	end
	return "Block"
end

local function dump(list, model, place)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(list, {
				shape = shapeOf(part),
				size = { part.Size.X, part.Size.Y, part.Size.Z },
				cf = { (place * part.CFrame):GetComponents() },
				color = { part.Color.R, part.Color.G, part.Color.B },
				material = part.Material.Name,
				transparency = part.Transparency,
				shadow = part.CastShadow,
			})
		end
	end
end

-- What a model is made of: a line a part, sorted, so that two models can be compared; and its box in cells
local function measure(name, model)
	local lines, parts = {}, 0
	local low, high = Vector3.one * 1e9, Vector3.one * -1e9
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		parts += 1
		local weld = part:FindFirstChildOfClass("Weld")
		if part ~= model.PrimaryPart then
			local held = weld and (weld.Part0.CFrame * weld.C0 * weld.C1:Inverse()).Position - part.CFrame.Position
			if held == nil or held.Magnitude > 1e-3 then
				complain(`{name}: {part.Name} is not welded in place`)
			end
		end
		local shape = shapeOf(part)
		if shape == "Cylinder" and math.abs(part.Size.Y - part.Size.Z) > 1e-3 then
			complain(`{name}: {part.Name} is an oval cylinder, which Roblox cannot draw`)
		end
		if part.Size.X < 0.02 or part.Size.Y < 0.02 or part.Size.Z < 0.02 then
			complain(`{name}: {part.Name} is thinner than Roblox draws`)
		end
		local c = part.CFrame
		local x, y, z = c.RightVector * part.Size.X / 2, c.UpVector * part.Size.Y / 2, c.LookVector * part.Size.Z / 2
		local function reach(a, b, d)
			if shape == "Ball" or shape == "Ellipsoid" then
				return math.sqrt(a * a + b * b + d * d)
			elseif shape == "Cylinder" then
				return math.abs(a) + math.sqrt(b * b + d * d)
			end
			return math.abs(a) + math.abs(b) + math.abs(d)
		end
		local r = Vector3.new(reach(x.X, y.X, z.X), reach(x.Y, y.Y, z.Y), reach(x.Z, y.Z, z.Z))
		low, high = low:Min(c.Position - r), high:Max(c.Position + r)
		local numbers = { part.Size.X, part.Size.Y, part.Size.Z, c:GetComponents() }
		for i, number in numbers do
			numbers[i] = string.format("%.3f", number + 0) -- -0.000 is 0.000
			if numbers[i] == "-0.000" then
				numbers[i] = "0.000"
			end
		end
		local color = part.Color
		table.insert(lines, `{part.Name} {shape} {table.concat(numbers, " ")} {color:ToHex()} {part.Material.Name}`)
	end
	table.sort(lines)
	return { Parts = parts, Low = low / CELL, High = high / CELL, Lines = table.concat(lines, "\n") }
end

local first = {} -- level 1 as text, by "kind detail place seed"
local scenes = {}
local table_ = {} -- kind -> place -> detail -> { parts by level }, for the report
local tops = {}

for _, kind in kinds do
	local entry = CityConfig[kind]
	local levels = entry.MaxLevel
	assert(levels == #entry.Levels + 1, `{kind}: MaxLevel and Levels disagree`)
	table_[kind], tops[kind] = {}, {}
	for _, where in { "Deck", "Cave" } do
		if entry.Place ~= "Any" and entry.Place ~= where then
			continue
		end
		local fit = entry.Fit
		local deep = if where == "Cave" then math.min(fit.D, CityStyle.CaveDepth) else fit.D
		table_[kind][where], tops[kind][where] = {}, {}
		local fullHigh = {} -- of level 1 at Full, by seed
		for _, detail in DETAILS do
			local counts = {}
			table_[kind][where][detail] = counts
			for _, seed in SEEDS do
				local seen = {}
				local firstHigh, firstParts, before
				for level = 1, levels do
					local name = `{kind} level {level} {detail} {where} seed {seed}`
					local ok, model = pcall(Models.Build, kind, level, detail, seed, CELL, where)
					if not ok then
						complain(`{name}: {model}`)
						continue
					end
					local made = measure(name, model)
					counts[level] = math.max(counts[level] or 0, made.Parts)
					if detail == "Full" then
						tops[kind][where][level] = math.max(tops[kind][where][level] or 0, made.High.Y)
					end
					-- Every level is its own building
					for other, lines in seen do
						if lines == made.Lines then
							complain(`{name}: the same parts as level {other}`)
						end
					end
					seen[level] = made.Lines
					-- The footprint is the same for every level, and so is the ground
					local low, high = made.Low, made.High
					if
						low.X < -fit.W / 2 - SLACK
						or high.X > fit.W / 2 + SLACK
						or low.Z < -deep / 2 - SLACK
						or high.Z > deep / 2 + SLACK
					then
						complain(
							string.format(
								"%s: x %.2f..%.2f z %.2f..%.2f leaves the footprint of %dx%d",
								name,
								low.X,
								high.X,
								low.Z,
								high.Z,
								fit.W,
								deep
							)
						)
					end
					if low.Y < -0.5 - SLACK then
						complain(string.format("%s: reaches %.2f under the ground", name, low.Y))
					end
					if level > 1 and level <= 4 and kind == "Keep" then
						first[`{kind} level {level} {detail} {where} {seed}`] = made.Lines -- these were there before, too
					end
					if level == 1 then
						firstHigh, firstParts = high.Y, made.Parts
						if detail == "Full" then
							fullHigh[seed] = high.Y
						end
						first[`{kind} {detail} {where} {seed}`] = made.Lines
						if high.Y > fit.H + SLACK then
							complain(string.format("%s: %.2f high, Fit.H is %d", name, high.Y, fit.H))
						end
						local most = if kind == "Keep" and detail == "Full" then FIRST_KEEP else FIRST[detail]
						if made.Parts > most then
							complain(`{name}: {made.Parts} parts, {most} allowed`)
						end
					else
						-- The Keep follows its own growth: its far shapes were always lower than the real thing, so
						-- every level of detail is held against the real level 1
						local limit = if where == "Cave"
							then fit.H
							elseif kind == "Keep" then fullHigh[seed] * HIGHER
							else firstHigh * HIGHER
						if high.Y > limit + SLACK then
							complain(string.format("%s: %.2f high, at most %.2f here", name, high.Y, limit))
						end
						-- A finer building never looks smaller than the one it grew from
						-- (the Keep's first tower house flies a higher flag than the castle after it)
						if
							where == "Deck"
							and high.Y < before.High.Y - SLACK
							and not (kind == "Keep" and level <= 4)
						then
							complain(string.format("%s: lower (%.2f) than level %d", name, high.Y, level - 1))
						end
						local most = FIRST[detail]
						if detail == "Full" then
							-- The Keep had its own budget for the four levels it grew through before; its last two
							-- may have a fifth more
							most = if kind ~= "Keep"
								then math.ceil(firstParts * MORE)
								elseif level <= 4 then FIRST_KEEP
								else math.ceil(FIRST_KEEP * KEEP_MORE)
						end
						if made.Parts > most then
							complain(`{name}: {made.Parts} parts, {most} allowed ({firstParts} at level 1)`)
						end
					end
					if where == "Deck" and level == levels and high.Y < firstHigh + 0.3 then
						complain(string.format("%s: the highest level is no higher than level 1 (%.2f)", name, high.Y))
					end
					before = made
				end
			end
			-- The picture: a row of levels, level 1 on the left as the camera sees it
			local list = {}
			local step = fit.W + 1.4
			local width = step * levels - 1.4
			for level = 1, levels do
				local ok, model = pcall(Models.Build, kind, level, detail, SEEDS[1], CELL, where)
				if not ok then
					continue
				end
				local place = CFrame.new(-((level - 1) * step + fit.W / 2 - width / 2) * CELL, 0, 0)
				dump(list, model, place)
				if where == "Cave" then
					-- The rock behind and the ceiling it must stay under
					for _, slab in
						{
							{ Vector3.new(fit.W + 0.6, fit.H, 0.2), CFrame.new(0, fit.H / 2, deep / 2 + 0.12) },
							{ Vector3.new(fit.W + 0.6, 0.2, deep), CFrame.new(0, fit.H + 0.12, 0) },
						}
					do
						table.insert(list, {
							shape = "Block",
							size = { slab[1].X * CELL, slab[1].Y * CELL, slab[1].Z * CELL },
							cf = { (place * (slab[2].Rotation + slab[2].Position * CELL)):GetComponents() },
							color = { 0.42, 0.32, 0.28 },
							material = "SmoothPlastic",
							transparency = 0,
							shadow = false,
						})
					end
				else
					table.insert(list, {
						shape = "Block",
						size = { fit.W * CELL, 0.04, deep * CELL },
						cf = { (place * CFrame.new(0, -0.03, 0)):GetComponents() },
						color = { 0.84, 0.76, 0.56 },
						material = "SmoothPlastic",
						transparency = 0,
						shadow = false,
					})
				end
			end
			local tall = 0
			for _, top in tops[kind][where] do
				tall = math.max(tall, top)
			end
			scenes[`kinds_{kind}_{where}_{detail}`] = {
				parts = list,
				labels = {},
				width = width * CELL,
				deep = deep * CELL,
				tall = math.max(tall, fit.H) * CELL,
				levels = levels,
			}
		end
	end
end

if out then
	if not fs.isDir(out) then
		fs.writeDir(out)
	end
	fs.writeFile(out .. "/scenes.json", serde.encode("json", scenes))
end

local keep = process.args[2]
if keep then
	if fs.isFile(keep) then
		local was = serde.decode("json", fs.readFile(keep))
		local same, changed = 0, 0
		for name, lines in was do
			if first[name] == lines then
				same += 1
			else
				changed += 1
				complain(`{name}: is not what it was`)
			end
		end
		print(`level 1 and the old Keep: {same} models as before, {changed} changed`)
	else
		fs.writeFile(keep, serde.encode("json", first))
		print(`level 1 and the old Keep written to {keep}`)
	end
end

for _, kind in kinds do
	for where, details in table_[kind] do
		local line = {}
		for _, detail in DETAILS do
			table.insert(line, `{detail} {table.concat(details[detail], "/")}`)
		end
		local high = {}
		for level, top in tops[kind][where] do
			high[level] = string.format("%.2f", top)
		end
		print(
			string.format(
				"%-10s %-4s parts %-52s high %s",
				kind,
				where,
				table.concat(line, "  "),
				table.concat(high, "/")
			)
		)
	end
end
for line in problems do
	print("PROBLEM", line)
end
print(if count > 0 then `{count} problems` else "all levels fit")
process.exit(if count > 0 then 1 else 0)
