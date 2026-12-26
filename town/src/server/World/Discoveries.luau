--!strict
-- Builds what stands at each place of DiscoveryConfig, with the builders of World/Regions, and keeps the lights there:
-- fireflies only come out at night, and the lighthouse blinks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local OddPlaces = require(script.Parent.Places.OddPlaces)
local Waystone = require(script.Parent.Places.Waystone)
local Config = ReplicatedStorage.Shared.Config
local DiscoveryConfig = require(Config.DiscoveryConfig)
local IslandConfig = require(Config.IslandConfig)

export type Builder = (folder: Folder, base: CFrame, dice: Kit.Dice, lights: OddPlaces.Lights) -> ()

local BLINK_SECONDS = 4
local BLINK_SHARE = 0.35 -- of that time the lamp is dark

local Discoveries = {}

local lights: OddPlaces.Lights = { Fireflies = {}, Swarm = {}, Lamps = {}, Beacon = nil }
local wasNight: boolean? = nil
local wasLit: boolean? = nil

-- What stands at a place gets a frame on the ground whose front (-Z) looks towards the meadow.
function Discoveries.Build(parent: Instance, builders: { [string]: Builder })
	local folder = Kit.Folder(parent, "Discoveries")
	for id, discovery in DiscoveryConfig do
		if discovery.Deed then
			continue -- given by a deed, nothing stands there
		end
		local build = if discovery.Waystone then Waystone.Build else builders[id]
		assert(build, `nothing to build for the discovery {id}`)
		local at = discovery.Position
		local center = Vector3.new(0, at.Y, 0)
		local base = if (at - center).Magnitude < 1 then CFrame.new(at) else CFrame.lookAt(at, center)
		build(Kit.Folder(folder, id), base, Kit.Dice(IslandConfig.Seed + 40 + discovery.Order), lights)
	end
	Discoveries.Animate(0, false)
end

-- Called a few times a second. Touches parts only when something changes.
function Discoveries.Animate(seconds: number, night: boolean)
	if night ~= wasNight then
		wasNight = night
		for _, part in lights.Fireflies do
			part.Transparency = if night then 0 else 1
		end
		for _, swarm in lights.Swarm do
			swarm.Enabled = night
		end
	end
	local lit = seconds % BLINK_SECONDS >= BLINK_SECONDS * BLINK_SHARE
	if lit ~= wasLit then
		wasLit = lit
		for _, lamp in lights.Lamps do
			lamp.Material = if lit then Enum.Material.Neon else Enum.Material.Glass
		end
		if lights.Beacon then
			lights.Beacon.Enabled = lit
		end
	end
end

return table.freeze(Discoveries)
