--!strict
-- The waking ring, where every golem gets up: the oldest place in the meadow.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Models = require(ReplicatedStorage.Shared.Models)

local SET = "WorldMarks"
local SHADOW: Models.Options = { Shadow = true, Name = "Ruin" }

local Ruins = {}

-- Where giants wake up: a low worn circle of paving stones, and round it old standing stones with signs of the giants on
-- them. Some have fallen, one is broken; there are none in the way of the roads.
-- { model, degrees round the ring (0 is east, 90 south), how high, fallen }
local RING: { { any } } = {
	{ "Menhir", 20, 6.4 },
	{ "Menhir2", 47, 5.2 },
	{ "MenhirBroken", 118, 3.4 },
	{ "Menhir", 142, 5.6 },
	{ "Menhir2", 196, 6.6 },
	{ "Menhir", 222, 5.4, true },
	{ "Menhir2", 246, 7 },
	{ "Menhir", 294, 7 },
	{ "MenhirBroken", 318, 3 },
	{ "Menhir2", 342, 5.4, true },
}

function Ruins.WakingRing(folder: Instance, dice: Kit.Dice)
	Models.Place(folder, SET, "WakingRing", CFrame.identity, 1, { Name = "Paving" })
	for _, stone in RING do
		local angle = math.rad(stone[2])
		local at = Vector3.new(math.cos(angle), 0, math.sin(angle)) * 28.5
		local size = stone[3] / (if stone[1] == "MenhirBroken" then 3.4 else 5)
		-- Every stone looks at the middle; a fallen one lies on its back, away from it
		local frame = CFrame.new(at) * CFrame.Angles(0, math.pi / 2 - angle, dice.Range(-0.07, 0.07))
		if stone[4] then
			frame = frame * CFrame.new(0, 0.9 * size, 0) * CFrame.Angles(1.42, 0, 0.2)
		else
			frame *= CFrame.new(0, -0.25, 0) * CFrame.Angles(dice.Range(-0.05, 0.09), 0, 0)
		end
		Models.Place(folder, SET, stone[1], frame, size, SHADOW)
	end
end

return table.freeze(Ruins)
