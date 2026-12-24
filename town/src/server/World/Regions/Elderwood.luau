--!strict
-- Elderwood. Build makes what stands all over the region, Discoveries what stands at its places in DiscoveryConfig.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)

local Elderwood = {}

function Elderwood.Build(_folder: Folder, _dice: Kit.Dice) end

Elderwood.Discoveries = {
	HollowTree = function(folder: Folder, base: CFrame)
		Kit.Disc(folder, base, 12, 20, Palette.Ruin, { Collide = true })
	end,
	MoonMushrooms = function(folder: Folder, base: CFrame)
		Kit.Disc(folder, base, 12, 20, Palette.Ruin, { Collide = true })
	end,
}

return table.freeze(Elderwood)
