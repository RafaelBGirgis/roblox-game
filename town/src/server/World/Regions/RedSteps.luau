--!strict
-- Red Steps. Build makes what stands all over the region, Discoveries what stands at its places in DiscoveryConfig.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)

local RedSteps = {}

function RedSteps.Build(_folder: Folder, _dice: Kit.Dice) end

RedSteps.Discoveries = {
	SunOven = function(folder: Folder, base: CFrame)
		Kit.Disc(folder, base, 12, 20, Palette.Ruin, { Collide = true })
	end,
	EchoArch = function(folder: Folder, base: CFrame)
		Kit.Disc(folder, base, 12, 20, Palette.Ruin, { Collide = true })
	end,
}

return table.freeze(RedSteps)
