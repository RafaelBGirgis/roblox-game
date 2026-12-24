--!strict
-- Where mushrooms can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local World = script.Parent.Parent
local Kit = require(World.Kit)

return function(folder: Folder, at: Vector3, _dice: Kit.Dice)
	Kit.Drum(folder, at, 6, 12, Color3.fromRGB(230, 200, 120))
end
