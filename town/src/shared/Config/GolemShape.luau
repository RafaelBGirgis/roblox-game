--!strict
-- The stones a golem is made of (Shared/Golem puts them together), and the R15 skeleton they hang on.
--
-- All lengths are body units on an unscaled R15 body in standard proportions. `At` is measured from the centre of the
-- part named in `On`; X is the golem's right, -Z his front. `Pair` stones are written for the right side and mirrored.
--
-- What every stone must keep clear of (tests/preview/golem_smoke.luau checks it in every pose):
--   * the chest room of DistrictConfig.Chest: UpperTorso X +-0.92, Y -1.1 .. 0.76, Z -0.95 .. 0.33
--   * the ground of the shoulders, 1.08 above UpperTorso, also while an arm swings: around the shoulder joint nothing
--     reaches further than 0.47
--   * the back's top shelf: above UpperTorso Y 0.28 nothing behind Z 0.5; below it, at most 0.62 (inside its earth)
--   * the top of the head, 0.6 above its centre
--   * a thigh that is lifted to sit must not rise into the lowest floor, so its front stays behind Z -0.05, and the
--     thick shin begins one unit below the hip
export type Paint = "Stone" | "Dark" | "Accent" | "Glow" | "Spot" | "Hollow" | "Pale" | "Glint"

export type Stone = {
	On: string, -- an R15 part, or the Name of an earlier stone
	Paint: Paint,
	At: Vector3,
	Size: Vector3,
	Turn: Vector3, -- degrees, turned X, then Y, then Z
	Shape: "Block" | "Cylinder" | "Ball" | "Blob" | "Wedge", -- a cylinder lies along X; a blob is a ball of any size
	Pair: boolean,
	Name: string?, -- pairs get "Left" or "Right" behind it
	Rough: boolean, -- may be turned a little by the seed
	Chance: number, -- how likely a golem has it
	Pick: number?, -- every golem has the stones of one of his kind's PICKS sets
	Shade: number, -- lighter (above 0) or darker
}

export type Joint = {
	Part: string,
	Parent: string, -- "Root" is the HumanoidRootPart
	Name: string, -- of the joint in the R15 rig
	C0: Vector3, -- the joint, from the parent's centre
	C1: Vector3, -- the joint, from the part's own centre
	Size: Vector3,
}

local v = Vector3.new

local function stone(on: string, paint: Paint, at: Vector3, size: Vector3, more: { [string]: any }?): Stone
	local given: { [string]: any } = more or {}
	return {
		On = on,
		Paint = paint,
		At = at,
		Size = size,
		Turn = given.Turn or Vector3.zero,
		Shape = given.Shape or "Block",
		Pair = given.Pair == true,
		Name = given.Name,
		Rough = given.Rough == true,
		Chance = given.Chance or 1,
		Pick = given.Pick,
		Shade = given.Shade or 0,
	}
end

local function joint(part: string, parent: string, name: string, c0: Vector3, c1: Vector3, size: Vector3): Joint
	return { Part = part, Parent = parent, Name = name, C0 = c0, C1 = c1, Size = size }
end

-- Roblox's own block body
local JOINTS: { Joint } = {
	joint("LowerTorso", "Root", "Root", v(0, -1, 0), v(0, -0.2, 0), v(2, 0.4, 1)),
	joint("UpperTorso", "LowerTorso", "Waist", v(0, 0.2, 0), v(0, -0.8, 0), v(2, 1.6, 1)),
	joint("Head", "UpperTorso", "Neck", v(0, 0.8, 0), v(0, -0.6, 0), v(1.2, 1.2, 1.2)),
}
for _, side in { { "Left", -1 }, { "Right", 1 } } do
	local name, x = side[1] :: string, side[2] :: number
	table.insert(
		JOINTS,
		joint(
			name .. "UpperArm",
			"UpperTorso",
			name .. "Shoulder",
			v(x, 0.563, 0),
			v(-x * 0.5, 0.394, 0),
			v(1, 1.169, 1)
		)
	)
	table.insert(
		JOINTS,
		joint(name .. "LowerArm", name .. "UpperArm", name .. "Elbow", v(0, -0.334, 0), v(0, 0.259, 0), v(1, 1.052, 1))
	)
	table.insert(
		JOINTS,
		joint(name .. "Hand", name .. "LowerArm", name .. "Wrist", v(0, -0.501, 0), v(0, 0.125, 0), v(1, 0.3, 1))
	)
	table.insert(
		JOINTS,
		joint(name .. "UpperLeg", "LowerTorso", name .. "Hip", v(x * 0.5, -0.2, 0), v(0, 0.421, 0), v(1, 1.217, 1))
	)
	table.insert(
		JOINTS,
		joint(name .. "LowerLeg", name .. "UpperLeg", name .. "Knee", v(0, -0.401, 0), v(0, 0.379, 0), v(1, 1.193, 1))
	)
	table.insert(
		JOINTS,
		joint(name .. "Foot", name .. "LowerLeg", name .. "Ankle", v(0, -0.547, 0), v(0, 0.102, 0), v(1, 0.3, 1))
	)
end

local UPRIGHT = v(0, 0, 90) -- stands a cylinder up
local FORWARD = v(0, 90, 0) -- points a cylinder's flat end forwards

