--!strict
-- Weeping Fen. Build makes what stands all over the region, Discoveries what stands at its places in DiscoveryConfig.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local GiantThings = require(World.Places.GiantThings)

local Fen = {}

function Fen.Build(_folder: Folder, _dice: Kit.Dice) end

Fen.Discoveries = {
	OldBoot = function(folder: Folder, base: CFrame)
		GiantThings.OldBoot(folder, base)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	DrownedMill = function(folder: Folder, base: CFrame)
		Kit.Disc(folder, base, 12, 20, Palette.Ruin, { Collide = true })
	end,
}

return table.freeze(Fen)
