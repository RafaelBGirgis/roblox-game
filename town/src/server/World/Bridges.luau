--!strict
-- Bridges for wagons, wherever a road crosses water (Shared/World/Land finds the places and grades the roads up to them).
-- Spans of 20 studs from art/world/land.py laid end to end: stone in the high country, timber in the wet and the wooded one.
-- The Waking Meadow has one of its own (Places/HomeThings). What carries a golem are invisible slabs as high as Land.WayAt
-- says, with a ramp at each end; the rails are only seen, so that nobody is held by them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local RegionConfig = require(ReplicatedStorage.Shared.Config.RegionConfig)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

local SET = "WorldLand"
local SPAN = 20 -- length of a model
local TIMBER: { [RegionConfig.RegionId]: boolean } = { Fen = true, Elderwood = true, Shallows = true }
local TINTS: { [RegionConfig.RegionId]: Color3 } = {
	RedSteps = Color3.fromRGB(255, 214, 192),
	Frostcrown = Color3.fromRGB(236, 242, 252),
}

local THICK = 3 -- of the slabs
local RAMP = 7 -- how far a ramp reaches over the bank
local ROOT = 0.5 -- how deep it ends in the ground
local BOW = 5 -- length of a slab where the deck is a bow

local Bridges = {}

-- One slab from a to b, both on its upper side
local function slab(folder: Instance, a: Vector3, b: Vector3)
	local frame = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -THICK / 2, 0)
	Kit.Box(
		folder,
		frame,
		Vector3.new(RegionConfig.RoadHalf * 2, THICK, (b - a).Magnitude + 0.3),
		Color3.new(1, 1, 1),
		{ Name = "Solid", Transparency = 1, Collide = true }
	)
end

local function carry(folder: Instance, bridge: Land.Bridge)
	local from, to = bridge.From, bridge.To
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local long, way = flat.Magnitude, flat.Unit
	-- The bow of the Waking Meadow lies on the banks and begins before the water
	local out = if bridge.Region == "Home" then 3.9 else 0
	local pieces = if out > 0 then math.ceil((long + out * 2) / BOW) else 1
	local points: { Vector3 } = {}
	for index = 0, pieces do
		local along = -out + (long + out * 2) * index / pieces
		local x, z = from.X + way.X * along, from.Z + way.Z * along
		local y = if out > 0 then Land.WayAt(x, z) else from.Y + (to.Y - from.Y) * index / pieces
		table.insert(points, Vector3.new(x, y, z))
	end
	-- Down into the ground at both ends
	local function foot(at: Vector3, sign: number): Vector3
		local x, z = at.X + way.X * RAMP * sign, at.Z + way.Z * RAMP * sign
		return Vector3.new(x, math.min(Land.HeightAt(x, z), at.Y) - ROOT, z)
	end
	table.insert(points, 1, foot(points[1], -1))
	table.insert(points, foot(points[#points], 1))
	for index = 1, #points - 1 do
		slab(folder, points[index], points[index + 1])
	end
end

function Bridges.Build(folder: Instance, id: RegionConfig.RegionId)
	for _, bridge in Land.Bridges do
		if bridge.Region == id then
			carry(folder:FindFirstChild("BridgeDecks") or Kit.Folder(folder, "BridgeDecks"), bridge)
		end
	end
	if id == "Home" then
		return
	end
	local into: Folder? = nil
	for _, bridge in Land.Bridges do
		if bridge.Region ~= id then
			continue
		end
		local place = into or Kit.Folder(folder, "Bridges")
		into = place
		local tint = TINTS[id]
		local from, to = bridge.From, bridge.To
		local long = (to - from).Magnitude
		local count = math.max(1, math.round(long / SPAN))
		local name = if TIMBER[id] then "TimberSpan" else "StoneSpan"
		for span = 0, count - 1 do
			local at = from:Lerp(to, span / count)
			Models.Place(
				place,
				SET,
				name,
				CFrame.lookAt(at, to),
				Vector3.new(1.08, 1, long / count / SPAN),
				{ Shadow = true, Tint = tint }
			)
		end
		-- Its way in, at both ends; also the last pier's other half
		Models.Place(place, SET, "BridgeHead", CFrame.lookAt(from, to), 1, { Shadow = true, Tint = tint })
		Models.Place(place, SET, "BridgeHead", CFrame.lookAt(to, from), 1, { Shadow = true, Tint = tint })
	end
end

return table.freeze(Bridges)
