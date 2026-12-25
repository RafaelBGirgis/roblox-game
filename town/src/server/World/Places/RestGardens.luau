--!strict
-- What grew over Giants' Rest while its giants slept: ivy and banks of moss on the sleepers, their gardens gone wild,
-- moss cushions, mist flowers in the hollows, what the tiny people bring them, and the pool the Eldest looks into.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local RestGiants = require(script.Parent.RestGiants)
local RestRelics = require(script.Parent.RestRelics)
local Models = require(ReplicatedStorage.Shared.Models)
local Land = require(ReplicatedStorage.Shared.World.Land)

type Open = (x: number, z: number, radius: number) -> boolean

local rgb = Color3.fromRGB
local v3 = Vector3.new
local SET, NATURE = "WorldRest", "WorldNature"
local CARPET = { rgb(255, 255, 255), rgb(206, 184, 255), rgb(255, 206, 226), rgb(255, 240, 160) }
local BLOOM = { rgb(255, 255, 255), rgb(200, 168, 255), rgb(255, 188, 214), rgb(168, 198, 255) }
local MIST = { rgb(255, 255, 255), rgb(236, 244, 255), rgb(250, 240, 255) }
local BANK = 20 -- half as wide as the model of a bank of moss is

local RestGardens = {}

local function moss(folder: Instance, frame: CFrame, wide: number, high: number)
	Models.Place(folder, SET, "MossBank", frame, v3(wide / BANK, high / 7, wide / BANK), { Name = "Moss" })
end

-- Vines hang from `from` down to `to`, flat against what is on the other side of `away`
local function vine(folder: Instance, from: Vector3, to: Vector3, away: Vector3)
	local scale = (from.Y - to.Y) / 9.8
	local flat = v3(away.X, 0, away.Z)
	local way = if flat.Magnitude < 0.05 then -Vector3.zAxis else flat.Unit
	local across = math.min(scale, 1.6) * 1.4
	Models.Place(folder, NATURE, "Vine", CFrame.lookAt(to, to + way), v3(across, scale, across), { Name = "Ivy" })
end

-- The land has come up round a sleeper: a bank of moss where the body meets the ground, so nobody sees a flat
-- underside, and vines hanging from one shoulder (`side` -1 or 1, 0 for none).
function RestGardens.Overgrow(folder: Instance, body: RestGiants.Body, side: number, dice: Kit.Dice)
	local u = body.Size
	for index, frame in { body.Hips, body.Chest } do
		local ground = Field.At(frame.X, frame.Z)
		if frame.Y - ground.Y > 1.5 * u then
			continue
		end
		local out = frame.RightVector * (if index == 1 then 1 else -1) * u * dice.Range(0.5, 0.9)
		moss(
			folder,
			Field.Frame(frame.X + out.X, frame.Z + out.Z, dice.Range(0, 6.2)),
			u * dice.Range(1.5, 1.8),
			u * dice.Range(0.35, 0.5)
		)
	end
	if side == 0 then
		return
	end
	local top = RestRelics.Shoulder(body, side)
	local away = body.Chest.RightVector * side
	Models.Place(
		folder,
		NATURE,
		"Flowers",
		CFrame.new(top + v3(0, u * 0.08, 0)),
		u * 0.2,
		{ Name = "Blossom", Tint = dice.Pick(BLOOM) }
	)
	for index = -1, 1, 2 do
		local from = top + away * u * 0.68 + body.Chest.LookVector * index * u * 0.34 - v3(0, u * 0.2, 0)
		local floor = Land.HeightAt(from.X, from.Z) + 1.5
		local long = math.min(u * dice.Range(0.8, 1.3), from.Y - floor)
		if long >= 4 then
			vine(folder, from, from - v3(0, long, 0), away)
		end
	end
end

