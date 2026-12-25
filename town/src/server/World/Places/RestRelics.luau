--!strict
-- The oldest things of Giants' Rest: the sleepers who hold the rune stones between their hands, the ribs of the Eldest
-- that a golem walks through, his face in the grass, and what grows and nests on all of them.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local RestGiants = require(script.Parent.RestGiants)

export type Holder = {
	Size: number, -- body unit of the sleeper
	Tone: Color3,
	Back: number, -- studs from the rune stone to the middle of the sleeper
	Reach: number, -- how far in front of him his hands lie
	Wide: number, -- and how far to each side
	Head: CFrame?,
	Crown: ("Moss" | "Stones" | "Band")?,
}

local STONE: Kit.Props = { Name = "Giant", Material = Enum.Material.Slate, Collide = true, Shadow = true }
local MOSS: Kit.Props = { Name = "Moss", Material = Enum.Material.Grass }
local LEAVES: Kit.Props = { Name = "Leaves", Material = Enum.Material.Grass, Shadow = true }
local SOFT: Kit.Props = { Name = "Nest", Material = Enum.Material.Fabric }
local BONE = Color3.fromRGB(214, 208, 190)
local STRAW = Color3.fromRGB(196, 164, 104)
local EGG = Color3.fromRGB(176, 214, 232)
local BIRD = Color3.fromRGB(252, 250, 244)
local BEAK = Color3.fromRGB(255, 168, 70)
local OLIVE = { Color3.fromRGB(120, 156, 92), Color3.fromRGB(140, 170, 98), Color3.fromRGB(102, 146, 100) }
local v3 = Vector3.new

local RestRelics = {}

local function round(part: Part, thick: number): Part
	part.Shape = Enum.PartType.Cylinder
	part.CFrame *= CFrame.Angles(0, math.pi / 2, 0)
	part.Size = v3(part.Size.Z, thick, thick)
	return part
end

