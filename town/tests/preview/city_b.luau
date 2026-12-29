-- Contact sheets of the models in client/City/Models, and checks of all of them: size, parts, welds, colours.
--   lune run tests/preview/city_b.luau /tmp/city-b            (then city_b.mjs draws the pictures)
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Rig = require("./golem_rig")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local Loader = Rig.Loader
local out = process.args[1] or "/tmp/city-b"
local CityConfig = Loader.Require("src/shared/Config/CityConfig.luau")
local CityStyle = Loader.Require("src/shared/Config/CityStyle.luau")
local Models = Loader.Require("src/client/City/Models/init.luau")
local CELL = 0.4
local MINE = { Services = true, Defence = true, Kingdom = true, Small = true }
local BUDGET = { Full = { 1, 22 }, Simple = { 1, 5 }, Block = { 1, 2 } }

setmetatable(CityStyle.Colors :: any, nil)
local problems: any, tally: any = {}, {}

local function dump(list, model, place, night)
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		local shape = "Block"
		if part:IsA("WedgePart") then
			shape = "Wedge"
		elseif part.Shape.Name == "Cylinder" then
			shape = "Cylinder"
		elseif part.Shape.Name == "Ball" then
			shape = "Ball"
		elseif part:FindFirstChildOfClass("SpecialMesh") then
			shape = "Ellipsoid"
		end
		local lit = night and part:GetAttribute("Window")
		local color = if lit then CityStyle.Colors.WindowNight else part.Color
		table.insert(list, {
			shape = shape,
			size = { part.Size.X, part.Size.Y, part.Size.Z },
			cf = { (place * part.CFrame):GetComponents() },
			color = { color.R, color.G, color.B },
			material = if lit then "Neon" else part.Material.Name,
			transparency = part.Transparency,
			shadow = part.CastShadow,
		})
	end
end

-- Every corner within the fit, one tree of welds, not too many parts
local function check(kind, model, detail, where, fit, most)
	local name = `{kind} {detail} {where}`
	local count, shadows = 0, 0
	local low, high = Vector3.one * 1e9, Vector3.one * -1e9
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		count += 1
		shadows += if part.CastShadow then 1 else 0
		local weld = part:FindFirstChildOfClass("Weld")
		if part ~= model.PrimaryPart then
			local held = weld and (weld.Part0.CFrame * weld.C0 * weld.C1:Inverse()).Position - part.CFrame.Position
			if held == nil or held.Magnitude > 1e-3 then
				problems[`{name}: {part.Name} is not welded in place`] = true
			end
		end
		if part:IsA("Part") and part.Shape.Name == "Cylinder" and math.abs(part.Size.Y - part.Size.Z) > 1e-3 then
			problems[`{name}: {part.Name} is an oval cylinder, which Roblox cannot draw`] = true
		end
		local round = part:IsA("Part") and (part.Shape.Name == "Ball" or part:FindFirstChildOfClass("SpecialMesh"))
		local tube = part:IsA("Part") and part.Shape.Name == "Cylinder"
		local c = part.CFrame
		local x, y, z = c.RightVector * part.Size.X / 2, c.UpVector * part.Size.Y / 2, c.LookVector * part.Size.Z / 2
		local function reach(a, b, d)
			if round then
				return math.sqrt(a * a + b * b + d * d)
			elseif tube then
				return math.abs(a) + math.sqrt(b * b + d * d)
			end
			return math.abs(a) + math.abs(b) + math.abs(d)
		end
		local r = Vector3.new(reach(x.X, y.X, z.X), reach(x.Y, y.Y, z.Y), reach(x.Z, y.Z, z.Z))
		low, high = low:Min(c.Position - r), high:Max(c.Position + r)
	end
	low, high = low / CELL, high / CELL
	local slack = 0.02
	if
		low.X < -fit.W / 2 - slack
		or high.X > fit.W / 2 + slack
		or low.Z < -fit.D / 2 - slack
		or high.Z > fit.D / 2 + slack
		or high.Y > fit.H + slack
	then
		problems[string.format(
			"%s: x %.2f..%.2f z %.2f..%.2f y %.2f..%.2f leaves %dx%dx%d",
			name,
			low.X,
			high.X,
			low.Z,
			high.Z,
			low.Y,
			high.Y,
			fit.W,
			fit.D,
			fit.H
		)] =
			true
	end
	if count > most then
		problems[`{name}: {count} parts, {most} allowed`] = true
	end
	tally[detail] = tally[detail] or {}
	tally[detail][`{kind}{if where == "Cave" then "(cave)" else ""}`] = count
	return count
