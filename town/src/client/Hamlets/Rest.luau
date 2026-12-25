--!strict
-- Hush, the hamlet of Giants' Rest: tiny people who came to tuck the sleeping giants in. Everything is made so that
-- it makes no noise: round huts of fitted, mossy stone like the sleepers' own, under quilts, each with a nightcap for a chimney, a bell wrapped in a blanket, a horn
-- that listens to the ground, a mill of feather dusters, and at last the Night Light, a moon in the open hand of a stone arm, so that no
-- sleeper lies in the dark.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HamletKit = require(script.Parent.Parent.HamletKit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

type Dice = HamletKit.Dice

local rgb = Color3.fromRGB
local v3 = Vector3.new

local PALE = rgb(255, 250, 236)
local NIGHT = rgb(74, 84, 148)
local MOON = rgb(255, 236, 170)
local WINDOW = rgb(255, 222, 140)
local QUILTS = { rgb(196, 176, 250), rgb(255, 176, 192), rgb(156, 208, 250), rgb(255, 224, 124), rgb(166, 226, 176) }
local ROBES = { rgb(140, 156, 232), rgb(246, 160, 184), rgb(122, 204, 188), rgb(255, 236, 190), rgb(196, 160, 238) }

local SET, KIT, STONES = "WorldRestFolk", "WorldHomeFolk", "WorldRest"

local function model(
	parent: Instance,
	name: string,
	frame: CFrame,
	scale: (number | Vector3)?,
	tint: Color3?,
	as: string?,
	set: string?
): BasePart
	return Models.Place(parent, set or SET, name, frame, scale, { Tint = tint, Name = as or name })
end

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

-- A round hut under a quilt, with a nightcap for a chimney: 4 parts. One with an upper floor has a sleeping face: 5 parts
local function hut(folder: Folder, frame: CFrame, wide: number, quilt: Color3, trim: Color3, tall: boolean, dice: Dice)
	local scale = wide / 5
	local eaves = (if tall then 5.75 else 3.1) * scale
	model(folder, if tall then "HushHall" else "HushHouse", frame, scale, nil, "House")
	local turned = CFrame.Angles(0, dice.Range(0, 6), 0)
	model(folder, "HushQuilt", frame * CFrame.new(0, eaves, 0) * turned, scale * (if tall then 0.9 else 1), quilt)
	-- The nightcap hangs over to one side
	local lean = dice.Range(0.1, 0.3)
	local side = if dice.Range(0, 1) < 0.5 then 0 else math.pi
	local cap = frame * CFrame.new(0, eaves + 1.8 * scale, 0) * CFrame.Angles(0, side, 0) * CFrame.Angles(0, 0, -lean)
	model(folder, "Hat", cap, wide * 0.42, trim, "Cap", KIT)
	local function window(angle: number, high: number, out: number, size: number)
		local at = frame * CFrame.Angles(0, angle, 0) * CFrame.new(0, high * scale, -out * scale)
		model(folder, "YawnWindow", at, size * scale, WINDOW, "Light", KIT)
	end
	if tall then
		window(-0.45, 4.5, 2.6, 0.8)
		window(0.45, 4.5, 2.6, 0.8)
	else
		window(if side == 0 then -0.85 else 0.85, 1.95, 2.62, 0.85)
	end
end

-- One of the people of Hush, in a robe and a pointed hood
local function folk(folder: Folder, frame: CFrame, dice: Dice, hop: boolean?)
	local height = dice.Range(1.9, 2.3)
	local who = HamletKit.Folk(folder, frame, dice.Pick(ROBES), {
		Height = height,
		Name = if hop then "Bob" else nil,
	})
	local scale = height / 1.6
	model(who, "Hood", frame * CFrame.new(0, 1.25 * scale, 0), scale, dice.Pick(QUILTS))
end

-- A feather duster as tall as a house, stuck in the ground
local function duster(folder: Folder, frame: CFrame, long: number, color: Color3)
	model(folder, "Duster", frame, long / 4.4, color)
end

local function cushion(folder: Folder, frame: CFrame, scale: number | Vector3, color: Color3)
	model(folder, "Cushion", frame, scale, color)
end

-- A stack of folded blankets: 3 parts
local function blankets(folder: Folder, frame: CFrame, dice: Dice)
	for index = 1, 3 do
		local turn = CFrame.Angles(0, dice.Range(-0.2, 0.2), 0)
		cushion(folder, frame * CFrame.new(0, index * 0.4 - 0.45, 0) * turn, v3(1.5, 0.75, 1.1), QUILTS[index])
	end
end

-- A line with quilts hung out to air
local function washing(folder: Folder, from: CFrame, to: CFrame)
	local a, b = from.Position, to.Position
	local line = CFrame.lookAt(a:Lerp(b, 0.5), b) * CFrame.Angles(0, math.pi / 2, 0)
	model(folder, "Washing", line, v3((b - a).Magnitude / 8.6, 1, 1))
end

-- The horn that listens to the ground for snoring: wide end down, somebody's ear at the narrow end
local function horn(folder: Folder, frame: CFrame, size: number)
	model(folder, "Horn", frame, size * 0.9)
end

-- Feather dusters on a wheel: it dusts the air before it reaches the sleepers. The wheel turns
local function mill(folder: Folder, frame: CFrame, high: number)
	model(folder, "Pole", frame, v3(3.2, high / 8, 3.2), rgb(200, 150, 104), "Stand", KIT)
	local axle = frame * CFrame.new(0, high, -0.8) * CFrame.Angles(0, math.pi / 2, 0)
	model(folder, "DusterWheel", axle, high * 1.1 / 11.7, QUILTS[2], "Spin")
end

-- Soft bollards, so that nobody bumps into anything loudly: one cushion each
local function cushions(folder: Folder, base: CFrame, radius: number, from: number, to: number, count: number)
	for index = 0, count - 1 do
		local angle = from + (to - from) * index / math.max(1, count - 1)
		local frame = ground(base, math.sin(angle) * radius, -math.cos(angle) * radius, -angle)
		cushion(folder, frame, v3(1.1, 1.5, 1.1), QUILTS[index % #QUILTS + 1])
	end
end

-- One flat stone, `wide` studs across, that the village stands round
local function paving(folder: Folder, frame: CFrame, wide: number, up: number, color: Color3)
	model(folder, "Slab", frame * CFrame.new(0, up, 0), v3(wide / 10, 0.3, wide / 10), color, "Square", STONES)
end

-- The Night Light: a giant's arm out of the ground with quilts round its joints and the moon in its open hand; the
-- bell in its blanket hangs from the wrist.
local function nightLight(folder: Folder, frame: CFrame, dice: Dice)
	Models.Place(folder, SET, "NightLight", frame, 1, { Name = "Tower", Shadow = true })
	-- The bell swings a little and goes "fmp"
	model(folder, "HushBell", frame * CFrame.new(0, 34.2, -5.4), 1, nil, "Bob")
	local moon = model(folder, "Moon", frame * CFrame.new(0, 53, 0), 1, MOON, "Light")
	moon.Material = Enum.Material.Neon
	local light = Instance.new("PointLight")
	light.Color = MOON
	light.Range = 60
	light.Brightness = 1.2
	light.Shadows = false
	light.Enabled = false
	light.Parent = moon
	for index = 1, 5 do
		local angle = index * math.pi * 2 / 5 + dice.Range(-0.2, 0.2)
		local at = frame * CFrame.new(math.cos(angle) * 10, 38 + dice.Range(6, 21), math.sin(angle) * 5)
		local star = model(folder, "Star", at, dice.Range(0.8, 1.2), PALE, "Bob")
		star.Material = Enum.Material.Neon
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
		-- The camp: two tents of quilts, a heap of pillows, one shaded lantern
		for index, dx in { -7, 5 } do
			local tent = ground(base, dx, 6 + index * 2, (index - 1.5) * 0.5)
			model(folder, "Tent", tent, 1.1, QUILTS[index], "Tent", KIT)
			cushion(folder, tent * CFrame.new(0.4, 0, -3.2), 1, QUILTS[index + 2])
		end
		local heap = ground(base, 11, -6, 0.6)
		for index, at in { v3(-1.2, 0, 0), v3(1.1, 0, 0.5), v3(0.1, 0, -1.6), v3(0, 0.9, -0.2) } do
			cushion(folder, heap * CFrame.new(at) * CFrame.Angles(0, index, 0), 1.5, QUILTS[index])
		end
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
	washing(folder, ground(base, -reach, -reach * 0.3), ground(base, -reach + 7, -reach * 0.3 - 5))
	duster(folder, ground(base, reach * 0.6, reach * 0.2), 4.4, QUILTS[1])
	blankets(folder, ground(base, -5, 6 + stage, 0.5), dice)
	horn(folder, ground(base, 7 - stage * 5, -3 - stage * 3, 0.5), 1.4 + stage * 0.6)

	if stage >= 2 then
		-- The square: one wide flat stone, soft bollards towards the road, the duster mill beside it
		paving(folder, ground(base, 0, 3), 15 + stage * 5, 0, PALE)
		cushions(folder, base, 22 + stage * 3, -0.9, 0.9, 5 + stage)
		mill(folder, ground(base, -15 - stage, 12, 0.5), 7 + stage)
	end
	if stage == 2 then
		-- The bell in its blanket hangs low over the square until there is a tower for it
		local frame = ground(base, 0, 3)
		for side = -1, 1, 2 do
			local post = frame * CFrame.new(side * 2.7, 0, 0) * CFrame.Angles(0, side, 0)
			model(folder, "Menhir", post, v3(0.24, 0.3, 0.24), nil, "Post", STONES)
		end
		model(folder, "Slab", frame * CFrame.new(0, 5.6, 0), v3(0.8, 0.45, 0.22), nil, "Lintel", STONES)
		model(folder, "HushBell", frame * CFrame.new(0, 3.3, 0), 0.95, nil, "Bob")
	elseif stage == 3 then
		paving(folder, ground(base, 0, 3), 17, 0.25, QUILTS[1])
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