local function list(...: { Stone }): { Stone }
	local all: { Stone } = {}
	for _, group in { ... } do
		for _, one in group do
			table.insert(all, one)
		end
	end
	return all
end

-- One stone on another, each turned its own way. `at` is the middle of the pile.
local function pile(on: string, at: Vector3, size: Vector3, name: string): { Stone }
	local high, low = size.Y * 0.56, size.Y * 0.52
	return {
		stone(on, "Stone", at + v(0, size.Y / 2 - high / 2, 0), v(size.X, high, size.Z), {
			Name = name,
			Pair = true,
			Rough = true,
			Turn = v(3, 5, -3),
			Shade = 0.05,
		}),
		stone(on, "Stone", at - v(0, size.Y / 2 - low / 2, 0), v(size.X * 0.88, low, size.Z * 0.9), {
			Pair = true,
			Rough = true,
			Turn = v(-3, -9, 2),
			Shade = -0.1,
		}),
	}
end

-- A shoulder without corners that could rise into the town when the arm swings
local function shoulder(paint: Paint): { Stone }
	return {
		stone("RightUpperArm", paint, v(0.14, 0.394, 0), v(0.84, 0.65, 0.65), { Name = "Shoulder", Pair = true }),
		stone(
			"RightUpperArm",
			paint,
			v(0.13, 0.394, 0),
			v(0.74, 0.65, 0.65),
			{ Pair = true, Turn = v(45, 0, 0), Shade = 0.05 }
		),
	}
end

-- The hollow chest, its doors and the heart: the same for every golem. The doors are only there when they are shut: they
-- grow over the opening from its rim, and draw back into it (Golem.SetDoors).
local CHEST: { Stone } = {
	stone("UpperTorso", "Dark", v(0, -0.15, 0.415), v(2.1, 1.96, 0.17), { Name = "Back" }),
	stone("UpperTorso", "Dark", v(1.01, -0.16, -0.22), v(0.18, 1.96, 1.46), { Name = "Wall", Pair = true }),
	stone("UpperTorso", "Dark", v(0, 0.84, -0.24), v(2.2, 0.16, 1.48), { Name = "Roof" }),
	stone("UpperTorso", "Dark", v(0, -1.15, -0.24), v(2.12, 0.1, 1.48), { Name = "Floor" }),
	stone("UpperTorso", "Dark", v(0.515, -0.16, -1.04), v(1, 1.86, 0.12), { Name = "ChestDoor", Pair = true }),
	stone("UpperTorso", "Glow", v(0, 0.36, -0.05), v(0.23, 0.23, 0.23), { Name = "Heart", Turn = v(45, 0, 35.3) }),
}

-- The opening: stone broken away in lumps, no two alike. It stays outside the room, or just in front of it
local function shard(at: Vector3, size: Vector3, turn: Vector3, shade: number): Stone
	return stone("UpperTorso", "Stone", at, size, { Name = "Rim", Turn = turn, Shade = shade, Rough = true })
end
local RIM: { Stone } = {
	shard(v(-0.82, 0.74, -1.11), v(0.56, 0.34, 0.2), v(6, 4, 33), -0.05),
	shard(v(0.86, 0.68, -1.12), v(0.62, 0.3, 0.2), v(4, -5, -42), 0.02),
	shard(v(1.03, 0.24, -1.07), v(0.26, 0.66, 0.22), v(3, -8, -6), -0.09),
	shard(v(-1.05, 0.2, -1.08), v(0.28, 0.76, 0.22), v(-3, 9, 4), 0.03),
	shard(v(1.04, -0.46, -1.09), v(0.3, 0.72, 0.24), v(-4, -10, 7), 0.05),
	shard(v(-1.03, -0.56, -1.07), v(0.26, 0.6, 0.22), v(4, 8, -9), -0.08),
	shard(v(0.84, -1.08, -1.13), v(0.6, 0.36, 0.24), v(-5, -6, 28), -0.04),
	shard(v(-0.8, -1.1, -1.12), v(0.52, 0.4, 0.24), v(-6, 7, -35), 0.05),
	shard(v(-0.24, -1.24, -1.15), v(0.74, 0.24, 0.26), v(-6, 3, 5), -0.02),
	shard(v(0.38, -1.25, -1.14), v(0.62, 0.22, 0.24), v(-5, -4, -6), 0.06),
}

-- What is mostly out of sight, but holds the big stones together
local CORE: { Stone } = {
	stone("UpperTorso", "Dark", v(0, -1.27, -0.6), v(1.84, 0.24, 0.92), { Name = "Belly" }),
	stone("LowerTorso", "Dark", v(0, -0.33, 0.12), v(1.72, 0.3, 0.86), { Name = "Hips" }),
	stone("RightUpperLeg", "Dark", v(0.04, -0.24, 0.22), v(0.84, 1.14, 0.54), { Name = "Thigh", Pair = true }),
	stone("RightUpperArm", "Dark", v(0.2, -0.06, 0), v(0.74, 0.65, 0.652), { Name = "Arm", Pair = true }),
	-- The back, until terraces grow over it
	stone("UpperTorso", "Stone", v(-0.16, -0.1, 0.5), v(1.72, 0.7, 0.22), { Name = "Hump", Turn = v(0, 0, 4) }),
	stone(
		"UpperTorso",
		"Stone",
		v(0.12, -0.78, 0.5),
		v(1.78, 0.62, 0.22),
		{ Name = "Hump", Turn = v(0, 0, -3), Shade = -0.08 }
	),
}

