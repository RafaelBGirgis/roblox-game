--!strict
-- What grows in the Weeping Fen: crooked willows, toadstools, reeds, lilies. Also its sunken logs and puddles.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local rgb = Color3.fromRGB

local WILLOW = { rgb(120, 172, 92), rgb(98, 156, 98), rgb(146, 184, 92), rgb(84, 142, 104) }
local BARK, BARK_DARK = rgb(116, 94, 80), rgb(92, 76, 72)
local MOSS = rgb(116, 164, 78)
local MOSSES = { rgb(104, 158, 72), rgb(138, 178, 76), rgb(88, 146, 86) }
local STALK, REED, CATTAIL =
	rgb(240, 228, 204), { rgb(150, 190, 84), rgb(186, 204, 98), rgb(112, 166, 90) }, rgb(134, 84, 54)
local CAPS = { rgb(226, 88, 78), rgb(94, 190, 178), rgb(240, 160, 74), rgb(168, 124, 214) }
local SPOT = rgb(255, 246, 226)
local PAD, BLOSSOMS =
	{ rgb(96, 172, 92), rgb(74, 150, 96), rgb(128, 188, 88) },
	{ rgb(255, 168, 196), rgb(255, 250, 240), rgb(214, 170, 246) }
local GLOW = rgb(255, 208, 116)

local WOOD: Kit.Props = { Name = "Trunk", Material = Enum.Material.Wood, Shadow = true }
local SOLID: Kit.Props = { Name = "Trunk", Material = Enum.Material.Wood, Shadow = true, Collide = true }
local LEAF: Kit.Props = { Name = "Leaves", Material = Enum.Material.Grass, Shadow = true }
local HANG: Kit.Props = { Name = "Leaves", Material = Enum.Material.Grass }
local LIT: Kit.Props = { Name = "Window", Material = Enum.Material.Neon }

local FenPlants = {}

local function around(angle: number, out: number, up: number): Vector3
	return Vector3.new(math.cos(angle) * out, up, math.sin(angle) * out)
end

