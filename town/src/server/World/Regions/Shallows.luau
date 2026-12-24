--!strict
-- Coral Shallows. Build makes what stands all over the region, Discoveries what stands at its places in DiscoveryConfig.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local OddPlaces = require(World.Places.OddPlaces)

local Shallows = {}

function Shallows.Build(_folder: Folder, _dice: Kit.Dice) end

Shallows.Discoveries = {
	Lighthouse = function(folder: Folder, base: CFrame, _dice: Kit.Dice, lights: OddPlaces.Lights)
		OddPlaces.Lighthouse(folder, base, lights)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	ShellThrone = function(folder: Folder, base: CFrame)
		Kit.Disc(folder, base, 12, 20, Palette.Ruin, { Collide = true })
	end,
}

return table.freeze(Shallows)
