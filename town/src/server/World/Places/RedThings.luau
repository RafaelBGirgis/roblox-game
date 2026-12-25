--!strict
-- What stands on the Red Steps: pillars of layered rock, arches, doorways in the cliffs, cacti, cooking places, a bridge.
local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local RedCraft = require(script.Parent.RedCraft)

local rgb = Color3.fromRGB

local RedThings = {}

local Colors = {
	-- From the ground up, as the layers lie in every rock here
	Layers = {
		rgb(176, 88, 62),
		rgb(206, 116, 76),
		rgb(228, 150, 100),
		rgb(190, 98, 70),
		rgb(222, 134, 86),
		rgb(240, 178, 126),
		rgb(198, 106, 72),
	},
	Dark = rgb(116, 58, 50),
	Carved = rgb(236, 176, 126),
	Hollow = rgb(70, 38, 42),
	Warm = rgb(255, 190, 92),
	Ember = rgb(255, 112, 48),
	Cactus = { rgb(84, 150, 92), rgb(104, 168, 96), rgb(72, 136, 100) },
	Flowers = { rgb(255, 104, 150), rgb(255, 210, 82), rgb(255, 240, 232), rgb(246, 96, 84) },
	Dead = rgb(150, 122, 104),
	Wood = rgb(140, 92, 60),
	Rope = rgb(226, 204, 160),
	Pot = rgb(92, 74, 82),
	Clay = rgb(204, 112, 74),
	Cloth = { rgb(66, 168, 170), rgb(248, 196, 84), rgb(236, 92, 84), rgb(250, 238, 216), rgb(140, 104, 184) },
	Smoke = rgb(244, 236, 230),
}
RedThings.Colors = table.freeze(Colors)

local ROCK: Kit.Props = { Name = "Rock", Material = Enum.Material.Sandstone, Collide = true, Shadow = true }
local STONE: Kit.Props = { Name = "Stone", Material = Enum.Material.Sandstone }
local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local SMOOTH: Kit.Props = { Shadow = true }

