--!strict
-- Small scenes of the Coral Shallows: the tiny fleet that ran onto the reef, the rod an old giant left standing,
-- tide pools, and the round corals of the gardens.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local ShallowsReef = require(World.Places.ShallowsReef)
local rgb = Color3.fromRGB

local SET = "WorldShallows"
local TIMBER = { rgb(255, 255, 255), rgb(255, 232, 214), rgb(236, 244, 255) }
local GARDEN = {
	rgb(255, 122, 138),
	rgb(255, 164, 84),
	rgb(255, 214, 96),
	rgb(246, 124, 206),
	rgb(182, 138, 250),
	rgb(84, 220, 210),
}
local HEADS = { "CoralDome", "CoralPipes", "CoralAntler" }
local PEBBLE = rgb(255, 238, 214)
local POOL = rgb(92, 206, 220)

local ShallowsWreck = {}

-- One of the tiny people's ships, `long` from stem to stern, lying on its keel at `frame` (looks along -Z)
function ShallowsWreck.Ship(parent: Instance, frame: CFrame, long: number, dice: Kit.Dice)
	Models.Place(parent, SET, "Ship", frame, long / 24, { Tint = dice.Pick(TIMBER), Shadow = true })
end

-- A long rod on two forked sticks, its line still out, and the bucket beside it. A giant's, so golem-sized.
function ShallowsWreck.GiantRod(parent: Instance, foot: Vector3, out: Vector3, float: Vector3, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "GiantRod")
	local side = out:Cross(Vector3.yAxis).Unit
	Models.Place(folder, SET, "Rod", CFrame.lookAt(foot, foot + out), 1, { Shadow = true })
	local tip = foot + out * 46 + Vector3.new(0, 44, 0)
	local cork = float + Vector3.new(0, 5, 0)
	Models.Place(folder, SET, "Rope", CFrame.lookAt(tip, cork), Vector3.new(0.7, 5, (cork - tip).Magnitude / 10))
	Models.Place(
		folder,
		SET,
		"Float",
		CFrame.new(float) * CFrame.Angles(0.14, 0, 0.1),
		4,
		{ Tint = rgb(255, 110, 96), Shadow = true }
	)
	-- The bucket, with what was caught last
	local pail = foot - out * 4 + side * 17
	pail = Field.At(pail.X, pail.Z)
	Models.Place(folder, SET, "Pail", CFrame.new(pail) * CFrame.Angles(0, dice.Range(0, 3), 0), 1, { Shadow = true })
	Models.Place(
		folder,
		"WorldMarks",
		"Fish",
		CFrame.new(pail + Vector3.new(1, 10, -0.6)) * CFrame.Angles(-1.25, 0, 0.2),
		1.7,
		{ Tint = rgb(255, 208, 150), Shadow = true }
	)
	local stones = Field.At(pail.X + side.X * 10, pail.Z + side.Z * 10)
	Models.Place(folder, "WorldNature", "Pebbles", CFrame.new(stones), 1.8, { Tint = PEBBLE })
end

-- Water the tide left in a hollow, with stones around it
function ShallowsWreck.TidePool(parent: Instance, frame: CFrame, radius: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "TidePool")
	Kit.Disc(folder, frame * CFrame.new(0, -0.25, 0), radius, 0.5, POOL, { Material = Enum.Material.Glass })
	local turn = dice.Range(0, 6)
	for index = 1, 5 do
		local angle = turn + index * 1.26 + dice.Range(-0.2, 0.2)
		Models.Place(
			folder,
			"WorldNature",
			"Rock",
			frame
				* CFrame.new(math.cos(angle) * radius, -0.3, math.sin(angle) * radius)
				* CFrame.Angles(0, index * 2, 0),
			radius * dice.Range(0.2, 0.32),
			{ Tint = PEBBLE, Shadow = true }
		)
	end
	if dice.Range(0, 1) < 0.6 then
		ShallowsReef.Starfish(folder, frame * CFrame.new(radius * 0.3, 0.25, radius * -0.2), radius * 0.3, dice)
	else
		local at = frame * CFrame.new(radius * 0.8, 0, radius * 0.5)
		ShallowsReef.Coral(folder, at.Position, radius * 0.7, math.floor(turn), dice)
	end
end

-- Corals that show their heads above the water like stepping stones. 3 models.
function ShallowsWreck.Garden(parent: Instance, foot: Vector3, surface: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "Garden")
	local turn = dice.Range(0, 6)
	local first = math.floor(dice.Range(1, 6))
	for index = 0, 2 do
		local wide = if index == 0 then dice.Range(1.2, 1.5) else dice.Range(0.9, 1.2)
		local out = if index == 0 then 0 else dice.Range(10, 13)
		local angle = turn + index * 2.4
		local at = Field.At(foot.X + math.cos(angle) * out, foot.Z + math.sin(angle) * out)
		local color = GARDEN[(first + index * 2) % #GARDEN + 1]
		ShallowsReef.Reaching(folder, HEADS[index + 1], at, surface, dice.Range(2, 5), wide, angle, color)
	end
end

return table.freeze(ShallowsWreck)
