--!strict
-- The way of a squad over the land (WAR.md): straight when it is near or dry and not much longer that way, else along the roads
-- and over their bridges. Pure. Soldiers climb what a golem cannot, so only water counts.
local Shared = script.Parent.Parent
local Land = require(Shared.World.Land)
local WarConfig = require(Shared.Config.WarConfig)

export type Point = { number } -- x, z

local WarRoute = {}

local JOIN = 70 -- the end of a road leads on to others this near
local WILD = WarConfig.RoadSpeed -- a stud beside the roads costs so many on them
local WET = 12 -- and in water so many: a bridge is worth a long way round
local LOOK = 30 -- studs between two looks for water
local KEPT = 40 -- fields of ways that are remembered

local nodes: { Point } = {}
local edges: { { number } } = {}
type Field = { Far: { number }, Next: { number } }
local fields: { [number]: Field } = {}
local order: { number } = {}

local function apart(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

local function build()
	local roadOf: { number }, ends: { number } = {}, {}
	for road, line in Land.Roads do
		for index, point in line do
			table.insert(nodes, point)
			table.insert(edges, {} :: { number })
			local node = #nodes
			roadOf[node] = road
			if index > 1 then
				table.insert(edges[node], node - 1)
				table.insert(edges[node - 1], node)
			end
			if index == 1 or index == #line then
				table.insert(ends, node)
			end
		end
	end
	for _, stop in ends do
		local best: { [number]: number } = {}
		for node, point in nodes do
			local road = roadOf[node]
			local far = apart(point[1], point[2], nodes[stop][1], nodes[stop][2])
			if road ~= roadOf[stop] and far <= JOIN then
				local known = best[road]
				if known == nil or far < apart(nodes[known][1], nodes[known][2], nodes[stop][1], nodes[stop][2]) then
					best[road] = node
				end
			end
		end
		for _, node in best do
			table.insert(edges[stop], node)
			table.insert(edges[node], stop)
		end
	end
end

-- How far every place on the roads is from this one, and where one goes next
local function fieldOf(goal: number): Field
	local known = fields[goal]
	if known then
		return known
	end
	local count = #nodes
	local far, back, done = table.create(count, math.huge), table.create(count, 0), table.create(count, false)
	far[goal] = 0
	local open: { [number]: true } = { [goal] = true }
	while next(open) do
		local at, least = 0, math.huge
		for node in open do
			if far[node] < least then
				at, least = node, far[node]
			end
		end
		open[at] = nil
		done[at] = true
		for _, node in edges[at] do
			local length = least + apart(nodes[at][1], nodes[at][2], nodes[node][1], nodes[node][2])
			if not done[node] and length < far[node] then
				far[node], back[node] = length, at
				open[node] = true
			end
		end
	end
	local field = { Far = far, Next = back }
	fields[goal] = field
	table.insert(order, goal)
	if #order > KEPT then
		fields[table.remove(order, 1) :: number] = nil
	end
	return field
end

-- Studs of water on a straight line
function WarRoute.Wet(ax: number, az: number, bx: number, bz: number): number
	local long = apart(ax, az, bx, bz)
	local looks = math.ceil(long / LOOK)
	local wet = 0
	for look = 1, looks do
		local share = (look - 0.5) / looks
		local _, afloat = Land.TravelAt(ax + (bx - ax) * share, az + (bz - az) * share)
		if afloat then
			wet += long / looks
		end
	end
	return wet
end

local function cost(ax: number, az: number, bx: number, bz: number): number
	return apart(ax, az, bx, bz) * WILD + WarRoute.Wet(ax, az, bx, bz) * WET
end

-- The nodes nearest to a spot, at most `most`
local function nearest(x: number, z: number, most: number): { number }
	local list: { number } = {}
	for node in nodes do
		table.insert(list, node)
	end
	local far: { number } = {}
	for node, point in nodes do
		far[node] = apart(point[1], point[2], x, z)
	end
	table.sort(list, function(a: number, b: number): boolean
		return far[a] < far[b]
	end)
	return table.move(list, 1, math.min(most, #list), 1, {})
end

-- The points to go to one after the other, without the start; the last one is the goal
function WarRoute.Find(ax: number, az: number, bx: number, bz: number): { Point }
	local goal: Point = { bx, bz }
	local straight = apart(ax, az, bx, bz)
	local direct = cost(ax, az, bx, bz)
	if straight <= WarConfig.Direct and WarRoute.Wet(ax, az, bx, bz) < LOOK * 1.5 then
		return { goal }
	end
	if #nodes == 0 then
		build()
	end
	local best, from, to = direct, 0, 0
	local starts = nearest(ax, az, 60)
	for _, last in nearest(bx, bz, 3) do
		local field = fieldOf(last)
		local out = cost(nodes[last][1], nodes[last][2], bx, bz)
		for _, first in starts do
			local rough = apart(ax, az, nodes[first][1], nodes[first][2]) * WILD + field.Far[first] + out
			if rough < best then
				local whole = cost(ax, az, nodes[first][1], nodes[first][2]) + field.Far[first] + out
				if whole < best then
					best, from, to = whole, first, last
				end
			end
		end
	end
	if from == 0 then
		return { goal }
	end
	local points: { Point } = {}
	local field = fieldOf(to)
	local node = from
	while node ~= 0 do
		table.insert(points, nodes[node])
		node = field.Next[node]
	end
	table.insert(points, goal)
	return points
end

function WarRoute.Length(ax: number, az: number, points: { Point }): number
	local length = 0
	for _, point in points do
		length += apart(ax, az, point[1], point[2])
		ax, az = point[1], point[2]
	end
	return length
end

return table.freeze(WarRoute)
