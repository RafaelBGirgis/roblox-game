--!strict
--!native
-- The shape of the overworld: how high the ground is anywhere, what it is made of, and which region it belongs to.
-- Pure numbers, the same on server, clients and in tests. The ground itself is Terrain, written by World/Ground.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared.Config
local DiscoveryConfig = require(Config.DiscoveryConfig)
local HamletRules = require(Shared.HamletRules)
local RealmConfig = require(Config.RealmConfig)
local RegionConfig = require(Config.RegionConfig)
local WorldConfig = require(Config.WorldConfig)

export type RegionId = RegionConfig.RegionId
export type Ground =
	"Grass"
	| "Lush"
	| "Dry"
	| "Forest"
	| "Mud"
	| "Sand"
	| "Red"
	| "RedRock"
	| "Rock"
	| "Snow"
	| "Road"
	| "Bed"
	| "Chalk"
-- What the terrain shows: a kind of ground, or one of the finer covers that are only for the eye
export type Cover = Ground | "Meadow" | "Moss" | "Soil" | "Ice" | "Frost" | "Short" | "Crag"
-- Where a road crosses water: the two ends of the deck, on dry ground
export type Bridge = { From: Vector3, To: Vector3, Region: RegionId }

type Segment = { AX: number, AZ: number, DX: number, DZ: number, Long: number, Of: number }
-- A piece of a road with the height of its surface at both ends. Open pieces lie over water, under a bridge.
type Grade = {
	AX: number,
	AZ: number,
	DX: number,
	DZ: number,
	Long: number,
	From: number,
	Rise: number,
	Open: boolean,
	Head: boolean, -- a bridge begins at its first end
	Tail: boolean, -- and at its last
}

local SEED = RegionConfig.Seed
local LEVEL: number = WorldConfig.WaterLevel
local BED = -44 -- of the sea
local BUCKET = 128
local HAMLET_EDGE = 6 -- a voxel and the length of the blades
local WARP = 230 -- how far the borders of regions wander

-- Head and Tail: how much longer it is than its line at each end
export type Ramp = { From: Vector3, To: Vector3, Head: number, Tail: number, Landing: boolean }

local Land = { SeaBed = BED, Bridges = {} :: { Bridge }, Stair = {} :: { Ramp } }

local noise = math.noise
local clamp, floor, sqrt, max, min = math.clamp, math.floor, math.sqrt, math.max, math.min

local function smooth(from: number, to: number, value: number): number
	local share = clamp((value - from) / (to - from), 0, 1)
	return share * share * (3 - 2 * share)
end

-- Regions as lists, because this runs for hundreds of thousands of places ------------------------------------------

local ids: { RegionId } = {}
for id in RegionConfig.Regions do
	table.insert(ids, id)
end
table.sort(ids, function(a, b)
	return RegionConfig.Regions[a].Order < RegionConfig.Regions[b].Order
end)
local regions: { RegionConfig.Region } = {}
for index, id in ids do
	regions[index] = RegionConfig.Regions[id]
end

-- Rivers and roads are cut into short segments, sorted into squares ------------------------------------------------

