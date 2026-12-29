-- Pictures of the homes, fields and workshops: writes scenes for page.html, drawn by city_a.mjs. Also checks every model at every
-- level of detail: how many parts it has and that it stays inside its Fit (feet may stand half a cell deep in the ground).
--   lune run tests/preview/city_a.luau /tmp/city-a
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Loader = require("./golem_rig").Loader

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local out = process.args[1] or "/tmp/city-a"
local CityConfig = Loader.Require("src/shared/Config/CityConfig.luau")
local Ctx = Loader.Require("src/client/City/Models/Ctx.luau")

local BUDGET = { Full = { 8, 22 }, Simple = { 3, 5 }, Block = { 1, 2 } }
local SLACK = 0.02
local draws = {}
for _, name in { "Homes", "Raw", "Workshops" } do
	if fs.isFile(`src/client/City/Models/{name}.luau`) then
		for kind, draw in Loader.Require(`src/client/City/Models/{name}.luau`) do
			draws[kind] = draw
		end
	end
end

local bad, told = 0, {}
local function complain(text, more)
	bad += 1
	if not told[text] then
		told[text] = true
		print(text, more or "")
	end
end

local function build(kind, level, detail, seed, place)
	local ctx = Ctx.new(kind, level, detail, seed, 1, place)
	draws[kind](ctx)
	return ctx:Finish(), ctx.Fit
end

local function corners(part)
	local half = part.Size / 2
	if part:IsA("Part") and part.Shape.Name == "Cylinder" then
		-- Seen from outside a disc is round, not square
		local list = {}
		for x = -1, 1, 2 do
			for turn = 0, 345, 15 do
				local angle = math.rad(turn)
				table.insert(
					list,
					part.CFrame * Vector3.new(x * half.X, math.cos(angle) * half.Y, math.sin(angle) * half.Z)
				)
			end
		end
		return list
	elseif part:FindFirstChildOfClass("SpecialMesh") or (part:IsA("Part") and part.Shape.Name == "Ball") then
		local at, reach = part.CFrame, {}
		for _, axis in { "X", "Y", "Z" } do
			reach[axis] = math.sqrt(
				(at.RightVector[axis] * half.X) ^ 2
					+ (at.UpVector[axis] * half.Y) ^ 2
					+ (at.LookVector[axis] * half.Z) ^ 2
			)
		end
		local far = Vector3.new(reach.X, reach.Y, reach.Z)
		return { at.Position + far, at.Position - far }
	end
	local list = {}
	for x = -1, 1, 2 do
		for y = -1, 1, 2 do
			for z = -1, 1, 2 do
				table.insert(list, part.CFrame * Vector3.new(x * half.X, y * half.Y, z * half.Z))
			end
		end
	end
	return list
end

local most, sums = {}, {}
local function check(model, fit, detail, label)
	local count = 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			count += 1
			for _, corner in corners(part) do
				local x, y, z = corner.X, corner.Y, corner.Z
				if
					math.abs(x) > fit.W / 2 + SLACK
					or math.abs(z) > fit.D / 2 + SLACK
					or y > fit.H + SLACK
					or y < -0.5
				then
					complain(`{label}: {part.Name} leaves its ground`, string.format("%.2f %.2f %.2f", x, y, z))
				end
			end
		end
	end
	local budget = BUDGET[detail]
	if count < budget[1] or count > budget[2] then
		complain(`{label}: {count} parts`)
	end
	most[detail] = math.max(most[detail] or 0, count)
	sums[detail] = sums[detail] or { 0, 0 }
	sums[detail][1] += count
	sums[detail][2] += 1
	return count
end

local kinds = {}
for kind in draws do
	table.insert(kinds, kind)
end
table.sort(kinds, function(a, b)
	return CityConfig[a].Order < CityConfig[b].Order
end)
local function places(kind)
	local place = CityConfig[kind].Place
	return if place == "Any" then { "Deck", "Cave" } else { place }
end
for _, kind in kinds do
	for level = 1, CityConfig[kind].MaxLevel or 1 do
		for _, place in places(kind) do
			for _, detail in { "Full", "Simple", "Block" } do
				for seed = 1, 24 do
					local model, fit = build(kind, level, detail, seed, place)
					check(model, fit, detail, `{kind} {level} {place} {detail}`)
				end
			end
		end
	end
end
for detail, sum in sums do
	print(string.format("%s: %.1f parts on average, %d at most", detail, sum[1] / sum[2], most[detail]))
end

local function box(list, size, at, color, transparency)
	table.insert(list, {
		shape = "Block",
		size = size,
		cf = { at:GetComponents() },
		color = color,
		material = "SmoothPlastic",
		transparency = transparency or 0,
		shadow = true,
	})
