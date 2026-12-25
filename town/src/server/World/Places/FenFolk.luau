--!strict
-- What the tiny people built in the Weeping Fen: houses on stilts with rope walkways, lanterns, and the Drowned Mill.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local FenPlants = require(script.Parent.FenPlants)
local Land = require(ReplicatedStorage.Shared.World.Land)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local rgb = Color3.fromRGB

local TIMBER, TIMBER_DARK = rgb(152, 110, 76), rgb(98, 72, 60)
local PLANK, ROPE = rgb(196, 160, 112), rgb(232, 212, 162)
local THATCH = { rgb(206, 174, 96), rgb(188, 150, 84), rgb(128, 160, 84), rgb(196, 112, 80) }
local WALLS = { rgb(238, 222, 188), rgb(206, 224, 206), rgb(236, 206, 172) }
local STONE, STONE_DARK, MOSS = rgb(166, 162, 150), rgb(136, 134, 130), rgb(110, 158, 76)
local GLOW = rgb(255, 208, 116)

local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local HEAVY: Kit.Props = { Material = Enum.Material.Wood, Collide = true, Shadow = true }
local ROCK: Kit.Props = { Material = Enum.Material.Slate, Collide = true, Shadow = true }
local LIT: Kit.Props = { Name = "Window", Material = Enum.Material.Neon }
local SURFACE = WorldConfig.WaterLevel

local FenFolk = {}

local function light(part: BasePart, range: number)
	local glow = Instance.new("PointLight")
	glow.Color = GLOW
	glow.Range = range
	glow.Brightness = 1.4
	glow.Parent = part
end

-- A crooked post with a glowing lantern. 3 parts.
function FenFolk.Lantern(parent: Instance, foot: Vector3, height: number, dice: Kit.Dice, shines: boolean?)
	local angle = dice.Range(0, math.pi * 2)
	local lean = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local top = foot + lean * height * 0.14 + Vector3.new(0, height, 0)
	Kit.Beam(parent, foot - Vector3.yAxis, top, height * 0.07, TIMBER_DARK, WOOD)
	local arm = top + lean * height * 0.3 - Vector3.new(0, height * 0.02, 0)
	Kit.Beam(parent, top - lean * height * 0.05, arm, height * 0.055, TIMBER_DARK, WOOD)
	local lamp = Kit.Ball(parent, arm - Vector3.new(0, height * 0.12, 0), height * 0.1, GLOW, {
		Name = "Lantern",
		Material = Enum.Material.Neon,
	})
	if shines then
		light(lamp, 40)
	end
end

-- 10 parts. Returns the height of its platform.
local function house(parent: Instance, x: number, z: number, size: number, dice: Kit.Dice): number
	local ground = Land.HeightAt(x, z)
	local floor = math.max(ground, SURFACE) + dice.Range(2.6, 5) * size ^ 0.5
	local frame = CFrame.new(x, floor, z) * CFrame.Angles(0, dice.Range(0, math.pi * 2), dice.Range(-0.05, 0.05))
	for _, corner in
		{ Vector3.new(-2.2, 0, -2), Vector3.new(2.2, 0, 2), Vector3.new(-2.2, 0, 2), Vector3.new(2.2, 0, -2) }
	do
		local top = frame * (corner * size)
		local foot = Vector3.new(top.X + corner.X * 0.2, 0, top.Z + corner.Z * 0.2)
		Kit.Beam(
			parent,
			Vector3.new(foot.X, Land.HeightAt(foot.X, foot.Z) - 0.5, foot.Z),
			top,
			0.45 * size,
			TIMBER_DARK,
			WOOD
		)
	end
	Kit.Box(parent, frame, Vector3.new(6.4, 0.5, 5.6) * size, PLANK, WOOD)
	local tall = dice.Range(2.4, 3.6)
	Kit.Box(parent, frame * CFrame.new(0, tall / 2 * size, 0), Vector3.new(4, tall, 3.4) * size, dice.Pick(WALLS), {
		Shadow = true,
	})
	local thatch = dice.Pick(THATCH)
	for _, side in { -1, 1 } do
		Kit.Box(
			parent,
			frame * CFrame.new(0, (tall + 0.95) * size, side * 1.15 * size) * CFrame.Angles(side * 0.86, 0, 0),
			Vector3.new(5, 0.6, 3.7) * size,
			Kit.Shade(thatch, side * 0.05),
			{ Material = Enum.Material.Grass, Shadow = true }
		)
	end
	Kit.Box(parent, frame * CFrame.new(0, tall * 0.5 * size, 0), Vector3.new(1.2, 1.3, 3.6) * size, GLOW, LIT)
	return floor
