-- Proves on the real parts that giants of every size can walk where the game sends them.
--     cd town && ~/tools/lune/lune run tests/walkable.luau
-- A Humanoid steps onto anything lower than its root part's underside, which is HipHeight (about 2 units) above the
-- ground. The limit here is half of that, so there is room for error.
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Loader = require("./roblox_loader")
local Config = {
	Island = Loader.Require("src/shared/Config/IslandConfig.luau"),
	World = Loader.Require("src/shared/Config/WorldConfig.luau"),
}
local Layout = Loader.Require("src/server/World/Layout.luau")
local Vector3 = roblox.Vector3

local STEP_UNITS = 1
local MAX_SLOPE = 45 -- degrees; a Humanoid's own limit is 89
local SCALES = { 4, 7 }

local root = roblox.Instance.new("Folder")
for _, name in { "Ground", "Mountain", "Nature", "Roads", "Ruins", "Moss" } do
	Loader.Require(`src/server/World/{name}.luau`).Build(root)
end

local solids, count = {}, 0
for _, part in root:GetDescendants() do
	if part.ClassName == "Part" then
		count += 1
		assert(part.Anchored, `{part.Name} is not anchored`)
		if part.CanCollide and part.Transparency < 1 then
			local size = part.Size
			local reach = math.sqrt(size.X ^ 2 + size.Y ^ 2 + size.Z ^ 2) / 2
			table.insert(
				solids,
				{ Part = part, Frame = part.CFrame, Half = size / 2, At = part.CFrame.Position, Reach = reach }
			)
		end
	end
end

-- Height where a ray straight down enters the part, starting outside or inside it.
local function enter(solid, x: number, top: number, z: number): number?
	local frame = solid.Frame
	local from = frame:PointToObjectSpace(Vector3.new(x, top, z))
	local along = frame:PointToObjectSpace(Vector3.new(x, top - 1, z)) - from
	local near, far = -math.huge, math.huge
	local function slab(at: number, step: number, half: number)
		if math.abs(step) < 1e-7 then
			if math.abs(at) > half then
				near = math.huge
			end
		else
			local a, b = (-half - at) / step, (half - at) / step
			near, far = math.max(near, math.min(a, b)), math.min(far, math.max(a, b))
		end
	end
	local half = solid.Half
	slab(from.X, along.X, half.X)
	if solid.Part.Shape.Name == "Block" then
		slab(from.Y, along.Y, half.Y)
		slab(from.Z, along.Z, half.Z)
	else -- cylinder along X
		local a = along.Y ^ 2 + along.Z ^ 2
		local b = from.Y * along.Y + from.Z * along.Z
		local c = from.Y ^ 2 + from.Z ^ 2 - half.Y ^ 2
		if a < 1e-9 then
			if c > 0 then
				return nil
			end
		else
			local root2 = b * b - a * c
			if root2 < 0 then
				return nil
			end
			near = math.max(near, (-b - math.sqrt(root2)) / a)
			far = math.min(far, (-b + math.sqrt(root2)) / a)
		end
	end
	return if near <= far then top - near else nil
end

local function groundAt(x: number, z: number): number
	local best = -math.huge
	for _, solid in solids do
		if (solid.At.X - x) ^ 2 + (solid.At.Z - z) ^ 2 <= solid.Reach ^ 2 then
			local y = enter(solid, x, 400, z)
			if y and y > best then
				best = y
			end
		end
	end
	return best
end

local failures = 0
local function check(name: string, ok: boolean, detail: string)
	print(`{if ok then "PASS" else "FAIL"}  {name}  ({detail})`)
	if not ok then
		failures += 1
	end
end

-- Walks a line of points with feet as wide as the root part (2 units); returns the highest step and the climb.
local function walk(points, scale: number): (number, number, number, string, string)
	local highest, lowest, last, where, drop = 0, 0, nil, "", ""
	for index = 1, #points - 1 do
		local from, to = points[index], points[index + 1]
		local line = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
		local side = Vector3.new(-line.Z, 0, line.X) / line.Magnitude * scale
		local steps = math.ceil(line.Magnitude)
		for step = 0, steps do
			local at = from + line * (step / steps)
			local height = math.max(
				groundAt(at.X, at.Z),
				groundAt(at.X + side.X, at.Z + side.Z),
				groundAt(at.X - side.X, at.Z - side.Z)
			)
			if last then
				if height - last > highest then
					highest, where = height - last, `{math.floor(at.X)}, {math.floor(at.Z)}`
				end
				if height - last < lowest then
					lowest, drop = height - last, `{math.floor(at.X)}, {math.floor(at.Z)}`
				end
			end
			last = height
		end
	end
	return highest, lowest, last or 0, where, drop
end