local FACE: { Stone } = {
	stone(
		"Head",
		"Hollow",
		v(0.29, 0.06, -0.6),
		v(0.08, 0.42, 0.42),
		{ Pair = true, Shape = "Cylinder", Turn = FORWARD }
	),
	stone(
		"Head",
		"Glow",
		v(0.28, 0.05, -0.62),
		v(0.08, 0.31, 0.31),
		{ Name = "Eye", Pair = true, Shape = "Cylinder", Turn = FORWARD }
	),
	stone("Head", "Dark", v(0.29, 0.275, -0.66), v(0.42, 0.07, 0.1), { Name = "Lid", Pair = true, Shade = 0.12 }),
	stone(
		"Head",
		"Glint",
		v(0.22, 0.12, -0.655),
		v(0.04, 0.09, 0.09),
		{ Name = "Glint", Pair = true, Shape = "Cylinder", Turn = FORWARD }
	),
	stone("Head", "Hollow", v(0, -0.29, -0.68), v(0.3, 0.06, 0.05), { Name = "Mouth" }),
	stone("Head", "Hollow", v(0.2, -0.255, -0.68), v(0.17, 0.06, 0.05), { Pair = true, Turn = v(0, 0, 32) }),
}

local GolemShape = {
	Joints = JOINTS,
	RootHeight = 3, -- soles to the middle of the HumanoidRootPart
	-- For bodies with one part per limb (rivals): that part stands for these three
	Limbs = {
		Arm = { "UpperArm", "LowerArm", "Hand" },
		Leg = { "UpperLeg", "LowerLeg", "Foot" },
	} :: { [string]: { string } },
	-- Where the stones of an open door wait, beside the opening (the right one's, from UpperTorso's centre). One stone
	-- of each half stays there as a piece of the rim, the others are gone.
	Door = {
		High = v(0.62, 0.83, -1.12),
		Low = v(1.06, -0.86, -1.08),
		Size = v(0.34, 0.24, 0.2),
		Gone = v(1.04, 0, -1.04),
	},
	-- Open and closed eyelids (0 and 1 in Golem.SetLids): height of the middle on the head, and thickness
	Lid = { Open = v(0.29, 0.275, -0.66), Shut = v(0.29, 0.06, -0.66), Size = v(0.42, 0.07, 0.1), ShutHeight = 0.42 },
	-- How a seated golem holds himself, by R15 joint and in degrees, written for the right side: legs apart, so that one
	-- can see into the chest between the feet, and fists on the ground
	Sit = {
		Hip = v(88, -32, 0),
		Ankle = v(-35, 0, 0),
		Shoulder = v(-6, 0, 2),
		Elbow = v(8, 0, 0),
	} :: { [string]: Vector3 },
	-- How far limbs may swing, in degrees, whatever the animation asks for; see Golem.Limit
	ArmSwing = { Front = 80, Back = 60, Out = 3.5, In = 4, Twist = 8 },
	LegSwing = { Front = 80, Back = 40, Out = 30, In = 5, Twist = 20 },
	ForearmFront = 112, -- upper arm and elbow together
	Chest = CHEST,
	Rim = RIM,
	Core = CORE,
	Face = FACE,
	Picks = 3,
	Kinds = {} :: { [string]: { Stone } },
}

local KINDS = GolemShape.Kinds

