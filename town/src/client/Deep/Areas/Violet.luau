--!strict
-- How Violet Depths look: what grows there, its mobs, sites and sounds. The numbers are in Config/Deep/Violet.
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
local DEEP, PINK, CYAN, PALE = rgb(112, 76, 176), rgb(255, 150, 240), rgb(130, 232, 255), rgb(226, 214, 255)
local GLASS = Enum.Material.Glass

local function ball(x: number, y: number, z: number, size: number, color: Color3, more: any?): Piece
	return piece("Ball", x, y, z, Vector3.one * size, color, more)
end

-- A crystal that stands at `angle` around the middle, `out` away, and leans towards the middle.
local function spire(
	angle: number,
	out: number,
	length: number,
	width: number,
	lean: number,
	color: Color3,
	more: any?
): Piece
	local tilt = math.rad(lean)
	local near = out - math.sin(tilt) * length / 2
	local made = box(
		math.cos(angle) * near,
		math.cos(tilt) * length / 2 - 1,
		math.sin(angle) * near,
		width,
		length,
		width,
		color,
		more
	)
	made.At = CFrame.new(made.At.Position) * CFrame.Angles(0, -angle, 0) * CFrame.Angles(0, math.rad(45), tilt)
	return made
end

-- Mobs --------------------------------------------------------------------------------------------------------------

local function prismback(): DeepModels.Mob
	local look = DeepConfig.Mobs.Prismback
	local shell, glow = look.Color, look.Glow
	local dark, plate = shade(shell, -0.4), shade(shell, 0.35)
	local list = {
		egg(0, 5.4, 1.6, 13, 8, 17, shell),
		egg(0, 3.6, 1.6, 11, 4, 15, dark),
		-- The shell: facets over the front and the back
		box(0, 10, -1.6, 9, 5, 7, plate, { Turn = rad(24, 45, 0), Material = GLASS, Clear = 0.15 }),
		box(-3.6, 9, 2.4, 6, 7, 6, DEEP, { Turn = rad(-12, 30, 24), Material = GLASS, Clear = 0.15 }),
		box(3.6, 9.4, 2.8, 6, 8, 6, plate, { Turn = rad(-16, 50, -22), Material = GLASS, Clear = 0.15 }),
		box(0, 11.6, 3.4, 3.4, 9, 3.4, glow, { Neon = true, Turn = rad(-24, 45, 0) }),
		box(0, 8, 7.4, 5, 5, 5, DEEP, { Turn = rad(-40, 45, 0), Material = GLASS, Clear = 0.15 }),
		-- The soft spot at the back
		egg(0, 4.6, 9.6, 5, 4, 3, PINK, { Neon = true, Role = "Core" }),
		-- A head like a plough
		box(0, 5.6, -7.6, 11, 7.4, 4, plate, { Role = "Head", Turn = rad(-18, 0, 0), Material = GLASS }),
		box(0, 8.4, -6.4, 8, 3, 4, DEEP, { Role = "Head", Turn = rad(-30, 0, 0) }),
		box(-2.6, 5.8, -9.6, 1.8, 1, 0.8, glow, { Neon = true, Role = "Head", Turn = rad(0, 0, -12) }),
		box(2.6, 5.8, -9.6, 1.8, 1, 0.8, glow, { Neon = true, Role = "Head", Turn = rad(0, 0, 12) }),
		box(-3, 2.2, -9.6, 1.4, 1.4, 5, dark, { Role = "Jaw", Turn = rad(0, -18, 0) }),
		box(3, 2.2, -9.6, 1.4, 1.4, 5, dark, { Role = "Jaw", Turn = rad(0, 18, 0) }),
	}
	for index = 1, 3 do
		local z = index * 5 - 8.4
		for _, side in { -1, 1 } do
			local role = if (index + (if side < 0 then 0 else 1)) % 2 == 0 then "LegA" else "LegB"
			table.insert(
				list,
				box(
					side * 7.4,
					2,
					z,
					5,
					1.6,
					1.8,
					dark,
					{ Role = role, Turn = rad(0, side * (index - 2) * -16, side * -34) }
				)
			)
		end
	end
	return {
		Pieces = list,
		Pivots = {
			Head = Vector3.new(0, 5.6, -5),
			Jaw = Vector3.new(0, 2.6, -7),
			Core = Vector3.new(0, 4.6, 9.6),
			LegA = Vector3.new(0, 3.4, 1.6),
			LegB = Vector3.new(0, 3.4, 1.6),
		},
	}
end

