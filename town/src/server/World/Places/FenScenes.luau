--!strict
-- Small scenes of the Weeping Fen: a giant's umbrella with a market under it, the trail of the giant who lost his boot,
-- pools that glow, and what the tiny people do with rain, herbs and clay.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local FenPlants = require(script.Parent.FenPlants)
local rgb = Color3.fromRGB

local RED, CREAM, GOLD = rgb(232, 96, 84), rgb(255, 244, 222), rgb(255, 204, 92)
local TIMBER, TIMBER_DARK, PLANK = rgb(152, 110, 76), rgb(98, 72, 60), rgb(196, 160, 112)
local MUD, WATER = rgb(104, 92, 84), rgb(126, 190, 200)
local POOL, POOL_LIGHT, BULB = rgb(96, 226, 206), rgb(170, 246, 226), rgb(190, 255, 170)
local CLAY, CLAY_DARK, FIRE = rgb(214, 128, 86), rgb(176, 98, 70), rgb(255, 196, 96)
local POTS = { rgb(232, 148, 98), rgb(120, 176, 200), rgb(250, 232, 190) }
local HERBS = { rgb(104, 176, 96), rgb(170, 128, 214), rgb(244, 208, 92), rgb(86, 150, 120) }
local LEAF, ROPE = rgb(118, 190, 96), rgb(232, 212, 162)
local STALLS = { rgb(120, 176, 220), rgb(255, 204, 92), rgb(150, 206, 170) }

local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local POLE: Kit.Props = { Name = "Pole", Material = Enum.Material.Wood, Collide = true, Shadow = true }
local CLOTH: Kit.Props = { Name = "Canopy", Material = Enum.Material.Fabric, Shadow = true }
local GLASS: Kit.Props = { Name = "Puddle", Material = Enum.Material.Glass, Transparency = 0.25 }
local NEON: Kit.Props = { Name = "Glow", Material = Enum.Material.Neon }

local FenScenes = {}

local function around(angle: number, out: number, up: number): Vector3
	return Vector3.new(math.cos(angle) * out, up, math.sin(angle) * out)
end

-- Somebody's umbrella, stuck in the mud a long time ago and still open: about 70 studs tall and 80 across.
-- The tiny people hold their market under it, because it is the one dry place in the fen. 24 parts.
function FenScenes.Umbrella(parent: Instance, foot: Vector3, turn: number)
	local frame = CFrame.new(foot) * CFrame.Angles(0, turn, 0) * CFrame.Angles(0, 0, -0.24)
	local function along(height: number): Vector3
		return (frame * CFrame.new(0, height, 0)).Position
	end
	FenPlants.Limb(parent, along(-6), along(62), 2.6, TIMBER, POLE)
	Kit.Ball(parent, along(-1), 5, MUD)
	local rings = { { 50, 39, 3 }, { 53, 31, 4 }, { 57, 21, 4 }, { 61, 10, 3 } }
	for index, ring in rings do
		Kit.Disc(
			parent,
			frame * CFrame.new(0, ring[1], 0),
			ring[2],
			ring[3],
			if index % 2 == 1 then RED else CREAM,
			CLOTH
		)
	end
	Kit.Ball(parent, along(66), 3, GOLD)
	for index = 1, 8 do
		local spot = frame * CFrame.new(math.cos(index * math.pi / 4) * 38, 50.5, math.sin(index * math.pi / 4) * 38)
		Kit.Ball(parent, spot.Position, 5.5, if index % 2 == 1 then CREAM else RED, CLOTH)
	end
	-- Lanterns on strings from the rim, on the low side
	for index, angle in { 2.6, 3.6 } do
		local top = (frame * CFrame.new(math.cos(angle) * 33, 50, math.sin(angle) * 33)).Position
		local long = 13 + index * 5
		Kit.Beam(parent, top, top - Vector3.new(0, long, 0), 0.35, TIMBER_DARK)
		Kit.Ball(parent, top - Vector3.new(0, long, 0), 1.8, GOLD, NEON)
	end
	-- The market: three stalls in the dry
	for index = 1, 3 do
		local stall = CFrame.new(foot + around(turn + 1.2 + index * 1.5, 15, 0)) * CFrame.Angles(0, -index * 1.5, 0)
		Kit.Box(parent, stall * CFrame.new(0, 1.3, 0), Vector3.new(5, 2.6, 3.4), PLANK, WOOD)
		Kit.Box(
			parent,
			stall * CFrame.new(0, 4.4, 0.4) * CFrame.Angles(0.3, 0, 0),
			Vector3.new(6.4, 0.5, 5),
			STALLS[index],
			{ Material = Enum.Material.Fabric, Shadow = true }
		)
		Kit.Ball(parent, (stall * CFrame.new(1.2, 3, -0.6)).Position, 0.8, HERBS[index])
	end