-- A pile of big boulders, with moss where the rain stays
KINDS.Fieldstone = list(
	{
		-- 1: mushrooms on one arm; 2: a flower in the collar; 3: ivy on a door
		stone(
			"LeftLowerArm",
			"Pale",
			v(-0.62, 0.46, -0.2),
			v(0.26, 0.13, 0.13),
			{ Pick = 1, Shape = "Cylinder", Turn = UPRIGHT }
		),
		stone("LeftLowerArm", "Spot", v(-0.62, 0.6, -0.2), v(0.4, 0.22, 0.4), { Pick = 1, Shape = "Blob" }),
		stone("LeftLowerArm", "Spot", v(-0.4, 0.45, -0.38), v(0.24, 0.16, 0.24), { Pick = 1, Shape = "Blob" }),
		stone(
			"UpperTorso",
			"Pale",
			v(-0.56, 1.0, -1.2),
			v(0.06, 0.34, 0.34),
			{ Pick = 2, Shape = "Cylinder", Turn = v(0, 78, 0) }
		),
		stone("UpperTorso", "Spot", v(-0.56, 1.0, -1.24), v(0.13, 0.13, 0.13), { Pick = 2, Shape = "Ball" }),
		stone(
			"ChestDoorRight",
			"Accent",
			v(0.24, 0.5, -0.21),
			v(0.4, 0.62, 0.12),
			{ Pick = 3, Shape = "Blob", Turn = v(0, 0, 24) }
		),
		stone(
			"ChestDoorRight",
			"Accent",
			v(0.1, 0.06, -0.2),
			v(0.3, 0.6, 0.12),
			{ Pick = 3, Shape = "Blob", Turn = v(0, 0, -14), Shade = -0.12 }
		),
		stone("Head", "Stone", v(0, 0.12, 0.02), v(1.3, 0.6, 1.1), { Name = "Skull", Shade = -0.05 }),
		stone("Head", "Stone", v(0, 0.17, 0), v(1.08, 0.84, 1.16)),
		stone("Head", "Stone", v(0, -0.36, -0.03), v(1.42, 0.44, 1.24), { Name = "Jaw" }),
		stone(
			"Head",
			"Accent",
			v(0.3, 0.39, -0.64),
			v(0.5, 0.17, 0.24),
			{ Name = "Brow", Pair = true, Turn = v(0, 0, -9) }
		),
		stone("Head", "Dark", v(0, -0.11, -0.67), v(0.22, 0.19, 0.18), { Name = "Nose", Turn = v(14, 0, 0) }),
		stone("UpperTorso", "Stone", v(0, 0.9, -1.03), v(1.84, 0.22, 0.4), { Name = "Collar", Turn = v(6, 0, 0) }),
		stone("ChestDoorRight", "Stone", v(-0.02, 0.44, -0.12), v(0.98, 0.9, 0.2), { Pair = true, Turn = v(3, 0, 4) }),
		stone(
			"ChestDoorRight",
			"Stone",
			v(-0.04, -0.5, -0.1),
			v(0.86, 0.8, 0.18),
			{ Pair = true, Turn = v(-4, 0, -5), Shade = -0.08 }
		),
		stone(
			"ChestDoorRight",
			"Glow",
			v(-0.05, -0.035, -0.09),
			v(0.72, 0.05, 0.12),
			{ Pair = true, Turn = v(0, 0, 3) }
		),
		stone(
			"RightHand",
			"Stone",
			v(0.22, -0.16, -0.06),
			v(1.0, 0.62, 0.92),
			{ Name = "Fist", Pair = true, Turn = v(0, -7, 0) }
		),
		stone(
			"RightHand",
			"Dark",
			v(-0.16, -0.16, -0.5),
			v(0.3, 0.4, 0.3),
			{ Name = "Thumb", Pair = true, Turn = v(14, 0, 0) }
		),
		stone(
			"RightLowerArm",
			"Accent",
			v(0.44, 0.33, -0.04),
			v(0.86, 0.26, 1.02),
			{ Name = "Moss", Pair = true, Shape = "Blob", Turn = v(0, 0, -9) }
		),
		stone(
			"RightFoot",
			"Stone",
			v(0.08, 0.02, -0.16),
			v(1.14, 0.34, 1.34),
			{ Name = "Foot", Pair = true, Shade = -0.03 }
		),
		stone(
			"RightFoot",
			"Accent",
			v(0.2, 0.19, -0.5),
			v(0.6, 0.14, 0.5),
			{ Name = "Moss", Pair = true, Shape = "Blob", Chance = 0.7 }
		),
		stone("RightLowerLeg", "Accent", v(0.24, 0.1, -0.26), v(0.7, 0.2, 0.5), {
			Name = "Moss",
			Pair = true,
			Shape = "Blob",
			Turn = v(10, 0, -6),
		}),
		stone("UpperTorso", "Accent", v(0.56, 0.99, -1.05), v(0.66, 0.08, 0.42), { Name = "Moss", Turn = v(6, 0, 0) }),
		stone("UpperTorso", "Accent", v(0.62, 0.93, -1.235), v(0.46, 0.28, 0.1), { Name = "Moss", Shape = "Blob" }),
	},
	shoulder("Stone"),
	pile("RightLowerArm", v(0.24, -0.1, 0), v(1.14, 0.88, 1.08), "Forearm"),
	pile("RightLowerLeg", v(0.07, -0.26, 0), v(1.04, 0.78, 1.0), "Shin")
)

