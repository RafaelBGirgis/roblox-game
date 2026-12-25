--!strict
-- The two places to find in the Red Steps: the Sun Oven and the Echo Arch. Front is -Z.
local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local RedCraft = require(script.Parent.RedCraft)
local RedThings = require(script.Parent.RedThings)

local C = RedThings.Colors
local rgb = Color3.fromRGB
local CLAY = rgb(226, 152, 98)
local CLAY_DARK = rgb(186, 104, 70)
local SUN = rgb(255, 204, 84)
local CRUST = rgb(214, 142, 66)
local CRUST_PALE = rgb(246, 208, 138)

local SOLID: Kit.Props = { Material = Enum.Material.Sandstone, Collide = true, Shadow = true }
local LOOSE: Kit.Props = { Shadow = true }
local WOOD: Kit.Props = { Material = Enum.Material.Wood, Shadow = true }
local HOT: Kit.Props = { Name = "Ember", Material = Enum.Material.Neon }

local RedSights = {}

-- A clay dome 50 studs tall with the fire still in it, and the loaf that has just come out.
function RedSights.SunOven(folder: Folder, base: CFrame, dice: Kit.Dice)
	local function at(x: number, y: number, z: number): Vector3
		return (base * CFrame.new(x, y, z)).Position
	end
	Kit.Disc(folder, base * CFrame.new(0, -3, 12), 36, 6, CLAY_DARK, SOLID)
	Kit.Disc(folder, base * CFrame.new(0, 3, 12), 32.5, 2.6, C.Carved, SOLID)
	Kit.Ball(folder, at(0, 16, 12), 30, CLAY, SOLID)
	Kit.Disc(folder, base * CFrame.new(0, 14, 12), 30.6, 3, CLAY_DARK, LOOSE)
	-- The mouth stands out from the dome: jambs, a ring of stones, the dark, and the embers in front of it
	Kit.Box(folder, base * CFrame.new(0, 14, -13), Vector3.new(26, 22, 12), CLAY, SOLID)
	Kit.Box(folder, base * CFrame.new(0, 14.5, -19.2), Vector3.new(21, 19, 0.8), C.Hollow)
	for index = 0, 8 do
		local angle = math.pi * index / 8
		Kit.Box(
			folder,
			base * CFrame.new(math.cos(angle) * 13, 13 + math.sin(angle) * 13, -18) * CFrame.Angles(0, 0, angle),
			Vector3.new(6, 6, 7),
			if index % 2 == 0 then C.Carved else CLAY_DARK,
			SOLID
		)
		-- Rays of the sun all round it
		if index > 0 and index < 8 then
			Kit.Box(
				folder,
				base * CFrame.new(math.cos(angle) * 21, 13 + math.sin(angle) * 21, -14) * CFrame.Angles(0, 0, angle),
				Vector3.new(if index % 2 == 0 then 11 else 7.5, 2.8, 3),
				SUN,
				LOOSE
			)
		end
	end
	for _, side in { -1, 1 } do
		Kit.Box(folder, base * CFrame.new(side * 13, 6, -18), Vector3.new(6.4, 12, 7.4), CLAY_DARK, SOLID)
	end
	local bed = Kit.Box(folder, base * CFrame.new(0, 6.6, -19.8), Vector3.new(19, 3, 2), C.Ember, HOT)
	RedCraft.Light(bed, C.Ember, 60, 3)
	for index = 1, 6 do
		Kit.Box(
			folder,
			base
				* CFrame.new(-11 + index * 3.2, 8.4 + index % 2 * 2, -20.4)
				* CFrame.Angles(index, index * 0.7, dice.Range(-0.6, 0.6)),
			Vector3.new(3.4, 3.6, 2),
			if index % 2 == 0 then C.Warm else C.Ember,
			HOT
		)
	end
	for index = 1, 3 do
		Kit.Beam(
			folder,
			at(-9 + index * 2, 6.4, -21),
			at(4 + index * 2, 9 + index, -20.5),
			1.8,
			C.Dark,
			{ Material = Enum.Material.Wood }
		)
	end
	-- Chimney and smoke
	Kit.Disc(folder, base * CFrame.new(5, 42, 20), 5, 11, CLAY_DARK, SOLID)
	Kit.Disc(folder, base * CFrame.new(5, 52, 20), 6, 2, C.Carved, LOOSE)
	for index = 1, 3 do
		Kit.Ball(folder, at(5 + index * 2.4, 53 + index * 6, 20 + index), 2.6 + index * 1.5, C.Smoke, {
			Name = "Smoke",
			Transparency = 0.15 + index * 0.17,
		})
	end
	-- The loaf on its wooden shovel, crossways, with cuts along the top
	local loaf = base * CFrame.new(-27, 0, -25) * CFrame.Angles(0, 0.5, 0)
	Kit.Box(folder, loaf * CFrame.new(0, 0.6, 0), Vector3.new(34, 1.8, 19), C.Wood, WOOD)
	Kit.Box(folder, loaf * CFrame.new(-25, 0.9, 0), Vector3.new(18, 1.8, 3.4), C.Wood, WOOD)
	local function crust(x: number, long: number, thick: number)
		local part =
			Kit.Box(folder, loaf * CFrame.new(x, thick * 0.4 + 1, 0), Vector3.new(long, thick, thick), CRUST, LOOSE)
		part.Shape = Enum.PartType.Cylinder
	end
	crust(0, 20, 15)
	for _, side in { -1, 1 } do
		Kit.Ball(folder, (loaf * CFrame.new(side * 9.5, 6.6, 0)).Position, 7.1, CRUST, LOOSE)
	end
	for cut = -1, 1 do
		Kit.Box(
			folder,
			loaf * CFrame.new(cut * 6.4, 14, 0) * CFrame.Angles(0, 0.5, 0),
			Vector3.new(2.6, 1.6, 9),
			CRUST_PALE
		)
	end
	-- Sacks of flour, a table with dough, and a ladder to put coal in from above
	for index = 1, 5 do
		local size = dice.Range(2.6, 4.2)
		Kit.Ball(folder, at(27 + index % 3 * 5, size * 0.7, -22 + index * 5), size, C.Cloth[4], LOOSE)
	end
	Kit.Box(folder, base * CFrame.new(23, 4, -30), Vector3.new(15, 1.2, 8), C.Wood, WOOD)
	for _, side in { -1, 1 } do
		Kit.Box(folder, base * CFrame.new(23 + side * 6, 1.6, -30), Vector3.new(1.4, 4, 6), C.Wood, WOOD)
	end
	for index = 0, 2 do
		Kit.Ball(folder, at(18.6 + index * 4.4, 5.6, -30), 2, CRUST_PALE)
	end
	RedThings.Ladder(folder, at(36, 1, 4), at(26, 34, 11))