end

-- One step of the giant who lost his boot: sunk into the mud, full of rain. `bare` shows toes. 10 parts, 5 with the boot on.
function FenScenes.Footprint(parent: Instance, base: CFrame, bare: boolean, left: boolean)
	local side = if left then -1 else 1
	local function tread(x: number, z: number, radius: number, wet: boolean)
		local frame = base * CFrame.new(x * side, -0.4, z)
		Kit.Disc(parent, frame, radius, 1, MUD, { Name = "Mud", Material = Enum.Material.Mud })
		if wet then
			Kit.Disc(parent, frame * CFrame.new(0, 0.1, 0), radius * 0.78, 1, WATER, GLASS)
		end
	end
	tread(0, 11, 7, true)
	if bare then
		tread(0.5, 1, 5.6, false)
		tread(1, -9, 8.6, true)
		for toe = 1, 5 do
			tread(-8.5 + toe * 3.9, -19.5 + math.abs(toe - 2.2) * 1.5, 3.1 - toe * 0.3, false)
		end
	else
		tread(0, -1, 8, false)
		tread(0, -11, 9, true)
	end
end

-- A toy boat for a footprint that somebody sails on. 3 parts.
function FenScenes.Boat(parent: Instance, frame: CFrame)
	Kit.Box(parent, frame * CFrame.new(0, 0.5, 0), Vector3.new(1.6, 0.8, 3.6), TIMBER, WOOD)
	Kit.Beam(
		parent,
		(frame * CFrame.new(0, 0.6, 0)).Position,
		(frame * CFrame.new(0, 4, 0)).Position,
		0.25,
		TIMBER_DARK
	)
	Kit.Box(parent, frame * CFrame.new(0, 2.7, 0.2), Vector3.new(2.2, 2.2, 0.2), CREAM)
end

-- A pool that shines, with bulb flowers at its edge. Only on level ground. 6 parts.
function FenScenes.GlowPool(parent: Instance, at: Vector3, size: number, dice: Kit.Dice)
	local pool = Kit.Drum(parent, at + Vector3.new(0, -0.9, 0), size, 1.2, POOL, NEON)
	Kit.Drum(parent, at + Vector3.new(0, -0.85, 0), size * 0.55, 1.2, POOL_LIGHT, NEON)
	local glow = Instance.new("PointLight")
	glow.Color = POOL
	glow.Range = 34
	glow.Brightness = 1.2
	glow.Parent = pool
	local turn = dice.Range(0, math.pi * 2)
	for index = 1, 2 do
		local root = at + around(turn + index * 2.2, size * 1.05, -0.5)
		local tall = dice.Range(4, 7.5)
		local tip = root + around(turn + index * 2.2 + 2.6, tall * 0.25, tall)
		Kit.Beam(parent, root, tip, 0.45, LEAF)
		Kit.Ball(parent, tip, tall * 0.2, BULB, NEON)
	end
end

