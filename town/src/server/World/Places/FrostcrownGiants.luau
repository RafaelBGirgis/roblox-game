--!strict
-- Frostcrown: what giants left by the way in. A loaded sledge and a snowman, each with a warm lamp.
local World = script.Parent.Parent
local Field = require(World.Field)
local FrostThings = require(World.Places.FrostThings)

local C = FrostThings.Colors

local Giants = {}

-- A giant's sledge with firewood on it and a lamp at its nose.
function Giants.Sledge(folder: Instance, at: Vector3, angle: number)
	local sledge = FrostThings.Put(folder, "Sledge", Field.Frame(at.X, at.Z, angle) * CFrame.new(0, -0.6, 0))
	FrostThings.Shine(sledge, C.Warm, 50, 2.4)
end

-- A snowman as tall as a golem, with a scarf, a lamp in one hand, and the ladder the tiny people built it with.
function Giants.Snowman(folder: Instance, at: Vector3, angle: number)
	local snowman = FrostThings.Put(folder, "Snowman", CFrame.new(at) * CFrame.Angles(0, angle, 0))
	FrostThings.Shine(snowman, C.Warm, 54, 2.4)
end

return table.freeze(Giants)
