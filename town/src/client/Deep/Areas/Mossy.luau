--!strict
-- How Mossy Halls look: what grows there, its mobs, sites and sounds. The numbers are in Config/Deep/Mossy.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)

local DeepModels = require(script.Parent.Parent.DeepModels)
local AreaTypes = require(script.Parent.AreaTypes)

type Piece = DeepModels.Piece
type Roll = DeepModels.Roll
type Quality = DeepModels.Quality

local box, egg, drum, rad, shade = DeepModels.Box, DeepModels.Egg, DeepModels.Drum, DeepModels.Turn, DeepModels.Shade
local piece = DeepModels.Piece

local rgb = Color3.fromRGB
local MOSS, FERN, STONE, ROOT = rgb(86, 146, 66), rgb(120, 190, 84), rgb(150, 156, 140), rgb(96, 72, 52)
local WATER, FLY, EYE = rgb(110, 230, 214), rgb(220, 255, 130), rgb(190, 255, 130)

local function add(list: { Piece }, ...: Piece)
	for _, made in { ... } do
		table.insert(list, made)
	end
end

-- Mobs --------------------------------------------------------------------------------------------------------------

local function mossback(): DeepModels.Mob
	local look = DeepConfig.Mobs.Mossback
	local stone, glow = look.Color, look.Glow
	local dark = shade(stone, -0.35)
	local list = {
		-- A shell like a mossy boulder
		egg(0, 6, 2, 14, 9, 16, stone),
		egg(0, 8.6, 2.4, 11.6, 6, 13, MOSS),
		egg(-2.6, 10.6, 4.6, 5, 3, 5.4, shade(MOSS, 0.15)),
		box(0, 4, 2, 15, 1.6, 17, dark, { Turn = rad(0, 45, 0) }),
		drum(-3, 12.6, 0.6, 0.4, 2.6, rgb(232, 226, 200)),
		egg(-3, 14, 0.6, 2.6, 1.5, 2.6, glow, { Neon = true }),
		drum(2.6, 12, 5, 0.35, 2, rgb(232, 226, 200)),
		egg(2.6, 13, 5, 2, 1.2, 2, glow, { Neon = true }),
		-- The stone face it hides behind
		box(0, 6.4, -7.4, 9.6, 8.6, 2.2, shade(stone, 0.18), { Role = "Head", Turn = rad(-8, 0, 0) }),
		box(0, 10.4, -7, 10.6, 1.8, 3, MOSS, { Role = "Head", Turn = rad(-8, 0, 0) }),
		box(0, 5, -5, 6, 4.6, 4.4, dark, { Role = "Head" }),
		box(-2.3, 7.4, -8.7, 2, 1, 0.6, glow, { Neon = true, Role = "Head", Turn = rad(-8, 0, 12) }),
		box(2.3, 7.4, -8.7, 2, 1, 0.6, glow, { Neon = true, Role = "Head", Turn = rad(-8, 0, -12) }),
		box(0, 3.4, -8.4, 5.4, 1.4, 1.2, dark, { Role = "Jaw" }),
		drum(-5.4, 1.8, -3, 2.1, 3.6, dark, { Role = "LegA" }),
		drum(5.4, 1.8, -3, 2.1, 3.6, dark, { Role = "LegB" }),
		drum(-5.4, 1.8, 7, 2.1, 3.6, dark, { Role = "LegB" }),
		drum(5.4, 1.8, 7, 2.1, 3.6, dark, { Role = "LegA" }),
		box(0, 4, 10.6, 2.4, 2, 4, dark, { Turn = rad(-20, 0, 0) }),
	}
	return {
		Pieces = list,
		Pivots = {
			Head = Vector3.new(0, 5.6, -4),
			Jaw = Vector3.new(0, 4, -6),
			LegA = Vector3.new(0, 4, 2),
			LegB = Vector3.new(0, 4, 2),
		},
	}
end

