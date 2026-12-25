--!strict
-- Mittens, the hamlet at the foot of the Frostcrown: round stone huts under roofs that look like knitted hats with a
-- bobble on top, wool on every line, and in the end the Great Mitten that waves at the whole mountain.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local HamletKit = require(script.Parent.Parent.HamletKit)
local Models = require(ReplicatedStorage.Shared.Models)

local SET = "WorldFrostcrownFolk" -- art/world/frostcrownfolk.py
local LAND = "WorldFrostcrown"
local HOME = "WorldHomeFolk"

local rgb = Color3.fromRGB
local WOOD = rgb(146, 98, 64)
local SNOW = rgb(244, 248, 255)
local WHITE = rgb(255, 255, 255)
local RED = rgb(226, 84, 70)
local GLOW = rgb(255, 214, 130)
-- wool: every roof, hat and mitten is one of these
local WOOL = { RED, rgb(64, 168, 176), rgb(240, 184, 72), rgb(150, 110, 200), rgb(236, 120, 150) }

local function model(
	folder: Instance,
	set: string,
	name: string,
	frame: CFrame,
	scale: (number | Vector3)?,
	tint: Color3?,
	as: string?
): BasePart
	return Models.Place(folder, set, name, frame, scale, { Tint = tint, Name = as or name })
end

-- A frame on the ground, `x` to the side and `z` behind the hamlet's middle, turned by `turn`.
local function spot(base: CFrame, x: number, z: number, turn: number?): CFrame
	local at = base * Vector3.new(x, 0, z)
	return CFrame.new(at.X, Land.HeightAt(at.X, at.Z), at.Z) * base.Rotation * CFrame.Angles(0, turn or 0, 0)
end

-- A round hut under a knitted hat with snow and a bobble on it, warm windows at its sides and one in front that is lit at
-- night. Its door looks at the square. 4 parts.
local function hut(folder: Folder, base: CFrame, x: number, z: number, wide: number, wool: Color3)
	local frame = spot(base, x, z, math.atan2(x, z)) -- the front (-Z) turns to the middle
	local scale = wide / 6
	model(folder, SET, "MittenHut", frame, scale, nil, "House")
	model(folder, SET, "MittenHat", frame, scale, wool, "Hat")
	local side = if x < 0 then -0.72 else 0.72
	local pane = frame * CFrame.Angles(0, side, 0) * CFrame.new(0, 2.1 * scale, -2.98 * scale)
	model(folder, HOME, "YawnWindow", pane, 0.85 * scale, WHITE, "Light")
end

-- A tent of the first camp.
local function tent(folder: Folder, base: CFrame, x: number, z: number, wool: Color3)
	model(folder, HOME, "Tent", spot(base, x, z, math.atan2(x, z)), 1, wool)
end

-- A fire in a ring of stones, and a puff of smoke over it.
local function fire(folder: Folder, frame: CFrame)
	model(folder, HOME, "Fire", frame, 0.9)
	Models.Place(folder, LAND, "Puff", frame * CFrame.new(0.2, 3.4, 0), 0.2, { Name = "Bob", Transparency = 0.4 })
end

-- Something 'long' studs long in the set, stretched from one point to another.
local function between(folder: Folder, name: string, from: Vector3, to: Vector3, long: number, thick: number)
	model(
		folder,
		LAND,
		name,
		CFrame.lookAt(from:Lerp(to, 0.5), to),
		Vector3.new(thick, thick, (to - from).Magnitude / long)
	)
end

-- A washing line of mittens between two posts: what the place is named for. 3 parts and one for each mitten.
local function line(folder: Folder, from: CFrame, to: CFrame, mittens: number, dice: HamletKit.Dice)
	local up = Vector3.new(0, 3.2, 0)
	local a, b = from.Position + up, to.Position + up
	for _, foot in { from, to } do
		model(folder, LAND, "Post", foot, Vector3.new(0.4, 0.34, 0.4))
	end
	between(folder, "Rope", a, b, 10, 0.4)
	for index = 1, mittens do
		local share = index / (mittens + 1)
		local sag = 0.36 * (1 - (2 * share - 1) ^ 2) -- as the rope hangs
		local at = a:Lerp(b, share) - Vector3.new(0, sag, 0)
		model(
			folder,
			SET,
			"Mitten",
			CFrame.lookAt(at, b - Vector3.new(0, sag, 0))
				* CFrame.Angles(0, math.pi / 2, 0)
				* CFrame.Angles(0, 0, dice.Range(-0.2, 0.2)),
			1,
			dice.Pick(WOOL)
		)
	end
