--!strict
-- Small scenes of the Windy Downs: what old giants left to the wind, and what the tiny people do with it.
local World = script.Parent.Parent
local DownsThings = require(World.Places.DownsThings)
local Field = require(World.Field)
local Kit = require(World.Kit)

local rgb = Color3.fromRGB
local COLORS = DownsThings.Colors

local HARP_WOOD = rgb(176, 122, 78)
local HARP_GOLD = rgb(244, 196, 84)
local COATS = { rgb(236, 88, 82), rgb(72, 158, 214), rgb(255, 196, 64), rgb(168, 118, 214), rgb(122, 192, 96) }
local SKIN = rgb(250, 214, 178)
local PETALS = { rgb(238, 70, 62), rgb(238, 70, 62), rgb(96, 142, 232), rgb(255, 250, 240) }

local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local PILLAR: Kit.Props = { Name = "Pillar", Material = Enum.Material.Wood, Collide = true, Shadow = true }
local CLOTH: Kit.Props = { Material = Enum.Material.Fabric }
local FUZZ: Kit.Props = { Material = Enum.Material.Grass }

local DownsScenes = {}

-- One of the tiny people, about 2.4 studs tall, feet at `at`.
function DownsScenes.Folk(parent: Instance, at: Vector3, dice: Kit.Dice)
	Kit.Drum(parent, at - Vector3.new(0, 0.3, 0), 0.55, 1.9, dice.Pick(COATS), { Name = "Folk" })
	Kit.Ball(parent, at + Vector3.new(0, 2, 0), 0.6, SKIN, { Name = "Folk" })
end

-- A giant's wind harp, 62 studs tall: two posts 46 apart that a golem walks between, and strings that the wind plays.
-- It stands across the wind.
function DownsScenes.Harp(parent: Instance, at: Vector3, dice: Kit.Dice)
	local frame = DownsThings.Downwind(at) * CFrame.Angles(0, dice.Range(-0.15, 0.15), 0)
	local function point(x: number, y: number, z: number?): Vector3
		return (frame * CFrame.new(x, y, z or 0)).Position
	end
	-- Posts lean together and carry a bowed beam
	DownsThings.Limb(parent, point(-27, -6), point(-23, 50), 3.6, HARP_WOOD, PILLAR)
	DownsThings.Limb(parent, point(27, -6), point(23, 38), 3.6, HARP_WOOD, PILLAR)
	DownsThings.Limb(parent, point(-25, 49), point(-6, 60), 2.6, HARP_WOOD, WOOD)
	DownsThings.Limb(parent, point(-7, 60), point(12, 54), 2.4, HARP_WOOD, WOOD)
	DownsThings.Limb(parent, point(11, 54.5), point(25, 37), 2.2, HARP_WOOD, WOOD)
	Kit.Ball(parent, point(-25, 51), 5, HARP_GOLD)
	Kit.Ball(parent, point(25, 38), 4.2, HARP_GOLD)
	-- Seven strings in the colours of kites, from the bow down to pegs in the ground
	local tops = { { -18, 53 }, { -12, 56.5 }, { -6, 59.5 }, { 0, 58 }, { 6, 56 }, { 12, 53.5 }, { 18, 46 } }
	for index, top in tops do
		local color = COLORS.Kites[(index - 1) % 6 + 1]
		local foot = point(top[1] * 0.92, 0)
		foot = Field.At(foot.X, foot.Z)
		Kit.Beam(parent, foot, point(top[1], top[2]), 0.7, color, { Name = "String", Material = Enum.Material.Neon })
		Kit.Ball(parent, foot + Vector3.new(0, 0.6, 0), 1.3, HARP_GOLD)
	end
	-- Somebody small listens
	local seat = point(-6, 0, -16)
	DownsScenes.Folk(parent, Field.At(seat.X, seat.Z), dice)
end

-- A scarecrow that a giant made, 46 studs tall. The birds like it.
function DownsScenes.Scarecrow(parent: Instance, at: Vector3, dice: Kit.Dice)
	local frame = DownsThings.Downwind(at) * CFrame.Angles(0, math.pi + 0.5, 0)
	local function box(x: number, y: number, z: number, size: Vector3, color: Color3, props: Kit.Props?, turn: CFrame?)
		Kit.Box(parent, frame * CFrame.new(x, y, z) * (turn or CFrame.identity), size, color, props)
	end
	box(0, 17, 0, Vector3.new(2.4, 38, 2.4), COLORS.Wood, PILLAR)
	box(0, 29, 0, Vector3.new(34, 2, 2), COLORS.Wood, WOOD, CFrame.Angles(0, 0, 0.08))
	local coat = dice.Pick(COATS)
	box(0, 23.5, 0, Vector3.new(15, 15, 5), coat, CLOTH)
	box(-11.5, 28, 0, Vector3.new(10, 5, 4.4), Kit.Shade(coat, 0.12), CLOTH, CFrame.Angles(0, 0, 0.08))
	box(11.5, 30, 0, Vector3.new(10, 5, 4.4), Kit.Shade(coat, 0.12), CLOTH, CFrame.Angles(0, 0, 0.08))
	Kit.Ball(parent, (frame * CFrame.new(0, 37, 0)).Position, 6, COLORS.Hay, FUZZ)
	Kit.Disc(parent, frame * CFrame.new(0, 41, 0) * CFrame.Angles(0.12, 0, 0.1), 9.5, 1, COLORS.HayEnd, FUZZ)
	Kit.Disc(parent, frame * CFrame.new(0, 41.6, 0) * CFrame.Angles(0.12, 0, 0.1), 5, 4.4, COLORS.HayEnd, FUZZ)
	-- Not scared at all
	for _, x in { -15, -12, 14 } do
		Kit.Ball(parent, (frame * CFrame.new(x, 30.2 + x * 0.08, 0)).Position, 1, rgb(62, 58, 70), { Name = "Bird" })
	end