-- A young tree that found a hold on stone: a crooked stem and two round crowns.
function RestRelics.Sapling(folder: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local lean = v3(dice.Range(-0.25, 0.25), 1, dice.Range(-0.25, 0.25)) * height * 0.6
	local color = dice.Pick(OLIVE)
	Kit.Beam(folder, foot - v3(0, 1, 0), foot + lean, height * 0.11, Palette.DeadWood, { Name = "Stem" })
	Kit.Ball(folder, foot + lean + v3(0, height * 0.14, 0), height * 0.3, color, LEAVES)
	Kit.Ball(
		folder,
		foot + lean * 0.8 + v3(height * 0.24, height * 0.02, height * 0.1),
		height * 0.2,
		Kit.Shade(color, 0.12),
		LEAVES
	)
end

-- A nest of straw with a white bird sitting in it. With `eggs`, two of them lie beside her.
function RestRelics.Nest(folder: Instance, at: Vector3, size: number, eggs: boolean, dice: Kit.Dice)
	local angle = dice.Range(0, math.pi * 2)
	local way = v3(math.cos(angle), 0, math.sin(angle))
	Kit.Drum(folder, at - v3(0, size * 0.1, 0), size, size * 0.5, STRAW, SOFT)
	local body = at + v3(0, size * 0.62, 0) - way * size * 0.15
	Kit.Ball(folder, body, size * 0.5, BIRD, { Name = "Bird" })
	Kit.Ball(folder, body + way * size * 0.42 + v3(0, size * 0.36, 0), size * 0.3, BIRD, { Name = "Bird" })
	if eggs then
		Kit.Box(
			folder,
			CFrame.lookAt(body + way * size * 0.76 + v3(0, size * 0.34, 0), body + way * size * 2),
			v3(0.16, 0.14, 0.4) * size,
			BEAK
		)
		for index = 0, 1 do
			local side = v3(-way.Z, 0, way.X) * (index - 0.5) * size * 0.7
			Kit.Ball(folder, at + side + way * size * 0.5 + v3(0, size * 0.46, 0), size * 0.2, EGG)
		end
	end
end

-- A sleeper sunk to the breast, with the rune stone between his open hands. `way` is where he looks: at the stone.
-- Nothing of him is nearer to it than 35 studs.
function RestRelics.Holder(
	folder: Instance,
	rune: Vector3,
	way: Vector3,
	holder: Holder,
	dice: Kit.Dice
): RestGiants.Body
	local u = holder.Size
	local flat = v3(way.X, 0, way.Z).Unit
	local at = rune - flat * holder.Back - v3(0, 1.35 * u, 0)
	local reach, wide = -holder.Reach / u, holder.Wide / u
	return RestGiants.Build(folder, CFrame.lookAt(at, at + flat), {
		Size = u,
		Tone = holder.Tone,
		Chest = CFrame.Angles(-0.14, 0, 0),
		Head = holder.Head or CFrame.Angles(-0.3, 0, 0.08),
		Arms = {
			{ To = v3(-wide, 1.46, reach), Bend = v3(-1, 1, 0) },
			{ To = v3(wide, 1.46, reach), Bend = v3(1, 1, 0) },
		},
		Crown = holder.Crown,
	}, dice)
end

-- A point on a sleeper's shoulder, for what grows or nests there. `side` is -1 or 1.
function RestRelics.Shoulder(body: RestGiants.Body, side: number): Vector3
	return (body.Chest * CFrame.new(side * 1.42 * body.Size, 1.02 * body.Size, 0)).Position
end

-- The ribs of the Eldest: he lay down on his face so long ago that the land took the rest of him. Four pairs of ribs
-- stand as arches, high and wide enough for the tallest golem, with his spine as their ridge. `base` is on the ground
-- under the first pair; the others follow along its -Z.
function RestRelics.Ribs(folder: Instance, base: CFrame, dice: Kit.Dice)
	local high, wide, apart, pairs, thick = 96, 46, 46, 4, 8
	for pair = 0, pairs - 1 do
		local frame = base * CFrame.new(0, 0, -pair * apart)
		-- The ones at the ends are a little smaller, as on a real chest
		local share = if pair == 0 or pair == pairs - 1 then 0.94 else 1
		local top = frame * v3(0, high * share, 0)
		for _, side in { -1, 1 } do
			local points = {
				frame * v3(side * wide * share * 0.98, -6, 0),
				frame * v3(side * wide * share * 1.1, high * share * 0.36, 0),
				frame * v3(side * wide * share * 0.94, high * share * 0.7, 0),
				frame * v3(side * wide * share * 0.52, high * share * 0.93, 0),
				top,
			}
			for index = 1, 4 do
				local grow = (points[index + 1] - points[index]).Unit * thick * 0.3
				local color = Kit.Shade(BONE, dice.Range(-0.1, 0.04))
				round(Kit.Beam(folder, points[index] - grow, points[index + 1] + grow, thick, color, STONE), thick)
			end
		end
		Kit.Ball(folder, top + v3(0, 2, 0), 9, Kit.Shade(BONE, -0.06), STONE)
	end
	local first, last = base * v3(0, high - 2, 18), base * v3(0, high - 2, -(pairs - 1) * apart - 18)
	round(Kit.Beam(folder, first, last, 11, Kit.Shade(BONE, -0.02), STONE), 11)
	Kit.Box(
		folder,
		CFrame.lookAt((first + last) / 2 + v3(0, 5.5, 0), last + v3(0, 5.5, 0)),
		v3(9, 2.4, (first - last).Magnitude * 0.8),
		Palette.Moss,
		MOSS
	)
	-- Moss hangs from the ridge, high over everybody's head
	for index = 1, 6 do
		local long = dice.Range(9, 20)
		local at = base * v3(dice.Range(-3, 3), high - 6 - long / 2, 14 - index * (pairs - 1) * apart / 6.4)
		Kit.Box(folder, CFrame.new(at), v3(1.6, long, 1.6), Kit.Shade(Palette.Moss, dice.Range(-0.1, 0.12)), MOSS)
	end
	RestRelics.Nest(folder, base * v3(0, high + 9, -apart), 5, true, dice)
	RestRelics.Sapling(folder, base * v3(2, high + 7, -apart * 2.4), 20, dice)
end

-- His face, turned to one side in the grass: brow, a closed eye, nose and mouth as broad as a road. Low enough to
-- walk up on. `base` is on the ground at the middle of the face, the chin towards +Z.
function RestRelics.Face(folder: Instance, base: CFrame, dice: Kit.Dice)
	local tone = Kit.Shade(BONE, -0.08)
	local dark = Color3.fromRGB(86, 82, 80)
	local function piece(frame: CFrame, size: Vector3, shade: number): Part
		return Kit.Box(folder, base * frame, size, Kit.Shade(tone, shade), STONE)
	end
	local skull = piece(CFrame.new(0, -9, -4) * CFrame.Angles(0.06, 0, 0.05), v3(66, 30, 84), 0)
	skull.Shape = Enum.PartType.Block
	piece(CFrame.new(0, 7, -20) * CFrame.Angles(0.1, 0, 0.05), v3(64, 7, 12), -0.1) -- brow
	piece(CFrame.new(0, 9, -2) * CFrame.Angles(0.24, 0, 0.05), v3(13, 13, 30), 0.07) -- nose
	for _, side in { -1, 1 } do
		piece(CFrame.new(side * 19, 6.6, -9) * CFrame.Angles(0, 0, 0.05), v3(19, 3, 11), 0.1) -- lid
		Kit.Box(folder, base * CFrame.new(side * 19, 6.7 + side * 1, -2.6), v3(21, 2.6, 1.6), dark)
		piece(CFrame.new(side * 22, 3.5, 12) * CFrame.Angles(0, 0, 0.05), v3(18, 7, 20), 0.03) -- cheek
	end
	Kit.Box(folder, base * CFrame.new(0, 6.4, 22) * CFrame.Angles(0, 0, 0.05), v3(25, 1.4, 2.2), dark)
	piece(CFrame.new(0, 2, 31) * CFrame.Angles(-0.2, 0, 0.05), v3(40, 10, 14), -0.04) -- chin
	-- Moss for hair and for a beard, a tree on his brow and a nest on the bridge of his nose
	for index = 0, 2 do
		Kit.Box(
			folder,
			base
				* CFrame.new(index * 22 - 22, 6.4 + index, -36 + (index % 2) * 5)
				* CFrame.Angles(0.1, index * 0.4, 0.05),
			v3(24, 3, 20),
			Kit.Shade(Palette.Moss, index * 0.05 - 0.05),
			MOSS
		)
	end
	RestRelics.Sapling(folder, base * v3(-20, 9, -27), 26, dice)
	RestRelics.Nest(folder, base * v3(1, 15, -10), 3.4, true, dice)
end

return table.freeze(RestRelics)