-- Thrown on a potter's wheel: everything is round, with painted bands and a thumbprint on the chest
KINDS.Clay = {
	stone(
		"Head",
		"Stone",
		v(0, 0.13, 0.02),
		v(0.82, 1.24, 1.24),
		{ Name = "Skull", Shape = "Cylinder", Turn = UPRIGHT }
	),
	stone(
		"Head",
		"Accent",
		v(0, 0.47, 0.02),
		v(0.16, 1.38, 1.38),
		{ Name = "Rim", Shape = "Cylinder", Turn = UPRIGHT }
	),
	stone(
		"Head",
		"Stone",
		v(0, -0.36, -0.01),
		v(0.44, 1.38, 1.38),
		{ Name = "Jaw", Shape = "Cylinder", Turn = UPRIGHT, Shade = -0.05 }
	),
	stone(
		"Head",
		"Dark",
		v(0.3, 0.345, -0.63),
		v(0.36, 0.09, 0.09),
		{ Name = "Brow", Pair = true, Shape = "Cylinder", Turn = v(0, 0, -7) }
	),
	-- Glazed: 1 the head, 2 the wrists, 3 the shins
	stone("Head", "Spot", v(0, 0.36, 0.02), v(0.07, 1.27, 1.27), { Pick = 1, Shape = "Cylinder", Turn = UPRIGHT }),
	stone(
		"RightLowerArm",
		"Spot",
		v(0.24, -0.1, 0),
		v(0.2, 1.11, 1.11),
		{ Pick = 2, Pair = true, Shape = "Cylinder", Turn = UPRIGHT }
	),
	stone(
		"RightLowerLeg",
		"Spot",
		v(0.08, -0.12, 0),
		v(0.16, 1.07, 1.07),
		{ Pick = 3, Pair = true, Shape = "Cylinder", Turn = UPRIGHT }
	),
	stone("Head", "Dark", v(0, -0.12, -0.66), v(0.24, 0.24, 0.24), { Name = "Nose", Shape = "Ball" }),
	stone(
		"Head",
		"Stone",
		v(0.66, -0.04, 0.04),
		v(0.14, 0.44, 0.44),
		{ Name = "Ear", Pair = true, Shape = "Cylinder", Shade = -0.1 }
	),
	stone("UpperTorso", "Accent", v(0, 0.9, -1.03), v(1.9, 0.26, 0.26), { Name = "Collar", Shape = "Cylinder" }),
	stone("ChestDoorRight", "Stone", v(-0.01, 0, -0.02), v(0.98, 1.84, 0.2), { Pair = true }),
	-- Somebody pressed a thumb into the clay, over the heart
	stone("ChestDoorLeft", "Accent", v(0.02, 0.36, -0.1), v(0.08, 0.7, 0.7), { Shape = "Cylinder", Turn = FORWARD }),
	stone("ChestDoorLeft", "Stone", v(0.02, 0.35, -0.12), v(0.08, 0.52, 0.52), { Shape = "Cylinder", Turn = FORWARD }),
	stone("ChestDoorLeft", "Accent", v(0.02, 0.34, -0.14), v(0.08, 0.34, 0.34), { Shape = "Cylinder", Turn = FORWARD }),
	stone("ChestDoorLeft", "Stone", v(0.02, 0.33, -0.16), v(0.08, 0.18, 0.18), { Shape = "Cylinder", Turn = FORWARD }),
	stone("ChestDoorRight", "Accent", v(-0.01, -0.36, -0.08), v(0.96, 0.13, 0.13), { Pair = true, Shape = "Cylinder" }),
	stone("ChestDoorRight", "Glow", v(-0.01, -0.47, -0.08), v(0.96, 0.05, 0.1), { Pair = true }),
	stone("ChestDoorRight", "Accent", v(-0.01, -0.58, -0.08), v(0.96, 0.13, 0.13), { Pair = true, Shape = "Cylinder" }),
	stone(
		"RightUpperArm",
		"Stone",
		v(0.14, 0.394, 0),
		v(0.94, 0.94, 0.94),
		{ Name = "Shoulder", Pair = true, Shape = "Ball" }
	),
	stone(
		"RightLowerArm",
		"Stone",
		v(0.24, -0.09, 0),
		v(0.86, 1.08, 1.08),
		{ Name = "Forearm", Pair = true, Shape = "Cylinder", Turn = UPRIGHT }
	),
	stone(
		"RightLowerArm",
		"Accent",
		v(0.24, 0.12, 0),
		v(0.14, 1.15, 1.15),
		{ Name = "Band", Pair = true, Shape = "Cylinder", Turn = UPRIGHT }
	),
	stone(
		"RightHand",
		"Stone",
		v(0.24, -0.12, -0.03),
		v(0.96, 0.96, 0.96),
		{ Name = "Fist", Pair = true, Shape = "Ball", Shade = -0.06 }
	),
	stone(
		"RightHand",
		"Stone",
		v(-0.12, -0.12, -0.42),
		v(0.36, 0.36, 0.36),
		{ Name = "Thumb", Pair = true, Shape = "Ball" }
	),
	stone(
		"RightLowerLeg",
		"Stone",
		v(0.08, -0.22, 0),
		v(0.84, 1.04, 1.04),
		{ Name = "Shin", Pair = true, Shape = "Cylinder", Turn = UPRIGHT }
	),
	stone(
		"RightLowerLeg",
		"Accent",
		v(0.08, 0.06, 0),
		v(0.13, 1.1, 1.1),
		{ Name = "Band", Pair = true, Shape = "Cylinder", Turn = UPRIGHT }
	),
	stone(
		"RightFoot",
		"Stone",
		v(0.08, 0.02, -0.12),
		v(0.34, 1.14, 1.14),
		{ Name = "Foot", Pair = true, Shape = "Cylinder", Turn = UPRIGHT, Shade = -0.06 }
	),
	stone("RightFoot", "Dark", v(0.08, 0, -0.52), v(0.8, 0.26, 0.4), { Name = "Toes", Pair = true, Shape = "Blob" }),
}