local function curve(points: { { number } }, pieces: number): { { number } }
	local made: { { number } } = {}
	for index = 1, #points - 1 do
		local a = points[max(1, index - 1)]
		local b, c = points[index], points[index + 1]
		local d = points[min(#points, index + 2)]
		for piece = 0, pieces - 1 do
			local t = piece / pieces
			local at = {}
			for axis = 1, 2 do
				at[axis] = 0.5
					* (
						2 * b[axis]
						+ (c[axis] - a[axis]) * t
						+ (2 * a[axis] - 5 * b[axis] + 4 * c[axis] - d[axis]) * t * t
						+ (3 * b[axis] - a[axis] - 3 * c[axis] + d[axis]) * t * t * t
					)
			end
			table.insert(made, at)
		end
	end
	table.insert(made, points[#points])
	return made
end

local function key(x: number, z: number): number
	return floor(x / BUCKET) * 4096 + floor(z / BUCKET)
end

local function buckets(lines: { { { number } } }, reachOf: (number) -> number): { [number]: { Segment } }
	local map: { [number]: { Segment } } = {}
	for of, line in lines do
		local reach = reachOf(of)
		for index = 1, #line - 1 do
			local a, b = line[index], line[index + 1]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local segment = { AX = a[1], AZ = a[2], DX = dx, DZ = dz, Long = max(1e-6, dx * dx + dz * dz), Of = of }
			for x = floor((min(a[1], b[1]) - reach) / BUCKET), floor((max(a[1], b[1]) + reach) / BUCKET) do
				for z = floor((min(a[2], b[2]) - reach) / BUCKET), floor((max(a[2], b[2]) + reach) / BUCKET) do
					local at = x * 4096 + z
					local list = map[at]
					if list == nil then
						list = {}
						map[at] = list
					end
					table.insert(list, segment)
				end
			end
		end
	end
	return map
end

local function distanceTo(segment: Segment, x: number, z: number): number
	local px, pz = x - segment.AX, z - segment.AZ
	local along = clamp((px * segment.DX + pz * segment.DZ) / segment.Long, 0, 1)
	local ox, oz = px - segment.DX * along, pz - segment.DZ * along
	return sqrt(ox * ox + oz * oz)
end

local riverLines: { { { number } } } = {}
for index, river in RegionConfig.Rivers do
	riverLines[index] = curve(river.Points, 8)
end
local rivers = buckets(riverLines, function(of: number): number
	local river = RegionConfig.Rivers[of]
	return river.Half + river.Vale + RegionConfig.RiverWind * 1.5
end)

-- The roads as they run, for whoever wants to put something beside them
Land.Roads = {} :: { { { number } } }
for index, road in RegionConfig.Roads do
	Land.Roads[index] = curve(road, 8)
end
-- The lanes from there to the gates of the little kingdoms
for _, realm in RealmConfig.Realms do
	table.insert(Land.Roads, { realm.Gate, realm.Road })
end
local ROAD_REACH = RegionConfig.RoadHalf + RegionConfig.RoadSide
local roads: { [number]: { Grade } } = {} -- filled at the end of this file: the roads are graded into the finished land

-- Flat ground for every place of the configs, unless it is under water -------------------------------------------

local pads: { RegionConfig.Pad } = table.clone(RegionConfig.Pads)
for _, gather in WorldConfig.Gathers do
	if gather.At.Y > LEVEL then
		table.insert(
			pads,
			{ X = gather.At.X, Z = gather.At.Z, Y = gather.At.Y, Radius = WorldConfig.GatherRadius + 4 } :: RegionConfig.Pad
		)
	end
end
for _, discovery in DiscoveryConfig do
	local at = discovery.Position
	if at.Y > LEVEL and not discovery.Deed then
		table.insert(pads, { X = at.X, Z = at.Z, Y = at.Y, Radius = discovery.Radius + 4 } :: RegionConfig.Pad)
	end
end
-- The little kingdoms: their yard, and the way out of the gate
for _, realm in RealmConfig.Realms do
	table.insert(
		pads,
		{ X = realm.X, Z = realm.Z, Y = realm.Y, Radius = RealmConfig.Room, Blend = 70 } :: RegionConfig.Pad
	)
end
local padsNear: { [number]: { RegionConfig.Pad } } = {}
for _, pad in pads do
	local reach = pad.Radius + (pad.Blend or 60)
	for x = floor((pad.X - reach) / BUCKET), floor((pad.X + reach) / BUCKET) do
		for z = floor((pad.Z - reach) / BUCKET), floor((pad.Z + reach) / BUCKET) do
			local at = x * 4096 + z
			padsNear[at] = padsNear[at] or {}
			table.insert(padsNear[at], pad)
		end
	end
end

-- Questions --------------------------------------------------------------------------------------------------------

-- Where the coast is: 0 at the waterline, counted in studs, more inland.
local function coast(x: number, z: number): number
	local land = RegionConfig.Land
	local ex, ez = (x - land.X) / land.ReachX, (z - land.Z) / land.ReachZ
	local out = sqrt(ex * ex + ez * ez)
	if out < 0.55 then
		return 900
	end
	local wobble = noise(x / 900, SEED, z / 900) * 1.5 + noise(x / 330, SEED + 9, z / 330) * 0.55
	return (1 - out + wobble * land.Wobble) * land.ReachZ
end

local shares: { number } = table.create(#regions, 0)

-- How much each region has to say at a place; they add up to 1. The table is used again by the next call.
local function weigh(x: number, z: number): { number }
	local wx = x + noise(x / 420, SEED + 20, z / 420) * WARP
	local wz = z + noise(x / 420, SEED + 30, z / 420) * WARP
	local total = 0
	for index, region in regions do
		local dx, dz = wx - region.X, wz - region.Z
		local near = 1 / (0.04 + (dx * dx + dz * dz) / (region.Radius * region.Radius))
		near = near * near * near
		shares[index] = near
		total += near
	end
	for index = 1, #shares do
		shares[index] /= total
	end
	return shares
end

-- The ribs that run down the flanks of a mountain: 1 on the edge of one, 0 in the gully between two. (ux, uz) is the way
-- out from its middle, `out` how far, 0..1.
local function ribAt(ux: number, uz: number, out: number): number
	return 1
		- min(
			1,
			math.abs(noise(ux * 2.3 + 7.3, out * 1.7, uz * 2.3) + noise(ux * 4.9, out * 3.1 + 3.7, uz * 4.9) * 0.45)
				* 2.3
		)
end

-- How bare and ribbed a mountain is there: not at its top, not on the gentle ground at its foot, and least where the way
-- to the summit goes up, on its western side.
local function bareAt(ux: number, uz: number, out: number): number
	local way = if ux < 0 then 1 - 0.75 * smooth(0.95, 0.6, math.abs(uz + 0.45) + 0.45) else 1
	return smooth(0.07, 0.2, out) * smooth(0.66, 0.42, out) * way
end

-- Steps of high ground with slopes between, `ramp` being the share that is slope
local function terrace(value: number, ramp: number): number
	local level = floor(value)
	return level + smooth(0.5 - ramp / 2, 0.5 + ramp / 2, value - level)
end

local function wander(x: number, z: number): (number, number)
	local wind = RegionConfig.RiverWind * 2
	return x + noise(x / 190, SEED + 40, z / 190) * wind, z + noise(x / 190, SEED + 50, z / 190) * wind
end

-- The land without its roads
local function shapeAt(x: number, z: number): number
	local shore = coast(x, z)
	if shore <= -RegionConfig.Drop then
		return BED
	end
	local list = weigh(x, z)
	-- The grid of the noise is turned a little, or hills would line up with north
	local tx, tz = x * 0.83 + z * 0.56, z * 0.83 - x * 0.56
	local hill = noise(tx / 430, SEED + 60, tz / 430) * 0.95 + noise(tx / 190, SEED + 70, tz / 190) * 0.36 + 0.4
	hill = clamp(hill, 0, 1)
	local bumps = noise(x / 74, SEED + 80, z / 74)
	local height = 0
	for index, region in regions do
		local share = list[index]
		if share > 0.004 then
			height += share * (region.Base + region.Step * terrace(hill * region.Levels, region.Ramp) + region.Rough * bumps)
		end
	end
	for index, peak in RegionConfig.Peaks do
		local dx, dz = x - peak.X, z - peak.Z
		local out = sqrt(dx * dx + dz * dz) / peak.Radius
		if out < 1 then
			local crest = 1
				- min(
					1,
					math.abs(
						noise(tx / 230, SEED + 90.4 + index, tz / 230) + noise(tz / 105, SEED + 99.3, tx / 105) * 0.4
					) * 2.6
				)
			local rise = (1 - out) * (1 - out) * (1 + 2 * out)
			-- Gullies fade out towards the top, so that the summit is a summit
			local cut = peak.Ridge * (1 - crest) * min(1, out * 3)
			if peak.Ribs and out > 0.07 and out < 0.66 then
				local ux, uz = dx / (out * peak.Radius), dz / (out * peak.Radius)
				cut += peak.Ribs * (1 - ribAt(ux, uz, out)) * bareAt(ux, uz, out)
			end
			height += peak.Height * rise * (1 - cut)
		end
	end

	-- Water takes its share: rivers in their vales, lakes in their bowls
	local wx, wz = wander(x, z)
	local near = rivers[key(x, z)]
	if near then
		for _, segment in near do
			local river = RegionConfig.Rivers[segment.Of]
			local out = distanceTo(segment, wx, wz) - river.Half
			if out < river.Vale then
				local bank = LEVEL + 5
				if out > 0 then
					-- A strip of low meadow beside the water, then the slope up
					height =
						min(height, bank + max(0, height - bank) * smooth(12, river.Vale, out) + min(out, 12) * 0.2)
				end
				if out < 14 then
					height = min(
						height,
						LEVEL - RegionConfig.RiverDepth + (RegionConfig.RiverDepth + 5) * smooth(-river.Half, 14, out)
					)
				end
			end
		end
	end
	for _, lake in RegionConfig.Lakes do
		local dx, dz = wx - lake.X, wz - lake.Z
		local out = sqrt(dx * dx + dz * dz) - lake.Radius
		if out < lake.Shore then
			local bank = LEVEL + 5
			height = if out > 0
				then min(height, bank + max(0, height - bank) * smooth(0, lake.Shore, out))
				else min(height, bank - (lake.Depth + 5) * smooth(0, lake.Radius * 0.6, -out))
		end
	end

	if shore < RegionConfig.Beach then
		if shore >= 0 then
			height = min(height, LEVEL + (height - LEVEL) * smooth(0, RegionConfig.Beach, shore) + shore * 0.06)
		else
			height = min(height, LEVEL + (BED - LEVEL) * smooth(0, RegionConfig.Drop, -shore))
		end
	end

	local flat = padsNear[key(x, z)]
	if flat == nil then
		return height
	end
	for _, pad in flat do
		local blend = pad.Blend or 60
		local dx, dz = x - pad.X, z - pad.Z
		local reach = pad.Radius + blend
		if dx * dx + dz * dz < reach * reach then
			local out = sqrt(dx * dx + dz * dz)
			height = pad.Y + (height - pad.Y) * smooth(pad.Radius, reach, out)
		end
	end
	return height
end

-- A bank never stands higher than the deck of the bridge that leads over it (the bow of the Waking Meadow is high enough)
local function underDeck(x: number, z: number, height: number): number
	for _, bridge in Land.Bridges do
		if bridge.Region == "Home" then
			continue
		end
		local from, to = bridge.From, bridge.To
		local dx, dz = to.X - from.X, to.Z - from.Z
		local long = sqrt(dx * dx + dz * dz)
		local along = ((x - from.X) * dx + (z - from.Z) * dz) / long
		local past = max(0, -along, along - long)
		if past < ROAD_REACH then
			local at = clamp(along, 0, long)
			local ox, oz = x - from.X - dx * along / long, z - from.Z - dz * along / long
			local out = max(0, sqrt(ox * ox + oz * oz) - RegionConfig.RoadHalf - 1)
			if out < ROAD_REACH then
				local deck = from.Y + (to.Y - from.Y) * at / long
				height = min(height, deck - min(0.4, min(at, long - at) * 0.1) + past * 0.6 + out)
			end
		end
	end
	return height
end

-- Studs above 0 of the ground, or of the bed where there is water. Roads are cut into slopes and banked up over hollows.
-- The giants' stair (RegionConfig.Stair): the land keeps below its ramps, and rises again beside them
local BESIDE, BELOW = 30, 1.5 -- studs beside a ramp until the land has its own height; how far below the ramp it stays
local RAMP_ENDS, RAMP_THICK = 5, 0.6 -- how much a ramp is longer at each end, and higher than its line (FrostThings.Ramp)
local JOINT = 2 -- before a landing a ramp ends this much early, and the landing reaches back over it
local stairLand = { West = 0, East = 0, North = 0, South = 0 } -- the land it may touch, once its ramps are known
local function rampAt(ramp: Ramp, x: number, z: number): (number, number)
	local from, to = ramp.From, ramp.To
	local dx, dz = to.X - from.X, to.Z - from.Z
	local long = sqrt(dx * dx + dz * dz)
	local along = ((x - from.X) * dx + (z - from.Z) * dz) / long
	local aside = math.abs((x - from.X) * dz - (z - from.Z) * dx) / long - RegionConfig.StairHalf
	local over = max(-along - ramp.Head, along - long - ramp.Tail)
	local out = if over > 0 then sqrt(over * over + max(0, aside) ^ 2) else aside
	return from.Y + (to.Y - from.Y) * clamp(along, -ramp.Head, long + ramp.Tail) / long + RAMP_THICK, out
end

local function underStair(x: number, z: number, height: number): number
	for _, ramp in Land.Stair do
		local top, out = rampAt(ramp, x, z)
		if out < BESIDE and height > top - BELOW then
			height += (top - BELOW - height) * (1 - smooth(0, BESIDE, out))
		end
	end
	return height
end

function Land.HeightAt(x: number, z: number): number
	local height = shapeAt(x, z)
	if x > stairLand.West and x < stairLand.East and z > stairLand.North and z < stairLand.South then
		height = underStair(x, z, height)
	end
	local near = roads[key(x, z)]
	if near == nil then
		return height
	end
	local most, sum, total = 0, 0, 0
	local open = false
	for _, piece in near do
		if piece.Open then
			open = true
			continue
		end
		local px, pz = x - piece.AX, z - piece.AZ
		local along = (px * piece.DX + pz * piece.DZ) / piece.Long
		local at = clamp(along, 0, 1)
		local ox, oz = px - piece.DX * at, pz - piece.DZ * at
		local out = sqrt(ox * ox + oz * oz)
		if (along < 0 and piece.Head) or (along > 1 and piece.Tail) then
			out = out * 2.5 + RegionConfig.RoadHalf -- the head of a bridge drops steeply to the water
		end
		if out < ROAD_REACH then
			local share = 1 - smooth(RegionConfig.RoadHalf, ROAD_REACH, out)
			local weight = share / (out * out + 4)
			most = max(most, share)
			sum += weight
			total += weight * (piece.From + piece.Rise * at)
		end
	end
	height = if sum > 0 then height + (total / sum - height) * most else height
	return if open then underDeck(x, z, height) else height
end

-- Where wagons and people go on a road: the ground, or the deck of a bridge.
function Land.WayAt(x: number, z: number): number
	for _, bridge in Land.Bridges do
		local from, to = bridge.From, bridge.To
		local dx, dz = to.X - from.X, to.Z - from.Z
		local along = ((x - from.X) * dx + (z - from.Z) * dz) / (dx * dx + dz * dz)
		local before = if bridge.Region == "Home" then 4 / sqrt(dx * dx + dz * dz) else 0 -- its deck lies on the banks
		if along > -before and along < 1 + before then
			local ox, oz = x - from.X - dx * along, z - from.Z - dz * along
			if ox * ox + oz * oz < RegionConfig.RoadHalf * RegionConfig.RoadHalf then
				local height = from.Y + (to.Y - from.Y) * along
				if bridge.Region ~= "Home" then
					return height
				end
				-- The one of the Waking Meadow is a bow (HomeThings.Bridge), and begins 4 studs before the water
				local long = sqrt(dx * dx + dz * dz) + 8
				return height
					+ clamp(long / 40, 0.8, 1.6) * (0.9 + 4 * math.sin((along * (long - 8) + 4) / long * math.pi))
			end
		end
	end
	return Land.HeightAt(x, z)
end

-- Where a golem sets its feet: the ground, the deck of a bridge, or a ramp of the giants' stair.
function Land.FootAt(x: number, z: number): number
	local height = Land.WayAt(x, z)
	if x > stairLand.West and x < stairLand.East and z > stairLand.North and z < stairLand.South then
		for _, ramp in Land.Stair do
			local top, out = rampAt(ramp, x, z)
			if out <= 0 then
				height = max(height, top)
			end
		end
	end
	return height
end

-- Studs from a place to the edge of the nearest ramp of the stair; less than 0 on it
function Land.StairGap(x: number, z: number): number
	local gap = math.huge
	for _, ramp in Land.Stair do
		local _, out = rampAt(ramp, x, z)
		gap = min(gap, out)
	end
	return gap
end

-- As high as someone travels at a place: a road's bridge, the water's surface on a raft, or the ground. The second value
-- says whether it is a raft.
function Land.TravelAt(x: number, z: number): (number, boolean)
	local water = Land.WaterAt(x, z)
	if water == nil then
		return Land.WayAt(x, z), false
	end
	local way = Land.WayAt(x, z)
	if way > water then
		return way, false
	end
	return water, true
end

-- The ground as it is filled: at the water's edge it makes a small step. Sand and water at nearly the same height leave
-- slits between them when they are drawn from afar.
local STEP = 2 -- studs high; it reaches as far above and below the water
function Land.Shore(height: number): number
	local far = height - LEVEL
	if math.abs(far) >= STEP then
		return height
	end
	return LEVEL + (if far < 0 then far - STEP else far + STEP) / 2
end

-- Studs above 0 of the walkable surface of the Terrain on dry land: for whatever client code stands on the ground.
-- World/Ground fills the Terrain so that what is seen lies at HeightAt, within half a stud on hills.
function Land.StandAt(x: number, z: number): number
	return Land.Shore(Land.HeightAt(x, z))
end

-- How much each region has to say at a place, 0..1; together 1.
function Land.SharesAt(x: number, z: number): { [RegionId]: number }
	local named: { [RegionId]: number } = {}
	for index, share in weigh(x, z) do
		named[ids[index]] = share
	end
	return named
end

function Land.RegionAt(x: number, z: number): RegionId?
	if coast(x, z) < -20 then
		return nil
	end
	local list = weigh(x, z)
	local best = 1
	for index = 2, #list do
		if list[index] > list[best] then
			best = index
		end
	end
	return ids[best]
end

-- How far it is to the nearest road's edge; nil when there is none near.
function Land.RoadAt(x: number, z: number): number?
	local near = roads[key(x, z)]
	if near == nil then
		return nil
	end
	local best = math.huge
	for _, segment in near do
		best = min(best, distanceTo(segment :: any, x, z))
	end
	return if best < ROAD_REACH then best - RegionConfig.RoadHalf else nil
end

-- Rise over run.
function Land.SlopeAt(x: number, z: number): number
	local dx = Land.HeightAt(x + 4, z) - Land.HeightAt(x - 4, z)
	local dz = Land.HeightAt(x, z + 4) - Land.HeightAt(x, z - 4)
	return sqrt(dx * dx + dz * dz) / 8
end

local FROST = table.find(ids :: { string }, "Frostcrown") or 1

-- Between two covers: `share` 0..1 of the second, strewn evenly, which the Terrain melts into one soft edge
local function strewn(x: number, z: number): number
	local value = math.sin(x * 12.9898 + z * 78.233) * 43758.5453
	return value - floor(value)
end

-- How far the winter has come: under 0 none, 0 to 1 more and more frost on the grass, 1 to 2 more and more snow.
local function winter(frost: number, height: number, patch: number): number
	local low = smooth(0.5, 0.74, frost) * 1.2 + smooth(0.72, 0.94, frost) * 1.4
	local high = (height - RegionConfig.SnowFrom) / 34 + 1.5
	return max(low, high) + patch * 0.45 - 0.25
end

-- How much less slope the ribs of high mountains need to shed their snow
local function bareRibs(x: number, z: number): number
	local less = 0
	for _, peak in RegionConfig.Peaks do
		local dx, dz = x - peak.X, z - peak.Z
		local far = sqrt(dx * dx + dz * dz)
		local out = far / peak.Radius
		if peak.Ribs and out > 0.07 and out < 0.66 then
			local ux, uz = dx / far, dz / far
			local rib = ribAt(ux, uz, out)
			local bare = smooth(0.35, 0.8, rib) * smooth(0.04, 0.16, out) * smooth(0.66, 0.42, out)
			-- White streaks down the rock, where a gully is too small to be in the ground
			less += bare * 1.5 - noise(ux * 13, out * 2.4, uz * 13) * 1.8
		end
	end
	return less
end

-- Green country: large soft patches, each region its own. The numbers are those that GroundAt works out.
local function greenCountry(
	id: string,
	x: number,
	z: number,
	height: number,
	slope: number,
	patch: number,
	other: number,
	strew: number,
	edge: number?
): (Ground, Cover)
	local px, pz = x * 0.8 + z * 0.6, z * 0.8 - x * 0.6
	local frayZ = noise(x / 33, SEED + 140, z / 33)
	local grit = noise(x / 6.3, SEED + 150, z / 6.3)
	local soft = noise(px / 290, SEED + 160, pz / 290) + (other - 0.5) * 0.24
	local fine = patch + (other - 0.5) * 0.24
	local wet = height < LEVEL + (if id == "Fen" then 4.6 else 6.2) + patch * 1.5 + other * 0.8
	local broad: Ground, cover: Cover = "Grass", "Grass"
	if id == "Downs" then
		-- Ripe grass on the backs of the hills, green in the hollows between
		if fine > -0.24 then
			broad, cover = "Dry", if fine + (strew - 0.5) * 0.2 > -0.14 then "Dry" else "Meadow"
		else
			cover = if soft > 0.05 then "Meadow" else "Grass"
		end
	elseif id == "Elderwood" then
		broad = if patch > -0.15 then "Forest" else "Lush"
		cover = if wet then "Mud" elseif fine > 0.26 then "Soil" elseif fine > -0.26 then "Moss" else "Forest"
	elseif id == "Fen" then
		if wet or fine > 0.3 then
			broad, cover = if patch > 0.12 then "Mud" else "Lush", "Mud"
		else
			broad = "Lush"
			cover = if fine > -0.2 then "Moss" else "Lush"
		end
	elseif id == "Rest" then
		-- Short grass, grey with stone dust; the chalk shows where the hills are steep
		if slope > 0.5 + strew * 0.3 then
			broad, cover = "Chalk", "Chalk"
		else
			cover = if fine + (strew - 0.5) * 0.3 > 0.06 then "Short" else "Meadow"
		end
	elseif fine > 0.25 then
		broad, cover = "Lush", "Lush" -- clover
	else
		-- The waking ring lies only 6 studs above the water: mud must stay below it
		cover = if height < LEVEL + 5.4 + grit * 0.25
			then (if soft > 0.1 then "Mud" else "Lush")
			elseif soft > 0.2 then "Meadow"
			else "Grass"
	end
	-- Trodden shoulders beside the roads
	if edge ~= nil and edge < 5 + frayZ * 4 and cover ~= "Mud" and cover ~= "Chalk" then
		cover = if other < 0.22 and id ~= "Rest" then "Road" elseif cover == "Grass" then "Meadow" else cover
	end
	-- Only "Grass" grows blades (World/Ground), and they would hide a village: around it the ground is a mown meadow
	if cover == "Grass" and HamletRules.OnGround(x, z, HAMLET_EDGE) then
		cover = "Meadow"
	end
	return broad, cover
end

-- What the ground is made of. Pass what is known already: it is asked for every column of the terrain.
-- The first answer is the kind in broad strokes (maps, scatter), the second what Terrain shows: the same, or one of
-- the finer covers. Nothing has a hard line: borders of regions, frost and the edges of roads are strewn.
function Land.GroundAt(x: number, z: number, height: number, slope: number): (Ground, Cover)
	if height < LEVEL - 1.5 then
		if height > LEVEL - 16 then
			return "Sand", "Sand"
		end
		return "Bed", "Bed"
	end
	local frayX, frayZ = noise(x / 33, SEED + 130, z / 33), noise(x / 33, SEED + 140, z / 33)
	local grit = noise(x / 6.3, SEED + 150, z / 6.3)
	local strew = strewn(x, z)
	local loose = (strew - 0.5) * 56
	local list = weigh(x + frayX * 34 + loose, z + frayZ * 34 - loose)
	local best = 1
	for index = 2, #list do
		if list[index] > list[best] then
			best = index
		end
	end
	local id = ids[best]
	local px, pz = x * 0.8 + z * 0.6, z * 0.8 - x * 0.6
	local patch = noise(px / 118, SEED + 110, pz / 118) * 0.8 + noise(px / 37, SEED + 120, pz / 37) * 0.45
	local white = winter(list[FROST], height, patch)
	local other = strewn(z, x) -- a second throw, or two edges would lie on the same places

	local edge = Land.RoadAt(x, z)
	if edge ~= nil and height > LEVEL + 2 and slope < RegionConfig.RockSlope then
		if edge < frayX * 1.6 + (other - 0.6) * 3.4 then
			-- Worn earth; among the old giants chalk, on red rock pale dust (brown earth looks like moss there)
			if id == "Rest" or id == "RedSteps" then
				return "Road", "Chalk"
			end
			return "Road", "Road"
		end
	end

	-- Bare rock
	local steep = RegionConfig.RockSlope + grit * 0.12 + (other - 0.5) * 0.16
	if white > 1.4 then
		-- Snow clings to far steeper slopes than grass does; only the ribs of a high mountain are bare
		steep += 1.9 + patch * 0.35 + noise(x / 26, SEED + 170, z / 26) * 0.7
		if slope > 0.8 then
			steep -= bareRibs(x, z)
		end
	end
	if slope > steep then
		if id == "RedSteps" then
			-- Layers: a pale one in every third of a step
			local layer = (height + patch * 5) % 17
			return "RedRock", if layer < 3.6 then "Chalk" else "RedRock"
		end
		return "Rock", if white > 1.4 then "Crag" else "Rock"
	end

	-- Shores: wide beaches at the sea, a narrow rim along rivers and lakes
	if height < LEVEL + 5.5 then
		local sea = coast(x, z) < RegionConfig.Beach * 1.2
		if height < LEVEL + (if sea then 4.2 + patch * 2.5 else 1.6) + grit * 0.6 + (other - 0.5) then
			if id == "Fen" then
				return "Mud", "Mud"
			end
			return "Sand", "Sand"
		end
	end

	if white > 1 + strew then
		if patch > 0.1 and slope > steep - 0.12 then
			return "Snow", "Ice"
		end
		return "Snow", "Snow"
	elseif white > strew then
		return "Grass", "Frost"
	end

	if id == "RedSteps" then
		if height < LEVEL + 7 + patch * 3 and slope < 0.4 then
			return "Red", "Meadow" -- the only green: along the water of the gorge
		end
		return "Red", if other < smooth(0.36, 0.64, patch) * 0.3 then "Chalk" else "Red"
	elseif id == "Shallows" then
		if height > LEVEL + 6.8 + patch * 2 + (other - 0.5) * 2.4 then
			return "Lush", if patch > 0.18 + other * 0.2 then "Dry" else "Lush"
		end
		return "Sand", "Sand"
	end

	return greenCountry(id, x, z, height, slope, patch, other, strew, edge)
end

-- nil on dry ground.
function Land.WaterAt(x: number, z: number): number?
	return if Land.HeightAt(x, z) < LEVEL then LEVEL else nil
end

-- Inside the unseen wall in the sea, where golems can get to.
function Land.IsInside(x: number, z: number): boolean
	local land, wall = RegionConfig.Land, RegionConfig.SeaWall
	return ((x - land.X) / wall.ReachX) ^ 2 + ((z - land.Z) / wall.ReachZ) ^ 2 < 1
end

-- The roads are graded into the finished land: short pieces with a height at each end, never steeper than RoadSlope,
-- level where a pad lies, dry by a few studs in wet hollows, and open under bridges ----------------------------------

local PIECE = 14 -- studs
local DRY = LEVEL + 5.5 -- the lowest a road lies

type Mark = { X: number, Z: number, Y: number, Fixed: boolean, Open: boolean, Along: number }

-- On the flat middle of a pad, not where the edge of another one runs through it
local function onPad(x: number, z: number): boolean
	for _, pad in padsNear[key(x, z)] or {} do
		if (x - pad.X) ^ 2 + (z - pad.Z) ^ 2 < pad.Radius * pad.Radius then
			return math.abs(shapeAt(x + 5, z) - shapeAt(x - 5, z)) + math.abs(shapeAt(x, z + 5) - shapeAt(x, z - 5))
				< 0.5
		end
	end
	return false
end

local function marksOf(line: { { number } }): { Mark }
	local marks: { Mark } = {}
	local along = 0
	local function put(x: number, z: number)
		-- Where it meets a road that is already there it takes that one's height
		local edge = Land.RoadAt(x, z)
		local met = edge ~= nil and edge < 0
		table.insert(marks, {
			X = x,
			Z = z,
			Y = if met then Land.HeightAt(x, z) else shapeAt(x, z),
			Fixed = met or onPad(x, z),
			Open = false,
			Along = along,
		})
	end
	for index = 1, #line - 1 do
		local a, b = line[index], line[index + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local long = sqrt(dx * dx + dz * dz)
		local count = max(1, math.ceil(long / PIECE))
		for piece = 0, count - 1 do
			put(a[1] + dx * piece / count, a[2] + dz * piece / count)
			along += long / count
		end
	end
	put(line[#line][1], line[#line][2])
	return marks
end

-- Wet stretches: open where a bridge spans them, otherwise a dam
local function cross(marks: { Mark })
	local index = 1
	while index <= #marks do
		if marks[index].Y > LEVEL + 2.5 then
			index += 1
			continue
		end
		local first = index
		while index < #marks and marks[index + 1].Y <= LEVEL + 2.5 do
			index += 1
		end
		local last = index
		local from, long = marks[first].Along, marks[last].Along - marks[first].Along
		if first > 1 and last < #marks then
			local spans = max(1, math.round(long / RegionConfig.DamPart))
			for at = first, last do
				local off = marks[at].Along - from
				local span = clamp(floor(off / max(1, long) * spans), 0, spans - 1)
				local middle = (span + 0.5) / spans * long
				marks[at].Open = long <= RegionConfig.BridgeMost or math.abs(off - middle) < RegionConfig.BridgeOpen / 2
			end
		end
		index += 1
	end
end

local function grade(marks: { Mark })
	for _, mark in marks do
		mark.Y = max(mark.Y - (if mark.Fixed then 0 else RegionConfig.RoadSink), DRY)
	end
	for _ = 1, 160 do
		local steepest = 0
		for index = 1, #marks - 1 do
			local a, b = marks[index], marks[index + 1]
			local most = (b.Along - a.Along) * RegionConfig.RoadSlope
			local over = math.abs(b.Y - a.Y) - most
			if over > 0.05 and not (a.Fixed and b.Fixed) then
				local way = math.sign(b.Y - a.Y)
				a.Y += way * over * (if a.Fixed then 0 elseif b.Fixed then 1 else 0.5)
				b.Y -= way * over * (if b.Fixed then 0 elseif a.Fixed then 1 else 0.5)
				steepest = max(steepest, over)
			end
		end
		if steepest < 0.1 then
			break
		end
	end
end

local function bridge(from: Mark, to: Mark)
	table.insert(Land.Bridges, {
		From = Vector3.new(from.X, from.Y, from.Z),
		To = Vector3.new(to.X, to.Y, to.Z),
		Region = Land.RegionAt(from.X, from.Z) or "Home" :: RegionId,
	})
end

local function pave(a: Mark, b: Mark, piece: Grade)
	for x = floor((min(a.X, b.X) - ROAD_REACH) / BUCKET), floor((max(a.X, b.X) + ROAD_REACH) / BUCKET) do
		for z = floor((min(a.Z, b.Z) - ROAD_REACH) / BUCKET), floor((max(a.Z, b.Z) + ROAD_REACH) / BUCKET) do
			local at: number = x * 4096 + z
			local list: { Grade } = roads[at] or {}
			roads[at] = list
			table.insert(list, piece)
		end
	end
end

for _, line: { { number } } in Land.Roads do
	local marks = marksOf(line)
	cross(marks)
	grade(marks)
	local opened: Mark? = nil
	for index = 1, #marks - 1 do
		local a: Mark, b: Mark = marks[index], marks[index + 1]
		local open = a.Open or b.Open
		if open then
			local from: Mark = opened or a
			opened = from
			if index == #marks - 1 then
				bridge(from, b)
			end
		elseif opened then
			bridge(opened, a)
			opened = nil
		end
		local dx, dz = b.X - a.X, b.Z - a.Z
		pave(a, b, {
			AX = a.X,
			AZ = a.Z,
			DX = dx,
			DZ = dz,
			Long = max(1e-6, dx * dx + dz * dz),
			From = a.Y,
			Rise = b.Y - a.Y,
			Open = open,
			Head = index > 1 and not open and marks[index - 1].Open,
			Tail = not open and index + 2 <= #marks and marks[index + 2].Open,
		})
	end
end

-- The ends of the ramps lie on the land as it is without them
local ramps: { Ramp } = {}
for index, row in RegionConfig.Stair do
	local from = Land.HeightAt(row[1], row[2]) + row[5]
	local to = if row[6] then Land.HeightAt(row[3], row[4]) + row[6] else from
	local before, after = RegionConfig.Stair[index - 1], RegionConfig.Stair[index + 1]
	local falls = before ~= nil and before[6] == nil and to < from -- its longer end would rise over the landing before it
	ramps[index] = {
		From = Vector3.new(row[1], from, row[2]),
		To = Vector3.new(row[3], to, row[4]),
		Head = if row[6] == nil then JOINT elseif falls then -JOINT else RAMP_ENDS,
		Tail = if after and not after[6] then -JOINT else RAMP_ENDS,
		Landing = row[6] == nil,
	}
end
local around = RegionConfig.StairHalf + RAMP_ENDS + BESIDE
stairLand.West, stairLand.North = math.huge, math.huge
stairLand.East, stairLand.South = -math.huge, -math.huge
for index, ramp in ramps do
	Land.Stair[index] = ramp
	stairLand.West = min(stairLand.West, ramp.From.X - around, ramp.To.X - around)
	stairLand.East = max(stairLand.East, ramp.From.X + around, ramp.To.X + around)
	stairLand.North = min(stairLand.North, ramp.From.Z - around, ramp.To.Z - around)
	stairLand.South = max(stairLand.South, ramp.From.Z + around, ramp.To.Z + around)
end

return table.freeze(Land)
