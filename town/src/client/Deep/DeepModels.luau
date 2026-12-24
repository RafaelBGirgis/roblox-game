--!strict
-- What things in the Deep are made of: lists of pieces around a point on the ground. Everything faces -Z. DeepWorld
-- puts them up once; DeepMobs moves them every frame, by their Role.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)

export type Quality = "High" | "Medium" | "Low"
export type Piece = {
	Shape: "Block" | "Wedge" | "Cylinder" | "Ball" | "Ellipsoid",
	Size: Vector3,
	At: CFrame,
	Color: Color3,
	Neon: boolean?,
	Clear: number?, -- transparency
	Role: string?,
	Collide: boolean?,
}

local DeepModels = {}

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

local function rad(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

function DeepModels.Shade(color: Color3, amount: number): Color3
	return if amount >= 0 then color:Lerp(WHITE, amount) else color:Lerp(BLACK, -amount)
end
local shade = DeepModels.Shade

-- Something at `foot` that looks along (dx, dz).
function DeepModels.Facing(foot: Vector3, dx: number, dz: number): CFrame
	return CFrame.new(foot) * CFrame.Angles(0, -math.atan2(dz, dx) - math.pi / 2, 0)
end

function DeepModels.Make(piece: Piece, base: CFrame, parent: Instance?): BasePart
	local part: BasePart
	if piece.Shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local plain = Instance.new("Part")
		if piece.Shape == "Cylinder" then
			plain.Shape = Enum.PartType.Cylinder
		elseif piece.Shape == "Ball" then
			plain.Shape = Enum.PartType.Ball
		elseif piece.Shape == "Ellipsoid" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = plain
		end
		part = plain
	end
	local collide = piece.Collide == true
	part.Name = piece.Role or "Part"
	part.Anchored = true
	part.CanCollide = collide
	part.CanQuery = collide
	part.CanTouch = false
	part.CastShadow = false
	part.Size = piece.Size
	part.Color = piece.Color
	part.Material = if piece.Neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Transparency = piece.Clear or 0
	part.CFrame = base * piece.At
	part.Parent = parent
	return part
end

-- Makers ------------------------------------------------------------------------------------------------------------

type More = { Neon: boolean?, Clear: number?, Role: string?, Turn: CFrame?, Collide: boolean? }

local function piece(shape: any, x: number, y: number, z: number, size: Vector3, color: Color3, more: More?): Piece
	local given: More = more or {}
	return {
		Shape = shape,
		Size = size,
		At = CFrame.new(x, y, z) * (given.Turn or CFrame.identity),
		Color = color,
		Neon = given.Neon,
		Clear = given.Clear,
		Role = given.Role,
		Collide = given.Collide,
	}
end

local function box(x: number, y: number, z: number, w: number, h: number, d: number, color: Color3, more: More?): Piece
	return piece("Block", x, y, z, Vector3.new(w, h, d), color, more)
end

local function egg(x: number, y: number, z: number, w: number, h: number, d: number, color: Color3, more: More?): Piece
	return piece("Ellipsoid", x, y, z, Vector3.new(w, h, d), color, more)
end

-- Upright; y is the middle.
local function drum(x: number, y: number, z: number, radius: number, height: number, color: Color3, more: More?): Piece
	local made = piece("Cylinder", x, y, z, Vector3.new(height, radius * 2, radius * 2), color, more)
	made.At = made.At * CFrame.Angles(0, 0, math.pi / 2)
	return made
end

DeepModels.Box = box
DeepModels.Egg = egg
DeepModels.Drum = drum

-- Veins -------------------------------------------------------------------------------------------------------------

-- A heap of rock against the wall behind it with something glittering in it. `variant` 0..3 so that not all look alike.
function DeepModels.Vein(kind: string, rock: Color3, variant: number, quality: Quality): { Piece }
	local config = DeepConfig.Veins[kind]
	local s = config.Size
	local m = if variant % 2 == 0 then 1 else -1
	local pale, dark = shade(rock, 0.2), shade(rock, -0.18)
	local color, neon = config.Color, config.Neon
	local list = {
		box(0, s * 0.4, s * 0.12, s * 0.95, s * 0.95, s * 0.7, pale, { Turn = rad(-9, 14 * m, 7 * m) }),
	}
	if quality ~= "Low" then
		table.insert(
			list,
			box(
				m * s * 0.42,
				s * 0.22,
				-s * 0.05,
				s * 0.6,
				s * 0.55,
				s * 0.6,
				dark,
				{ Turn = rad(8, -22 * m, -12 * m) }
			)
		)
	end
	local chunks = 0
	local function chunk(x: number, y: number, z: number, w: number, h: number, turn: CFrame)
		-- Every other one glows; the rest shows its edges
		chunks += 1
		local bright = neon and chunks % 2 == 1
		table.insert(
			list,
			box(
				x * m,
				y,
				z,
				w,
				h,
				w,
				if bright or not neon then color else shade(color, 0.25),
				{ Neon = bright, Turn = turn, Role = "Glint" }
			)
		)
	end
	if kind == "Gems" or kind == "Geode" then
		-- Crystals that grow out of it
		chunk(0, s * 0.72, -s * 0.22, s * 0.2, s * 0.75, rad(-28, 45, 8))
		chunk(-s * 0.3, s * 0.5, -s * 0.28, s * 0.17, s * 0.6, rad(-42, 20, 32))
		if quality ~= "Low" then
			chunk(s * 0.34, s * 0.5, -s * 0.3, s * 0.15, s * 0.52, rad(-46, 30, -30))
			chunk(s * 0.08, s * 0.3, -s * 0.42, s * 0.13, s * 0.4, rad(-68, 10, 4))
		end
		if quality == "High" then
			table.insert(
				list,
				box(-s * 0.4 * m, s * 0.16, s * 0.02, s * 0.5, s * 0.4, s * 0.55, dark, { Turn = rad(0, 24, 10) })
			)
			chunk(-s * 0.12, s * 0.86, 0, s * 0.12, s * 0.45, rad(-8, 15, 20))
		end
		return list
	end
	-- Lumps in its face
	chunk(-s * 0.16, s * 0.62, -s * 0.27, s * 0.3, s * 0.26, rad(12, 24, 30))
	chunk(s * 0.2, s * 0.4, -s * 0.33, s * 0.32, s * 0.3, rad(-14, 40, 14))
	if quality ~= "Low" then
		chunk(-s * 0.2, s * 0.24, -s * 0.32, s * 0.25, s * 0.22, rad(20, 10, -20))
		chunk(s * 0.12, s * 0.84, -s * 0.12, s * 0.26, s * 0.22, rad(30, 20, 10))
	end
	if quality == "High" then
		table.insert(
			list,
			box(-s * 0.42 * m, s * 0.15, -s * 0.02, s * 0.45, s * 0.36, s * 0.5, dark, { Turn = rad(0, 24, 10) })
		)
	end
	return list
end

-- Glowing cracks, `stage` 1..3.
function DeepModels.Crack(kind: string, variant: number, stage: number): { Piece }
	local s = DeepConfig.Veins[kind].Size
	local m = if variant % 2 == 0 then 1 else -1
	local light = Color3.fromRGB(255, 226, 150)
	local function line(x: number, y: number, length: number, turn: number): Piece
		return box(
			x * s * m,
			y * s,
			-s * 0.33,
			s * 0.045,
			length * s,
			s * 0.12,
			light,
			{ Neon = true, Turn = rad(-9, 14 * m, turn * m) }
		)
	end
	if stage == 1 then
		return { line(0.02, 0.55, 0.4, 24), line(0.12, 0.72, 0.22, -40) }
	elseif stage == 2 then
		return { line(-0.14, 0.4, 0.3, -48), line(-0.27, 0.55, 0.24, 15) }
	end
	return { line(0.22, 0.52, 0.34, 66), line(0.03, 0.24, 0.34, -8) }
end

-- What is left of a broken one.
function DeepModels.Stub(kind: string, rock: Color3): { Piece }
	local s = DeepConfig.Veins[kind].Size
	return {
		box(0, s * 0.06, s * 0.2, s * 0.8, s * 0.2, s * 0.5, shade(rock, -0.25), { Turn = rad(4, 20, 3) }),
		box(
			-s * 0.35,
			s * 0.05,
			-s * 0.15,
			s * 0.24,
			s * 0.18,
			s * 0.24,
			shade(rock, 0.05),
			{ Turn = rad(20, 40, 10) }
		),
	}
end

-- Mobs --------------------------------------------------------------------------------------------------------------

-- Where each role turns, in the model.
export type Mob = { Pieces: { Piece }, Pivots: { [string]: Vector3 } }

local function gnawling(): Mob
	local look = DeepConfig.Mobs.Gnawling
	local fur, dark, glow = look.Color, shade(look.Color, -0.35), look.Glow
	local tooth = Color3.fromRGB(255, 244, 214)
	return {
		Pieces = {
			egg(0, 3.9, 1.2, 7, 5.6, 8.4, fur),
			egg(0, 5.3, 2.4, 4.6, 4, 6, shade(fur, 0.18)),
			-- A big jaw and a small rest of a head
			box(0, 4.8, -3.4, 5.6, 3, 4.2, shade(fur, 0.08), { Role = "Head", Turn = rad(6, 0, 0) }),
			box(0, 2.5, -3.6, 5.2, 1.5, 4.4, dark, { Role = "Jaw" }),
			box(-1.5, 3.5, -5.5, 1, 1.7, 0.7, tooth, { Role = "Head" }),
			box(1.5, 3.5, -5.5, 1, 1.7, 0.7, tooth, { Role = "Head" }),
			piece("Ball", -1.6, 6, -5, Vector3.one * 1.7, glow, { Neon = true, Role = "Head" }),
			piece("Ball", 1.6, 6, -5, Vector3.one * 1.7, glow, { Neon = true, Role = "Head" }),
			box(-2.6, 7.5, -2.2, 1.6, 3.4, 0.8, dark, { Role = "Head", Turn = rad(18, 0, 28) }),
			box(2.6, 7.5, -2.2, 1.6, 3.4, 0.8, dark, { Role = "Head", Turn = rad(18, 0, -28) }),
			box(-2.7, 1, -0.8, 1.9, 2.4, 2.4, dark, { Role = "LegA" }),
			box(2.7, 1, -0.8, 1.9, 2.4, 2.4, dark, { Role = "LegB" }),
			box(-2.7, 1, 3.6, 1.9, 2.4, 2.4, dark, { Role = "LegB" }),
			box(2.7, 1, 3.6, 1.9, 2.4, 2.4, dark, { Role = "LegA" }),
		},
		Pivots = {
			Head = Vector3.new(0, 4.4, -1),
			Jaw = Vector3.new(0, 3.2, -1.4),
			LegA = Vector3.new(0, 2.6, 1.4),
			LegB = Vector3.new(0, 2.6, 1.4),
		},
	}
end

local function spitcap(): Mob
	local look = DeepConfig.Mobs.Spitcap
	local cap, glow = look.Color, look.Glow
	local stem = Color3.fromRGB(240, 222, 196)
	return {
		Pieces = {
			drum(0, 3.4, 0, 2.7, 6, stem),
			egg(0, 1.2, 0, 8, 3, 8, shade(stem, -0.2)),
			egg(0, 9, 0, 13, 7.4, 13, cap, { Role = "Head" }),
			drum(0, 7.4, 0, 5.4, 1, shade(cap, -0.4), { Role = "Head" }),
			-- The spout it aims with
			drum(0, 12.4, -1, 1.9, 2.8, shade(cap, -0.25), { Role = "Head", Turn = rad(-24, 0, 0) }),
			drum(0, 13.8, -1.6, 1.4, 0.7, glow, { Role = "Head", Neon = true, Turn = rad(-24, 0, 0) }),
			egg(-4.2, 10.4, -3, 2.4, 1.6, 2.4, glow, { Neon = true, Role = "Head" }),
			egg(4.4, 9.8, -2.2, 2, 1.4, 2, glow, { Neon = true, Role = "Head" }),
			egg(1.6, 11, 4, 2.6, 1.6, 2.6, glow, { Neon = true, Role = "Head" }),
			piece("Ball", -1.2, 5, -2.4, Vector3.one * 1.3, Color3.fromRGB(40, 24, 34)),
			piece("Ball", 1.2, 5, -2.4, Vector3.one * 1.3, Color3.fromRGB(40, 24, 34)),
			box(0, 3.4, -2.6, 1.6, 0.6, 0.5, Color3.fromRGB(120, 50, 66)),
		},
		Pivots = { Head = Vector3.new(0, 6.6, 0) },
	}
end

local function lurkstone(rock: Color3): Mob
	local look = DeepConfig.Mobs.Lurkstone
	local ore, glow = DeepConfig.Veins.Ore.Color, look.Glow
	local pale, dark = shade(rock, 0.2), shade(rock, -0.3)
	return {
		Pieces = {
			-- The same heap, on legs
			box(0, 7, 0.6, 11, 8.6, 8.2, pale, { Turn = rad(-9, 14, 7) }),
			box(3.6, 10.6, 1, 6, 4.6, 6, shade(rock, -0.05), { Turn = rad(10, -20, -14) }),
			box(-3, 9.6, -3.6, 3.2, 2.8, 3.2, ore, { Turn = rad(12, 24, 30) }),
			box(3.4, 5.6, -4, 2.8, 2.6, 2.8, ore, { Turn = rad(-14, 40, 14) }),
			box(-1, 12, 0.4, 3, 2.6, 3, ore, { Turn = rad(30, 20, 10) }),
			box(-1.9, 8, -4.7, 2.6, 1.3, 1, glow, { Neon = true, Turn = rad(0, 0, -16) }),
			box(1.9, 8, -4.7, 2.6, 1.3, 1, glow, { Neon = true, Turn = rad(0, 0, 16) }),
			box(0, 4.6, -4.4, 5, 1.1, 1, Color3.fromRGB(50, 20, 18)),
			box(-7, 5, -1.6, 3.4, 8, 3.6, dark, { Role = "ArmL", Turn = rad(0, 0, -10) }),
			box(7, 5, -1.6, 3.4, 8, 3.6, dark, { Role = "ArmR", Turn = rad(0, 0, 10) }),
			box(-2.9, 1.5, 0.8, 3.4, 3.4, 4, dark, { Role = "LegA" }),
			box(2.9, 1.5, 0.8, 3.4, 3.4, 4, dark, { Role = "LegB" }),
		},
		Pivots = {
			ArmL = Vector3.new(-6.4, 8.4, 0),
			ArmR = Vector3.new(6.4, 8.4, 0),
			LegA = Vector3.new(0, 3.4, 0.8),
			LegB = Vector3.new(0, 3.4, 0.8),
		},
	}
end

local function grumblehide(): Mob
	local look = DeepConfig.Mobs.Grumblehide
	local hide, dark, glow = look.Color, shade(look.Color, -0.35), look.Glow
	local horn = Color3.fromRGB(232, 220, 196)
	return {
		Pieces = {
			egg(0, 11.4, 3, 18, 15, 20, hide),
			-- Plates along the back, with a glow between them
			box(0, 18.4, 0, 11, 3.4, 6.4, shade(hide, 0.22), { Turn = rad(14, 0, 0) }),
			box(0, 18, 7, 9, 3.2, 6, shade(hide, 0.14), { Turn = rad(-18, 0, 0) }),
			box(0, 18.4, 3.6, 7.6, 3, 1.8, glow, { Neon = true }),
			box(0, 9.6, -8.4, 10.6, 8.6, 7.6, shade(hide, 0.1), { Role = "Head", Turn = rad(8, 0, 0) }),
			box(0, 6, -11, 9.4, 3, 4, dark, { Role = "Head" }),
			box(-6.4, 10.6, -11.4, 2.4, 2.4, 9, horn, { Role = "Head", Turn = rad(20, 14, 0) }),
			box(6.4, 10.6, -11.4, 2.4, 2.4, 9, horn, { Role = "Head", Turn = rad(20, -14, 0) }),
			piece("Ball", -2.8, 11, -12.2, Vector3.one * 2, glow, { Neon = true, Role = "Head" }),
			piece("Ball", 2.8, 11, -12.2, Vector3.one * 2, glow, { Neon = true, Role = "Head" }),
			drum(-6.4, 3.4, -3.4, 3.1, 7, dark, { Role = "LegA" }),
			drum(6.4, 3.4, -3.4, 3.1, 7, dark, { Role = "LegB" }),
			drum(-6, 3.4, 9.4, 3.1, 7, dark, { Role = "LegB" }),
			drum(6, 3.4, 9.4, 3.1, 7, dark, { Role = "LegA" }),
		},
		Pivots = { Head = Vector3.new(0, 11, -3), LegA = Vector3.new(0, 7.4, 3), LegB = Vector3.new(0, 7.4, 3) },
	}
end

local function hollowheart(): Mob
	local look = DeepConfig.Mobs.Hollowheart
	local rock, glow = look.Color, look.Glow
	local pale, mid, dark = shade(rock, 0.24), shade(rock, 0.1), shade(rock, -0.35)
	local list = {
		box(0, 14.4, 0.4, 12.4, 6, 8.6, mid),
		-- The chest: a broken frame around an empty hole
		box(0, 23.4, 4.2, 17, 14, 3.4, dark),
		box(-7.8, 23, -0.6, 5, 14, 9, pale, { Turn = rad(0, 6, 5) }),
		box(7.8, 23, -0.6, 5, 14, 9, pale, { Turn = rad(0, -6, -5) }),
		box(0, 30, -0.4, 19, 4.4, 9.4, pale, { Turn = rad(-3, 0, 2) }),
		box(-1, 17.4, -1.6, 13.4, 3.4, 8, mid, { Turn = rad(0, 4, -3) }),
		box(-3.6, 26.8, -4, 2.2, 5, 1.8, pale, { Turn = rad(0, 0, -26) }),
		box(4, 20, -4, 2.2, 5, 1.8, pale, { Turn = rad(0, 0, -20) }),
		-- What is left of the heart
		box(0, 23, 0.6, 4, 4, 4, glow, { Neon = true, Role = "Core", Turn = rad(45, 35, 0) }),
		box(-2.8, 20.2, 1.6, 1.4, 1.8, 1.2, glow, { Neon = true, Turn = rad(20, 35, 30) }),
		box(3, 26, 1.8, 1.2, 1.6, 1.2, glow, { Neon = true, Turn = rad(50, 15, 0) }),
		-- Head
		box(0, 35, -1.4, 8.6, 7, 7.6, mid, { Role = "Head", Turn = rad(5, 0, -3) }),
		box(0, 37.8, -2, 9.8, 2.4, 8, pale, { Role = "Head", Turn = rad(9, 0, 3) }),
		box(-2.1, 35.2, -5.2, 2.4, 1.2, 0.9, glow, { Neon = true, Role = "Head", Turn = rad(0, 0, -14) }),
		box(2.1, 35.2, -5.2, 2.4, 1.2, 0.9, glow, { Neon = true, Role = "Head", Turn = rad(0, 0, 14) }),
		box(0, 32.4, -4.4, 6, 1.6, 2, dark, { Role = "Head" }),
		box(-3.6, 40.6, 0.6, 2, 5.4, 2, dark, { Role = "Head", Turn = rad(16, 20, 22) }),
		box(3.2, 41, 1, 2.2, 6.4, 2.2, dark, { Role = "Head", Turn = rad(14, 10, -16) }),
		-- Dead crystals on the back
		box(-4.4, 33, 6, 3, 10, 3, dark, { Turn = rad(38, 20, 14) }),
		box(4.6, 32, 6.4, 3.4, 12, 3.4, dark, { Turn = rad(44, 30, -12) }),
		box(0.4, 27, 7, 2.6, 9, 2.6, glow, { Neon = true, Turn = rad(60, 20, 0) }),
	}
	for _, side in { -1, 1 } do
		local arm, leg = if side < 0 then "ArmL" else "ArmR", if side < 0 then "LegA" else "LegB"
		table.insert(
			list,
			box(side * 13, 30, 0, 9.4, 8.4, 10, pale, { Role = arm, Turn = rad(6, side * 12, side * -14) })
		)
		table.insert(list, box(side * 14, 23, 0, 5.4, 9, 5.6, dark, { Role = arm }))
		table.insert(list, box(side * 14.8, 14.6, -1.4, 7.6, 11, 8, mid, { Role = arm, Turn = rad(-8, side * 8, 0) }))
		table.insert(
			list,
			box(side * 14.8, 18, -5.6, 1.6, 4.6, 0.8, glow, { Neon = true, Role = arm, Turn = rad(-8, 0, 30) })
		)
		table.insert(list, box(side * 15, 7.6, -2.4, 8.6, 5.6, 9, pale, { Role = arm, Turn = rad(0, side * -10, 0) }))
		table.insert(list, box(side * 5, 9.4, 0.4, 6.4, 7, 7, dark, { Role = leg }))
		table.insert(list, box(side * 5.4, 4.2, -0.2, 7.8, 7, 8.6, mid, { Role = leg, Turn = rad(0, side * 8, 0) }))
		table.insert(list, box(side * 5.6, 1.3, -1.8, 8.6, 2.6, 11.4, pale, { Role = leg }))
	end
	return {
		Pieces = list,
		Pivots = {
			Head = Vector3.new(0, 31.6, 0),
			Core = Vector3.new(0, 23, 0.6),
			ArmL = Vector3.new(-12, 30, 0),
			ArmR = Vector3.new(12, 30, 0),
			LegA = Vector3.new(0, 13, 0),
			LegB = Vector3.new(0, 13, 0),
		},
	}
end

-- A lurkstone that waits: a vein like any other, but for two eyes that open for a moment now and then.
local function hidden(rock: Color3): Mob
	local list = DeepModels.Vein("Ore", rock, 0, "Medium")
	local glow = DeepConfig.Mobs.Lurkstone.Glow
	table.insert(list, box(-1.7, 5.5, -4.7, 1.3, 0.7, 0.6, glow, { Neon = true, Role = "Eye", Clear = 1 }))
	table.insert(list, box(0.9, 5.9, -4.8, 1.3, 0.7, 0.6, glow, { Neon = true, Role = "Eye", Clear = 1 }))
	return { Pieces = list, Pivots = {} }
end

-- `kind` as in DeepConfig.Mobs, or "Hidden" for a lurkstone that pretends.
function DeepModels.Mob(kind: string, rock: Color3): Mob
	if kind == "Gnawling" then
		return gnawling()
	elseif kind == "Spitcap" then
		return spitcap()
	elseif kind == "Lurkstone" then
		return lurkstone(rock)
	elseif kind == "Grumblehide" then
		return grumblehide()
	elseif kind == "Hidden" then
		return hidden(rock)
	end
	return hollowheart()
end

-- Places ------------------------------------------------------------------------------------------------------------

local WOOD, IRON, LAMP = Color3.fromRGB(142, 98, 60), Color3.fromRGB(96, 102, 116), Color3.fromRGB(255, 206, 120)

-- A platform under a wheel, in a circle of light. `shaft`: with a way further down beside it.
function DeepModels.Lift(radius: number, top: number, shaft: boolean, quality: Quality): { Piece }
	local list = {
		drum(0, 0.12, 0, radius, 0.24, LAMP, { Neon = true, Clear = 0.86, Role = "Light" }),
		drum(0, 0.9, 0, 13, 1.8, WOOD),
		drum(0, 1.9, 0, 11.4, 0.3, shade(WOOD, 0.25)),
		drum(0, 2.1, 0, 4, 0.2, LAMP, { Neon = true, Role = "Light" }),
		box(-11, 17, 0, 2.4, 34, 2.4, shade(WOOD, -0.15)),
		box(11, 17, 0, 2.4, 34, 2.4, shade(WOOD, -0.15)),
		box(0, 34.4, 0, 27, 3, 3.6, WOOD),
		piece("Cylinder", 0, 38, 0, Vector3.new(1.8, 9, 9), IRON),
		box(0, (top + 38) / 2, 0, 0.7, top - 38, 0.7, shade(WOOD, 0.3)),
		piece("Ball", -11, 29, -3, Vector3.one * 3.4, LAMP, { Neon = true, Role = "Light" }),
		piece("Ball", 11, 29, -3, Vector3.one * 3.4, LAMP, { Neon = true, Role = "Light" }),
	}
	local lamps = if quality == "Low" then 0 else 8
	for index = 1, lamps do
		local angle = index / lamps * math.pi * 2
		table.insert(
			list,
			egg(
				math.cos(angle) * radius,
				0.7,
				math.sin(angle) * radius,
				2.4,
				1.6,
				2.4,
				LAMP,
				{ Neon = true, Role = "Light" }
			)
		)
	end
	if shaft then
		local cold = Color3.fromRGB(120, 210, 255)
		table.insert(list, drum(0, 0.3, -22, 9.4, 0.5, shade(IRON, 0.1)))
		table.insert(list, drum(0, 0.45, -22, 7.8, 0.5, Color3.fromRGB(8, 8, 14)))
		-- An arrow that points down into it
		table.insert(list, box(0, 17, -22, 2.4, 7, 1.4, cold, { Neon = true, Role = "Arrow" }))
		table.insert(list, box(-2, 13, -22, 2.4, 7, 1.4, cold, { Neon = true, Role = "Arrow", Turn = rad(0, 0, 45) }))
		table.insert(list, box(2, 13, -22, 2.4, 7, 1.4, cold, { Neon = true, Role = "Arrow", Turn = rad(0, 0, -45) }))
	end
	return list
end

function DeepModels.Anvil(): { Piece }
	local steel, fire = Color3.fromRGB(120, 128, 146), Color3.fromRGB(255, 140, 60)
	return {
		drum(0, 3, 0, 7, 6, shade(WOOD, -0.2), { Collide = true }),
		drum(0, 5.8, 0, 7.4, 1, IRON),
		box(0, 7.8, 0, 6, 3.6, 6, shade(steel, -0.15)),
		box(0, 11, 0, 13, 3.6, 7.6, steel),
		piece("Wedge", -9.4, 11, 0, Vector3.new(7, 3.4, 6), steel, { Turn = rad(0, 90, 0) }),
		box(2.6, 13.1, 0, 5, 0.7, 4, fire, { Neon = true, Role = "Fire" }),
		box(7.6, 15.6, 2.4, 3.6, 4.4, 5, IRON, { Turn = rad(0, 30, 18) }),
		box(12.6, 11, 4.6, 1.8, 14, 1.8, WOOD, { Turn = rad(0, 30, 46) }),
		-- The hearth behind it
		box(0, 9, 19, 26, 18, 9, Color3.fromRGB(110, 92, 84), { Collide = true, Turn = rad(-3, 0, 0) }),
		box(0, 22, 21, 15, 12, 8, Color3.fromRGB(94, 78, 72)),
		box(0, 7, 14.4, 13, 9, 2, Color3.fromRGB(50, 26, 20)),
		egg(0, 5, 14, 11, 7, 4, fire, { Neon = true, Role = "Fire" }),
		egg(1, 4.4, 13, 6, 4, 3, Color3.fromRGB(255, 220, 120), { Neon = true, Role = "Fire" }),
	}
end

function DeepModels.Chest(): { Piece }
	local gold = Color3.fromRGB(246, 190, 74)
	local list = {
		box(0, 4.8, 0, 20, 9.6, 12, WOOD, { Collide = true }),
		box(0, 13.4, 5.4, 20.6, 4, 12, shade(WOOD, 0.12), { Turn = rad(-62, 0, 0) }),
		box(-7, 4.8, 0, 2, 10, 12.6, gold),
		box(7, 4.8, 0, 2, 10, 12.6, gold),
		box(0, 7.4, -6.2, 4, 4.4, 1, gold),
		egg(0, 9.6, 0, 17, 5, 9, gold),
	}
	local gems = { DeepConfig.Veins.Gems.Color, DeepConfig.Veins.Geode.Color, DeepConfig.Veins.RichOre.Color }
	for index, color in gems do
		table.insert(
			list,
			box(
				index * 5 - 10,
				12.2,
				-1 + index % 2 * 2,
				2.8,
				3.4,
				2.8,
				color,
				{ Neon = true, Turn = rad(30, 40 * index, 20) }
			)
		)
	end
	return list
end

-- The way home: steps up into daylight.
function DeepModels.Stair(): { Piece }
	local stone, day = Color3.fromRGB(168, 148, 122), Color3.fromRGB(214, 240, 255)
	local list = {
		box(0, 21, 29, 28, 42, 2, day, { Neon = true }),
		box(0, 42, 18, 40, 6, 24, shade(stone, -0.3)),
	}
	for index = 1, 6 do
		table.insert(list, box(0, index * 1.2, index * 4 - 2, 27, index * 2.4, 5, shade(stone, index * 0.05)))
	end
	for _, side in { -1, 1 } do
		table.insert(
			list,
			box(side * 17, 21, 10, 8, 42, 32, shade(stone, -0.22), { Turn = rad(0, side * 4, side * -3) })
		)
		table.insert(list, piece("Ball", side * 15, 24, -7.6, Vector3.one * 4, LAMP, { Neon = true }))
	end
	return list
end

-- The levels, drawn on a board: what is deeper hangs lower.
function DeepModels.Board(): { Piece }
	local list = {
		box(0, 15, 0, 26, 24, 1.6, Color3.fromRGB(222, 200, 158)),
		box(0, 27.6, 0, 29, 2.4, 2.6, WOOD),
		box(0, 2.6, 0, 29, 2.4, 2.6, WOOD),
		box(-13.6, 14, 0, 2.6, 28, 3, WOOD),
		box(13.6, 14, 0, 2.6, 28, 3, WOOD),
		box(0, 14.6, -0.9, 0.8, 21, 0.6, shade(WOOD, -0.3)),
	}
	for index, level in DeepConfig.Levels do
		local side = if index % 2 == 0 then 1 else -1
		table.insert(list, egg(side * 5, 27.4 - index * 4.3, -1.2, 9, 3.6, 1.2, shade(level.Rock, 0.1)))
		table.insert(list, egg(side * 5, 27.4 - index * 4.3, -1.8, 3, 1.8, 0.8, level.Glow, { Neon = true }))
	end
	return list
end

function DeepModels.Lantern(): { Piece }
	return {
		drum(0, 8, 0, 0.8, 16, WOOD),
		box(2, 15.4, 0, 5, 0.9, 0.9, WOOD),
		piece("Ball", 4, 12.8, 0, Vector3.one * 3.4, LAMP, { Neon = true, Role = "Light" }),
	}
end

-- A tent for somebody small.
function DeepModels.Tent(color: Color3): { Piece }
	return {
		piece("Wedge", -2.6, 3, 0, Vector3.new(9, 6, 5.2), color, { Turn = rad(0, 90, 0) }),
		piece("Wedge", 2.6, 3, 0, Vector3.new(9, 6, 5.2), shade(color, -0.15), { Turn = rad(0, -90, 0) }),
		box(0, 1.8, -4.4, 2.4, 3.6, 0.6, LAMP, { Neon = true }),
	}
end

function DeepModels.Fire(): { Piece }
	local list = {
		box(0, 1, 0, 9, 1.6, 1.8, shade(WOOD, -0.2), { Turn = rad(0, 30, 0) }),
		box(0, 1.2, 0, 9, 1.6, 1.8, shade(WOOD, -0.1), { Turn = rad(0, 120, 0) }),
		egg(0, 3.6, 0, 4.6, 6.4, 4.6, Color3.fromRGB(255, 140, 60), { Neon = true, Role = "Fire" }),
		egg(0, 3, 0, 2.8, 4.4, 2.8, Color3.fromRGB(255, 226, 130), { Neon = true, Role = "Fire" }),
	}
	for index = 1, 7 do
		local angle = index / 7 * math.pi * 2
		table.insert(
			list,
			egg(math.cos(angle) * 6, 0.7, math.sin(angle) * 6, 3.2, 2.2, 2.8, Color3.fromRGB(138, 126, 116))
		)
	end
	return list
end

-- Somebody's bag, left behind.
function DeepModels.Stash(): { Piece }
	local bag, glow = Color3.fromRGB(190, 134, 78), Color3.fromRGB(255, 220, 110)
	return {
		drum(0, 0.2, 0, 8, 0.3, glow, { Neon = true, Clear = 0.6 }),
		egg(0, 3.4, 0, 8, 7, 7.4, bag),
		egg(0, 7, 0, 3.4, 2.6, 3.4, shade(bag, -0.25)),
		box(0, 6.1, 0, 3.8, 0.8, 3.8, glow, { Neon = true }),
		drum(0, 24, 0, 1.2, 34, glow, { Neon = true, Clear = 0.7, Role = "Beam" }),
	}
end

-- What grows and lies about, by level ------------------------------------------------------------------------------

type Roll = (from: number, to: number) -> number

local function mossy(roll: Roll, glow: Color3): { Piece }
	local green = Color3.fromRGB(96, 150, 72)
	local list = {
		egg(0, 0.3, 0, roll(13, 20), 1.8, roll(10, 16), green),
		egg(3, 2.2, 3, 9, 6.4, 8, shade(green, -0.2)),
	}
	if roll(0, 1) < 0.6 then
		for index = 1, 3 do
			local x, h = index * 3.4 - 7, roll(4, 8)
			table.insert(list, drum(x, h / 2, -2, 0.5, h, Color3.fromRGB(214, 230, 190)))
			table.insert(list, egg(x, h, -2, 3.4, 2.2, 3.4, glow, { Neon = true }))
		end
	else
		for index = 1, 4 do
			table.insert(
				list,
				box(roll(-3, 3), 4, -2, 1.6, 9, 0.5, shade(green, 0.2), { Turn = rad(roll(20, 40), index * 90, 0) })
			)
		end
	end
	return list
end

local function amber(roll: Roll, glow: Color3): { Piece }
	if roll(0, 1) < 0.45 then
		-- An old pit prop
		return {
			box(-7, 15, 0, 3, 30, 3, WOOD),
			box(7, 15, 0, 3, 30, 3, shade(WOOD, -0.1)),
			box(0, 30.6, 0, 21, 3.2, 4, shade(WOOD, 0.1)),
			piece("Ball", 0, 26.6, -1, Vector3.one * 3, LAMP, { Neon = true }),
			box(0, 28.6, -1, 0.5, 3, 0.5, IRON),
		}
	end
	return {
		box(0, 5, 0, 5.4, 12, 5.4, glow, { Neon = true, Clear = 0.25, Turn = rad(12, 40, 14) }),
		box(-4.4, 3, -1, 4, 8, 4, shade(glow, -0.2), { Clear = 0.1, Turn = rad(-8, 20, 28) }),
		box(4.6, 2.4, -1, 3.4, 6.4, 3.4, shade(glow, 0.15), { Clear = 0.1, Turn = rad(0, 60, -30) }),
		egg(0, 0.6, 0, 15, 3, 11, Color3.fromRGB(96, 70, 52)),
	}
end

local function glowcaps(roll: Roll, glow: Color3): { Piece }
	local tall, wide = roll(14, 30), roll(13, 20)
	local cap = if roll(0, 1) < 0.5 then Color3.fromRGB(64, 116, 170) else Color3.fromRGB(126, 92, 176)
	local stem = Color3.fromRGB(196, 214, 224)
	return {
		drum(0, tall / 2, 0, 1.7, tall, stem, { Turn = rad(roll(-5, 5), 0, roll(-5, 5)) }),
		egg(0, tall, 0, wide, wide * 0.5, wide, cap),
		drum(0, tall - wide * 0.07, 0, wide * 0.42, 0.8, glow, { Neon = true }),
		egg(wide * 0.2, tall + wide * 0.18, -wide * 0.2, 3, 1.8, 3, glow, { Neon = true }),
		drum(5, 3, -3, 0.8, 6, stem),
		egg(5, 6, -3, 6, 3.4, 6, glow, { Neon = true }),
	}
end

local function crystals(roll: Roll, glow: Color3): { Piece }
	local h = roll(14, 26)
	local deep = Color3.fromRGB(112, 76, 176)
	return {
		box(0, h * 0.4, 1, 5.4, h, 5.4, deep, { Turn = rad(roll(-10, 6), 45, roll(-8, 8)) }),
		box(-4.4, h * 0.26, -1, 4, h * 0.7, 4, glow, { Neon = true, Clear = 0.15, Turn = rad(-14, 20, 26) }),
		box(4.8, h * 0.22, -1, 3.8, h * 0.6, 3.8, shade(deep, 0.2), { Turn = rad(-12, 50, -28) }),
		box(0.6, h * 0.14, -4.4, 2.8, h * 0.4, 2.8, glow, { Neon = true, Turn = rad(-34, 30, 0) }),
		egg(0, 0.4, 0, 16, 2.6, 12, shade(deep, -0.45)),
	}
end

local function embers(roll: Roll, glow: Color3): { Piece }
	local basalt = Color3.fromRGB(52, 42, 48)
	local list = {}
	if roll(0, 1) < 0.55 then
		for index = 1, 4 do
			local h = roll(8, 30)
			table.insert(list, drum(index * 5 - 12.5, h / 2, roll(-2, 3), 3, h, shade(basalt, index * 0.05)))
		end
		table.insert(list, egg(0, 0.2, -4, 18, 1, 5, glow, { Neon = true }))
	else
		-- A crack in the ground with fire below
		table.insert(list, box(0, 0.05, 0, 18, 0.3, 2.4, glow, { Neon = true, Turn = rad(0, 20, 0) }))
		table.insert(list, box(-9, 0.05, 5, 10, 0.3, 1.6, glow, { Neon = true, Turn = rad(0, -50, 0) }))
		table.insert(
			list,
			box(7, 0.05, -6, 9, 0.3, 1.4, Color3.fromRGB(255, 180, 90), { Neon = true, Turn = rad(0, -40, 0) })
		)
		table.insert(list, box(8, 2, 4, 6, 5, 5, basalt, { Turn = rad(14, 30, 20) }))
	end
	return list
end

function DeepModels.Growth(level: number, roll: Roll): { Piece }
	local glow = DeepConfig.Levels[level].Glow
	local make = ({ mossy, amber, glowcaps, crystals, embers })[level]
	return make(roll, glow)
end

return table.freeze(DeepModels)
