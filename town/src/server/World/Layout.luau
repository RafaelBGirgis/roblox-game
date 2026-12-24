--!strict
-- The island as numbers: heights, spiral steps and who is standing in water. No Instances, so tests can run it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage.Shared.Config
local BattleConfig = require(Config.BattleConfig)
local DiscoveryConfig = require(Config.DiscoveryConfig)
local IslandConfig = require(Config.IslandConfig)
local WorldConfig = require(Config.WorldConfig)

export type Step = { Index: number, Angle: number, Radius: number, Width: number, Top: number }

local Layout = {}

function Layout.FlatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- One bar of the mountain's double spiral, 1 at the foot.
function Layout.MountainStep(index: number): Step
	local shape = IslandConfig.Mountain
	local along = (index - 1) / (shape.Steps - 1)
	local radius = shape.FootRadius + (shape.TopRadius - shape.FootRadius) * along
	return {
		Index = index,
		Angle = math.rad(shape.StartDegrees + (index - 1) * shape.StepDegrees),
		Radius = radius,
		Width = 2 * radius * math.tan(math.rad(shape.StepDegrees / 2)) * 1.04,
		Top = WorldConfig.Mountain.Height * index / shape.Steps,
	}
end

-- A point on the path: `side` 0 or 1 picks the spiral, `lane` 0..1 goes from its inner to its outer edge.
function Layout.PathPoint(step: Step, side: number, lane: number): Vector3
	local shape = IslandConfig.Mountain
	local halfTurn = 180 / shape.StepDegrees
	local inner = shape.SummitRadius
	if step.Index + halfTurn <= shape.Steps then
		inner = Layout.MountainStep(step.Index + halfTurn).Radius
	end
	local radius = inner + (step.Radius - inner) * lane
	local angle = step.Angle + side * math.pi
	local center = WorldConfig.Mountain.Center
	return Vector3.new(center.X + math.cos(angle) * radius, step.Top, center.Z + math.sin(angle) * radius)
end

-- Height of the shore or lake bowl at a point, 0 on the flat of the island. The mountain is left out.
function Layout.BedAt(position: Vector3): number
	local lake = Layout.FlatDistance(position, WorldConfig.Lake.Center)
	local rim, shelf, floor = IslandConfig.LakeRim, IslandConfig.LakeShelf, IslandConfig.LakeFloor
	if lake < floor.Radius then
		return floor.Y
	elseif lake < shelf.Radius then
		return floor.Y + (shelf.Y - floor.Y) * (lake - floor.Radius) / (shelf.Radius - floor.Radius)
	elseif lake < rim then
		return shelf.Y * (rim - lake) / (rim - shelf.Radius)
	end
	local shore = IslandConfig.Shore
	local out = Vector3.new(position.X, 0, position.Z).Magnitude
	return IslandConfig.SeaBed * math.clamp((out - shore.Top) / (shore.Foot - shore.Top), 0, 1)
end

-- nil on dry land, and out past the sea around the island: under Battle Isle it is only for looks.
function Layout.WaterSurfaceAt(position: Vector3): number?
	if Layout.FlatDistance(position, Vector3.zero) > IslandConfig.SeaReach then
		return nil
	end
	return if Layout.BedAt(position) < WorldConfig.WaterLevel then WorldConfig.WaterLevel else nil
end

-- True on or near the ground that a discovery stands on.
function Layout.NearDiscovery(position: Vector3, margin: number): boolean
	for _, discovery in DiscoveryConfig do
		if Layout.FlatDistance(position, discovery.Position) < discovery.Radius + margin then
			return true
		end
	end
	return false
end

-- The discovery a body at this position stands at. Whether it can be found now (NightOnly) is WorldService's question.
function Layout.DiscoveryAt(position: Vector3): string?
	for id, discovery in DiscoveryConfig do
		local height = position.Y - discovery.Position.Y
		if
			Layout.FlatDistance(position, discovery.Position) <= discovery.Radius
			and height > -IslandConfig.DiscoveryBelow
			and height < IslandConfig.DiscoveryAbove
		then
			return id
		end
	end
	return nil
end

-- Where fighter `index` starts: soles on the ground, looking at the middle. Counts round after the last place.
function Layout.IsleSpawn(index: number): CFrame
	local shape, center = IslandConfig.Isle, BattleConfig.Rules.Isle.Center
	-- Neighbours in the list start on opposite sides, so that two fighters never begin next to each other.
	local half = shape.Spawns / 2
	local turn = (math.floor(index) - 1) % shape.Spawns
	local place = math.floor(turn / 2) + (turn % 2) * half
	local angle = (place + 0.5) * 2 * math.pi / shape.Spawns
	local at = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * shape.SpawnAt * BattleConfig.Rules.Isle.Grow
	return CFrame.lookAt(at, center)
end

function Layout.IsOnIsle(position: Vector3): boolean
	local isle = BattleConfig.Rules.Isle
	return Layout.FlatDistance(position, isle.Center) <= isle.Radius
		and position.Y > isle.Center.Y - 1
		and position.Y < isle.Center.Y + 600
end

-- Room for decoration: true when a thing of this radius stands clear of the special places.
function Layout.IsFree(position: Vector3, radius: number): boolean
	if position.Magnitude + radius > IslandConfig.Shore.Top - 6 then
		return false
	end
	local taken: { { At: Vector3, Radius: number } } = {
		{ At = WorldConfig.Lake.Center, Radius = IslandConfig.LakeRim + 4 },
		{ At = WorldConfig.Mountain.Center, Radius = WorldConfig.Mountain.Radius + 2 },
		{ At = WorldConfig.OldMoss.Position, Radius = WorldConfig.OldMoss.Scale * 5.6 },
		{ At = Vector3.zero, Radius = 34 },
	}
	for _, place in taken do
		if Layout.FlatDistance(position, place.At) < place.Radius + radius then
			return false
		end
	end
	for _, list in { WorldConfig.Groves, WorldConfig.Outcrops } do
		for _, center in list do
			if Layout.FlatDistance(position, center) < WorldConfig.GatherRadius + 6 + radius then
				return false
			end
		end
	end
	return true
end

return table.freeze(Layout)