-- A drop of pond water on two feet; `s` makes the small one.
local function drip(kind: string, s: number): DeepModels.Mob
	local look = DeepConfig.Mobs[kind]
	local water, glow = look.Color, look.Glow
	local dark = rgb(22, 52, 56)
	local list = {
		egg(0, 3.6 * s, 0, 8 * s, 6.4 * s, 8 * s, water, { Clear = 0.25 }),
		egg(0, 6.2 * s, 0, 5.4 * s, 5 * s, 5.4 * s, water, { Clear = 0.25, Role = "Head" }),
		egg(
			0,
			8.6 * s,
			0.2 * s,
			2.4 * s,
			3.4 * s,
			2.4 * s,
			shade(water, 0.25),
			{ Role = "Head", Turn = rad(-12, 0, 0) }
		),
		egg(0, 3.4 * s, 0.2 * s, 3.4 * s, 3 * s, 3.4 * s, glow, { Neon = true, Role = "Core" }),
		piece("Ball", -1.3 * s, 6.4 * s, -2.4 * s, Vector3.one * 1.3 * s, dark, { Role = "Head" }),
		piece("Ball", 1.3 * s, 6.4 * s, -2.4 * s, Vector3.one * 1.3 * s, dark, { Role = "Head" }),
		piece("Ball", -1.1 * s, 6.7 * s, -2.9 * s, Vector3.one * 0.5 * s, glow, { Neon = true, Role = "Head" }),
		piece("Ball", 1.5 * s, 6.7 * s, -2.9 * s, Vector3.one * 0.5 * s, glow, { Neon = true, Role = "Head" }),
		box(0, 4.6 * s, -3.6 * s, 2.6 * s, 0.9 * s, 0.8 * s, dark, { Role = "Jaw" }),
		egg(-4.2 * s, 3.8 * s, -0.6 * s, 2 * s, 3 * s, 2 * s, water, { Role = "ArmL", Turn = rad(0, 0, -24) }),
		egg(4.2 * s, 3.8 * s, -0.6 * s, 2 * s, 3 * s, 2 * s, water, { Role = "ArmR", Turn = rad(0, 0, 24) }),
		egg(-1.9 * s, 0.7 * s, -0.4 * s, 3 * s, 1.4 * s, 3.8 * s, shade(water, -0.25), { Role = "LegA" }),
		egg(1.9 * s, 0.7 * s, -0.4 * s, 3 * s, 1.4 * s, 3.8 * s, shade(water, -0.25), { Role = "LegB" }),
	}
	return {
		Pieces = list,
		Pivots = {
			Head = Vector3.new(0, 5 * s, 0),
			Jaw = Vector3.new(0, 5 * s, -2 * s),
			Core = Vector3.new(0, 3.4 * s, 0.2 * s),
			ArmL = Vector3.new(-3.4 * s, 5 * s, 0),
			ArmR = Vector3.new(3.4 * s, 5 * s, 0),
			LegA = Vector3.new(0, 2 * s, 0),
			LegB = Vector3.new(0, 2 * s, 0),
		},
	}
end

