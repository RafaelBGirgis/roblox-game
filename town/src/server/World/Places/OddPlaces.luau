--!strict
-- Discoveries that stand, sing, ring or glow. Every builder gets a frame on the ground whose front (-Z) looks
-- towards the meadow. Parts that change with the night are handed to `lights`.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)

-- What Discoveries.Animate looks after
export type Lights = {
	Fireflies: { BasePart }, -- seen at night only
	Swarm: { ParticleEmitter },
	Lamps: { BasePart }, -- the lighthouse; the lamp blinks
	Beacon: PointLight?,
}

local STONE: Kit.Props = { Material = Enum.Material.Slate, Collide = true, Shadow = true }
local ROCK: Kit.Props = { Material = Enum.Material.Slate }
local FUZZ: Kit.Props = { Material = Enum.Material.Grass }
local BARK: Kit.Props = { Material = Enum.Material.Wood, Shadow = true }
local GLOW: Kit.Props = { Material = Enum.Material.Neon }

local OddPlaces = {}

-- A choir of standing stones around a small conductor.
function OddPlaces.SingingStones(folder: Instance, base: CFrame)
	Kit.Disc(folder, base * CFrame.new(0, -1.7, 0), 24, 2, Palette.HillTop, FUZZ)
	Kit.Disc(folder, base * CFrame.new(0, -1.55, 0), 7, 2, Palette.Path, { Material = Enum.Material.Sand })
	local heights = { 9, 12, 15.5, 19, 16.5, 13, 10 }
	for index, height in heights do
		-- Half a ring, open towards the meadow, every singer looking at the conductor
		local angle = math.rad(-108 + (index - 1) * 36)
		local foot = base * CFrame.new(math.sin(angle) * 18, 0, math.cos(angle) * 18)
		local turn = CFrame.lookAt(foot.Position, base.Position) * CFrame.Angles(0, 0, math.sin(index * 2.3) * 0.09)
		local width = 5 + height * 0.1
		local tone = Palette.RuinDark:Lerp(Palette.RockHigh, (index % 3) / 3)
		Kit.Box(folder, turn * CFrame.new(0, height / 2 - 1, 0), Vector3.new(width, height + 2, 3.8), tone, STONE)
		Kit.Box(
			folder,
			turn * CFrame.new(0.3, height + 0.2, 0.1) * CFrame.Angles(0, 0, 0.08),
			Vector3.new(width * 0.9, 1.2, 4.2),
			Palette.Moss,
			FUZZ
		)
		-- Mouth wide open, eyes shut: this is a difficult bit
		local face = turn * CFrame.new(0, height * 0.66, -1.95)
		local mouth = 0.9 + (index % 3) * 0.35
		Kit.Disc(folder, face * CFrame.new(0, -2.2, 0.3) * CFrame.Angles(-math.pi / 2, 0, 0), mouth, 0.5, Palette.Ink)
		for _, side in { -1, 1 } do
			Kit.Box(
				folder,
				face * CFrame.new(side * 1.25, 0.6, 0) * CFrame.Angles(0, 0, side * -0.3),
				Vector3.new(1.4, 0.35, 0.3),
				Palette.Ink
			)
		end
		-- The band of its note
		Kit.Box(
			folder,
			turn * CFrame.new(0, 1.6, 0),
			Vector3.new(width + 0.25, 0.6, 4.05),
			Palette.Crystals[index % 2 + 1],
			GLOW
		)
	end
	local stand = base * CFrame.new(0, 0, -2)
	Kit.Disc(folder, stand * CFrame.new(0, -0.5, 0), 3.2, 1.6, Palette.Ruin, STONE)
	Kit.Box(folder, stand * CFrame.new(0, 3.6, 0), Vector3.new(2.6, 5, 2.2), Palette.Ruin, STONE)
	Kit.Box(folder, stand * CFrame.new(0, 6.3, 0), Vector3.new(2.8, 0.7, 2.4), Palette.Moss, FUZZ)
	for _, side in { -1, 1 } do
		local shoulder = (stand * CFrame.new(side * 1.2, 4.2, 0.4)).Position
		local hand = (stand * CFrame.new(side * 3.6, 6.6, 1.2)).Position
		Kit.Beam(folder, shoulder, hand, 0.7, Palette.Ruin, ROCK)
		if side == 1 then
			Kit.Beam(folder, hand, (stand * CFrame.new(5, 9.2, 2.6)).Position, 0.3, Palette.Fence)
		end
		Kit.Box(folder, stand * CFrame.new(side * 0.6, 4.8, 1.1), Vector3.new(0.4, 0.7, 0.2), Palette.Ink)
	end
