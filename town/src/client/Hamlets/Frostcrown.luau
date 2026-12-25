--!strict
-- Mittens, the hamlet at the foot of the Frostcrown: round stone huts under roofs that look like knitted hats with a
-- bobble on top, wool on every line, and in the end the Great Mitten that waves at the whole mountain.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local HamletKit = require(script.Parent.Parent.HamletKit)

local rgb = Color3.fromRGB
local STONE = rgb(186, 192, 208)
local STONE_DARK = rgb(132, 138, 160)
local WOOD = rgb(146, 98, 64)
local SNOW = rgb(244, 248, 255)
local ICE = rgb(170, 228, 250)
local RED = rgb(226, 84, 70)
local GLOW = rgb(255, 214, 130)
local FIRE = rgb(255, 150, 60)
-- wool: every roof, hat and mitten is one of these
local WOOL = { RED, rgb(64, 168, 176), rgb(240, 184, 72), rgb(150, 110, 200), rgb(236, 120, 150) }

-- A frame on the ground, `x` to the side and `z` behind the hamlet's middle, turned by `turn`.
local function spot(base: CFrame, x: number, z: number, turn: number?): CFrame
	local at = base * Vector3.new(x, 0, z)
	return CFrame.new(at.X, Land.HeightAt(at.X, at.Z), at.Z) * base.Rotation * CFrame.Angles(0, turn or 0, 0)
end

-- A round hut whose roof is a knitted hat: brim, crown and bobble. Its door looks at the square. 7 parts.
local function hut(folder: Folder, base: CFrame, x: number, z: number, wide: number, wool: Color3)
	local frame = spot(base, x, z, math.atan2(x, z)) -- the front (-Z) turns to the middle
	local high = wide * 0.62
	HamletKit.House(folder, frame, Vector3.new(wide, high, wide), STONE, wool, {
		Round = true,
		Roof = "Cone",
		RoofHeight = wide * 0.8,
		Overhang = 0.5,
		Door = WOOD,
		Window = GLOW,
		Material = Enum.Material.Slate,
		RoofMaterial = Enum.Material.Fabric,
	})
	HamletKit.Drum(folder, frame * CFrame.new(0, high + 0.3, 0), 0.6, wide + 1.3, SNOW, { Name = "Brim" })
	HamletKit.Ball(folder, frame * CFrame.new(0, high + wide * 0.8 + 0.5, 0), wide * 0.34, SNOW, { Name = "Bobble" })
end

-- A tent of the first camp: two hides leaning on each other. 2 parts.
local function tent(folder: Folder, base: CFrame, x: number, z: number, wool: Color3)
	local frame = spot(base, x, z, math.atan2(x, z))
	HamletKit.House(folder, frame, Vector3.new(4.4, 0.2, 5), WOOD, wool, {
		Roof = "Gable",
		RoofHeight = 3.4,
		Overhang = 0,
		RoofMaterial = Enum.Material.Fabric,
	})
end

-- A fire in a ring of stones, the flame glows at night. 5 parts.
local function fire(folder: Folder, frame: CFrame)
	for index = 1, 3 do
		local angle = index * math.pi * 2 / 3
		HamletKit.Ball(folder, frame * CFrame.new(math.cos(angle) * 1.1, 0.3, math.sin(angle) * 1.1), 0.9, STONE_DARK)
	end
	HamletKit.Ball(folder, frame * CFrame.new(0, 0.6, 0), 1.3, FIRE, { Name = "Light", Material = Enum.Material.Neon })
	HamletKit.Ball(folder, frame * CFrame.new(0.2, 2.6, 0), 1, SNOW, { Name = "Bob", Transparency = 0.5 })
end

-- A washing line of mittens between two posts: what the place is named for. 3 parts and one for each mitten.
local function line(folder: Folder, from: CFrame, to: CFrame, mittens: number, dice: HamletKit.Dice)
	local up = Vector3.new(0, 3.2, 0)
	HamletKit.Beam(folder, from.Position, from.Position + up, 0.2, WOOD)
	HamletKit.Beam(folder, to.Position, to.Position + up, 0.2, WOOD)
	HamletKit.Beam(folder, from.Position + up, to.Position + up, 0.08, SNOW)
	for index = 1, mittens do
		local at = (from.Position + up):Lerp(to.Position + up, index / (mittens + 1))
		HamletKit.Box(
			folder,
			CFrame.lookAt(at - Vector3.new(0, 0.6, 0), to.Position + up - Vector3.new(0, 0.6, 0))
				* CFrame.Angles(0, 0, dice.Range(-0.2, 0.2)),
			Vector3.new(0.3, 1.1, 0.8),
			dice.Pick(WOOL),
			{ Name = "Mitten", Material = Enum.Material.Fabric }
		)
	end