end

local ROCK, FLOOR, NIGHT = { 0.6, 0.55, 0.52 }, { 0.56, 0.45, 0.36 }, { 0.3, 0.23, 0.24 }
local function add(list, kind, level, detail, seed, place, x, y, z, lit)
	local model, fit = build(kind, level, detail, seed, place)
	local move = CFrame.new(x, y, z)
	if place == "Cave" then -- a room in the rock round it
		box(list, { fit.W + 1.2, 0.5, 3.1 }, move * CFrame.new(0, -0.26, 0), FLOOR)
		box(list, { fit.W + 1.2, 0.5, 3.1 }, move * CFrame.new(0, fit.H + 0.25, 0), ROCK)
		box(list, { fit.W + 1.2, fit.H, 0.2 }, move * CFrame.new(0, fit.H / 2, 1.65), NIGHT)
		for side = -1, 1, 2 do
			box(list, { 0.55, fit.H + 1, 3.1 }, move * CFrame.new(side * (fit.W / 2 + 0.28), fit.H / 2, 0), ROCK)
		end
	else
		box(list, { fit.W, 0.05, fit.D }, move * CFrame.new(0, -0.03, 0), { 0.66, 0.84, 0.44 })
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local c = part.Color
			local window = lit and part:GetAttribute("Window")
			table.insert(list, {
				shape = if part:IsA("WedgePart")
					then "Wedge"
					elseif part:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid"
					else part.Shape.Name,
				size = { part.Size.X, part.Size.Y, part.Size.Z },
				cf = { (move * part.CFrame):GetComponents() },
				color = if window then { 1, 0.44, 0.16 } else { c.R, c.G, c.B },
				material = if window then "Neon" else part.Material.Name,
				transparency = part.Transparency,
				shadow = true,
			})
		end
	end
end

-- One seed for each of the shapes a home can have
local function seeds(level, place)
	local list, seen = {}, {}
	for seed = 1, 60 do
		local names = {}
		for _, part in build("House", level, "Full", seed, place):GetChildren() do
			table.insert(names, part.Name)
		end
		local key = table.concat(names, " ")
		if not seen[key] and #list < 4 then
			seen[key] = true
			table.insert(list, seed)
		end
	end
	for seed = 61, 70 do
		if #list < 4 then
			table.insert(list, seed)
		end
	end
	return list
end

local scenes = {}
local function sheet(name, list, columns, wide, deep, lit)
	local parts = {}
	for i, item in list do
		local column, row = (i - 1) % columns, math.floor((i - 1) / columns)
		local rows = math.ceil(#list / columns)
		local x, z = ((columns - 1) / 2 - column) * wide, (row - (rows - 1) / 2) * -deep
		local y = 0
		if item[5] == "Cave" then -- shelves above each other
			y, z = 0.6 + (rows - 1 - row) * 4.9, 0
		end
		add(parts, item[1], item[2], item[3], item[4], item[5], x, y, z, lit)
	end
	scenes[name] = { parts = parts }
end

for _, place in { "Deck", "Cave" } do
	for _, detail in { "Full", "Simple", "Block" } do
		local list = {}
		for level = 1, 4 do
			for _, seed in seeds(level, place) do
				table.insert(list, { "House", level, detail, seed, place })
			end
		end
		-- Levels side by side, shapes behind each other
		local turned = {}
		for shape = 4, 1, -1 do
			for level = 1, 4 do
				table.insert(turned, list[(level - 1) * 4 + shape])
			end
		end
		sheet(`kinds_homes_{place}_{detail}`, turned, 4, 3.9, 4.4)
		if detail == "Full" then
			sheet(`kinds_homes_{place}_Night`, turned, 4, 3.9, 4.4, true)
		end
		for _, group in { "Raw", "Workshops" } do
			local kindsHere = {}
			for _, kind in kinds do
				if CityConfig[kind].Group == group and table.find(places(kind), place) then
					table.insert(kindsHere, { kind, 1, detail, 3, place })
				end
			end
			if #kindsHere > 0 then
				sheet(`kinds_{group:lower()}_{place}_{detail}`, kindsHere, if place == "Cave" then 3 else 4, 6.3, 6.2)
				if detail == "Full" then
					sheet(
						`kinds_{group:lower()}_{place}_Night`,
						kindsHere,
						if place == "Cave" then 3 else 4,
						6.3,
						6.2,
						true
					)
				end
			end
		end
	end
end
if not fs.isDir(out) then
	fs.writeDir(out)
end
fs.writeFile(`{out}/scenes.json`, serde.encode("json", scenes))
if bad > 0 then
	print(`{bad} complaints`)
	process.exit(1)
end
