--!strict
-- How Amber Tunnels look: an abandoned mine in honey-coloured amber. The numbers are in Config/Deep/Amber.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)

local DeepModels = require(script.Parent.Parent.DeepModels)
local AreaTypes = require(script.Parent.AreaTypes)

local rgb = Color3.fromRGB
local WOOD, IRON, LAMP = rgb(142, 98, 60), rgb(96, 102, 116), rgb(255, 206, 120)
local AMBER, HONEY, RESIN = rgb(255, 176, 64), rgb(255, 214, 120), rgb(206, 112, 30)
local SOOT, ROPE, GOLD, RED = rgb(40, 32, 30), rgb(196, 170, 120), rgb(250, 200, 80), rgb(226, 70, 50)

type Piece = DeepModels.Piece
type Roll = DeepModels.Roll
type Quality = DeepModels.Quality

local box, egg, drum, piece, rad, shade =
	DeepModels.Box, DeepModels.Egg, DeepModels.Drum, DeepModels.Piece, DeepModels.Turn, DeepModels.Shade

local function ball(x: number, y: number, z: number, size: number, color: Color3, role: string?): Piece
	return piece("Ball", x, y, z, Vector3.one * size, color, { Neon = true, Role = role })
end

-- The first so many of a list: the most important pieces come first.
local function first(list: { Piece }, quality: Quality, high: number, medium: number, low: number): { Piece }
	local most = if quality == "High" then high elseif quality == "Medium" then medium else low
	for index = #list, most + 1, -1 do
		list[index] = nil
	end
	return list
end

-- Mobs --------------------------------------------------------------------------------------------------------------

local function pilferling(): DeepModels.Mob
	local look = DeepConfig.Mobs.Pilferling
	local skin, glow = look.Color, look.Glow
	local dark, sack = shade(skin, -0.35), rgb(190, 150, 96)
	return {
		Pieces = {
			egg(0, 4.2, 0.4, 4.6, 5, 4.4, skin),
			-- The sack on its back, with something shining out of it
			egg(0, 5.6, 3.4, 6.4, 7, 5.6, sack, { Role = "Core" }),
			egg(0, 8.8, 3.6, 2.6, 2, 2.6, shade(sack, -0.25), { Role = "Core" }),
			box(0.6, 9.6, 3.4, 1.4, 1.4, 1.4, glow, { Neon = true, Role = "Core", Turn = rad(30, 40, 20) }),
			box(0, 5.4, 0.6, 5, 0.7, 4.8, shade(sack, -0.3)),
			-- A big head under a miner's cap with a candle
			egg(0, 7.6, -1.4, 5, 4.2, 4.6, shade(skin, 0.1), { Role = "Head" }),
			egg(0, 9.2, -1.2, 5.6, 2.2, 5.2, dark, { Role = "Head" }),
			box(0, 8.8, -3.8, 4.4, 0.5, 1.8, dark, { Role = "Head" }),
			ball(0, 10.6, -2.4, 1.3, glow, "Head"),
			ball(-1.2, 7.8, -3.5, 1.4, glow, "Head"),
			ball(1.2, 7.8, -3.5, 1.4, glow, "Head"),
			box(0, 6.4, -3.4, 2.2, 0.5, 0.6, SOOT, { Role = "Jaw" }),
			box(-3.4, 8.2, -1, 0.7, 3.4, 2.2, skin, { Role = "Head", Turn = rad(0, 0, 34) }),
			box(3.4, 8.2, -1, 0.7, 3.4, 2.2, skin, { Role = "Head", Turn = rad(0, 0, -34) }),
			box(-2.9, 4, -1.6, 1.2, 4, 1.2, skin, { Role = "ArmL", Turn = rad(-40, 0, 0) }),
			box(2.9, 4, -1.6, 1.2, 4, 1.2, skin, { Role = "ArmR", Turn = rad(-40, 0, 0) }),
			box(-1.4, 1, 0, 1.6, 2.2, 2.6, dark, { Role = "LegA" }),
			box(1.4, 1, 0, 1.6, 2.2, 2.6, dark, { Role = "LegB" }),
		},
		Pivots = {
			Head = Vector3.new(0, 6.4, -0.6),
			Jaw = Vector3.new(0, 6.6, -1.6),
			Core = Vector3.new(0, 4, 1.6),
			ArmL = Vector3.new(-2.9, 5.6, -0.4),
			ArmR = Vector3.new(2.9, 5.6, -0.4),
			LegA = Vector3.new(0, 2.2, 0.2),
			LegB = Vector3.new(0, 2.2, 0.2),
		},
	}