-- A handful of splinters around a light; the little ones are the same, smaller and with fewer.
local function shards(kind: string, s: number, many: boolean): DeepModels.Mob
	local look = DeepConfig.Mobs[kind]
	local body, glow = look.Color, look.Glow
	local pale, dark = shade(body, 0.3), shade(body, -0.35)
	local list = {
		ball(0, 5.6 * s, 0, 3.6 * s, glow, { Neon = true, Role = "Core" }),
		box(0, 6 * s, 0.6 * s, 4.4 * s, 7 * s, 4.4 * s, body, { Turn = rad(8, 45, 0), Material = GLASS, Clear = 0.25 }),
		-- A sharp face
		box(
			0,
			6.6 * s,
			-2.6 * s,
			3.4 * s,
			3.4 * s,
			3 * s,
			pale,
			{ Role = "Head", Turn = rad(40, 0, 45), Material = GLASS }
		),
		box(-0.9 * s, 7 * s, -4.3 * s, 0.9 * s, 0.5 * s, 0.5 * s, dark, { Role = "Head", Turn = rad(0, 0, -20) }),
		box(0.9 * s, 7 * s, -4.3 * s, 0.9 * s, 0.5 * s, 0.5 * s, dark, { Role = "Head", Turn = rad(0, 0, 20) }),
		box(0, 9.8 * s, 0.4 * s, 1.8 * s, 4.4 * s, 1.8 * s, pale, { Role = "Head", Turn = rad(-14, 45, 0) }),
		box(-3.6 * s, 6.4 * s, 0, 1.6 * s, 5.4 * s, 1.6 * s, pale, { Role = "ArmL", Turn = rad(0, 45, 34) }),
		box(3.6 * s, 6.4 * s, 0, 1.6 * s, 5.4 * s, 1.6 * s, pale, { Role = "ArmR", Turn = rad(0, 45, -34) }),
		box(-1.5 * s, 1.6 * s, 0, 1.5 * s, 3.6 * s, 1.5 * s, dark, { Role = "LegA", Turn = rad(0, 45, -10) }),
		box(1.5 * s, 1.6 * s, 0, 1.5 * s, 3.6 * s, 1.5 * s, dark, { Role = "LegB", Turn = rad(0, 45, 10) }),
		box(-1.4 * s, 8.6 * s, 2.4 * s, 1.5 * s, 4 * s, 1.5 * s, body, { Turn = rad(-40, 30, 20) }),
		box(1.6 * s, 8 * s, 2.6 * s, 1.3 * s, 3.4 * s, 1.3 * s, glow, { Neon = true, Turn = rad(-50, 20, -24) }),
	}
	if many then
		table.insert(
			list,
			box(-2.6 * s, 3.6 * s, 1.6 * s, 1.4 * s, 3.6 * s, 1.4 * s, body, { Turn = rad(-30, 20, 60) })
		)
		table.insert(
			list,
			box(2.6 * s, 3.4 * s, 1.8 * s, 1.4 * s, 3.4 * s, 1.4 * s, body, { Turn = rad(-34, 30, -62) })
		)
		table.insert(
			list,
			box(0, 3 * s, 2.8 * s, 1.6 * s, 4 * s, 1.6 * s, glow, { Neon = true, Turn = rad(-70, 45, 0) })
		)
		table.insert(
			list,
			box(
				-3.4 * s,
				9.6 * s,
				0.6 * s,
				1.1 * s,
				3 * s,
				1.1 * s,
				glow,
				{ Neon = true, Role = "ArmL", Turn = rad(0, 45, 20) }
			)
		)
		table.insert(
			list,
			box(
				3.4 * s,
				9.6 * s,
				0.6 * s,
				1.1 * s,
				3 * s,
				1.1 * s,
				glow,
				{ Neon = true, Role = "ArmR", Turn = rad(0, 45, -20) }
			)
		)
	end
	return {
		Pieces = list,
		Pivots = {
			Head = Vector3.new(0, 6.4 * s, -1 * s),
			Core = Vector3.new(0, 5.6 * s, 0),
			ArmL = Vector3.new(-2.4 * s, 5.6 * s, 0),
			ArmR = Vector3.new(2.4 * s, 5.6 * s, 0),
			LegA = Vector3.new(0, 3.4 * s, 0),
			LegB = Vector3.new(0, 3.4 * s, 0),
		},
	}
end

