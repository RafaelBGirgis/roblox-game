--!strict
-- A battlefield (WAR.md, "Battlefields"): the place a fight is about, bigger, levelled where the armies meet and closed in by
-- hills, far away from the overworld. Pure numbers from a small Spec, so the server, every client and the tests know the same
-- ground. X and Z are the world's; there is one field at a time, and its middle is always the same.
local Shared = script.Parent.Parent
local FieldConfig = require(Shared.Config.FieldConfig)
local Land = require(script.Parent.Land)
local RealmConfig = require(Shared.Config.RealmConfig)
local RealmWalls = require(Shared.Config.RealmWalls)
local RegionConfig = require(Shared.Config.RegionConfig)
local WorldConfig = require(Shared.Config.WorldConfig)

export type Spec = {
	Land: any, -- an id of RealmConfig.Realms or RegionConfig.Regions, or { X, Z } of the overworld
	Flat: number?,
	Castle: string?,
	Night: boolean?,
	Golem: number?,
	Name: string?, -- what it is called on the way there; the place's own name unless said
	Above: boolean?, -- seen from high up and commanded like a strategy game (FieldConfig.Above)
	Road: number?, -- half as wide as the strip from north to south through the middle on which nothing grows
}
export type Start = { X: number, Z: number, LookX: number, LookZ: number }
export type Castle = { Id: string, X: number, Z: number, Radius: number, GateX: number, GateZ: number }
export type Point = { number }
export type Field = {
	Spec: Spec,
	X: number,
	Z: number,
	Radius: number,
	Region: RegionConfig.RegionId,
	Starts: { Start },
	Castle: Castle?,
	HeightAt: (x: number, z: number) -> number,
	GroundAt: (x: number, z: number, height: number, slope: number) -> (any, Land.Cover),
	-- The spot of the overworld that this one is like
	SourceOf: (x: number, z: number) -> (number, number),
	IsInside: (x: number, z: number) -> boolean, -- where one can go
	InYard: (x: number, z: number) -> boolean, -- behind the walls of the castle
	Find: (ax: number, az: number, bx: number, bz: number) -> { Point }, -- the way, through the gate or round the walls
}

local ZOOM = FieldConfig.Zoom
local RIM = FieldConfig.Rim
local LEVEL: number = WorldConfig.WaterLevel
local MIDDLE = FieldConfig.Middle
local GATE = 44 -- of a plan: World/Realms
local STEP = 24 -- studs before and behind the gate that a way goes through
local ROUND = 1.22 -- a way round the walls keeps so far out

local Battlefield = {}

local function smooth(from: number, to: number, value: number): number
	local share = math.clamp((value - from) / (to - from), 0, 1)
	return share * share * (3 - 2 * share)
end

