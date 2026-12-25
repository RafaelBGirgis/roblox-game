--!strict
-- What grows and lies about in the Coral Shallows: corals, sea-grass, shells, starfish, palms, arches of stone and of coral.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local rgb = Color3.fromRGB

local CORAL = {
	rgb(255, 112, 122),
	rgb(255, 158, 84),
	rgb(255, 208, 92),
	rgb(236, 112, 196),
	rgb(168, 122, 236),
	rgb(82, 204, 196),
	rgb(255, 146, 178),
}
local SHELL = { rgb(255, 214, 200), rgb(255, 178, 170), rgb(250, 232, 206), rgb(214, 188, 236) }
local TRUNK, TRUNK_DARK = rgb(188, 146, 98), rgb(164, 122, 82)
local FROND, NUT = { rgb(94, 180, 82), rgb(126, 200, 86), rgb(74, 160, 92) }, rgb(120, 78, 50)
local GRASS = { rgb(74, 168, 116), rgb(112, 194, 108), rgb(52, 146, 122) }
local STONE, STONE_LIGHT, MOSS = rgb(206, 186, 156), rgb(228, 210, 178), rgb(140, 192, 98)

local LEAF: Kit.Props = { Name = "Leaves", Material = Enum.Material.Grass, Shadow = true }
local WOOD: Kit.Props = { Name = "Trunk", Material = Enum.Material.Wood, Shadow = true }
local ROCK: Kit.Props = { Material = Enum.Material.Sandstone, Shadow = true, Collide = true }
local SHADE: Kit.Props = { Shadow = true }

local ShallowsReef = {}

local function around(angle: number, out: number, up: number): Vector3
	return Vector3.new(math.cos(angle) * out, up, math.sin(angle) * out)
end

