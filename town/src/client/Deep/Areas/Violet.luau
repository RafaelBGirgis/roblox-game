--!strict
-- How Violet Depths look: what grows there, its mobs, sites and sounds. The numbers are in Config/Deep/Violet.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)
local MeshKit = require(Shared.MeshKit)

local DeepModels = require(script.Parent.Parent.DeepModels)
local AreaTypes = require(script.Parent.AreaTypes)

type Piece = DeepModels.Piece
type Roll = DeepModels.Roll
type Quality = DeepModels.Quality

local box, egg, drum, rad, shade = DeepModels.Box, DeepModels.Egg, DeepModels.Drum, DeepModels.Turn, DeepModels.Shade
local piece, mesh = DeepModels.Piece, DeepModels.Mesh

local rgb = Color3.fromRGB
local DEEP, PINK, CYAN, PALE = rgb(112, 76, 176), rgb(255, 150, 240), rgb(130, 232, 255), rgb(226, 214, 255)
local WHITE = Color3.new(1, 1, 1)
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

-- Sculptures (art/deep/violet.py) --------------------------------------------------------------------------------------

-- One cut crystal with its middle at (x, y, z), `wide` and `long`. It points up until it is turned. It is painted
-- pale: `color` is its colour.
local function gem(x: number, y: number, z: number, wide: number, long: number, color: Color3, more: any?): Piece
	local given = if more then table.clone(more) else {}
	given.Scale = Vector3.new(wide / 3.2, long / 10, wide / 3.2)
	return mesh("VioletCrystal", x, y, z, color, given)
end

-- A creature's parts are painted for this colour, halfway from its own to white: so a blow still makes it flash.
local function tint(color: Color3): Color3
	return color:Lerp(WHITE, 0.5)
end

-- The great crystal with lesser ones at its foot, standing as `spire` does: its foot `out` from the middle.
local function greatSpire(angle: number, out: number, length: number, lean: number, color: Color3): Piece
	local thick = 0.5 + length / 120
	return mesh("VioletSpire", math.cos(angle) * out, 0, math.sin(angle) * out, color, {
		Scale = Vector3.new(thick, length / 60, thick),
		Turn = CFrame.Angles(0, -angle, 0) * CFrame.Angles(0, 0, math.rad(lean)),
	})
end

-- Where the point of such a spire is, `above` studs further.
local function spireTip(angle: number, out: number, length: number, lean: number, above: number): Vector3
	local frame = CFrame.new(math.cos(angle) * out, 0, math.sin(angle) * out)
		* CFrame.Angles(0, -angle, 0)
		* CFrame.Angles(0, 0, math.rad(lean))
	return frame * Vector3.new(0, length + above, 0)
end

-- Mobs --------------------------------------------------------------------------------------------------------------

local function prismbackPlain(): DeepModels.Mob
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