end

-- Two planks that sag, a post at each end and a rope on one side. 5 parts.
local function walkway(parent: Instance, from: Vector3, to: Vector3)
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local side = Vector3.new(-flat.Z, 0, flat.X).Unit * 1.1
	local middle = (from + to) / 2 - Vector3.new(0, flat.Magnitude * 0.05, 0)
	local pieces: { { Vector3 } } = { { from, middle }, { middle, to } }
	for _, piece in pieces do
		local a, b = piece[1], piece[2]
		Kit.Box(parent, CFrame.lookAt((a + b) / 2, b), Vector3.new(2, 0.3, (b - a).Magnitude + 0.2), PLANK, WOOD)
		Kit.Beam(parent, a + side + Vector3.new(0, 2, 0), b + side + Vector3.new(0, 2, 0), 0.22, ROPE)
	end
	local ground = Vector3.new(middle.X, Land.HeightAt(middle.X, middle.Z) - 0.5, middle.Z)
	Kit.Beam(parent, ground + side, middle + side + Vector3.new(0, 2.2, 0), 0.4, TIMBER_DARK, WOOD)
end

-- Houses in a crooked line from one to the next. Each spot is { X, Z, size }.
function FenFolk.StiltVillage(parent: Instance, spots: { { number } }, dice: Kit.Dice)
	local last: Vector3? = nil
	for index, spot in spots do
		local x, z, size = spot[1], spot[2], spot[3]
		local floor = Vector3.new(x, house(parent, x, z, size, dice), z)
		if last then
			local way = (Vector3.new(floor.X - last.X, 0, floor.Z - last.Z)).Unit
			walkway(parent, last + way * 3.4, floor - way * 3 * size)
		end
		last = floor
		if index % 2 == 1 then
			FenFolk.Lantern(parent, floor + Vector3.new(2.6 * size, 0, 2.2 * size), 6 * size, dice, index == 3)
		end
	end
end