local function apart(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

local function inPolygon(corners: { Point }, x: number, z: number): boolean
	local inside = false
	local last = corners[#corners]
	for _, corner in corners do
		if (corner[2] > z) ~= (last[2] > z) then
			local at = last[1] + (z - last[2]) / (corner[2] - last[2]) * (corner[1] - last[1])
			if x < at then
				inside = not inside
			end
		end
		last = corner
	end
	return inside
end

local function cuts(corners: { Point }, ax: number, az: number, bx: number, bz: number): boolean
	local function side(px: number, pz: number, qx: number, qz: number, rx: number, rz: number): boolean
		return (qx - px) * (rz - pz) - (qz - pz) * (rx - px) > 0
	end
	local last = corners[#corners]
	for _, corner in corners do
		if
			side(ax, az, bx, bz, corner[1], corner[2]) ~= side(ax, az, bx, bz, last[1], last[2])
			and side(corner[1], corner[2], last[1], last[2], ax, az)
				~= side(corner[1], corner[2], last[1], last[2], bx, bz)
		then
			return true
		end
		last = corner
	end
	return false
end

function Battlefield.New(spec: Spec): Field
	local middleX, middleZ = MIDDLE.X, MIDDLE.Z
	local flat: number = math.clamp(spec.Flat or FieldConfig.Flat, 60, FieldConfig.FlatMost)
	local castleX, castleZ = middleX + FieldConfig.Castle, middleZ

	-- Which spot of the overworld lies under which of the field. A kingdom is turned so that its gate looks at the middle
	local originX, originZ, sourceX, sourceZ, base: number = middleX, middleZ, 0, 0, 0
	local outX, outZ = -1, 0 -- where the overworld goes to when the field goes west
	local realmId = spec.Castle or (if type(spec.Land) == "string" then spec.Land else nil)
	local realm = if realmId then RealmConfig.Realms[realmId] else nil
	if realm then
		originX, originZ = castleX, castleZ
		sourceX, sourceZ, base = realm.X, realm.Z, realm.Y
		local long = apart(realm.Gate[1], realm.Gate[2], realm.X, realm.Z)
		outX, outZ = (realm.Gate[1] - realm.X) / long, (realm.Gate[2] - realm.Z) / long
	else
		local spot: any = spec.Land
		if type(spot) == "string" then
			spot = (RegionConfig.Regions :: any)[spot]
		end
		assert(spot and spot.X == spot.X and spot.Z == spot.Z, "no such land")
		sourceX, sourceZ = spot.X, spot.Z
		base = Land.HeightAt(sourceX, sourceZ)
	end
	local function sourceOf(x: number, z: number): (number, number)
		local out, right = (originX - x) / ZOOM, (originZ - z) / ZOOM
		return sourceX + outX * out - outZ * right, sourceZ + outZ * out + outX * right
	end

	local function heightAt(x: number, z: number): number
		local dx, dz = x - middleX, z - middleZ
		local far = math.sqrt(dx * dx + dz * dz)
		local wild = smooth(flat, flat + FieldConfig.Blend, far)
		if spec.Castle then
			local round = FieldConfig.CastleFlat
			wild = math.min(wild, smooth(round, round + 90, apart(x, z, castleX, castleZ)))
		end
		local height = 0
		if wild > 0 and far < RIM.Out then
			local source = Land.HeightAt(sourceOf(x, z))
			local rise = (source - base) * ZOOM
			if source < LEVEL and rise < 0 then
				height = FieldConfig.Pond
			elseif rise < 0 then
				height = math.max(FieldConfig.Lowest, rise * FieldConfig.Low)
			else
				height = math.min(FieldConfig.Highest, rise)
			end
			height *= wild
		end
		if far > RIM.From then
			local bumps = math.noise(x / 170, 7.3, z / 170) + math.noise(x / 61, 3.1, z / 61) * 0.4
			local rim = (RIM.High + bumps * RIM.Rough) * smooth(RIM.From, RIM.Full, far)
			height = math.max(height, 0) + (rim - math.max(height, 0)) * smooth(RIM.From, RIM.Full, far)
			height += (RIM.Bed - height) * smooth(RIM.Down, RIM.Out, far)
		end
		return height
	end

	-- The road of a field seen from above: from where the attackers begin to the gate, or to the other army
	local roadTo = if spec.Castle then castleX - GATE * ZOOM + 30 else middleX + FieldConfig.Start
	local function onRoad(x: number, z: number): boolean
		if spec.Above ~= true or x > roadTo then
			return false
		end
		local road = FieldConfig.Above.Road
		local straight = smooth(0, 90, roadTo - x)
		local off = z - middleZ - math.sin(x / 62) * road.Sway * straight
		return math.abs(off) < road.Half + math.noise(x / 14, 5.5, z / 14) * 5
	end

	local function groundAt(x: number, z: number, height: number, slope: number): (any, Land.Cover)
		if height < LEVEL + 1 then
			return "Sand", if height < LEVEL - 16 then "Bed" else "Sand"
		end
		if onRoad(x, z) then
			return "Road", "Road"
		end
		local sx, sz = sourceOf(x, z)
		-- As if it lay as high as the place itself: the shore of the field is no shore of the overworld
		return Land.GroundAt(sx, sz, math.max(base + height / ZOOM, LEVEL + 8), slope)
	end

	local castle: Castle? = nil
	local walls: { Point }, round: { Point } = {}, {}
	if spec.Castle then
		local plan = RealmWalls[spec.Castle]
		assert(plan, `no castle: {spec.Castle}`)
		local widest = 0
		for _, corner in plan do
			local x, z = corner[2] * ZOOM, -corner[1] * ZOOM
			table.insert(walls, { castleX + x, castleZ + z })
			table.insert(round, { castleX + x * ROUND, castleZ + z * ROUND })
			widest = math.max(widest, math.sqrt(x * x + z * z))
		end
		castle = {
			Id = spec.Castle,
			X = castleX,
			Z = castleZ,
			Radius = widest,
			GateX = castleX - GATE * ZOOM,
			GateZ = castleZ,
		}
	end
	local function inYard(x: number, z: number): boolean
		return castle ~= nil and inPolygon(walls, x, z)
	end

	-- From outside to outside, past the walls
	local function past(ax: number, az: number, bx: number, bz: number): { Point }
		if castle == nil or not cuts(walls, ax, az, bx, bz) then
			return { { bx, bz } }
		end
		local many = #round
		local best: { Point }?, least = nil, math.huge
		for way = -1, 1, 2 do
			for first = 1, many do
				local at = round[first]
				if not cuts(walls, ax, az, at[1], at[2]) then
					local list: { Point }, long = { at }, apart(ax, az, at[1], at[2])
					local index = first
					for _ = 1, many do
						if not cuts(walls, list[#list][1], list[#list][2], bx, bz) then
							break
						end
						index = (index - 1 + way) % many + 1
						local new = round[index]
						long += apart(list[#list][1], list[#list][2], new[1], new[2])
						table.insert(list, new)
					end
					long += apart(list[#list][1], list[#list][2], bx, bz)
					if long < least then
						best, least = list, long
					end
				end
			end
		end
		local list: { Point } = best or {}
		table.insert(list, { bx, bz })
		return list
	end
	local function find(ax: number, az: number, bx: number, bz: number): { Point }
		local from, to = inYard(ax, az), inYard(bx, bz)
		if castle == nil or (from and to) then
			return { { bx, bz } }
		elseif from == to then
			return past(ax, az, bx, bz)
		end
		local outer: Point, inner: Point = { castle.GateX - STEP, castle.GateZ }, { castle.GateX + STEP, castle.GateZ }
		if to then
			local list = past(ax, az, outer[1], outer[2])
			table.insert(list, inner)
			table.insert(list, { bx, bz })
			return list
		end
		local list: { Point } = { inner, outer }
		for _, point in past(outer[1], outer[2], bx, bz) do
			table.insert(list, point)
		end
		return list
	end

	local region: RegionConfig.RegionId = Land.RegionAt(sourceX, sourceZ) or "Home"
	if realm then
		region = realm.Region
	elseif type(spec.Land) == "string" and (RegionConfig.Regions :: any)[spec.Land] then
		region = spec.Land :: any
	end
	local start = FieldConfig.Start
	local eastX = if spec.Castle then castleX else middleX + start
	return table.freeze({
		Spec = spec,
		X = middleX,
		Z = middleZ,
		Radius = FieldConfig.Radius,
		Region = region,
		Starts = {
			{ X = middleX - start, Z = middleZ, LookX = middleX, LookZ = middleZ },
			{ X = eastX, Z = middleZ, LookX = middleX, LookZ = middleZ },
		},
		Castle = castle,
		HeightAt = heightAt,
		GroundAt = groundAt,
		SourceOf = sourceOf,
		IsInside = function(x: number, z: number): boolean
			return apart(x, z, middleX, middleZ) <= FieldConfig.Radius
		end,
		InYard = inYard,
		Find = find,
	}) :: any
end

-- Is this a spot of the battlefield, not of the overworld?
function Battlefield.IsThere(x: number, z: number): boolean
	return apart(x, z, MIDDLE.X, MIDDLE.Z) < FieldConfig.Reach * 1.5
end

return table.freeze(Battlefield)
