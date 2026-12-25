--!strict
-- Trees for giants: a grown one reaches a hip at most. Only the elder of a grove is taller.
-- They are the models of art/world/nature.py (set WorldNature), turned and scaled to the height asked for.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Models = require(ReplicatedStorage.Shared.Models)

local Trees = {}

local SET = "WorldNature"
local ROUND = { "Oak", "Oak2", "Apple", "Oak", "Birch", "Oak2", "Maple" }
local PINES = { 1, 0.94 } -- how dark the needles are
local BUSHES = { 1, 0.93, 0.97, 0.9 }
local SHADOW_FROM = 20 -- studs: smaller trees throw no shadow
local WHITE = Color3.new(1, 1, 1)

local function place(
	parent: Instance,
	name: string,
	foot: Vector3,
	turn: number,
	height: number,
	tint: Color3?
): BasePart
	local scale = height / Models.Data(SET, name).Size.Y
	return Models.Place(parent, SET, name, CFrame.new(foot) * CFrame.Angles(0, turn, 0), scale, {
		Shadow = height >= SHADOW_FROM,
		Tint = tint,
	})
end

function Trees.Round(parent: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local name = dice.Pick(ROUND)
	place(parent, name, foot, dice.Range(0, math.pi * 2), height)
end

-- `snowy` is kept for callers; the set has no snowy pine yet.
function Trees.Pine(parent: Instance, foot: Vector3, height: number, dice: Kit.Dice, _snowy: boolean?)
	local dark = dice.Pick(PINES)
	place(parent, "Pine", foot, dice.Range(0, math.pi), height, Color3.new(dark, dark, dark))
end

-- The old tree in the middle of a grove, taller than a giant. Its trunk is solid.
function Trees.Elder(parent: Instance, foot: Vector3, color: Color3, dice: Kit.Dice)
	Kit.Drum(parent, foot, 2.1, 17, color, { Name = "Trunk", Transparency = 1, Collide = true })
	local tree = place(parent, "Oak", foot, dice.Range(0, math.pi * 2), 31, color:Lerp(WHITE, 0.6))
	tree.Name = "Elder"
end

function Trees.Bush(parent: Instance, foot: Vector3, size: number, dice: Kit.Dice)
	local dark = dice.Pick(BUSHES)
	local scale = size * 2 / Models.Data(SET, "Bush").Size.X
	Models.Place(
		parent,
		SET,
		"Bush",
		CFrame.new(foot) * CFrame.Angles(0, foot.X * 1.7 + foot.Z * 0.9, 0),
		scale,
		{ Tint = Color3.new(dark, dark, dark) }
	)
end

return table.freeze(Trees)
