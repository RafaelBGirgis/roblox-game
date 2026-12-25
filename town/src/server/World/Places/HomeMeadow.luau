--!strict
-- Waking Meadow, second helping: the great leaning wind-bell, the paths that giants trod, and what the tiny people
-- left beside them. Everything stands on the ground by itself; nothing here stops a golem but the bell's staff.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local Models = require(ReplicatedStorage.Shared.Models)

local SET, NATURE = "WorldHome", "WorldNature"
local WHITE = Color3.new(1, 1, 1)
-- Tints: the cart is painted blue, so these make it blue, plum and green
local CARTS = { WHITE, Color3.fromRGB(255, 170, 190), Color3.fromRGB(200, 255, 170), Color3.fromRGB(255, 236, 200) }
local TROD = { WHITE, Color3.fromRGB(255, 244, 224), Color3.fromRGB(236, 232, 214) }

export type Open = (x: number, z: number, radius: number) -> boolean

local HomeMeadow = {}

-- An old giant's staff, stuck in the hill and leaning ever since, with a bronze bell that the wind rings. The tiny
-- people propped it up and hung it with flags; the bell-keeper lives at its foot. `model` is a Field.Landmark.
function HomeMeadow.WindBell(model: Instance, x: number, z: number, turn: number)
	local base = CFrame.new(Field.At(x, z)) * CFrame.Angles(0, turn, 0)
	Models.Place(model, SET, "WindBell", base, 1, { Name = "Bell", Shadow = true })
	-- Only the foot of the staff is solid
	local lean = base * CFrame.Angles(0, 0, -0.3)
	Kit.Box(model, lean * CFrame.new(0, 13, 0), Vector3.new(9, 30, 9), Palette.Trunk, {
		Name = "Staff",
		Transparency = 1,
		Collide = true,
	})
end

-- A line of footprints, left and right, through the given points. Skips steep, wet and taken ground. Flowers like the
-- turned earth, so every third print has some at its heel.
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
				local angle = math.atan2(way.Z, way.X)
					+ dice.Range(-0.15, 0.15)
					+ (if index % 2 == 0 then 0.12 else -0.12)
				local frame = Field.Frame(at.X, at.Z, angle)
				local wide = dice.Range(0.8, 0.95)
				Models.Place(folder, SET, "Footprint", frame, Vector3.new(wide, 1, 0.85), { Tint = dice.Pick(TROD) })
				if index % 3 == 1 then
					local bloom = frame * CFrame.new(dice.Range(-3, 3), 0, 12)
					Models.Place(
						folder,
						NATURE,
						"Flowers",
						bloom,
						dice.Range(1.3, 1.9),
						{ Tint = dice.Pick(Palette.Flowers) }
					)
				elseif index % 3 == 2 then
					Models.Place(folder, NATURE, "Tuft", frame * CFrame.new(6.5, 0, dice.Range(-4, 6)), 1.4)
				end
			end
			left += STRIDE
		end
		left -= long
	end
end

-- A farm cart of the tiny people, left at the roadside with its load.
function HomeMeadow.Cart(folder: Instance, frame: CFrame, dice: Kit.Dice)
	Models.Place(folder, SET, "Cart", frame, dice.Range(0.95, 1.15), { Shadow = true, Tint = dice.Pick(CARTS) })
end

-- A grassy mound where the rabbits live. The tiny people gave them round doors and a carrot bed.
function HomeMeadow.Burrow(folder: Instance, at: Vector3, dice: Kit.Dice)
	local frame = CFrame.new(at) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0)
	Models.Place(folder, SET, "Burrow", frame, dice.Range(0.95, 1.2), { Shadow = true })
	local beside = frame * Vector3.new(-9, 0, 6)
	Models.Place(
		folder,
		NATURE,
		"Flowers",
		CFrame.new(Field.At(beside.X, beside.Z)),
		1.6,
		{ Tint = dice.Pick(Palette.Flowers) }
	)
end

return table.freeze(HomeMeadow)
