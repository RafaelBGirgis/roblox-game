--!strict
-- What was built on the beaches of the Coral Shallows: fishing villages, sandcastles by golems, and the Shell Throne.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Ruins = require(World.Ruins)
local ShallowsReef = require(script.Parent.ShallowsReef)
local Land = require(ReplicatedStorage.Shared.World.Land)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local rgb = Color3.fromRGB

local WET, DAMP = rgb(214, 174, 112), rgb(230, 194, 130)
local PINK, CREAM, ROSE, LILAC = rgb(255, 176, 178), rgb(255, 240, 220), rgb(255, 140, 150), rgb(206, 176, 238)
local PEARL, GOLD, INK = rgb(248, 244, 255), rgb(255, 204, 88), rgb(52, 48, 62)
local CRAB, CRAB_LIGHT = rgb(232, 84, 62), rgb(255, 134, 92)
local TOY = { rgb(240, 92, 88), rgb(76, 160, 226), rgb(255, 206, 80) }
local SAND: Kit.Props = { Material = Enum.Material.Sand, Shadow = true, Collide = true }
local SOFT: Kit.Props = { Material = Enum.Material.Sand }
local SOLID: Kit.Props = { Shadow = true, Collide = true }
local WOOD: Kit.Props = { Material = Enum.Material.Wood }

local ShallowsFolk = {}

-- Huts around `center`, a pier from the shore at `from`, and nets that dry between poles
function ShallowsFolk.Village(
	folder: Instance,
	center: Vector3,
	count: number,
	from: Vector3,
	out: Vector3,
	dice: Kit.Dice
)
	local huts = Kit.Folder(folder, "Huts")
	Ruins.Hamlet(huts, center, count, dice)
	Kit.Grow(huts, center, 1.5)
	-- Every hut down on its own bit of ground; a hut is four parts, the first one its walls
	local drop = Vector3.zero
	for index, item in huts:GetChildren() do
		local part = item :: BasePart
		if index % 4 == 1 then
			local at = part.CFrame.Position
			drop = Vector3.new(0, Land.HeightAt(at.X, at.Z) - center.Y - 0.4, 0)
		end
		part.CFrame += drop
	end
	Ruins.Harbour(folder, Vector3.new(from.X, WorldConfig.WaterLevel + 2.6, from.Z), out)
	local side = Vector3.new(-out.Z, 0, out.X)
	local at = from - out * 9 + side * 11
	local tops: { Vector3 } = {}
	for index = 0, 1 do
		local foot = at + side * index * 8
		foot = Vector3.new(foot.X, Land.HeightAt(foot.X, foot.Z), foot.Z)
		tops[index + 1] = foot + Vector3.new(0, 5, 0)
		Kit.Beam(folder, foot - Vector3.yAxis, tops[index + 1], 0.5, rgb(128, 88, 60), WOOD)
	end
	Kit.Beam(folder, tops[1], tops[2], 0.3, rgb(236, 220, 188))
	Kit.Box(
		folder,
		CFrame.lookAt((tops[1] + tops[2]) / 2 - Vector3.new(0, 1.8, 0), tops[2] - Vector3.new(0, 1.8, 0)),
		Vector3.new(0.2, 3.2, 7),
		rgb(120, 196, 200),
		{ Transparency = 0.35 }
	)
end

