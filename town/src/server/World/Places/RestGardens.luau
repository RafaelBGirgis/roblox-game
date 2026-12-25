--!strict
-- What grew over Giants' Rest while its giants slept: ivy and banks of moss on the sleepers, their gardens gone wild,
-- moss cushions, mist flowers in the hollows, what the tiny people bring them, and the pool the Eldest looks into.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local RestGiants = require(script.Parent.RestGiants)
local RestRelics = require(script.Parent.RestRelics)
local Land = require(ReplicatedStorage.Shared.World.Land)

type Open = (x: number, z: number, radius: number) -> boolean

local rgb = Color3.fromRGB
local v3 = Vector3.new
local FUZZ: Kit.Props = { Name = "Moss", Material = Enum.Material.Grass }
local IVY: Kit.Props = { Name = "Ivy", Material = Enum.Material.Grass }
local POT: Kit.Props = { Name = "Urn", Material = Enum.Material.Slate, Collide = true, Shadow = true }
local SLAB: Kit.Props = { Material = Enum.Material.Slate }
local GLOW: Kit.Props = { Name = "Candle", Material = Enum.Material.Neon }
local HAZE: Kit.Props = { Name = "Mist", Transparency = 0.35 }
local STAR: Kit.Props = { Name = "MistFlower", Material = Enum.Material.Neon, Transparency = 0.1 }
local CALM: Kit.Props = { Name = "Pool", Material = Enum.Material.Glass }

local VINE = rgb(70, 128, 78)
local BANK = { rgb(108, 168, 86), rgb(126, 178, 84), rgb(96, 158, 98) }
local CUSHION = { rgb(92, 158, 104), rgb(176, 208, 96), rgb(78, 142, 110), rgb(140, 190, 88) }
local CARPET = { rgb(238, 240, 250), rgb(196, 176, 240), rgb(248, 206, 222), rgb(250, 234, 160) }
local BLOOM = { rgb(255, 255, 255), rgb(190, 160, 246), rgb(255, 190, 214), rgb(160, 190, 250) }
local MIST = { rgb(224, 234, 255), rgb(206, 222, 250), rgb(236, 228, 255) }
local CLAY = rgb(196, 132, 96)
local SOIL = rgb(88, 66, 58)
local POOL = rgb(116, 176, 212)
local MIRROR = rgb(168, 196, 214) -- the Eldest's pale stone, seen in blue water
local SHADE = rgb(70, 108, 142)

local RestGardens = {}

-- The land has come up round a sleeper: a bank of moss where the body meets the ground, so nobody sees a flat
-- underside, and ivy with blossoms hanging from one shoulder (`side` -1 or 1, 0 for none).
function RestGardens.Overgrow(folder: Instance, body: RestGiants.Body, side: number, dice: Kit.Dice)
	local u = body.Size
	for index, frame in { body.Hips, body.Chest } do
		local ground = Field.At(frame.X, frame.Z)
		if frame.Y - ground.Y > 1.5 * u then
			continue
		end
		-- A big ball, deep down: only its cap is seen, about 1.5 units across and a third of one high
		local out = frame.RightVector * (if index == 1 then 1 else -1) * u * dice.Range(0.5, 0.9)
		local at = Field.At(frame.X + out.X, frame.Z + out.Z)
		local radius = u * dice.Range(2.2, 2.7)
		Kit.Ball(folder, at - v3(0, radius - u * dice.Range(0.3, 0.42), 0), radius, dice.Pick(BANK), FUZZ)
	end
	if side == 0 then
		return
	end
	local top = RestRelics.Shoulder(body, side)
	local away = body.Chest.RightVector * side
	Kit.Ball(folder, top - v3(0, u * 0.18, 0) + away * u * 0.2, u * 0.5, VINE, IVY)
	local color = dice.Pick(BLOOM)
	for index = -1, 1, 2 do
		local from = top + away * u * 0.62 + body.Chest.LookVector * index * u * 0.34 - v3(0, u * 0.3, 0)
		local floor = Land.HeightAt(from.X, from.Z) + 1.5
		local long = math.min(u * dice.Range(0.7, 1.25), from.Y - floor)
		if long < 4 then
			continue
		end
		local to = from - v3(0, long, 0) + away * u * 0.08
		Kit.Beam(folder, from, to, u * 0.09, Kit.Shade(VINE, index * 0.06), IVY)
		Kit.Ball(folder, to, u * 0.11, color, { Name = "Blossom" })
		Kit.Ball(folder, from:Lerp(to, 0.45) + away * u * 0.06, u * 0.08, color, { Name = "Blossom" })
	end
end