end

local function drillsnout(): DeepModels.Mob
	local look = DeepConfig.Mobs.Drillsnout
	local hide, glow = look.Color, look.Glow
	local dark, steel = shade(hide, -0.35), rgb(170, 176, 190)
	local list = {
		egg(0, 4.6, 2.4, 10, 8, 13, hide),
		-- Plates of amber along the back
		box(0, 8.6, 0.4, 5, 2.4, 3.4, AMBER, { Neon = true, Clear = 0.15, Turn = rad(24, 0, 0) }),
		box(0, 8.6, 3.8, 4.4, 2.2, 3.2, RESIN, { Turn = rad(-10, 0, 0) }),
		box(0, 7.4, 7, 3.4, 1.8, 3, AMBER, { Neon = true, Clear = 0.15, Turn = rad(-34, 0, 0) }),
		egg(0, 4.6, -4.4, 7.6, 6.4, 6.4, shade(hide, 0.1), { Role = "Head" }),
		ball(-2.6, 6.2, -6.2, 1.3, glow, "Head"),
		ball(2.6, 6.2, -6.2, 1.3, glow, "Head"),
		-- The drill: it turns (Poses)
		drum(0, 4.2, -7.6, 2.6, 2, steel, { Role = "Jaw", Turn = rad(90, 0, 0) }),
		drum(0, 4.2, -9.4, 1.9, 2, shade(steel, -0.2), { Role = "Jaw", Turn = rad(90, 0, 0) }),
		drum(0, 4.2, -11.2, 1.2, 2, steel, { Role = "Jaw", Turn = rad(90, 0, 0) }),
		drum(0, 4.2, -12.8, 0.6, 1.6, glow, { Role = "Jaw", Neon = true, Turn = rad(90, 0, 0) }),
		box(0, 4.2, -9.4, 4.6, 0.6, 1.2, shade(steel, 0.2), { Role = "Jaw", Turn = rad(0, 0, 30) }),
	}
	for _, side in { -1, 1 } do
		-- Shovel claws in front, short legs behind
		table.insert(
			list,
			box(
				side * 5.6,
				2,
				-3,
				3.6,
				1.4,
				5,
				dark,
				{ Role = if side < 0 then "ArmL" else "ArmR", Turn = rad(0, side * -24, 0) }
			)
		)
		table.insert(
			list,
			box(
				side * 6.6,
				1.6,
				-5.6,
				3.2,
				0.7,
				1.6,
				HONEY,
				{ Role = if side < 0 then "ArmL" else "ArmR", Turn = rad(0, side * -24, 0) }
			)
		)
		table.insert(list, box(side * 4.4, 1.2, 6, 2.6, 2.6, 3.4, dark, { Role = if side < 0 then "LegA" else "LegB" }))
	end
	return {
		Pieces = list,
		Pivots = {
			Head = Vector3.new(0, 4.6, -2),
			Jaw = Vector3.new(0, 4.2, -9),
			ArmL = Vector3.new(-4.4, 2.4, -1),
			ArmR = Vector3.new(4.4, 2.4, -1),
			LegA = Vector3.new(0, 2.6, 6),
			LegB = Vector3.new(0, 2.6, 6),
		},
	}
end