-- A serpent of crystal coiled under one great eye.
local function unblinking(): DeepModels.Mob
	local look = DeepConfig.Mobs.Unblinking
	local body, glow = look.Color, look.Glow
	local pale, dark = shade(body, 0.3), shade(body, -0.4)
	local list = {
		-- Coils
		drum(0, 3, 2, 13, 6, dark),
		drum(1, 8.4, 2.6, 10.4, 5.4, body),
		drum(-0.6, 13.2, 2, 8, 5, shade(body, 0.12)),
		drum(0, 15.9, 2, 8.4, 0.6, glow, { Neon = true }),
		box(0, 20, 1.4, 7, 10, 7, body, { Turn = rad(-8, 45, 0) }),
		ball(0, 18, 1.4, 4.4, PINK, { Neon = true, Role = "Core" }),
		-- Spines down the back
		box(0, 12, 10.4, 3, 9, 3, pale, { Turn = rad(-44, 45, 0), Material = GLASS }),
		box(-5, 7, 11.4, 2.6, 8, 2.6, DEEP, { Turn = rad(-54, 30, 14), Material = GLASS }),
		box(5, 7, 11.4, 2.6, 8, 2.6, DEEP, { Turn = rad(-54, 60, -14), Material = GLASS }),
		-- The eye in its ring
		drum(0, 30, 0.6, 11, 5, dark, { Role = "Head", Turn = rad(90, 0, 0) }),
		ball(0, 30, -1.4, 16, PALE, { Role = "Head" }),
		ball(0, 30, -6, 9.4, glow, { Neon = true, Role = "Head" }),
		ball(0, 30, -9, 4.4, rgb(22, 12, 40), { Role = "Head" }),
		box(0, 30, -10.4, 1.2, 6, 0.8, PINK, { Neon = true, Role = "Head" }),
		-- Lids that never meet
		box(0, 37.4, -3.4, 17, 3.4, 9, body, { Role = "Head", Turn = rad(-24, 0, 0) }),
		box(0, 22.8, -3.4, 15, 2.8, 8, body, { Role = "Jaw", Turn = rad(22, 0, 0) }),
		-- A crown
		box(0, 43, 1, 3.4, 9, 3.4, glow, { Neon = true, Role = "Head", Turn = rad(-6, 45, 0) }),
		box(-5.6, 41, 1.4, 2.8, 7.4, 2.8, pale, { Role = "Head", Turn = rad(-8, 45, 22), Material = GLASS }),
		box(5.6, 41, 1.4, 2.8, 7.4, 2.8, pale, { Role = "Head", Turn = rad(-8, 45, -22), Material = GLASS }),
		box(-10, 37, 2, 2.4, 6, 2.4, DEEP, { Role = "Head", Turn = rad(-8, 45, 44) }),
		box(10, 37, 2, 2.4, 6, 2.4, DEEP, { Role = "Head", Turn = rad(-8, 45, -44) }),
	}
	for _, side in { -1, 1 } do
		local arm = if side < 0 then "ArmL" else "ArmR"
		-- Shards that hang in the air beside it
		table.insert(
			list,
			box(
				side * 17,
				26,
				-1,
				4.4,
				14,
				4.4,
				pale,
				{ Role = arm, Turn = rad(0, 45, side * -10), Material = GLASS, Clear = 0.2 }
			)
		)
		table.insert(
			list,
			box(side * 17, 26, -1, 2, 10, 2, glow, { Neon = true, Role = arm, Turn = rad(0, 45, side * -10) })
		)
		table.insert(list, box(side * 21, 17, 1, 2.6, 8, 2.6, DEEP, { Role = arm, Turn = rad(0, 45, side * 16) }))
	end
	return {
		Pieces = list,
		Pivots = {
			Head = Vector3.new(0, 27, 1),
			Jaw = Vector3.new(0, 24, 1),
			Core = Vector3.new(0, 18, 1.4),
			ArmL = Vector3.new(-12, 26, 0),
			ArmR = Vector3.new(12, 26, 0),
		},
	}
end

-- The place ---------------------------------------------------------------------------------------------------------