-- Thin plates laid on each other, no two quite straight, with snow on every ledge
local function plates(on: string, at: Vector3, size: Vector3, count: number, name: string): { Stone }
	local all = {}
	local thick = size.Y / count
	for i = 1, count do
		local wide = if i % 2 == 1 then 1 else 0.86
		table.insert(
			all,
			stone(
				on,
				if i % 2 == 1 then "Stone" else "Dark",
				at + v(0, size.Y / 2 - thick * (i - 0.5), 0),
				v(size.X * wide, thick * 1.02, size.Z * wide),
				{
					Name = if i == 1 then name else nil,
					Pair = on ~= "Head",
					Rough = true,
					Turn = v(if i % 2 == 1 then 2 else -3, if i % 2 == 1 then 6 else -10, if i % 2 == 1 then -4 else 3),
					Shade = if i % 2 == 1 then 0.03 * i else 0.12,
				}
			)
		)
	end
	return all
end

KINDS.Slate = list(
	{
		-- 1: icicles on the collar; 2: a vein of ice across a door; 3: ice on one arm
		stone(
			"UpperTorso",
			"Spot",
			v(0.62, 0.68, -1.27),
			v(0.1, 0.34, 0.1),
			{ Pick = 1, Pair = true, Turn = v(0, 45, 0) }
		),
		stone(
			"UpperTorso",
			"Spot",
			v(0.44, 0.72, -1.27),
			v(0.08, 0.22, 0.08),
			{ Pick = 1, Pair = true, Turn = v(0, 45, 0) }
		),
		stone("ChestDoorLeft", "Spot", v(0, 0.3, -0.16), v(0.14, 1.36, 0.16), { Pick = 2, Turn = v(0, 0, -28) }),
		stone("RightLowerArm", "Spot", v(0.72, 0.42, 0), v(0.26, 0.6, 0.26), { Pick = 3, Turn = v(12, 45, -24) }),
		stone("RightLowerArm", "Spot", v(0.62, 0.42, 0.28), v(0.18, 0.4, 0.18), { Pick = 3, Turn = v(30, 45, -6) }),
		stone("Head", "Stone", v(0, 0.13, 0.02), v(1.14, 0.8, 1.14), { Name = "Skull" }),
		stone(
			"Head",
			"Stone",
			v(0, 0.42, -0.06),
			v(1.5, 0.15, 1.36),
			{ Name = "Brow", Turn = v(5, 0, -3), Shade = -0.12 }
		),
		stone(
			"Head",
			"Stone",
			v(0, -0.27, -0.03),
			v(1.38, 0.24, 1.24),
			{ Name = "Jaw", Turn = v(0, 0, 2), Shade = 0.06 }
		),
		stone("Head", "Dark", v(0, -0.48, -0.03), v(1.26, 0.22, 1.18), { Turn = v(0, 0, -2), Shade = 0.1 }),
		stone("Head", "Dark", v(0, -0.08, -0.66), v(0.15, 0.32, 0.2), { Name = "Nose", Turn = v(16, 0, 0) }),
		stone("Head", "Accent", v(0.1, 0.51, 0.02), v(1.2, 0.12, 1.1), { Name = "Snow", Turn = v(3, 0, -3) }),
		stone("UpperTorso", "Stone", v(0, 0.87, -1.02), v(1.96, 0.14, 0.48), { Name = "Collar", Turn = v(4, 0, 2) }),
		stone("UpperTorso", "Accent", v(0, 0.96, -1.02), v(1.76, 0.12, 0.42), { Name = "Snow", Turn = v(4, 0, 2) }),
		stone("ChestDoorRight", "Stone", v(-0.02, 0.58, -0.13), v(0.98, 0.56, 0.2), { Pair = true, Turn = v(5, 0, 5) }),
		stone(
			"ChestDoorRight",
			"Stone",
			v(-0.02, 0.05, -0.11),
			v(0.92, 0.5, 0.17),
			{ Pair = true, Turn = v(5, 0, -4), Shade = -0.12 }
		),
		stone(
			"ChestDoorRight",
			"Stone",
			v(-0.02, -0.52, -0.1),
			v(0.96, 0.6, 0.16),
			{ Pair = true, Turn = v(5, 0, 3), Shade = 0.05 }
		),
		stone(
			"ChestDoorRight",
			"Glow",
			v(-0.02, -0.19, -0.08),
			v(0.84, 0.05, 0.12),
			{ Pair = true, Turn = v(0, 0, 3) }
		),
		stone(
			"RightHand",
			"Stone",
			v(0.22, -0.2, -0.04),
			v(0.98, 0.5, 0.94),
			{ Name = "Fist", Pair = true, Turn = v(0, 8, 2) }
		),
		stone(
			"RightLowerArm",
			"Accent",
			v(0.25, 0.37, 0),
			v(1.06, 0.12, 1.0),
			{ Name = "Snow", Pair = true, Turn = v(2, 6, -4) }
		),
		stone(
			"RightFoot",
			"Stone",
			v(0.08, 0, -0.18),
			v(1.16, 0.3, 1.36),
			{ Name = "Foot", Pair = true, Turn = v(0, -4, 0), Shade = -0.08 }
		),
		stone(
			"RightFoot",
			"Accent",
			v(0.1, 0.18, -0.6),
			v(0.96, 0.08, 0.42),
			{ Name = "Snow", Pair = true, Turn = v(0, -4, 0), Chance = 0.8 }
		),
	},
	shoulder("Stone"),
	plates("RightLowerArm", v(0.27, -0.08, 0), v(1.18, 0.88, 1.04), 3, "Forearm"),
	plates("RightLowerLeg", v(0.07, -0.26, 0), v(1.08, 0.78, 1.0), 2, "Shin")
)

