--!strict
-- Trees for giants: a grown one reaches a hip at most. Only the elder of a grove is taller.
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)

local Trees = {}

local LEAF: Kit.Props = { Name = "Leaves", Material = Enum.Material.Grass }
local BARK: Kit.Props = { Name = "Trunk", Material = Enum.Material.Wood }

function Trees.Round(parent: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local color = dice.Pick(Palette.Leaves)
	local crown = height * 0.32
	Kit.Drum(parent, foot, height * 0.055, height * 0.55, Palette.Trunk, BARK)
	Kit.Ball(parent, foot + Vector3.new(0, height - crown, 0), crown, Kit.Shade(color, 0.08), LEAF)
	local angle = dice.Range(0, math.pi * 2)
	local side = Vector3.new(math.cos(angle), 0, math.sin(angle)) * crown * 0.75
	Kit.Ball(parent, foot + side + Vector3.new(0, height * 0.52, 0), crown * 0.72, Kit.Shade(color, -0.08), LEAF)
end

-- Stacked, slightly turned square tiers.
function Trees.Pine(parent: Instance, foot: Vector3, height: number, dice: Kit.Dice, snowy: boolean?)
	local color = dice.Pick(Palette.Pine)
	local turn = dice.Range(0, math.pi)
	Kit.Drum(parent, foot, height * 0.05, height * 0.3, Palette.Trunk, BARK)
	for tier = 0, 2 do
		local width = height * (0.52 - tier * 0.15)
		Kit.Box(
			parent,
			CFrame.new(foot + Vector3.new(0, height * (0.34 + tier * 0.25), 0)) * CFrame.Angles(0, turn + tier * 0.6, 0),
			Vector3.new(width, height * 0.25, width),
			if snowy and tier > 0 then Palette.Snow else Kit.Shade(color, tier * 0.07),
			LEAF
		)
	end
end

-- The old tree in the middle of a grove, taller than a giant.
function Trees.Elder(parent: Instance, foot: Vector3, color: Color3, dice: Kit.Dice)
	Kit.Drum(parent, foot, 2.1, 17, Palette.Trunk, { Material = Enum.Material.Wood, Collide = true, Shadow = true })
	for index = 0, 4 do
		local angle = index * math.pi * 2 / 5 + dice.Range(-0.2, 0.2)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		Kit.Beam(
			parent,
			foot + out * 5 + Vector3.new(0, 0.2, 0),
			foot + out * 1.2 + Vector3.new(0, 4, 0),
			1.3,
			Palette.Trunk,
			BARK
		)
		Kit.Ball(
			parent,
			foot + out * 6.6 + Vector3.new(0, dice.Range(17, 20), 0),
			dice.Range(5, 6.4),
			Kit.Shade(color, dice.Range(-0.12, 0.05)),
			{ Material = Enum.Material.Grass, Shadow = true }
		)
	end
	Kit.Ball(
		parent,
		foot + Vector3.new(0, 24, 0),
		7.4,
		Kit.Shade(color, 0.12),
		{ Material = Enum.Material.Grass, Shadow = true }
	)
end

function Trees.Bush(parent: Instance, foot: Vector3, size: number, dice: Kit.Dice)
	Kit.Ball(parent, foot + Vector3.new(0, size * 0.3, 0), size, dice.Pick(Palette.Leaves), LEAF)
end

return table.freeze(Trees)
