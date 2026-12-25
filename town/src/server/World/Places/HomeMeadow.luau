--!strict
-- Waking Meadow, second helping: the great leaning wind-bell, the paths that giants trod, and what the tiny people
-- left beside them. Everything stands on the ground by itself; nothing here stops a golem but the bell's pole.
local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Palette = require(World.Palette)

local WOOD: Kit.Props = { Material = Enum.Material.Wood, Shadow = true }
local METAL: Kit.Props = { Material = Enum.Material.Metal, Shadow = true }
local FUZZ: Kit.Props = { Material = Enum.Material.Grass }
local EARTH: Kit.Props = { Material = Enum.Material.Sand }
local TROD = Color3.fromRGB(196, 176, 116)
local CARTS = { Color3.fromRGB(96, 156, 220), Color3.fromRGB(232, 108, 84), Color3.fromRGB(250, 196, 72) }
local LOADS = { Color3.fromRGB(255, 150, 60), Color3.fromRGB(246, 214, 110), Color3.fromRGB(226, 76, 70) }

export type Open = (x: number, z: number, radius: number) -> boolean

local HomeMeadow = {}

-- An old giant's staff, stuck in the hill and leaning ever since, with a bronze bell that the wind rings. The tiny
-- people propped it up and hung it with flags. `model` is a Field.Landmark: at most 60 parts.
function HomeMeadow.WindBell(model: Instance, x: number, z: number, turn: number)
	local base = CFrame.new(Field.At(x, z) - Vector3.new(0, 2, 0)) * CFrame.Angles(0, turn, 0)
	local lean = base * CFrame.Angles(0, 0, -0.3)
	local radii = { 5.4, 4.6, 3.8, 3 }
	local stripes = { Palette.Roof, Palette.Snow, Palette.HatBand }
	for index, radius in radii do
		local foot = (index - 1) * 30
		Kit.Disc(model, lean * CFrame.new(0, foot, 0), radius, 30.5, Kit.Shade(Palette.Trunk, 0.12 + index * 0.08), {
			Material = Enum.Material.Wood,
			Shadow = true,
			Collide = index == 1,
		})
		if index > 1 then
			Kit.Disc(model, lean * CFrame.new(0, foot - 1.5, 0), radius + 1.6, 3, stripes[index - 1])
		end
	end
	local tip = (lean * CFrame.new(0, 120, 0)).Position
	Kit.Ball(model, tip + Vector3.new(0, 1, 0), 4.6, Palette.HatBand, METAL)

	-- The arm reaches further out the way the staff leans, and the bell hangs straight down from it
	local out = (lean.Position - (lean * CFrame.new(-1, 0, 0)).Position) * Vector3.new(1, 0, 1)
	out = out.Unit
	local side = Vector3.new(-out.Z, 0, out.X)
	local hook = tip + out * 26 - Vector3.new(0, 5, 0)
	Kit.Beam(model, tip - Vector3.new(0, 6, 0) - out * 4, hook, 2.6, Kit.Shade(Palette.Trunk, -0.1), WOOD)
	Kit.Beam(model, hook, hook - Vector3.new(0, 9, 0), 1, Palette.Lace)
	local crown = hook - Vector3.new(0, 11, 0)
	Kit.Ball(model, crown, 4.4, Palette.HatBand, METAL)
	local tiers = { { 6.4, 7 }, { 8.6, 7 }, { 10.6, 6 } }
	local drop = 2
	for index, tier in tiers do
		Kit.Drum(
			model,
			crown - Vector3.new(0, drop + tier[2], 0),
			tier[1],
			tier[2] + 0.4,
			Kit.Shade(Palette.HatBand, 0.12 - index * 0.06),
			METAL
		)
		drop += tier[2]
	end
	Kit.Drum(model, crown - Vector3.new(0, drop + 2.4, 0), 12.4, 2.6, Palette.Verdigris, METAL)
	-- The clapper's rope and the painted sail that the wind takes hold of
	local sail = crown - Vector3.new(0, drop + 17, 0)
	Kit.Beam(model, crown - Vector3.new(0, drop, 0), sail + Vector3.new(0, 6, 0), 0.8, Palette.Lace)
	local board = CFrame.lookAt(sail, sail + out + side * 0.5)
	Kit.Box(model, board, Vector3.new(15, 17, 0.8), Palette.Roof, { Shadow = true })
	Kit.Box(model, board, Vector3.new(15.2, 5, 1), Palette.Snow)

	-- Two props under the lean, and a rope of flags to the ground behind it
	local rest = (lean * CFrame.new(0, 56, 0)).Position
	for _, way in { -1, 1 } do
		local at = base.Position + out * 46 + side * way * 24
		local foot = Field.At(at.X, at.Z)
		Kit.Beam(model, foot - Vector3.new(0, 1, 0), rest, 2.2, Palette.Fence, WOOD)
		Kit.Drum(model, foot - Vector3.new(0, 1, 0), 3.4, 2.4, Palette.RuinDark)
	end
	local peg = base.Position - out * 62
	peg = Field.At(peg.X, peg.Z)
	local high = (lean * CFrame.new(0, 96, 0)).Position
	Kit.Beam(model, peg, high, 0.6, Palette.Lace)
	for flag = 1, 7 do
		local at = peg:Lerp(high, flag / 8)
		Kit.Box(
			model,
			CFrame.lookAt(at - Vector3.new(0, 2.6, 0), at - Vector3.new(0, 2.6, 0) + side),
			Vector3.new(3.4, 4.6, 0.4),
			Palette.Flowers[1 + flag % #Palette.Flowers]
		)
	end
	-- Stones around the foot, and the bell-keeper's house
	for stone = 1, 7 do
		local angle = stone * 0.9 + 0.3
		local at = base.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 11
		Kit.Ball(model, Field.At(at.X, at.Z), 2.4 + (stone % 3) * 0.7, Kit.Shade(Palette.Rock, (stone % 2) * 0.12))
	end
	local house = Field.Frame(base.Position.X + out.X * 30, base.Position.Z + out.Z * 30, turn, 0)
	Kit.Box(model, house * CFrame.new(0, 1.6, 0), Vector3.new(4.4, 3.4, 4.4), Palette.Fence)
	Kit.Disc(model, house * CFrame.new(0, 3.2, 0), 3.6, 1.6, Palette.Roof)
	Kit.Disc(model, house * CFrame.new(0, 4.8, 0), 2, 1.4, Kit.Shade(Palette.Roof, 0.1))
end

-- One footprint of a giant, pressed into the meadow: toes toward `way`.
local function footprint(folder: Instance, x: number, z: number, way: Vector3, index: number, dice: Kit.Dice)
	local frame = Field.Frame(x, z, math.atan2(way.Z, way.X))
	local toe = if frame.LookVector:Dot(way) >= 0 then -1 else 1
	local color = Kit.Shade(TROD, dice.Range(-0.06, 0.06))
	Kit.Disc(folder, frame * CFrame.new(0, -0.8, toe * 4.5), 6, 1.2, color, EARTH)
	Kit.Disc(folder, frame * CFrame.new(0, -0.8, -toe * 7.5), 4.4, 1.2, color, EARTH)
	Kit.Box(folder, frame * CFrame.new(0, -0.2, -toe * 2), Vector3.new(8, 1.2, 9), color, EARTH)
	if index % 3 == 0 then
		-- Rain stays in the heel
		Kit.Disc(
			folder,
			frame * CFrame.new(0, -0.7, -toe * 7.5),
			3.2,
			1.2,
			Palette.Puddle,
			{ Material = Enum.Material.Glass }
		)
	elseif index % 3 == 1 then
		-- Flowers like the turned earth
		local bloom = (frame * CFrame.new(dice.Range(-2, 2), 1.3, toe * dice.Range(2, 6))).Position
		Kit.Ball(folder, bloom, 1.1, dice.Pick(Palette.Flowers))
		Kit.Ball(folder, bloom + Vector3.new(1.8, -0.3, 1.2), 0.8, dice.Pick(Palette.Flowers))
	end
end

-- A line of footprints, left and right, through the given points. Skips steep, wet and taken ground.
function HomeMeadow.Trail(folder: Instance, points: { Vector3 }, open: Open, dice: Kit.Dice)
	local STRIDE, WIDE = 28, 9
	local index, left = 0, STRIDE / 2
	for leg = 1, #points - 1 do
		local from, to = points[leg], points[leg + 1]
		local long, way = (to - from).Magnitude, (to - from).Unit
		while left < long do
			index += 1
			local at = from + way * left + Vector3.new(-way.Z, 0, way.X) * (if index % 2 == 0 then WIDE else -WIDE)
			if open(at.X, at.Z, 8) and Field.At(at.X, at.Z).Y > -2.5 then
				footprint(folder, at.X, at.Z, way, index, dice)
			end
			left += STRIDE
		end
		left -= long
	end
end

-- A farm cart of the tiny people, left at the roadside with its load.
function HomeMeadow.Cart(folder: Instance, frame: CFrame, dice: Kit.Dice)
	local load = dice.Pick(LOADS)
	Kit.Box(
		folder,
		frame * CFrame.new(0, 2.3, 0),
		Vector3.new(4.6, 2, 7),
		dice.Pick(CARTS),
		{ Material = Enum.Material.Wood }
	)
	for _, side in { -1, 1 } do
		Kit.Box(
			folder,
			frame * CFrame.new(side * 2.7, 1.7, 0.6),
			Vector3.new(0.7, 3.4, 3.4),
			Palette.Trunk,
			{ Shape = Enum.PartType.Cylinder }
		)
	end
	Kit.Beam(
		folder,
		(frame * CFrame.new(0, 2, -3.4)).Position,
		(frame * CFrame.new(0, 0.5, -8.5)).Position,
		0.5,
		Palette.Fence
	)
	Kit.Ball(folder, (frame * CFrame.new(-0.6, 3.9, -1.2)).Position, 1.7, load)
	Kit.Ball(folder, (frame * CFrame.new(0.5, 4, 1.4)).Position, 1.9, Kit.Shade(load, 0.12))
end

-- A grassy mound where the rabbits live. The tiny people gave them round doors and a carrot bed.
function HomeMeadow.Burrow(folder: Instance, at: Vector3, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi * 2)
	Kit.Ball(folder, at - Vector3.new(0, 3.6, 0), 8.4, Kit.Shade(Palette.Meadow, -0.08), FUZZ)
	local door = dice.Pick(CARTS)
	for hole = 0, 2 do
		local angle = turn + hole * 2.1
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local mouth = at + way * 6.6 + Vector3.new(0, 1.5, 0)
		Kit.Ball(folder, mouth, 1.7, Palette.Ink)
		if hole == 0 then
			local leaf = CFrame.lookAt(mouth + way * 0.9 + Vector3.new(-way.Z, 0, way.X) * 2.4, mouth + way * 6)
			Kit.Disc(folder, leaf * CFrame.Angles(math.pi / 2, 0, 0), 1.8, 0.5, door)
		else
			local bed = at + way * 11
			Kit.Ball(folder, Field.At(bed.X, bed.Z) + Vector3.new(0, 0.3, 0), 1, LOADS[1])
			Kit.Ball(folder, Field.At(bed.X, bed.Z) + Vector3.new(0, 1.4, 0), 0.7, Palette.Leaves[2])
		end
	end
end

return table.freeze(HomeMeadow)