-- Cooled lava: dark crust, fire in every joint, small horns
KINDS.Ember = list({
	-- 1: ash on the feet; 2: a glowing scar over one eye; 3: grey plates on the arms
	stone("RightFoot", "Spot", v(0.14, 0.19, -0.5), v(0.8, 0.14, 0.54), { Pick = 1, Pair = true, Shape = "Blob" }),
	stone("Head", "Glow", v(-0.44, 0.33, -0.72), v(0.06, 0.34, 0.1), { Pick = 2, Turn = v(0, 0, 24) }),
	stone("Head", "Glow", v(-0.52, -0.3, -0.66), v(0.06, 0.24, 0.06), { Pick = 2, Turn = v(0, 0, 24) }),
	stone(
		"RightLowerArm",
		"Spot",
		v(0.3, 0.02, -0.02),
		v(1.2, 0.2, 1.16),
		{ Pick = 3, Pair = true, Turn = v(0, 6, -4) }
	),
	stone("Head", "Stone", v(0, 0.14, 0.02), v(1.24, 0.8, 1.14), { Name = "Skull" }),
	stone("Head", "Stone", v(0, -0.38, -0.04), v(1.36, 0.4, 1.24), { Name = "Jaw", Shade = 0.06 }),
	stone("Head", "Glow", v(0, -0.2, 0), v(1.28, 0.1, 1.12), { Name = "Crack" }),
	stone("Head", "Dark", v(0.32, 0.36, -0.62), v(0.56, 0.2, 0.26), { Name = "Brow", Pair = true, Turn = v(0, 0, -6) }),
	stone("Head", "Dark", v(0, -0.11, -0.66), v(0.24, 0.2, 0.2), { Name = "Nose", Turn = v(14, 0, 0) }),
	stone(
		"Head",
		"Accent",
		v(0.74, 0.22, -0.1),
		v(0.3, 0.34, 0.34),
		{ Name = "Horn", Pair = true, Turn = v(0, 0, 16) }
	),
	stone(
		"Head",
		"Accent",
		v(0.88, 0.42, -0.12),
		v(0.2, 0.32, 0.22),
		{ Name = "HornTip", Pair = true, Turn = v(0, 0, -10), Shade = 0.25 }
	),
	stone("UpperTorso", "Stone", v(0, 0.9, -1.03), v(1.8, 0.24, 0.4), { Name = "Collar", Turn = v(6, 0, 0) }),
	stone("ChestDoorRight", "Glow", v(-0.02, 0, -0.05), v(0.9, 1.7, 0.1), { Pair = true }),
	stone("ChestDoorRight", "Stone", v(-0.02, 0.5, -0.12), v(0.96, 0.78, 0.2), { Pair = true, Turn = v(3, 0, 5) }),
	stone(
		"ChestDoorRight",
		"Stone",
		v(0.17, -0.3, -0.11),
		v(0.62, 0.64, 0.18),
		{ Pair = true, Turn = v(0, 0, -6), Shade = 0.06 }
	),
	stone(
		"ChestDoorRight",
		"Dark",
		v(-0.24, -0.6, -0.1),
		v(0.6, 0.62, 0.16),
		{ Pair = true, Turn = v(-3, 0, 9), Shade = 0.05 }
	),
	stone(
		"RightLowerArm",
		"Stone",
		v(0.25, -0.02, 0),
		v(1.16, 0.72, 1.1),
		{ Name = "Forearm", Pair = true, Turn = v(0, 6, -4), Rough = true }
	),
	stone(
		"RightLowerArm",
		"Glow",
		v(0.24, -0.4, 0),
		v(0.9, 0.22, 0.86),
		{ Name = "Crack", Pair = true, Turn = v(0, 6, 0) }
	),
	stone(
		"RightLowerArm",
		"Accent",
		v(0.72, 0.36, 0.12),
		v(0.3, 0.42, 0.34),
		{ Name = "Spike", Pair = true, Turn = v(0, 10, -28) }
	),
	stone(
		"RightHand",
		"Stone",
		v(0.23, -0.22, -0.05),
		v(1.06, 0.5, 0.96),
		{ Name = "Fist", Pair = true, Turn = v(0, -8, 0) }
	),
	stone(
		"RightHand",
		"Dark",
		v(-0.16, -0.2, -0.52),
		v(0.3, 0.38, 0.3),
		{ Name = "Thumb", Pair = true, Turn = v(14, 0, 0) }
	),
	stone(
		"RightLowerLeg",
		"Stone",
		v(0.07, -0.1, 0),
		v(1.06, 0.56, 1.0),
		{ Name = "Shin", Pair = true, Turn = v(0, -7, 3), Rough = true }
	),
	stone("RightLowerLeg", "Glow", v(0.07, -0.42, 0), v(0.86, 0.2, 0.84), { Name = "Crack", Pair = true }),
	stone(
		"RightFoot",
		"Stone",
		v(0.08, 0.02, -0.16),
		v(1.16, 0.34, 1.32),
		{ Name = "Foot", Pair = true, Shade = 0.04 }
	),
}, shoulder("Stone"))