end

-- The tiny people's kite day: each holds a string, the kites stand downwind and high.
function DownsScenes.KiteDay(parent: Instance, x: number, z: number, dice: Kit.Dice)
	local wind = DownsThings.Wind
	for index = 1, 6 do
		local angle = index * 2.4
		local fx, fz = x + math.cos(angle) * (5 + index * 2.2), z + math.sin(angle) * (5 + index * 2.2)
		if not Field.IsFree(fx, fz, 3) then
			continue
		end
		local feet = Field.At(fx, fz)
		DownsScenes.Folk(parent, feet, dice)
		local out, high = dice.Range(16, 30), dice.Range(20, 38)
		local kite = feet + wind * out + Vector3.new(dice.Range(-5, 5), high, dice.Range(-5, 5))
		Kit.Beam(parent, feet + Vector3.new(0, 1.8, 0), kite, 0.22, COLORS.Cloth, { Name = "String" })
		DownsThings.Kite(
			parent,
			CFrame.lookAt(kite, kite - wind + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, 0, dice.Range(-0.4, 0.4)),
			dice.Range(4.5, 7),
			index
		)
	end
	-- A picnic blanket for those who only watch
	Kit.Box(
		parent,
		Field.Frame(x, z, 0.5) * CFrame.new(0, 0.2, 0),
		Vector3.new(7, 0.4, 7),
		COLORS.Kites[1],
		{ Name = "Blanket", Material = Enum.Material.Fabric }
	)
	Kit.Box(parent, Field.Frame(x, z, 0.5) * CFrame.new(0, 0.3, 0), Vector3.new(7.1, 0.4, 2.2), COLORS.Cloth, CLOTH)
end

-- Shearing day: a round pen, one sheep already shorn and not pleased, and sacks of wool as big as houses.
function DownsScenes.ShearingPen(parent: Instance, x: number, z: number, dice: Kit.Dice)
	local radius, posts = 13, 9
	for index = 1, posts do
		local a, b = index / posts * 2 * math.pi, (index + 1) / posts * 2 * math.pi
		local from = Field.At(x + math.cos(a) * radius, z + math.sin(a) * radius)
		local to = Field.At(x + math.cos(b) * radius, z + math.sin(b) * radius)
		Kit.Box(parent, CFrame.new(from + Vector3.new(0, 1.2, 0)), Vector3.new(0.7, 3.4, 0.7), COLORS.Plaster, WOOD)
		if index ~= posts then -- the gate stands open
			Kit.Beam(parent, from + Vector3.new(0, 2, 0), to + Vector3.new(0, 2, 0), 0.5, COLORS.Plaster, WOOD)
		end
	end
	for index = 1, 3 do
		local angle = index * 2.1
		DownsThings.Sheep(
			parent,
			Field.Frame(x + math.cos(angle) * 6, z + math.sin(angle) * 6, angle + 1.2),
			dice.Range(1, 1.3),
			dice
		)
	end
	-- The shorn one: all face colour, very thin
	local bare = Field.Frame(x + radius + 7, z + 3, 0.4)
	Kit.Box(parent, bare * CFrame.new(0, 1.5, 0), Vector3.new(1.3, 1.5, 3.2), rgb(250, 206, 196))
	Kit.Box(parent, bare * CFrame.new(0, 0.5, 0), Vector3.new(1.1, 1.2, 2.4), COLORS.Face)
	Kit.Box(
		parent,
		bare * CFrame.new(0, 2.9, -2) * CFrame.Angles(-0.25, 0, 0),
		Vector3.new(0.95, 1.05, 1.5),
		COLORS.Face
	)
	DownsScenes.Folk(parent, (bare * CFrame.new(2.6, 0, 0.5)).Position, dice)
	DownsScenes.Folk(parent, (bare * CFrame.new(-2.4, 0, -1)).Position, dice)
	for index = 1, 4 do
		local sx, sz = x - radius - 5 - (index % 2) * 5, z - 8 + index * 4.4
		local size = dice.Range(2.6, 3.6)
		Kit.Ball(parent, Field.At(sx, sz) + Vector3.new(0, size * 0.7, 0), size, COLORS.Wool[index], FUZZ)
	end
end

-- A drift of poppies and cornflowers: a blot of colour that shows from a hill away.
function DownsScenes.Poppies(parent: Instance, at: Vector3, dice: Kit.Dice)
	local color = dice.Pick(PETALS)
	local wide = dice.Range(7, 11)
	Kit.Disc(
		parent,
		Field.Frame(at.X, at.Z, 0) * CFrame.new(0, -0.5, 0),
		wide,
		1,
		Kit.Shade(color, -0.06),
		{ Name = "Flowers", Material = Enum.Material.Grass }
	)
	for index = 1, 2 do
		local angle = index * 2.1 + dice.Range(-0.4, 0.4)
		local out = wide * dice.Range(0.35, 0.8)
		local foot = Field.At(at.X + math.cos(angle) * out, at.Z + math.sin(angle) * out)
		Kit.Ball(
			parent,
			foot + Vector3.new(0, 1.2, 0),
			dice.Range(1.5, 2.3),
			Kit.Shade(color, 0.1),
			{ Name = "Flowers" }
		)
	end
end

return table.freeze(DownsScenes)