-- A boiler on legs with a lantern for a head, a pick for one hand and a cart wheel for the other.
local function foreman(): DeepModels.Mob
	local look = DeepConfig.Mobs.ForemanClank
	local iron, glow = look.Color, look.Glow
	local pale, dark, brass = shade(iron, 0.22), shade(iron, -0.4), rgb(214, 160, 70)
	local list = {
		drum(0, 17, 0.6, 8.4, 13, iron),
		drum(0, 23.8, 0.6, 8.9, 1.4, brass),
		drum(0, 10.8, 0.6, 8.9, 1.4, brass),
		egg(0, 24.6, 0.6, 16, 5, 16, pale),
		-- The fire door
		box(0, 16.6, -7.4, 8, 7, 1.6, dark),
		box(0, 16.6, -8.1, 5.6, 4.6, 0.8, glow, { Neon = true, Role = "Core" }),
		box(0, 16.6, -8.5, 6.4, 0.7, 0.6, dark),
		box(0, 16.6, -8.5, 0.7, 5.2, 0.6, dark),
		-- Chimney
		drum(5, 29.4, 5, 2.2, 8, dark, { Turn = rad(8, 0, -8) }),
		egg(5.8, 34.6, 5.8, 4.4, 3, 4.4, rgb(226, 220, 210), { Clear = 0.45 }),
		-- Head: a mine lantern under a tin hat
		box(0, 29.4, -1.6, 7, 6, 6.4, glow, { Neon = true, Clear = 0.2, Role = "Head" }),
		box(0, 26.2, -1.6, 8, 1, 7.4, dark, { Role = "Head" }),
		egg(0, 33, -1.6, 10.4, 3.6, 10, brass, { Role = "Head" }),
		box(0, 32.2, -6.4, 7, 0.7, 3, brass, { Role = "Head" }),
		box(-1.8, 29.8, -4.9, 1.6, 2.2, 0.6, SOOT, { Role = "Head" }),
		box(1.8, 29.8, -4.9, 1.6, 2.2, 0.6, SOOT, { Role = "Head" }),
		box(0, 27.6, -4.9, 4.6, 0.8, 0.6, SOOT, { Role = "Jaw" }),
		-- Left arm: a great pick
		egg(-11, 24, 0, 6, 6, 6, pale, { Role = "ArmL" }),
		box(-12.4, 17.6, -1, 3.4, 11, 3.4, dark, { Role = "ArmL" }),
		box(-12.4, 11, -3, 2, 2, 15, WOOD, { Role = "ArmL" }),
		box(-12.4, 11, -10.4, 13, 2.4, 2.4, pale, { Role = "ArmL", Turn = rad(0, 0, 8) }),
		-- Right arm: a cart wheel
		egg(11, 24, 0, 6, 6, 6, pale, { Role = "ArmR" }),
		box(12.4, 17.6, -1, 3.4, 11, 3.4, dark, { Role = "ArmR" }),
		piece("Cylinder", 12.4, 10.4, -2.4, Vector3.new(2.4, 11, 11), iron, { Role = "ArmR" }),
		piece("Cylinder", 12.4, 10.4, -2.4, Vector3.new(2.8, 4, 4), glow, { Neon = true, Role = "ArmR" }),
	}
	for _, side in { -1, 1 } do
		local leg = if side < 0 then "LegA" else "LegB"
		table.insert(list, drum(side * 4.6, 6, 0.6, 2, 8.4, dark, { Role = leg }))
		table.insert(list, box(side * 4.8, 1.3, -0.8, 6.4, 2.6, 9.6, pale, { Role = leg }))
	end
	return {
		Pieces = list,
		Pivots = {
			Head = Vector3.new(0, 26.4, -1),
			Jaw = Vector3.new(0, 28.4, -3),
			Core = Vector3.new(0, 16.6, -8.1),
			ArmL = Vector3.new(-11, 24, 0),
			ArmR = Vector3.new(11, 24, 0),
			LegA = Vector3.new(0, 10, 0.6),
			LegB = Vector3.new(0, 10, 0.6),
		},
	}
end

-- What stands there ---------------------------------------------------------------------------------------------------