end

-- People in knitted hats; every third one hops. 3 parts each.
local function folk(folder: Folder, base: CFrame, places: { { number } }, dice: HamletKit.Dice)
	for index, place in places do
		-- a third number: on the square or the ice, which stand that much over the ground
		local frame = spot(base, place[1], place[2], dice.Range(-math.pi, math.pi)) * CFrame.new(0, place[3] or 0, 0)
		HamletKit.Folk(folder, frame, dice.Pick(WOOL), {
			Hat = dice.Pick(WOOL),
			Height = dice.Range(1.4, 1.8),
			Name = if index % 3 == 0 then "Bob" else nil,
		})
	end
end

-- A snow golem the people built of their big friend: three balls and a stone nose. 4 parts.
local function snowGolem(folder: Folder, frame: CFrame, size: number)
	HamletKit.Ball(folder, frame * CFrame.new(0, size * 0.45, 0), size, SNOW)
	HamletKit.Ball(folder, frame * CFrame.new(0, size * 1.15, 0), size * 0.72, SNOW)
	HamletKit.Ball(folder, frame * CFrame.new(0, size * 1.68, 0), size * 0.5, SNOW)
	HamletKit.Ball(folder, frame * CFrame.new(0, size * 1.68, -size * 0.27), size * 0.16, STONE_DARK)
end

-- The Great Mitten: a red mitten as tall as a house of giants on a mast, its thumb out, a lantern in its palm, and
-- lines of little flags down to the ground. Seen from the road and from half way up the mountain. 20 parts.
local function greatMitten(folder: Folder, base: CFrame, dice: HamletKit.Dice)
	local frame = spot(base, 0, 23)
	HamletKit.Drum(folder, frame * CFrame.new(0, 1.5, 0), 3, 9, STONE_DARK, { Material = Enum.Material.Slate })
	HamletKit.Drum(folder, frame * CFrame.new(0, 4, 0), 2, 6.5, STONE, { Material = Enum.Material.Slate })
	HamletKit.Drum(folder, frame * CFrame.new(0, 22, 0), 34, 2, WOOD, { Material = Enum.Material.Wood })
	local wool: HamletKit.Props = { Material = Enum.Material.Fabric }
	local cuff = frame * CFrame.new(0, 40, 0)
	HamletKit.Box(folder, cuff, Vector3.new(13, 5, 6.5), SNOW, wool)
	HamletKit.Box(folder, cuff * CFrame.new(0, 0, 0), Vector3.new(13.3, 1.2, 6.8), WOOL[2], wool)
	HamletKit.Box(folder, cuff * CFrame.new(0, 9.5, 0), Vector3.new(15, 14, 6), RED, wool)
	-- the round finger end: a drum lying front to back
	HamletKit.Box(
		folder,
		cuff * CFrame.new(0, 16.5, 0) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new(6, 15, 15),
		RED,
		{ Material = Enum.Material.Fabric, Shape = Enum.PartType.Cylinder }
	)
	-- the thumb, stuck out to the side
	HamletKit.Box(folder, cuff * CFrame.new(9.2, 8.5, 0) * CFrame.Angles(0, 0, -0.5), Vector3.new(5, 9, 5), RED, wool)
	HamletKit.Ball(folder, cuff * CFrame.new(11.4, 12.4, 0), 5, RED, wool)
	-- a snowflake of three bars on the palm, and the lantern in its middle
	for turn = 0, 2 do
		HamletKit.Box(
			folder,
			cuff * CFrame.new(0, 12, -3.1) * CFrame.Angles(0, 0, turn * math.pi / 3),
			Vector3.new(8, 1, 0.3),
			SNOW
		)
	end
	local lantern = HamletKit.Ball(folder, cuff * CFrame.new(0, 12, -3.3), 2.6, GLOW, {
		Name = "Light",
		Material = Enum.Material.Neon,
	})
	local light = Instance.new("PointLight")
	light.Color = GLOW
	light.Range = 40
	light.Brightness = 1.2
	light.Shadows = false
	light.Enabled = false
	light.Parent = lantern
	-- two lines of flags from under the cuff down to the ground on both sides
	for side = -1, 1, 2 do
		local top = (cuff * CFrame.new(0, -3, 0)).Position
		local foot = spot(base, side * 27, 12).Position + Vector3.new(0, 4, 0)
		HamletKit.Beam(folder, foot - Vector3.new(0, 4, 0), foot, 0.3, WOOD)
		HamletKit.Beam(folder, top, foot, 0.12, SNOW)
		for index = 1, 2 do
			local at = top:Lerp(foot, index / 3)
			HamletKit.Box(
				folder,
				CFrame.lookAt(at - Vector3.new(0, 1, 0), foot - Vector3.new(0, 1, 0)),
				Vector3.new(0.2, 1.8, 1.6),
				dice.Pick(WOOL),
				{ Name = "Pennant", Material = Enum.Material.Fabric }
			)
		end
	end