-- It sank to one side, together with the ground it stood on. 45 studs from the pool to the chimney.
function FenFolk.DrownedMill(folder: Instance, base: CFrame, dice: Kit.Dice)
	local at = base.Position
	local glass: Kit.Props = { Name = "Puddle", Material = Enum.Material.Glass, Transparency = 0.25 }
	for index, pool in { { 0, 0, 31 }, { 19, 12, 20 }, { -21, 9, 19 }, { 8, -20, 19 } } do
		local spot = base * CFrame.new(pool[1], 0, pool[2])
		Kit.Drum(folder, spot.Position + Vector3.new(0, -1 + index * 0.02, 0), pool[3], 1.6, rgb(112, 178, 192), glass)
	end
	local mill = base * CFrame.new(5, -5, 3) * CFrame.Angles(0, 0.45, 0) * CFrame.Angles(-0.06, 0, -0.19)
	local function box(x: number, y: number, z: number, size: Vector3, color: Color3, props: Kit.Props?, turn: CFrame?)
		return Kit.Box(folder, mill * CFrame.new(x, y, z) * (turn or CFrame.identity), size, color, props or WOOD)
	end
	-- Stone below, plaster and beams above
	box(0, 8, 0, Vector3.new(21, 18, 18), STONE, ROCK)
	box(-9.8, 9, -8.4, Vector3.new(3, 17, 3), STONE_DARK, ROCK)
	box(9.8, 9, -8.4, Vector3.new(3, 17, 3), STONE_DARK, ROCK)
	for index, spot in { { -5, 12 }, { 5.5, 9 }, { 1, 14.4 }, { -6, 7.5 } } do
		box(
			spot[1],
			spot[2],
			-9.1,
			Vector3.new(3.6, 1.8, 0.7),
			if index % 2 == 0 then STONE_DARK else rgb(186, 180, 162)
		)
	end
	box(-3, 16.6, -9.2, Vector3.new(12, 1.3, 1), MOSS, { Material = Enum.Material.Grass })
	box(0, 23.5, 0, Vector3.new(20, 13, 17), WALLS[1], { Collide = true, Shadow = true })
	for _, x in { -9.8, -3.2, 3.2, 9.8 } do
		box(x, 23.5, -8.5, Vector3.new(1.3, 13, 1), TIMBER_DARK)
	end
	box(0, 17.4, 0, Vector3.new(22, 1.6, 19), TIMBER, HEAVY)
	box(0, 30, 0, Vector3.new(21.6, 1.4, 18.6), TIMBER, HEAVY)
	box(-6.5, 23.6, -8.5, Vector3.new(7, 1.1, 0.8), TIMBER_DARK, WOOD, CFrame.Angles(0, 0, 0.9))
	-- Somebody left the light on
	local window = box(0, 24, -8.6, Vector3.new(4, 5, 0.8), GLOW, LIT)
	light(window, 50)
	box(0, 24, -9, Vector3.new(0.5, 5, 0.6), TIMBER_DARK)
	box(0, 24, -9, Vector3.new(4, 0.5, 0.6), TIMBER_DARK)
	box(0, 21, -9.6, Vector3.new(5, 0.7, 1.8), TIMBER)
	box(9.9, 24.4, 2, Vector3.new(0.8, 4, 3.2), GLOW, LIT)
	box(4.5, 7, -9.2, Vector3.new(5.4, 9, 0.8), rgb(196, 98, 76)) -- the door, half under water
	box(4.5, 12, -9.6, Vector3.new(6.6, 1, 1.8), TIMBER_DARK)
	-- Roof: gable, rafters where planks are gone, planks
	for _, z in { -1, 1 } do
		for step = 0, 2 do
			box(0, 32 + step * 3.2, z * 8, Vector3.new(16.5 - step * 6, 3.3, 0.9), TIMBER)
		end
	end
	Kit.Beam(folder, mill * Vector3.new(0, 42, -11), mill * Vector3.new(0, 42, 11), 1.3, TIMBER_DARK, WOOD)
	for _, side in { -1, 1 } do
		local slope = CFrame.new(side * 6.4, 36, 0) * CFrame.Angles(0, 0, side * -0.76)
		for index = 1, 5 do
			local z = -12 + index * 4
			if (side == -1 and index == 3) or (side == 1 and index == 4) then
				box(0, 0, 0, Vector3.new(17.6, 0.7, 0.9), TIMBER_DARK, WOOD, slope * CFrame.new(0, -0.4, z))
				continue
			end
			local short = if side == -1 and index == 2 then 11 else 18
			box(
				0,
				0,
				0,
				Vector3.new(short, 1, 4.1),
				Kit.Shade(rgb(196, 104, 78), dice.Range(-0.18, 0.12)),
				{ Material = Enum.Material.Wood, Shadow = true },
				slope
					* CFrame.new(side * (18 - short) / -2, dice.Range(0, 0.5), z)
					* CFrame.Angles(0, dice.Range(-0.05, 0.05), 0)
			)
		end
	end
	box(5, 41, 5, Vector3.new(4, 12, 4), STONE, ROCK)
	box(5, 47, 5, Vector3.new(5, 1.4, 5), STONE_DARK, ROCK, CFrame.Angles(0, 0, 0.1))
	-- The wheel, on its left side
	local hub = mill * CFrame.new(-14.5, 14.5, 0)
	local reach, sides = 13.5, 10
	FenPlants.Limb(folder, hub * Vector3.new(-3.6, 0, 0), hub * Vector3.new(6, 0, 0), 1.5, TIMBER_DARK, WOOD)
	for index = 1, sides do
		local turn = hub * CFrame.Angles(index * 2 * math.pi / sides + 0.2, 0, 0)
		local long = 2 * reach * math.tan(math.pi / sides) + 0.6
		for _, x in { -2.3, 2.3 } do
			Kit.Box(folder, turn * CFrame.new(x, reach, 0), Vector3.new(0.9, 1.8, long), TIMBER, WOOD)
		end
		Kit.Box(
			folder,
			turn * CFrame.new(0, reach + 0.6, long / 2),
			Vector3.new(5, 3.6, 0.7),
			if index % 4 == 1 then MOSS else PLANK,
			WOOD
		)
		if index <= sides / 2 then
			Kit.Box(folder, turn, Vector3.new(1, reach * 2, 1), TIMBER_DARK, WOOD)
		end
	end
	-- Planks that fell off, a barrel afloat, plants that moved in
	for index = 1, 4 do
		local spot = base * CFrame.new(18 + index * 2.2, 0.8, -19 + index * 5)
		Kit.Box(
			folder,
			spot * CFrame.Angles(0, index * 1.3, 0),
			Vector3.new(8, 0.5, 2.2),
			if index % 2 == 0 then PLANK else rgb(190, 104, 82),
			WOOD
		)
	end
	local barrel = base * CFrame.new(-9, 1, -24) * CFrame.Angles(0, 0.5, 0)
	FenPlants.Limb(folder, barrel * Vector3.new(-2.2, 0, 0), barrel * Vector3.new(2.2, 0.9, 0), 1.8, TIMBER, WOOD)
	FenPlants.Limb(folder, barrel * Vector3.new(-0.4, 0.4, 0), barrel * Vector3.new(0.4, 0.5, 0), 1.95, STONE_DARK)
	for _, spot in { { -30, -8 }, { 30, 14 }, { 2, -34 } } do
		FenPlants.Reeds(folder, (base * CFrame.new(spot[1], 0, spot[2])).Position, at.Y + 0.5, dice, 16)
	end
	FenPlants.Lilies(folder, (base * CFrame.new(-18, 0, -13)).Position, at.Y + 0.6, 4, dice)
	FenPlants.Lilies(folder, (base * CFrame.new(12, 0, -28)).Position, at.Y + 0.6, 3, dice)
	-- The wheel stopped, so the tiny people made it their fair: baskets to ride in, lanterns, flags and a queue
	local BRIGHT = { rgb(232, 96, 84), rgb(255, 204, 92), rgb(120, 176, 220), rgb(150, 206, 170), rgb(214, 170, 246) }
	local neon: Kit.Props = { Name = "Lantern", Material = Enum.Material.Neon }
	for index = 1, sides do
		local rim = (hub * CFrame.Angles(index * 2 * math.pi / sides + 0.2, 0, 0) * CFrame.new(0, reach + 1, 0)).Position
		if rim.Y > at.Y + 7 then
			Kit.Box(
				folder,
				CFrame.new(rim - Vector3.new(0, 3.4, 0)),
				Vector3.new(3.6, 2.6, 3.6),
				BRIGHT[1 + index % 5],
				WOOD
			)
			Kit.Ball(folder, rim - Vector3.new(0, 5.4, 0), 0.9, GLOW, neon)
		end
	end
	local chimney, far = mill * Vector3.new(5, 47, 5), (base * CFrame.new(-34, 30, -30)).Position
	Kit.Beam(folder, chimney, far, 0.3, ROPE)
	for index = 1, 6 do
		local spot = chimney:Lerp(far, index / 7) - Vector3.new(0, 1.6, 0)
		Kit.Box(folder, CFrame.lookAt(spot, far), Vector3.new(0.3, 3, 2.4), BRIGHT[1 + index % 5])
	end
	-- Where one pays: a raft with a striped booth, and three who wait for their turn
	local raft = base * CFrame.new(-21, 0.9, -19) * CFrame.Angles(0, 0.5, 0)
	Kit.Box(folder, raft, Vector3.new(15, 1, 9), PLANK, WOOD)
	Kit.Box(folder, raft * CFrame.new(-4.5, 2.6, 0), Vector3.new(3.6, 4.4, 3.6), BRIGHT[1], WOOD)
	Kit.Disc(folder, raft * CFrame.new(-4.5, 5.4, 0), 3.4, 1.2, rgb(255, 244, 222), { Shadow = true })
	Kit.Ball(folder, (raft * CFrame.new(-4.5, 6.6, 0)).Position, 1, GLOW, neon)
	for index = 1, 3 do
		local who = raft * CFrame.new(-1.4 + index * 2.2, 1.4, dice.Range(-0.6, 0.6))
		Kit.Box(folder, who, Vector3.new(1.1, 1.8, 1.1), BRIGHT[2 + index])
		Kit.Ball(folder, (who * CFrame.new(0, 1.5, 0)).Position, 0.7, rgb(255, 222, 190))
	end
	-- Willows and moss have closed in around it
	FenPlants.Willow(folder, (base * CFrame.new(31, 0, 29)).Position, 46, dice)
	FenPlants.Willow(folder, (base * CFrame.new(46, 0, 6)).Position, 34, dice)
	FenPlants.Willow(folder, (base * CFrame.new(-36, 0, -32)).Position, 40, dice)
	for index, spot in { { -40, 20, 11 }, { -30, 32, 7 }, { 14, 40, 8 }, { 40, -22, 10 } } do
		local foot = (base * CFrame.new(spot[1], 0, spot[2])).Position
		local ground = Vector3.new(foot.X, Land.HeightAt(foot.X, foot.Z), foot.Z)
		Kit.Ball(folder, ground - Vector3.new(0, spot[3] * 0.4, 0), spot[3], Kit.Shade(MOSS, index * 0.04 - 0.08), {
			Name = "Hump",
			Material = Enum.Material.Grass,
			Shadow = true,
		})
	end
end

return table.freeze(FenFolk)