local function growth(roll: Roll, glow: Color3): { Piece }
	local pick = roll(0, 1)
	if pick < 0.3 then
		-- A pit prop with a lantern on a rope
		local hang = roll(4, 8)
		return {
			box(-8, 17, 0, 3.4, 34, 3.4, WOOD, { Turn = rad(0, 0, -3) }),
			box(8, 17, 0, 3.4, 34, 3.4, shade(WOOD, -0.12), { Turn = rad(0, 0, 3) }),
			box(0, 34.6, 0, 24, 3.6, 4.4, shade(WOOD, 0.1)),
			box(-5.4, 30, 0, 2, 11, 2, shade(WOOD, -0.2), { Turn = rad(0, 0, -45) }),
			box(3, 32.8 - hang / 2, -1, 0.4, hang, 0.4, ROPE, { Role = "Sway" }),
			ball(3, 31.4 - hang, -1, 3.2, LAMP, if roll(0, 1) < 0.25 then "Lamp" else nil),
		}
	elseif pick < 0.62 then
		-- Honeycomb of amber growing out of the wall
		local list = {}
		for index = 1, 5 do
			local h = roll(7, 22)
			local x, z = (index - 3) * 4.6 + roll(-1, 1), (index % 2) * 3.4 - 1
			table.insert(
				list,
				piece(
					"Cylinder",
					x,
					h / 2,
					z,
					Vector3.new(h, 6, 6),
					if index % 2 == 0 then glow else shade(RESIN, index * 0.05),
					{ Neon = index % 2 == 0, Clear = 0.2, Turn = rad(roll(-8, 8), 0, 90 + roll(-8, 8)) }
				)
			)
		end
		table.insert(list, egg(0, 0.5, -1, 30, 2.4, 13, shade(RESIN, -0.35)))
		return list
	elseif pick < 0.82 then
		-- A great drop of amber with something small in it
		local h = roll(15, 24)
		return {
			egg(0, h * 0.5, 1, h * 0.62, h, h * 0.5, AMBER, { Neon = true, Clear = 0.45, Role = "Pulse" }),
			egg(0, h * 0.5, 1, h * 0.36, h * 0.6, h * 0.26, RESIN),
			egg(0, h * 0.56, 0.6, h * 0.12, h * 0.22, h * 0.12, SOOT, { Turn = rad(0, 0, roll(-30, 30)) }),
			box(-1.6, h * 0.5, 0.6, h * 0.2, 0.5, 0.5, SOOT, { Turn = rad(0, 0, 28) }),
			box(1.6, h * 0.5, 0.6, h * 0.2, 0.5, 0.5, SOOT, { Turn = rad(0, 0, -28) }),
			egg(0, 0.6, 0, h * 0.9, 2.6, h * 0.6, shade(RESIN, -0.3)),
		}
	end
	-- Crates, a keg and a pick left behind
	return {
		box(-4, 3.4, 0, 7, 6.8, 7, WOOD, { Turn = rad(0, roll(-20, 20), 0) }),
		box(-3, 9, 0.4, 5, 4.6, 5, shade(WOOD, 0.14), { Turn = rad(0, roll(-30, 30), 0) }),
		drum(4.6, 3.6, -1, 3.2, 7.2, shade(WOOD, -0.15)),
		drum(4.6, 5, -1, 3.4, 0.8, IRON),
		box(9, 5.4, 1.6, 1.1, 12, 1.1, shade(WOOD, 0.2), { Turn = rad(-14, 0, -20) }),
		box(10.8, 10.6, 3, 8, 1.4, 1.4, IRON, { Turn = rad(-14, 0, -20) }),
	}
end

local function lantern(_roll: Roll, used: boolean, _quality: Quality): { Piece }
	local lit = used
	local list = {
		box(0, 14, 2.4, 2.6, 28, 2.6, WOOD),
		box(0, 26.4, -2, 2, 2, 11, shade(WOOD, 0.1)),
		box(0, 23, 0, 1.4, 8, 1.4, shade(WOOD, -0.2), { Turn = rad(-45, 0, 0) }),
		box(0, 22.6, -6, 0.5, 6, 0.5, IRON),
		-- The lantern itself
		box(
			0,
			16.4,
			-6,
			5.6,
			6.4,
			5.6,
			if lit then HONEY else rgb(70, 62, 56),
			{ Neon = lit, Clear = if lit then 0.1 else 0.35, Role = if lit then "Lamp" else nil }
		),
		box(0, 20, -6, 6.6, 1, 6.6, IRON),
		box(0, 12.8, -6, 6.6, 1, 6.6, IRON),
	}
	if lit then
		table.insert(list, egg(0, 16.4, -6, 3, 4.4, 3, rgb(255, 244, 200), { Neon = true, Role = "Fire" }))
	end
	return list
end