-- A round beam from one point to another
function ShallowsReef.Limb(
	parent: Instance,
	from: Vector3,
	to: Vector3,
	radius: number,
	color: Color3,
	props: Kit.Props?
): Part
	local part = Kit.Box(
		parent,
		CFrame.lookAt((from + to) / 2, to, if math.abs((to - from).Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis)
			* CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new((to - from).Magnitude, radius * 2, radius * 2),
		color,
		props
	)
	part.Shape = Enum.PartType.Cylinder
	return part
end
local limb = ShallowsReef.Limb

-- A coral of one of six shapes, `size` high. 3 to 7 parts.
function ShallowsReef.Coral(parent: Instance, foot: Vector3, size: number, kind: number, dice: Kit.Dice)
	local color = dice.Pick(CORAL)
	local pale = Kit.Shade(color, 0.3)
	local turn = dice.Range(0, math.pi * 2)
	if kind == 1 then -- antlers
		local fork = foot + around(turn, size * 0.08, size * 0.4)
		limb(parent, foot - Vector3.yAxis, fork, size * 0.09, color)
		for index = 1, 3 do
			local angle = turn + index * 2.1
			local tip = fork + around(angle, size * dice.Range(0.25, 0.4), size * dice.Range(0.35, 0.6))
			limb(parent, fork, tip, size * 0.065, color)
			Kit.Ball(parent, tip, size * 0.09, pale)
		end
	elseif kind == 2 then -- a brain
		local wide = size * 0.6
		Kit.Ball(parent, foot + Vector3.new(0, wide * 0.3, 0), wide, color, { Material = Enum.Material.Pebble })
		Kit.Ball(
			parent,
			foot + around(turn, wide * 1.05, wide * 0.1),
			wide * 0.55,
			pale,
			{ Material = Enum.Material.Pebble }
		)
	elseif kind == 3 then -- organ pipes
		for index = 1, 5 do
			local spot = foot + around(turn + index * 1.26, size * 0.17, -1)
			local tall = size * dice.Range(0.5, 1) + 1
			limb(
				parent,
				spot,
				spot + around(turn + index * 1.26, tall * 0.14, tall),
				size * 0.11,
				if index % 2 == 0 then color else pale
			)
		end
	elseif kind == 4 then -- a fan
		local frame = CFrame.new(foot) * CFrame.Angles(0, turn, 0)
		Kit.Box(parent, frame * CFrame.new(0, size * 0.1, 0), Vector3.new(size * 0.14, size * 0.4, size * 0.12), color)
		for index = -1, 1 do
			Kit.Disc(
				parent,
				frame
					* CFrame.Angles(0, 0, index * 0.62)
					* CFrame.new(0, size * (0.66 - math.abs(index) * 0.08), index * size * 0.03)
					* CFrame.Angles(math.pi / 2, 0, 0),
				size * (0.32 - math.abs(index) * 0.05),
				size * 0.06,
				if index == 0 then color else pale
			)
		end
	elseif kind == 5 then -- tables, one above the other
		for index = 1, 2 do
			local top = foot + around(turn + index * 2.8, size * 0.22, size * (0.25 + index * 0.3))
			limb(parent, foot - Vector3.yAxis, top, size * 0.08, pale)
			Kit.Disc(
				parent,
				CFrame.new(top) * CFrame.Angles(dice.Range(-0.12, 0.12), 0, dice.Range(-0.12, 0.12)),
				size * dice.Range(0.36, 0.52),
				size * 0.09,
				color,
				SHADE
			)
		end
	else -- fingers with round tips
		for index = 1, 3 do
			local tip = foot + around(turn + index * 2.1, size * 0.22, size * dice.Range(0.45, 1))
			limb(parent, foot + around(turn + index * 2.1, size * 0.1, -1), tip, size * 0.11, color)
			Kit.Ball(parent, tip, size * 0.15, pale)
		end
	end
end

-- 4 blades that wave
function ShallowsReef.SeaGrass(parent: Instance, foot: Vector3, tall: number, dice: Kit.Dice)
	local color, turn = dice.Pick(GRASS), dice.Range(0, math.pi)
	for index = 1, 4 do
		local root = foot + around(turn + index * 1.7, 1.3, tall * 0.42 - 0.5)
		Kit.Box(
			parent,
			CFrame.new(root) * CFrame.Angles(dice.Range(-0.35, 0.35), index * 1.1, dice.Range(-0.35, 0.35)),
			Vector3.new(tall * 0.13, tall * dice.Range(0.7, 1.05), tall * 0.04),
			color,
			{ Name = "Leaves" }
		)
	end
end

-- A palm whose trunk bends towards `lean`. 15 or 16 parts.
function ShallowsReef.Palm(parent: Instance, foot: Vector3, height: number, lean: Vector3, dice: Kit.Dice)
	local reach = height * dice.Range(0.25, 0.5)
	local points = {
		foot - Vector3.yAxis * 2,
		foot + lean * reach * 0.62 + Vector3.new(0, height * 0.36, 0),
		foot + lean * reach + Vector3.new(0, height * 0.92, 0),
	}
	limb(parent, points[1], points[2] + (points[2] - points[1]).Unit * height * 0.02, height * 0.042, TRUNK_DARK, WOOD)
	limb(parent, points[2], points[3], height * 0.034, TRUNK, WOOD)
	local top, color, turn = points[3], dice.Pick(FROND), dice.Range(0, 1)
	for index = 1, 5 do
		local angle = turn + index * math.pi * 0.4 + dice.Range(-0.2, 0.2)
		local rise = dice.Range(0.02, 0.12)
		local bend = top + around(angle, height * 0.2, height * rise)
		local tip = bend + around(angle, height * 0.17, -height * dice.Range(0.1, 0.2))
		local tint = Kit.Shade(color, dice.Range(-0.12, 0.08))
		for piece, wide in { 0.1, 0.075 } do
			local a, b = if piece == 1 then top else bend, if piece == 1 then bend else tip
			Kit.Box(
				parent,
				CFrame.lookAt((a + b) / 2, b),
				Vector3.new(height * wide, height * 0.022, (b - a).Magnitude * 1.08),
				tint,
				LEAF
			)
		end
	end
	Kit.Ball(parent, top + around(turn + 1, height * 0.045, -height * 0.04), height * 0.042, NUT)
end

-- Ribs like a fan, hinge at the frame, the shell standing up along its Y. 2 parts a rib, and 2.
function ShallowsReef.Scallop(
	parent: Instance,
	hinge: CFrame,
	size: number,
	ribs: number,
	first: Color3,
	second: Color3,
	props: Kit.Props?
)
	local spread = 1.15
	local step = 2 * spread / (ribs - 1)
	for index = 0, ribs - 1 do
		local angle = -spread + index * step
		local long = size * (0.93 - 0.22 * (angle / spread) ^ 2)
		local rib = hinge * CFrame.Angles(0, 0, angle)
		local radius = long * math.tan(step / 2) * 0.98
		local color = if index % 2 == 0 then first else second
		limb(parent, rib.Position, rib * Vector3.new(0, long * 0.62, long * 0.05), radius * 0.72, color, props)
		limb(
			parent,
			rib * Vector3.new(0, long * 0.5, long * 0.03),
			rib * Vector3.new(0, long * 0.93, 0),
			radius,
			color,
			props
		)
		Kit.Ball(parent, rib * Vector3.new(0, long * 0.93, 0), radius, color, props)
	end
	Kit.Box(
		parent,
		hinge * CFrame.new(0, size * 0.03, 0),
		Vector3.new(size * 0.46, size * 0.13, size * 0.12),
		first,
		props
	)
end

-- A cone of whorls, lying or standing along the frame's Y. 6 parts.
function ShallowsReef.Whelk(
	parent: Instance,
	frame: CFrame,
	size: number,
	first: Color3,
	second: Color3,
	props: Kit.Props?
)
	local up, radius = 0, size * 0.34
	for index = 1, 5 do
		local high = size * 0.26 * 0.8 ^ (index - 1)
		Kit.Disc(
			parent,
			frame * CFrame.new(0, up, 0) * CFrame.Angles(0.1, index * 1.2, 0),
			radius,
			high * 1.15,
			if index % 2 == 1 then first else second,
			props
		)
		up += high
		radius *= 0.74
	end
	Kit.Disc(
		parent,
		frame * CFrame.new(size * 0.2, size * 0.02, 0) * CFrame.Angles(0, 0, -1.25),
		size * 0.17,
		size * 0.14,
		rgb(255, 160, 156)
	)
end

-- A shell somewhere on the beach, half in the sand. 4 to 13 parts.
function ShallowsReef.Shell(parent: Instance, frame: CFrame, size: number, dice: Kit.Dice)
	local color = dice.Pick(SHELL)
	if dice.Range(0, 1) < 0.5 then
		ShallowsReef.Whelk(
			parent,
			frame * CFrame.new(0, size * 0.24, 0) * CFrame.Angles(1.76, 0, 0.1),
			size,
			color,
			Kit.Shade(color, -0.14),
			SHADE
		)
	else
		ShallowsReef.Scallop(
			parent,
			frame * CFrame.new(0, -size * 0.04, 0) * CFrame.Angles(-0.95, 0, 0),
			size,
			5,
			color,
			Kit.Shade(color, 0.35),
			SHADE
		)
	end
end

-- 6 parts
function ShallowsReef.Starfish(parent: Instance, frame: CFrame, size: number, dice: Kit.Dice)
	local color = dice.Pick(CORAL)
	for index = 1, 5 do
		local arm = frame * CFrame.Angles(0, index * math.pi * 0.4, 0)
		limb(parent, arm * Vector3.new(0, size * 0.1, 0), arm * Vector3.new(0, 0, -size), size * 0.19, color)
	end
	Kit.Ball(parent, frame * Vector3.new(0, size * 0.06, 0), size * 0.3, Kit.Shade(color, 0.3))
end

-- Stones that make a gate, `wide` across and grown over on top. 9 parts.
function ShallowsReef.StoneArch(
	parent: Instance,
	foot: Vector3,
	wide: number,
	height: number,
	turn: number,
	dice: Kit.Dice
)
	local frame = CFrame.new(foot) * CFrame.Angles(0, turn, 0)
	for _, side in { -1, 1 } do
		local thick = wide * dice.Range(0.24, 0.32)
		Kit.Box(
			parent,
			frame * CFrame.new(side * wide * 0.5, height * 0.2, 0) * CFrame.Angles(0, side * 0.3, side * 0.1),
			Vector3.new(thick * 1.15, height * 0.62, thick * 1.3),
			STONE,
			ROCK
		)
		Kit.Box(
			parent,
			frame * CFrame.new(side * wide * 0.44, height * 0.62, 0) * CFrame.Angles(0, side * -0.2, side * 0.28),
			Vector3.new(thick, height * 0.42, thick * 1.1),
			STONE_LIGHT,
			ROCK
		)
	end
	Kit.Box(
		parent,
		frame * CFrame.new(-wide * 0.12, height * 0.87, 0) * CFrame.Angles(0, 0.1, 0.13),
		Vector3.new(wide * 0.8, height * 0.2, wide * 0.34),
		STONE,
		ROCK
	)
	Kit.Box(
		parent,
		frame * CFrame.new(wide * 0.26, height * 0.9, 0) * CFrame.Angles(0, -0.15, -0.16),
		Vector3.new(wide * 0.46, height * 0.19, wide * 0.38),
		STONE_LIGHT,
		ROCK
	)
	Kit.Box(
		parent,
		frame * CFrame.new(-wide * 0.14, height * 0.98, 0) * CFrame.Angles(0, 0.1, 0.13),
		Vector3.new(wide * 0.7, height * 0.05, wide * 0.36),
		MOSS,
		LEAF
	)
	for index = 1, 2 do
		Kit.Ball(
			parent,
			frame * Vector3.new(wide * (index * 0.32 - 0.5), height * 1.02, wide * 0.05),
			wide * dice.Range(0.08, 0.13),
			FROND[index],
			LEAF
		)
	end
end

-- The Coral Gate: two old corals that grew into each other, about 120 studs over the water. Always loaded.
function ShallowsReef.CoralGate(parent: Instance, foot: Vector3, turn: number, dice: Kit.Dice)
	local frame = CFrame.new(foot) * CFrame.Angles(0, turn, 0)
	local pink, orange, violet = CORAL[1], CORAL[2], CORAL[5]
	local solid: Kit.Props = { Shadow = true, Collide = true }
	local line = {
		{ -50, -6, 13 },
		{ -55, 34, 11.5 },
		{ -42, 74, 10 },
		{ -16, 102, 9 },
		{ 16, 106, 9 },
		{ 42, 80, 10.5 },
		{ 52, 38, 12 },
		{ 46, -6, 13.5 },
	}
	local points: { Vector3 } = {}
	for index, spot in line do
		points[index] = frame * Vector3.new(spot[1], spot[2], math.sin(index * 1.7) * 6)
	end
	for index = 1, #points - 1 do
		local color = pink:Lerp(orange, (index - 1) / (#points - 2))
		limb(parent, points[index], points[index + 1], (line[index][3] + line[index + 1][3]) / 2, color, solid)
		if index > 1 then
			Kit.Ball(parent, points[index], line[index][3] * 1.12, Kit.Shade(color, 0.12), SHADE)
		end
	end
	-- Branches that reach up and out, pale at their tips
	for index, branch in
		{
			{ 3, -30, 26 },
			{ 4, -16, 34 },
			{ 4, 6, 30 },
			{ 5, 14, 28 },
			{ 6, 32, 24 },
			{ 2, -26, 22 },
			{ 7, 26, 20 },
		}
	do
		local from = points[branch[1]]
		local tip = from
			+ frame.RightVector * branch[2]
			+ frame.LookVector * dice.Range(-14, 14)
			+ Vector3.new(0, branch[3], 0)
		local color = if index % 2 == 0 then violet else CORAL[7]
		limb(parent, from, tip, 4, color, SHADE)
		Kit.Ball(parent, tip, 5.6, Kit.Shade(color, 0.35), SHADE)
	end
	-- Tables and small ones that settled on it
	for index, spot in { { 2, -12, 12, 15 }, { 7, 13, 9, 14 }, { 5, 6, 12, 13 }, { 7, -11, -16, 11 } } do
		local at = points[spot[1]] + frame.RightVector * spot[2] + Vector3.new(0, spot[3], 0)
		Kit.Disc(
			parent,
			CFrame.new(at) * CFrame.Angles(0.1, 0, index * 0.06),
			spot[4],
			3,
			CORAL[index % 2 * 3 + 3],
			SHADE
		)
	end
	for index = 1, 7 do
		local angle = index * 0.9
		local from = if index % 2 == 0 then points[1] else points[#points]
		local at = Vector3.new(from.X, foot.Y, from.Z) + around(angle, 21, 0)
		Kit.Ball(
			parent,
			at + Vector3.new(0, 3, 0),
			dice.Range(6, 9),
			CORAL[index % 7 + 1],
			{ Material = Enum.Material.Pebble }
		)
	end
end

return table.freeze(ShallowsReef)