local function rootjaw(): DeepModels.Mob
	local look = DeepConfig.Mobs.OldRootjaw
	local bark, glow = look.Color, look.Glow
	local pale, dark = shade(bark, 0.2), shade(bark, -0.4)
	local tooth = rgb(238, 232, 204)
	local list = {
		-- A stump as wide as a hut
		drum(0, 9, 1, 9.4, 12, bark),
		drum(0, 4, 1, 10.6, 3, dark),
		egg(0, 12.6, 1.4, 6, 6, 6, glow, { Neon = true, Role = "Core" }),
		-- The upper half of the head opens like a lid
		drum(0, 19.4, 1, 10, 8, pale, { Role = "Head" }),
		egg(0, 24, 1.4, 21, 6.4, 21, MOSS, { Role = "Head" }),
		egg(-5, 26.6, 4, 8, 4, 8, shade(MOSS, 0.15), { Role = "Head" }),
		box(-4, 20.4, -8.6, 3.6, 2.2, 1.4, glow, { Neon = true, Role = "Head", Turn = rad(0, 14, -16) }),
		box(4, 20.4, -8.6, 3.6, 2.2, 1.4, glow, { Neon = true, Role = "Head", Turn = rad(0, -14, 16) }),
		box(0, 23, -8.4, 14, 2, 3, dark, { Role = "Head", Turn = rad(-10, 0, 0) }),
		box(-5, 15, -8.4, 2, 3.4, 1.6, tooth, { Role = "Head" }),
		box(0, 15, -9.4, 2.2, 3.8, 1.6, tooth, { Role = "Head" }),
		box(5, 15, -8.4, 2, 3.4, 1.6, tooth, { Role = "Head" }),
		-- Antlers of old branches, with lights in them
		box(-6, 31, 2, 1.8, 9, 1.8, dark, { Role = "Head", Turn = rad(0, 0, 24) }),
		box(6.4, 31.6, 1, 1.8, 10, 1.8, dark, { Role = "Head", Turn = rad(8, 0, -28) }),
		egg(-8, 35, 2, 2, 2, 2, FLY, { Neon = true, Role = "Head" }),
		egg(8.8, 36, 1.4, 2, 2, 2, FLY, { Neon = true, Role = "Head" }),
		-- The jaw
		box(0, 11, -8, 15, 4, 6, dark, { Role = "Jaw" }),
		box(-3, 13.8, -10, 2, 3, 1.4, tooth, { Role = "Jaw" }),
		box(3, 13.8, -10, 2, 3, 1.4, tooth, { Role = "Jaw" }),
	}
	for _, side in { -1, 1 } do
		local arm, leg = if side < 0 then "ArmL" else "ArmR", if side < 0 then "LegA" else "LegB"
		add(
			list,
			box(side * 12.4, 14, 0, 4.4, 12, 4.4, bark, { Role = arm, Turn = rad(0, 0, side * 16) }),
			box(side * 15.4, 6.6, -2, 3.4, 10, 3.4, pale, { Role = arm, Turn = rad(-14, 0, side * -8) }),
			egg(side * 15.4, 2.6, -3.6, 6, 4.4, 7, dark, { Role = arm }),
			box(side * 5.4, 2.4, -1, 6, 4.8, 9, dark, { Role = leg, Turn = rad(0, side * 12, 0) }),
			box(side * 6.4, 1, -6.6, 3, 2, 6, bark, { Role = leg, Turn = rad(0, side * 20, 0) })
		)
	end
	return {
		Pieces = list,
		Pivots = {
			Head = Vector3.new(0, 16, 8),
			Jaw = Vector3.new(0, 12, 0),
			Core = Vector3.new(0, 12.6, 1.4),
			ArmL = Vector3.new(-10.4, 19, 0),
			ArmR = Vector3.new(10.4, 19, 0),
			LegA = Vector3.new(0, 5, 0),
			LegB = Vector3.new(0, 5, 0),
		},
	}
end

-- Places ------------------------------------------------------------------------------------------------------------

local function fern(list: { Piece }, x: number, z: number, size: number, blades: number)
	for index = 1, blades do
		table.insert(
			list,
			box(
				x,
				size * 0.42,
				z,
				size * 0.22,
				size,
				0.4,
				if index % 2 == 0 then FERN else shade(FERN, -0.2),
				{ Turn = rad(0, index * 360 / blades, 0) * rad(34, 0, 0) * CFrame.new(0, size * 0.4, 0) }
			)
		)
	end
end

