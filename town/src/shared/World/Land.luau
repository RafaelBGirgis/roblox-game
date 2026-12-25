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
export type Cover = Ground | "Meadow" | "Moss" | "Soil" | "Ice" | "Frost"

type Segment = { AX: number, AZ: number, DX: number, DZ: number, Long: number, Of: number }

local SEED = RegionConfig.Seed
local LEVEL: number = WorldConfig.WaterLevel
local BED = -44 -- of the sea
local BUCKET = 128
local HAMLET_EDGE = 6 -- a voxel and the length of the blades
local WARP = 230 -- how far the borders of regions wander

local Land = { SeaBed = BED }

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
local roads = buckets(Land.Roads, function(): number
	return RegionConfig.RoadHalf + 24
end)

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

-- Steps of high ground with slopes between, `ramp` being the share that is slope
local function terrace(value: number, ramp: number): number
	local level = floor(value)
	return level + smooth(0.5 - ramp / 2, 0.5 + ramp / 2, value - level)
end

local function wander(x: number, z: number): (number, number)
	local wind = RegionConfig.RiverWind * 2
	return x + noise(x / 190, SEED + 40, z / 190) * wind, z + noise(x / 190, SEED + 50, z / 190) * wind
end

-- Studs above 0 of the ground, or of the bed where there is water.
function Land.HeightAt(x: number, z: number): number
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
			height += peak.Height * rise * (1 - peak.Ridge * (1 - crest) * min(1, out * 3))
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

-- Studs above 0 of the walkable surface of the Terrain on dry land: for whatever client code stands on the ground.
-- World/Ground fills the Terrain so that what is seen lies at HeightAt, within half a stud on hills.
function Land.StandAt(x: number, z: number): number
	return Land.HeightAt(x, z)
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
		best = min(best, distanceTo(segment, x, z))
	end
	return if best < RegionConfig.RoadHalf + 24 then best - RegionConfig.RoadHalf else nil
end

-- Rise over run.
function Land.SlopeAt(x: number, z: number): number
	local dx = Land.HeightAt(x + 4, z) - Land.HeightAt(x - 4, z)
	local dz = Land.HeightAt(x, z + 4) - Land.HeightAt(x, z - 4)
	return sqrt(dx * dx + dz * dz) / 8
end

local FROST = table.find(ids :: { string }, "Frostcrown") or 1
local FOOT = 62 -- in the Frostcrown the snow lies from this height on, elsewhere from SnowFrom

