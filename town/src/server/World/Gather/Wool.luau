--!strict
-- Where wool can be picked up by hand (WorldConfig.GatherRadius): the fold of the Windy Downs, a ring of dry stone wall
-- with sheep in it and the sacks of this year's wool at its gate.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local DownsThings = require(World.Places.DownsThings)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)

local PIECES, OPEN = 20, 3 -- of the ring; so many are left out for the gate
local RADIUS = 38

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	-- The gate looks south, to the road
	local line: { { number } } = {}
	for index = 0, PIECES - OPEN do
		local angle = math.pi / 2 + (index + OPEN / 2) / PIECES * math.pi * 2
		table.insert(line, { at.X + math.cos(angle) * RADIUS, at.Z + math.sin(angle) * RADIUS })
	end
	DownsThings.Wall(folder, line)
	DownsThings.Flock(folder, at.X + 4, at.Z - 8, 9, dice)
	for index, spot in { { -15, 27, 0.72 }, { -20, 23, 0.62 }, { -13, 21, 0.56 } } do
		local foot = at + Vector3.new(spot[1], 0, spot[2])
		Models.Place(
			folder,
			DownsThings.Set,
			"WoolSack",
			CFrame.new(foot) * CFrame.Angles(0, index * 2, 0),
			spot[3],
			{ Shadow = true }
		)
	end
	DownsThings.Stand(folder, "Shepherd", at.X + 14, at.Z + 24, 0.3)
	DownsThings.Stand(folder, "Weaver", at.X - 9, at.Z + 26, 1.4)
	DownsThings.Stand(folder, "SheepDog", at.X + 9, at.Z + 27, 0.2)
end