local function growth(roll: Roll, glow: Color3): { Piece }
	local list = { egg(0, 0.3, 0, roll(14, 22), 2, roll(10, 16), MOSS) }
	local pick = roll(0, 1)
	if pick < 0.3 then
		-- A broken pillar with a cap of moss
		local h = roll(14, 34)
		add(
			list,
			drum(0, h / 2, 2, 4.4, h, STONE, { Turn = rad(roll(-5, 5), 0, roll(-5, 5)) }),
			drum(0, 1.2, 2, 5.6, 2.4, shade(STONE, -0.15)),
			egg(0, h, 2, 10.6, 4, 10.6, MOSS),
			box(8, 2, -2, 7, 4, 5, shade(STONE, -0.1), { Turn = rad(12, 30, 18) }),
			egg(8, 4.4, -2, 3, 1.6, 3, glow, { Neon = true, Role = "Lamp" })
		)
	elseif pick < 0.6 then
		-- Ferns around glowing caps
		fern(list, -4, 0, roll(9, 13), 3)
		local h = roll(4, 7)
		add(list, drum(4, h / 2, -1, 0.5, h, rgb(226, 232, 200)), egg(4, h, -1, 3.6, 2.2, 3.6, glow, { Neon = true }))
	elseif pick < 0.82 then
		-- Roots that hang down the wall, with a light among them
		for index = 1, 3 do
			local h = roll(22, 44)
			table.insert(
				list,
				box(index * 5 - 10, 60 - h / 2, 3, 1.4, h, 1.4, shade(ROOT, index * 0.06), { Role = "Sway" })
			)
		end
		add(
			list,
			egg(0, roll(20, 30), 1, 2, 2, 2, FLY, { Neon = true, Role = "Float" }),
			egg(6, 1.4, -3, 6, 2.6, 5, STONE)
		)
	else
		-- A small pond that drips
		add(
			list,
			drum(0, 0.5, -2, 7.6, 0.5, WATER, { Neon = true, Clear = 0.35 }),
			box(0, roll(10, 16), -2, 0.4, 2.4, 0.4, WATER, { Neon = true, Role = "Float" }),
			egg(-7, 1.4, 0, 5, 3, 4.4, STONE),
			egg(6.4, 1, -4, 4, 2.2, 3.4, shade(STONE, -0.15)),
			egg(3, 3, 3, 9, 6, 7, shade(MOSS, -0.2))
		)
	end
	return list
end

-- A golem's head of long ago, fallen on its cheek.
local function head(list: { Piece }, x: number, z: number, s: number, turn: number, quality: Quality)
	local at = CFrame.new(x, 0, z) * rad(0, turn, 0)
	local function put(made: Piece)
		made.At = at * made.At
		table.insert(list, made)
	end
	put(box(0, s * 0.42, 0, s, s * 0.86, s * 0.9, STONE, { Turn = rad(0, 0, 24) }))
	put(
		box(
			-s * 0.2,
			s * 0.62,
			-s * 0.47,
			s * 0.2,
			s * 0.12,
			0.6,
			EYE,
			{ Neon = true, Turn = rad(0, 0, 24), Role = "Lamp" }
		)
	)
	if quality ~= "Low" then
		put(egg(s * 0.16, s * 0.84, 0, s * 0.9, s * 0.3, s * 0.94, MOSS, { Turn = rad(0, 0, 24) }))
	end
	if quality == "High" then
		put(box(s * 0.1, s * 0.3, -s * 0.47, s * 0.2, s * 0.12, 0.6, shade(STONE, -0.5), { Turn = rad(0, 0, 24) }))
	end
end

local function hall(radius: number, index: number, roll: Roll, quality: Quality): { Piece }
	local list: { Piece } = {}
	local start = roll(0, 360)
	local far = radius * 0.72
	head(list, math.cos(math.rad(start)) * far, math.sin(math.rad(start)) * far, 26, 90 - start, quality)
	-- Pillars that held the roof once
	local pillars = if quality == "High" then 3 elseif quality == "Medium" then 2 else 1
	for count = 1, pillars do
		local angle = math.rad(start + count * 360 / (pillars + 1) + roll(-12, 12))
		local x, z, h = math.cos(angle) * radius * 0.78, math.sin(angle) * radius * 0.78, roll(30, 84)
		table.insert(list, drum(x, h / 2, z, 5.4, h, shade(STONE, -0.08), { Turn = rad(roll(-3, 3), 0, roll(-3, 3)) }))
		if quality == "High" then
			table.insert(list, egg(x, h, z, 14, 5, 14, MOSS))
		end
	end
	if quality == "Low" then
		return list
	end
	-- Roots from the roof, and lights among them
	local roots = if quality == "High" then 3 else 2
	for count = 1, roots do
		local angle, out = math.rad(start + count * 97 + index * 40), radius * roll(0.15, 0.5)
		local h = roll(16, 34)
		table.insert(
			list,
			box(
				math.cos(angle) * out,
				82 - h / 2,
				math.sin(angle) * out,
				2,
				h,
				2,
				shade(ROOT, count * 0.05),
				{ Role = "Sway" }
			)
		)
	end
	if quality == "High" then
		table.insert(list, egg(roll(-20, 20), 50, roll(-20, 20), 2.6, 2.6, 2.6, FLY, { Neon = true, Role = "Float" }))
	end
	return list
