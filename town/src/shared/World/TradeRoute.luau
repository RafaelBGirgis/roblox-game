--!strict
-- The way of the caravans: from a kingdom's gate along the roads to wherever a golem stands. Pure, the same on server and client.
local Shared = script.Parent.Parent
local Land = require(Shared.World.Land)
local RealmConfig = require(Shared.Config.RealmConfig)
local TradeConfig = require(Shared.Config.TradeConfig)

export type Point = { number } -- x, z
export type Route = {
	Points: { Point }, -- from the gate to the golem
	Marks: { number }, -- studs from the gate to each point
	Length: number,
}

local JOIN = 70 -- the end of a road leads on to others this near
local WILD = 1.5 -- a stud beside the roads counts as so many
local WET = 4 -- and in water

local TradeRoute = {}

type Way = { Far: { number }, Back: { number } }

local nodes: { Point } = {}
local edges: { { number } } = {}
local ways: { [string]: Way } = {}
local gates: { [string]: number } = {}

local function apart(a: Point, b: Point): number
	return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
end

local function add(point: Point): number
	table.insert(nodes, point)
	local none: { number } = {}
	table.insert(edges, none)
	return #nodes
end

local function join(a: number, b: number)
	table.insert(edges[a], b)
	table.insert(edges[b], a)
end

local function nearest(point: Point, upTo: number): number
	local best, least = 1, math.huge
	for index = 1, upTo do
		local far = apart(nodes[index], point)
		if far < least then
			best, least = index, far
		end
	end
	return best
end

local function build()
	local ends: { number } = {}
	local roadOf: { number } = {}
	for road, line in Land.Roads do
		for index, point in line do
			local node = add(point)
			roadOf[node] = road
			if index > 1 then
				join(node - 1, node)
			end
			if index == 1 or index == #line then
				table.insert(ends, node)
			end
		end
	end
	local last = #nodes
	for _, stop in ends do
		-- To the nearest place of every other road that comes by
		local best: { [number]: number } = {}
		for node = 1, last do
			local road = roadOf[node]
			if road ~= roadOf[stop] and apart(nodes[node], nodes[stop]) <= JOIN then
				local known = best[road]
				if known == nil or apart(nodes[node], nodes[stop]) < apart(nodes[known], nodes[stop]) then
					best[road] = node
				end
			end
		end
		for _, node in best do
			join(stop, node)
		end
	end
	for id, realm in RealmConfig.Realms do
		local lane = add(realm.Road)
		join(lane, nearest(realm.Road, last))
		gates[id] = add(realm.Gate)
		join(gates[id], lane)
	end
end

-- How far every place on the roads is from this kingdom, and where one goes next
local function wayOf(realm: string): Way
	if #nodes == 0 then
		build()
	end
	local known = ways[realm]
	if known then
		return known
	end
	local far, back, done = table.create(#nodes, math.huge), table.create(#nodes, 0), table.create(#nodes, false)
	far[gates[realm]] = 0
	while true do
		local at, least = 0, math.huge
		for node = 1, #nodes do
			if not done[node] and far[node] < least then
				at, least = node, far[node]
			end
		end
		if at == 0 then
			break
		end
		done[at] = true
		for _, node in edges[at] do
			local length = least + apart(nodes[at], nodes[node])
			if length < far[node] then
				far[node], back[node] = length, at
			end
		end
	end
	local way = { Far = far, Back = back }
	ways[realm] = way
	return way
end

local function wet(a: Point, b: Point): boolean
	for step = 1, 6 do
		local share = step / 7
		local _, afloat = Land.TravelAt(a[1] + (b[1] - a[1]) * share, a[2] + (b[2] - a[2]) * share)
		if afloat then
			return true
		end
	end
	return false
end

-- Where someone at `spot` steps onto the roads to get to this kingdom soonest
local function entry(way: Way, spot: Point): number
	local best, least = 1, math.huge
	for node, far in way.Far do
		local off = apart(nodes[node], spot)
		local cost = far + off * WILD
		if cost < least and (off < 20 or not wet(spot, nodes[node]) or far + off * WET < least) then
			if off >= 20 and wet(spot, nodes[node]) then
				cost = far + off * WET
			end
			if cost < least then
				best, least = node, cost
			end
		end
	end
	return best
end

local function measure(points: { Point }): Route
	local marks: { number } = { 0 }
	local length = 0
	for index = 2, #points do
		length += apart(points[index - 1], points[index])
		marks[index] = length
	end
	return { Points = points, Marks = marks, Length = length }
end

function TradeRoute.Find(realm: string, x: number, z: number): Route
	local way = wayOf(realm)
	local spot: Point = { x, z }
	local points: { Point } = {}
	local node = entry(way, spot)
	while node ~= 0 do
		table.insert(points, 1, nodes[node])
		node = way.Back[node]
	end
	table.insert(points, spot)
	return measure(points)
end

-- Where one is after so many studs from the gate, and the direction towards the golem
function TradeRoute.At(route: Route, studs: number): (number, number, number, number)
	local marks, points = route.Marks, route.Points
	studs = math.clamp(studs, 0, route.Length)
	local low, high = 1, #marks
	while high - low > 1 do
		local middle = (low + high) // 2
		if marks[middle] <= studs then
			low = middle
		else
			high = middle
		end
	end
	local a, b = points[low], points[high]
	local long = math.max(1e-6, marks[high] - marks[low])
	local share = (studs - marks[low]) / long
	return a[1] + (b[1] - a[1]) * share, a[2] + (b[2] - a[2]) * share, (b[1] - a[1]) / long, (b[2] - a[2]) / long
end

-- For someone who is `studs` along `old` when the golem is somewhere else: what they walked already, and from there over to
-- the `new` way and along it. So they turn instead of jumping.
function TradeRoute.Turn(old: Route, studs: number, new: Route): Route
	local x, z = TradeRoute.At(old, studs)
	local here: Point = { x, z }
	local points: { Point } = {}
	for index, mark in old.Marks do
		if mark < studs - 0.1 then
			table.insert(points, old.Points[index])
		end
	end
	table.insert(points, here)
	local best, least = 0, math.huge
	for step = 0, math.floor(new.Length / 10) do
		local nx, nz = TradeRoute.At(new, step * 10)
		local far = apart(here, { nx, nz })
		if far < least then
			best, least = step * 10, far
		end
	end
	for index, mark in new.Marks do
		if mark > best or index == #new.Marks then
			table.insert(points, new.Points[index])
		end
	end
	return measure(points)
end

-- How long a caravan walks one way
function TradeRoute.Seconds(length: number): number
	return math.ceil(math.max(TradeConfig.LeastSeconds, length / TradeConfig.Speed))
end

return table.freeze(TradeRoute)