end

-- People in bobble hats and scarves; every third one hops. 3 parts each.
local function folk(folder: Folder, base: CFrame, places: { { number } }, dice: HamletKit.Dice)
	for index, place in places do
		-- a third number: on the square or the ice, which stand that much over the ground
		local frame = spot(base, place[1], place[2], dice.Range(-math.pi, math.pi)) * CFrame.new(0, place[3] or 0, 0)
		local clothes, wool = dice.Pick(WOOL), dice.Pick(WOOL)
		local height = dice.Range(1.4, 1.8)
		local who = HamletKit.Folk(folder, frame, clothes, {
			Height = height,
			Name = if index % 3 == 0 then "Bob" else nil,
		})
		local scale = height / 1.6
		model(who, SET, "Woolly", frame * CFrame.new(0, 1.25 * scale, 0), scale, wool)
	end
end

-- A snow golem the people built of their big friend, as in the deed up the mountain. 4 parts.
local function snowGolem(folder: Folder, frame: CFrame, size: number)
	local scale = size * 1.93 / 46
	local heights: { [string]: number } = { SnowLegs = 0, SnowBelly = 23.5, SnowHead = 36.5, SnowDress = 31 }
	for name, high in heights do
		model(folder, LAND, name, frame * CFrame.new(0, high * scale, 0), scale)
	end
end

-- The Great Mitten: a red mitten as tall as a house of giants on a mast, its thumb out, a lantern in its palm, and
-- lines of little flags down to the ground. Seen from the road and from half way up the mountain. 6 parts.
local function greatMitten(folder: Folder, base: CFrame)
	local frame = spot(base, 0, 23)
	Models.Place(folder, SET, "GreatMitten", frame, 1, { Shadow = true })
	local lantern = model(folder, HOME, "LampHead", frame * CFrame.new(0, 51.8, -3.7), 3, GLOW, "Light")
	local light = Instance.new("PointLight")
	light.Color = GLOW
	light.Range = 40
	light.Brightness = 1.2
	light.Shadows = false
	light.Enabled = false
	light.Parent = lantern
	-- two lines of flags from under the cuff down to the ground on both sides
	for side = -1, 1, 2 do
		local top = (frame * CFrame.new(side, 37, 0)).Position
		local foot = spot(base, side * 27, 12)
		model(folder, LAND, "Post", foot, Vector3.new(0.6, 0.42, 0.6))
		between(folder, "Bunting", foot.Position + Vector3.new(0, 4, 0), top, 30, 1)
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
		model(folder, SET, "WoolSled", sled, 0.9)
		model(folder, SET, "SnowDog", sled * CFrame.new(0.2, 0, -4.2), 0.8)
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
	-- goes deep enough to stand out of the ground on the uphill side as well: SQUARE_TOP over it in its middle
	local paved = square * CFrame.new(0, SQUARE_TOP, 0)
	model(folder, SET, "MittenSquare", paved, 1, nil, "Square")
	model(folder, HOME, "Well", paved, 0.62)
	for _, at in { { -8, -6 }, { 8, -6 }, { 0, 12 } } do
		HamletKit.Lamp(folder, spot(base, at[1], at[2]), 3.6, GLOW, WOOD)
	end
	local wheel = spot(base, -14, -8, 0.6)
	model(folder, LAND, "Post", wheel, Vector3.new(0.7, 0.32, 0.7))
	model(folder, SET, "WoolWheel", wheel * CFrame.new(0.5, 3, 0), 1, nil, "Spin")
	model(folder, SET, "Yarn", wheel * CFrame.new(1.9, 0, 1), 0.8, WOOL[5])
	HamletKit.Fence(folder, spot(base, 12, -22).Position, spot(base, 24, -19).Position, 1.2, WOOD, 6)
	model(folder, SET, "SnowDog", spot(base, 16, -23.5, 0.5), 0.9)
	model(folder, SET, "SnowDog", spot(base, 20.5, -23, -0.6), 0.8)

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
	greatMitten(folder, base)
	local pond = spot(base, -19, -19)
	model(folder, LAND, "Lake", pond * CFrame.new(0, POND_TOP, 0), Vector3.new(0.12, 0.2, 0.12), nil, "Pond")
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