end

-- The arch, and its echo: three more, each smaller than the last.
function RedSights.EchoArch(folder: Folder, base: CFrame, dice: Kit.Dice)
	RedThings.Arch(folder, base, 66, 86, 17, dice)
	local previous = base.Position
	for index = 1, 3 do
		local size = 0.45 ^ index
		local flat = base * CFrame.new(58 + (1 - 0.45 ^ index) * 48, 0, -8 - index * 9)
		local at = Field.At(flat.Position.X, flat.Position.Z)
		RedThings.Arch(folder, base.Rotation + at, 66 * size, 86 * size, 17 * size, dice)
		previous = at
	end
	-- Somebody stands there with a horn and is still asking
	local mouth = CFrame.lookAt(previous + Vector3.new(0, 4, 0), base.Position + Vector3.new(0, 30, 0))
		* CFrame.new(-9, 0, -8)
	for ring = 0, 2 do
		Kit.Box(
			folder,
			mouth * CFrame.new(0, 0, -ring * 2.6) * CFrame.Angles(0, math.pi / 2, 0),
			Vector3.new(3, 1.6 + ring * 2, 1.6 + ring * 2),
			if ring == 1 then CLAY_DARK else SUN,
			{ Shape = Enum.PartType.Cylinder }
		)
	end
	Kit.Beam(folder, mouth.Position - Vector3.new(0, 6, 0), mouth.Position, 0.9, C.Wood)
	-- Small flags across the top, lamps at the feet
	for _, side in { -1, 1 } do
		for index = 1, 2 do
			local spot = base * CFrame.new(side * (56 - index * 2), 0, index * 24 - 36)
			local foot = Field.At(spot.Position.X, spot.Position.Z)
			Kit.Box(folder, base.Rotation + foot + Vector3.new(0, 3, 0), Vector3.new(4, 7, 4), C.Carved, SOLID)
			Kit.Box(folder, base.Rotation + foot + Vector3.new(0, 8, 0), Vector3.new(2.8, 3.4, 2.8), C.Warm, {
				Name = "Lamp",
				Material = Enum.Material.Neon,
			})
		end
	end
	for index = -2, 2 do
		local top = base * CFrame.new(index * 8, 104 - math.abs(index) * 1.4, 0)
		Kit.Beam(folder, top.Position - Vector3.new(0, 3, 0), top.Position + Vector3.new(0, 8, 0), 0.8, C.Wood)
		Kit.Box(folder, top * CFrame.new(2.6, 6.4, 0), Vector3.new(4.6, 3, 0.4), C.Cloth[index + 3])
	end
end

return table.freeze(RedSights)
