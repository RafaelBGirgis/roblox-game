--!strict
-- Waking Meadow. Build makes what stands all over the region, Discoveries what stands at its places in DiscoveryConfig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local GiantThings = require(World.Places.GiantThings)
local OddPlaces = require(World.Places.OddPlaces)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local Home = {}

function Home.Build(_folder: Folder, _dice: Kit.Dice) end

Home.Discoveries = {
	TeaTable = function(folder: Folder, base: CFrame)
		GiantThings.TeaTable(folder, base)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	HatStump = function(folder: Folder, base: CFrame)
		GiantThings.HatStump(folder, base)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	FireflyHollow = function(folder: Folder, base: CFrame, dice: Kit.Dice, lights: OddPlaces.Lights)
		OddPlaces.FireflyHollow(folder, base, dice, lights)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	SunkenBell = function(folder: Folder, base: CFrame)
		OddPlaces.SunkenBell(folder, base, WorldConfig.WaterLevel)
		Kit.Grow(folder, base.Position, 1.5)
	end,
}

return table.freeze(Home)
