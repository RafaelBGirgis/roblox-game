--!strict
--!native
-- The way of a golem that walks by itself: from where it stands to a spot anywhere on the land, along the roads and over
-- their bridges where that is not much further, round cliffs, deep water and whatever is solid. A* over squares of land and
-- the roads, then corners cut. Pure: what is solid and which land is shut, the caller says.
local Shared = script.Parent.Parent
local Land = require(Shared.World.Land)
local RegionConfig = require(Shared.Config.RegionConfig)
local WalkConfig = require(Shared.Config.WalkConfig)
local WorldConfig = require(Shared.Config.WorldConfig)

export type Point = { number } -- x, z
export type Asked = {
	From: Point,
	To: Point,
	Scale: number,
	-- Whether something solid is where a body with its soles at (x, y, z) would be
	Blocked: (x: number, y: number, z: number) -> boolean,
	IsShut: ((region: Land.RegionId?) -> boolean)?, -- nil when all land is open
	Rest: (() -> ())?, -- called often: wait in there when a frame has had enough of this
}
export type Way = {
	Points: { Point }, -- from the golem to the end
	Reached: boolean, -- it ends at the spot, or at the free ground nearest to it; else as near as one gets
}
type Look = { X: number, Z: number, Y: number, Weight: number, Rough: boolean }

local WalkRoute = {}

local CELL: number = WalkConfig.Cell
local HALF = CELL / 2
local FINE = 3 -- studs between two looks at uneven ground
local LONG = HALF -- studs of ground a rise is measured over at least
local LEVEL: number = WorldConfig.WaterLevel
local SIDE = 8192 -- keys of a lattice of HALF: column * SIDE + row, both moved up by OFF
local OFF = 4096
local ROAD = SIDE * SIDE -- ids of road nodes begin here
local START, GOAL = -1, -2
local TURNS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }

local max, sqrt, abs = math.max, math.sqrt, math.abs

-- The roads as nodes, and which squares they run through
type RoadNode = { X: number, Z: number, Last: boolean, First: boolean }
local roadNodes: { RoadNode } = {}
local roadsIn: { [number]: { number } } = {}

local function keyOf(x: number, z: number): number
	return (math.round(x / CELL) * 2 + OFF) * SIDE + math.round(z / CELL) * 2 + OFF
end

