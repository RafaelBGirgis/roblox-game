--!strict
-- The Frozen Yawn: the face of an old giant who fell asleep in his nightcap. His mouth is a cave of ice. One model, and
-- what a golem bumps into when he walks in on the tongue.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local FrostThings = require(script.Parent.FrostThings)
local RedCraft = require(script.Parent.RedCraft)

local GLINT = Color3.fromRGB(150, 232, 255)

-- Front is -Z. The mouth is 50 wide and 56 high.
return function(folder: Folder, base: CFrame, _dice: Kit.Dice)
	local function solid(x: number, y: number, z: number, size: Vector3, tilt: number?)
		FrostThings.Solid(folder, base * CFrame.new(x, y, z) * CFrame.Angles(0, 0, tilt or 0), size)
	end

	FrostThings.Put(folder, "Yawn", base, 1, { Shadow = true, Name = "Face" })
	-- The cold light at the end of the throat hangs on a part of its own, since the face's middle lies in the stone
	local throat =
		Kit.Box(folder, base * CFrame.new(0, 34, 18), Vector3.one, GLINT, { Name = "Light", Transparency = 1 })
	RedCraft.Light(throat, GLINT, 60, 2.4)

	Kit.Disc(folder, base * CFrame.new(0, -2.6, 0), 57, 3, GLINT, { Name = "Solid", Transparency = 1, Collide = true })
	-- Cheeks, the back of the throat, the top of the head, the tongue
	for _, side in { -1, 1 } do
		solid(side * 35, 26, 8, Vector3.new(19, 64, 52), side * 0.05)
		solid(side * 41, 18, 14, Vector3.new(14, 46, 42), side * 0.12)
	end
	solid(0, 27, 32, Vector3.new(66, 62, 10))
	solid(0, 72, 8, Vector3.new(84, 26, 50))
	FrostThings.Solid(folder, base * CFrame.new(0, 0.4, 6) * CFrame.Angles(0.05, 0, 0), Vector3.new(34, 3, 44))
end