local function layer(index: number): Color3
	return Colors.Layers[(index - 1) % #Colors.Layers + 1]
end

-- One lump of layered rock, wider at the foot; `waist` is how thin it gets below the top. Returns its top.
function RedThings.Pillar(
	folder: Instance,
	foot: Vector3,
	height: number,
	radius: number,
	pieces: number,
	waist: number,
	dice: Kit.Dice
): Vector3
	local first = math.floor(dice.Range(1, 7))
	local lean = Vector3.new(dice.Range(-0.05, 0.05), 0, dice.Range(-0.05, 0.05)) * height
	-- Down to the lowest ground under it, so that its foot never shows over a slope
	local low = foot.Y
	for step = 0, 5 do
		local angle = step * math.pi / 3
		low = math.min(low, Field.At(foot.X + math.cos(angle) * radius, foot.Z + math.sin(angle) * radius).Y)
	end
	local deep = math.min(foot.Y - low, height * 0.5) + 5
	local y = -deep
	for index = 1, pieces do
		local share = (index - 0.5) / pieces
		local tall = (height + deep) / pieces
		local round = 1 - (1 - waist) * math.sin(share * math.pi * 0.85) - share * 0.12
		local wide = radius * round * dice.Range(0.93, 1.09)
		local at = foot + lean * share + Vector3.new(0, y, 0)
		Kit.Disc(
			folder,
			CFrame.new(at) * CFrame.Angles(dice.Range(-0.04, 0.04), 0, dice.Range(-0.04, 0.04)),
			wide,
			tall + 1.2,
			layer(first + index),
			ROCK
		)
		y += tall
	end
	return foot + lean + Vector3.new(0, height, 0)
end

-- A boulder that only just stays up there
function RedThings.Balanced(folder: Instance, top: Vector3, size: number, dice: Kit.Dice)
	local turn = CFrame.new(top + Vector3.new(0, size * 0.38, 0))
		* CFrame.Angles(dice.Range(-0.1, 0.1), dice.Range(0, 3), dice.Range(0.08, 0.17))
	Kit.Box(folder, turn, Vector3.new(size * 1.25, size * 0.4, size), layer(5), ROCK)
	Kit.Box(
		folder,
		turn * CFrame.new(size * 0.04, size * 0.33, 0) * CFrame.Angles(0, 0.35, 0),
		Vector3.new(size * 1.05, size * 0.34, size * 0.95),
		layer(1),
		ROCK
	)
	Kit.Box(
		folder,
		turn * CFrame.new(-size * 0.06, -size * 0.29, 0) * CFrame.Angles(0, 0.5, 0),
		Vector3.new(size * 0.8, size * 0.24, size * 0.74),
		layer(4),
		ROCK
	)
	Kit.Box(
		folder,
		turn * CFrame.new(size * 0.06, size * 0.56, 0) * CFrame.Angles(0, 0.1, 0.05),
		Vector3.new(size * 0.7, size * 0.18, size * 0.66),
		layer(6),
		ROCK
	)
end

-- An arch along the frame's X. The opening is `wide` across and `high` up to its crown.
function RedThings.Arch(folder: Instance, base: CFrame, wide: number, high: number, thick: number, dice: Kit.Dice)
	local spring = high - wide / 2
	for _, side in { -1, 1 } do
		-- Each leg goes down to the lowest ground under it, so that none hangs over a slope
		local reach = wide / 2 + thick * 0.72
		local low = 0
		for _, step in { { 0, 0 }, { thick, 0 }, { -thick, 0 }, { 0, thick }, { 0, -thick } } do
			local under = (base * CFrame.new(side * reach + step[1], 0, step[2])).Position
			low = math.min(low, Field.At(under.X, under.Z).Y - base.Position.Y)
		end
		local deep = 6 - low
		local pieces = math.max(2, math.floor((spring + deep) / (thick * 0.8)))
		for index = 1, pieces do
			local tall = (spring + deep) / pieces
			local grow = 1.45 - index / pieces * 0.4 + dice.Range(-0.05, 0.05)
			Kit.Box(
				folder,
				base
					* CFrame.new(side * (wide / 2 + thick * grow / 2), -deep + tall * (index - 0.5), 0)
					* CFrame.Angles(0, dice.Range(-0.08, 0.08), 0),
				Vector3.new(thick * grow, tall + 1, thick * (grow + 0.15)),
				layer(index),
				ROCK
			)
		end
	end
	local stones = 9
	for index = 1, stones do
		local angle = math.pi * (index - 0.5) / stones
		local deep = thick * dice.Range(0.95, 1.2)
		local out = wide / 2 + deep / 2
		Kit.Box(
			folder,
			base
				* CFrame.new(math.cos(angle) * out, spring + math.sin(angle) * out, 0)
				* CFrame.Angles(0, 0, angle)
				* CFrame.Angles(dice.Range(-0.05, 0.05), 0, 0),
			Vector3.new(deep, math.pi * (wide / 2 + deep) / stones + 0.6, thick * dice.Range(0.95, 1.2)),
			layer(3 + math.floor(math.abs(index - 5) + 0.5)),
			ROCK
		)
	end
end

function RedThings.Cactus(folder: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local color = dice.Pick(Colors.Cactus)
	local thick = height * 0.085
	local base = CFrame.new(foot) * CFrame.Angles(dice.Range(-0.04, 0.04), dice.Range(0, 6), dice.Range(-0.04, 0.04))
	local props: Kit.Props = { Name = "Cactus", Shadow = true }
	Kit.Disc(folder, base * CFrame.new(0, -1.5, 0), thick, height + 1.5, color, props)
	Kit.Ball(folder, (base * CFrame.new(0, height, 0)).Position, thick, Kit.Shade(color, 0.08), props)
	local arms = if height > 20 then 2 else 1
	for index = 1, arms do
		local side = if index == 1 then 1 else -1
		local y, out = height * dice.Range(0.34, 0.56), height * dice.Range(0.2, 0.27)
		local tall = height * dice.Range(0.24, 0.36)
		Kit.Beam(
			folder,
			(base * CFrame.new(0, y, 0)).Position,
			(base * CFrame.new(side * (out + thick * 0.6), y, 0)).Position,
			thick * 1.3,
			color,
			props
		)
		Kit.Disc(folder, base * CFrame.new(side * out, y, 0), thick * 0.78, tall, color, props)
		Kit.Ball(
			folder,
			(base * CFrame.new(side * out, y + tall, 0)).Position,
			thick * 0.9,
			dice.Pick(Colors.Flowers),
			{ Name = "Flower" }
		)
	end
end

-- Round ones, close to the ground, with a flower on top
function RedThings.BallCactus(folder: Instance, foot: Vector3, size: number, dice: Kit.Dice)
	Kit.Ball(folder, foot + Vector3.new(0, size * 0.6, 0), size, dice.Pick(Colors.Cactus), { Name = "Cactus" })
	Kit.Ball(
		folder,
		foot + Vector3.new(size * 0.15, size * 1.56, 0),
		size * 0.32,
		dice.Pick(Colors.Flowers),
		{ Name = "Flower" }
	)
end

function RedThings.DeadTree(folder: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local turn = dice.Range(0, 6)
	local function out(angle: number, far: number, y: number): Vector3
		return foot
			+ Vector3.new(math.cos(turn + angle) * far * height, y * height, math.sin(turn + angle) * far * height)
	end
	local fork = out(0, 0.1, 0.45)
	Kit.Beam(folder, foot - Vector3.new(0, 1.5, 0), fork, height * 0.1, Colors.Dead, WOOD)
	Kit.Beam(folder, fork, out(0.4, 0.3, 0.86), height * 0.066, Colors.Dead, WOOD)
	Kit.Beam(folder, fork, out(3.3, 0.24, 1), height * 0.06, Kit.Shade(Colors.Dead, 0.1), WOOD)
	Kit.Beam(folder, out(0, 0.06, 0.3), out(1.9, 0.27, 0.55), height * 0.045, Colors.Dead, WOOD)
end

-- A doorway carved in a cliff. `frame` stands at the cliff's foot and its -Z looks away from the rock.
function RedThings.Doorway(folder: Instance, frame: CFrame, height: number, dice: Kit.Dice)
	local wide = height * 0.8
	local function box(x: number, y: number, z: number, size: Vector3, color: Color3, props: Kit.Props?)
		Kit.Box(folder, frame * CFrame.new(x * height, y * height, z * height), size * height, color, props)
	end
	box(0, 0.42, 0.4, Vector3.new(0.9, 1.24, 0.9), layer(5), ROCK)
	box(0, 0.36, -0.06, Vector3.new(0.34, 0.76, 0.06), Colors.Hollow)
	for _, side in { -1, 1 } do
		box(side * 0.26, 0.38, -0.1, Vector3.new(0.13, 0.8, 0.13), Colors.Carved, STONE)
		box(side * 0.36, 0.62, -0.06, Vector3.new(0.1, 0.17, 0.03), Colors.Warm, {
			Name = "Window",
			Material = Enum.Material.Neon,
		})
	end
	box(0, 0.83, -0.1, Vector3.new(0.86, 0.12, 0.22), Colors.Carved, STONE)
	box(0, 0.94, -0.06, Vector3.new(0.6, 0.12, 0.18), Colors.Carved, STONE)
	box(0, 1.05, -0.04, Vector3.new(0.28, 0.12, 0.14), Colors.Carved, STONE)
	box(0, 0.66, -0.12, Vector3.new(0.12, 0.12, 0.06), Colors.Warm, { Name = "Lamp", Material = Enum.Material.Neon })
	for step = 0, 2 do
		box(
			0,
			-0.03 - step * 0.05,
			-0.22 - step * 0.13,
			Vector3.new(0.6 + step * 0.14, 0.1, 0.16),
			Colors.Carved,
			STONE
		)
	end
	Kit.Box(
		folder,
		frame * CFrame.new(wide * 0.75, height * 0.5, -height * 0.12) * CFrame.Angles(0.1, 0, 0),
		Vector3.new(height * 0.16, height * 0.42, 0.4),
		dice.Pick(Colors.Cloth)
	)
end

-- Steps that go up a cliff in one flight, with a rail of lamps. Tiny people only.
function RedThings.Stairs(folder: Instance, foot: Vector3, head: Vector3, dice: Kit.Dice)
	local flat = Vector3.new(head.X - foot.X, 0, head.Z - foot.Z)
	local face = CFrame.lookAt(Vector3.zero, flat).Rotation
	local count = 9
	for index = 1, count do
		local at = foot:Lerp(head, (index - 0.5) / count)
		local under = Field.At(at.X, at.Z).Y
		local top = math.max(at.Y, under + 0.8)
		local high = top - math.min(at.Y, under) + 5
		Kit.Box(
			folder,
			face + Vector3.new(at.X, top - high / 2, at.Z),
			Vector3.new(dice.Range(5.4, 7), high, flat.Magnitude / count + 0.8),
			if index % 2 == 0 then Colors.Carved else layer(6),
			STONE
		)
		if index % 4 == 1 then
			local post = Vector3.new(at.X, top, at.Z) + face * Vector3.new(3.2, 0, 0)
			Kit.Beam(folder, post, post + Vector3.new(0, 4, 0), 0.5, Colors.Wood)
			Kit.Box(folder, CFrame.new(post + Vector3.new(0, 4.4, 0)), Vector3.new(1.4, 1.7, 1.4), Colors.Warm, {
				Name = "Lamp",
				Material = Enum.Material.Neon,
			})
		end
	end
end

function RedThings.Ladder(folder: Instance, foot: Vector3, head: Vector3)
	local flat = Vector3.new(head.X - foot.X, 0, head.Z - foot.Z).Unit
	local side = Vector3.new(-flat.Z, 0, flat.X) * 1.5
	local lift = Vector3.new(0, 2, 0) - flat * 1.5
	for _, sign in { -1, 1 } do
		Kit.Beam(folder, foot + side * sign + lift, head + side * sign + lift, 0.6, Colors.Wood, WOOD)
	end
	for index = 1, 7 do
		local at = foot:Lerp(head, index / 8) + lift
		Kit.Beam(folder, at - side, at + side, 0.5, Colors.Rope, WOOD)
	end
end

-- A place where the tiny people cook: a pot over a fire, an awning, jars and a flag.
function RedThings.Camp(folder: Instance, x: number, z: number, dice: Kit.Dice)
	local foot = Field.At(x, z)
	local frame = CFrame.new(foot) * CFrame.Angles(0, dice.Range(0, 6), 0)
	local cloth = dice.Pick(Colors.Cloth)
	local roof = frame * CFrame.new(0, 8, 5) * CFrame.Angles(-0.2, 0, 0)
	for stripe = -2, 2 do
		Kit.Box(
			folder,
			roof * CFrame.new(stripe * 2.8, 0, 0),
			Vector3.new(2.8, 0.4, 9),
			if stripe % 2 == 0 then cloth else Colors.Cloth[4],
			{ Shadow = true }
		)
	end
	for corner = 0, 3 do
		local sx, back = if corner % 2 == 0 then -6.4 else 6.4, corner > 1
		local at = frame * CFrame.new(sx, 0, if back then 9 else 1)
		Kit.Beam(
			folder,
			at.Position - Vector3.new(0, 2, 0),
			at.Position + Vector3.new(0, if back then 7 else 8.6, 0),
			0.6,
			Colors.Wood
		)
	end
	local fire = Kit.Box(
		folder,
		frame * CFrame.new(0, 0.7, -5) * CFrame.Angles(0, 0.6, 0.1),
		Vector3.new(4, 1.6, 4),
		Colors.Ember,
		{
			Name = "Fire",
			Material = Enum.Material.Neon,
		}
	)
	RedCraft.Light(fire, Colors.Warm, 36, 1.4)
	Kit.Ball(folder, (frame * CFrame.new(0, 4, -5)).Position, 2.9, Colors.Pot, SMOOTH)
	Kit.Disc(folder, frame * CFrame.new(0, 5.6, -5), 2.5, 0.9, Colors.Pot)
	Kit.Disc(folder, frame * CFrame.new(0, 6.1, -5), 2.1, 0.5, Colors.Warm)
	for index = 1, 3 do
		local size = dice.Range(1.2, 2)
		Kit.Ball(
			folder,
			(frame * CFrame.new(-7 + index * 2.6, size * 0.7, 7)).Position,
			size,
			Kit.Shade(Colors.Clay, dice.Range(-0.2, 0.2))
		)
	end
	local pole = (frame * CFrame.new(9, 0, -2)).Position
	Kit.Beam(folder, pole - Vector3.new(0, 2, 0), pole + Vector3.new(0, 14, 0), 0.6, Colors.Wood)
	Kit.Box(folder, frame * CFrame.new(11.6, 12.4, -2), Vector3.new(5, 3, 0.3), dice.Pick(Colors.Cloth))
end

-- A bridge a golem can cross, over an arch of rock that a golem can wade under. The road goes along the frame's X.
function RedThings.Bridge(folder: Instance, west: Vector3, east: Vector3, dice: Kit.Dice)
	local long = (east - west).Magnitude
	local mid = CFrame.lookAt((west + east) / 2, east) * CFrame.Angles(0, math.pi / 2, 0)
	local pieces = 9
	for index = 1, pieces do
		local share = (index - 0.5) / pieces * 2 - 1
		local rise = 3.4 * (1 - share * share)
		-- Thin in the middle, thick where it grows out of the rock
		local thick = 11 + 30 * math.abs(share) ^ 2.4
		Kit.Box(
			folder,
			mid * CFrame.new(share * long / 2, rise - thick / 2, 0) * CFrame.Angles(0, 0, -share * 0.09),
			Vector3.new(long / pieces + 3, thick, 36 + dice.Range(0, 5)),
			layer(index % 2 * 2 + 2),
			ROCK
		)
	end
	for _, side in { -1, 1 } do
		for index = 0, 6 do
			local share = index / 3 - 1
			local high = dice.Range(4, 6.5)
			local at = mid * CFrame.new(share * long * 0.47, 3.4 * (1 - share * share), side * 18.6)
			Kit.Box(
				folder,
				at * CFrame.new(0, high / 2, 0) * CFrame.Angles(0, dice.Range(-0.2, 0.2), 0),
				Vector3.new(3.4, high, 3),
				Colors.Carved,
				STONE
			)
			if index % 3 == 0 then
				local lamp =
					Kit.Box(folder, at * CFrame.new(0, high + 1.4, 0), Vector3.new(2.4, 2.8, 2.4), Colors.Warm, {
						Name = "Lamp",
						Material = Enum.Material.Neon,
					})
				if index ~= 3 then
					RedCraft.Light(lamp, Colors.Warm, 40, 1.4)
				end
			end
		end
	end
end

return table.freeze(RedThings)
