--!strict
-- What things in the Deep are made of: lists of pieces around a point on the ground. Everything faces -Z. DeepWorld
-- puts them up once; DeepMobs moves them every frame, by their Role.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)
local MeshKit = require(Shared.MeshKit)

export type Quality = "High" | "Medium" | "Low"
export type Piece = {
	Shape: "Block" | "Wedge" | "Cylinder" | "Ball" | "Ellipsoid" | "Mesh",
	Mesh: string?, -- with Shape "Mesh": a sculpture of Shared/Meshes. Size and At are those of its box.
	Size: Vector3,
	At: CFrame,
	Color: Color3,
	Neon: boolean?,
	Clear: number?, -- transparency
	Role: string?,
	Collide: boolean?,
	Material: Enum.Material?,
}
export type Roll = (from: number, to: number) -> number

-- How a mob holds itself: studs up and back, degrees, stretch, and turns of its roles around their pivots.
export type Pose =
	{ Lift: number, Back: number, Pitch: number, Roll: number, Tall: number, Turns: { [string]: CFrame } }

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
	local sculpted = if piece.Mesh then MeshKit.Part(piece.Mesh) else nil
	if sculpted then
		part = sculpted
	elseif piece.Shape == "Wedge" then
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
	part.Material = if piece.Neon then Enum.Material.Neon else piece.Material or Enum.Material.SmoothPlastic
	if piece.Mesh and not sculpted then
		part:SetAttribute("Mesh", piece.Mesh) -- drawn plain; the previews draw the sculpture by this
	end
	part.Transparency = piece.Clear or 0
	part.CFrame = base * piece.At
	part.Parent = parent
	return part
end

-- Makers ------------------------------------------------------------------------------------------------------------

type More = {
	Neon: boolean?,
	Clear: number?,
	Role: string?,
	Turn: CFrame?,
	Collide: boolean?,
	Material: Enum.Material?,
}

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
		Material = given.Material,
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

-- A sculpture with its pivot at (x, y, z). `more.Scale` makes it larger; `color` multiplies its paint (white: as painted).
local function mesh(
	name: string,
	x: number,
	y: number,
	z: number,
	color: Color3?,
	more: (More & { Scale: (number | Vector3)? })?
): Piece
	local info = MeshKit.Info(name)
	assert(info, `no sculpture is called {name}`)
	local given = more or {} :: any
	local scale: Vector3 = if typeof(given.Scale) == "Vector3" then given.Scale else Vector3.one * (given.Scale or 1)
	local made = piece("Mesh", x, y, z, info.Size * scale, color or WHITE, given)
	made.Mesh = name
	made.At = made.At * CFrame.new(info.Offset * scale)
	return made
end
DeepModels.Mesh = mesh
-- The sculptures that the shared things here and the camp are drawn with
DeepModels.Meshes = {
	"CampAnvil",
	"CampHammer",
	"CampHearth",
	"CampChest",
	"CampStair",
	"CampBoard",
	"CampFirePit",
	"CampTent",
	"CampLantern",
	"CampSack",
	"CampFolkBody",
	"CampFolkHead",
	"CampCap",
	"CampHelmet",
	"CampPot",
	"CampCart",
	"DeepVeinRock",
	"DeepOreLump",
	"DeepCrystal",
	"DeepLiftFrame",
	"DeepLiftDeck",
	"DeepGnawBody",
	"DeepGnawHead",
	"DeepGnawJaw",
	"DeepSpitStem",
	"DeepSpitCap",
	"DeepGrumbleBody",
	"DeepGrumbleHead",
} :: { string }

DeepModels.Box = box
DeepModels.Egg = egg
DeepModels.Drum = drum
DeepModels.Piece = piece
DeepModels.Turn = rad

-- Veins -------------------------------------------------------------------------------------------------------------

local function veinPlain(kind: string, rock: Color3, variant: number, quality: Quality): { Piece }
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

-- Turned so that what was sculpted upright grows along `out`, spun around itself by `spin`.
local function along(out: Vector3, spin: number): CFrame
	return CFrame.lookAt(Vector3.zero, out) * CFrame.Angles(-math.pi / 2, spin, 0)
end

