--!strict
-- The great trees of Elderwood (art/world/elderwood.py): one trunk and two crowns with the same foot, at many sizes, and
-- what grows in their shade.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local SET, NATURE = "WorldElderwood", "WorldNature"
local TALL, THICK = 190, 8 -- of the model at size 1: to the top of the trunk, and half through it
local WHITE = Color3.new(1, 1, 1)
local LEAVES = { WHITE, Color3.fromRGB(236, 246, 226), Color3.fromRGB(255, 246, 220), Color3.fromRGB(224, 240, 224) }
local BROWN = { Color3.fromRGB(214, 160, 104), Color3.fromRGB(190, 134, 88), Color3.fromRGB(228, 190, 132) }
local GAP = 40 -- between two trunks: the widest golem goes through

export type Kind = "Wide" | "Tall"

local ElderTrees = {}

-- What a trunk stands on is at `foot`, in studs. `tall` is its height. `solid`: golems bump into it. `shadow`: it casts one
function ElderTrees.Great(
	parent: Instance,
	foot: CFrame,
	tall: number,
	kind: Kind,
	stout: number?,
	solid: boolean?,
	shadow: boolean?
)
	local size = tall / TALL
	local thick = size * (stout or 1)
	local scale = Vector3.new(thick, size, thick)
	Models.Place(parent, SET, "Trunk", foot, scale, { Shadow = shadow ~= false })
	local tint = LEAVES[1 + math.floor(math.abs(foot.X) * 0.7 + math.abs(foot.Z) * 0.3) % #LEAVES]
	local wide = Vector3.new(size, size, size)
	Models.Place(parent, SET, `Crown{kind}`, foot, wide, { Shadow = shadow ~= false, Tint = tint })
	if solid ~= false then
		Kit.Drum(
			parent,
			foot.Position - Vector3.new(0, 4, 0),
			THICK * thick,
			60,
			WHITE,
			{ Name = "Solid", Collide = true, Transparency = 1 }
		)
	end
end

-- Brown forest mushrooms, `size` times 3 studs high
function ElderTrees.Caps(parent: Instance, at: Vector3, size: number, dice: Kit.Dice, tint: Color3?): BasePart
	return Models.Place(
		parent,
		SET,
		"Caps",
		CFrame.new(at) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0),
		size,
		{ Tint = tint or dice.Pick(BROWN) }
	)
end

-- Shelf mushrooms up the side of a trunk that looks along `way`. `foot` and `tall` are the tree's
function ElderTrees.Shelves(parent: Instance, foot: Vector3, tall: number, way: Vector3, high: number, size: number)
	local at = foot + way.Unit * (THICK * tall / TALL * 0.98) + Vector3.new(0, high, 0)
	Models.Place(parent, SET, "Shelves", CFrame.lookAt(at, at + way), size)
end

function ElderTrees.IsOpen(x: number, z: number, radius: number): boolean
	return Field.IsFree(x, z, radius) and Land.HeightAt(x, z) > WorldConfig.WaterLevel + 4.5
end

-- Ferns, bushes, a mossy boulder, mushrooms or a root, `out` studs from a trunk
function ElderTrees.Shade(parent: Instance, x: number, z: number, index: number, dice: Kit.Dice)
	local foot = CFrame.new(Field.At(x, z) - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, dice.Range(0, 6.28), 0)
	local kind = index % 8
	if kind == 3 then
		ElderTrees.Caps(parent, foot.Position, dice.Range(1, 1.7), dice)
	elseif kind == 5 then
		Models.Place(parent, NATURE, "Boulder", foot, dice.Range(0.35, 0.65))
	elseif kind == 6 then
		Models.Place(parent, SET, "Root", foot, dice.Range(0.5, 0.8))
	elseif kind == 1 then
		Models.Place(parent, NATURE, "Bush", foot, dice.Range(1.2, 1.8), { Tint = LEAVES[4] })
	else
		Models.Place(parent, NATURE, "Fern", foot, dice.Range(1.6, 2.6), { Tint = LEAVES[2] })
	end
end

-- One stand of trees: the oldest in the middle, lower ones that keep their boughs at its edge, and ferns at their feet.
-- `clear` says where a trunk may stand. One tree in three casts a shadow (tests/detail_run).
function ElderTrees.Stand(
	parent: Instance,
	x: number,
	z: number,
	trees: number,
	tall: number,
	clear: (x: number, z: number, radius: number) -> boolean,
	dice: Kit.Dice
)
	local turn = dice.Range(0, math.pi * 2)
	for tree = 1, trees do
		local out = GAP * 0.62 * math.sqrt(tree - 1)
		local angle = turn + tree * 2.39996
		local px, pz = x + math.cos(angle) * out, z + math.sin(angle) * out
		if not clear(px, pz, 13) then
			continue
		end
		local high = tall * (1 - 0.1 * math.sqrt((tree - 1) / trees) * 2) * dice.Range(0.92, 1.08)
		local frame = CFrame.new(Field.At(px, pz) - Vector3.new(0, 1, 0)) * CFrame.Angles(0, dice.Range(0, 6.28), 0)
		local kind: Kind = if tree % 3 == 0 then "Tall" else "Wide"
		ElderTrees.Great(parent, frame, high, kind, dice.Range(0.95, 1.2), nil, tree % 3 == 1)
		for low = 1, 2 do
			local side = angle + low * 2.3 + dice.Range(-0.4, 0.4)
			local far = dice.Range(15, 21)
			local lx, lz = px + math.cos(side) * far, pz + math.sin(side) * far
			if ElderTrees.IsOpen(lx, lz, 3) then
				ElderTrees.Shade(parent, lx, lz, tree * 3 + low + math.floor(math.abs(x)), dice)
			end
		end
	end
end

return table.freeze(ElderTrees)
