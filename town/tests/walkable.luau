-- Proves on the real parts that giants of every size can walk where the game sends them.
--     cd town && ~/tools/lune/lune run tests/walkable.luau
-- A Humanoid steps onto anything lower than its root part's underside, which is HipHeight (about 2 units) above the
-- ground. The limit here is half of that, so there is room for error.
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Loader = require("./roblox_loader")
local Config = {
	Battle = Loader.Require("src/shared/Config/BattleConfig.luau"),
	Discovery = Loader.Require("src/shared/Config/DiscoveryConfig.luau"),
	Island = Loader.Require("src/shared/Config/IslandConfig.luau"),
	World = Loader.Require("src/shared/Config/WorldConfig.luau"),
}
local Layout = Loader.Require("src/server/World/Layout.luau")
local Vector3 = roblox.Vector3

local STEP_UNITS = 1
local MAX_SLOPE = 45 -- degrees; a Humanoid's own limit is 89
local SCALES = { 4, 7 }

local root = roblox.Instance.new("Folder")
for _, name in { "Ground", "Mountain", "Nature", "Roads", "Ruins", "Moss", "Discoveries", "Isle" } do
	Loader.Require(`src/server/World/{name}.luau`).Build(root)
end

local solids, count = {}, 0
for _, part in root:GetDescendants() do
	if part.ClassName == "Part" then
		count += 1
		-- Old Moss's stones hang on his anchored body, which is solid and not seen
		local held = part:FindFirstChildOfClass("Weld") or part:FindFirstChildOfClass("Motor6D")
		assert(part.Anchored or held, `{part.Name} is not anchored`)
		if part.CanCollide and (part.Transparency < 1 or part:FindFirstAncestor("Old Moss")) then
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
	elseif solid.Part.Shape.Name == "Ball" then
		local b = from:Dot(along)
		local root2 = b * b - (from:Dot(from) - half.X ^ 2)
		if root2 < 0 then
			return nil
		end
		near, far = -b - math.sqrt(root2), -b + math.sqrt(root2)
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

-- Which parts can lie under a place: by squares, so that not every part is asked about every step
local SQUARE = 24
local squares = {}
for _, solid in solids do
	for column = (solid.At.X - solid.Reach) // SQUARE, (solid.At.X + solid.Reach) // SQUARE do
		for row = (solid.At.Z - solid.Reach) // SQUARE, (solid.At.Z + solid.Reach) // SQUARE do
			local key = column * 10000 + row
			squares[key] = squares[key] or {}
			table.insert(squares[key], solid)
		end
	end
end

