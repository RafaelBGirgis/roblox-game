--!strict
-- The trees of Elderwood, 90 to 240 studs tall, and what grows between their roots.
local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)

local rgb = Color3.fromRGB

local ElderTrees = {}

local COLORS = {
	Bark = { rgb(112, 80, 62), rgb(126, 92, 70), rgb(98, 76, 68), rgb(140, 100, 72) },
	Leaves = { rgb(70, 140, 78), rgb(92, 160, 74), rgb(54, 124, 88), rgb(116, 172, 72) },
	Spire = { rgb(48, 112, 86), rgb(62, 126, 80) },
	Elder = { rgb(255, 158, 74), rgb(250, 128, 82), rgb(255, 188, 92), rgb(240, 110, 92) },
	Moss = rgb(124, 172, 76),
	Fern = { rgb(96, 170, 82), rgb(122, 188, 84), rgb(70, 146, 92) },
	Stone = { rgb(138, 140, 134), rgb(120, 126, 126) },
	Cream = rgb(250, 238, 214),
	Caps = { rgb(226, 88, 72), rgb(232, 154, 78), rgb(176, 112, 84), rgb(244, 214, 150) },
	Glow = rgb(255, 214, 128),
}
ElderTrees.Colors = COLORS

local BARK: Kit.Props = { Name = "Trunk", Material = Enum.Material.Wood, Collide = true, Shadow = true }
local TWIG: Kit.Props = { Name = "Branch", Material = Enum.Material.Wood, Shadow = true }
local LEAF: Kit.Props = { Name = "Leaves", Material = Enum.Material.LeafyGrass, Shadow = true }
local FUZZ: Kit.Props = { Material = Enum.Material.Grass }
local FROND: Kit.Props = { Name = "Fern", Material = Enum.Material.Grass, Shape = Enum.PartType.Wedge }