-- Where clay becomes pots: a kiln like a beehive, a fire in its mouth, and the week's work drying in rows. 17 parts.
function FenScenes.ClayYard(parent: Instance, base: CFrame, dice: Kit.Dice)
	local at = base.Position
	Kit.Ball(parent, at + Vector3.new(0, 1, 0), 5, CLAY, { Material = Enum.Material.Sand, Shadow = true })
	Kit.Disc(parent, base * CFrame.new(0, 5, 0), 1.3, 2.6, CLAY_DARK)
	Kit.Ball(parent, (base * CFrame.new(0, 1.2, -4.3)).Position, 1.5, FIRE, NEON)
	Kit.Disc(parent, base * CFrame.new(0, -0.4, 0), 8.5, 0.7, CLAY_DARK, { Material = Enum.Material.Sand })
	for index = 1, 9 do
		local row, place = (index - 1) // 3, (index - 1) % 3
		local size = dice.Range(0.7, 1.2)
		local spot = base * CFrame.new(9.5 + place * 3, 0, -3 + row * 3)
		Kit.Disc(parent, spot, size, size * dice.Range(1.5, 2.4), POTS[1 + (index + row) % 3])
	end
	-- Bricks, and the giant pot that was too big for the kiln
	Kit.Box(parent, base * CFrame.new(-8, 0.9, 3), Vector3.new(3.4, 1.8, 2.2), CLAY_DARK)
	Kit.Box(parent, base * CFrame.new(-8.3, 2.3, 3) * CFrame.Angles(0, 0.3, 0), Vector3.new(2.2, 1, 2), CLAY)
	local pot = base * CFrame.new(-4, 0, -10) * CFrame.Angles(0, 0, 0.16)
	Kit.Disc(parent, pot, 2.6, 4.4, POTS[2], { Shadow = true })
	Kit.Disc(parent, pot * CFrame.new(0, 4.4, 0), 1.9, 0.9, POTS[3])
end

-- Herbs hung up to dry on a line (under a little roof, it is the fen), and a basket. 12 parts.
function FenScenes.HerbRack(parent: Instance, base: CFrame, dice: Kit.Dice)
	local function at(x: number, y: number, z: number): Vector3
		return (base * CFrame.new(x, y, z)).Position
	end
	for _, side in { -1, 1 } do
		Kit.Beam(parent, at(side * 6, -0.5, 0), at(side * 6.4, 6.4, 0), 0.6, TIMBER_DARK, WOOD)
	end
	Kit.Beam(parent, at(-6.3, 5, 0), at(6.3, 5, 0), 0.25, ROPE)
	Kit.Box(
		parent,
		base * CFrame.new(0, 7.1, 1.2) * CFrame.Angles(0.28, 0, 0),
		Vector3.new(14.5, 0.5, 3),
		rgb(206, 174, 96),
		{ Material = Enum.Material.Grass, Shadow = true }
	)
	for index = 1, 6 do
		local long = dice.Range(1.6, 2.8)
		Kit.Box(
			parent,
			base * CFrame.new(-6.1 + index * 1.75, 5 - long / 2, 0) * CFrame.Angles(0, 0, dice.Range(-0.12, 0.12)),
			Vector3.new(1.1, long, 0.8),
			HERBS[1 + index % 4],
			{ Material = Enum.Material.Grass }
		)
	end
	Kit.Disc(parent, base * CFrame.new(3, 0, -4), 1.5, 1.4, PLANK, WOOD)
	Kit.Ball(parent, at(3, 1.5, -4), 1.3, HERBS[1])
end

-- A big leaf on three legs that pours the rain into a barrel. 7 parts.
function FenScenes.RainCatcher(parent: Instance, foot: Vector3, size: number, turn: number)
	local top = foot + Vector3.new(0, 5.2 * size, 0)
	for index = 1, 3 do
		Kit.Beam(parent, foot + around(turn + index * 2.09, 2.6 * size, -0.5), top, 0.3 * size, TIMBER_DARK, WOOD)
	end
	local leaf = CFrame.new(top) * CFrame.Angles(0, -turn, 0) * CFrame.Angles(0, 0, -0.3)
	Kit.Disc(parent, leaf, 3.6 * size, 0.4 * size, LEAF, { Material = Enum.Material.Grass, Shadow = true })
	Kit.Disc(parent, leaf * CFrame.new(0, 0.3 * size, 0), 2 * size, 0.3 * size, Kit.Shade(LEAF, 0.16))
	local barrel = foot + around(turn, 3.6 * size, 0)
	Kit.Drum(parent, barrel - Vector3.new(0, 0.3, 0), 1.3 * size, 2.3 * size, TIMBER, WOOD)
	Kit.Drum(parent, barrel + Vector3.new(0, 2 * size - 0.2, 0), 1.05 * size, 0.2, WATER, GLASS)
end

return table.freeze(FenScenes)