local function keg(_roll: Roll, used: boolean, _quality: Quality): { Piece }
	if used then
		return {
			drum(0, 0.15, 0, 11, 0.3, SOOT),
			box(-3, 0.8, 2, 5, 1, 1.6, shade(WOOD, -0.5), { Turn = rad(0, 30, 12) }),
			box(4, 0.7, -2, 4, 1, 1.4, shade(WOOD, -0.5), { Turn = rad(0, -50, -10) }),
			piece("Cylinder", 1, 0.5, 4, Vector3.new(0.8, 6, 6), IRON, { Turn = rad(0, 0, 80) }),
		}
	end
	return {
		drum(0, 5.4, 0, 4.6, 10.8, shade(WOOD, -0.1)),
		drum(0, 5.4, 0, 5.1, 5, WOOD),
		drum(0, 8.6, 0, 4.9, 0.9, IRON),
		drum(0, 2.2, 0, 4.9, 0.9, IRON),
		box(0, 5.4, -4.9, 4.6, 3.4, 0.6, RED),
		box(0.6, 12.4, 0, 0.5, 3.4, 0.5, ROPE, { Turn = rad(0, 0, -20) }),
		ball(1.2, 14.2, 0, 1.6, rgb(255, 230, 140), "Fire"),
		drum(0, 0.15, 0, 8, 0.3, RED, { Neon = true, Clear = 0.75 }),
	}
end

local function pay(_roll: Roll, used: boolean, _quality: Quality): { Piece }
	local list = {
		box(0, 3.6, 0, 15, 7.2, 9.4, shade(IRON, -0.25)),
		box(-5.4, 3.6, 0, 1.6, 7.6, 9.8, GOLD),
		box(5.4, 3.6, 0, 1.6, 7.6, 9.8, GOLD),
	}
	if used then
		table.insert(list, box(0, 10.4, 5.6, 15.4, 2, 9.4, IRON, { Turn = rad(-70, 0, 0) }))
		table.insert(list, box(0, 6.8, 0, 12, 0.6, 7.4, SOOT))
		return list
	end
	table.insert(list, box(0, 8.2, 0, 15.4, 2, 9.8, IRON))
	table.insert(list, box(0, 6.2, -5, 3, 3.4, 0.8, GOLD, { Neon = true, Role = "Pulse" }))
	table.insert(list, ball(-9, 1.4, -4, 2.6, AMBER, nil))
	table.insert(list, ball(9.6, 1.2, -2, 2.2, GOLD, nil))
	table.insert(list, drum(0, 0.15, 0, 13, 0.3, GOLD, { Neon = true, Clear = 0.8 }))
	return list
end

-- A beetle as big as a golem, asleep in a block of amber.
local function sealed(roll: Roll, _used: boolean, _quality: Quality): { Piece }
	local lean = roll(-6, 6)
	return {
		box(0, 15, 2, 20, 30, 13, AMBER, { Neon = true, Clear = 0.5, Turn = rad(-4, 12, lean), Role = "Pulse" }),
		egg(0, 15, 2, 9, 15, 6, SOOT, { Turn = rad(0, 0, lean) }),
		egg(0, 24, 2, 5.4, 5, 4.6, SOOT, { Turn = rad(0, 0, lean) }),
		box(-5.6, 17, 2, 6, 0.9, 0.9, SOOT, { Turn = rad(0, 0, 35 + lean) }),
		box(5.6, 17, 2, 6, 0.9, 0.9, SOOT, { Turn = rad(0, 0, -35 + lean) }),
		box(-5.6, 11, 2, 6, 0.9, 0.9, SOOT, { Turn = rad(0, 0, -30 + lean) }),
		box(5.6, 11, 2, 6, 0.9, 0.9, SOOT, { Turn = rad(0, 0, 30 + lean) }),
		egg(0, 1, 0, 28, 3.4, 18, shade(RESIN, -0.3)),
	}
end

local function wreck(roll: Roll, _used: boolean, _quality: Quality): { Piece }
	local tip = roll(50, 75)
	return {
		box(0, 5, 0, 13, 8, 9, IRON, { Turn = rad(0, 14, tip) }),
		box(0, 5, 0, 11.4, 8.4, 7.4, SOOT, { Turn = rad(0, 14, tip) }),
		piece("Cylinder", -1, 8.6, -4.4, Vector3.new(1.2, 5, 5), shade(IRON, -0.3), { Turn = rad(0, 104, 0) }),
		piece("Cylinder", -1, 8.6, 4.4, Vector3.new(1.2, 5, 5), shade(IRON, -0.3), { Turn = rad(0, 104, 0) }),
		-- What it carried
		egg(8, 1.6, -1, 9, 3.6, 8, shade(DeepConfig.Veins.Ore.Color, -0.2)),
		box(10, 2.6, -3, 2.6, 2.6, 2.6, DeepConfig.Veins.Ore.Color, { Turn = rad(20, 30, 10) }),
		box(6.4, 3, 1.4, 2.2, 2.2, 2.2, AMBER, { Neon = true, Turn = rad(40, 10, 30) }),
		box(0, 0.3, 0, 1, 0.6, 26, IRON, { Turn = rad(0, 14, 0) }),
	}
