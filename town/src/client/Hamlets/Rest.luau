--!strict
-- Hush, the hamlet of Giants' Rest: tiny people who came to tuck the sleeping giants in. Everything is made so that
-- it makes no noise: round huts under quilts, each with a nightcap for a chimney, a bell wrapped in a blanket, a horn
-- that listens to the ground, a mill of feather dusters, and at last the Night Light, a moon on a tower, so that no
-- sleeper lies in the dark.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HamletKit = require(script.Parent.Parent.HamletKit)
local Land = require(ReplicatedStorage.Shared.World.Land)

type Dice = HamletKit.Dice

local rgb = Color3.fromRGB
local v3 = Vector3.new

local STONE = rgb(232, 224, 206)
local PALE = rgb(250, 244, 226)
local NIGHT = rgb(74, 84, 148)
local WOOD = rgb(128, 96, 70)
local DARK = rgb(64, 54, 78)
local MOON = rgb(255, 236, 170)
local WINDOW = rgb(255, 214, 130)
local MOSS = rgb(122, 168, 96)
local QUILTS = { rgb(176, 160, 224), rgb(240, 170, 184), rgb(150, 196, 226), rgb(250, 220, 130), rgb(160, 210, 170) }
local ROBES = { rgb(120, 130, 190), rgb(214, 150, 170), rgb(110, 170, 160), rgb(236, 226, 200), rgb(170, 140, 200) }
local NEON: HamletKit.Props = { Material = Enum.Material.Neon, Name = "Light" }
local CLOTH: HamletKit.Props = { Material = Enum.Material.Fabric }

-- On the ground, `dx` to the right of the hamlet's middle and `dz` behind it, turned by `turn`
local function ground(base: CFrame, dx: number, dz: number, turn: number?): CFrame
	local at = base * v3(dx, 0, dz)
	local spin = (base - base.Position) * CFrame.Angles(0, turn or 0, 0)
	return spin + v3(at.X, Land.HeightAt(at.X, at.Z), at.Z)
end

-- Looks from (dx, dz) to the hamlet's middle
local function inward(dx: number, dz: number): number
	return math.atan2(dx, dz)
end

-- A round hut under a quilt, with a nightcap for a chimney: 6 parts, 7 when it has an upper floor
local function hut(folder: Folder, frame: CFrame, wide: number, quilt: Color3, trim: Color3, tall: boolean, dice: Dice)
	local high = wide * (if tall then 1.05 else 0.6)
	HamletKit.House(folder, frame, v3(wide, high, wide), STONE, quilt, {
		Round = true,
		Roof = "Dome",
		RoofHeight = wide * 0.46,
		Overhang = 0.35,
		Door = DARK,
		Window = WINDOW,
		RoofMaterial = Enum.Material.Fabric,
	})
	if tall then
		HamletKit.Drum(folder, frame * CFrame.new(0, high * 0.52, 0), 0.3, wide + 0.5, quilt, CLOTH)
	end
	-- The nightcap: it hangs over to one side and ends in a bobble
	local lean = dice.Range(0.5, 0.9) * (if dice.Range(0, 1) < 0.5 then -1 else 1)
	local cap = frame * CFrame.new(0, high + wide * 0.4, 0) * CFrame.Angles(0, 0, lean)
	HamletKit.Drum(folder, cap * CFrame.new(0, wide * 0.18, 0), wide * 0.46, wide * 0.2, trim, CLOTH)
	HamletKit.Ball(folder, cap * CFrame.new(0, wide * 0.46, 0), wide * 0.3, PALE)
end

-- One of the people of Hush, in a robe and mostly in a nightcap
local function folk(folder: Folder, frame: CFrame, dice: Dice, hop: boolean?)
	HamletKit.Folk(folder, frame, dice.Pick(ROBES), {
		Height = dice.Range(1.5, 1.8),
		Hat = if dice.Range(0, 1) < 0.6 then dice.Pick(QUILTS) else nil,
		Name = if hop then "Bob" else nil,
	})