end

-- { x, z, width, wool } of every hut; a stage builds the first few. The front (-Z) stays open, and so does the back
-- middle for the Great Mitten.
local HUTS: { { number } } = {
	{ -12, 4, 6.4, 1 },
	{ 13, 2, 5.8, 2 },
	{ -6, 15, 5.4, 3 },
	{ 9, 14, 6.2, 4 },
	{ -21, -6, 5.8, 5 },
	{ 22, -8, 6.6, 3 },
	{ -18, 16, 6.2, 2 },
	{ 20, 15, 5.4, 1 },
	{ -30, 5, 6, 4 },
	{ 31, 3, 5.8, 5 },
}
local HUTS_AT = { 0, 4, 7, 10 } -- for stage 0 to 3
local SQUARE_TOP = 0.9
local POND_TOP = 0.7

local function build(stage: number, folder: Folder, base: CFrame, dice: HamletKit.Dice)
	HamletKit.Sign(folder, spot(base, -7, -31, 0.2), "Mittens", SNOW, RED, 6)
	for index = 1, HUTS_AT[math.clamp(stage, 0, 3) + 1] do
		local one = HUTS[index]
		hut(folder, base, one[1], one[2], one[3], WOOL[one[4]])
	end

	if stage <= 0 then
		-- The camp: two tents, a fire, a sled full of wool, and one line with the first pair of mittens.
		tent(folder, base, -7, 5, WOOL[1])
		tent(folder, base, 7, 6, WOOL[2])
		fire(folder, spot(base, 0, -1))
		line(folder, spot(base, -4, -9), spot(base, 4, -10), 2, dice)
		local sled = spot(base, 11, -6, 0.5)
		HamletKit.Box(folder, sled * CFrame.new(0, 0.5, 0), Vector3.new(2, 0.3, 4), WOOD)
		HamletKit.Ball(folder, sled * CFrame.new(0, 1.3, 0.5), 1.6, WOOL[3], { Material = Enum.Material.Fabric })
		HamletKit.Ball(folder, sled * CFrame.new(0.2, 1.2, -0.9), 1.3, WOOL[5], { Material = Enum.Material.Fabric })
		folk(folder, base, { { -2, -3 }, { 3, 1 }, { 9, -9 } }, dice)
		return
	end

	-- Stage 1: homes round a fire, the mitten line, a first lamp, and a small snow golem with a stone nose.
	line(folder, spot(base, -9, -14), spot(base, 1, -16), if stage >= 2 then 4 else 3, dice)
	HamletKit.Lamp(folder, spot(base, 5, -20), 3.4, GLOW, WOOD)
	snowGolem(folder, spot(base, 15, -17, 2.6), if stage >= 3 then 3.4 else 2.2)
	if stage == 1 then
		fire(folder, spot(base, 0, 3))
		folk(folder, base, { { -3, 0 }, { 3, 5 }, { -6, -12 }, { 13, -13 } }, dice)
		return
	end

	-- Stage 2: a paved square with a well, lamps, the wool wheel that never stops, a fence for the sled dogs' yard.
	local square = spot(base, 0, 3)
	-- thick enough to stand out of the ground on the uphill side as well: SQUARE_TOP over the ground in its middle
	HamletKit.Drum(
		folder,
		square * CFrame.new(0, SQUARE_TOP - 1.2, 0),
		2.4,
		15,
		STONE,
		{ Material = Enum.Material.Slate }
	)
	local well = square * CFrame.new(0, SQUARE_TOP, 0)
	HamletKit.Drum(folder, well * CFrame.new(0, 0.6, 0), 1.2, 3, STONE_DARK, { Material = Enum.Material.Slate })
	HamletKit.Drum(folder, well * CFrame.new(0, 1.15, 0), 0.2, 2.4, ICE, { Material = Enum.Material.Glass })
	for _, at in { { -8, -6 }, { 8, -6 }, { 0, 12 } } do
		HamletKit.Lamp(folder, spot(base, at[1], at[2]), 3.6, GLOW, WOOD)
	end
	local wheel = spot(base, -14, -8, 0.6)
	HamletKit.Beam(folder, wheel.Position, wheel.Position + Vector3.new(0, 3, 0), 0.3, WOOD)
	HamletKit.Box(folder, wheel * CFrame.new(0.4, 3, 0), Vector3.new(0.3, 4.4, 0.5), WOOL[3], { Name = "Spin" })
	HamletKit.Box(folder, wheel * CFrame.new(0.4, 3, 0), Vector3.new(0.3, 0.5, 4.4), WOOL[2], { Name = "Spin" })
	HamletKit.Ball(folder, wheel * CFrame.new(1.6, 0.7, 1), 1.4, WOOL[5], { Material = Enum.Material.Fabric })
	HamletKit.Fence(folder, spot(base, 12, -22).Position, spot(base, 24, -19).Position, 1.2, WOOD, 6)

	if stage == 2 then
		HamletKit.Flag(folder, spot(base, 0, 20), 9, RED, WOOD)
		folk(folder, base, {
			{ -3, 1, SQUARE_TOP },
			{ 4, 6, SQUARE_TOP },
			{ -6, -12 },
			{ 2, -1, SQUARE_TOP },
			{ 18, -21 },
			{ -12, -6 },
			{ 4, 12 },
		}, dice)
		return
	end

	-- Stage 3: the Great Mitten over the roofs, and a skating pond in front where somebody always falls over.
	greatMitten(folder, base, dice)
	local pond = spot(base, -19, -19)
	HamletKit.Drum(folder, pond * CFrame.new(0, POND_TOP - 1.2, 0), 2.4, 11, ICE, { Material = Enum.Material.Glass })
	folk(folder, base, {
		{ -3, 1, SQUARE_TOP },
		{ 4, 6, SQUARE_TOP },
		{ -20, -18, POND_TOP },
		{ 2, -1, SQUARE_TOP },
		{ 18, -21 },
		{ -17, -21, POND_TOP },
		{ 4, 12 },
		{ 3, 18 },
	}, dice)
end

return {
	Build = build,
	Lines = {
		[0] = {
			"Hello up there! Mind the tents, they are all we have.",
			"We knit. It is cold. That is the whole plan so far.",
			"The fire bowls up the west side are out. Our soup is sad.",
			"Somebody big lit a fire here once. Was that your cousin?",
		},
		[1] = {
			"Four roofs! Each one is a hat. We only know one pattern.",
			"Granny is stuck in ice up the slope. An ember would help.",
			"The snow heaps in the east glitter. We forget why.",
			"We built a small you out of snow. The nose is a pebble.",
		},
		[2] = {
			"A square, a well and a wheel! The well is frozen. Still!",
			"The sculptors up high need a model who can sit very still.",
			"Stand on the Summit Chair once. You can see our washing.",
			"When the sky ribbons wave, everything you do counts double.",
		},
		[3] = {
			"That is the Great Mitten. It waves so you find your way home.",
			"We knitted it for you, then saw your hands. It is a flag now.",
			"Somebody on the cold side has yawned since the ice age. Shh.",
			"Skating pond is open! Please do not skate. You know why.",
			"A town of hats under one mitten. We are very proud. Thank you.",
		},
	},
}