end

-- Rails run from here along the line, with a red signal where the cart comes from.
local function rails(_roll: Roll): { Piece }
	return {
		box(0, 0.12, -45, 9, 0.24, 92, shade(WOOD, -0.45)),
		box(-3, 0.5, -45, 0.9, 0.6, 92, IRON),
		box(3, 0.5, -45, 0.9, 0.6, 92, IRON),
		ball(0, 1.6, 1.6, 3, RED, "Pulse"),
	}
end

-- Around a hall: a ring of amber columns with a creature in each, or a hoist frame with its wheel high above.
local function hall(radius: number, index: number, roll: Roll, quality: Quality): { Piece }
	local list: { Piece } = {}
	local turn = roll(0, math.pi * 2)
	if index % 2 == 0 then
		-- The great wheel under the roof, lanterns on long ropes
		local out = radius * 0.62
		list = {
			piece(
				"Cylinder",
				0,
				70,
				0,
				Vector3.new(3, 44, 44),
				IRON,
				{ Turn = rad(0, math.deg(turn), 0), Role = "Spin" }
			),
			ball(0, 49, 0, 7, LAMP, "Lamp"),
			box(0, 60, 0, 0.8, 18, 0.8, ROPE, { Role = "Sway" }),
		}
		for step = 1, 4 do
			local angle = turn + step / 4 * math.pi * 2
			local x, z = math.cos(angle) * out, math.sin(angle) * out
			table.insert(
				list,
				box(x, 39, z, 5, 78, 5, shade(WOOD, -0.1 + step * 0.04), { Turn = rad(0, -math.deg(angle), 5) })
			)
		end
		for step = 1, 4 do
			local angle = turn + step / 4 * math.pi * 2
			local x, z = math.cos(angle) * out, math.sin(angle) * out
			table.insert(list, box(x / 2, 74, z / 2, out, 3.4, 3.4, WOOD, { Turn = rad(0, -math.deg(angle), 0) }))
		end
		table.insert(list, drum(0, 70, 0, 4, 5, shade(IRON, -0.3)))
		table.insert(list, ball(math.cos(turn) * out * 0.5, 56, math.sin(turn) * out * 0.5, 4.4, HONEY, "Float"))
		table.insert(list, ball(-math.cos(turn) * out * 0.5, 52, -math.sin(turn) * out * 0.5, 4.4, HONEY, "Float"))
		return first(list, quality, 14, 7, 3)
	end
	local out = radius * 0.72
	for step = 1, 4 do
		local angle = turn + step / 4 * math.pi * 2
		local x, z = math.cos(angle) * out, math.sin(angle) * out
		local h = roll(46, 70)
		table.insert(
			list,
			piece(
				"Cylinder",
				x,
				h / 2,
				z,
				Vector3.new(h, 17, 17),
				AMBER,
				{ Neon = true, Clear = 0.42, Turn = rad(0, roll(0, 60), 90) }
			)
		)
	end
	for step = 1, 4 do
		local angle = turn + step / 4 * math.pi * 2
		local x, z = math.cos(angle) * out, math.sin(angle) * out
		table.insert(
			list,
			egg(x, roll(16, 30), z, 7, 14, 6, SOOT, { Turn = rad(roll(-20, 20), roll(0, 180), roll(-30, 30)) })
		)
	end
	for step = 1, 4 do
		local angle = turn + step / 4 * math.pi * 2
		local x, z = math.cos(angle) * out, math.sin(angle) * out
		table.insert(list, egg(x, 1.4, z, 30, 4.4, 30, shade(RESIN, -0.3)))
	end
	table.insert(list, ball(0, 58, 0, 9, HONEY, "Lamp"))
	table.insert(list, box(0, 72, 0, 0.9, 22, 0.9, ROPE, { Role = "Sway" }))
	return first(list, quality, 14, 7, 3)