-- A giant's garden gone wild: her urn fell over and what was in it ran off in three long beds, each in its own colour.
function RestGardens.Garden(folder: Instance, x: number, z: number, size: number, dice: Kit.Dice)
	local angle = dice.Range(0, math.pi * 2)
	local base = Field.Frame(x, z, angle, 0.4)
	-- The urn on its side, half in the ground, with dark soil in its mouth
	local urn = base * CFrame.new(-size * 0.9, size * 0.14, 0) * CFrame.Angles(0, 0, 0.12)
	local pot = Kit.Box(folder, urn, v3(size * 0.62, size * 0.5, size * 0.5), CLAY, POT)
	pot.Shape = Enum.PartType.Cylinder
	local rim = Kit.Box(folder, urn * CFrame.new(size * 0.31, 0, 0), v3(size * 0.08, size * 0.6, size * 0.6), CLAY, POT)
	rim.Shape = Enum.PartType.Cylinder
	local mouth = Kit.Box(folder, urn * CFrame.new(size * 0.34, 0, 0), v3(size * 0.04, size * 0.44, size * 0.44), SOIL)
	mouth.Shape = Enum.PartType.Cylinder
	for bed = -1, 1 do
		local color = BLOOM[(bed + 1) % #BLOOM + 1]
		local long = size * dice.Range(1.1, 1.6)
		local row = base
			* CFrame.Angles(0, bed * 0.34 + dice.Range(-0.06, 0.06), 0)
			* CFrame.new(long * 0.5 - size * 0.35, -size * 0.16, 0)
		local green = Kit.Box(folder, row, v3(long, size * 0.44, size * 0.44), Kit.Shade(VINE, 0.1 + bed * 0.05), FUZZ)
		green.Shape = Enum.PartType.Cylinder
		for index = 1, 2 do
			local at = row * v3(long * (index * 0.42 - 0.6) + dice.Range(-2, 2), size * 0.2, dice.Range(-2, 2))
			Kit.Ball(folder, at, size * dice.Range(0.15, 0.21), color, { Name = "Blossom" })
		end
	end
end

-- Cushions of moss, round and soft: one big, one or two small ones leaning on it, and a white bird's nest on some.
function RestGardens.Cushions(folder: Instance, x: number, z: number, size: number, nest: boolean, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi * 2)
	local count = if size > 12.5 then 3 else 2
	for index = 0, count - 1 do
		local radius = if index == 0 then size else size * dice.Range(0.42, 0.66)
		local out = if index == 0 then 0 else size * 0.95
		local angle = turn + index * 2.2
		local at = Field.At(x + math.cos(angle) * out, z + math.sin(angle) * out)
		Kit.Ball(folder, at - v3(0, radius * 0.28, 0), radius, CUSHION[index % #CUSHION + 1], FUZZ)
		if index == 0 and nest then
			RestRelics.Nest(folder, at + v3(0, radius * 0.69, 0), 3.4, true, dice)
		end
	end
end

-- A lawn that nobody mows turns into a carpet of one small flower: two flat patches of one colour, lying on the slope.
function RestGardens.Carpet(folder: Instance, x: number, z: number, size: number, color: Color3, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi * 2)
	for index = 0, 1 do
		local out = if index == 0 then 0 else size * dice.Range(1.0, 1.3)
		local angle = turn + index * dice.Range(1.6, 2.6)
		local wide = if index == 0 then size else size * dice.Range(0.45, 0.7)
		local frame = Field.Frame(x + math.cos(angle) * out, z + math.sin(angle) * out, angle)
		Kit.Disc(folder, frame * CFrame.new(0, -0.5, 0), wide, 1, Kit.Shade(color, -index * 0.03), { Name = "Carpet" })
	end
end

-- Flowers so fine and pale that a hollow full of them looks like mist. Their hearts glow at night.
function RestGardens.Mist(folder: Instance, x: number, z: number, size: number, dice: Kit.Dice)
	for index = 0, 1 do
		local angle = dice.Range(0, math.pi * 2)
		local out = if index == 0 then 0 else size * dice.Range(0.6, 0.85)
		local wide = if index == 0 then size else size * dice.Range(0.5, 0.7)
		local frame = Field.Frame(x + math.cos(angle) * out, z + math.sin(angle) * out, angle)
		Kit.Disc(folder, frame * CFrame.new(0, 0.9 + index * 0.5, 0), wide, 0.7, MIST[index + 1], HAZE)
		local heart = frame * v3(dice.Range(-0.5, 0.5) * wide, 2.4 + index * 0.5, dice.Range(-0.5, 0.5) * wide)
		Kit.Ball(folder, heart, dice.Range(0.7, 1.1), MIST[index + 1], STAR)
	end
end

-- What the tiny people bring a sleeper: a flat stone, candles, a bowl of berries and a ladder that was far too short.
function RestGardens.Offering(folder: Instance, x: number, z: number, way: Vector3, dice: Kit.Dice)
	local base = CFrame.lookAt(Field.At(x, z), Field.At(x, z) + v3(way.X, 0, way.Z))
	Kit.Box(folder, base * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0.2, 0), v3(7, 0.8, 4.6), rgb(200, 196, 186), SLAB)
	for index = -1, 1, 2 do
		local tall = dice.Range(1.1, 2.4)
		local foot = base * v3(index * 2.2, 0.7, 0.6 + index * 0.5)
		Kit.Drum(folder, foot, 0.42, tall, Palette.Lace)
		Kit.Ball(folder, foot + v3(0, tall + 0.4, 0), 0.5, Palette.Glow, GLOW)
	end
	Kit.Drum(folder, base * v3(0.4, 0.7, -1.1), 1.1, 0.5, CLAY)
	Kit.Ball(folder, base * v3(0.4, 1.3, -1.1), 0.75, rgb(214, 72, 92), { Name = "Berries" })
	Kit.Beam(folder, base * v3(4.6, 0, 0), base * v3(4.6, 6.5, -2.6), 0.7, Palette.Fence, { Name = "Ladder" })
end

-- The pool at the chin of the Eldest: so calm that his face lies in it a second time. `face` is the frame his face
-- was built on (chin to its +Z); the pool is `radius` wide and begins `gap` studs past the chin.
function RestGardens.Pool(folder: Instance, face: CFrame, gap: number, radius: number, dice: Kit.Dice)
	local middle = face * v3(0, 0, 38 + gap + radius)
	local base = CFrame.new(Field.At(middle.X, middle.Z))
	Kit.Disc(folder, base * CFrame.new(0, -0.6, 0), radius + 3.5, 1, Kit.Shade(Palette.Sand, 0.04), SLAB)
	Kit.Disc(folder, base * CFrame.new(0, -0.4, 0), radius, 1, POOL, CALM)
	-- The face again, the other way up and half as big: chin at the near shore, brow and mossy hair far out
	local function mirrored(aside: number, along: number, size: Vector3, color: Color3): Part
		return Kit.Box(folder, base * CFrame.new(aside, 0.66, along - radius * 0.78), size, color, { Name = "Mirror" })
	end
	Kit.Disc(folder, base * CFrame.new(0, 0.56, radius * 0.06), radius * 0.66, 0.06, MIRROR, { Name = "Mirror" })
	mirrored(0, 6, v3(18, 0.06, 7), Kit.Shade(MIRROR, -0.04)) -- chin
	mirrored(0, 9, v3(11, 0.1, 1.1), SHADE) -- mouth
	mirrored(0, 19.5, v3(6, 0.1, 13), Kit.Shade(MIRROR, 0.1)) -- nose
	for _, side in { -1, 1 } do
		mirrored(side * 9, 21.5, v3(9.5, 0.1, 1.2), SHADE) -- closed eyes
	end
	mirrored(0, 28, v3(29, 0.1, 4.6), Kit.Shade(MIRROR, -0.12)) -- brow
	Kit.Disc(
		folder,
		base * CFrame.new(0, 0.6, radius * 0.6),
		radius * 0.36,
		0.06,
		rgb(104, 164, 132),
		{ Name = "Mirror" }
	)
	-- Stones the tiny people sit on to look, a lily, and a candle that is also there twice
	for index = 1, 3 do
		local angle = 0.5 + index * 1.9
		local at = base * v3(math.cos(angle) * (radius + 2), 0, math.sin(angle) * (radius + 2))
		Kit.Ball(folder, at, dice.Range(2.2, 3.6), rgb(214, 208, 190), SLAB)
	end
	local lily = base * CFrame.new(radius * 0.66, 0.62, -radius * 0.3)
	Kit.Disc(folder, lily, 3.2, 0.2, rgb(96, 170, 96))
	Kit.Ball(folder, lily * v3(0.6, 1, 0.4), 1.1, BLOOM[3], { Name = "Blossom" })
	local shore = base * v3(-radius * 0.5, 0.2, -radius - 1.4)
	Kit.Drum(folder, shore, 0.5, 2.2, Palette.Lace)
	Kit.Ball(folder, shore + v3(0, 2.7, 0), 0.6, Palette.Glow, GLOW)
	Kit.Ball(folder, shore + v3(0.5, 0.5, 4.2), 0.5, Palette.Glow, GLOW)
end

-- Ivy on the great face itself, and the tiny people's way up it: a ladder to the cheek and candles on the lip.
function RestGardens.FaceGrown(folder: Instance, face: CFrame, dice: Kit.Dice)
	Kit.Ball(folder, face * v3(-36, -11, 14), 20, BANK[1], FUZZ)
	Kit.Ball(folder, face * v3(37, -12, -22), 22, BANK[3], FUZZ)
	local color = BLOOM[2]
	for index = 0, 2 do
		local from = face * v3(33.4, 6.2, -30 + index * 17)
		local to = from - v3(-0.6, dice.Range(4.5, 6.2), 0)
		Kit.Beam(folder, from, to, 2.2, Kit.Shade(VINE, index * 0.05), IVY)
		Kit.Ball(folder, to, 1.7, color, { Name = "Blossom" })
	end
	Kit.Box(folder, face * CFrame.new(29, 6.3, -14) * CFrame.Angles(0, 0.2, 0.05), v3(11, 1.2, 40), VINE, IVY)
	Kit.Beam(folder, face * v3(-36, 0, 20), face * v3(-31.5, 7.4, 16), 0.8, Palette.Fence, { Name = "Ladder" })
	for index = -1, 1 do
		local foot = face * v3(index * 5, 7.2, 25.5)
		Kit.Drum(folder, foot, 0.45, 1.4 + (index % 2) * 0.7, Palette.Lace)
		Kit.Ball(folder, foot + v3(0, 2 + (index % 2) * 0.7, 0), 0.52, Palette.Glow, GLOW)
	end
end

-- The lawn round one sleeper, where nothing else may be scattered: a carpet of flowers and cushions of moss on the
-- two best free spots about him. `free` says where the runners, the rune stones and the roads are not.
function RestGardens.Around(folder: Instance, body: RestGiants.Body, color: Color3, free: Open, dice: Kit.Dice)
	local u, placed = body.Size, 0
	local first = dice.Range(0, math.pi * 2)
	for index = 0, 6 do
		local angle = first + index * 2.4
		local x = body.Chest.X + math.cos(angle) * u * 3.5
		local z = body.Chest.Z + math.sin(angle) * u * 3.5
		if placed < 2 and Land.HeightAt(x, z) > 1 and Land.SlopeAt(x, z) < 0.25 and free(x, z, 24) then
			placed += 1
			if placed == 1 then
				RestGardens.Carpet(folder, x, z, u * 0.8, color, dice)
			else
				RestGardens.Cushions(folder, x, z, u * 0.5, false, dice)
			end
		end
	end
end

-- All over the region, in clusters with quiet lawn between: gardens on level ground, cushions where it is rough,
-- mist flowers where the ground is lower than all around.
function RestGardens.Grow(folder: Instance, dice: Kit.Dice, isOpen: Open)
	local gardens, made = Kit.Folder(folder, "WildGardens"), 0
	Field.Scatter("Rest", dice, { Apart = 150, Radius = 40, Slope = 0.12 }, function(at: Vector3)
		if made < 4 and dice.Range(0, 1) < 0.5 and isOpen(at.X, at.Z, 40) then
			made += 1
			RestGardens.Garden(gardens, at.X, at.Z, dice.Range(22, 28), dice)
		end
	end)
	local cushions, count = Kit.Folder(folder, "MossCushions"), 0
	Field.Scatter("Rest", dice, { Apart = 120, Radius = 22, Slope = 0.32 }, function(at: Vector3, slope: number)
		-- Moss likes the rough ground and the shade of the hills
		if count < 4 and (slope > 0.1 or dice.Range(0, 1) < 0.3) and isOpen(at.X, at.Z, 22) then
			count += 1
			RestGardens.Cushions(cushions, at.X, at.Z, dice.Range(9, 16), count % 5 == 1, dice)
		end
	end)
	local carpets, lawns = Kit.Folder(folder, "Carpets"), 0
	Field.Scatter("Rest", dice, { Apart = 105, Radius = 30, Slope = 0.2 }, function(at: Vector3)
		if lawns < 3 and dice.Range(0, 1) < 0.45 and isOpen(at.X, at.Z, 26) then
			lawns += 1
			RestGardens.Carpet(carpets, at.X, at.Z, dice.Range(14, 24), CARPET[lawns % #CARPET + 1], dice)
		end
	end)
	local mist, hollows = Kit.Folder(folder, "MistFlowers"), 0
	Field.Scatter("Rest", dice, { Apart = 80, Radius = 20, Slope = 0.16 }, function(at: Vector3)
		local around = 0
		for index = 1, 6 do
			local angle = index * math.pi / 3
			around += Land.HeightAt(at.X + math.cos(angle) * 70, at.Z + math.sin(angle) * 70) / 6
		end
		if hollows < 6 and around - at.Y > 1.6 and isOpen(at.X, at.Z, 20) then
			hollows += 1
			RestGardens.Mist(mist, at.X, at.Z, dice.Range(15, 24), dice)
		end
	end)
end

return table.freeze(RestGardens)