end

-- A feather duster as tall as a house, stuck in the ground: 2 parts
local function duster(folder: Folder, frame: CFrame, long: number, color: Color3)
	local stick = frame * CFrame.Angles(0, 0, 0.18)
	HamletKit.Drum(folder, stick * CFrame.new(0, long / 2, 0), long, 0.2, WOOD)
	HamletKit.Ball(folder, stick * CFrame.new(0, long + 0.5, 0), 1.5, color, CLOTH)
end

-- A stack of folded blankets: 3 parts
local function blankets(folder: Folder, frame: CFrame, dice: Dice)
	for index = 1, 3 do
		local turn = CFrame.Angles(0, dice.Range(-0.2, 0.2), 0)
		HamletKit.Box(folder, frame * CFrame.new(0, index * 0.4 - 0.2, 0) * turn, v3(2, 0.4, 1.4), QUILTS[index], CLOTH)
	end
end

-- A line with quilts hung out to air: 2 posts, the line and `count` quilts
local function washing(folder: Folder, from: CFrame, to: CFrame, count: number)
	local up = v3(0, 3, 0)
	HamletKit.Drum(folder, from * CFrame.new(0, 1.5, 0), 3, 0.2, WOOD)
	HamletKit.Drum(folder, to * CFrame.new(0, 1.5, 0), 3, 0.2, WOOD)
	HamletKit.Beam(folder, from.Position + up, to.Position + up, 0.08, PALE)
	local line = CFrame.lookAt(from.Position + up, to.Position + up)
	local long = (to.Position - from.Position).Magnitude
	for index = 1, count do
		local at = line * CFrame.new(0, -0.9, -long * index / (count + 1))
		HamletKit.Box(folder, at, v3(0.1, 1.7, 1.9), QUILTS[index % #QUILTS + 1], CLOTH)
	end
end

-- The horn that listens to the ground for snoring: wide end down, somebody's ear at the narrow end. 4 parts
local function horn(folder: Folder, frame: CFrame, size: number)
	local tilt = frame * CFrame.new(0, size * 0.2, 0) * CFrame.Angles(0.5, 0, 0)
	HamletKit.Drum(folder, tilt * CFrame.new(0, size * 0.2, 0), size * 0.4, size, rgb(232, 190, 96))
	HamletKit.Drum(folder, tilt * CFrame.new(0, size * 0.55, 0), size * 0.4, size * 0.6, rgb(240, 202, 110))
	HamletKit.Drum(folder, tilt * CFrame.new(0, size * 1.05, 0), size * 0.7, size * 0.26, rgb(246, 214, 128))
	HamletKit.Box(folder, frame * CFrame.new(0, size * 0.3, size * 0.75), v3(0.3, size * 0.6, 0.3), WOOD)
end

-- Feather dusters on a wheel: it dusts the air before it reaches the sleepers. 2 parts that turn, and the stand
local function mill(folder: Folder, frame: CFrame, high: number)
	HamletKit.Drum(folder, frame * CFrame.new(0, high / 2, 0), high, 0.8, WOOD)
	local axle = frame * CFrame.new(0, high, -0.5) * CFrame.Angles(0, math.pi / 2, 0)
	for index = 0, 1 do
		local sail = axle * CFrame.Angles(index * math.pi / 2, 0, 0)
		HamletKit.Box(
			folder,
			sail,
			v3(0.3, high * 1.1, 1.8),
			QUILTS[index * 2 + 2],
			{ Name = "Spin", Material = Enum.Material.Fabric }
		)
	end
	HamletKit.Ball(folder, axle, 0.9, PALE)
end

-- Soft bollards, so that nobody bumps into anything loudly: one cushion each
local function cushions(folder: Folder, base: CFrame, radius: number, from: number, to: number, count: number)
	for index = 0, count - 1 do
		local angle = from + (to - from) * index / math.max(1, count - 1)
		local frame = ground(base, math.sin(angle) * radius, -math.cos(angle) * radius, -angle)
		HamletKit.Ball(folder, frame * CFrame.new(0, 0.5, 0), 1.5, QUILTS[index % #QUILTS + 1], CLOTH)
	end
end

-- A crescent moon that faces front and back: `count` glowing balls, fat in the middle
local function moon(folder: Folder, frame: CFrame, radius: number, count: number)
	for index = 1, count do
		local share = (index - 1) / (count - 1)
		local angle = math.rad(55 + 250 * share)
		local fat = radius * (0.34 + 0.5 * math.sin(share * math.pi))
		local at = frame * CFrame.new(math.cos(angle) * radius, math.sin(angle) * radius, 0)
		local ball = HamletKit.Ball(folder, at, fat, MOON, NEON)
		if index == math.ceil(count / 2) then
			local light = Instance.new("PointLight")
			light.Color = MOON
			light.Range = 60
			light.Brightness = 1.2
			light.Shadows = false
			light.Enabled = false
			light.Parent = ball
		end
	end
end

-- The Night Light: a tower of round stones with quilts down its sides, the wrapped bell, and the moon on top.
local function nightLight(folder: Folder, frame: CFrame, dice: Dice)
	local at, wide = 0, 9
	for index = 1, 4 do
		local high = 12 - index
		local shade = if index % 2 == 0 then PALE else STONE
		HamletKit.Drum(
			folder,
			frame * CFrame.new(0, at + high / 2, 0),
			high,
			wide,
			shade,
			{ Material = Enum.Material.Slate }
		)
		at += high
		if index < 4 then
			-- A quilt wound round each joint
			HamletKit.Drum(folder, frame * CFrame.new(0, at, 0), 1.6, wide + 0.7, QUILTS[index], CLOTH)
		end
		wide -= 1.5
	end
	HamletKit.Drum(folder, frame * CFrame.new(0, at + 0.4, 0), 0.8, 9, NIGHT) -- the gallery
	HamletKit.Drum(folder, frame * CFrame.new(0, 3, 0), 0.5, 10.5, MOSS, { Material = Enum.Material.Grass })
	-- The bell in its blanket: it swings a little and goes "fmp"
	HamletKit.Ball(
		folder,
		frame * CFrame.new(0, at - 3, -5.4),
		2.6,
		QUILTS[4],
		{ Name = "Bob", Material = Enum.Material.Fabric }
	)
	HamletKit.Beam(
		folder,
		(frame * CFrame.new(0, at, -3)).Position,
		(frame * CFrame.new(0, at, -5.4)).Position,
		0.3,
		WOOD
	)
	HamletKit.Drum(folder, frame * CFrame.new(0, at + 5, 0), 9, 0.6, WOOD)
	moon(folder, frame * CFrame.new(0, at + 15, 0), 6.5, 7)
	for index = 1, 5 do
		local angle = index * math.pi * 2 / 5 + dice.Range(-0.2, 0.2)
		local star = frame * CFrame.new(math.cos(angle) * 9, at + dice.Range(4, 20), math.sin(angle) * 5)
		HamletKit.Ball(folder, star, dice.Range(0.9, 1.4), PALE, { Name = "Bob", Material = Enum.Material.Neon })
	end
end

-- Where the huts stand, by stage: right, behind, width, upper floor. The front (-Z) stays open towards the waystone.
local HUTS: { { { number | boolean } } } = {
	{ { -13, 6, 5, false }, { -4, 15, 5.5, false }, { 9, 14, 5, false }, { 16, 3, 4.6, false } },
	{
		{ -24, -6, 5, false },
		{ -22, 10, 5.5, false },
		{ -10, 23, 5, false },
		{ 6, 25, 6, true },
		{ 20, 15, 5, false },
		{ 26, 0, 5.4, false },
		{ 19, -15, 4.6, false },
	},
	{
		{ -29, -10, 5, false },
		{ -30, 6, 6, true },
		{ -22, 21, 5.4, false },
		{ -8, 30, 5, false },
		{ 8, 31, 6.4, true },
		{ 22, 23, 5, false },
		{ 31, 9, 6, true },
		{ 30, -8, 5, false },
		{ 20, -20, 4.6, false },
	},
}

local function build(stage: number, folder: Folder, base: CFrame, dice: Dice)
	stage = math.clamp(math.floor(stage), 0, 3)
	HamletKit.Sign(
		folder,
		ground(base, if stage == 0 then -4 else -9, -27 + stage * -2, 0.12),
		"Hush",
		PALE,
		NIGHT,
		5 + stage
	)
	if stage == 0 then
		-- The camp: two quilts over a stick each, a cart of pillows, one shaded lantern
		for index, dx in { -7, 5 } do
			local tent = ground(base, dx, 6 + index * 2, (index - 1.5) * 0.5)
			for side = -1, 1, 2 do
				local cloth = tent * CFrame.new(side * 1.3, 1.5, 0) * CFrame.Angles(0, 0, side * 0.7)
				HamletKit.Box(folder, cloth, v3(0.2, 4, 5), QUILTS[index + (side + 1) // 2], CLOTH)
			end
			HamletKit.Box(folder, tent * CFrame.new(0, 0.5, -1), v3(1.6, 0.6, 2.4), PALE, CLOTH)
		end
		local cart = ground(base, 11, -6, 0.6)
		HamletKit.Box(folder, cart * CFrame.new(0, 1, 0), v3(3, 0.8, 4.4), WOOD, { Material = Enum.Material.Wood })
		for side = -1, 1, 2 do
			HamletKit.Drum(
				folder,
				cart * CFrame.new(side * 1.7, 0.8, 0.6) * CFrame.Angles(0, 0, math.pi / 2),
				0.3,
				1.6,
				DARK
			)
			HamletKit.Ball(folder, cart * CFrame.new(side * 0.5, 2, side * 0.9), 1.7, PALE, CLOTH)
		end
		HamletKit.Ball(folder, cart * CFrame.new(0, 3, 0), 1.6, QUILTS[2], CLOTH)
		HamletKit.Lamp(folder, ground(base, -1, 1), 2.4, MOON)
		duster(folder, ground(base, -12, -3), 4, QUILTS[3])
		blankets(folder, ground(base, 3, -2, 0.4), dice)
		folk(folder, ground(base, -3, -1, 2.6), dice)
		folk(folder, ground(base, 1, 3, -2.4), dice)
		folk(folder, ground(base, 8, -8, 0.4), dice, true)
		return
	end

	for index, spot in HUTS[stage] do
		local dx, dz = spot[1] :: number, spot[2] :: number
		local frame = ground(base, dx, dz, inward(dx, dz))
		hut(
			folder,
			frame,
			(spot[3] :: number) + dice.Range(-0.3, 0.3),
			QUILTS[index % #QUILTS + 1],
			QUILTS[(index + 2) % #QUILTS + 1],
			spot[4] :: boolean,
			dice
		)
	end
	local reach = 10 + stage * 6
	washing(folder, ground(base, -reach, -reach * 0.3), ground(base, -reach + 7, -reach * 0.3 - 5), 3)
	duster(folder, ground(base, reach * 0.6, reach * 0.2), 4.4, QUILTS[1])
	blankets(folder, ground(base, -5, 6 + stage, 0.5), dice)
	horn(folder, ground(base, 7 - stage * 5, -3 - stage * 3, 0.5), 1.4 + stage * 0.6)

	if stage >= 2 then
		-- The square: pale stones in rings, soft bollards towards the road, the duster mill beside it
		local middle = ground(base, 0, 3)
		HamletKit.Drum(
			folder,
			middle * CFrame.new(0, 0.1, 0),
			0.3,
			15 + stage * 5,
			PALE,
			{ Material = Enum.Material.Slate }
		)
		cushions(folder, base, 22 + stage * 3, -0.9, 0.9, 5 + stage)
		mill(folder, ground(base, -15 - stage, 12, 0.5), 7 + stage)
	end
	if stage == 2 then
		-- The bell in its blanket hangs low over the square until there is a tower for it
		local frame = ground(base, 0, 3)
		for side = -1, 1, 2 do
			HamletKit.Drum(folder, frame * CFrame.new(side * 2.4, 2.6, 0), 5.2, 0.3, WOOD)
		end
		HamletKit.Box(folder, frame * CFrame.new(0, 5.2, 0), v3(5.6, 0.3, 0.3), WOOD)
		HamletKit.Ball(
			folder,
			frame * CFrame.new(0, 3.6, 0),
			2.4,
			QUILTS[4],
			{ Name = "Bob", Material = Enum.Material.Fabric }
		)
	elseif stage == 3 then
		HamletKit.Drum(
			folder,
			ground(base, 0, 3) * CFrame.new(0, 0.2, 0),
			0.3,
			17,
			QUILTS[1],
			{ Material = Enum.Material.Slate }
		)
		nightLight(folder, ground(base, 0, 3), dice)
	end

	local lamps = { { -6, -9 }, { 7, -8 }, { -12, 9 }, { 13, 10 }, { -3, 19 }, { 16, -13 } }
	for index = 1, stage * 2 do
		HamletKit.Lamp(folder, ground(base, lamps[index][1], lamps[index][2]), 3, MOON)
	end
	-- People: one listens at the horn, one hops for joy, the rest stand about in pairs and whisper
	local horner = ground(base, 7 - stage * 5, -1.6 - stage * 2.4, math.pi + 0.5)
	folk(folder, horner, dice)
	folk(folder, ground(base, 3, -14, 0), dice, true)
	for pair = 1, stage + 1 do
		local angle = pair * 2.2 + stage
		local far = if stage == 3 then 12 + (pair % 2) * 5 else 5 + pair * 2.4
		local dx, dz = math.sin(angle) * far, 3 + math.cos(angle) * far
		folk(folder, ground(base, dx, dz, angle + math.pi / 2), dice)
		if pair <= 3 then
			folk(
				folder,
				ground(base, dx + math.cos(angle) * 1.3, dz - math.sin(angle) * 1.3, angle - math.pi / 2),
				dice
			)
		end
	end
end

return {
	Build = build,
	Lines = {
		[0] = {
			"Shh. Welcome to Hush. Mind the sleepers, they had a long age.",
			"We whisper here. You may rumble, but softly.",
			"We came to tuck the giants in. Nobody else was doing it.",
			"Do a deed at a rune stone and more of us will tiptoe over.",
		},
		[1] = {
			"Four roofs now! Quilted, so the rain lands quietly.",
			"Touch the runners' stone, then run. On your toes, please.",
			"We dust one sleeper a week. Behind the ears takes two days.",
			"Somebody sneezed on Tuesday. We are still sorry.",
		},
		[2] = {
			"That horn listens to the ground. So far: one snore, very long.",
			"A sleeper's open hand dropped three stones. Could you? You're tall.",
			"Our bell is wrapped in a blanket. It goes 'fmp'. We love it.",
			"When the sleepers hum, deeds pay double. Hum along.",
		},
		[3] = {
			"The Night Light is lit! No giant of ours sleeps in the dark.",
			"A whole town and you could still hear a pin drop. We tested.",
			"The dry garden wants rain from the Fen. Carry it gently.",
			"You are our favourite giant who is awake.",
			"Lie down here one day, if you like. We would keep you dusted.",
		},
	},
}