-- A giant's garden gone wild: her urn fell over and what was in it ran off in three long beds, each in its own colour.
function RestGardens.Garden(folder: Instance, x: number, z: number, size: number, dice: Kit.Dice)
	local base = Field.Frame(x, z, dice.Range(0, math.pi * 2))
	local urn = base * CFrame.new(-size * 0.9, -size * 0.02, 0)
	Models.Place(folder, SET, "Urn", urn, size / 24, { Name = "Urn", Shadow = true })
	Kit.Box(
		folder,
		urn * CFrame.new(0, size * 0.14, 0),
		v3(0.6, 0.5, 0.5) * size,
		rgb(255, 255, 255),
		{ Name = "Urn", Collide = true, Transparency = 1 }
	)
	for bed = -1, 1 do
		local long = size * dice.Range(1.1, 1.6)
		local turned = base * CFrame.Angles(0, bed * 0.34 + dice.Range(-0.06, 0.06), 0)
		for index = 0, 1 do
			local row = turned * v3(long * (0.28 + index * 0.44) - size * 0.35, 0, 0)
			Models.Place(
				folder,
				NATURE,
				"Carpet",
				Field.Frame(row.X, row.Z, dice.Range(0, 6.2)),
				size * (0.052 - index * 0.008),
				{ Name = "Bed", Tint = BLOOM[(bed + 1) % #BLOOM + 1] }
			)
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
		moss(
			folder,
			Field.Frame(x + math.cos(angle) * out, z + math.sin(angle) * out, angle, 0.6),
			radius,
			radius * 0.62
		)
		if index == 0 and nest then
			RestRelics.Nest(folder, Field.At(x, z) + v3(0, radius * 0.6, 0), 3.4, dice)
		end
	end
end

-- A lawn that nobody mows turns into a carpet of one small flower: patches of one colour, lying on the slope.
function RestGardens.Carpet(folder: Instance, x: number, z: number, size: number, color: Color3, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi * 2)
	for index = 0, 3 do
		local out = if index == 0 then 0 else size * dice.Range(0.6, 0.85)
		local angle = turn + index * 2.1
		Models.Place(
			folder,
			NATURE,
			"Carpet",
			Field.Frame(x + math.cos(angle) * out, z + math.sin(angle) * out, angle),
			size * (if index == 0 then 0.1 else dice.Range(0.05, 0.075)),
			{ Name = "Carpet", Tint = color }
		)
	end
end

-- Flowers so fine and pale that a hollow full of them looks like mist. Their hearts glow at night.
function RestGardens.Mist(folder: Instance, x: number, z: number, size: number, dice: Kit.Dice)
	Models.Place(
		folder,
		SET,
		"Mist",
		Field.Frame(x, z, dice.Range(0, math.pi * 2)),
		v3(size / 18, 1.2, size / 18),
		{ Name = "MistFlower", Tint = dice.Pick(MIST), Transparency = 0.2 }
	)
end

-- What the tiny people bring a sleeper: a flat stone, candles, a bowl of berries and a ladder that was far too short.
function RestGardens.Offering(folder: Instance, x: number, z: number, way: Vector3)
	local at = Field.At(x, z)
	Models.Place(folder, SET, "Offering", CFrame.lookAt(at, at + v3(way.X, 0, way.Z)), 1.2, { Name = "Offering" })
end

-- The pool at the chin of the Eldest: so calm that his face lies in it a second time. `face` is the frame his face
-- was built on (chin to its +Z); the pool is `radius` wide and begins `gap` studs past the chin.
function RestGardens.Pool(folder: Instance, face: CFrame, gap: number, radius: number)
	local middle = face * v3(0, 0, 38 + gap + radius)
	local base = CFrame.new(Field.At(middle.X, middle.Z))
	Models.Place(
		folder,
		SET,
		"Kerb",
		base * CFrame.new(0, -0.8, 0),
		v3((radius + 1.5) / 15.6, 0.9, (radius + 1.5) / 15.6),
		{ Shadow = true }
	)
	Kit.Disc(
		folder,
		base * CFrame.new(0, -0.4, 0),
		radius,
		1,
		rgb(104, 196, 236),
		{ Name = "Pool", Material = Enum.Material.Glass }
	)
	-- The face again, half as big and flat on the water: chin at the near shore, brow and mossy hair far out
	Models.Place(
		folder,
		SET,
		"Face",
		base * CFrame.new(0, 0.62, -radius * 0.08) * CFrame.Angles(0, math.pi, 0),
		v3(0.42, 0.003, 0.42),
		{ Name = "Mirror", Tint = rgb(176, 222, 255), Transparency = 0.35 }
	)
	for index = 0, 1 do
		Models.Place(
			folder,
			NATURE,
			"Lily",
			base * CFrame.new(radius * (0.68 - index * 1.3), 0.5, radius * (index * 0.9 - 0.34)),
			1.1,
			{ Name = "Lily" }
		)
		local reeds = base * v3(radius * (index * 1.7 - 0.9), 0, radius * (0.75 - index * 0.3))
		Models.Place(folder, NATURE, "Reeds", CFrame.new(Field.At(reeds.X, reeds.Z)), 1.5)
	end
	Models.Place(folder, SET, "Candles", base * CFrame.new(-radius * 0.4, 0, -radius - 3.6), 1)
end

-- Moss and vines on the great face itself, and what the tiny people bring him, and their candles on his lip.
function RestGardens.FaceGrown(folder: Instance, face: CFrame)
	for _, side in { -1, 1 } do
		local at = face * v3(side * 37, 0, if side < 0 then 14 else -22)
		moss(folder, Field.Frame(at.X, at.Z, side), 17, 7)
	end
	Models.Place(folder, NATURE, "Flowers", face * CFrame.new(27, 5.6, -30), 3.4, { Name = "Blossom", Tint = BLOOM[2] })
	local gift = face * v3(-35, 0, 45)
	RestGardens.Offering(folder, gift.X, gift.Z, -face.RightVector)
	Models.Place(folder, SET, "Candles", face * CFrame.new(0, 7.4, 26), 1)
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
		if lawns < 2 and dice.Range(0, 1) < 0.45 and isOpen(at.X, at.Z, 26) then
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
		if hollows < 5 and around - at.Y > 1.6 and isOpen(at.X, at.Z, 20) then
			hollows += 1
			RestGardens.Mist(mist, at.X, at.Z, dice.Range(15, 24), dice)
		end
	end)
end

return table.freeze(RestGardens)
