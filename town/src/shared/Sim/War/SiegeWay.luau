--!strict
-- What "up" and "down" mean on the colossus, whatever the camera does: up is on towards the nearest glowing stone, down is back
-- towards the ground. For the players' keys, and to say in words where it goes.
local Shared = script.Parent.Parent.Parent
local CONFIG = require(Shared.Config.Modes.Siege)
local WAYS = require(Shared.Config.Modes.SiegeRoutes)
local SiegeSim = require(script.Parent.SiegeSim)

local DOWNHILL = 3 -- climbing down to a stone counts this much longer: first those above

local SiegeWay = {}

local function cost(way: number, to: string): number
	local one = WAYS[way]
	local from = if one.To == to then one.From else one.To
	return one.Length * (if CONFIG.Nodes[to].Height < CONFIG.Nodes[from].Height then DOWNHILL else 1)
end

-- From every place how far it is to `to`
local function field(to: string): { [string]: number }
	local far: { [string]: number } = { [to] = 0 }
	local queue = { to }
	while #queue > 0 do
		local at = table.remove(queue, 1) :: string
		for _, next in SiegeSim.Around[at] do
			local length = far[at] + cost(next.Way, at)
			if far[next.To] == nil or length < far[next.To] - 1e-9 then
				far[next.To] = length
				table.insert(queue, next.To)
			end
		end
	end
	return far
end

local TO: { [string]: { [string]: number } } = {}
for node in CONFIG.Nodes do
	TO[node] = field(node)
end

local function away(spot: SiegeSim.Spot, to: string): number
	local way = WAYS[spot.Way]
	local node = SiegeSim.NodeAt(spot)
	if node then
		return TO[to][node]
	end
	return math.min(
		TO[to][way.To] + (1 - spot.Share) * cost(spot.Way, way.To),
		TO[to][way.From] + spot.Share * cost(spot.Way, way.From)
	)
end

-- The nearest stone that glows; `but`: not this one
function SiegeWay.Goal(siege: any, spot: SiegeSim.Spot, but: string?): string?
	local best, least = nil :: string?, math.huge
	for stone in CONFIG.Stones do
		if stone ~= but and SiegeSim.Open(siege, stone) then
			local far = away(spot, stone)
			if far < least - 1e-6 or (math.abs(far - least) <= 1e-6 and best and stone < best) then
				best, least = stone, far
			end
		end
	end
	return best
end

-- The next place on the way to `goal`, and the way there; nil: he is there
function SiegeWay.Up(spot: SiegeSim.Spot, goal: string): (string?, number?)
	local node = SiegeSim.NodeAt(spot)
	local far = TO[goal]
	if node == nil then
		local way = WAYS[spot.Way]
		local on = far[way.To] + (1 - spot.Share) * cost(spot.Way, way.To)
		local back = far[way.From] + spot.Share * cost(spot.Way, way.From)
		return if on <= back then way.To else way.From, spot.Way
	elseif node == goal then
		return nil, nil
	end
	local best, bestWay, least = nil :: string?, nil :: number?, math.huge
	for _, next in SiegeSim.Around[node] do
		local length = far[next.To] + cost(next.Way, next.To)
		if length < least then
			best, bestWay, least = next.To, next.Way, length
		end
	end
	return best, bestWay
end

-- The next place lower down, the way that ends at the ground; nil: there is none
function SiegeWay.Down(spot: SiegeSim.Spot): (string?, number?)
	local node = SiegeSim.NodeAt(spot)
	if node == nil then
		local way = WAYS[spot.Way]
		local lower = CONFIG.Nodes[way.To].Height < CONFIG.Nodes[way.From].Height
		return if lower then way.To else way.From, spot.Way
	end
	local best, bestWay, least = nil :: string?, nil :: number?, math.huge
	for _, next in SiegeSim.Around[node] do
		if CONFIG.Nodes[next.To].Height < CONFIG.Nodes[node].Height then
			local far = math.min(TO.FootL[next.To], TO.FootR[next.To])
			if far < least then
				best, bestWay, least = next.To, next.Way, far
			end
		end
	end
	return best, bestWay
end

-- Whether he gets his breath back here before he goes on up. `was`: he does so already
function SiegeWay.Rests(spot: SiegeSim.Spot, grip: number, was: boolean): boolean
	local node = SiegeSim.NodeAt(spot)
	return node ~= nil
		and CONFIG.Nodes[node].Ledge == true
		and grip < (if was then CONFIG.Breath.Until else CONFIG.Breath.Below)
end

return SiegeWay