-- A round beam from one point to another.
function ElderTrees.Limb(parent: Instance, from: Vector3, to: Vector3, radius: number, color: Color3, props: Kit.Props?)
	local up = if math.abs((to - from).Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local part = Kit.Box(
		parent,
		CFrame.lookAt((from + to) / 2, to, up) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new((to - from).Magnitude + radius * 0.6, radius * 2, radius * 2),
		color,
		props
	)
	part.Shape = Enum.PartType.Cylinder
end
local limb = ElderTrees.Limb

local function around(angle: number, out: number, y: number): Vector3
	return Vector3.new(math.cos(angle) * out, y, math.sin(angle) * out)
end

-- Where a root goes into the ground, `out` studs from the foot.
local function rootEnd(foot: Vector3, angle: number, out: number, deep: number): Vector3
	local at = foot + around(angle, out, 0)
	return Field.At(at.X, at.Z) - Vector3.new(0, deep, 0)
end

-- A trunk with roots; returns where it ends and how thick it is there.
local function trunk(
	parent: Instance,
	foot: Vector3,
	height: number,
	thick: number,
	roots: number,
	dice: Kit.Dice
): (Vector3, Color3)
	local color = dice.Pick(COLORS.Bark)
	local bend = foot + around(dice.Range(0, 7), height * 0.03, height * 0.46)
	limb(parent, foot - Vector3.new(0, 6, 0), bend, thick, color, BARK)
	local top = bend + around(dice.Range(0, 7), height * 0.05, height * 0.38)
	limb(parent, bend - Vector3.new(0, 2, 0), top, thick * 0.74, color, TWIG)
	local turn = dice.Range(0, 7)
	for index = 1, roots do
		local angle = turn + index * math.pi * 2 / roots + dice.Range(-0.3, 0.3)
		local out = thick * dice.Range(2.3, 3.1)
		limb(
			parent,
			foot + around(angle, thick * 0.5, thick * dice.Range(1.5, 2.3)),
			rootEnd(foot, angle, out, thick * 0.3),
			thick * dice.Range(0.34, 0.48),
			color,
			TWIG
		)
	end
	return top, color
end

-- Broad pads of leaves, one above the other, with sky between them. 13 parts.
function ElderTrees.Layered(parent: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local top, color = trunk(parent, foot, height, height * dice.Range(0.064, 0.078), 3, dice)
	local leaf = dice.Pick(COLORS.Leaves)
	local turn = dice.Range(0, 7)
	local axis = Vector3.new(foot.X * 0.4 + top.X * 0.6, foot.Y, foot.Z * 0.4 + top.Z * 0.6)
	for index = 1, 4 do
		local angle = turn + index * 2.2
		local y = height * (0.52 + index * 0.085)
		local out = height * (0.2 - index * 0.022)
		local at = axis + around(angle, out, y)
		if index == 1 then
			limb(parent, axis + around(angle, 0, y - height * 0.1), at, height * 0.018, color, TWIG)
		end
		Kit.Disc(
			parent,
			CFrame.new(at) * CFrame.Angles(math.sin(angle) * 0.1, 0, -math.cos(angle) * 0.1),
			height * dice.Range(0.17, 0.215) * (1.1 - index * 0.05),
			height * 0.055,
			Kit.Shade(leaf, index * 0.05 - 0.14),
			LEAF
		)
	end
	Kit.Disc(parent, CFrame.new(top + Vector3.new(0, 0, 0)), height * 0.2, height * 0.06, Kit.Shade(leaf, 0.08), LEAF)
	Kit.Disc(
		parent,
		CFrame.new(top + around(turn, height * 0.03, height * 0.055)),
		height * 0.135,
		height * 0.06,
		Kit.Shade(leaf, 0.17),
		LEAF
	)
end

-- A cloud of leaves on two arms. 12 parts.
function ElderTrees.Round(parent: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local top, color = trunk(parent, foot, height, height * dice.Range(0.066, 0.084), 4, dice)
	local leaf = dice.Pick(COLORS.Leaves)
	local turn = dice.Range(0, 7)
	Kit.Ball(parent, top + Vector3.new(0, height * 0.02, 0), height * 0.165, Kit.Shade(leaf, 0.12), LEAF)
	for index = 1, 4 do
		local angle = turn + index * math.pi / 2 + dice.Range(-0.3, 0.3)
		local radius = height * dice.Range(0.105, 0.155)
		local at = foot + around(angle, height * dice.Range(0.17, 0.23), height * (0.62 + (index % 2) * 0.11))
		Kit.Ball(parent, at, radius, Kit.Shade(leaf, (index % 2) * 0.12 - 0.1), LEAF)
		if index % 2 == 0 then
			limb(parent, foot + Vector3.new(0, height * 0.42, 0), at, height * 0.022, color, TWIG)
		end
	end
end

-- Straight as a mast, with skirts of needles. 10 parts.
function ElderTrees.Spire(parent: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local thick = height * dice.Range(0.055, 0.066)
	local color = dice.Pick(COLORS.Bark)
	local lean = around(dice.Range(0, 7), height * 0.03, height * 0.93)
	limb(parent, foot - Vector3.new(0, 6, 0), foot + lean * 0.5, thick, color, BARK)
	limb(parent, foot + lean * 0.48, foot + lean, thick * 0.55, color, TWIG)
	local turn = dice.Range(0, 7)
	for index = 1, 2 do
		local angle = turn + index * 2.9
		limb(
			parent,
			foot + around(angle, thick * 0.5, thick * 2),
			rootEnd(foot, angle, thick * 2.6, 2),
			thick * 0.4,
			color,
			TWIG
		)
	end
	local leaf = dice.Pick(COLORS.Spire)
	for index = 0, 5 do
		local share = 0.44 + index * 0.105
		Kit.Disc(
			parent,
			CFrame.new(foot + lean * share) * CFrame.Angles(dice.Range(-0.09, 0.09), 0, dice.Range(-0.09, 0.09)),
			height * (0.17 - index * 0.026),
			height * (0.06 - index * 0.003),
			Kit.Shade(leaf, index * 0.05 - 0.08),
			LEAF
		)
	end
end

-- Half grown: still taller than most golems. 4 parts.
function ElderTrees.Young(parent: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local leaf = Kit.Shade(dice.Pick(COLORS.Leaves), 0.08)
	local top = foot + around(dice.Range(0, 7), height * 0.08, height * 0.7)
	limb(parent, foot - Vector3.new(0, 2, 0), top, height * 0.035, dice.Pick(COLORS.Bark), TWIG)
	Kit.Ball(parent, top + Vector3.new(0, height * 0.1, 0), height * 0.2, leaf, LEAF)
	local side = around(dice.Range(0, 7), height * 0.15, -height * 0.12)
	Kit.Ball(parent, top + side, height * 0.14, Kit.Shade(leaf, -0.1), LEAF)
	Kit.Ball(parent, top - side * Vector3.new(1, 0.2, 1), height * 0.12, Kit.Shade(leaf, 0.08), LEAF)
end

-- The Elder. About 240 studs, and roots that small golems walk under. At most 60 parts: every player always has it.
function ElderTrees.Elder(model: Instance, foot: Vector3, dice: Kit.Dice)
	local bark = rgb(150, 112, 92)
	local function point(angle: number, out: number, y: number): Vector3
		return foot + around(angle, out, y)
	end
	limb(model, point(0, 0, -14), point(0.4, 3, 70), 19, bark, BARK)
	limb(model, point(0.4, 3, 66), point(2.4, 6, 132), 15, bark, BARK)
	limb(model, point(2.4, 6, 128), point(4, 4, 196), 9.5, bark, TWIG)
	-- Root arches: each leaves the trunk high up and comes down far out, so that small golems walk under them
	for index = 1, 6 do
		local angle = index * math.pi / 3 + dice.Range(-0.16, 0.16)
		local high = dice.Range(46, 56)
		limb(model, point(angle, 10, high + 12), point(angle - 0.05, 40, high), 7, bark, BARK)
		limb(model, point(angle - 0.05, 39, high + 1), point(angle + 0.04, 62, high - 17), 6.2, bark, BARK)
		limb(model, point(angle + 0.04, 61, high - 15), rootEnd(foot, angle + 0.12, 78, 8), 5.4, bark, BARK)
	end
	-- Arms, each with its own piece of the crown
	for index = 1, 7 do
		local angle = index * math.pi * 2 / 7
		local y = 122 + (index % 3) * 21
		local out = 62 - (index % 3) * 9
		local at = point(angle, out, y + 26)
		limb(model, point(angle, 6, y - 12), at, 5, bark, TWIG)
		local radius = dice.Range(27, 33)
		local color = COLORS.Elder[index % 4 + 1]
		local tilt = CFrame.Angles(math.sin(angle) * 0.12, 0, -math.cos(angle) * 0.12)
		Kit.Disc(model, CFrame.new(at) * tilt, radius, 10, Kit.Shade(color, -0.08), LEAF)
		Kit.Disc(model, CFrame.new(at) * tilt * CFrame.new(0, 9, 0), radius * 0.72, 9, Kit.Shade(color, 0.06), LEAF)
	end
	for index = 1, 4 do
		local angle = index * math.pi / 2 + 0.5
		Kit.Ball(model, point(angle, 27, 186 + index * 3), 24, COLORS.Elder[index], LEAF)
	end
	Kit.Ball(model, point(0, 0, 212), 28, Kit.Shade(COLORS.Elder[3], 0.1), LEAF)
	-- Shelf mushrooms up the trunk like a stair for tiny people, and the warm hollow where they keep their lamp oil
	for index = 1, 3 do
		Kit.Disc(
			model,
			CFrame.new(point(3.6 + index * 0.42, 19.5, 60 + index * 13)),
			11 - index,
			2.6,
			Kit.Shade(COLORS.Cream, -index * 0.04),
			{ Name = "Shelf" }
		)
	end
	Kit.Ball(model, point(1.5, 15.5, 84), 9, rgb(84, 56, 48), { Name = "Hollow" })
	Kit.Ball(model, point(1.5, 18.5, 83), 5, COLORS.Glow, { Name = "Lantern", Material = Enum.Material.Neon })
	for index = 1, 2 do
		local at = point(index * 2.4, 48, 118 + index * 6)
		Kit.Beam(model, at + Vector3.new(0, 26, 0), at, 0.6, bark)
		Kit.Ball(model, at, 3, COLORS.Glow, { Name = "Lantern", Material = Enum.Material.Neon })
	end
end

function ElderTrees.Fern(parent: Instance, at: Vector3, height: number, dice: Kit.Dice)
	local turn = dice.Range(0, 7)
	local color = dice.Pick(COLORS.Fern)
	for index = 1, 3 do
		Kit.Box(
			parent,
			CFrame.new(at - Vector3.new(0, 0.5, 0))
				* CFrame.Angles(0, turn + index * 2.1 + dice.Range(-0.3, 0.3), 0)
				* CFrame.Angles(-dice.Range(0.6, 1), 0, 0)
				* CFrame.new(0, height / 2, 0)
				* CFrame.Angles(0, math.pi / 2, 0),
			Vector3.new(0.6, height, height * 0.5),
			Kit.Shade(color, index * 0.04 - 0.1),
			FROND
		)
	end
end

-- Cap and stem; from 9 studs up it has a lighter crown as well.
function ElderTrees.Mushroom(parent: Instance, at: Vector3, height: number, pick: number, dice: Kit.Dice)
	local cap = COLORS.Caps[pick % #COLORS.Caps + 1]
	local tilt = CFrame.new(at) * CFrame.Angles(dice.Range(-0.14, 0.14), 0, dice.Range(-0.14, 0.14))
	Kit.Disc(parent, tilt * CFrame.new(0, -0.5, 0), height * 0.13, height * 0.75, COLORS.Cream)
	local wide = height * dice.Range(0.36, 0.5)
	Kit.Disc(parent, tilt * CFrame.new(0, height * 0.66, 0), wide, height * 0.17, cap)
	if height > 6 then
		Kit.Disc(parent, tilt * CFrame.new(0, height * 0.82, 0), wide * 0.66, height * 0.15, Kit.Shade(cap, 0.12))
	end
end

-- Too big for most golems to step over, so it counts as solid.
function ElderTrees.Boulder(parent: Instance, at: Vector3, size: number, dice: Kit.Dice)
	local frame = CFrame.new(at) * CFrame.Angles(dice.Range(-0.3, 0.3), dice.Range(0, 6), dice.Range(-0.3, 0.3))
	Kit.Box(
		parent,
		frame * CFrame.new(0, size * 0.2, 0),
		Vector3.new(size * 1.3, size, size),
		dice.Pick(COLORS.Stone),
		{
			Material = Enum.Material.Slate,
			Collide = size > 8,
			Shadow = true,
		}
	)
	Kit.Box(
		parent,
		frame * CFrame.new(size * 0.05, size * 0.7, 0),
		Vector3.new(size * 1.15, size * 0.2, size * 0.9),
		COLORS.Moss,
		FUZZ
	)
end

-- A trunk that fell long ago. Golems can walk along it.
function ElderTrees.Fallen(parent: Instance, from: Vector3, to: Vector3, radius: number, dice: Kit.Dice)
	local color = COLORS.Bark[2]
	local lift = Vector3.new(0, radius * 0.62, 0)
	limb(parent, from + lift, to + lift * 0.8, radius, color, BARK)
	local way = (to - from).Unit
	-- The wood at both ends is lighter
	limb(parent, from + lift - way * radius * 0.4, from + lift + way, radius * 0.86, rgb(222, 180, 128), TWIG)
	local side = Vector3.new(-way.Z, 0, way.X)
	for index, share in { 0.3, 0.62, 0.8 } do
		local sign = if index % 2 == 0 then 1 else -1
		local root = from:Lerp(to, share) + lift
		if index == 1 then
			limb(parent, root, root + (side * sign + Vector3.new(0, 0.9, 0)) * radius * 2, radius * 0.24, color, TWIG)
		end
		if index == 2 then
			continue
		end
		Kit.Box(
			parent,
			CFrame.lookAt(from:Lerp(to, share - 0.12) + lift, to + lift)
				* CFrame.new(sign * radius * 0.35, radius * 0.88, 0),
			Vector3.new(radius * 0.9, radius * 0.24, radius * dice.Range(1.6, 2.8)),
			COLORS.Moss,
			FUZZ
		)
	end
end

return table.freeze(ElderTrees)