end

-- A shallow pond in a ring of standing stones; the roots of the roof hang over it.
local function arena(radius: number, roll: Roll, quality: Quality): { Piece }
	local list = {
		drum(0, 0.12, 0, radius * 0.5, 0.2, WATER, { Neon = true, Clear = 0.8 }),
	}
	local stones = if quality == "High" then 8 elseif quality == "Medium" then 6 else 5
	for index = 1, stones do
		local angle = index / stones * math.pi * 2
		local x, z, h = math.cos(angle) * radius * 0.9, math.sin(angle) * radius * 0.9, roll(26, 54)
		table.insert(
			list,
			box(
				x,
				h / 2,
				z,
				9,
				h,
				7,
				shade(STONE, roll(-0.15, 0.05)),
				{ Turn = rad(roll(-5, 5), -math.deg(angle), roll(-5, 5)) }
			)
		)
		if quality == "High" or (quality == "Medium" and index < 6) then
			table.insert(list, egg(x * 0.96, h * 0.6, z * 0.96, 2.6, 4, 2.6, EYE, { Neon = true, Role = "Lamp" }))
		end
	end
	if quality == "High" then
		table.insert(
			list,
			drum(0, 0.16, 0, radius * 0.2, 0.2, shade(WATER, 0.4), { Neon = true, Clear = 0.7, Role = "Pulse" })
		)
		for index = 1, 6 do
			local angle, h = index / 6 * math.pi * 2 + 0.4, roll(18, 36)
			local out = radius * roll(0.2, 0.7)
			table.insert(
				list,
				box(
					math.cos(angle) * out,
					83 - h / 2,
					math.sin(angle) * out,
					2.4,
					h,
					2.4,
					shade(ROOT, index * 0.03),
					{ Role = "Sway" }
				)
			)
		end
	end
	return list
end

-- Sites -------------------------------------------------------------------------------------------------------------

local function bell(_roll: Roll, used: boolean, _quality: Quality): { Piece }
	local bronze = rgb(150, 164, 138)
	return {
		box(-6.4, 9, 0, 3, 18, 3.4, STONE, { Turn = rad(0, 0, -3) }),
		box(6.4, 9, 0, 3, 18, 3.4, shade(STONE, -0.1), { Turn = rad(0, 0, 3) }),
		box(0, 19, 0, 19, 3, 4.4, shade(STONE, 0.1)),
		egg(0, 20.8, 0, 16, 2.4, 5, MOSS),
		drum(
			0,
			11.6,
			0,
			4.4,
			7,
			bronze,
			{ Turn = rad(if used then 16 else 0, 0, 0), Role = if used then "Sway" else nil }
		),
		egg(0, 15.2, 0, 7.6, 4, 7.6, bronze),
		drum(0, 8.2, 0, 4.9, 0.8, if used then EYE else shade(bronze, -0.3), { Neon = used }),
		box(
			0,
			12,
			-4.5,
			1.2,
			3,
			0.4,
			EYE,
			{ Neon = true, Clear = if used then 0 else 0.6, Role = if used then nil else "Pulse" }
		),
	}
end

local function spring(roll: Roll, used: boolean, _quality: Quality): { Piece }
	local list = {
		drum(0, 1.2, 0, 8, 2.4, STONE),
		drum(
			0,
			2.5,
			0,
			6.8,
			0.3,
			if used then shade(STONE, -0.45) else WATER,
			{ Neon = not used, Clear = if used then 0 else 0.2 }
		),
		box(0, 9, 6, 9, 18, 5, shade(STONE, -0.12), { Turn = rad(-6, 0, 3) }),
		egg(0, 17.6, 5, 11, 4, 7, MOSS),
		box(0, 12.4, 2.6, 2.4, 1.6, 3.4, shade(STONE, 0.15)),
	}
	if not used then
		add(
			list,
			box(0, 7.4, 1.4, 0.7, 9.4, 0.7, WATER, { Neon = true, Clear = 0.3, Role = "Pulse" }),
			egg(0, 3, 0, 3, 1, 3, shade(WATER, 0.5), { Neon = true, Role = "Float" })
		)
	end
	table.insert(list, box(roll(-9, -7), 4, 2, 1.6, 9, 0.4, FERN, { Turn = rad(0, 30, 26) }))
	return list
