--!strict
-- Bridges for wagons, wherever a road crosses water (Shared/World/Land finds the places and grades the roads up to them).
-- Spans of 20 studs from art/world/land.py laid end to end: stone in the high country, timber in the wet and the wooded one.
-- The Waking Meadow has one of its own (Places/HomeThings). Nothing is solid: golems wade beside or below.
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

local Bridges = {}

function Bridges.Build(folder: Instance, id: RegionConfig.RegionId)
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