local function growth(roll: Roll, glow: Color3): { Piece }
	local h = roll(16, 34)
	if roll(0, 1) < 0.35 then
		-- A pointed arch against the wall
		local w = roll(9, 13)
		return {
			box(-w, h * 0.5, 0, 4.4, h * 1.1, 4.4, DEEP, { Turn = rad(0, 45, -14), Material = GLASS }),
			box(w, h * 0.5, 0, 4.4, h * 1.1, 4.4, shade(DEEP, 0.2), { Turn = rad(0, 45, 14), Material = GLASS }),
			box(-w * 0.42, h * 1.18, 0, 3.6, w * 1.5, 3.6, PALE, { Turn = rad(0, 45, -52), Material = GLASS }),
			box(w * 0.42, h * 1.18, 0, 3.6, w * 1.5, 3.6, DEEP, { Turn = rad(0, 45, 52), Material = GLASS }),
			box(0, h * 0.62, 2, 2.2, 5, 2.2, glow, { Neon = true, Turn = rad(0, 45, 0), Role = "Float" }),
			egg(0, 0.3, 0, w * 2.6, 0.5, 9, glow, { Neon = true, Clear = 0.6 }),
		}
	end
	local cold = if roll(0, 1) < 0.3 then CYAN else glow
	return {
		box(0, h * 0.42, 1, 5.6, h, 5.6, DEEP, { Turn = rad(roll(-10, 6), 45, roll(-8, 8)), Material = GLASS }),
		box(-4.6, h * 0.28, -1, 4, h * 0.72, 4, cold, { Neon = true, Clear = 0.15, Turn = rad(-14, 20, 26) }),
		box(4.8, h * 0.24, -1, 3.8, h * 0.62, 3.8, shade(DEEP, 0.25), { Turn = rad(-12, 50, -28), Material = GLASS }),
		box(0.6, h * 0.14, -4.4, 2.8, h * 0.4, 2.8, PALE, { Turn = rad(-34, 30, 0), Material = GLASS }),
		box(roll(-3, 3), h * 1.2, -2, 1.6, 3.4, 1.6, cold, { Neon = true, Turn = rad(20, 45, 10), Role = "Float" }),
		egg(0, 0.4, 0, 16, 2.6, 12, shade(DEEP, -0.45)),
	}
end

local function chime(_roll: Roll, used: boolean, _quality: Quality): { Piece }
	local dark = shade(DEEP, -0.4)
	local list = {
		drum(0, 0.8, 0, 7, 1.6, dark),
		drum(0, 1.9, 0, 5, 0.6, shade(DEEP, -0.15)),
		box(-4.4, 4, 1, 2.2, 7, 2.2, DEEP, { Turn = rad(0, 45, 24), Material = GLASS }),
		box(4.4, 3.6, 1, 2, 6, 2, DEEP, { Turn = rad(0, 45, -26), Material = GLASS }),
	}
	if used then
		-- Still trembling, and dim
		table.insert(
			list,
			box(
				0,
				12,
				0,
				4.6,
				22,
				4.6,
				shade(DEEP, 0.15),
				{ Turn = rad(0, 45, 0), Material = GLASS, Clear = 0.35, Role = "Sway" }
			)
		)
		table.insert(list, drum(0, 0.2, 0, 11, 0.3, PINK, { Neon = true, Clear = 0.8, Role = "Pulse" }))
	else
		table.insert(list, box(0, 12, 0, 4.6, 22, 4.6, CYAN, { Neon = true, Turn = rad(0, 45, 0), Role = "Lamp" }))
		table.insert(list, box(0, 12, 0, 6.2, 16, 6.2, PALE, { Turn = rad(0, 45, 0), Material = GLASS, Clear = 0.6 }))
		table.insert(list, box(0, 26, 0, 2, 3, 2, CYAN, { Neon = true, Turn = rad(0, 45, 0), Role = "Float" }))
		table.insert(list, drum(0, 0.2, 0, 11, 0.3, CYAN, { Neon = true, Clear = 0.75, Role = "Pulse" }))
	end
	return list
end

local function lantern(_roll: Roll, used: boolean, _quality: Quality): { Piece }
	local iron, warm = rgb(60, 52, 84), rgb(255, 232, 190)
	local list = {
		drum(0, 0.6, 0, 4.4, 1.2, iron),
		drum(0, 6, 0, 1, 10, iron),
		box(0, 11.4, 0, 7, 0.8, 7, iron),
		box(0, 19.6, 0, 7, 0.8, 7, iron),
		box(0, 21.4, 0, 3, 3, 3, iron, { Turn = rad(0, 45, 0) }),
	}
	if used then
		table.insert(list, box(0, 15.5, 0, 4.6, 7.4, 4.6, warm, { Neon = true, Turn = rad(0, 45, 0), Role = "Lamp" }))
		table.insert(list, drum(0, 0.2, 0, 14, 0.3, warm, { Neon = true, Clear = 0.8, Role = "Pulse" }))
	else
		table.insert(
			list,
			box(0, 15.5, 0, 4.6, 7.4, 4.6, PALE, { Turn = rad(0, 45, 0), Material = GLASS, Clear = 0.3 })
		)
		table.insert(list, box(0, 15.5, 0, 1.6, 3, 1.6, warm, { Neon = true, Turn = rad(0, 45, 0), Role = "Pulse" }))
	end
	return list
