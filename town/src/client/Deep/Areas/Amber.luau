--!strict
-- How Amber Tunnels look: an abandoned mine in honey-coloured amber. The numbers are in Config/Deep/Amber.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)
local MeshKit = require(Shared.MeshKit)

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
local mesh = DeepModels.Mesh

-- The sculptures of art/deep/amber.py. Creatures are painted darker by GREY and get it as their colour, so that
-- they can still flash white when hit.
local MESHES = {
	"AmberPilferBody",
	"AmberPilferHead",
	"AmberLimb",
	"AmberDrillBody",
	"AmberDrillHead",
	"AmberDrill",
	"AmberClaw",
	"AmberClankBody",
	"AmberClankHead",
	"AmberWheel",
	"AmberPick",
	"AmberFrame",
	"AmberDrop",
	"AmberLantern",
	"AmberCart",
	"AmberKeg",
}
local GREY = rgb(200, 200, 200)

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

local function pilferlingPlain(): DeepModels.Mob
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

local function drillsnoutPlain(): DeepModels.Mob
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
local function foremanPlain(): DeepModels.Mob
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

local function growthPlain(roll: Roll, glow: Color3): { Piece }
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

local function lanternPlain(_roll: Roll, used: boolean, _quality: Quality): { Piece }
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

local function kegPlain(_roll: Roll, used: boolean, _quality: Quality): { Piece }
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

local function payPlain(_roll: Roll, used: boolean, _quality: Quality): { Piece }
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
local function sealedPlain(roll: Roll, _used: boolean, _quality: Quality): { Piece }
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

local function wreckPlain(roll: Roll, _used: boolean, _quality: Quality): { Piece }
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
local function railsPlain(_roll: Roll): { Piece }
	return {
		box(0, 0.12, -45, 9, 0.24, 92, shade(WOOD, -0.45)),
		box(-3, 0.5, -45, 0.9, 0.6, 92, IRON),
		box(3, 0.5, -45, 0.9, 0.6, 92, IRON),
		ball(0, 1.6, 1.6, 3, RED, "Pulse"),
	}
end

-- Around a hall: a ring of amber columns with a creature in each, or a hoist frame with its wheel high above.
local function hallPlain(radius: number, index: number, roll: Roll, quality: Quality): { Piece }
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
local function arenaPlain(radius: number, roll: Roll, quality: Quality): { Piece }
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

-- Sculpted ------------------------------------------------------------------------------------------------------------
-- The same things drawn with the sculptures; the plain ones above are what is left where the engine makes no meshes.