-- Smooth pale stone with crystals growing out of it
local function crystal(on: string, at: Vector3, size: Vector3, turn: Vector3, paint: Paint?): Stone
	return stone(on, paint or "Accent", at, size, { Name = "Crystal", Pair = true, Turn = turn })
end

KINDS.Crystal = list({
	-- Amethyst: 1 on a shin, 2 on the chin, 3 on the collar
	stone("LeftLowerLeg", "Spot", v(-0.5, 0.0, 0.2), v(0.28, 0.74, 0.28), { Pick = 1, Turn = v(14, 45, 26) }),
	stone("LeftLowerLeg", "Spot", v(-0.56, -0.16, -0.04), v(0.18, 0.5, 0.18), { Pick = 1, Turn = v(-10, 45, 44) }),
	stone("Head", "Spot", v(0, -0.47, -0.74), v(0.17, 0.24, 0.17), { Pick = 2, Turn = v(20, 45, 0) }),
	stone("UpperTorso", "Spot", v(0.58, 1.02, -1.1), v(0.18, 0.44, 0.18), { Pick = 3, Turn = v(-24, 45, -20) }),
	stone("UpperTorso", "Spot", v(0.4, 0.98, -1.12), v(0.13, 0.3, 0.13), { Pick = 3, Turn = v(-30, 45, 10) }),
	stone("Head", "Stone", v(0, 0.14, 0.02), v(1.2, 0.8, 1.14), { Name = "Skull" }),
	stone("Head", "Stone", v(0, -0.37, -0.03), v(1.34, 0.42, 1.24), { Name = "Jaw", Shade = 0.12 }),
	stone("Head", "Dark", v(0.31, 0.38, -0.62), v(0.5, 0.14, 0.2), { Name = "Brow", Pair = true, Turn = v(0, 0, -10) }),
	stone("Head", "Dark", v(0, -0.12, -0.65), v(0.17, 0.17, 0.17), { Name = "Nose", Turn = v(45, 0, 45) }),
	crystal("Head", v(0.75, 0.25, 0.1), v(0.21, 0.6, 0.21), v(14, 45, -30)),
	crystal("Head", v(0.72, 0.1, 0.16), v(0.17, 0.44, 0.17), v(20, 45, -66), "Dark"),
	stone(
		"UpperTorso",
		"Stone",
		v(0, 0.9, -1.03),
		v(1.8, 0.22, 0.38),
		{ Name = "Collar", Turn = v(6, 0, 0), Shade = 0.12 }
	),
	stone(
		"ChestDoorRight",
		"Stone",
		v(-0.02, 0.4, -0.12),
		v(0.96, 0.96, 0.2),
		{ Pair = true, Turn = v(3, 0, 5), Shade = 0.06 }
	),
	stone(
		"ChestDoorRight",
		"Stone",
		v(-0.02, -0.52, -0.1),
		v(0.94, 0.76, 0.18),
		{ Pair = true, Turn = v(-4, 0, -4), Shade = -0.06 }
	),
	-- On one door, but in the middle of the chest
	stone("ChestDoorLeft", "Glow", v(0.51, -0.05, -0.2), v(0.36, 0.36, 0.12), { Turn = v(0, 0, 45) }),
	stone(
		"RightLowerArm",
		"Stone",
		v(0.24, -0.08, 0),
		v(1.08, 0.86, 1.04),
		{ Name = "Forearm", Pair = true, Turn = v(0, 6, -3), Rough = true }
	),
	crystal("RightLowerArm", v(0.7, 0.27, 0.08), v(0.34, 1.0, 0.34), v(10, 45, -30)),
	crystal("RightLowerArm", v(0.8, 0.06, -0.24), v(0.22, 0.6, 0.22), v(-24, 45, -54), "Glow"),
	crystal("RightLowerArm", v(0.52, 0.36, 0.34), v(0.2, 0.52, 0.2), v(28, 45, -14), "Dark"),
	stone(
		"RightHand",
		"Stone",
		v(0.22, -0.18, -0.05),
		v(1.0, 0.58, 0.94),
		{ Name = "Fist", Pair = true, Turn = v(0, -7, 0), Shade = 0.1 }
	),
	stone(
		"RightHand",
		"Dark",
		v(-0.16, -0.18, -0.5),
		v(0.28, 0.38, 0.28),
		{ Name = "Thumb", Pair = true, Turn = v(14, 0, 0) }
	),
	stone(
		"RightLowerLeg",
		"Stone",
		v(0.07, -0.26, 0),
		v(1.02, 0.78, 1.0),
		{ Name = "Shin", Pair = true, Turn = v(0, -5, 0), Rough = true }
	),
	crystal("RightLowerLeg", v(0.5, -0.02, -0.18), v(0.22, 0.6, 0.22), v(-8, 45, -26)),
	stone("RightFoot", "Stone", v(0.08, 0.02, -0.16), v(1.12, 0.34, 1.3), { Name = "Foot", Pair = true, Shade = 0.1 }),
}, shoulder("Stone"))

return GolemShape