end

local function heart(_roll: Roll, used: boolean, _quality: Quality): { Piece }
	local dark = shade(DEEP, -0.45)
	local list = {
		egg(0, 0.6, 0, 20, 1.6, 16, dark),
		box(-7, 5, 3, 3.4, 11, 3.4, DEEP, { Turn = rad(-8, 45, 26), Material = GLASS }),
		box(7, 4.6, 3, 3, 10, 3, DEEP, { Turn = rad(-8, 45, -28), Material = GLASS }),
		box(0, 5, 6, 3, 12, 3, PALE, { Turn = rad(-26, 45, 0), Material = GLASS }),
	}
	if used then
		table.insert(list, box(-3.4, 4, 0, 5, 7, 5, shade(PINK, -0.3), { Turn = rad(0, 45, 40), Material = GLASS }))
		table.insert(list, box(3.6, 3.6, 0, 5, 6, 5, shade(PINK, -0.3), { Turn = rad(0, 45, -44), Material = GLASS }))
		table.insert(list, ball(0, 3, -1, 2.4, PINK, { Neon = true, Role = "Pulse" }))
	else
		table.insert(list, box(0, 10, 0, 8, 8, 8, PINK, { Neon = true, Turn = rad(35, 45, 0), Role = "Float" }))
		table.insert(
			list,
			box(
				0,
				10,
				0,
				10.4,
				10.4,
				10.4,
				PALE,
				{ Turn = rad(35, 45, 0), Material = GLASS, Clear = 0.65, Role = "Float" }
			)
		)
		table.insert(list, ball(0, 10, 0, 3, PALE, { Neon = true, Role = "Lamp" }))
		table.insert(list, drum(0, 0.3, 0, 12, 0.3, PINK, { Neon = true, Clear = 0.7, Role = "Pulse" }))
	end
	return list
end

local function mirror(roll: Roll, _used: boolean, _quality: Quality): { Piece }
	local lean = roll(-4, 4)
	return {
		box(0, 15, 2, 15, 30, 1.6, shade(DEEP, -0.5), { Turn = rad(-6, 0, lean) }),
		box(0, 15, 1, 12.4, 27, 0.6, rgb(206, 226, 255), { Turn = rad(-6, 0, lean), Material = GLASS, Clear = 0.1 }),
		box(-2, 17, 0.6, 1.2, 20, 0.3, Color3.new(1, 1, 1), { Neon = true, Clear = 0.5, Turn = rad(-6, 0, lean + 16) }),
		box(-8.4, 7, 1, 3.4, 14, 3.4, DEEP, { Turn = rad(0, 45, 12), Material = GLASS }),
		box(8.4, 9, 1, 3.4, 18, 3.4, shade(DEEP, 0.2), { Turn = rad(0, 45, -10), Material = GLASS }),
		box(0, 31.4, 2, 3, 5, 3, PINK, { Neon = true, Turn = rad(0, 45, 0), Role = "Pulse" }),
	}
end

-- A crystal that points where it will flash
local function beam(_roll: Roll): { Piece }
	return {
		drum(0, 0.5, 0, 4, 1, shade(DEEP, -0.4)),
		box(0, 3.4, -1, 2.6, 2.6, 8, CYAN, { Neon = true, Turn = rad(20, 0, 45), Role = "Pulse" }),
		box(0, 0.12, -24, 1.4, 0.2, 40, CYAN, { Neon = true, Clear = 0.7 }),
		box(0, 3, 2.4, 3.4, 5, 3.4, DEEP, { Turn = rad(-20, 45, 0), Material = GLASS }),
	}
end