end

local scenes = {}
local groups = {}
for kind, entry in CityConfig do
	if MINE[entry.Group] or process.args[2] == entry.Group then
		groups[entry.Group] = groups[entry.Group] or {}
		table.insert(groups[entry.Group], kind)
	end
end

local function sheet(name, items, detail, where, night, wide)
	local list, labels = {}, {}
	local x, z, tall, row = 0, 0, 0, 0
	local width = wide or 19
	local spots, rowDeep = {}, 0
	for _, item in items do
		local fit = CityConfig[item.Kind].Fit
		local d = if where == "Cave" then math.min(3, fit.D) else fit.D
		if x + fit.W > width then
			row += 1
			x, z, rowDeep = 0, z + rowDeep + (if where == "Cave" then 0 else 4.4), 0
		end
		table.insert(spots, { Item = item, X = x + fit.W / 2, Z = z + d / 2, Row = row, D = d, Fit = fit })
		x += fit.W + 1.2
		rowDeep = math.max(rowDeep, d)
		tall = math.max(tall, fit.H)
	end
	-- Caves stand on shelves above each other, or their back walls would hide the next row
	local shelf = where == "Cave"
	local deep = if shelf then 3 else z + rowDeep
	local floor = tall + 1
	local right = 0
	for _, spot in spots do
		right = math.max(right, spot.X + spot.Fit.W / 2)
	end
	for i, spot in spots do
		local model = Models.Build(spot.Item.Kind, spot.Item.Level or 1, detail, spot.Item.Seed or i, CELL, where)
		-- Seen from the front the first row is the farthest
		local place = CFrame.new(
			-(spot.X - right / 2) * CELL,
			if shelf then (row - spot.Row) * floor * CELL else 0,
			if shelf then 0 else (deep / 2 - spot.Z) * CELL
		)
		dump(list, model, place, night)
		if where == "Cave" then
			local fit = spot.Fit
			table.insert(list, {
				shape = "Block",
				size = { (fit.W + 0.6) * CELL, fit.H * CELL, 0.2 * CELL },
				cf = { (place * CFrame.new(0, fit.H / 2 * CELL, (spot.D / 2 + 0.15) * CELL)):GetComponents() },
				color = { 0.42, 0.32, 0.28 },
				material = "SmoothPlastic",
				transparency = 0,
				shadow = false,
			})
		end
		local big = if CityConfig[spot.Item.Kind].Group == "Kingdom" then 45 else BUDGET.Full[2]
		check(spot.Item.Kind, model, detail, where, {
			W = spot.Fit.W,
			D = spot.D,
			H = spot.Fit.H,
		}, if detail == "Full" then big else BUDGET[detail][2])
	end
	scenes[name] = {
		parts = list,
		labels = labels,
		width = right * CELL,
		deep = deep * CELL,
		tall = (if shelf then tall + row * floor else tall) * CELL,
	}
end