-- A round beam from one point to another
function FenPlants.Limb(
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

-- Leaves that hang from `top`, `out` being away from the trunk
local function curtain(
	parent: Instance,
	top: Vector3,
	out: number,
	wide: number,
	long: number,
	color: Color3,
	flare: number
)
	Kit.Box(
		parent,
		CFrame.new(top)
			* CFrame.Angles(0, -out - math.pi / 2, 0)
			* CFrame.Angles(flare, 0, 0)
			* CFrame.new(0, -long / 2, 0),
		Vector3.new(wide, long, wide * 0.2),
		color,
		HANG
	)
end

-- 10 parts, 6 when small: few and broad curtains, so that a group of them reads as one soft mass
function FenPlants.Willow(parent: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local color = dice.Pick(WILLOW)
	local angle = dice.Range(0, math.pi * 2)
	local large = height > 24
	local top = foot + around(angle + dice.Range(1.8, 3.4), height * dice.Range(0.04, 0.14), height * 0.74)
	if large then
		local knee = foot + around(angle, height * dice.Range(0.08, 0.16), height * 0.36)
		FenPlants.Limb(parent, foot - Vector3.yAxis * 2, knee, height * 0.07, BARK_DARK, WOOD)
		FenPlants.Limb(parent, knee - (top - knee).Unit * height * 0.03, top, height * 0.055, BARK, WOOD)
	else
		FenPlants.Limb(parent, foot - Vector3.yAxis * 2, top, height * 0.065, BARK_DARK, WOOD)
	end
	local crown = height * dice.Range(0.26, 0.31)
	Kit.Ball(parent, top + Vector3.new(0, height * 0.02, 0), crown, Kit.Shade(color, 0.1), LEAF)
	local side = dice.Range(0, math.pi * 2)
	if large then
		Kit.Ball(parent, top + around(side, crown * 0.95, -height * 0.1), crown * 0.68, Kit.Shade(color, -0.04), LEAF)
	end
	local strands = if large then 6 else 4
	for index = 1, strands do
		local out = side + (index + dice.Range(-0.2, 0.2)) * math.pi * 2 / strands
		local near = large and index == strands -- the one below the smaller ball
		local from = top + around(out, crown * (if near then 1.5 else 0.9), height * (if near then -0.1 else 0.03))
		curtain(
			parent,
			from,
			out,
			crown * dice.Range(0.62, 0.86),
			height * dice.Range(0.3, 0.6),
			Kit.Shade(color, dice.Range(-0.14, 0.08)),
			dice.Range(-0.2, -0.06)
		)
	end
end

-- The Weeping Mother, about 130 studs: the thing in the fen that can be seen from everywhere. People live in her.
function FenPlants.Mother(parent: Instance, foot: Vector3, dice: Kit.Dice)
	local color = WILLOW[1]
	local function at(x: number, y: number, z: number): Vector3
		return foot + Vector3.new(x, y, z)
	end
	local spine = { at(0, -5, 0), at(7, 24, 3), at(-3, 50, -2), at(-20, 72, 4), at(-14, 96, 2) }
	for index = 1, 4 do
		local from, to = spine[index], spine[index + 1]
		FenPlants.Limb(parent, from, to, 11.5 - index * 1.8, if index % 2 == 0 then BARK else BARK_DARK, SOLID)
		if index < 3 then
			Kit.Ball(parent, to, 11.2 - index * 1.8, BARK, WOOD)
		end
	end
	for index = 1, 6 do
		local angle = index * 1.047 + dice.Range(-0.2, 0.2)
		FenPlants.Limb(
			parent,
			foot + around(angle, dice.Range(17, 23), -4),
			foot + around(angle, 5, 11),
			3.4,
			BARK_DARK,
			WOOD
		)
	end
	local crowns = {
		{ spine[5] + Vector3.new(4, 10, 0), 24 },
		{ at(34, 86, 14), 17 },
		{ at(18, 97, -27), 18 },
		{ at(-50, 90, -12), 19 },
		{ at(-30, 82, 31), 16 },
	}
	for index, crown in crowns do
		local center, size = crown[1] :: Vector3, crown[2] :: number
		if index > 1 then
			FenPlants.Limb(parent, spine[if index < 4 then 3 else 4], center, 3.6, BARK, WOOD)
		end
		Kit.Ball(parent, center, size, Kit.Shade(color, 0.12 - (index % 3) * 0.08), LEAF)
		local flat = Vector3.new(center.X - foot.X + 8, 0, center.Z - foot.Z)
		local away = math.atan2(flat.Z, flat.X)
		for strand = 1, 5 do
			local out = if index == 1 then strand * math.pi * 0.4 + 0.5 else away + (strand - 3) * 0.72
			curtain(
				parent,
				center + around(out, size * 0.92, 2),
				out,
				size * dice.Range(0.28, 0.52),
				dice.Range(24, 64),
				Kit.Shade(color, dice.Range(-0.16, 0.08)),
				dice.Range(-0.12, -0.02)
			)
		end
	end
	-- Two windows, a door and lanterns on strings
	for index, y in { 14, 27, 38 } do
		local spot = spine[1]:Lerp(spine[2], math.min(1, (y + 5) / 29))
		if index == 3 then
			spot = spine[2]:Lerp(spine[3], 0.55)
		end
		local turn = CFrame.new(spot) * CFrame.Angles(0, 2.3 + index * 0.35, 0)
		Kit.Box(parent, turn * CFrame.new(0, 0, -9.4 + index * 0.7), Vector3.new(2.6, 3.4, 2.4), GLOW, LIT)
	end
	for index = 1, 4 do
		local top = foot + around(index * 1.6 + 0.4, 27, 70)
		local long = dice.Range(20, 34)
		Kit.Beam(parent, top, top - Vector3.new(0, long, 0), 0.35, BARK_DARK)
		Kit.Ball(parent, top - Vector3.new(0, long, 0), 2, GLOW, { Name = "Lantern", Material = Enum.Material.Neon })
	end
end

-- 8 parts, 4 when small
function FenPlants.Toadstool(parent: Instance, foot: Vector3, height: number, dice: Kit.Dice, color: Color3?)
	local tint = color or dice.Pick(CAPS)
	local angle = dice.Range(0, math.pi * 2)
	local top = foot + around(angle, height * dice.Range(0.05, 0.16), height * 0.68)
	FenPlants.Limb(parent, foot - Vector3.yAxis, top, height * 0.085, STALK, { Shadow = true })
	local cap = CFrame.new(top) * CFrame.Angles(dice.Range(-0.16, 0.16), 0, dice.Range(-0.16, 0.16))
	local wide = height * dice.Range(0.36, 0.46)
	Kit.Disc(parent, cap * CFrame.new(0, -height * 0.02, 0), wide, height * 0.12, tint, { Shadow = true })
	Kit.Disc(parent, cap * CFrame.new(0, height * 0.1, 0), wide * 0.76, height * 0.1, Kit.Shade(tint, 0.1))
	local plain = height < 16
	Kit.Disc(
		parent,
		cap * CFrame.new(0, height * 0.2, 0),
		wide * 0.42,
		height * 0.07,
		if plain then SPOT else Kit.Shade(tint, 0.18)
	)
	if plain then
		return
	end
	Kit.Disc(parent, cap * CFrame.new(0, -height * 0.05, 0), wide * 0.86, height * 0.04, STALK)
	for index = 1, 2 do
		local spot = angle + index * 2.4
		Kit.Disc(
			parent,
			cap * CFrame.new(math.cos(spot) * wide * 0.72, height * 0.1, math.sin(spot) * wide * 0.72),
			height * 0.055,
			height * 0.13,
			SPOT
		)
	end
end

-- A bed of reeds: three broad blades and a cattail. `foot` may be under water; `surface` is where they come out.
-- `size` is how tall, 9 to 15 or so. 4 parts.
function FenPlants.Reeds(parent: Instance, foot: Vector3, surface: number, dice: Kit.Dice, size: number?)
	local tall = size or dice.Range(8, 12)
	local low = math.min(foot.Y, surface) - 1
	local turn = dice.Range(0, math.pi * 2)
	for index = 1, 3 do
		-- Blades that fan out from one root
		local angle = turn + index * 2.1
		local long = (surface - low) + tall * (0.6 + index * 0.13) * dice.Range(0.85, 1.1)
		local frame = CFrame.new(foot.X, low, foot.Z)
			* CFrame.Angles(0, -angle, 0)
			* CFrame.Angles(0, 0, -dice.Range(0.16, 0.34))
		Kit.Box(
			parent,
			frame * CFrame.new(0, long / 2, 0) * CFrame.Angles(0, dice.Range(-0.5, 0.5), 0),
			Vector3.new(0.8, long, tall * dice.Range(0.2, 0.3)),
			REED[index],
			HANG
		)
	end
	local head = Vector3.new(foot.X, surface + tall * 0.95, foot.Z) + around(turn, tall * 0.1, 0)
	Kit.Beam(parent, Vector3.new(foot.X, low, foot.Z), head, 0.45, REED[3])
	FenPlants.Limb(parent, head, head + Vector3.new(0, tall * 0.26, 0), tall * 0.07, CATTAIL)
end

-- A hump of moss. 1 part
function FenPlants.Tussock(parent: Instance, foot: Vector3, size: number, dice: Kit.Dice)
	Kit.Ball(parent, foot - Vector3.new(0, size * dice.Range(0.35, 0.6), 0), size, dice.Pick(REED), HANG)
end

-- Mossy humps that lie together like sleeping animals, the biggest in the middle. `count` parts.
function FenPlants.Humps(
	parent: Instance,
	at: (x: number, z: number) -> Vector3,
	x: number,
	z: number,
	size: number,
	count: number,
	dice: Kit.Dice
)
	local turn = dice.Range(0, math.pi * 2)
	for index = 1, count do
		local out = if index == 1 then 0 else size * dice.Range(0.9, 1.35)
		local foot = at(x + math.cos(turn + index * 2.2) * out, z + math.sin(turn + index * 2.2) * out)
		local radius = size * (if index == 1 then 1 else dice.Range(0.4, 0.7))
		Kit.Ball(
			parent,
			foot - Vector3.new(0, radius * dice.Range(0.3, 0.45), 0),
			radius,
			Kit.Shade(MOSSES[1 + index % 3], dice.Range(-0.05, 0.05)),
			{ Name = "Hump", Material = Enum.Material.Grass, Shadow = true }
		)
	end
end

-- Mist that lies low over the wet ground: one flat pale shape. 1 part.
function FenPlants.Mist(parent: Instance, at: Vector3, radius: number, turn: number)
	local part = Kit.Box(
		parent,
		CFrame.new(at) * CFrame.Angles(0, turn, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Vector3.new(2.4, radius * 2, radius * 2),
		rgb(236, 246, 240),
		{ Name = "Mist", Transparency = 0.62 }
	)
	part.Shape = Enum.PartType.Cylinder
end

-- A few pads together with a flower or two on them
function FenPlants.Lilies(parent: Instance, at: Vector3, surface: number, count: number, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi * 2)
	for index = 1, count do
		local size = dice.Range(2.2, 5.4)
		local spot = Vector3.new(at.X, surface, at.Z)
			+ around(turn + index * 2.3, 2.4 + index * dice.Range(1.8, 2.6), 0.05)
		Kit.Drum(parent, spot, size, 0.35 + index * 0.05, dice.Pick(PAD))
		if index % 3 == 1 then
			local color = dice.Pick(BLOSSOMS)
			Kit.Drum(parent, spot + Vector3.new(0.5, 0.3, 0.3), size * 0.4, 0.9, color)
			Kit.Ball(parent, spot + Vector3.new(0.5, 1.3, 0.3), size * 0.2, GLOW)
		end
	end
end

function FenPlants.Puddle(parent: Instance, at: Vector3, size: number, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi * 2)
	for index = 0, 2 do
		local spot = if index == 0 then at else at + around(turn + index * 2.5, size * 0.75, 0)
		Kit.Drum(
			parent,
			spot + Vector3.new(0, -0.9 + index * 0.02, 0),
			size * (1 - index * 0.22),
			1.2,
			rgb(126, 190, 200),
			{ Name = "Puddle", Material = Enum.Material.Glass, Transparency = 0.25 }
		)
	end
end

-- An old trunk that lies half in the mud, with moss and small mushrooms on it
function FenPlants.Log(parent: Instance, frame: CFrame, long: number, dice: Kit.Dice)
	local thick = long * dice.Range(0.07, 0.1)
	local from = (frame * CFrame.new(-long / 2, -thick * 0.6, 0)).Position
	local to = (frame * CFrame.new(long / 2, thick * dice.Range(0.6, 1.6), 0)).Position
	FenPlants.Limb(parent, from, to, thick, BARK, WOOD)
	local way = (to - from).Unit
	FenPlants.Limb(parent, to - way * 0.2, to + way * 0.15, thick * 0.8, rgb(206, 176, 132))
	FenPlants.Limb(
		parent,
		from:Lerp(to, 0.6),
		from:Lerp(to, 0.72) + (frame.LookVector + Vector3.yAxis) * thick * 1.9,
		thick * 0.3,
		BARK_DARK
	)
	Kit.Box(
		parent,
		CFrame.lookAt(from:Lerp(to, 0.35), to) * CFrame.new(0, thick * 0.75, 0),
		Vector3.new(thick * 1.5, thick * 0.7, long * 0.34),
		MOSS,
		HANG
	)
	Kit.Drum(parent, from:Lerp(to, 0.82) + Vector3.new(0, thick * 0.8, 0), thick * 0.5, thick * 0.6, CAPS[3])
end

return table.freeze(FenPlants)
