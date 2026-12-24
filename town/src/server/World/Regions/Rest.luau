--!strict
-- Giants' Rest. Build makes what stands all over the region, Discoveries what stands at its places in DiscoveryConfig.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local OddPlaces = require(World.Places.OddPlaces)

local Rest = {}

function Rest.Build(_folder: Folder, _dice: Kit.Dice) end

Rest.Discoveries = {
	FallenGiant = function(folder: Folder, base: CFrame, dice: Kit.Dice)
		OddPlaces.FallenGiant(folder, base, dice)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	SingingStones = function(folder: Folder, base: CFrame)
		OddPlaces.SingingStones(folder, base)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	OpenHand = function(folder: Folder, base: CFrame)
		Kit.Disc(folder, base, 12, 20, Palette.Ruin, { Collide = true })
	end,
}

return table.freeze(Rest)