-- Where things grow on the sculpted heap (DeepVeinRock, 10 wide): a place on its face, and the way out of it.
local SPOTS: { { At: Vector3, Out: Vector3 } } = {
	{ At = Vector3.new(-1.8, 6.4, -2.35), Out = Vector3.new(-0.74, 0.25, -0.63) },
	{ At = Vector3.new(2.3, 3.6, -3.28), Out = Vector3.new(0.31, 0.62, -0.72) },
	{ At = Vector3.new(0.3, 8.6, -1.94), Out = Vector3.new(0.46, 0.7, -0.55) },
	{ At = Vector3.new(-2.6, 2.6, -2.86), Out = Vector3.new(-0.75, 0.24, -0.61) },
	{ At = Vector3.new(2.2, 5.6, -2.65), Out = Vector3.new(0.79, 0.49, -0.37) },
	{ At = Vector3.new(0.2, 2.6, -3.73), Out = Vector3.new(-0.08, 0.13, -0.99) },
}
local LUMPS = { 1, 0.82, 0.9, 1.1, 0.75, 0.86 } -- how large each is
local GEMS = { 3, 1, 5, 2 } -- the spots crystals grow from, the largest first

-- A heap of rock against the wall behind it with something glittering in it. `variant` 0..3 so that not all look alike.
function DeepModels.Vein(kind: string, rock: Color3, variant: number, quality: Quality): { Piece }
	if not MeshKit.Has("DeepVeinRock") then
		return veinPlain(kind, rock, variant, quality)
	end
	local config = DeepConfig.Veins[kind]
	local s = config.Size
	local color, neon = config.Color, config.Neon
	-- Two heaps of four are a little narrower and higher
	local slim = if variant >= 2 then 0.93 else 1
	local size = Vector3.new(slim, 2 - slim, 1) * s * 0.09
	local list = { mesh("DeepVeinRock", 0, 0, 0, shade(rock, 0.2), { Scale = size }) }
	if kind == "Gems" or kind == "Geode" then
		-- Crystals that grow out of it; where they glow, a splinter of light stands among them
		local count = if quality == "Low" then 1 elseif quality == "High" then 3 else 2
		for index = 1, count do
			local spot = SPOTS[GEMS[index + variant % 2]]
			local out = (spot.Out + Vector3.new(0, 0.9 - index * 0.2, 0)).Unit
			local large = s * (0.086 - index * 0.018)
			local at = spot.At * size - out * large * 0.5
			table.insert(
				list,
				mesh("DeepCrystal", at.X, at.Y, at.Z, shade(color, 0.12), {
					Scale = large,
					Turn = along(out, index * 2.1 + variant),
					Role = "Glint",
				})
			)
			if neon then
				local lean = (out + Vector3.new(if index % 2 == 0 then 0.5 else -0.5, 0, -0.2)).Unit
				local middle = at + lean * large * 2.4
				table.insert(
					list,
					egg(middle.X, middle.Y, middle.Z, large * 0.75, large * 5, large * 0.75, color, {
						Neon = true,
						Turn = along(lean, 0),
						Role = "Glint",
					})
				)
			end
		end
		return list
	end
	-- Lumps in its face; where they glow, a bright nugget sits on every other one
	local count = if quality == "Low" then 2 elseif quality == "High" then 5 else 4
	for index = 1, count do
		local spot = SPOTS[(index + variant - 1) % #SPOTS + 1]
		local large = s * 0.082 * LUMPS[index]
		local at = spot.At * size - spot.Out * large * 0.3
		local turn = along(spot.Out, index * 1.9 + variant)
		table.insert(
			list,
			mesh("DeepOreLump", at.X, at.Y, at.Z, if neon then shade(color, -0.12) else color, {
				Scale = large,
				Turn = turn,
				Role = "Glint",
			})
		)
		if neon and index % 2 == 1 then
			local bright = at + turn * Vector3.new(-0.6, 1.85, 0.5) * large
			table.insert(
				list,
				piece("Ball", bright.X, bright.Y, bright.Z, Vector3.one * large * 1.2, color, {
					Neon = true,
					Role = "Glint",
				})
			)
		end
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
			-s * 0.32,
			s * 0.045,
			length * s,
			s * 0.14,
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
	if MeshKit.Has("DeepVeinRock") then
		-- The foot of the heap, and what rolled off it
		return {
			mesh("DeepVeinRock", 0, 0, s * 0.1, shade(rock, -0.25), {
				Scale = Vector3.new(0.075, 0.022, 0.06) * s,
				Turn = rad(0, 20, 0),
			}),
			mesh("DeepOreLump", -s * 0.35, 0, -s * 0.15, shade(rock, 0.05), { Scale = s * 0.07, Turn = rad(0, 40, 0) }),
			mesh("DeepOreLump", s * 0.3, 0, -s * 0.22, shade(rock, -0.1), { Scale = s * 0.05, Turn = rad(0, 200, 0) }),
		}
	end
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

-- The cracked wall in front of a secret room, 32 wide. It is only just another wall, for whoever looks closely.
function DeepModels.Nook(rock: Color3, glow: Color3): { Piece }
	if MeshKit.Has("DeepVeinRock") and MeshKit.Has("CaveWall2") then
		-- A panel of the cave's rock, flatter than its neighbours, and the boulders that were heaped into the gap.
		-- Light from the other side finds its way between them.
		local function light(x: number, y: number, z: number, long: number, turn: number): Piece
			return box(x, y, z, 0.5, long, 0.6, glow, { Neon = true, Turn = rad(-5, 0, turn), Role = "Pulse" })
		end
		return {
			box(0, 42, 7, 38, 86, 12, shade(rock, -0.7), { Collide = true }),
			mesh("CaveWall2", 0, 0, 1, shade(rock, 0.14), { Scale = Vector3.new(38 / 48, 1, 0.3) }),
			mesh("DeepVeinRock", -7.5, 0, -2, shade(rock, 0.2), { Scale = Vector3.new(1.9, 2.1, 1) }),
			mesh("DeepVeinRock", 9, 0, -1.6, shade(rock, 0.12), {
				Scale = Vector3.new(1.6, 1.5, 0.9),
				Turn = rad(0, -8, 0),
			}),
			mesh("DeepVeinRock", 2, 13, -0.4, shade(rock, 0.16), {
				Scale = Vector3.new(1.7, 1.5, 0.8),
				Turn = rad(0, 6, -4),
			}),
			light(1.6, 7, -3.6, 10, 12),
			light(3.4, 14.6, -3, 5, -38),
		}
	end
	local line = shade(rock, -0.55)
	return {
		box(0, 42, 7, 38, 86, 12, shade(rock, -0.03), { Collide = true }),
		box(-7, 12, 0, 20, 22, 7, shade(rock, 0.1), { Turn = rad(-6, 8, 5) }),
		box(9, 9, 0, 17, 17, 7, shade(rock, 0.03), { Turn = rad(-8, -10, -6) }),
		box(1, 28, 0.4, 24, 15, 5, shade(rock, 0.07), { Turn = rad(5, 3, -4) }),
		box(-1, 15, -3.8, 1, 24, 0.7, line, { Turn = rad(-5, 0, 14) }),
		box(4, 24, -3.4, 0.9, 15, 0.7, line, { Turn = rad(0, 0, -36) }),
		box(-6, 7, -4, 0.9, 13, 0.7, line, { Turn = rad(-6, 0, -48) }),
		-- Light from the other side
		box(1, 13, -4, 0.4, 13, 0.6, glow, { Neon = true, Turn = rad(-5, 0, 10), Role = "Pulse" }),
	}
end

-- Mobs --------------------------------------------------------------------------------------------------------------

-- Where each role turns, in the model.
export type Mob = { Pieces: { Piece }, Pivots: { [string]: Vector3 } }

local function gnawlingPlain(): Mob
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

-- A ball of fur behind a jaw too large for it; one ear hangs, one tooth is chipped. The sculptures take its colour.
local function gnawling(): Mob
	if not MeshKit.Has("DeepGnawBody") then
		return gnawlingPlain()
	end
	local look = DeepConfig.Mobs.Gnawling
	local fur, glow = look.Color, look.Glow
	local dark = shade(fur, -0.35)
	local list = {
		mesh("DeepGnawBody", 0, 0, 0, shade(fur, 0.25)),
		-- Head and jaw are tinted paler than the fur, so that the teeth can be pale
		mesh("DeepGnawHead", 0, 0, 0, shade(fur, 0.5), { Role = "Head" }),
		mesh("DeepGnawJaw", 0, 0, 0, shade(fur, 0.5), { Role = "Jaw" }),
		egg(-1.6, 5.6, -4.8, 1.7, 1.5, 1.1, glow, { Neon = true, Role = "Head" }),
		egg(1.6, 5.6, -4.8, 1.7, 1.5, 1.1, glow, { Neon = true, Role = "Head" }),
	}
	for index, at in
		{ Vector3.new(-2.7, 0, -0.8), Vector3.new(2.7, 0, 3.6), Vector3.new(2.7, 0, -0.8), Vector3.new(-2.7, 0, 3.6) }
	do
		table.insert(
			list,
			mesh("DeepOreLump", at.X, 0, at.Z, dark, {
				Role = if index <= 2 then "LegA" else "LegB",
				Scale = Vector3.new(0.6, 0.85, 0.68),
			})
		)
	end
	return {
		Pieces = list,
		Pivots = {
			Head = Vector3.new(0, 4.4, -1),
			Jaw = Vector3.new(0, 3.2, -1.4),
			LegA = Vector3.new(0, 2.6, 1.4),
			LegB = Vector3.new(0, 2.6, 1.4),
		},
	}
end

local function spitcapPlain(): Mob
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

-- A sulking toadstool: puffed cheeks under a lopsided cap, craters that glow, and the spout it aims with.
local function spitcap(): Mob
	if not MeshKit.Has("DeepSpitCap") then
		return spitcapPlain()
	end
	local look = DeepConfig.Mobs.Spitcap
	local cap, glow = look.Color, look.Glow
	local eye = Color3.fromRGB(40, 24, 34)
	local list = {
		mesh("DeepSpitStem", 0, 0, 0, Color3.fromRGB(240, 222, 196)),
		piece("Ball", -1.3, 5.25, -2.3, Vector3.one * 1.4, eye),
		piece("Ball", 1.2, 5.15, -2.35, Vector3.one * 1.1, eye),
		mesh("DeepSpitCap", 0, 0, 0, cap, { Role = "Head" }),
		egg(0, 13.5, -3.3, 2.5, 1, 2.5, glow, { Role = "Head", Neon = true, Turn = rad(-24, 0, 0) }),
		-- What glows in its craters
		piece("Ball", -4.74, 10.82, -3.42, Vector3.one * 1.9, glow, { Neon = true, Role = "Head" }),
		piece("Ball", 4.97, 9.84, -2.54, Vector3.one * 1.55, glow, { Neon = true, Role = "Head" }),
		piece("Ball", 1.87, 11.67, 4.4, Vector3.one * 2, glow, { Neon = true, Role = "Head" }),
		piece("Ball", -3.42, 10.88, 3.85, Vector3.one * 1.25, glow, { Neon = true, Role = "Head" }),
	}
	return { Pieces = list, Pivots = { Head = Vector3.new(0, 6.6, 0) } }
end

local function lurkstonePlain(rock: Color3): Mob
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

-- The heap of a vein, got up: two of them back to back on legs, with fists of boulders.
local function lurkstone(rock: Color3): Mob
	if not MeshKit.Has("DeepVeinRock") then
		return lurkstonePlain(rock)
	end
	local look = DeepConfig.Mobs.Lurkstone
	local ore, glow = DeepConfig.Veins.Ore.Color, look.Glow
	local dark = shade(rock, -0.3)
	local size = Vector3.new(1.05, 0.95, 0.6)
	local list = {
		mesh("DeepVeinRock", 0, 2.6, -2.5, shade(rock, 0.2), { Scale = size }),
		mesh("DeepVeinRock", 0, 2.6, 3, shade(rock, 0.08), { Scale = size, Turn = rad(0, 180, 0) }),
		egg(-2, 8, -4.6, 2.8, 1.4, 1.8, glow, { Neon = true, Turn = rad(0, 0, -16) }),
		egg(2, 8, -4.3, 2.4, 1.2, 1.8, glow, { Neon = true, Turn = rad(0, 0, 16) }),
		egg(0.2, 4.7, -4.6, 5, 1.2, 1.6, Color3.fromRGB(50, 20, 18), { Turn = rad(0, 0, -4) }),
	}
	for index, spot in { SPOTS[1], SPOTS[3], SPOTS[5] } do
		local at = Vector3.new(0, 2.6, -2.5) + spot.At * size - spot.Out * 0.3
		table.insert(
			list,
			mesh(
				"DeepOreLump",
				at.X,
				at.Y,
				at.Z,
				ore,
				{ Scale = 1.1 - index * 0.12, Turn = along(spot.Out, index * 1.9) }
			)
		)
	end
	for side = -1, 1, 2 do
		local arm = if side < 0 then "ArmL" else "ArmR"
		table.insert(
			list,
			mesh("DeepOreLump", side * 7.3, 0.8, -1.6, dark, {
				Role = arm,
				Scale = Vector3.new(1.05, 1.7, 1.05),
				Turn = rad(0, 90 - side * 90, 0),
			})
		)
		table.insert(
			list,
			mesh("DeepOreLump", side * 6.9, 4.9, -1.2, shade(rock, -0.18), {
				Role = arm,
				Scale = Vector3.new(0.85, 1.6, 0.85),
				Turn = rad(0, side * 70, 0),
			})
		)
		table.insert(
			list,
			mesh("DeepOreLump", side * 2.9, 0, 0.8, dark, {
				Role = if side < 0 then "LegA" else "LegB",
				Scale = Vector3.new(1, 1.25, 1.1),
			})
		)
	end
	return {
		Pieces = list,
		Pivots = {
			ArmL = Vector3.new(-6.4, 8.4, 0),
			ArmR = Vector3.new(6.4, 8.4, 0),
			LegA = Vector3.new(0, 3.4, 0.8),
			LegB = Vector3.new(0, 3.4, 0.8),
		},
	}
end

local function grumblehidePlain(): Mob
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

-- Bands of armour over a back like a boulder, with a glow between them; a brow across both eyes, tusks, and horns
-- of which one broke off long ago.
local function grumblehide(): Mob
	if not MeshKit.Has("DeepGrumbleBody") then
		return grumblehidePlain()
	end
	local look = DeepConfig.Mobs.Grumblehide
	local hide, dark, glow = look.Color, shade(look.Color, -0.35), look.Glow
	local list = {
		mesh("DeepGrumbleBody", 0, 0, 0, shade(hide, 0.4)),
		egg(0, 18.5, 0.6, 8, 1.6, 1.5, glow, { Neon = true }),
		egg(0, 17.9, 5.8, 8, 1.6, 1.5, glow, { Neon = true }),
		egg(0, 16.1, 10, 6, 1.4, 1.3, glow, { Neon = true }),
		mesh("DeepGrumbleHead", 0, 0, 0, shade(hide, 0.5), { Role = "Head" }),
		egg(-2.9, 10.3, -11.9, 2.6, 1.9, 1.4, glow, { Neon = true, Role = "Head", Turn = rad(0, 0, -10) }),
		egg(2.9, 10.3, -11.9, 2.4, 1.7, 1.4, glow, { Neon = true, Role = "Head", Turn = rad(0, 0, 10) }),
	}
	for index, at in
		{ Vector3.new(-6.4, 0, -3.4), Vector3.new(6, 0, 9.4), Vector3.new(6.4, 0, -3.4), Vector3.new(-6, 0, 9.4) }
	do
		table.insert(
			list,
			mesh("DeepOreLump", at.X, 0, at.Z, dark, {
				Role = if index <= 2 then "LegA" else "LegB",
				Scale = Vector3.new(1.7, 2.9, 1.75),
			})
		)
	end
	return {
		Pieces = list,
		Pivots = { Head = Vector3.new(0, 11, -3), LegA = Vector3.new(0, 7.4, 3), LegB = Vector3.new(0, 7.4, 3) },
	}
end

-- A lurkstone that waits: a vein like any other, but for two eyes that open for a moment now and then.
local function hidden(rock: Color3): Mob
	local list = DeepModels.Vein("Ore", rock, 0, "Medium")
	local glow = DeepConfig.Mobs.Lurkstone.Glow
	if MeshKit.Has("DeepVeinRock") then
		-- In the face of the sculpted heap
		table.insert(list, egg(-1.7, 5.5, -3.7, 1.5, 0.8, 1.2, glow, { Neon = true, Role = "Eye", Clear = 1 }))
		table.insert(list, egg(0.9, 5.9, -4, 1.5, 0.8, 1.2, glow, { Neon = true, Role = "Eye", Clear = 1 }))
		return { Pieces = list, Pivots = {} }
	end
	table.insert(list, box(-1.7, 5.5, -4.7, 1.3, 0.7, 0.6, glow, { Neon = true, Role = "Eye", Clear = 1 }))
	table.insert(list, box(0.9, 5.9, -4.8, 1.3, 0.7, 0.6, glow, { Neon = true, Role = "Eye", Clear = 1 }))
	return { Pieces = list, Pivots = {} }
end

-- The mobs that all levels share; those of one level are in Areas. `kind` as in DeepConfig.Mobs, or "Hidden" for a lurkstone that pretends.
function DeepModels.Mob(kind: string, rock: Color3): Mob
	if kind == "Gnawling" then
		return gnawling()
	elseif kind == "Spitcap" then
		return spitcap()
	elseif kind == "Lurkstone" then
		return lurkstone(rock)
	elseif kind == "Hidden" then
		return hidden(rock)
	end
	return grumblehide()
end

-- Places ------------------------------------------------------------------------------------------------------------

local WOOD, IRON, LAMP = Color3.fromRGB(142, 98, 60), Color3.fromRGB(96, 102, 116), Color3.fromRGB(255, 206, 120)

local function liftPlain(radius: number, top: number, shaft: boolean, quality: Quality): { Piece }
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
		-- The bars over it while its guardian keeps it shut
		for index = -2, 2 do
			table.insert(list, box(index * 3.6, 1.3, -22, 1.2, 1.2, 19, IRON, { Role = "Bars" }))
		end
		table.insert(list, box(0, 2, -22, 19, 1, 2.4, shade(IRON, -0.2), { Role = "Bars" }))
		-- An arrow that points down into it
		table.insert(list, box(0, 17, -22, 2.4, 7, 1.4, cold, { Neon = true, Role = "Arrow" }))
		table.insert(list, box(-2, 13, -22, 2.4, 7, 1.4, cold, { Neon = true, Role = "Arrow", Turn = rad(0, 0, 45) }))
		table.insert(list, box(2, 13, -22, 2.4, 7, 1.4, cold, { Neon = true, Role = "Arrow", Turn = rad(0, 0, -45) }))
	end
	return list
end

-- A platform of planks under a timber frame and its wheel, in a ring of small lamps. `shaft`: with a way further
-- down beside it, in a kerb of cobbles.
function DeepModels.Lift(radius: number, top: number, shaft: boolean, quality: Quality): { Piece }
	if not MeshKit.Has("DeepLiftFrame") then
		return liftPlain(radius, top, shaft, quality)
	end
	local list = {
		mesh("DeepLiftDeck", 0, 0, 0),
		mesh("DeepLiftFrame", 0, 0, 0),
		-- The rope runs up from the wheel into the dark
		drum(-4.3, (top + 40) / 2, 0, 0.36, top - 40, Color3.fromRGB(196, 168, 120)),
		piece("Ball", -11, 29, -3, Vector3.one * 3.4, LAMP, { Neon = true, Role = "Light" }),
		piece("Ball", 11, 29, -3, Vector3.one * 3.4, LAMP, { Neon = true, Role = "Light" }),
	}
	local lamps = if quality == "Low" then 0 else 8
	for index = 1, lamps do
		local angle = index / lamps * math.pi * 2
		local x, z = math.cos(angle) * radius, math.sin(angle) * radius
		table.insert(list, egg(x, 0.7, z, 2.4, 1.6, 2.4, LAMP, { Neon = true, Role = "Light" }))
	end
	if shaft then
		local cold, stone = Color3.fromRGB(120, 210, 255), Color3.fromRGB(118, 114, 108)
		table.insert(list, drum(0, 0.3, -22, 8.6, 0.5, Color3.fromRGB(8, 8, 14)))
		for index = 1, 9 do
			local angle = index / 9 * math.pi * 2
			table.insert(
				list,
				mesh(
					"DeepOreLump",
					math.cos(angle) * 9,
					0,
					-22 + math.sin(angle) * 9,
					shade(stone, (index % 3 - 1) * 0.12),
					{
						Scale = Vector3.new(1.6, 0.9 + index % 2 * 0.25, 1.35),
						Turn = CFrame.Angles(0, math.pi / 2 - angle + index * 0.4, 0),
					}
				)
			)
		end
		-- The bars over it while its guardian keeps it shut: round iron, as long as the hole is wide
		for index = -2, 2 do
			local x = index * 3.4
			local long = 2 * math.sqrt(8.8 * 8.8 - x * x)
			table.insert(
				list,
				piece(
					"Cylinder",
					x,
					1.6,
					-22,
					Vector3.new(long, 1.2, 1.2),
					IRON,
					{ Role = "Bars", Turn = rad(0, 90, 0) }
				)
			)
		end
		table.insert(
			list,
			piece("Cylinder", 0, 2.5, -22, Vector3.new(17.6, 1.4, 1.4), shade(IRON, -0.2), { Role = "Bars" })
		)
		-- An arrow that points down into it
		table.insert(list, box(0, 17, -22, 2.4, 7, 1.4, cold, { Neon = true, Role = "Arrow" }))
		table.insert(list, box(-2, 13, -22, 2.4, 7, 1.4, cold, { Neon = true, Role = "Arrow", Turn = rad(0, 0, 45) }))
		table.insert(list, box(2, 13, -22, 2.4, 7, 1.4, cold, { Neon = true, Role = "Arrow", Turn = rad(0, 0, -45) }))
	end
	return list
end

local function anvilPlain(): { Piece }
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

-- An anvil on a stump, the hammer leaning on it, and the hearth of fitted stones behind.
function DeepModels.Anvil(): { Piece }
	if not MeshKit.Has("CampAnvil") then
		return anvilPlain()
	end
	local fire = Color3.fromRGB(255, 140, 60)
	return {
		-- What stops a golem is plain and unseen
		drum(0, 3, 0, 7, 6, WOOD, { Collide = true, Clear = 1 }),
		box(0, 9, 19, 26, 18, 9, WOOD, { Collide = true, Clear = 1, Turn = rad(-3, 0, 0) }),
		mesh("CampAnvil", 0, 0, 0),
		box(2.6, 13.2, 0.2, 4.6, 0.7, 1.5, fire, { Neon = true, Role = "Fire", Turn = rad(0, 14, 0) }),
		mesh("CampHammer", 15, 0, -1.6, nil, { Turn = rad(0, 12, 32) }),
		mesh("CampHearth", 0, 0, 0),
		egg(0, 4.6, 15.6, 9.6, 7, 4, fire, { Neon = true, Role = "Fire" }),
		egg(0.8, 4, 14.9, 5.4, 4, 3, Color3.fromRGB(255, 220, 120), { Neon = true, Role = "Fire" }),
	}
end

local function chestPlain(): { Piece }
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

-- Open, its lid thrown back, heaped with coins.
function DeepModels.Chest(): { Piece }
	if not MeshKit.Has("CampChest") then
		return chestPlain()
	end
	local list = {
		box(0, 4.8, 0, 20, 9.6, 12, WOOD, { Collide = true, Clear = 1 }),
		mesh("CampChest", 0, 0, 0),
	}
	local gems = { DeepConfig.Veins.Gems.Color, DeepConfig.Veins.Geode.Color, DeepConfig.Veins.RichOre.Color }
	for index, color in gems do
		table.insert(
			list,
			box(
				index * 4.6 - 8.4,
				11.6,
				-1.4 + index % 2 * 2,
				2,
				2.8,
				2,
				color,
				{ Neon = true, Turn = rad(30, 40 * index, 20) }
			)
		)
	end
	return list
end

local function stairPlain(): { Piece }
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

-- The way home: worn steps up into daylight, under an arch of big stones.
function DeepModels.Stair(): { Piece }
	if not MeshKit.Has("CampStair") then
		return stairPlain()
	end
	return {
		box(0, 21, 28, 28, 42, 2, Color3.fromRGB(214, 240, 255), { Neon = true }),
		mesh("CampStair", 0, 0, 0),
		piece("Ball", -15, 24, -7, Vector3.one * 3.6, LAMP, { Neon = true }),
		piece("Ball", 15, 24, -7, Vector3.one * 3.6, LAMP, { Neon = true }),
	}
end

local function boardPlain(): { Piece }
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

-- The levels, drawn on a hide in a frame: what is deeper hangs lower.
function DeepModels.Board(): { Piece }
	if not MeshKit.Has("CampBoard") then
		return boardPlain()
	end
	local list = {
		mesh("CampBoard", 0, 0, 0),
		box(0, 14.6, -0.5, 0.7, 20, 0.5, shade(WOOD, -0.3)),
	}
	for index, level in DeepConfig.Levels do
		local side = if index % 2 == 0 then 1 else -1
		table.insert(list, egg(side * 5, 27.4 - index * 4.3, -0.7, 9, 3.6, 1.2, shade(level.Rock, 0.1)))
		table.insert(list, egg(side * 5, 27.4 - index * 4.3, -1.3, 3, 1.8, 0.8, level.Glow, { Neon = true }))
	end
	return list
end

local function lanternPlain(): { Piece }
	return {
		drum(0, 8, 0, 0.8, 16, WOOD),
		box(2, 15.4, 0, 5, 0.9, 0.9, WOOD),
		piece("Ball", 4, 12.8, 0, Vector3.one * 3.4, LAMP, { Neon = true, Role = "Light" }),
	}
end

-- A crooked post among stones; the light hangs from its arm.
function DeepModels.Lantern(): { Piece }
	if not MeshKit.Has("CampLantern") then
		return lanternPlain()
	end
	return {
		mesh("CampLantern", 0, 0, 0),
		piece("Ball", 4, 12.8, 0, Vector3.one * 3.2, LAMP, { Neon = true, Role = "Light" }),
	}
end

local function tentPlain(color: Color3): { Piece }
	return {
		piece("Wedge", -2.6, 3, 0, Vector3.new(9, 6, 5.2), color, { Turn = rad(0, 90, 0) }),
		piece("Wedge", 2.6, 3, 0, Vector3.new(9, 6, 5.2), shade(color, -0.15), { Turn = rad(0, -90, 0) }),
		box(0, 1.8, -4.4, 2.4, 3.6, 0.6, LAMP, { Neon = true }),
	}
end

-- A tent for somebody small: sagging canvas over crossed poles, and a light inside.
function DeepModels.Tent(color: Color3): { Piece }
	if not MeshKit.Has("CampTent") then
		return tentPlain(color)
	end
	return {
		mesh("CampTent", 0, 0, 0, color),
		egg(0, 1.5, -2.6, 2.2, 2.6, 1.6, LAMP, { Neon = true }),
	}
end

local function firePlain(): { Piece }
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

-- Logs leaning together in a ring of stones.
function DeepModels.Fire(): { Piece }
	if not MeshKit.Has("CampFirePit") then
		return firePlain()
	end
	return {
		mesh("CampFirePit", 0, 0, 0),
		egg(0, 4.2, 0, 4.4, 6.8, 4.4, Color3.fromRGB(255, 140, 60), { Neon = true, Role = "Fire" }),
		egg(0.3, 3.4, -0.2, 2.6, 4.6, 2.6, Color3.fromRGB(255, 226, 130), { Neon = true, Role = "Fire" }),
	}
end

local function stashPlain(): { Piece }
	local bag, glow = Color3.fromRGB(190, 134, 78), Color3.fromRGB(255, 220, 110)
	return {
		drum(0, 0.2, 0, 8, 0.3, glow, { Neon = true, Clear = 0.6 }),
		egg(0, 3.4, 0, 8, 7, 7.4, bag),
		egg(0, 7, 0, 3.4, 2.6, 3.4, shade(bag, -0.25)),
		box(0, 6.1, 0, 3.8, 0.8, 3.8, glow, { Neon = true }),
		drum(0, 24, 0, 1.2, 34, glow, { Neon = true, Clear = 0.7, Role = "Beam" }),
	}
end

-- Somebody's bag, left behind: a slumped sack whose rope glows, under a beam to find it by.
function DeepModels.Stash(): { Piece }
	if not MeshKit.Has("CampSack") then
		return stashPlain()
	end
	local bag, glow = Color3.fromRGB(214, 160, 100), Color3.fromRGB(255, 220, 110)
	return {
		mesh("CampSack", 0, 0, 0, bag),
		drum(0.75, 6.75, 0.1, 1.6, 0.5, glow, { Neon = true }),
		piece("Ball", -4.6, 0.5, -2.4, Vector3.one * 1, glow, { Neon = true }),
		piece("Ball", 4.2, 0.4, -3, Vector3.one * 0.8, glow, { Neon = true }),
		drum(0, 24, 0, 1.2, 34, glow, { Neon = true, Clear = 0.7, Role = "Beam" }),
	}
end

return table.freeze(DeepModels)