local function groundAt(x: number, z: number): number
	local best = -math.huge
	for _, solid in squares[x // SQUARE * 10000 + z // SQUARE] or {} do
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
check("part count", count <= 3400, `{count} parts, {#solids} solid`)

local function countParts(folder): number
	local parts = 0
	for _, item in folder:GetDescendants() do
		parts += if item.ClassName == "Part" then 1 else 0
	end
	return parts
end

-- Discoveries: a giant gets there from the meadow, stands on clear ground in front of it, and is counted as there.
local ROUTES = {
	-- Around hills and the lake where the straight line would climb or swim
	HatStump = { Vector3.new(-105, 0, 230), Vector3.new(-90, 0, 395) },
	SingingStones = { Vector3.new(-80, 0, 150) },
	FireflyHollow = { Vector3.new(40, 0, -230), Vector3.new(0, 0, -320) },
}
local STAND = { SummitChair = Vector3.new(0, 0, -12), SunkenBell = Vector3.new(0, 0, -20) }
for id, discovery in Config.Discovery do
	local home = discovery.Position
	local toMeadow = Vector3.new(-home.X, 0, -home.Z).Unit
	local spot = home + (STAND[id] or toMeadow * discovery.Radius * 0.85)
	for _, scale in SCALES do
		local up, down, height, where = 0, 0, groundAt(spot.X, spot.Z), ""
		if id ~= "SummitChair" then -- the mountain paths above end on the summit
			local points = { Vector3.zero }
			for _, point in ROUTES[id] or {} do
				table.insert(points, point)
			end
			table.insert(points, spot)
			up, down, height, where = walk(points, scale)
		end
		local there = Layout.DiscoveryAt(Vector3.new(spot.X, height + 3 * scale, spot.Z)) == id
		check(
			`{id} at scale {scale}`,
			up <= STEP_UNITS * scale
				and there
				and math.abs(height - home.Y) < 3
				and groundAt(spot.X, spot.Z) > home.Y - 1,
			string.format("highest step %.1f %s, ground %.1f, found %s", up, where, height, tostring(there))
		)
	end
end
-- A swimmer above the bell is near enough: nobody has to know how to dive
local bell = Config.Discovery.SunkenBell.Position
for _, scale in SCALES do
	local afloat = Vector3.new(bell.X + 10, Config.World.WaterLevel + scale, bell.Z)
	check(`swimming over the bell at scale {scale}`, Layout.DiscoveryAt(afloat) == "SunkenBell", tostring(afloat))
end
check(
	"no discovery at the spawn or on the isle",
	Layout.DiscoveryAt(Vector3.new(0, 12, 0)) == nil
		and Layout.DiscoveryAt(Config.Battle.Rules.Isle.Center + Vector3.new(0, 12, 0)) == nil,
	""
)

-- Points spread through a part, to see whether two parts share space
local function points(part)
	local list, half = {}, part.Size / 2
	for x = -1, 1, 0.5 do
		for y = -1, 1, 0.5 do
			for z = -1, 1, 0.5 do
				local at = Vector3.new(x * half.X, y * half.Y, z * half.Z)
				local round = part.Shape.Name ~= "Block"
				if not round or math.sqrt((at.Y / half.Y) ^ 2 + (at.Z / half.Z) ^ 2) <= 1 then
					table.insert(list, part.CFrame:PointToWorldSpace(at))
				end
			end
		end
	end
	return list
end
local function holds(part, list): boolean
	local half = part.Size / 2
	for _, point in list do
		local at = part.CFrame:PointToObjectSpace(point)
		if math.abs(at.X) < half.X and math.abs(at.Y) < half.Y and math.abs(at.Z) < half.Z then
			if part.Shape.Name == "Block" or math.sqrt(at.Y ^ 2 + at.Z ^ 2) < half.Y then
				return true
			end
		end
	end
	return false
end
local others = {}
for _, name in { "Nature", "Roads", "Ruins", "Old Moss" } do
	for _, part in root:FindFirstChild(name):GetDescendants() do
		-- Region floors are flat colours on the ground; everything else is in the way
		local floor = part.ClassName == "Part"
			and part.Shape.Name == "Cylinder"
			and part.Size.Y > 40
			and part.Name ~= "Hill"
		if part.ClassName == "Part" and not floor then
			table.insert(others, { Part = part, Name = `{name}.{part.Name}`, Points = points(part) })
		end
	end
end
for _, place in root:FindFirstChild("Discoveries"):GetChildren() do
	local clashes, first = 0, ""
	local center = Config.Discovery[place.Name].Position
	for _, part in place:GetDescendants() do
		if part.ClassName ~= "Part" then
			continue
		end
		local mine = points(part)
		local reach = part.Size.Magnitude / 2
		for _, other in others do
			local gap = (other.Part.CFrame.Position - part.CFrame.Position).Magnitude
			if
				gap < reach + other.Part.Size.Magnitude / 2 and (holds(other.Part, mine) or holds(part, other.Points))
			then
				clashes += 1
				first = `{part.Name} in {other.Name} at {part.CFrame.Position}`
			end
		end
	end
	check(`{place.Name} stands clear`, clashes == 0, `{clashes} overlaps {first}`)
	local furthest = 0
	for _, part in place:GetDescendants() do
		if part.ClassName == "Part" then
			furthest = math.max(furthest, Layout.FlatDistance(part.CFrame.Position, center))
		end
	end
	check(`{place.Name} fits its radius`, furthest <= Config.Discovery[place.Name].Radius, `{math.ceil(furthest)}`)
end
check("discovery parts", countParts(root.Discoveries) <= 500, `{countParts(root.Discoveries)}`)

-- Battle Isle
local isle, shape = Config.Battle.Rules.Isle, Config.Island.Isle
local floor = isle.Center.Y
for index = 1, shape.Spawns do
	local frame = Layout.IsleSpawn(index)
	local at = frame.Position
	local high, low = -math.huge, math.huge
	for _, offset in { { 0, 0 }, { 14, 0 }, { -14, 0 }, { 0, 14 }, { 0, -14 } } do
		local y = groundAt(at.X + offset[1], at.Z + offset[2])
		high, low = math.max(high, y), math.min(low, y)
	end
	local near = math.huge
	for other = 1, shape.Spawns do
		if other ~= index then
			near = math.min(near, (Layout.IsleSpawn(other).Position - at).Magnitude)
		end
	end
	local out = (at - isle.Center).Unit
	-- To the middle and to the edge, small enough steps for even a body of normal size
	local up = walk({ at, isle.Center }, 7)
	local edgeUp, edgeDown = walk({ at, isle.Center + out * (isle.Radius - 2) }, 7)
	local beyond = isle.Center + out * (isle.Radius + 3)
	local look = (isle.Center - at).Unit
	check(
		`isle spawn {index}`,
		math.abs(high - floor) < 0.3
			and math.abs(low - floor) < 0.3
			and near >= 90
			and up <= 1
			and edgeUp <= 1
			and edgeDown >= -1
			and groundAt(beyond.X, beyond.Z) == -math.huge
			and look:Dot(Loader.Environment.CFrame.lookAt(at, isle.Center).LookVector) > 0.99
			and frame.LookVector:Dot(look) > 0.99
			and Layout.IsOnIsle(at + Vector3.new(0, 12, 0)),
		string.format("ground %.2f to %.2f, next %.0f away, highest step %.2f", low, high, near, math.max(up, edgeUp))
	)
end
local lost = isle.Center + Vector3.new(0, -40, 0)
check(
	"beside and under the isle",
	not Layout.IsOnIsle(isle.Center + Vector3.new(isle.Radius + 1, 12, 0))
		and not Layout.IsOnIsle(lost)
		and Layout.WaterSurfaceAt(lost) == nil
		and Layout.WaterSurfaceAt(Vector3.new(0, 0, -600)) ~= nil,
	"no ground, no water"
)
check("isle parts", countParts(root.BattleIsle) <= 350, `{countParts(root.BattleIsle)}`)

-- Old Moss's town keeps to the building rules.
local Cave = Loader.Require("src/shared/Cave.luau")
local Districts = Loader.Require("src/shared/Config/DistrictConfig.luau")
local Moss = Loader.Require("src/server/World/Moss.luau")
local MossTown = Loader.Require("src/server/World/MossTown.luau")
local TownSim = Loader.Require("src/shared/Sim/TownSim.luau")
local town = MossTown.Create(-1, "Old Moss", Moss.Tier, 58)
local used, clash = {}, 0
for _, building in town.Buildings do
	local key = `{building.District}{building.Plot}`
	local shape = Cave.Shape(building.District)
	if shape then
		local others = table.clone(town.Buildings)
		table.remove(others, table.find(others, building))
		local dug = town.Caves[building.District].Dug
		if not Cave.Fits(shape, dug, others, building.District, building.Kind, building.Plot) then
			clash += 1
		end
	end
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