local function pilferling(): DeepModels.Mob
	if not MeshKit.Has("AmberPilferBody") then
		return pilferlingPlain()
	end
	local look = DeepConfig.Mobs.Pilferling
	local skin, glow = look.Color, look.Glow
	local dark = shade(skin, -0.35)
	return {
		Pieces = {
			-- Its belly and the sack on its back are one sculpture; what shines out of the sack is the Core
			mesh("AmberPilferBody", 0, 0, 0, GREY),
			ball(1.3, 10, 3.1, 1.5, glow, "Core"),
			-- A big head under a miner's cap with a candle
			mesh("AmberPilferHead", 0, 0, 0, GREY, { Role = "Head" }),
			ball(0.1, 11.2, -2.4, 1.1, glow, "Head"),
			ball(-1.2, 7.8, -3.4, 1.4, glow, "Head"),
			ball(1.2, 7.8, -3.4, 1.4, glow, "Head"),
			egg(0, 6.15, -3.5, 2.6, 0.9, 1.5, shade(skin, -0.15), { Role = "Jaw" }),
			mesh("AmberLimb", -2.7, 5.4, -0.4, skin, { Role = "ArmL", Scale = 0.7, Turn = rad(42, 0, -12) }),
			mesh("AmberLimb", 2.7, 5.4, -0.4, skin, { Role = "ArmR", Scale = 0.7, Turn = rad(42, 0, 12) }),
			mesh("AmberLimb", -1.4, 2.5, 0.1, dark, { Role = "LegA", Scale = 0.62 }),
			mesh("AmberLimb", 1.4, 2.5, 0.1, dark, { Role = "LegB", Scale = 0.62 }),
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
	if not MeshKit.Has("AmberDrillBody") then
		return drillsnoutPlain()
	end
	local look = DeepConfig.Mobs.Drillsnout
	local hide, glow = look.Color, look.Glow
	local dark = shade(hide, -0.35)
	local list = {
		-- The amber on its back is painted on the body
		mesh("AmberDrillBody", 0, 0, 0, GREY),
		mesh("AmberDrillHead", 0, 0, 0, GREY, { Role = "Head" }),
		ball(-2.6, 6, -6.2, 1.3, glow, "Head"),
		ball(2.6, 6, -6.2, 1.3, glow, "Head"),
		-- The drill: it turns (Poses) around the line it was sculpted on
		mesh("AmberDrill", 0, 0, 0, GREY, { Role = "Jaw" }),
		ball(0, 4.2, -13.5, 0.9, glow, "Jaw"),
	}
	for _, side in { -1, 1 } do
		-- Shovel claws in front, short legs behind
		table.insert(
			list,
			mesh(
				"AmberClaw",
				side * 5,
				2.6,
				-1.2,
				GREY,
				{ Role = if side < 0 then "ArmL" else "ArmR", Turn = rad(0, side * -24, 0) }
			)
		)
		table.insert(
			list,
			mesh(
				"AmberLimb",
				side * 4.3,
				3,
				6.2,
				dark,
				{ Role = if side < 0 then "LegA" else "LegB", Scale = 0.75, Turn = rad(0, side * -20, 0) }
			)
		)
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

-- A pot-bellied boiler whose grate grins, a pit prop for shoulders, a lantern for a head under a dented tin hat with
-- a moustache of wire wool; a pick in one hand and a cart wheel in the other.
local function foreman(): DeepModels.Mob
	if not MeshKit.Has("AmberClankBody") then
		return foremanPlain()
	end
	local look = DeepConfig.Mobs.ForemanClank
	local iron, glow = look.Color, look.Glow
	local dark = shade(iron, -0.4)
	local list = {
		mesh("AmberClankBody", 0, 0, 0, GREY),
		-- The fire behind the bars
		egg(0, 16.4, -7, 7.6, 6, 2.6, glow, { Neon = true, Role = "Core" }),
		egg(7.4, 36.6, 5.4, 4.4, 3, 4.4, rgb(226, 220, 210), { Clear = 0.45 }),
		mesh("AmberClankHead", 0, 0, 0, GREY, { Role = "Head" }),
		ball(-1.75, 30, -5.2, 2.3, glow, "Head"),
		ball(1.95, 29.8, -5.2, 1.6, glow, "Head"),
		ball(-1.2, 33.75, -6.8, 1.5, glow, "Head"),
		egg(0, 26.5, -4.3, 5.2, 1.7, 2.8, dark, { Role = "Jaw" }),
		-- Left arm: the pick, held like a staff
		mesh("AmberLimb", -11.8, 23.4, 0, iron, { Role = "ArmL", Scale = 2.8, Turn = rad(0, 6, -5) }),
		mesh("AmberPick", -13.2, 5, -3.4, GREY, { Role = "ArmL", Scale = 1.5, Turn = rad(-12, 0, 5) }),
		-- Right arm: a cart wheel for a shield
		mesh("AmberLimb", 11.8, 23.4, 0, iron, { Role = "ArmR", Scale = 2.8, Turn = rad(0, -6, 5) }),
		mesh("AmberWheel", 13.4, 10.6, -4.4, IRON, { Role = "ArmR", Scale = 1.05, Turn = rad(84, 0, 0) }),
		ball(13.4, 10.6, -5.2, 2.6, glow, "ArmR"),
	}
	for _, side in { -1, 1 } do
		table.insert(
			list,
			mesh(
				"AmberLimb",
				side * 4.7,
				10.5,
				0.6,
				dark,
				{ Role = if side < 0 then "LegA" else "LegB", Scale = 2.6, Turn = rad(0, side * -8, 0) }
			)
		)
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

-- A mine lantern hanging with its knob at (x, y, z), 7.6 * scale high, and the light in it.
local function lamp(list: { Piece }, x: number, y: number, z: number, scale: number, light: Color3, role: string?)
	table.insert(list, mesh("AmberLantern", x, y, z, nil, { Scale = scale }))
	table.insert(list, ball(x, y - 4.4 * scale, z, 3.5 * scale, light, role))
end

-- A cart on its wheels, or tipped: `at` is the middle of its tub.
local function cartOn(list: { Piece }, at: CFrame, color: Color3?)
	local where = at.Position
	table.insert(list, mesh("AmberCart", where.X, where.Y, where.Z, color, { Turn = at.Rotation }))
	for _, x in { -3.7, 3.7 } do
		for _, z in { -4.6, 4.6 } do
			local hub = at * CFrame.new(x, -2.7, z)
			table.insert(
				list,
				mesh(
					"AmberWheel",
					hub.X,
					hub.Y,
					hub.Z,
					shade(IRON, -0.2),
					{ Scale = 0.48, Turn = at.Rotation * rad(90, 0, 0) }
				)
			)
		end
	end
end

local function growth(roll: Roll, glow: Color3): { Piece }
	if not MeshKit.Has("AmberFrame") then
		return growthPlain(roll, glow)
	end
	local pick = roll(0, 1)
	if pick < 0.3 then
		-- A pit prop with a lantern on a rope
		local hang = roll(4, 8)
		local list = {
			mesh("AmberFrame", 0, 0, 0, nil, { Turn = rad(0, roll(-5, 5), 0) }),
			box(3, 32.8 - hang / 2, -1, 0.4, hang, 0.4, ROPE, { Role = "Sway" }),
		}
		lamp(list, 3, 32.8 - hang, -1, 1, LAMP, if roll(0, 1) < 0.25 then "Lamp" else nil)
		return list
	elseif pick < 0.62 then
		-- Amber that ran out of the wall and set, drop beside drop
		local list = {}
		for index = 1, 5 do
			local h = roll(7, 22) / 20
			local x, z = (index - 3) * 4.6 + roll(-1, 1), (index % 2) * 3.4 - 1
			table.insert(
				list,
				mesh(
					"AmberDrop",
					x,
					0,
					z,
					if index % 2 == 0 then AMBER:Lerp(glow, 0.5) else shade(RESIN, index * 0.05),
					{ Scale = Vector3.new(0.55 + h * 0.3, h, 0.55 + h * 0.3), Turn = rad(0, roll(0, 360), 0) }
				)
			)
		end
		table.insert(list, ball(roll(-6, 6), 1.2, -5, 1.6, glow, nil))
		return list
	elseif pick < 0.82 then
		-- A great drop of amber with something small in it
		local h = roll(15, 24)
		return {
			mesh("AmberDrop", 0, 0, 1, AMBER, { Scale = h / 20, Clear = 0.45 }),
			egg(0, h * 0.36, 1, h * 0.12, h * 0.22, h * 0.12, SOOT, { Turn = rad(0, 0, roll(-30, 30)) }),
			box(-1.6, h * 0.34, 1, h * 0.2, 0.5, 0.5, SOOT, { Turn = rad(0, 0, 28) }),
			box(1.6, h * 0.34, 1, h * 0.2, 0.5, 0.5, SOOT, { Turn = rad(0, 0, -28) }),
			egg(0, h * 0.38, 2.4, h * 0.3, h * 0.4, h * 0.1, HONEY, { Neon = true, Role = "Pulse" }),
		}
	end
	-- Kegs, a pick and a lantern left behind
	local list = {
		mesh("AmberKeg", -4, 5.4, 0, nil, { Turn = rad(0, roll(0, 360), 0) }),
		mesh("AmberKeg", 5.4, 4.2, -0.6, shade(WOOD, 0.6), { Scale = 0.85, Turn = rad(0, roll(-30, 30), 90) }),
		mesh("AmberPick", 11, 0, 1.6, GREY, { Scale = 0.85, Turn = rad(-14, 0, -20) }),
	}
	lamp(list, -4, 16.6, 0, 0.75, LAMP, nil)
	return list
end

local function lantern(roll: Roll, used: boolean, quality: Quality): { Piece }
	if not MeshKit.Has("AmberFrame") then
		return lanternPlain(roll, used, quality)
	end
	local lit = used
	local list = {
		mesh("AmberFrame", 0, 0, -1, nil, { Scale = 0.72 }),
		box(0, 22, -1, 0.5, 3.4, 0.5, ROPE),
		-- The lantern itself
		mesh("AmberLantern", 0, 20.4, -1, if lit then nil else rgb(150, 150, 150), { Scale = 1.5 }),
		piece(
			"Ball",
			0,
			13.8,
			-1,
			Vector3.one * 5.4,
			if lit then HONEY else rgb(70, 62, 56),
			{ Neon = lit, Clear = if lit then 0.1 else 0.35, Role = if lit then "Lamp" else nil }
		),
	}
	if lit then
		table.insert(list, egg(0, 13.8, -1, 2.6, 3.8, 2.6, rgb(255, 244, 200), { Neon = true, Role = "Fire" }))
	end
	return list
end

local function keg(roll: Roll, used: boolean, quality: Quality): { Piece }
	if not MeshKit.Has("AmberKeg") then
		return kegPlain(roll, used, quality)
	end
	if used then
		-- What is left of it: the foot of the keg, charred, and a hoop
		return {
			drum(0, 0.15, 0, 9, 0.3, SOOT),
			mesh("AmberKeg", 0, 1.2, 0, rgb(90, 80, 76), { Scale = Vector3.new(1.05, 0.24, 1.05) }),
			mesh("AmberKeg", 5, 1.4, 3, rgb(110, 96, 90), { Scale = 0.3, Turn = rad(70, 40, 0) }),
		}
	end
	return {
		mesh("AmberKeg", 0, 5.4, 0, rgb(255, 150, 130)),
		box(0.6, 12.2, 0, 0.5, 3.4, 0.5, ROPE, { Turn = rad(0, 0, -20) }),
		ball(1.2, 14, 0, 1.6, rgb(255, 230, 140), "Fire"),
	}
end

-- The pay cart: it never reached the office.
local function pay(roll: Roll, used: boolean, quality: Quality): { Piece }
	if not MeshKit.Has("AmberCart") then
		return payPlain(roll, used, quality)
	end
	local list: { Piece } = {}
	if used then
		cartOn(list, CFrame.new(0, 5.6, 0) * rad(0, 0, -7), nil)
		return list
	end
	cartOn(list, CFrame.new(0, 5.6, 0), nil)
	table.insert(list, egg(0, 8.6, 0, 11, 3.4, 6.4, GOLD))
	table.insert(list, egg(-2.4, 9.6, 0.6, 4.4, 2.6, 3.6, shade(GOLD, 0.15)))
	table.insert(list, ball(2.2, 10.2, -1, 2, GOLD, "Pulse"))
	table.insert(list, ball(-9.4, 1.2, -4, 2.4, AMBER, nil))
	table.insert(list, ball(9.6, 1, -3, 2, GOLD, nil))
	return list
end

-- A beetle as big as a golem, asleep in a drop of amber.
local function sealed(roll: Roll, used: boolean, quality: Quality): { Piece }
	if not MeshKit.Has("AmberDrop") then
		return sealedPlain(roll, used, quality)
	end
	local lean = roll(-6, 6)
	return {
		mesh("AmberDrop", 0, 0, -3, AMBER, { Scale = 1.55, Clear = 0.5, Turn = rad(0, 12, 0) }),
		-- A light behind it, so that one sees what sleeps in there
		egg(0, 12.4, -0.6, 9, 14, 3, HONEY, { Neon = true, Role = "Pulse" }),
		egg(0, 11, -3, 7.4, 12, 5, SOOT, { Turn = rad(0, 0, lean) }),
		egg(0, 18.4, -3, 4.6, 4.2, 4, SOOT, { Turn = rad(0, 0, lean) }),
		box(-4.4, 13, -3, 5, 0.8, 0.8, SOOT, { Turn = rad(0, 0, 35 + lean) }),
		box(4.4, 13, -3, 5, 0.8, 0.8, SOOT, { Turn = rad(0, 0, -35 + lean) }),
		box(-4.4, 8.4, -3, 5, 0.8, 0.8, SOOT, { Turn = rad(0, 0, -30 + lean) }),
		box(4.4, 8.4, -3, 5, 0.8, 0.8, SOOT, { Turn = rad(0, 0, 30 + lean) }),
	}
end

local function wreck(roll: Roll, used: boolean, quality: Quality): { Piece }
	if not MeshKit.Has("AmberCart") then
		return wreckPlain(roll, used, quality)
	end
	local tip = roll(50, 75)
	local ore = DeepConfig.Veins.Ore.Color
	local list: { Piece } = {}
	cartOn(list, CFrame.new(-1, 6.2, -4) * rad(0, 14, tip), nil)
	-- What it carried
	table.insert(list, mesh("AmberDrop", 9, 0, -5, shade(ore, -0.1), { Scale = Vector3.new(0.6, 0.22, 0.6) }))
	table.insert(list, egg(10, 2.6, -7, 2.8, 2.4, 2.6, ore, { Turn = rad(20, 30, 10) }))
	table.insert(list, ball(6.4, 3, -2.6, 2, AMBER, nil))
	table.insert(list, box(0, 0.3, -4, 1, 0.6, 26, IRON, { Turn = rad(0, 14, 0) }))
	return list
end

-- Rails run from here along the line, with a red lantern where the cart comes from.
local function rails(roll: Roll): { Piece }
	if not MeshKit.Has("AmberLantern") then
		return railsPlain(roll)
	end
	local list = {
		box(0, 0.12, -45, 9, 0.24, 92, shade(WOOD, -0.45)),
		box(-3, 0.5, -45, 0.9, 0.6, 92, IRON),
		box(3, 0.5, -45, 0.9, 0.6, 92, IRON),
	}
	lamp(list, 0, 5.3, 1.6, 0.7, RED, "Pulse")
	return list
end

-- Around a hall: amber that ran down from the roof with a creature in each, or the frames of a hoist with its wheel
-- high above.
local function hall(radius: number, index: number, roll: Roll, quality: Quality): { Piece }
	if not MeshKit.Has("AmberFrame") then
		return hallPlain(radius, index, roll, quality)
	end
	local list: { Piece } = {}
	local turn = roll(0, math.pi * 2)
	if index % 2 == 0 then
		-- The great wheel under the roof, a lantern on a long rope
		local out = radius * 0.62
		table.insert(list, mesh("AmberWheel", 0, 70, 0, IRON, { Scale = 4, Role = "Spin" }))
		lamp(list, 0, 56.6, 0, 1.7, LAMP, "Lamp")
		for step = 1, 4 do
			local angle = turn + step / 4 * math.pi * 2
			local x, z = math.cos(angle) * out, math.sin(angle) * out
			table.insert(
				list,
				mesh(
					"AmberFrame",
					x,
					0,
					z,
					shade(WOOD, 0.62 + step * 0.08),
					{ Scale = Vector3.new(1.7, 2.05, 2), Turn = rad(0, -math.deg(angle) - 90, 0) }
				)
			)
		end
		table.insert(list, box(0, 62.6, 0, 0.8, 12, 0.8, ROPE, { Role = "Sway" }))
		table.insert(list, drum(0, 74, 0, 2.4, 9, shade(IRON, -0.3)))
		table.insert(list, ball(math.cos(turn) * out * 0.5, 56, math.sin(turn) * out * 0.5, 3, HONEY, "Float"))
		table.insert(list, ball(-math.cos(turn) * out * 0.5, 52, -math.sin(turn) * out * 0.5, 3, HONEY, "Float"))
		return first(list, quality, 14, 7, 3)
	end
	local out = radius * 0.72
	lamp(list, 0, 66, 0, 1.8, HONEY, "Lamp")
	for step = 1, 4 do
		local angle = turn + step / 4 * math.pi * 2
		local x, z = math.cos(angle) * out, math.sin(angle) * out
		local h = roll(46, 70)
		table.insert(
			list,
			mesh(
				"AmberDrop",
				x,
				0,
				z,
				AMBER,
				{ Scale = Vector3.new(1.5, h / 20, 1.5), Clear = 0.45, Turn = rad(0, roll(0, 360), 0) }
			)
		)
	end
	table.insert(list, box(0, 72, 0, 0.9, 12, 0.9, ROPE, { Role = "Sway" }))
	for step = 1, 4 do
		local angle = turn + step / 4 * math.pi * 2
		local x, z = math.cos(angle) * out, math.sin(angle) * out
		table.insert(
			list,
			egg(x, roll(14, 22), z, 6, 12, 5, SOOT, { Turn = rad(roll(-20, 20), roll(0, 180), roll(-30, 30)) })
		)
	end
	return first(list, quality, 14, 7, 3)
end

-- The winding house: a floor of planks, pit props in a ring with lanterns, amber between them and the wheel that
-- still turns.
local function arena(radius: number, roll: Roll, quality: Quality): { Piece }
	if not MeshKit.Has("AmberFrame") then
		return arenaPlain(radius, roll, quality)
	end
	local list: { Piece } = {
		drum(0, 0.1, 0, radius * 0.86, 0.2, shade(WOOD, -0.5)),
		drum(0, 0.14, 0, radius * 0.8, 0.22, rgb(96, 72, 54)),
		mesh("AmberWheel", 0, 66, 0, IRON, { Scale = 5.4, Role = "Spin", Turn = rad(0, roll(0, 180), 0) }),
	}
	lamp(list, 0, 58, 0, 2.2, AMBER, "Lamp")
	table.insert(list, box(0, 62, 0, 1, 8, 1, ROPE))
	local out = radius * 0.9
	for step = 1, 6 do
		local angle = step / 6 * math.pi * 2 + 0.4 + math.pi / 6
		local x, z = math.cos(angle) * out, math.sin(angle) * out
		table.insert(
			list,
			mesh(
				"AmberFrame",
				x,
				0,
				z,
				shade(WOOD, 0.7),
				{ Scale = Vector3.new(1.8, 2, 1.6), Turn = rad(0, -math.deg(angle) - 90, 0) }
			)
		)
	end
	for step = 1, 6 do
		local angle = step / 6 * math.pi * 2 + 0.4
		local x, z = math.cos(angle) * out, math.sin(angle) * out
		local h = roll(26, 48)
		table.insert(
			list,
			mesh("AmberDrop", x, 0, z, AMBER, { Scale = Vector3.new(1.1, h / 20, 1.1), Turn = rad(0, roll(0, 360), 0) })
		)
	end
	-- A lantern under every other frame
	for step = 2, 6, 2 do
		local angle = step / 6 * math.pi * 2 + 0.4 + math.pi / 6
		local x, z = math.cos(angle) * (out - 3), math.sin(angle) * (out - 3)
		lamp(list, x, 58, z, 1.6, if step == 4 then HONEY else LAMP, if step == 6 then "Lamp" else nil)
	end
	return first(list, quality, 24, 12, 6)
end

local Area: AreaTypes.Area = {
	Meshes = MESHES,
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