for _, line in Land.Roads do
	for index = 1, #line do
		local a, b = line[index], line[index + 1]
		local long = if b then sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) else 0
		local pieces = max(1, math.ceil(long / CELL))
		for piece = 0, if b then pieces - 1 else 0 do
			local share = piece / pieces
			local x = if b then a[1] + (b[1] - a[1]) * share else a[1]
			local z = if b then a[2] + (b[2] - a[2]) * share else a[2]
			table.insert(roadNodes, { X = x, Z = z, First = index == 1 and piece == 0, Last = b == nil })
			local key = keyOf(x, z)
			local list = roadsIn[key] or {}
			roadsIn[key] = list
			table.insert(list, #roadNodes)
		end
	end
end

-- The land under the lattice, the same for everybody and measured once
local heights: { [number]: number } = {}
local onRoad: { [number]: boolean } = {}
local isRough: { [number]: boolean } = {}
local steps: { [number]: number } = {} -- the highest step between two neighbours of it
local rises: { [number]: number } = {} -- from the lowest to the highest ground between them

local function isRoad(x: number, z: number): boolean
	local edge = Land.RoadAt(x, z)
	return edge ~= nil and edge <= 0
end

-- Land that can stand up like a wall between two looks at it: the sides of bridges and dams, and the ribs of high mountains
local NEAR_BRIDGE = RegionConfig.RoadHalf + CELL
local function roughAt(x: number, z: number): boolean
	for _, bridge in Land.Bridges do
		local dx, dz = bridge.To.X - bridge.From.X, bridge.To.Z - bridge.From.Z
		local share = math.clamp(((x - bridge.From.X) * dx + (z - bridge.From.Z) * dz) / (dx * dx + dz * dz), 0, 1)
		if (x - bridge.From.X - dx * share) ^ 2 + (z - bridge.From.Z - dz * share) ^ 2 < NEAR_BRIDGE ^ 2 then
			return true
		end
	end
	for _, peak in RegionConfig.Peaks do
		if peak.Height > 180 and (x - peak.X) ^ 2 + (z - peak.Z) ^ 2 < (peak.Radius * 0.75) ^ 2 then
			return true
		end
	end
	return false
end

-- A heap of nodes, the cheapest first
local function push(heap: { number }, costs: { number }, node: number, cost: number)
	local at = #heap + 1
	while at > 1 do
		local over = at // 2
		if costs[over] <= cost then
			break
		end
		heap[at], costs[at] = heap[over], costs[over]
		at = over
	end
	heap[at], costs[at] = node, cost
end

local function pop(heap: { number }, costs: { number }): number
	local first = heap[1]
	local count = #heap
	local node, cost = heap[count], costs[count]
	heap[count], costs[count] = nil :: any, nil :: any
	count -= 1
	if count > 0 then
		local at = 1
		while true do
			local under = at * 2
			if under > count then
				break
			end
			if under < count and costs[under + 1] < costs[under] then
				under += 1
			end
			if costs[under] >= cost then
				break
			end
			heap[at], costs[at] = heap[under], costs[under]
			at = under
		end
		heap[at], costs[at] = node, cost
	end
	return first
end

function WalkRoute.Find(asked: Asked): Way?
	local scale = asked.Scale
	local isShut = asked.IsShut
	local rest = asked.Rest or function() end
	local room = WalkConfig.MistRoom + scale
	local afloat = LEVEL - WalkConfig.WadeUnits * scale

	local function shut(x: number, z: number): boolean
		if isShut == nil then
			return false
		end
		return isShut(Land.RegionAt(x, z))
			or isShut(Land.RegionAt(x + room, z))
			or isShut(Land.RegionAt(x - room, z))
			or isShut(Land.RegionAt(x, z + room))
			or isShut(Land.RegionAt(x, z - room))
	end

	-- What a body finds at a place; nil where it can't be. The last three: the land there, if it was looked at before.
	local function lookAt(x: number, z: number, known: number?, road: boolean?, rough: boolean?): Look?
		if not Land.IsInside(x, z) then
			return nil
		end
		local ground = known or Land.FootAt(x, z)
		local y = max(ground, afloat) -- deeper than that it swims
		if shut(x, z) or asked.Blocked(x, y, z) then
			return nil
		end
		local weight = 1
		if ground < afloat then
			weight = WalkConfig.SwimWeight
		elseif ground < LEVEL - 1 then
			weight = WalkConfig.WadeWeight
		elseif if road == nil then isRoad(x, z) else road then
			weight = WalkConfig.RoadWeight
		end
		return { X = x, Z = z, Y = y, Weight = weight, Rough = if rough == nil then roughAt(x, z) else rough }
	end

	-- Whether the ground between two places near each other has no wall in it: no step like the side of a bridge's deck, and
	-- no rib that rises higher than a body gets up in one go. `edge` names two neighbours of the lattice.
	local ledge = max(FINE * 1.7, scale * WalkConfig.LedgeUnits)
	local function isEven(a: Look, b: Look, flat: number, edge: number?): boolean
		local rise = if flat > LONG then flat * WalkConfig.SteepMost else LONG * WalkConfig.SteepMost
		local steepest, highest = if edge then steps[edge] else nil, if edge then rises[edge] else nil
		if steepest == nil or highest == nil then
			local count = math.ceil(flat / FINE)
			local y, most = Land.FootAt(a.X, a.Z), 0
			local low, high = y, y
			for index = 1, count do
				local share = index / count
				local now = Land.FootAt(a.X + (b.X - a.X) * share, a.Z + (b.Z - a.Z) * share)
				most = max(most, abs(now - y))
				low, high = math.min(low, now), max(high, now)
				if edge == nil and (most > ledge or high - low > rise) then
					return false
				end
				y = now
			end
			steepest, highest = most, high - low
			if edge then
				steps[edge], rises[edge] = most, high - low
			end
		end
		return steepest :: number <= ledge and highest :: number <= rise
	end

	-- What one step between two places counts as; nil where it is too steep
	local function stepCost(a: Look, b: Look, edge: number?): number?
		local flat = sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
		local slope = if flat > 0.01 then abs(a.Y - b.Y) / flat else 0
		if slope > WalkConfig.SteepMost then
			return nil
		end
		if (a.Rough or b.Rough or slope > 0.6) and not isEven(a, b, flat, edge) then
			return nil
		end
		return flat
			* (
				(a.Weight + b.Weight) / 2
				+ max(0, slope - 0.15) * WalkConfig.SlopeWeight
				+ max(0, slope - WalkConfig.SteepFrom) * WalkConfig.SteepWeight
			)
	end

	-- A straight line between two places, looked at every few studs. Nil where it can't be walked.
	local function lineCost(a: Look, b: Look): number?
		local flat = sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
		local count = max(1, math.ceil(flat / WalkConfig.GoalStep))
		local last, sum = a, 0
		for index = 1, count do
			local share = index / count
			local now = if index == count then b else lookAt(a.X + (b.X - a.X) * share, a.Z + (b.Z - a.Z) * share)
			local cost = if now then stepCost(last, now) else nil
			if now == nil or cost == nil then
				return nil
			end
			sum += cost
			last = now
		end
		return sum
	end

	-- The lattice, and the roads: looked at once in this search
	local looks: { [number]: Look | false } = {}
	local function lookOf(id: number): Look?
		local known = looks[id]
		if known == nil then
			if id >= ROAD then
				local node = roadNodes[id - ROAD]
				known = lookAt(node.X, node.Z) or false
			else
				local x, z = (id // SIDE - OFF) * HALF, (id % SIDE - OFF) * HALF
				local height = heights[id]
				if height == nil then
					height = Land.FootAt(x, z)
					heights[id], onRoad[id], isRough[id] = height, isRoad(x, z), roughAt(x, z)
				end
				known = lookAt(x, z, height, onRoad[id], isRough[id]) or false
			end
			looks[id] = known :: Look | false
			rest()
		end
		return if known then known :: Look else nil
	end

	-- From a square to one beside it, or where that doesn't go only halfway there: on steep ground and between walls it
	-- finds its way in steps half as long
	local function sideStep(id: number, turn: { number }): (number, number?)
		local at = lookOf(id) :: Look
		local halfway = id + turn[1] * SIDE + turn[2]
		local middle = lookOf(halfway)
		-- Four of the eight ways between neighbours are the others backwards
		local across = turn[1] * 3 + turn[2]
		local function edgeFrom(from: number): number
			return if across > 0 then from * 8 + across else (from + turn[1] * SIDE + turn[2]) * 8 - across
		end
		local one = if middle then stepCost(at, middle, edgeFrom(id)) else nil
		if middle == nil or one == nil then
			return halfway, nil
		elseif id % 2 == 0 and id // SIDE % 2 == 0 then
			local to = halfway + turn[1] * SIDE + turn[2]
			local there = lookOf(to)
			local two = if there then stepCost(middle, there, edgeFrom(halfway)) else nil
			if two then
				return to, one + two
			end
		end
		return halfway, one
	end

	-- Whether one gets away from a place: not from inside a hollow tree, or from a ledge
	local pockets: { [number]: boolean } = {}
	local function isOpen(place: Look): boolean
		local queue: { number } = {}
		local seen: { [number]: boolean } = {}
		for i = -1, 1 do
			for k = -1, 1 do
				local id = keyOf(place.X + i * CELL, place.Z + k * CELL)
				local there = lookOf(id)
				if there and not pockets[id] and lineCost(place, there) then
					seen[id] = true
					table.insert(queue, id)
				end
			end
		end
		local index = 1
		while index <= #queue and #queue < WalkConfig.Pocket do
			for _, turn in TURNS do
				local to, cost = sideStep(queue[index], turn)
				if cost and not seen[to] then
					seen[to] = true
					table.insert(queue, to)
				end
			end
			index += 1
		end
		if #queue >= WalkConfig.Pocket then
			return true
		end
		for id in seen do
			pockets[id] = true
		end
		return false
	end

	-- The spot itself, or the free ground nearest to it
	local toX, toZ = asked.To[1], asked.To[2]
	local goal = lookAt(toX, toZ)
	if goal and not isOpen(goal) then
		goal = nil
	end
	for ring = 1, WalkConfig.GoalReach // WalkConfig.GoalStep do
		if goal then
			break
		end
		local count = ring * 6
		local found: { Look } = {}
		for index = 0, count - 1 do
			local angle = index / count * math.pi * 2
			local spot = lookAt(
				toX + math.cos(angle) * ring * WalkConfig.GoalStep,
				toZ + math.sin(angle) * ring * WalkConfig.GoalStep
			)
			if spot then
				table.insert(found, spot)
			end
			rest()
		end
		-- Of one ring the side towards the golem
		local function far(spot: Look): number
			return (spot.X - asked.From[1]) ^ 2 + (spot.Z - asked.From[2]) ^ 2
		end
		table.sort(found, function(a: Look, b: Look): boolean
			return far(a) < far(b)
		end)
		for _, spot in found do
			if isOpen(spot) then
				goal = spot
				break
			end
		end
	end
	if goal == nil then
		return nil
	end
	local last = goal :: Look
	local first: Look = {
		X = asked.From[1],
		Z = asked.From[2],
		Y = max(Land.FootAt(asked.From[1], asked.From[2]), afloat),
		Weight = 1,
		Rough = true,
	}
	looks[START], looks[GOAL] = first, last

	local function guess(at: Look): number
		return sqrt((at.X - last.X) ^ 2 + (at.Z - last.Z) ^ 2) * WalkConfig.Guess
	end
	local spent: { [number]: number } = { [START] = 0 }
	local back: { [number]: number } = {}
	local done: { [number]: boolean } = {}
	local heap: { number }, costs: { number } = {}, {}
	push(heap, costs, START, guess(first))

	local function relax(from: number, to: number, cost: number)
		local total = spent[from] + cost
		if not done[to] and total < (spent[to] or math.huge) then
			spent[to], back[to] = total, from
			push(heap, costs, to, total + guess(lookOf(to) :: Look))
		end
	end

	local best, nearest = START, guess(first)
	local count = 0
	while #heap > 0 and count < WalkConfig.MostNodes do
		local id = pop(heap, costs)
		if done[id] then
			continue
		end
		done[id] = true
		count += 1
		local at = lookOf(id) :: Look
		local left = guess(at)
		if left < nearest then
			best, nearest = id, left
		end
		if id == GOAL then
			break
		end
		if (at.X - last.X) ^ 2 + (at.Z - last.Z) ^ 2 < (CELL * 1.5) ^ 2 then
			local cost = lineCost(at, last)
			if cost then
				relax(id, GOAL, cost)
			end
		end
		if id == START then
			-- It may stand close to something, or on a ledge: to any free square around it
			for i = -2, 2 do
				for k = -2, 2 do
					local to = keyOf(at.X + i * CELL, at.Z + k * CELL)
					local there = lookOf(to)
					if there then
						local flat = sqrt((at.X - there.X) ^ 2 + (at.Z - there.Z) ^ 2)
						relax(id, to, lineCost(at, there) or flat * 6 + CELL * 4)
					end
				end
			end
			continue
		end
		if id >= ROAD then
			local index = id - ROAD
			local node = roadNodes[index]
			for _, to in { if node.First then 0 else index - 1, if node.Last then 0 else index + 1 } do
				local there = if to > 0 then lookOf(ROAD + to) else nil
				local cost = if there then stepCost(at, there) else nil
				if cost then
					relax(id, ROAD + to, cost)
				end
			end
			local square = keyOf(at.X, at.Z)
			local there = lookOf(square)
			local cost = if there then lineCost(at, there) else nil
			if cost then
				relax(id, square, cost)
			end
			continue
		end
		for _, index in (roadsIn[id] or {}) :: { number } do
			local there = lookOf(ROAD + index)
			local cost = if there then lineCost(at, there) else nil
			if cost then
				relax(id, ROAD + index, cost)
			end
		end
		for _, turn in TURNS do
			local to, cost = sideStep(id, turn)
			if cost then
				relax(id, to, cost)
			end
		end
	end

	local reached = done[GOAL] == true
	if not reached then
		if best == START or guess(first) - nearest < WalkConfig.NearBetter * WalkConfig.Guess then
			return nil
		end
	end
	local ids: { number } = {}
	local id: number? = if reached then GOAL else best
	while id do
		table.insert(ids, 1, id)
		id = back[id]
	end

	-- Corners cut: from each point straight on to the farthest one that costs no more than the way there
	local points: { Point } = { { first.X, first.Z } }
	local from = 1
	while from < #ids do
		local a = lookOf(ids[from]) :: Look
		local to = from + 1
		local step = 1
		while from + step + 1 <= #ids do
			local try = from + step + 1
			local b = lookOf(ids[try]) :: Look
			if (a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2 > WalkConfig.StraightMost ^ 2 then
				break
			end
			local cost = lineCost(a, b)
			rest()
			if cost and cost <= (spent[ids[try]] - spent[ids[from]]) * 1.02 + 0.5 then
				to = try
			elseif try - to >= 3 then
				break
			end
			step += 1
		end
		local b = lookOf(ids[to]) :: Look
		table.insert(points, { b.X, b.Z })
		from = to
	end
	return { Points = points, Reached = reached }
end

-- Following it ----------------------------------------------------------------------------------------------------------

export type Track = { Points: { Point }, Marks: { number }, Length: number }

function WalkRoute.Track(points: { Point }): Track
	local marks: { number } = { 0 }
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		marks[index] = marks[index - 1] + sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
	end
	return { Points = points, Marks = marks, Length = marks[#marks] }
end

-- How far along it somebody at (x, z) is, who was `before` studs along a moment ago, and how far off it. Only the next
-- `reach` studs are looked at, so that a way that comes by itself again is not mistaken.
function WalkRoute.Along(track: Track, x: number, z: number, before: number, reach: number): (number, number)
	local along, off = before, math.huge
	for index = 1, #track.Points - 1 do
		local from, to = track.Marks[index], track.Marks[index + 1]
		if to < before - reach * 0.25 or from > before + reach or to <= from then
			continue
		end
		local a, b = track.Points[index], track.Points[index + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local share = math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / (dx * dx + dz * dz), 0, 1)
		local far = sqrt((a[1] + dx * share - x) ^ 2 + (a[2] + dz * share - z) ^ 2)
		if far < off then
			along, off = from + (to - from) * share, far
		end
	end
	return along, off
end

function WalkRoute.At(track: Track, along: number): (number, number)
	local goal = math.clamp(along, 0, track.Length)
	for index = 1, #track.Points - 1 do
		local from, to = track.Marks[index], track.Marks[index + 1]
		if goal <= to then
			local a, b = track.Points[index], track.Points[index + 1]
			local share = if to > from then (goal - from) / (to - from) else 1
			return a[1] + (b[1] - a[1]) * share, a[2] + (b[2] - a[2]) * share
		end
	end
	local last = track.Points[#track.Points]
	return last[1], last[2]
end

-- For a network message: x and z in turn, whole studs
function WalkRoute.Pack(points: { Point }): { number }
	local list: { number } = {}
	for _, point in points do
		table.insert(list, math.round(point[1]))
		table.insert(list, math.round(point[2]))
	end
	return list
end

function WalkRoute.Unpack(list: { number }): { Point }
	local points: { Point } = {}
	for index = 1, #list - 1, 2 do
		table.insert(points, { list[index], list[index + 1] })
	end
	return points
end

return table.freeze(WalkRoute)