-- As a golem builds them, with a bucket. About `size` high, 20 parts, with the toys 28.
function ShallowsFolk.Sandcastle(folder: Instance, frame: CFrame, size: number, toys: boolean, dice: Kit.Dice)
	Kit.Disc(folder, frame * CFrame.new(0, -1.5, 0), size * 1.02, 2.4, WET, SOFT)
	local function tower(x: number, z: number, high: number)
		local foot = frame
			* CFrame.new(x * size, 0.4, z * size)
			* CFrame.Angles(0, dice.Range(0, 3), dice.Range(-0.05, 0.05))
		local wide = high * 0.27
		Kit.Disc(folder, foot, wide, high * 0.62, DAMP, SAND)
		Kit.Disc(folder, foot * CFrame.new(0, high * 0.62, 0), wide * 1.14, high * 0.1, WET, SAND)
		Kit.Disc(folder, foot * CFrame.new(0, high * 0.72, 0), wide * 0.78, high * 0.14, DAMP, SAND)
		Kit.Disc(folder, foot * CFrame.new(0, high * 0.86, 0), wide * 0.4, high * 0.14, DAMP, SAND)
	end
	tower(0, 0.12, size)
	tower(-0.58, -0.4, size * 0.56)
	tower(0.6, -0.36, size * 0.62)
	for _, wall in { { -0.02, -0.42, 1.0, 0.05 }, { -0.34, -0.08, 0.6, 1.05 }, { 0.36, -0.06, 0.6, -1.0 } } do
		Kit.Box(
			folder,
			frame * CFrame.new(wall[1] * size, size * 0.14, wall[2] * size) * CFrame.Angles(0, wall[4], 0),
			Vector3.new(wall[3] * size, size * 0.26, size * 0.14),
			DAMP,
			SAND
		)
	end
	Kit.Box(
		folder,
		frame * CFrame.new(-0.02 * size, size * 0.11, -0.45 * size),
		Vector3.new(size * 0.18, size * 0.2, size * 0.12),
		WET,
		SOFT
	)
	local pole = frame * Vector3.new(0, size + 0.2, 0.12 * size)
	Kit.Beam(folder, pole, pole + Vector3.new(0, size * 0.36, 0), size * 0.018, rgb(196, 160, 112), WOOD)
	Kit.Box(
		folder,
		CFrame.new(pole + Vector3.new(0, size * 0.28, 0)) * frame.Rotation * CFrame.new(size * 0.12, 0, 0),
		Vector3.new(size * 0.24, size * 0.14, size * 0.015),
		dice.Pick(TOY)
	)
	if not toys then
		return
	end
	-- The bucket lies where somebody was called for dinner; the spade stands in the sand
	local bucket = frame
		* CFrame.new(size * 1.05, size * 0.24, -size * 0.85)
		* CFrame.Angles(0, 0.7, 0)
		* CFrame.Angles(math.pi / 2 + 0.1, 0, 0)
	Kit.Disc(folder, bucket, size * 0.22, size * 0.24, TOY[2], SOLID)
	Kit.Disc(folder, bucket * CFrame.new(0, size * 0.24, 0), size * 0.25, size * 0.2, TOY[2], SOLID)
	Kit.Disc(folder, bucket * CFrame.new(0, size * 0.42, 0), size * 0.28, size * 0.05, TOY[3], SOLID)
	Kit.Disc(folder, bucket * CFrame.new(0, size * 0.465, 0), size * 0.22, size * 0.02, INK)
	local spade = frame * CFrame.new(-size * 0.85, 0, -size * 0.95) * CFrame.Angles(0.2, 0.5, 0.24)
	Kit.Box(folder, spade * CFrame.new(0, size * 0.1, 0), Vector3.new(size * 0.3, size * 0.4, size * 0.04), TOY[1])
	Kit.Box(folder, spade * CFrame.new(0, size * 0.52, 0), Vector3.new(size * 0.06, size * 0.56, size * 0.06), TOY[3])
	Kit.Box(folder, spade * CFrame.new(0, size * 0.82, 0), Vector3.new(size * 0.26, size * 0.07, size * 0.07), TOY[1])
end

