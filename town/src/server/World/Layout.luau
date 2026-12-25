--!strict
-- Questions about the overworld and Battle Isle. No Instances, so tests can run it. The ground itself is Shared/World/Land.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage.Shared.Config
local BattleConfig = require(Config.BattleConfig)
local DeedConfig = require(Config.DeedConfig)
local DeepConfig = require(Config.DeepConfig)
local DiscoveryConfig = require(Config.DiscoveryConfig)
local HamletRules = require(ReplicatedStorage.Shared.HamletRules)
local IslandConfig = require(Config.IslandConfig)
local Land = require(ReplicatedStorage.Shared.World.Land)
local RealmConfig = require(Config.RealmConfig)
local WorldConfig = require(Config.WorldConfig)

local DEED_ROOM = 34 -- clear ground around each step of a deed, or its own radius where that is smaller

local Layout = {}

-- Where deeds happen, as x, z and the room they need
local deedSpots: { { number } } = {}
for _, deed in DeedConfig.List do
	for _, step in deed.Steps do
		if step.Kind ~= "Rain" then
			table.insert(deedSpots, { step.X, step.Z, math.min(step.Radius, DEED_ROOM) })
		end
	end
end

function Layout.FlatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- nil on dry land, and out past the sea around the land: under Battle Isle it is only for looks. Also nil far above the
-- water, where the Deep and Battle Isle are.
function Layout.WaterSurfaceAt(position: Vector3): number?
	if position.Y > 1000 or not Land.IsInside(position.X, position.Z) then
		return nil
	end
	return Land.WaterAt(position.X, position.Z)
end

-- True on or near the ground that a discovery stands on.
function Layout.NearDiscovery(position: Vector3, margin: number): boolean
	for _, discovery in DiscoveryConfig do
		if not discovery.Deed and Layout.FlatDistance(position, discovery.Position) < discovery.Radius + margin then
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
			not discovery.Deed
			and Layout.FlatDistance(position, discovery.Position) <= discovery.Radius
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
	if Layout.NearDiscovery(position, radius + 4) then
		return false
	end
	local moss, door = WorldConfig.OldMoss, DeepConfig.Door
	if
		Layout.FlatDistance(position, moss.Position) < moss.Scale * 5.6 + radius
		or Layout.FlatDistance(position, door.Position) < 62 + radius
		or Layout.FlatDistance(position, Vector3.zero) < 60 + radius
	then
		return false
	end
	for _, gather in WorldConfig.Gathers do
		if Layout.FlatDistance(position, gather.At) < WorldConfig.GatherRadius + 6 + radius then
			return false
		end
	end
	for _, realm in RealmConfig.Realms do
		if Layout.FlatDistance(position, Vector3.new(realm.X, 0, realm.Z)) < RealmConfig.Room + radius then
			return false
		end
	end
	if HamletRules.OnGround(position.X, position.Z, radius) then
		return false
	end
	for _, spot in deedSpots do
		local x, z, room = position.X - spot[1], position.Z - spot[2], spot[3] + radius
		if x * x + z * z < room * room then
			return false
		end
	end
	return true
end

return table.freeze(Layout)