end

local function seed(_roll: Roll, used: boolean, _quality: Quality): { Piece }
	-- A small golem of the old people, sitting, with its hands held out
	local list = {
		box(0, 4.4, 2, 8, 8, 6.4, STONE, { Turn = rad(-6, 0, 0) }),
		box(0, 10.6, 1.6, 6, 5, 5.4, shade(STONE, 0.1), { Turn = rad(10, 0, 0) }),
		egg(0, 13.4, 2, 6.6, 2.4, 6, MOSS),
		box(-1.4, 10.4, -1.2, 1, 0.7, 0.5, EYE, { Neon = true, Clear = if used then 0.7 else 0 }),
		box(1.4, 10.4, -1.2, 1, 0.7, 0.5, EYE, { Neon = true, Clear = if used then 0.7 else 0 }),
		box(-3.4, 4.6, -3, 2.4, 2.2, 6, shade(STONE, -0.15), { Turn = rad(-14, -18, 0) }),
		box(3.4, 4.6, -3, 2.4, 2.2, 6, shade(STONE, -0.15), { Turn = rad(-14, 18, 0) }),
	}
	if not used then
		table.insert(list, egg(0, 7.4, -5, 3.4, 4.4, 3.4, FLY, { Neon = true, Role = "Float" }))
	end
	return list
end

local function fallen(roll: Roll, _used: boolean, quality: Quality): { Piece }
	local list: { Piece } = {}
	head(list, 0, 0, 15, roll(-25, 25), quality)
	if quality ~= "Low" then
		fern(list, 11, -2, 8, 3)
	end
	return list
end

local function root(roll: Roll): { Piece }
	return {
		egg(0, 0.3, 0, 13, 1.2, 13, shade(ROOT, -0.45)),
		box(-2, 1.6, 0, 1.6, 5, 1.6, ROOT, { Turn = rad(roll(20, 50), roll(0, 360), 30) }),
		box(2.4, 1.2, 1, 1.3, 4, 1.3, shade(ROOT, 0.15), { Turn = rad(roll(-50, -20), roll(0, 360), -24) }),
		egg(0, 0.9, -1, 1.8, 1.2, 1.8, rgb(255, 196, 110), { Neon = true, Role = "Pulse" }),
	}
end

local Area: AreaTypes.Area = {
	Growth = growth,
	Mobs = {
		Mossback = mossback,
		Dripling = function(): DeepModels.Mob
			return drip("Dripling", 1)
		end,
		Driplet = function(): DeepModels.Mob
			return drip("Driplet", 0.58)
		end,
		OldRootjaw = rootjaw,
	},
	Sites = { Bell = bell, Spring = spring, Seed = seed, Head = fallen },
	Vents = { Root = root },
	Hall = hall,
	Arena = arena,
	Looks = {
		MossyRoot = { Color = ROOT, From = "Below", Shape = "Cylinder", Size = 22, Sound = "MossyRoot" },
		MossySnap = { Color = rgb(238, 232, 204), From = "Below", Shape = "Block", Size = 10, Sound = "MossyRoot" },
		MossyRoots = { Color = shade(ROOT, 0.15), From = "Along", Shape = "Cylinder", Size = 5, Sound = "MossyRoot" },
		MossyRipple = { Color = WATER, Neon = true, Sound = "MossyBell" },
		MossyDrops = { Color = WATER, From = "Above", Shape = "Ball", Size = 6, Neon = true, Sound = "MossyDrip" },
	},
	Murmurs = {
		{ Sound = "MossyDrip", Every = { 3, 8 }, Loud = 0.6 },
		{ Sound = "MossySong", Every = { 50, 90 }, Loud = 0.5 },
	},
}

return table.freeze(Area)