-- Arches that meet high over the hall, and a chandelier where they meet
local function hall(radius: number, index: number, roll: Roll, quality: Quality): { Piece }
	local ribs = if quality == "High" then 6 elseif quality == "Medium" then 4 else 3
	local out, turn = radius * 0.84, index * 0.7
	local length = math.min(84, radius * 0.95)
	local list = {}
	for rib = 1, ribs do
		local angle = turn + rib / ribs * math.pi * 2
		local color = if rib % 2 == 0 then DEEP else shade(DEEP, 0.22)
		table.insert(list, spire(angle, out, length, 7.4, 24, color, { Material = GLASS }))
	end
	if quality == "Low" then
		return list
	end
	local cold = index % 2 == 0
	local light = if cold then CYAN else PINK
	table.insert(list, box(0, 66, 0, 7, 16, 7, light, { Neon = true, Turn = rad(0, 45, 0), Role = "Lamp" }))
	local floats = if quality == "High" then 6 else 2
	for float = 1, floats do
		local angle = turn + (float + 0.5) / floats * math.pi * 2
		local far = radius * roll(0.25, 0.6)
		table.insert(
			list,
			box(
				math.cos(angle) * far,
				roll(50, 68),
				math.sin(angle) * far,
				3,
				roll(7, 12),
				3,
				if float % 2 == 0 then PALE else light,
				{
					Neon = float % 2 == 1,
					Material = GLASS,
					Turn = rad(roll(-20, 20), 45, roll(-20, 20)),
					Role = "Float",
				}
			)
		)
	end
	if quality == "High" then
		table.insert(
			list,
			box(0, 66, 0, 10, 10, 10, PALE, { Turn = rad(35, 45, 0), Material = GLASS, Clear = 0.6, Role = "Spin" })
		)
	end
	return list
end

-- A choir of spires around the eye, every second one alight
local function arena(radius: number, roll: Roll, quality: Quality): { Piece }
	local spires = if quality == "High" then 10 elseif quality == "Medium" then 6 else 5
	local list = {
		drum(0, 0.15, 0, radius * 0.3, 0.3, CYAN, { Neon = true, Clear = 0.8, Role = "Pulse" }),
	}
	for index = 1, spires do
		local angle = index / spires * math.pi * 2
		local lit = index % 2 == 0
		table.insert(
			list,
			spire(angle, radius * 0.97, roll(50, 74), 8, 14, if lit then PINK else DEEP, {
				Neon = lit,
				Clear = if lit then 0.1 else 0,
				Material = GLASS,
			})
		)
	end
	if quality == "Low" then
		return list
	end
	table.insert(list, drum(0, 0.1, 0, radius * 0.93, 0.2, PINK, { Neon = true, Clear = 0.92 }))
	local floats = if quality == "High" then 10 else 4
	for index = 1, floats do
		local angle = (index + 0.5) / floats * math.pi * 2
		local far = radius * roll(0.35, 0.8)
		table.insert(
			list,
			box(
				math.cos(angle) * far,
				roll(48, 70),
				math.sin(angle) * far,
				3.4,
				roll(8, 14),
				3.4,
				if index % 2 == 0 then CYAN else PALE,
				{
					Neon = index % 2 == 0,
					Material = GLASS,
					Turn = rad(roll(-16, 16), 45, roll(-16, 16)),
					Role = "Float",
				}
			)
		)
	end
	if quality == "High" then
		table.insert(list, box(0, 72, 0, 12, 12, 12, CYAN, { Neon = true, Turn = rad(35, 45, 0), Role = "Lamp" }))
		table.insert(
			list,
			box(0, 72, 0, 17, 17, 17, PALE, { Turn = rad(35, 45, 0), Material = GLASS, Clear = 0.7, Role = "Spin" })
		)
	end
	return list
end

local Area: AreaTypes.Area = {
	Growth = growth,
	Mobs = {
		Prismback = prismback,
		Shardling = function()
			return shards("Shardling", 1, true)
		end,
		Shardlet = function()
			return shards("Shardlet", 0.55, false)
		end,
		Unblinking = unblinking,
	},
	Sites = { Chime = chime, Lantern = lantern, Heart = heart, Mirror = mirror },
	Vents = { ["Crystal Beam"] = beam },
	Hall = hall,
	Arena = arena,
	Looks = {
		VioletBeam = { Color = CYAN, From = "Along", Shape = "Block", Size = 4, Neon = true, Sound = "VioletBeam" },
		VioletBeams = { Color = PINK, From = "Along", Shape = "Block", Size = 5, Neon = true, Sound = "VioletBeam" },
		VioletShards = { Color = PALE, From = "Above", Shape = "Block", Size = 7, Neon = true, Sound = "VioletCrack" },
		VioletBlink = { Color = CYAN, From = "Below", Shape = "Block", Size = 22, Neon = true, Sound = "VioletCrack" },
	},
	Murmurs = {
		{ Sound = "VioletHum", Every = { 9, 20 }, Loud = 0.6 },
		{ Sound = "VioletChime", Every = { 14, 34 }, Loud = 0.5 },
	},
}

return table.freeze(Area)
