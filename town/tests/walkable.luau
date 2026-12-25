-- Proves on the real land and parts that golems of every size can get to every place of the overworld, and that what is
-- built stands where it should.
--     cd town && lune run tests/walkable.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Loader = require("./roblox_loader")
local Stage = require("./world_stage")
local Config = {
	Battle = Loader.Require("src/shared/Config/BattleConfig.luau"),
	Deed = Loader.Require("src/shared/Config/DeedConfig.luau"),
	Discovery = Loader.Require("src/shared/Config/DiscoveryConfig.luau"),
	Island = Loader.Require("src/shared/Config/IslandConfig.luau"),
	Realm = Loader.Require("src/shared/Config/RealmConfig.luau"),
	Region = Loader.Require("src/shared/Config/RegionConfig.luau"),
	World = Loader.Require("src/shared/Config/WorldConfig.luau"),
}
local Land = Loader.Require("src/shared/World/Land.luau")
local Layout = Loader.Require("src/server/World/Layout.luau")
local Weather = Loader.Require("src/shared/World/Weather.luau")
local Vector3 = roblox.Vector3

local STEP_UNITS = 1 -- a Humanoid steps onto what is lower than HipHeight, about 2 units; half of that is sure
local HEIGHT_UNITS = 5.2
local WIDE_UNITS = 1 -- half the width of the box a body bumps with
local STEEP = 1.1 -- rise over run a golem still walks up well

local failures = 0
local function check(name: string, ok: boolean, detail: string)
	print(`{if ok then "PASS" else "FAIL"}  {name}  ({detail})`)
	if not ok then
		failures += 1
	end
end

local world = Stage.Build()
local root = world.Root
Loader.Require("src/server/World/Isle.luau").Build(root)

local solids, count, always = {}, 0, 0
for _, part in root:GetDescendants() do
	if part.ClassName == "Part" then
		count += 1
		local held = part:FindFirstChildOfClass("Weld") or part:FindFirstChildOfClass("Motor6D")
		assert(part.Anchored or held, `{part.Name} is not anchored`)
		if part.CanCollide then
			local size = part.Size
			table.insert(solids, {
				Part = part,
				Frame = part.CFrame,
				Half = size / 2,
				At = part.CFrame.Position,
				Reach = size.Magnitude / 2,
			})
		end
	end
end
for _, model in root:GetDescendants() do
	if model.ClassName == "Model" and model.ModelStreamingMode.Name == "Persistent" and model.Name ~= "BattleIsle" then
		for _, part in model:GetDescendants() do
			always += if part.ClassName == "Part" then 1 else 0
		end
	end
end

local function countParts(folder): number
	local parts = 0
	for _, item in folder:GetDescendants() do
		parts += if item.ClassName == "Part" then 1 else 0
	end
	return parts
end

-- Height where a ray straight down enters the part, starting outside or inside it.
local function enter(solid, x: number, top: number, z: number): (number?, number?)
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
	if near > far then
		return nil
	end
	return top - near, top - far
end

local SQUARE = 24
local squares = {}
for _, solid in solids do
	for column = (solid.At.X - solid.Reach) // SQUARE, (solid.At.X + solid.Reach) // SQUARE do
		for row = (solid.At.Z - solid.Reach) // SQUARE, (solid.At.Z + solid.Reach) // SQUARE do
			local key = column * 100000 + row
			squares[key] = squares[key] or {}
			table.insert(squares[key], solid)
		end
	end
end

