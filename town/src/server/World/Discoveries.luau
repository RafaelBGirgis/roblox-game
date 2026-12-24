--!strict
-- Builds what stands at each place of DiscoveryConfig, and keeps the lights there: fireflies only come out at night,
-- and the lighthouse blinks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local GiantThings = require(script.Parent.Places.GiantThings)
local OddPlaces = require(script.Parent.Places.OddPlaces)
local Config = ReplicatedStorage.Shared.Config
local DiscoveryConfig = require(Config.DiscoveryConfig)
local IslandConfig = require(Config.IslandConfig)
local WorldConfig = require(Config.WorldConfig)

local BLINK_SECONDS = 4
local BLINK_SHARE = 0.35 -- of that time the lamp is dark

local Discoveries = {}

local lights: OddPlaces.Lights = { Fireflies = {}, Swarm = {}, Lamps = {}, Beacon = nil }
local wasNight: boolean? = nil
local wasLit: boolean? = nil

function Discoveries.Build(parent: Instance)
	local folder = Kit.Folder(parent, "Discoveries")
	local dice = Kit.Dice(IslandConfig.Seed + 4)
	local builders: { [string]: (Folder, CFrame) -> () } = {
		OldBoot = GiantThings.OldBoot,
		TeaTable = GiantThings.TeaTable,
		SummitChair = GiantThings.SummitChair,
		HatStump = GiantThings.HatStump,
		MarbleRing = GiantThings.MarbleRing,
		SingingStones = OddPlaces.SingingStones,
		SunkenBell = function(place: Folder, base: CFrame)
			OddPlaces.SunkenBell(place, base, WorldConfig.WaterLevel)
		end,
		Lighthouse = function(place: Folder, base: CFrame)
			OddPlaces.Lighthouse(place, base, lights)
		end,
		FallenGiant = function(place: Folder, base: CFrame)
			OddPlaces.FallenGiant(place, base, dice)
		end,
		FireflyHollow = function(place: Folder, base: CFrame)
			OddPlaces.FireflyHollow(place, base, dice, lights)
		end,
	}
	for id, discovery in DiscoveryConfig do
		local build = builders[id]
		assert(build, `nothing to build for the discovery {id}`)
		local at = discovery.Position
		build(Kit.Folder(folder, id), CFrame.lookAt(at, Vector3.new(0, at.Y, 0)))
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