-- A stone beast with a plough for a head and a fan of prisms on its back; its soft spot glows behind.
local function prismback(): DeepModels.Mob
	if not MeshKit.Has("VioletPrismBody") then
		return prismbackPlain()
	end
	local look = DeepConfig.Mobs.Prismback
	local shell, glow = look.Color, look.Glow
	local skin = tint(shell)
	local list = {
		mesh("VioletPrismBody", 0, 0, 0, skin),
		mesh("VioletPrismBack", 0, 0, 0, PALE),
		egg(0, 4.6, 9.7, 4.2, 3.8, 3, PINK, { Neon = true, Role = "Core" }),
		mesh("VioletPrismHead", 0, 0, 0, skin, { Role = "Head" }),
		-- One eye half shut
		egg(-2.8, 5.3, -9.3, 1.7, 1.2, 1.2, glow, { Neon = true, Role = "Head", Turn = rad(0, 0, -16) }),
		egg(2.9, 5.6, -9.3, 2.4, 2.1, 1.4, glow, { Neon = true, Role = "Head" }),
		-- Tusks
		gem(-3, 2.2, -9.8, 1.6, 5.6, PALE, { Role = "Jaw", Turn = rad(0, -18, 0) * rad(-90, 0, 0) }),
		gem(3, 2.2, -9.8, 1.6, 5.6, PALE, { Role = "Jaw", Turn = rad(0, 18, 0) * rad(-90, 0, 0) }),
	}
	for index = 1, 3 do
		local z = index * 5 - 8.4
		for _, side in { -1, 1 } do
			local role = if (index + (if side < 0 then 0 else 1)) % 2 == 0 then "LegA" else "LegB"
			-- The sculpture stands out to the right; a half turn makes a left leg of it
			local turn = (if side < 0 then 180 else 0) + side * (index - 2) * -16
			table.insert(
				list,
				mesh("VioletLeg", side * 7.2, 2.2, z, shade(shell, 0.25), { Role = role, Turn = rad(0, turn, 0) })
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
local function shardsPlain(kind: string, s: number, many: boolean): DeepModels.Mob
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

-- A round stone belly with a light in it, a gem for a head, splinters for arms and legs; the little ones are the
-- same, smaller and without the sparks.
local function shards(kind: string, s: number, many: boolean): DeepModels.Mob
	if not MeshKit.Has("VioletShardBody") then
		return shardsPlain(kind, s, many)
	end
	local look = DeepConfig.Mobs[kind]
	local body, glow = look.Color, look.Glow
	local skin, pale = tint(body), shade(body, 0.45)
	local list = {
		mesh("VioletShardBody", 0, 0, 0, skin, { Scale = s }),
		ball(0, 5.6 * s, 0, 3.4 * s, glow, { Neon = true, Role = "Core" }),
		mesh("VioletShardHead", 0, 0, 0, skin, { Scale = s, Role = "Head" }),
		-- Eyes that slant, in the dark face of the gem
		egg(
			-1.2 * s,
			8.5 * s,
			-3.7 * s,
			1.5 * s,
			0.8 * s,
			0.5 * s,
			glow,
			{ Neon = true, Role = "Head", Turn = rad(0, 0, -24) }
		),
		egg(
			1.2 * s,
			8.5 * s,
			-3.7 * s,
			1.5 * s,
			0.8 * s,
			0.5 * s,
			glow,
			{ Neon = true, Role = "Head", Turn = rad(0, 0, 24) }
		),
		-- Blades that hang from its shoulders, and two points to walk on
		gem(-4.1 * s, 4.3 * s, -0.2 * s, 1.8 * s, 5.6 * s, pale, { Role = "ArmL", Turn = rad(0, 0, 146) }),
		gem(4.1 * s, 4.3 * s, -0.2 * s, 1.8 * s, 5.6 * s, pale, { Role = "ArmR", Turn = rad(0, 0, -146) }),
		gem(-1.5 * s, 1.75 * s, 0, 1.6 * s, 3.8 * s, body, { Role = "LegA", Turn = rad(0, 0, 172) }),
		gem(1.5 * s, 1.75 * s, 0, 1.6 * s, 3.8 * s, body, { Role = "LegB", Turn = rad(0, 0, -172) }),
	}
	if many then
		table.insert(
			list,
			box(
				-3.3 * s,
				7.6 * s,
				0.4 * s,
				0.9 * s,
				2.4 * s,
				0.9 * s,
				glow,
				{ Neon = true, Role = "ArmL", Turn = rad(0, 45, 20) }
			)
		)
		table.insert(
			list,
			box(
				3.3 * s,
				7.6 * s,
				0.4 * s,
				0.9 * s,
				2.4 * s,
				0.9 * s,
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
local function unblinkingPlain(): DeepModels.Mob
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

-- A serpent of stone that rears out of its coils; its head is one great eye in a heavy lid, with a sun of crystals
-- behind it.
local function unblinking(): DeepModels.Mob
	if not MeshKit.Has("VioletEyeHead") then
		return unblinkingPlain()
	end
	local look = DeepConfig.Mobs.Unblinking
	local body, glow = look.Color, look.Glow
	local skin = tint(body)
	local list = {
		mesh("VioletEyeBody", 0, 0, 0, skin),
		ball(0, 18, 1.4, 4.4, PINK, { Neon = true, Role = "Core" }),
		mesh("VioletEyeHead", 0, 0, 0, skin, { Role = "Head" }),
		-- The eye: a slit in a ring of light, and a glint
		ball(0, 30, -1.4, 16, PALE, { Role = "Head" }),
		ball(0, 30, -6, 9.4, glow, { Neon = true, Role = "Head" }),
		egg(0, 30, -9.4, 2.8, 6.8, 3.2, rgb(22, 12, 40), { Role = "Head" }),
		ball(-2.4, 32.4, -9, 1.7, WHITE, { Neon = true, Role = "Head" }),
		-- The lower lid: they never meet
		mesh("VioletEyeLid", 0, 0, 0, skin, { Role = "Jaw" }),
	}
	for _, side in { -1, 1 } do
		local arm = if side < 0 then "ArmL" else "ArmR"
		-- Shards that hang in the air beside it
		table.insert(list, gem(side * 17, 26, -1, 4.8, 15, PALE, { Role = arm, Turn = rad(0, 0, side * -10) }))
		table.insert(list, gem(side * 21, 17, 1, 3, 8.6, DEEP, { Role = arm, Turn = rad(0, 0, side * 16) }))
		table.insert(
			list,
			box(side * 18.4, 35.6, -1, 1.2, 2.6, 1.2, glow, { Neon = true, Role = arm, Turn = rad(0, 45, side * -10) })
		)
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

local function growthPlain(roll: Roll, glow: Color3): { Piece }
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

-- Crystals on boulders at the foot of the wall, or two great ones that lean together into a pointed arch.
local function growth(roll: Roll, glow: Color3): { Piece }
	if not MeshKit.Has("VioletCluster") then
		return growthPlain(roll, glow)
	end
	local h = roll(16, 34)
	local cool = Color3.new(0.8, 0.94, 1)
	if roll(0, 1) < 0.35 then
		local w = roll(9, 13)
		local long = h * 1.25
		local lean = math.deg(math.asin(math.min(0.7, w / long)))
		local thick = 0.36 + long / 110
		local size = Vector3.new(thick, long / 60, thick)
		return {
			mesh("VioletSpire", -w, 0, 0, WHITE, { Scale = size, Turn = rad(0, 0, -lean) }),
			mesh("VioletSpire", w, 0, 0, cool, { Scale = size, Turn = rad(0, 180, 0) * rad(0, 0, -lean) }),
			box(0, h * 0.62, 0, 2.2, 5, 2.2, glow, { Neon = true, Turn = rad(0, 45, 0), Role = "Float" }),
			gem(roll(-3, 3), 1.6, -3.5, 2.2, 5.5, glow, { Turn = rad(-24, roll(0, 90), roll(-20, 20)) }),
		}
	end
	local cold = roll(0, 1) < 0.3
	local light = if cold then CYAN else glow
	local wide = 0.7 + h / 80
	return {
		mesh("VioletCluster", 0, 0, 0, if cold then cool else WHITE, {
			Scale = Vector3.new(wide, h / 24, wide),
			Turn = rad(0, roll(-14, 14), 0),
		}),
		gem(roll(-11, -8) * wide, 2, -3, 2.6, roll(6, 9), light, { Turn = rad(-20, 30, roll(30, 50)) }),
		box(roll(-3, 3), h * 1.2, -2, 1.6, 3.4, 1.6, light, { Neon = true, Turn = rad(20, 45, 10), Role = "Float" }),
	}
end

-- The dish that a pool of light lies in: boulders around it, and a thin clear sheet. `size` is its radius.
local function pool(list: { Piece }, size: number, deep: number, color: Color3)
	table.insert(list, mesh("VioletBasin", 0, 0, 0, WHITE, { Scale = Vector3.new(size / 10, 0.8, deep / 10) }))
	table.insert(
		list,
		piece(
			"Ellipsoid",
			0,
			0.5,
			0,
			Vector3.new(size * 1.5, 0.5, deep * 1.5),
			color,
			{ Material = GLASS, Clear = 0.55 }
		)
	)
end

local function chimePlain(_roll: Roll, used: boolean, _quality: Quality): { Piece }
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

-- The singing crystal: tall and clear with a light in it, in a dish of boulders.
local function chime(roll: Roll, used: boolean, quality: Quality): { Piece }
	if not MeshKit.Has("VioletBasin") then
		return chimePlain(roll, used, quality)
	end
	local list = {}
	pool(list, 7.6, 7.6, if used then PINK else CYAN)
	table.insert(list, gem(-4.6, 3.4, 1, 2.6, 8.4, DEEP:Lerp(PALE, 0.5), { Turn = rad(0, 0, 24) }))
	table.insert(list, gem(4.6, 3, 1, 2.4, 7.4, DEEP:Lerp(PALE, 0.3), { Turn = rad(0, 0, -26) }))
	if used then
		-- Still trembling, and dim
		table.insert(list, gem(0, 12, 0, 5.6, 25, shade(DEEP, 0.3), { Clear = 0.25, Role = "Sway" }))
		table.insert(list, box(0, 1.8, -3.6, 0.9, 2, 0.9, PINK, { Neon = true, Turn = rad(0, 45, 14), Role = "Pulse" }))
	else
		table.insert(list, box(0, 12, 0, 2.2, 16, 2.2, CYAN, { Neon = true, Turn = rad(0, 45, 0), Role = "Lamp" }))
		table.insert(list, gem(0, 12, 0, 6, 25, PALE:Lerp(CYAN, 0.4), { Clear = 0.45, Material = GLASS }))
		table.insert(list, box(0, 28, 0, 1.2, 3.4, 1.2, CYAN, { Neon = true, Turn = rad(24, 45, 20), Role = "Float" }))
		table.insert(list, box(0, 1.8, -3.6, 0.9, 2, 0.9, CYAN, { Neon = true, Turn = rad(0, 45, 14), Role = "Pulse" }))
	end
	return list
end

local function lanternPlain(_roll: Roll, used: boolean, _quality: Quality): { Piece }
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

-- What stands at a wall stands this far in front of its place, or the boulders of the sculpted wall swallow it
local OUT = -12

-- A lantern of dark iron with bowed ribs; a prism waits in it for the light.
local function lantern(roll: Roll, used: boolean, quality: Quality): { Piece }
	if not MeshKit.Has("VioletLantern") then
		return lanternPlain(roll, used, quality)
	end
	local warm = rgb(255, 232, 190)
	local list = { mesh("VioletLantern", 0, 0, OUT, WHITE) }
	if used then
		table.insert(list, box(0, 15.5, OUT, 4.2, 6.8, 4.2, warm, { Neon = true, Turn = rad(0, 45, 0), Role = "Lamp" }))
		-- Sparks of its light in the air around it
		table.insert(list, ball(4.4, 14.6, OUT - 3.6, 0.9, warm, { Neon = true, Role = "Pulse" }))
		table.insert(list, ball(-3.8, 18, OUT + 3, 0.7, warm, { Neon = true, Role = "Pulse" }))
		table.insert(list, ball(-4.6, 12.6, OUT - 2.4, 0.6, warm, { Neon = true, Role = "Pulse" }))
	else
		table.insert(list, gem(0, 15.5, OUT, 4.6, 7.4, PALE, { Material = GLASS, Clear = 0.3 }))
		table.insert(list, ball(0, 15.5, OUT, 1.5, warm, { Neon = true, Role = "Pulse" }))
	end
	return list
end

local function heartPlain(_roll: Roll, used: boolean, _quality: Quality): { Piece }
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

-- One great gem that hangs over its dish, with a light in it; broken in two when it has been taken.
local function heart(roll: Roll, used: boolean, quality: Quality): { Piece }
	if not MeshKit.Has("VioletBasin") then
		return heartPlain(roll, used, quality)
	end
	local list = {}
	pool(list, 10, 8, PINK)
	table.insert(list, gem(-7.4, 5, 3, 3.8, 12.5, DEEP:Lerp(PALE, 0.35), { Turn = rad(-8, 0, 26) }))
	table.insert(list, gem(7.4, 4.6, 3, 3.4, 11.5, DEEP:Lerp(PALE, 0.2), { Turn = rad(-8, 0, -28) }))
	table.insert(list, gem(0, 5.4, 6.4, 3.4, 14, PALE, { Turn = rad(-26, 0, 0) }))
	if used then
		table.insert(list, gem(-3.6, 2.6, -0.5, 5.4, 8, shade(PINK, -0.3), { Turn = rad(0, 30, 68) }))
		table.insert(list, gem(3.8, 2.4, 0, 5, 7, shade(PINK, -0.35), { Turn = rad(0, -20, -74) }))
		table.insert(list, ball(0, 3, -1, 2.4, PINK, { Neon = true, Role = "Pulse" }))
	else
		table.insert(list, box(0, 10, 0, 5, 5, 5, PINK, { Neon = true, Turn = rad(35, 45, 0), Role = "Lamp" }))
		table.insert(list, gem(0, 10, 0, 10.5, 12.5, PALE:Lerp(PINK, 0.5), { Material = GLASS, Clear = 0.4 }))
		table.insert(list, box(-5, 16.6, 1, 1, 2.2, 1, PINK, { Neon = true, Turn = rad(0, 45, 12), Role = "Float" }))
		table.insert(list, box(5.4, 15, -1, 0.9, 2, 0.9, PALE, { Neon = true, Turn = rad(0, 45, -14), Role = "Float" }))
		table.insert(list, box(0, 1.8, -5, 0.9, 2, 0.9, PINK, { Neon = true, Turn = rad(0, 45, 14), Role = "Pulse" }))
	end
	return list
end

local function mirrorPlain(roll: Roll, _used: boolean, _quality: Quality): { Piece }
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

-- Glass in a frame of stone that has grown around it, with crystals at its feet and one on top.
local function mirror(roll: Roll, used: boolean, quality: Quality): { Piece }
	if not MeshKit.Has("VioletMirror") then
		return mirrorPlain(roll, used, quality)
	end
	local stands = CFrame.new(0, 0, OUT + 2) * rad(-6, 0, roll(-4, 4))
	local glass = box(0, 0, 0, 12, 26.4, 0.5, rgb(206, 226, 255), { Material = GLASS, Clear = 0.1 })
	glass.At = stands * CFrame.new(0, 14.6, 0.45)
	local shine = box(0, 0, 0, 1.2, 19, 0.2, WHITE, { Neon = true, Clear = 0.5 })
	shine.At = stands * CFrame.new(-2, 15.6, 0.15) * rad(0, 0, 16)
	local spark = box(0, 0, 0, 1.1, 2.4, 1.1, PINK, { Neon = true, Role = "Pulse" })
	spark.At = stands * CFrame.new(0.3, 38, 0.4) * rad(0, 45, 0)
	local frame = mesh("VioletMirror", 0, 0, 0, WHITE)
	frame.At = stands * frame.At
	return { frame, glass, shine, spark }
end

-- A crystal that points where it will flash
local function beamPlain(_roll: Roll): { Piece }
	return {
		drum(0, 0.5, 0, 4, 1, shade(DEEP, -0.4)),
		box(0, 3.4, -1, 2.6, 2.6, 8, CYAN, { Neon = true, Turn = rad(20, 0, 45), Role = "Pulse" }),
		box(0, 0.12, -24, 1.4, 0.2, 40, CYAN, { Neon = true, Clear = 0.7 }),
		box(0, 3, 2.4, 3.4, 5, 3.4, DEEP, { Turn = rad(-20, 45, 0), Material = GLASS }),
	}
end

-- A crystal that points where it will flash, and splinters in the floor along the way
local function beam(roll: Roll): { Piece }
	if not MeshKit.Has("VioletBasin") then
		return beamPlain(roll)
	end
	local list = {
		mesh("VioletBasin", 0, 0, 0, WHITE, { Scale = Vector3.new(0.44, 0.6, 0.44) }),
		gem(0, 3.6, -1.4, 3.2, 9.6, PALE:Lerp(CYAN, 0.6), { Turn = rad(-68, 0, 0) }),
		box(0, 5.9, -7, 0.9, 0.9, 2.2, CYAN, { Neon = true, Turn = rad(22, 0, 45), Role = "Pulse" }),
		gem(0, 2.8, 2.2, 3.2, 6.4, DEEP:Lerp(PALE, 0.3), { Turn = rad(-22, 0, 8) }),
	}
	for step = 1, 3 do
		table.insert(
			list,
			gem(0, 0.5, -3 - step * 10, 1.7 - step * 0.25, 4.4 - step * 0.7, CYAN, { Turn = rad(-62, 0, 0) })
		)
	end
	return list
end

-- Arches that meet high over the hall, and a chandelier where they meet
local function hallPlain(radius: number, index: number, roll: Roll, quality: Quality): { Piece }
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

-- Great crystals that lean together high over the hall, and one that turns slowly where they meet
local function hall(radius: number, index: number, roll: Roll, quality: Quality): { Piece }
	if not MeshKit.Has("VioletSpire") then
		return hallPlain(radius, index, roll, quality)
	end
	local ribs = if quality == "High" then 6 elseif quality == "Medium" then 4 else 3
	local out, turn = radius * 0.84, index * 0.7
	local length = math.min(84, radius * 0.95)
	local list = {}
	for rib = 1, ribs do
		local angle = turn + rib / ribs * math.pi * 2
		table.insert(list, greatSpire(angle, out, length, 24, if rib % 2 == 0 then WHITE else Color3.new(0.8, 0.94, 1)))
	end
	if quality == "Low" then
		return list
	end
	local cold = index % 2 == 0
	local light = if cold then CYAN else PINK
	table.insert(list, box(0, 66, 0, 3.4, 12, 3.4, light, { Neon = true, Turn = rad(0, 45, 0), Role = "Lamp" }))
	table.insert(list, gem(0, 66, 0, 9, 21, PALE:Lerp(light, 0.4), { Material = GLASS, Clear = 0.45, Role = "Spin" }))
	local floats = if quality == "High" then 6 else 2
	for float = 1, floats do
		local angle = turn + (float + 0.5) / floats * math.pi * 2
		local far = radius * roll(0.25, 0.6)
		local x, y, z = math.cos(angle) * far, roll(50, 68), math.sin(angle) * far
		local leans = rad(roll(20, 40), roll(0, 90), roll(-35, 35))
		if float % 2 == 1 then
			table.insert(list, box(x, y, z, 2.4, roll(6, 9), 2.4, light, { Neon = true, Turn = leans, Role = "Float" }))
		else
			table.insert(list, gem(x, y, z, 3.6, roll(9, 14), PALE, { Turn = leans, Role = "Float" }))
		end
	end
	return list
end

-- A choir of spires around the eye, every second one alight
local function arenaPlain(radius: number, roll: Roll, quality: Quality): { Piece }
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

-- A choir of great crystals around the eye, a spark over every second one, and a ring of small ones in the floor
local function arena(radius: number, roll: Roll, quality: Quality): { Piece }
	if not MeshKit.Has("VioletSpire") then
		return arenaPlain(radius, roll, quality)
	end
	local spires = if quality == "High" then 10 elseif quality == "Medium" then 6 else 5
	local list = {}
	for index = 1, spires do
		local angle = index / spires * math.pi * 2
		local lit = index % 2 == 0
		local length = roll(50, 74)
		table.insert(
			list,
			greatSpire(angle, radius * 0.97, length, 14, if lit then Color3.new(1, 0.82, 0.98) else WHITE)
		)
		if lit then
			local spark = box(0, 0, 0, 2.2, 4.4, 2.2, PINK, { Neon = true, Role = "Float" })
			spark.At = CFrame.new(spireTip(angle, radius * 0.97, length, 14, 4)) * rad(0, 45, 0)
			table.insert(list, spark)
		end
	end
	-- The ring: low enough to step over
	local stones = if quality == "Low" then 5 else 9
	for index = 1, stones do
		local angle = (index + 0.3) / stones * math.pi * 2
		local x, z = math.cos(angle) * radius * 0.3, math.sin(angle) * radius * 0.3
		table.insert(
			list,
			mesh("VioletCluster", x, 0, z, if index % 3 == 0 then Color3.new(0.8, 0.94, 1) else WHITE, {
				Scale = roll(0.2, 0.3),
				Turn = CFrame.Angles(0, -angle + math.pi / 2, 0),
			})
		)
		if index % 3 == 1 then
			table.insert(
				list,
				box(x * 0.94, 1.6, z * 0.94, 0.8, 2, 0.8, CYAN, { Neon = true, Turn = rad(0, 45, 12), Role = "Pulse" })
			)
		end
	end
	if quality == "Low" then
		return list
	end
	local floats = if quality == "High" then 10 else 4
	for index = 1, floats do
		local angle = (index + 0.5) / floats * math.pi * 2
		local far = radius * roll(0.35, 0.8)
		local x, y, z = math.cos(angle) * far, roll(48, 70), math.sin(angle) * far
		local leans = rad(roll(20, 40), roll(0, 90), roll(-35, 35))
		if index % 2 == 0 then
			table.insert(list, box(x, y, z, 2.6, roll(7, 10), 2.6, CYAN, { Neon = true, Turn = leans, Role = "Float" }))
		else
			table.insert(list, gem(x, y, z, 4, roll(10, 16), PALE, { Turn = leans, Role = "Float" }))
		end
	end
	if quality == "High" then
		table.insert(list, box(0, 72, 0, 5, 14, 5, CYAN, { Neon = true, Turn = rad(0, 45, 0), Role = "Lamp" }))
		table.insert(
			list,
			gem(0, 72, 0, 14, 28, PALE:Lerp(CYAN, 0.3), { Material = GLASS, Clear = 0.45, Role = "Spin" })
		)
	end
	return list
end

local Area: AreaTypes.Area = {
	Meshes = {
		"VioletShardBody",
		"VioletShardHead",
		"VioletPrismBody",
		"VioletPrismBack",
		"VioletPrismHead",
		"VioletLeg",
		"VioletEyeBody",
		"VioletEyeHead",
		"VioletEyeLid",
		"VioletCrystal",
		"VioletCluster",
		"VioletSpire",
		"VioletBasin",
		"VioletMirror",
		"VioletLantern",
	},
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