end

-- Lies on the bed of the lake. A buoy above it shows where to dive.
function OddPlaces.SunkenBell(folder: Instance, base: CFrame, waterLevel: number)
	local bell = base * CFrame.new(0, -1.2, 0) * CFrame.Angles(0.12, 0.5, 0.3)
	local metal: Kit.Props = { Material = Enum.Material.Metal, Collide = true, Shadow = true }
	local body = 6.6
	Kit.Disc(folder, bell, 8.7, 1.5, Kit.Shade(Palette.Bronze, 0.2), metal)
	Kit.Disc(folder, bell * CFrame.new(0, 1.4, 0), 7.5, 2, Palette.Bronze, metal)
	Kit.Disc(folder, bell * CFrame.new(0, 3.3, 0), body, 6.9, Palette.Bronze, metal)
	local height = 10.1
	Kit.Ball(folder, (bell * CFrame.new(0, height, 0)).Position, body, Palette.Bronze, metal)
	height += body - 0.4
	-- Crown the rope went through
	for _, side in { -1, 1 } do
		Kit.Box(
			folder,
			bell * CFrame.new(side * 1.6, height + 1.2, 0),
			Vector3.new(0.9, 2.6, 1.2),
			Palette.Bronze,
			metal
		)
	end
	Kit.Box(folder, bell * CFrame.new(0, height + 2.7, 0), Vector3.new(4.2, 1, 1.4), Palette.Bronze, metal)
	Kit.Disc(folder, bell * CFrame.new(0, 9.2, 0), 6.85, 0.9, Palette.Verdigris, { Material = Enum.Material.Metal })
	for patch = 1, 5 do
		local turn = bell * CFrame.Angles(0, patch * 1.3, 0)
		Kit.Box(
			folder,
			turn * CFrame.new(0, 2 + patch * 1.6, -6.2) * CFrame.Angles(0.1, 0, patch),
			Vector3.new(2.6, 2.2, 1.4),
			Palette.Verdigris,
			{ Material = Enum.Material.Metal }
		)
	end
	-- The beam it hung from
	for _, side in { -1, 1 } do
		Kit.Beam(
			folder,
			(base * CFrame.new(side * 10, 0.4, 9)).Position,
			(base * CFrame.new(side * 7 + 4, 5, 13)).Position,
			1.6,
			Palette.DeadWood,
			BARK
		)
	end
	Kit.Beam(
		folder,
		(base * CFrame.new(-13, 3, 11)).Position,
		(base * CFrame.new(14, 6.4, 13)).Position,
		1.9,
		Palette.DeadWood,
		BARK
	)
	-- Weeds and coral around it, shining a little so that the place can be seen from the shallows
	for index = 1, 9 do
		local angle = index * 0.72
		local foot = base * CFrame.new(math.cos(angle) * 14, 0, math.sin(angle) * 14)
		if index % 3 == 0 then
			local color = Palette.Elders[index // 3]
			Kit.Beam(folder, foot.Position, (foot * CFrame.new(0.4, 5, 0)).Position, 1, color, GLOW)
			Kit.Beam(
				folder,
				(foot * CFrame.new(0, 2, 0)).Position,
				(foot * CFrame.new(2.4, 5, 1)).Position,
				0.8,
				color,
				GLOW
			)
		else
			local bend = foot * CFrame.new(math.sin(index) * 1.6, 5, 0.6)
			Kit.Beam(folder, foot.Position, bend.Position, 0.9, Palette.Pine[2], FUZZ)
			Kit.Beam(
				folder,
				bend.Position,
				(bend * CFrame.new(-1.6, 5 + index % 4, 0)).Position,
				0.7,
				Palette.Leaves[2],
				FUZZ
			)
		end
	end
	-- A fish who has been waiting for somebody to ring
	local fish = base * CFrame.new(-13, 13, -8) * CFrame.Angles(0, 0.6, 0)
	Kit.Ball(folder, fish.Position, 1.7, Palette.Elders[1])
	Kit.Box(
		folder,
		fish * CFrame.new(0, 0, 2.1) * CFrame.Angles(math.pi / 4, 0, 0),
		Vector3.new(0.4, 2, 2),
		Palette.Roof
	)
	for _, side in { -1, 1 } do
		Kit.Ball(folder, (fish * CFrame.new(side * 1.1, 0.5, -1)).Position, 0.4, Palette.Ink)
	end

	local top = CFrame.new(base.Position.X, waterLevel, base.Position.Z)
	Kit.Disc(folder, top * CFrame.new(0, -1, 0), 2.6, 1.8, Palette.Rim[1])
	Kit.Disc(folder, top * CFrame.new(0, 0.8, 0), 2, 1.4, Palette.Rim[2])
	for index = 0, 2 do
		local angle = index * 2.1
		Kit.Beam(
			folder,
			(top * CFrame.new(math.cos(angle) * 1.6, 2, math.sin(angle) * 1.6)).Position,
			(top * CFrame.new(0, 7, 0)).Position,
			0.35,
			Palette.Fence
		)
	end
	Kit.Disc(folder, top * CFrame.new(0, 3.4, 0), 1.1, 1.6, Palette.Bronze, { Material = Enum.Material.Metal })
	Kit.Ball(folder, (top * CFrame.new(0, 7.2, 0)).Position, 0.7, Palette.Glow, GLOW)
	Kit.Beam(
		folder,
		(top * CFrame.new(0, -1, 0)).Position,
		(bell * CFrame.new(0, height + 3, 0)).Position,
		0.3,
		Palette.Lace
	)
end

function OddPlaces.Lighthouse(folder: Instance, base: CFrame, lights: Lights)
	-- A knoll of rock, so that a tower a giant could trip over can still be seen from the road
	Kit.Disc(folder, base * CFrame.new(0, -1, 0), 10, 2, Palette.Rock, STONE)
	Kit.Disc(folder, base * CFrame.new(0.5, 1, 0.3), 7.6, 1.2, Palette.RockWarm, STONE)
	for index = 1, 6 do
		local turn = base * CFrame.Angles(0, index * 1.05, 0) * CFrame.new(0, 0.3, -10)
		Kit.Box(
			folder,
			turn * CFrame.Angles(index, index * 2, 0.4),
			Vector3.new(3.4, 2.4 + index % 3, 3),
			Kit.Shade(Palette.Rock, (index % 3) * 0.06),
			ROCK
		)
	end
	local foot = base * CFrame.new(1.4, 2.2, 1)
	for band = 0, 4 do
		Kit.Disc(
			folder,
			foot * CFrame.new(0, band * 2.1, 0),
			2.5 - band * 0.24,
			2.1,
			if band % 2 == 0 then Palette.Snow else Palette.Rim[1],
			{ Shadow = true, Collide = true }
		)
	end
	Kit.Disc(folder, foot * CFrame.new(0, 10.5, 0), 2.3, 0.4, Palette.Ink)
	for post = 0, 5 do
		local angle = post * math.pi / 3
		Kit.Box(
			folder,
			foot * CFrame.new(math.cos(angle) * 2, 11.3, math.sin(angle) * 2),
			Vector3.new(0.18, 1.2, 0.18),
			Palette.Snow
		)
	end
	local lamp = Kit.Disc(folder, foot * CFrame.new(0, 10.9, 0), 1.1, 2.1, Palette.Glow, {
		Name = "Lamp",
		Material = Enum.Material.Neon,
	})
	Kit.Disc(folder, foot * CFrame.new(0, 13, 0), 1.9, 0.6, Palette.Rim[1])
	Kit.Disc(folder, foot * CFrame.new(0, 13.6, 0), 1.2, 0.7, Palette.Rim[1])
	Kit.Ball(folder, (foot * CFrame.new(0, 14.6, 0)).Position, 0.5, Palette.Bronze)
	table.insert(lights.Lamps, lamp)
	local light = Instance.new("PointLight")
	light.Color = Palette.Glow
	light.Range = 60
	light.Brightness = 2
	light.Parent = lamp
	lights.Beacon = light
	for window = 0, 1 do
		Kit.Box(
			folder,
			foot * CFrame.new(0, 4.4 + window * 3.2, -2.1 + window * 0.3),
			Vector3.new(0.6, 0.9, 0.3),
			Palette.Glow,
			GLOW
		)
	end
	-- The keeper's cottage, its path of light stones, and the keeper, waving
	local home = base * CFrame.new(-4.4, 2.2, -1) * CFrame.Angles(0, 0.35, 0)
	Kit.Box(folder, home * CFrame.new(0, 1.2, 0), Vector3.new(4, 2.4, 3), Palette.Fence, { Shadow = true })
	for _, side in { -1, 1 } do
		Kit.Box(
			folder,
			home * CFrame.new(0, 2.95, side * 0.95) * CFrame.Angles(side * 0.7, 0, 0),
			Vector3.new(4.6, 0.35, 2.7),
			Palette.China[2]
		)
	end
	Kit.Box(folder, home * CFrame.new(1.2, 3.8, 0.4), Vector3.new(0.7, 1.6, 0.7), Palette.Roof)
	Kit.Box(folder, home * CFrame.new(0.7, 0.8, -1.5), Vector3.new(0.9, 1.6, 0.2), Palette.Trunk)
	Kit.Box(folder, home * CFrame.new(-0.9, 1.3, -1.5), Vector3.new(0.8, 0.8, 0.2), Palette.Glow, GLOW)
	local keeper = foot * CFrame.new(0, 10.9, -1.7)
	Kit.Box(folder, keeper * CFrame.new(0, 0.45, 0), Vector3.new(0.5, 0.9, 0.4), Palette.HatBand)
	Kit.Ball(folder, (keeper * CFrame.new(0, 1.2, 0)).Position, 0.33, Palette.Lace)
	Kit.Beam(
		folder,
		(keeper * CFrame.new(0.2, 0.7, 0)).Position,
		(keeper * CFrame.new(0.8, 1.5, 0)).Position,
		0.16,
		Palette.HatBand
	)
end

-- He lies on his back where he fell, still looking at his feet, which stayed on the pedestal.
function OddPlaces.FallenGiant(folder: Instance, base: CFrame, dice: Kit.Dice)
	local stone, dark = Palette.Marble, Palette.MarbleDark
	-- Along +Z lies his head; the feet stand near the front
	local pedestal = base * CFrame.new(10, 0, -17) * CFrame.Angles(0, 0.25, 0)
	Kit.Box(folder, pedestal * CFrame.new(0, 1, 0), Vector3.new(17, 3, 13), dark, STONE)
	Kit.Box(folder, pedestal * CFrame.new(0, 3.4, 0), Vector3.new(14.5, 2, 10.5), stone, STONE)
	Kit.Box(
		folder,
		pedestal * CFrame.new(0, 3.4, -5.4),
		Vector3.new(7, 1.2, 0.4),
		Palette.Bronze,
		{ Material = Enum.Material.Metal }
	)
	for _, side in { -1, 1 } do
		Kit.Box(folder, pedestal * CFrame.new(side * 3.6, 5.5, -0.8), Vector3.new(4.6, 2.6, 7), stone, STONE)
		Kit.Box(
			folder,
			pedestal * CFrame.new(side * 3.6, 7.6 + side * 0.6, 1.4) * CFrame.Angles(0.2, 0, side * 0.12),
			Vector3.new(4, 3.4 + side, 3.8),
			dark,
			STONE
		)
	end
	-- Chest and shoulders, sunk to the armpits
	local chest = base * CFrame.new(-3, 0, 7) * CFrame.Angles(0, -0.2, 0) * CFrame.Angles(-0.2, 0, 0.1)
	Kit.Box(folder, chest * CFrame.new(0, 1, 0), Vector3.new(17, 7, 13), stone, STONE)
	Kit.Box(folder, chest * CFrame.new(0, 1.2, -8.5), Vector3.new(14, 5, 5), dark, STONE)
	-- Head, propped up on the ground behind him, so that the face can be seen from the front
	local head = base * CFrame.new(-5, 10, 18) * CFrame.Angles(0, -0.2, 0) * CFrame.Angles(0.34, 0, 0.12)
	local function lump(x: number, y: number, z: number, size: Vector3, color: Color3, turn: number?, props: Kit.Props?)
		Kit.Box(folder, head * CFrame.new(x, y, z) * CFrame.Angles(0, 0, turn or 0), size, color, props or ROCK)
	end
	lump(0, -0.5, 0, Vector3.new(15, 16.5, 13), stone, 0, STONE)
	-- Curls, a band around them, and moss on top
	lump(0, 7.8, 1, Vector3.new(16.6, 4, 14.6), dark, 0, STONE)
	lump(0, 1.8, 6, Vector3.new(16.6, 12, 5), dark, 0, STONE)
	lump(0, 5.9, 0.6, Vector3.new(17, 1, 15.2), Palette.Bronze)
	lump(2, 10.1, 1, Vector3.new(11, 1, 12), Palette.Moss, 0, FUZZ)
	lump(0, 0, -7.4, Vector3.new(2.8, 5, 2.8), stone, 0, STONE)
	for _, side in { -1, 1 } do
		lump(side * 3.8, 1.7, -6.5, Vector3.new(3.4, 1.9, 0.6), Palette.Ink)
		lump(side * 3.8, 2.6, -6.7, Vector3.new(3.9, 1, 1), stone)
		lump(side * 3.9, 4.4, -6.8, Vector3.new(4.4, 1.1, 1.2), dark, side * -0.14)
		lump(side * 1.9, -4.6, -6.5, Vector3.new(4, 0.8, 0.8), Palette.Ink, side * 0.3)
		lump(side * 8, 0.4, 0.4, Vector3.new(1.8, 4.2, 3.2), dark)
	end
	-- What is left of the town on his chest
	local town = chest * CFrame.new(0, 4.5, 0)
	Kit.Box(folder, town * CFrame.new(-1, 0.1, 0.6), Vector3.new(13, 0.7, 9), Palette.Moss, FUZZ)
	for index, spot in { Vector2.new(-6, 0.6), Vector2.new(-3.4, -2.6), Vector2.new(5, -1.4) } do
		local house = town * CFrame.new(spot.X, 0.4, spot.Y) * CFrame.Angles(0, index, 0)
		local tall = dice.Range(1.3, 2.2)
		Kit.Box(folder, house * CFrame.new(0, tall / 2, 0), Vector3.new(2.4, tall, 2.2), Palette.Ruin, ROCK)
		Kit.Box(folder, house * CFrame.new(0.9, tall, 0), Vector3.new(0.6, 1.4, 2.2), Palette.Ruin, ROCK)
		if index ~= 2 then
			Kit.Box(
				folder,
				house * CFrame.new(-0.3, tall + 0.5, 0) * CFrame.Angles(0, 0, 0.6),
				Vector3.new(2.4, 0.3, 2.6),
				Palette.Roof
			)
		end
	end
	-- One hand still reaches up out of the grass, as if he had a question
	local hand = base * CFrame.new(-18, 0, -5) * CFrame.Angles(0, -0.35, 0) * CFrame.Angles(0.08, 0, 0.14)
	Kit.Box(folder, hand * CFrame.new(0, 2, 0), Vector3.new(5.4, 7, 4.4), dark, STONE)
	Kit.Box(folder, hand * CFrame.new(0, 8.4, 0), Vector3.new(8.4, 7, 3.2), stone, STONE)
	for finger = -1, 2 do
		local bend = finger - 0.5
		local root = hand * CFrame.new(bend * 2.15, 11.6, 0) * CFrame.Angles(0, 0, bend * -0.1)
		local long = 4.6 - math.abs(bend) * 0.7
		Kit.Box(folder, root * CFrame.new(0, long / 2, 0), Vector3.new(1.75, long, 2.4), stone, ROCK)
		Kit.Box(
			folder,
			root * CFrame.new(0, long, 0) * CFrame.Angles(-0.5, 0, 0) * CFrame.new(0, 1.1, 0),
			Vector3.new(1.65, 2.8, 2.2),
			dark,
			ROCK
		)
	end
	local thumb = hand * CFrame.new(4.4, 7.4, 0) * CFrame.Angles(0, 0, -0.8)
	Kit.Box(folder, thumb * CFrame.new(0, 2, 0), Vector3.new(2.2, 6, 2.6), dark, ROCK)
	-- Flowers on its tip
	for index = 1, 5 do
		local tip = thumb * CFrame.new(math.cos(index * 1.3) * 0.7, 4.9, math.sin(index * 1.3) * 0.8)
		Kit.Beam(folder, tip.Position, tip.Position + Vector3.new(0, 1.2 + index * 0.15, 0), 0.18, Palette.Leaves[1])
		Kit.Ball(folder, tip.Position + Vector3.new(0, 1.3 + index * 0.15, 0), 0.75, Palette.Flowers[index])
	end
end

function OddPlaces.FireflyHollow(folder: Instance, base: CFrame, dice: Kit.Dice, lights: Lights)
	Kit.Disc(folder, base * CFrame.new(0, -1.7, 0), 25, 2, Kit.Shade(Palette.Litter, -0.3), {
		Material = Enum.Material.LeafyGrass,
	})
	Kit.Disc(folder, base * CFrame.new(0, -1.55, 0), 12, 2, Kit.Shade(Palette.Valley, -0.35), FUZZ)
	-- Old trees lean in from all sides, except from the meadow's
	for tree = 1, 5 do
		local turn = base * CFrame.Angles(0, math.pi + (tree - 3) * 0.95, 0)
		local function at(sideways: number, y: number, out: number): Vector3
			return (turn * CFrame.new(sideways, y, -out)).Position
		end
		local tall = 19 + (tree % 2) * 4
		Kit.Beam(folder, at(0, -0.5, 22), at(1, tall * 0.5, 23), 3, Palette.DeadWood, {
			Material = Enum.Material.Wood,
			Collide = true,
			Shadow = true,
		})
		Kit.Beam(folder, at(1, tall * 0.48, 23), at(0, tall * 0.85, 18), 2.2, Palette.DeadWood, BARK)
		Kit.Beam(folder, at(0, tall * 0.83, 18.6), at(-1, tall, 11), 1.5, Palette.DeadWood, BARK)
		Kit.Beam(folder, at(1, tall * 0.55, 22.6), at(6, tall * 0.8, 21), 1.1, Palette.DeadWood, BARK)
		Kit.Ball(folder, at(1, tall, 19), 5.2, Kit.Shade(Palette.Pine[tree % 2 + 1], -0.12), {
			Material = Enum.Material.Grass,
			Shadow = true,
		})
		Kit.Ball(folder, at(5.4, tall * 0.84, 21), 3.4, Kit.Shade(Palette.Pine[2], -0.05), FUZZ)
		-- A strand of leaves with a glowing bud
		local strand = at(-1, tall, 11.4)
		local length = dice.Range(5, 8)
		Kit.Beam(folder, strand, strand - Vector3.new(0, length, 0), 0.3, Palette.Leaves[3])
		table.insert(
			lights.Fireflies,
			Kit.Ball(
				folder,
				strand - Vector3.new(0, length, 0),
				0.9,
				Palette.Firefly,
				{ Name = "Firefly", Material = Enum.Material.Neon }
			)
		)
	end
	-- The jar. A tiny ladder leans on it.
	local jar = base * CFrame.new(0, 0.4, 0)
	Kit.Disc(folder, jar * CFrame.new(0, -0.6, 0), 5.4, 1.4, Palette.Trunk, {
		Material = Enum.Material.Wood,
		Collide = true,
	})
	Kit.Disc(folder, jar * CFrame.new(0, 0.8, 0), 3.9, 7.4, Palette.Puddle:Lerp(Palette.Snow, 0.5), {
		Name = "Jar",
		Material = Enum.Material.Glass,
		Transparency = 0.65,
		Collide = true,
	})
	Kit.Disc(folder, jar * CFrame.new(0, 8.2, 0), 3, 0.9, Palette.Lace)
	Kit.Disc(folder, jar * CFrame.new(0, 9.1, 0), 3.4, 1.2, Palette.Bronze, { Material = Enum.Material.Metal })
	Kit.Disc(folder, jar * CFrame.new(0, 0.8, 0), 3.6, 0.8, Palette.Moss, FUZZ)
	local mayor = Kit.Ball(folder, (jar * CFrame.new(0.4, 4.6, 0)).Position, 1.2, Palette.Firefly, {
		Name = "Mayor",
		Material = Enum.Material.Neon,
	})
	local light = Instance.new("PointLight")
	light.Color = Palette.Firefly
	light.Range = 34
	light.Brightness = 1.6
	light.Parent = mayor
	for _, side in { -1, 1 } do
		Kit.Beam(
			folder,
			(jar * CFrame.new(side * 0.6, 0.6, -6.2)).Position,
			(jar * CFrame.new(side * 0.6, 8.6, -4)).Position,
			0.25,
			Palette.Fence
		)
	end
	for rung = 1, 5 do
		Kit.Box(
			folder,
			jar * CFrame.new(0, 0.6 + rung * 1.4, -6.2 + rung * 0.385),
			Vector3.new(1.3, 0.2, 0.2),
			Palette.Fence
		)
	end
	for index = 1, 7 do
		local angle = index * 0.9
		local foot = base
			* CFrame.new(math.cos(angle) * (13 + index % 3 * 2), 0.3, math.sin(angle) * (13 + index % 3 * 2))
		local height = dice.Range(2, 4.5)
		Kit.Disc(folder, foot, height * 0.13, height, Palette.Lace)
		Kit.Disc(
			folder,
			foot * CFrame.new(0, height * 0.85, 0),
			height * 0.5,
			height * 0.25,
			Palette.Mushroom[index % 2 + 1],
			GLOW
		)
	end
	for _ = 1, 12 do
		local angle, distance = dice.Range(0, math.pi * 2), dice.Range(7, 20)
		table.insert(
			lights.Fireflies,
			Kit.Ball(
				folder,
				(base * CFrame.new(math.cos(angle) * distance, dice.Range(3, 13), math.sin(angle) * distance)).Position,
				dice.Range(0.35, 0.6),
				Palette.Firefly,
				{ Name = "Firefly", Material = Enum.Material.Neon }
			)
		)
	end
	local source =
		Kit.Box(folder, base * CFrame.new(0, 7, 0), Vector3.new(40, 10, 40), Palette.Firefly, { Transparency = 1 })
	local swarm = Instance.new("ParticleEmitter")
	swarm.Name = "Swarm"
	swarm.Texture = "rbxasset://textures/particles/sparkles_main.dds" -- ships with Roblox
	swarm.Rate = 14
	swarm.Lifetime = NumberRange.new(3, 6)
	swarm.Speed = NumberRange.new(1, 3)
	swarm.SpreadAngle = Vector2.new(180, 180)
	swarm.Size = NumberSequence.new(0.8)
	swarm.LightEmission = 1
	swarm.LightInfluence = 0
	swarm.Color = ColorSequence.new(Palette.Firefly, Palette.Firefly)
	swarm.Enabled = false
	swarm.Parent = source
	table.insert(lights.Swarm, swarm)
end

return table.freeze(OddPlaces)