-- Small, proud, crowned. 24 parts.
local function crab(folder: Instance, seat: CFrame, size: number)
	local function ball(x: number, y: number, z: number, radius: number, color: Color3)
		Kit.Ball(folder, seat * (Vector3.new(x, y, z) * size), radius * size, color)
	end
	local function leg(a: Vector3, b: Vector3, thick: number, color: Color3)
		ShallowsReef.Limb(folder, seat * (a * size), seat * (b * size), thick * size, color)
	end
	Kit.Disc(folder, seat * CFrame.new(0, 0.55 * size, 0), 1.25 * size, 0.4 * size, CRAB_LIGHT)
	Kit.Disc(folder, seat * CFrame.new(0, 0.9 * size, 0), 1.45 * size, 0.5 * size, CRAB, { Shadow = true })
	Kit.Disc(folder, seat * CFrame.new(0, 1.35 * size, 0.1 * size), 1.05 * size, 0.3 * size, CRAB)
	for _, side in { -1, 1 } do
		for index = -1, 1 do
			local hip = Vector3.new(side * 1.1, 0.9, index * 0.55)
			leg(hip, Vector3.new(side * 2.2, 0, index * 1), 0.14, CRAB)
		end
		leg(Vector3.new(side * 1.1, 1.1, -0.7), Vector3.new(side * 2.1, 2.1, -1), 0.2, CRAB)
		ball(side * 2.25, 2.6, -1.05, 0.62, CRAB_LIGHT)
		leg(Vector3.new(side * 2.4, 2.8, -1.05), Vector3.new(side * 1.95, 3.7, -1.1), 0.2, CRAB)
		leg(Vector3.new(side * 0.42, 1.5, -0.7), Vector3.new(side * 0.46, 2.3, -0.85), 0.1, CRAB)
		ball(side * 0.46, 2.45, -0.9, 0.34, PEARL)
		ball(side * 0.44, 2.47, -1.15, 0.16, INK)
	end
	Kit.Box(folder, seat * CFrame.new(0, 1.05 * size, -1.4 * size), Vector3.new(0.9, 0.12, 0.2) * size, INK)
	Kit.Disc(folder, seat * CFrame.new(0, 1.65 * size, 0.2 * size), 0.55 * size, 0.45 * size, GOLD)
	for index = 0, 2 do
		local angle = index * 2.1 - 1.57
		Kit.Box(
			folder,
			seat * CFrame.new(math.cos(angle) * 0.42 * size, 2.25 * size, (0.2 + math.sin(angle) * 0.42) * size),
			Vector3.new(0.26, 0.5, 0.26) * size,
			GOLD
		)
	end
end

-- About 60 studs. The seat is big enough for a golem, but it is taken.
function ShallowsFolk.ShellThrone(folder: Instance, base: CFrame, dice: Kit.Dice)
	Kit.Disc(folder, base * CFrame.new(0, -1.6, 0), 33, 2.2, WET, SOFT)
	Kit.Disc(folder, base * CFrame.new(0, 0, 3), 24, 3, DAMP, SAND)
	Kit.Disc(folder, base * CFrame.new(0, 3, 5), 18.5, 3, rgb(240, 208, 146), SAND)
	-- The back, one great scallop
	local back = base * CFrame.new(0, 6, 14)
	ShallowsReef.Scallop(folder, back * CFrame.Angles(0.1, 0, 0), 56, 9, PINK, CREAM, SOLID)
	-- The seat, a clam that opens to the front
	Kit.Disc(folder, base * CFrame.new(0, 6, 4), 12.5, 6, ROSE, SOLID)
	Kit.Disc(folder, base * CFrame.new(0, 12, 4) * CFrame.Angles(-0.04, 0, 0), 14.5, 2.4, CREAM, SOLID)
	Kit.Disc(folder, base * CFrame.new(0, 14, 3.5) * CFrame.Angles(-0.04, 0, 0), 11.5, 1, PINK, SOLID)
	for _, side in { -1, 1 } do
		-- Arms: whelks that point forward, a pearl on a post before each
		ShallowsReef.Whelk(
			folder,
			base
				* CFrame.new(side * 16.5, 11, 9)
				* CFrame.Angles(-math.pi / 2 + 0.15, 0, 0)
				* CFrame.Angles(0, if side == 1 then 0 else math.pi, 0),
			27,
			CREAM,
			ROSE,
			SOLID
		)
		Kit.Disc(folder, base * CFrame.new(side * 16.5, 2.5, 3), 5, 5, LILAC, SOLID)
		Kit.Disc(folder, base * CFrame.new(side * 14, 0, -19), 3.4, 6, CREAM, SOLID)
		Kit.Ball(
			folder,
			base * Vector3.new(side * 14, 9, -19),
			3.8,
			PEARL,
			{ Shadow = true, Material = Enum.Material.Glass }
		)
	end
	crab(folder, base * CFrame.new(0, 15, 0), 3.1)
	-- Those who wait for an audience
	ShallowsReef.Starfish(folder, base * CFrame.new(-9, 0.5, -26), 4, dice)
	ShallowsReef.Starfish(folder, base * CFrame.new(5, 0.5, -29) * CFrame.Angles(0, 0.5, 0), 3, dice)
end

return table.freeze(ShallowsFolk)