end

-- The winding house: a ring of track, tall frames with lanterns and the wheel that still turns.
local function arena(radius: number, roll: Roll, quality: Quality): { Piece }
	local list: { Piece } = {
		drum(0, 0.1, 0, radius * 0.86, 0.2, shade(WOOD, -0.5)),
		drum(0, 0.14, 0, radius * 0.8, 0.22, rgb(96, 72, 54)),
		piece("Cylinder", 0, 66, 0, Vector3.new(4, 60, 60), IRON, { Turn = rad(0, roll(0, 180), 0), Role = "Spin" }),
		ball(0, 50, 0, 9, AMBER, "Lamp"),
		drum(0, 0.2, 0, 16, 0.3, AMBER, { Neon = true, Clear = 0.6, Role = "Pulse" }),
		box(0, 61, 0, 1, 14, 1, ROPE, { Role = "Sway" }),
	}
	local out = radius * 0.9
	for step = 1, 6 do
		local angle = step / 6 * math.pi * 2 + 0.4
		local x, z = math.cos(angle) * out, math.sin(angle) * out
		table.insert(list, box(x, 36, z, 6, 72, 6, shade(WOOD, -0.15), { Turn = rad(0, -math.deg(angle), 6) }))
	end
	for step = 1, 6 do
		local angle = step / 6 * math.pi * 2 + 0.4
		local x, z = math.cos(angle) * (out - 7), math.sin(angle) * (out - 7)
		table.insert(
			list,
			ball(x, 30, z, 5, if step % 2 == 0 then HONEY else LAMP, if step % 3 == 0 then "Lamp" else "Float")
		)
	end
	for step = 1, 6 do
		local angle = step / 6 * math.pi * 2 + 0.4 + math.pi / 6
		local x, z = math.cos(angle) * out, math.sin(angle) * out
		local h = roll(26, 48)
		table.insert(
			list,
			piece(
				"Cylinder",
				x,
				h / 2,
				z,
				Vector3.new(h, 14, 14),
				AMBER,
				{ Neon = true, Clear = 0.45, Turn = rad(0, 0, 90) }
			)
		)
	end
	return first(list, quality, 24, 12, 6)
end

local Area: AreaTypes.Area = {
	Growth = growth,
	Mobs = { Pilferling = pilferling, Drillsnout = drillsnout, ForemanClank = foreman },
	Sites = { AmberLantern = lantern, AmberKeg = keg, AmberPay = pay, AmberSealed = sealed, AmberWreck = wreck },
	Vents = { ["Runaway Cart"] = rails },
	Hall = hall,
	Arena = arena,
	Looks = {
		AmberCart = { Color = IRON, From = "Along", Shape = "Block", Size = 9, Sound = "AmberCart" },
		AmberBlast = {
			Color = rgb(255, 150, 60),
			From = "Below",
			Shape = "Ball",
			Size = 24,
			Neon = true,
			Sound = "AmberBlast",
		},
		AmberSteam = { Color = rgb(236, 232, 224), From = "Along", Shape = "Ball", Size = 7, Sound = "AmberClank" },
		AmberLamps = { Color = LAMP, From = "Above", Shape = "Ball", Size = 5, Neon = true, Sound = "AmberClank" },
		AmberDrill = { Color = RESIN, From = "Below", Shape = "Block", Size = 9 },
	},
	Poses = {
		-- The drill never stops; faster before it strikes
		Drillsnout = function(pose: DeepModels.Pose, info: AreaTypes.PoseInfo)
			pose.Turns.Jaw = CFrame.Angles(0, 0, info.Now * (8 + info.Ready * 16) + info.Phase)
		end,
		-- The wheel hand spins up for the charge
		ForemanClank = function(pose: DeepModels.Pose, info: AreaTypes.PoseInfo)
			if info.Attack == "Charge" and info.After < 0.6 then
				pose.Turns.ArmR = (pose.Turns.ArmR or CFrame.identity) * CFrame.Angles(-info.Ready * 1.2, 0, 0)
			end
		end,
	},
	Murmurs = {
		{ Sound = "AmberCreak", Every = { 9, 22 }, Loud = 0.5 },
		{ Sound = "AmberCart", Every = { 28, 55 }, Loud = 0.22 },
	},
}

return table.freeze(Area)
