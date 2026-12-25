--!strict
-- The oldest things of Giants' Rest: the sleepers who hold the rune stones between their hands, the ribs of the Eldest
-- that a golem walks through, his face in the grass, and what grows and nests on all of them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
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

local SET, NATURE = "WorldRest", "WorldNature"
local SAPLINGS = { { "Birch", 24 }, { "Blossom", 17 }, { "Birch", 24 }, { "Maple", 25 } } -- and how tall each model is
local v3 = Vector3.new

local RestRelics = {}

-- A young tree that found a hold on stone.
function RestRelics.Sapling(folder: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local kind = dice.Pick(SAPLINGS)
	local frame = CFrame.new(foot - v3(0, 1, 0))
		* CFrame.Angles(dice.Range(-0.12, 0.12), dice.Range(0, 6.2), dice.Range(-0.12, 0.12))
	Models.Place(folder, NATURE, kind[1] :: string, frame, height / (kind[2] :: number), { Shadow = true })
end

-- A nest of straw, `size` from its middle to its rim, with a white bird asleep in it and two eggs beside her.
function RestRelics.Nest(folder: Instance, at: Vector3, size: number, dice: Kit.Dice)
	local frame = CFrame.new(at - v3(0, size * 0.1, 0)) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0)
	Models.Place(folder, SET, "Nest", frame, size / 2.7, { Name = "Nest" })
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
	local high, wide, apart, pairs, thick = 96, 46, 46, 4, 10
	for pair = 0, pairs - 1 do
		local frame = base * CFrame.new(0, 0, -pair * apart)
		-- The ones at the ends are a little smaller, as on a real chest
		local share = if pair == 0 or pair == pairs - 1 then 0.94 else 1
		Models.Place(
			folder,
			SET,
			"Ribs",
			frame * CFrame.Angles(0, if pair % 2 == 0 then 0 else math.pi, 0),
			share,
			{ Name = "Giant", Tint = RestGiants.Tones.Warm, Shadow = true }
		)
		for _, side in { -1, 1 } do
			local points = {
				frame * v3(side * wide * share * 0.98, -6, 0),
				frame * v3(side * wide * share * 1.1, high * share * 0.36, 0),
				frame * v3(side * wide * share * 0.94, high * share * 0.7, 0),
				frame * v3(0, high * share, 0),
			}
			for index = 1, 3 do
				local from, to = points[index], points[index + 1]
				RestGiants.Solid(
					folder,
					CFrame.lookAt((from + to) / 2, to, Vector3.zAxis),
					v3(thick, thick, (to - from).Magnitude + 3)
				)
			end
		end
	end
	RestRelics.Nest(folder, base * v3(0, high + 9, -apart), 5, dice)
	RestRelics.Sapling(folder, base * v3(2, high + 7, -apart * 2.4), 20, dice)
end

-- His face, turned to the sky in the grass: brow, closed eyes, nose and mouth as broad as a road. Low enough to
-- walk up on. `base` is on the ground at the middle of the face, the chin towards +Z.
function RestRelics.Face(folder: Instance, base: CFrame, dice: Kit.Dice)
	Models.Place(
		folder,
		SET,
		"Face",
		base * CFrame.Angles(0, 0, 0.05),
		1,
		{ Name = "Giant", Tint = RestGiants.Tones.Warm, Shadow = true }
	)
	RestGiants.Solid(folder, base * CFrame.new(0, -9, -4) * CFrame.Angles(0.06, 0, 0.05), v3(60, 30, 78))
	RestGiants.Solid(folder, base * CFrame.new(0, 7, -20) * CFrame.Angles(0.1, 0, 0.05), v3(60, 7, 12))
	RestGiants.Solid(folder, base * CFrame.new(0, 8, -2) * CFrame.Angles(0.2, 0, 0.05), v3(11, 13, 28))
	RestRelics.Sapling(folder, base * v3(-20, 9, -27), 26, dice)
	RestRelics.Nest(folder, base * v3(1, 15, -10), 3.4, dice)
end

return table.freeze(RestRelics)