for _, scale in SCALES do
	local limit = STEP_UNITS * scale
	local mountain = Config.World.Mountain.Center
	for side = 0, 1 do
		local points = {}
		local first = Layout.PathPoint(Layout.MountainStep(1), side, 0.6)
		-- Step on from the ground in front of the first block
		local before = Layout.MountainStep(1).Angle + side * math.pi - math.rad(16)
		table.insert(points, Vector3.new(mountain.X + math.cos(before) * 136, 0, mountain.Z + math.sin(before) * 136))
		table.insert(points, first)
		for index = 2, Config.Island.Mountain.Steps do
			table.insert(points, Layout.PathPoint(Layout.MountainStep(index), side, 0.6))
		end
		table.insert(points, mountain)
		local up, down, top, where, drop = walk(points, scale)
		check(
			`mountain path {side + 1} at scale {scale}`,
			up <= limit and down >= -limit and top >= Config.World.Mountain.Height - 1,
			string.format(
				"highest step %.1f of %.1f at %s, deepest drop %.1f at %s, ends at %.0f",
				up,
				limit,
				where,
				down,
				drop,
				top
			)
		)
	end

	local function shore(name: string, center, from: number, to: number, spokes: number)
		local worst, slope, where = 0, 0, ""
		for index = 1, spokes do
			local angle = index * 2 * math.pi / spokes + 0.01
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local up, _, _, at = walk({ center + out * from, center + out * to }, scale)
			if up > worst then
				worst, where = up, at
			end
			local a, b = center + out * from, center + out * to
			for part = 0, 19 do
				local p, q = a:Lerp(b, part / 20), a:Lerp(b, (part + 1) / 20)
				local rise = groundAt(q.X, q.Z) - groundAt(p.X, p.Z)
				slope = math.max(slope, math.deg(math.atan2(rise, (q - p).Magnitude)))
			end
		end
		check(
			`{name} at scale {scale}`,
			worst <= limit and slope <= MAX_SLOPE,
			string.format("highest step %.1f of %.1f at %s, slope %.0f", worst, limit, where, slope)
		)
	end
	shore("lake shore", Config.World.Lake.Center, 4, Config.Island.LakeRim + 12, 24)
	shore("sea shore", Vector3.zero, Config.Island.SeaWall - 8, Config.Island.Shore.Top - 24, 48)
end

-- The special places can be reached from where players wake up.
for name, target in
	{
		RainValley = Config.World.RainValley.Center,
		OldMoss = Config.World.OldMoss.Position * 0.72,
		Grove1 = Config.World.Groves[1] * 0.9,
		Grove2 = Config.World.Groves[2] * 0.9,
		Grove3 = Config.World.Groves[3] * 0.92,
		Outcrop1 = Config.World.Outcrops[1] * 0.88,
		Outcrop2 = Config.World.Outcrops[2] * 0.92,
	}
do
	local up = walk({ Vector3.zero, target }, 4)
	check(`meadow to {name}`, up <= 4, string.format("highest step %.1f", up))
end

-- What the server says about water matches the ground that was built.
local wrong = 0
for x = -600, 600, 37 do
	for z = -600, 600, 41 do
		local at = Vector3.new(x, 0, z)
		if math.abs(groundAt(x, z) - Layout.BedAt(at)) > 2.5 and Layout.WaterSurfaceAt(at) then
			wrong += 1
		end
	end
end
check("water map matches the built bed", wrong == 0, `{wrong} places differ`)
check("part count", count <= 2500, `{count} parts, {#solids} solid`)

-- Old Moss's town keeps to the building rules.
local Districts = Loader.Require("src/shared/Config/DistrictConfig.luau")
local Moss = Loader.Require("src/server/World/Moss.luau")
local MossTown = Loader.Require("src/server/World/MossTown.luau")
local TownSim = Loader.Require("src/shared/Sim/TownSim.luau")
local town = MossTown.Create(-1, "Old Moss", Moss.Tier, 58)
local used, clash = {}, 0
for _, building in town.Buildings do
	local key = `{building.District}{building.Plot}`
	if used[key] or Districts[building.District].Plots[building.Plot] == nil then
		clash += 1
	end
	used[key] = true
end
local troubles = 0
for _ = 1, 3600 do
	local events = TownSim.Step(town, {
		Speed = 0,
		Impact = 0,
		Rain = 0,
		Sun = 0,
		Cold = 0,
		Submerged = 0,
		StillSeconds = 60,
		Night = true,
		Friend = false,
	}, 0.5)
	MossTown.Provide(town, 58)
	for _, event in events do
		if event.Kind == "Shortage" or event.Kind == "Left" or event.Kind == "Broken" then
			troubles += 1
		end
	end
end
check(
	"Old Moss's town",
	clash == 0 and troubles == 0 and town.Tier == Moss.Tier and town.Population <= town.Housing,
	`{#town.Buildings} buildings, {math.floor(town.Population)} of {town.Housing} people, tier {town.Tier}, mood {town.Mood}`
)

process.exit(if failures == 0 then 0 else 1)