-- What the ground is made of. Pass what is known already: it is asked for every column of the terrain.
-- The first answer is the kind in broad strokes (maps, scatter), the second what Terrain shows: the same, or one of
-- the finer covers. Edges are frayed with noise: borders of regions over about 60 studs, roads and patches over a few.
function Land.GroundAt(x: number, z: number, height: number, slope: number): (Ground, Cover)
	if height < LEVEL - 1.5 then
		if height > LEVEL - 16 then
			return "Sand", "Sand"
		end
		return "Bed", "Bed"
	end
	local frayX, frayZ = noise(x / 33, SEED + 130, z / 33), noise(x / 33, SEED + 140, z / 33)
	local grit = noise(x / 6.3, SEED + 150, z / 6.3)
	local list = weigh(x + frayX * 30 + grit * 9, z + frayZ * 30 - grit * 9)
	local best = 1
	for index = 2, #list do
		if list[index] > list[best] then
			best = index
		end
	end
	local id = ids[best]
	local frost = smooth(0.3, 0.6, list[FROST])
	local px, pz = x * 0.8 + z * 0.6, z * 0.8 - x * 0.6
	local patch = noise(px / 118, SEED + 110, pz / 118) * 0.8 + noise(px / 37, SEED + 120, pz / 37) * 0.45
	local edge = Land.RoadAt(x, z)
	local road = edge ~= nil and height > LEVEL + 2 and edge < frayX * 2.4 + grit * 1.8 - 0.4

	local over = height + patch * (40 - 16 * frost) - (RegionConfig.SnowFrom - (RegionConfig.SnowFrom - FOOT) * frost)
	if over > 0 then
		local cliff = 1.85 + grit * 0.25
		if slope > cliff then
			return "Rock", "Rock"
		elseif road and slope < RegionConfig.RockSlope and height + patch * 40 < RegionConfig.SnowFrom then
			return "Road", "Road" -- the way up stays trodden until the old snow line
		elseif frost > 0 and over > 16 then
			if slope > cliff - 0.22 or (slope > 0.45 and (height + patch * 26 + frayX * 12) % 70 < 8) then
				return "Snow", "Ice"
			end
		end
		return "Snow", "Snow"
	end
	if slope > RegionConfig.RockSlope + grit * 0.1 then
		if id == "RedSteps" then
			return "RedRock", "RedRock"
		end
		return "Rock", "Rock"
	end
	if road then
		return "Road", "Road"
	end
	if height < LEVEL + (if id == "Home" then 3 else 4.5 + patch * 3) + grit * 0.6 then
		if id == "Fen" then
			return "Mud", "Mud"
		end
		return "Sand", "Sand"
	end
	if id == "RedSteps" then
		return "Red", "Red"
	elseif id == "Shallows" then
		if height > LEVEL + 9 + grit * 1.5 then
			return "Lush", "Lush"
		end
		return "Sand", "Sand"
	end

	-- Green country: large soft patches, each region its own
	local soft = noise(px / 290, SEED + 160, pz / 290) + grit * 0.07
	local fine = patch + grit * 0.07
	local wet = height < LEVEL + 6.6 + patch * 1.5 + grit * 0.6
	local broad: Ground, cover: Cover = "Grass", "Grass"
	if id == "Downs" then
		if fine > -0.2 then
			broad, cover = "Dry", "Dry"
		else
			cover = if soft > 0.05 then "Meadow" else "Grass"
		end
	elseif id == "Elderwood" then
		broad = if patch > -0.15 then "Forest" else "Lush"
		cover = if wet
			then "Mud"
			elseif fine > 0.24 then "Soil"
			elseif fine > 0.08 then "Moss"
			elseif soft > 0.2 and fine < -0.22 then "Dry" -- fallen leaves
			else broad
	elseif id == "Fen" then
		if wet or fine > 0.12 then
			broad, cover = if patch > 0.12 then "Mud" else "Lush", "Mud"
		else
			broad = "Lush"
			cover = if soft > 0.12 then "Moss" elseif soft < -0.3 then "Grass" else "Lush"
		end
	elseif frost > 0.5 then
		cover = if over + grit * 26 > -44 or fine > 0.2
			then "Frost"
			elseif fine < -0.3 then "Dry"
			elseif soft > 0.2 then "Meadow"
			else "Grass"
	elseif id == "Rest" and patch > 0.2 then
		broad, cover = "Chalk", "Chalk"
	elseif fine > 0.25 then
		broad, cover = "Lush", "Lush" -- clover
	else
		-- The waking ring lies only 6 studs above the water: mud must stay below it
		cover = if height < LEVEL + 5.7 + grit * 0.25
			then (if soft > 0.1 then "Mud" else "Lush")
			elseif soft > 0.2 then "Meadow"
			elseif soft < -0.3 and fine < 0 and id ~= "Home" then "Dry"
			else "Grass"
	end
	-- Worn shoulders beside the roads
	if edge ~= nil and cover ~= "Mud" and cover ~= "Chalk" and edge < 4.5 + frayZ * 5 + grit * 3 then
		cover = if cover == "Frost" then "Grass" elseif id == "Home" then "Meadow" else "Dry"
	end
	-- Only "Grass" grows blades (World/Ground), and they would hide a village: around it the ground is a mown meadow
	if cover == "Grass" and HamletRules.OnGround(x, z, HAMLET_EDGE) then
		cover = "Meadow"
	end
	return broad, cover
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

return table.freeze(Land)
