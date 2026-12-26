--!strict
-- Where a golem goes that is told to walk to something on the map by itself: near enough to find it, and before the gate of a
-- kingdom, not into its yard. WalkRoute ends at the free ground nearest to it. Pure.
local Shared = script.Parent.Parent
local DeedConfig = require(Shared.Config.DeedConfig)
local DeepConfig = require(Shared.Config.DeepConfig)
local DiscoveryConfig = require(Shared.Config.DiscoveryConfig)
local RealmConfig = require(Shared.Config.RealmConfig)
local WorldConfig = require(Shared.Config.WorldConfig)

local GATE_OUT = 24 -- studs before a kingdom's gate

local WalkTargets = {}

local targets: { [string]: { number } } = {}
for id, place in DiscoveryConfig do
	if not place.Deed then
		targets[id] = { place.Position.X, place.Position.Z }
	end
end
for id, realm in RealmConfig.Realms do
	local out = GATE_OUT / math.max(1, math.sqrt((realm.Gate[1] - realm.X) ^ 2 + (realm.Gate[2] - realm.Z) ^ 2))
	targets[id] = { realm.Gate[1] + (realm.Gate[1] - realm.X) * out, realm.Gate[2] + (realm.Gate[2] - realm.Z) * out }
end
for index, gather in WorldConfig.Gathers do
	targets[`Gather{index}`] = { gather.At.X, gather.At.Z }
end
for _, deed in DeedConfig.List do
	targets[deed.Id] = { deed.Steps[1].X, deed.Steps[1].Z }
end
do
	-- Beside the stair, on the meadow's side
	local door = DeepConfig.Door
	local x, z = -door.Position.X, -door.Position.Z
	local far = math.max(1, math.sqrt(x * x + z * z))
	local out = door.Radius + 10
	targets.DeepDoor = { door.Position.X + x / far * out, door.Position.Z + z / far * out }
	local moss = WorldConfig.OldMoss
	targets.OldMoss = { moss.Position.X, moss.Position.Z + moss.Scale * 2 + 30 }
end

-- x and z; nil for what is not on the map. The ids are those of the map's signs.
function WalkTargets.Of(id: string): { number }?
	return targets[id]
end

return table.freeze(WalkTargets)