for group, kinds in groups do
	table.sort(kinds, function(a, b)
		return CityConfig[a].Order < CityConfig[b].Order
	end)
	for _, where in { "Deck", "Cave" } do
		local items = {}
		for _, kind in kinds do
			local place = CityConfig[kind].Place
			if place == "Any" or place == where then
				if kind == "Keep" then
					for level = 1, 4 do
						table.insert(items, { Kind = kind, Level = level })
					end
				else
					table.insert(items, { Kind = kind })
				end
			end
		end
		for _, detail in { "Full", "Simple", "Block" } do
			sheet(`kinds{group}{where}{detail}`, items, detail, where, false, if group == "Small" then 13 else nil)
		end
		sheet(`kinds{group}{where}Night`, items, "Full", where, true, if group == "Small" then 13 else nil)
	end
	-- Closer pictures
	for _, kind in kinds do
		for _, where in { "Deck", "Cave" } do
			local place = CityConfig[kind].Place
			if place == "Any" or place == where then
				local items = {}
				for level = 1, if kind == "Keep" then 4 else 1 do
					table.insert(items, { Kind = kind, Level = level })
				end
				sheet(`kinds_{kind}{if where == "Cave" then "Cave" else ""}`, items, "Full", where, false)
			end
		end
	end
end

if Models.Wall then
	-- A walled yard with a gate, towers and every kind of joint; and a bridge over a moat
	for _, detail in { "Full", "Simple", "Block" } do
		local list = {}
		local map = {
			"...............",
			".######G######.",
			".#.....r.....#.",
			".#...#.r..#..#.",
			".#..###r.....#.",
			".#...#.r..##.#.",
			".#.....r.....#.",
			".######r######.",
			"wwwwwwwBwwwwwww",
			".......r.......",
		}
		local rows, columns = #map, #map[1]
		local function get(c, r)
			if r < 1 or r > rows or c < 1 or c > columns then
				return "."
			end
			return map[r]:sub(c, c)
		end
		local most = 0
		for r = 1, rows do
			for c = 1, columns do
				local what = get(c, r)
				-- Row 1 is at the back: the camera looks from -Z
				local place = CFrame.new((c - columns / 2 - 0.5) * CELL, 0, (rows / 2 - r + 0.5) * CELL)
				local function wall(dc, dr)
					local other = get(c + dc, r + dr)
					return other == "#" or other == "G" or (r == 2 and other == "G")
				end
				if what == "#" then
					local mask = (if wall(0, -1) then 1 else 0)
						+ (if wall(1, 0) then 2 else 0)
						+ (if wall(0, 1) then 4 else 0)
						+ (if wall(-1, 0) then 8 else 0)
					local model = Models.Wall(mask, detail, CELL)
					local count = 0
					for _, part in model:GetChildren() do
						count += if part:IsA("BasePart") then 1 else 0
					end
					most = math.max(most, count)
					dump(list, model, place, false)
				elseif what == "G" then
					dump(list, Models.Build("Gatehouse", 1, detail, 1, CELL, "Deck"), place, false)
				elseif what == "B" then
					dump(list, Models.Bridge(CELL, detail), place, false)
				end
				local color = if what == "w" or what == "B"
					then CityStyle.Colors.Water
					elseif what == "r" then CityStyle.Colors.Path
					else CityStyle.Colors.Grass
				table.insert(list, {
					shape = "Block",
					size = { CELL, 0.1, CELL },
					cf = {
						(place * CFrame.new(0, if what == "w" or what == "B" then -0.1 else -0.05, 0)):GetComponents(),
					},
					color = { color.R, color.G, color.B },
					material = "SmoothPlastic",
					transparency = 0,
					shadow = false,
				})
			end
		end
		scenes[`kindsWall{detail}`] =
			{ parts = list, labels = {}, width = columns * CELL, deep = rows * CELL, tall = 3 * CELL }
		print(`wall {detail}: at most {most} parts a cell`)
	end
end

if not fs.isDir(out) then
	fs.writeDir(out)
end
fs.writeFile(out .. "/scenes.json", serde.encode("json", scenes))
for detail, list in tally do
	local line = {}
	for name, count in list do
		table.insert(line, `{name}={count}`)
	end
	table.sort(line)
	print(detail, table.concat(line, " "))
end
for line in problems do
	print("PROBLEM", line)
end
print(next(problems) and "see problems above" or "all fit")