-- The top of the highest part here, for Battle Isle
local function groundAt(x: number, z: number): number
	local best = -math.huge
	for _, solid in squares[x // SQUARE * 100000 + z // SQUARE] or {} do
		if (solid.At.X - x) ^ 2 + (solid.At.Z - z) ^ 2 <= solid.Reach ^ 2 then
			local y = enter(solid, x, 1100, z)
			if y and y > best then
				best = y
			end
		end
	end
	return best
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

-- Walking ----------------------------------------------------------------------------------------------------------
-- The world as cells. In each the land and every solid part are spans from low to high; a body stands on top of a
-- span when nothing is in the way of its box above it.
local CELL = 12
local spans = {}
local function spansAt(i: number, k: number)
	local key = i * 100000 + k
	local list = spans[key]
	if list == nil then
		local x, z = i * CELL, k * CELL
		list = { { -1000, Land.HeightAt(x, z) } }
		for _, solid in squares[x // SQUARE * 100000 + z // SQUARE] or {} do
			if (solid.At.X - x) ^ 2 + (solid.At.Z - z) ^ 2 <= solid.Reach ^ 2 then
				local high, low = enter(solid, x, 1100, z)
				if high then
					table.insert(list, { low, high })
				end
			end
		end
		spans[key] = list
	end
	return list
end

-- Where a body that comes with its feet at `from` stands in this cell; nil when it can't.
local function standAt(i: number, k: number, from: number, scale: number): number?
	local best = nil
	for _, span in spansAt(i, k) do
		local top = span[2]
		if top <= from + math.max(STEP_UNITS * scale, CELL * STEEP) and (best == nil or top > best) then
			best = top
		end
	end
	if best == nil or best < from - 60 then
		return nil
	end
	local reach = math.ceil(WIDE_UNITS * scale / CELL - 0.5)
	for di = -reach, reach do
		for dk = -reach, reach do
			for _, span in spansAt(i + di, k + dk) do
				-- The shoulders: above what it steps over, on the slope it stands on
				local ledge = best
					+ math.max(STEP_UNITS * scale, CELL * STEEP)
					+ (math.abs(di) + math.abs(dk)) * CELL * 0.8
				if span[2] > ledge and span[1] < best + HEIGHT_UNITS * scale then
					return nil
				end
			end
		end
	end
	return best
end

-- Everywhere a body gets to from the meadow
local function wander(scale: number)
	local feet = { [0] = Land.HeightAt(0, 0) }
	local queue, first = { { 0, 0 } }, 1
	while first <= #queue do
		local i, k = queue[first][1], queue[first][2]
		first += 1
		local from = feet[i * 100000 + k]
		for _, way in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local ni, nk = i + way[1], k + way[2]
			local key = ni * 100000 + nk
			if feet[key] == nil and Land.IsInside(ni * CELL, nk * CELL) then
				local at = standAt(ni, nk, from, scale)
				if at then
					feet[key] = at
					table.insert(queue, { ni, nk })
				end
			end
		end
	end
	return feet, #queue
end

local function arrives(feet, at, radius: number): (boolean, number)
	local best = math.huge
	local around = math.ceil(radius / CELL)
	local ci, ck = math.round(at.X / CELL), math.round(at.Z / CELL)
	for i = ci - around, ci + around do
		for k = ck - around, ck + around do
			local y = feet[i * 100000 + k]
			if y and math.abs(y - at.Y) < 45 then
				best = math.min(best, math.sqrt((i * CELL - at.X) ^ 2 + (k * CELL - at.Z) ^ 2))
			end
		end
	end
	return best <= radius, best
end

for _, scale in { 4, 14 } do
	local feet, reached = wander(scale)
	check(`most of the world is open at scale {scale}`, reached > 80000, `{reached} cells of {CELL} studs`)
	for id, discovery in Config.Discovery do
		if discovery.Deed then
			continue -- a rune: given by a deed, no place to walk to
		end
		local ok, near = arrives(feet, discovery.Position, discovery.Radius)
		check(`{id} at scale {scale}`, ok, string.format("%.0f studs away of %d", near, discovery.Radius))
	end
	for index, gather in Config.World.Gathers do
		local ok, near = arrives(feet, gather.At, Config.World.GatherRadius)
		check(`{gather.Good} {index} at scale {scale}`, ok, string.format("%.0f studs away", near))
	end
	check(`the Deep's door at scale {scale}`, arrives(feet, Vector3.new(-86, 0, 34), 80), "")
end

-- Bridges ----------------------------------------------------------------------------------------------------------
-- The ground of a golem that walks over one: the land or what is solid on it, whichever is higher
local function footing(x: number, z: number): number
	return math.max(groundAt(x, z), Land.HeightAt(x, z))
end

check("bridges", #Land.Bridges >= 12, `{#Land.Bridges}`)
for index, bridge in Land.Bridges do
	local flat = Vector3.new(bridge.To.X - bridge.From.X, 0, bridge.To.Z - bridge.From.Z)
	local long, way = flat.Magnitude, flat.Unit
	local side = Vector3.new(-way.Z, 0, way.X)
	local step, sunk, where, off, high = 0, 0, "", 0, ""
	-- In the middle and near both rails, as the feet of small and big golems go
	for _, lane in { -6, -3, 0, 3, 6 } do
		local last: number? = nil
		for along = -24, long + 24, 0.5 do
			local x = bridge.From.X + way.X * along + side.X * lane
			local z = bridge.From.Z + way.Z * along + side.Z * lane
			local height = footing(x, z)
			if last and math.abs(height - last) > step then
				step, where = math.abs(height - last), string.format("%.0f, %.0f", x, z)
			end
			last = height
			if along > 0.1 and along < long - 0.1 then
				local deck = Land.WayAt(x, z)
				sunk = math.max(sunk, deck - height)
				local over = height - math.max(deck, Land.HeightAt(x, z))
				if over > off then
					off, high = over, string.format(" at %.0f, %.0f", x, z)
				end
			end
		end
	end
	check(
		`bridge {index} in {bridge.Region} carries a golem from bank to bank`,
		step <= 1 and sunk < 0.3 and off < 0.6,
		string.format("step %.2f at %s, %.2f under and %.2f over the way%s", step, where, sunk, off, high)
	)
end

-- Kingdoms ---------------------------------------------------------------------------------------------------------
-- A body is a round post as wide as its root and torso: it bumps into what is higher than its hips and lower than its head.
local HIPS, HALF = 2, 1
local FINE, ROOM = 2, 80
local function yard(realm, scale: number, shut: boolean): (boolean, number)
	local near = {}
	for _, solid in solids do
		if (solid.At.X - realm.X) ^ 2 + (solid.At.Z - realm.Z) ^ 2 < (ROOM + solid.Reach) ^ 2 then
			table.insert(near, { Frame = solid.Frame, Half = solid.Half, At = solid.At })
		end
	end
	if shut then
		local gate = Vector3.new(realm.Gate[1], realm.Y + 7, realm.Gate[2])
		table.insert(near, {
			Frame = Loader.Environment.CFrame.lookAt(gate, Vector3.new(realm.X, gate.Y, realm.Z)),
			Half = Vector3.new(9, 8, 2),
			At = gate,
		})
	end
	local function free(x: number, z: number): boolean
		local ground = footing(x, z)
		for _, solid in near do
			local at = solid.Frame:PointToObjectSpace(Vector3.new(x, solid.At.Y, z))
			local dx = math.max(0, math.abs(at.X) - solid.Half.X)
			local dz = math.max(0, math.abs(at.Z) - solid.Half.Z)
			if
				dx * dx + dz * dz < (HALF * scale) ^ 2
				and solid.At.Y + solid.Half.Y > Land.HeightAt(x, z) + HIPS * scale
				and solid.At.Y - solid.Half.Y < ground + HEIGHT_UNITS * scale
			then
				return false
			end
		end
		return true
	end
	-- From the middle of the yard outward
	local size = ROOM // FINE
	local been, queue, first, out = { [0] = true }, { { 0, 0 } }, 1, false
	while first <= #queue do
		local i, k = queue[first][1], queue[first][2]
		first += 1
		if i * i + k * k > (66 / FINE) ^ 2 then
			out = true
			continue
		end
		for _, step in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local ni, nk = i + step[1], k + step[2]
			local key = ni * 1000 + nk
			if not been[key] and math.max(math.abs(ni), math.abs(nk)) <= size then
				been[key] = true
				if free(realm.X + ni * FINE, realm.Z + nk * FINE) then
					table.insert(queue, { ni, nk })
				end
			end
		end
	end
	return out, #queue
end
for id, realm in Config.Realm.Realms do
	for _, scale in { 1, 2.5, 4, 5.5, 5.8, 6.9, 7.1, 7.5, 8.3, 10.5, 14 } do
		local tall = math.round(scale * HEIGHT_UNITS)
		check(`{id}: a golem {tall} tall goes in and out`, (yard(realm, scale, false)), "")
		if scale <= 5.8 then
			local over, cells = yard(realm, scale, true)
			check(`{id}: only through the gate when he is {tall} tall`, not over, `{cells} cells inside`)
		end
	end
end

-- Places -----------------------------------------------------------------------------------------------------------

for id, discovery in Config.Discovery do
	local at = discovery.Position
	check(
		`{id} stands on its ground, in its region`,
		math.abs(Land.HeightAt(at.X, at.Z) - at.Y) < 1.5
			and Land.RegionAt(at.X, at.Z) == discovery.Region
			and Layout.DiscoveryAt(at + Vector3.new(0, 12, 0)) == (if discovery.Deed then nil else id),
		string.format("ground %.1f, region %s", Land.HeightAt(at.X, at.Z), tostring(Land.RegionAt(at.X, at.Z)))
	)
	for other, place in Config.Discovery do
		if other > id then
			local gap = Layout.FlatDistance(at, place.Position) - discovery.Radius - place.Radius
			check(`{id} and {other} apart`, gap > 0, `{gap}`)
		end
	end
end
for index, gather in Config.World.Gathers do
	local ground = Land.HeightAt(gather.At.X, gather.At.Z)
	check(`{gather.Good} {index} on its ground`, math.abs(ground - gather.At.Y) < 2.5, `{ground}`)
end
local ways = {}
for _, discovery in Config.Discovery do
	if discovery.Waystone then
		ways[discovery.Region] = true
	end
end
for id in Config.Region.Regions do
	check(`{id} has a waystone`, ways[id] == true, "")
end
check(
	"nothing to find where golems wake up or fight",
	Layout.DiscoveryAt(Vector3.new(0, 12, 0)) == nil
		and Layout.DiscoveryAt(Config.Battle.Rules.Isle.Center + Vector3.new(0, 12, 0)) == nil,
	""
)

-- Weather
local summit = Config.Discovery.SummitChair.Position
local fen = Weather.CloudAt(1, 0)
check(
	"cold on the summit, not on the meadow, not in the Deep",
	Weather.ColdAt(summit) == 1
		and Weather.ColdAt(Vector3.zero) == 0
		and Weather.ColdAt(Vector3.new(0, 1212, 4500)) == 0,
	""
)
check(
	"wind on the Downs",
	Weather.WindAt(Config.Discovery.WayDowns.Position) > 0.5 and Weather.WindAt(Vector3.zero) == 0,
	""
)
check(
	"rain under a cloud, not over it",
	Weather.RainUnder(fen, fen - Vector3.new(0, 100, 0)) == 1
		and Weather.RainUnder(fen, fen + Vector3.new(0, 9, 0)) == 0,
	""
)

-- Budgets
-- Only what is near is sent to a player, so the whole may be large. What a phone draws is held in detail_run.
check("parts in all", count <= 16000, `{count}, {#solids} solid`)
check("parts that are always loaded", always <= 700, `{always}`)
for id in Config.Region.Regions do
	local parts = countParts(root:FindFirstChild(id))
	for place, discovery in Config.Discovery do
		if discovery.Region == id and not discovery.Deed then
			parts += countParts(root.Discoveries:FindFirstChild(place))
		end
	end
	for deed, region in Config.Deed.RegionOf do
		if region == id then
			parts += countParts(root.Deeds:FindFirstChild(deed))
		end
	end
	check(`parts of {id}`, parts <= 1800, `{parts}`)
end

-- Battle Isle
local isle, shape = Config.Battle.Rules.Isle, Config.Island.Isle
local floor = isle.Center.Y
local SMALLEST = Config.Battle.Rules.Size.From -- of the bodies that fight there
for index = 1, shape.Spawns do
	local frame = Layout.IsleSpawn(index)
	local at = frame.Position
	local high, low = -math.huge, math.huge
	for _, offset in { { 0, 0 }, { 28, 0 }, { -28, 0 }, { 0, 28 }, { 0, -28 } } do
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
	-- To the middle and to the edge, steps so small that nobody notices them
	local up = walk({ at, isle.Center }, SMALLEST)
	local edgeUp, edgeDown = walk({ at, isle.Center + out * (isle.Radius - 4) }, SMALLEST)
	local beyond = isle.Center + out * (isle.Radius + 3)
	local look = (isle.Center - at).Unit
	check(
		`isle spawn {index}`,
		math.abs(high - floor) < 0.3
			and math.abs(low - floor) < 0.3
			and near >= 180
			and up <= SMALLEST / 4
			and edgeUp <= SMALLEST / 4
			and edgeDown >= -SMALLEST / 4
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
		and Layout.WaterSurfaceAt(Vector3.new(0, 0, -950)) ~= nil,
	"no ground, no water"
)
check("isle parts", countParts(root.BattleIsle) <= 350, `{countParts(root.BattleIsle)}`)

process.exit(if failures == 0 then 0 else 1)
