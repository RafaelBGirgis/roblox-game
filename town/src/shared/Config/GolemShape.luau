--!strict
-- The stones a golem is made of (Shared/Golem puts them together), and the R15 skeleton they hang on.
--
-- All lengths are body units on an unscaled R15 body in standard proportions. `At` is measured from the centre of the
-- part named in `On`; X is the golem's right, -Z his front. `Pair` stones are written for the right side and mirrored.
--
-- The shape is a standing giant: shoulders as broad as tables that slope away to the sides and the back, a short upper
-- arm, a long forearm that grows thicker towards a fist with fingers, a heavy belly over short thick legs, and a big
-- head with a carved face that sits between the shoulders. Shoulders and belly hang on the torso and never move: the
-- arms swing out of them.
--
-- What every stone must keep clear of (tests/preview/golem_smoke.luau and tests/grid_fit.luau check it in every pose):
--   * the chest room of DistrictConfig.Chest: UpperTorso X +-0.92, Y -1.1 .. 0.76, Z -0.95 .. 0.33
--   * the ground of the shoulders, 1.08 above UpperTorso from X 0.75 to 2.13 and Z -0.78 to 0.78: stone comes up to it
--     from below and lies around it, never higher. What swings with the arm stays under it at every angle: the upper
--     arm ends 0.26 below the joint, and the forearm is no thicker than 0.52 behind the arm's middle
--   * the back's shelves, X +-0.97 behind Z 0.5: above UpperTorso Y 0.28 nothing behind Z 0.5; below it, at most 0.62
--   * the top of the head, 0.66 above its centre, and the shoulders' ground beside it: the head is 1.48 wide at most
--   * a thigh that is lifted to sit must not rise into the lowest floor, so its front stays behind Z -0.05, and the
--     thick shin begins one unit below the hip
--   * the rooms of GridConfig in forearms, shins and skull: stones that lie in them are taken away when a cave opens
--     (Grid.Hides), so each of those limbs has blocks that reach right through it and leave its other side standing
--
-- `Far` stones are all that is shown of a golem far from the camera (GolemConfig.DetailWithin): without the others
-- nothing may gape.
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
	Far: boolean, -- also shown from far away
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
		Far = given.Far == true,
	}
end

local function joint(part: string, parent: string, name: string, c0: Vector3, c1: Vector3, size: Vector3): Joint
	return { Part = part, Parent = parent, Name = name, C0 = c0, C1 = c1, Size = size }
end

-- How a golem's joints lie beside those of Roblox's own body, by joint and written for the right side: the head low and
-- forward between the shoulders, long arms well away from the body, the legs a little apart. Golem.Hunch moves a player's
-- joints there; art/golem/sculpt.py has the same numbers.
local HUNCH: { [string]: Vector3 } = {
	Neck = v(0, -0.2, -0.5),
	Shoulder = v(0.28, 0, 0),
	Elbow = v(0, -0.24, 0),
	Hip = v(0.12, 0, 0),
}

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

local Hunched: { [string]: Vector3 } = {} -- by the full name of the joint
for _, one in JOINTS do
	local side = if one.Name:sub(1, 4) == "Left" then "Left" elseif one.Name:sub(1, 5) == "Right" then "Right" else ""
	local shift = HUNCH[one.Name:sub(#side + 1)]
	if shift then
		Hunched[one.Name] = if side == "Left" then v(-shift.X, shift.Y, shift.Z) else shift
		one.C0 += Hunched[one.Name]
	end
end

local UPRIGHT = v(0, 0, 90) -- stands a cylinder up
local FORWARD = v(0, 90, 0) -- points a cylinder's flat end forwards
local OUTWARD = v(0, -90, 0) -- a wedge that slopes down to the side
local BACKWARD = v(0, 180, 0) -- a wedge that slopes down to the back

local function list(...: { Stone }): { Stone }
	local all: { Stone } = {}
	for _, group in { ... } do
		for _, one in group do
			table.insert(all, one)
		end
	end
	return all
end

-- One stone on another, each turned its own way, the lower one a little bigger: limbs grow thicker downwards. `at` is
-- the middle of the pile, `share` how much of its height the upper stone takes.
local function pile(on: string, at: Vector3, size: Vector3, share: number, name: string): { Stone }
	local high, low = size.Y * share, size.Y * (1 - share)
	return {
		stone(on, "Stone", at + v(0, size.Y / 2 - high / 2, 0), v(size.X * 0.94, high + 0.03, size.Z * 0.95), {
			Name = name,
			Pair = true,
			Rough = true,
			Turn = v(2, 4, -2),
			Shade = 0.05,
			Far = true,
		}),
		stone(on, "Stone", at - v(0, size.Y / 2 - low / 2, 0), v(size.X, low + 0.03, size.Z), {
			Pair = true,
			Rough = true,
			Turn = v(-2, -6, 1),
			Shade = -0.09,
			Far = true,
		}),
	}
end

-- A fist that hangs at the knee: three fingers curled under it and a thumb before them
local function hand(paint: Paint, shade: number): { Stone }
	local all = {
		stone("RightHand", "Stone", v(0.32, -0.55, -0.05), v(1.22, 0.62, 1.2), {
			Name = "Fist",
			Pair = true,
			Turn = v(0, -5, 0),
			Shade = shade,
			Far = true,
		}),
		stone("RightHand", paint, v(-0.2, -0.5, -0.72), v(0.3, 0.42, 0.34), {
			Name = "Thumb",
			Pair = true,
			Turn = v(12, 0, -8),
			Shade = 0.04,
		}),
	}
	for finger = 1, 3 do
		table.insert(
			all,
			stone(
				"RightHand",
				paint,
				v(0.3 + (finger - 2) * 0.4 + 0.08, -0.73 - (finger % 2) * 0.03, -0.69),
				v(0.36, 0.44, 0.3),
				{
					Name = "Finger",
					Pair = true,
					Turn = v(8, -5, 0),
					Shade = (finger % 2) * 0.1 - 0.02,
				}
			)
		)
	end
	return all
end

-- A broad foot with two toes
local function foot(paint: Paint, shade: number): { Stone }
	return {
		stone("RightFoot", "Stone", v(0.13, 0.05, -0.2), v(1.22, 0.4, 1.46), {
			Name = "Foot",
			Pair = true,
			Shade = shade,
			Far = true,
		}),
		stone(
			"RightFoot",
			paint,
			v(-0.14, -0.03, -0.98),
			v(0.48, 0.24, 0.3),
			{ Name = "Toe", Pair = true, Turn = v(0, 6, 0) }
		),
		stone("RightFoot", paint, v(0.42, -0.03, -0.96), v(0.5, 0.24, 0.3), {
			Name = "Toe",
			Pair = true,
			Turn = v(0, -7, 0),
			Shade = 0.07,
		}),
	}
end

-- The hollow chest, its doors and the heart: the same for every golem. The doors are only there when they are shut: they
-- grow over the opening from its rim, and draw back into it (Golem.SetDoors).
local CHEST: { Stone } = {
	stone("UpperTorso", "Dark", v(0, -0.17, 0.415), v(2.1, 1.92, 0.17), { Name = "Back", Far = true }),
	stone("UpperTorso", "Dark", v(1.01, -0.16, -0.22), v(0.18, 1.96, 1.46), { Name = "Wall", Pair = true, Far = true }),
	stone("UpperTorso", "Dark", v(0, 0.78, -0.24), v(2.2, 0.04, 1.48), { Name = "Roof", Far = true }),
	stone("UpperTorso", "Dark", v(0, -1.15, -0.24), v(2.12, 0.1, 1.48), { Name = "Floor", Far = true }),
	stone(
		"UpperTorso",
		"Dark",
		v(0.515, -0.16, -1.04),
		v(1, 1.86, 0.12),
		{ Name = "ChestDoor", Pair = true, Far = true }
	),
	stone("UpperTorso", "Glow", v(0, 0.36, -0.05), v(0.23, 0.23, 0.23), {
		Name = "Heart",
		Turn = v(45, 0, 35.3),
		Far = true,
	}),
	-- The warmth of the heart on the edge of the opening
	stone("UpperTorso", "Glow", v(0, 0.78, -1.0), v(1.84, 0.05, 0.06), { Name = "Hearth", Far = true }),
}

-- The opening: stone broken away in lumps, no two alike. It stays outside the room, or just in front of it
local function shard(at: Vector3, size: Vector3, turn: Vector3, shade: number, far: boolean?): Stone
	return stone("UpperTorso", "Stone", at, size, { Name = "Rim", Turn = turn, Shade = shade, Rough = true, Far = far })
end
local RIM: { Stone } = {
	shard(v(-0.82, 0.74, -1.11), v(0.56, 0.34, 0.2), v(6, 4, 33), -0.05, true),
	shard(v(0.86, 0.68, -1.12), v(0.62, 0.3, 0.2), v(4, -5, -42), 0.02, true),
	shard(v(1.03, 0.24, -1.07), v(0.26, 0.66, 0.22), v(3, -8, -6), -0.09),
	shard(v(-1.05, 0.2, -1.08), v(0.28, 0.76, 0.22), v(-3, 9, 4), 0.03),
	shard(v(1.04, -0.46, -1.09), v(0.3, 0.72, 0.24), v(-4, -10, 7), 0.05),
	shard(v(-1.03, -0.56, -1.07), v(0.26, 0.6, 0.22), v(4, 8, -9), -0.08),
	shard(v(0.84, -1.08, -1.13), v(0.6, 0.36, 0.24), v(-5, -6, 28), -0.04, true),
	shard(v(-0.8, -1.1, -1.12), v(0.52, 0.4, 0.24), v(-6, 7, -35), 0.05, true),
	shard(v(-0.24, -1.24, -1.15), v(0.74, 0.24, 0.26), v(-6, 3, 5), -0.02),
	shard(v(0.38, -1.25, -1.14), v(0.62, 0.22, 0.24), v(-5, -4, -6), 0.06),
}

-- What carries the rest: the shoulders under their towns, upper arms, belly and thighs. The table of a shoulder and
-- its slopes hang on the torso; the arm swings under it. `mat` lies under a town and looks out all round it, `seam`
-- shows where the arm is set into the shoulder; `round` is for clay.
local function core(mat: Paint?, seam: Paint?, round: boolean?): { Stone }
	local all: { Stone } = {
		stone(
			"UpperTorso",
			"Stone",
			v(0, -1.3, -0.43),
			v(2.32, 0.28, 1.5),
			{ Name = "Belly", Shade = -0.04, Far = true }
		),
		stone("LowerTorso", "Stone", v(0, -0.34, 0.2), v(2.2, 0.4, 0.9), { Name = "Hips", Shade = -0.12, Far = true }),
		stone("RightUpperLeg", "Stone", v(0.04, -0.24, 0.225), v(1.0, 1.14, 0.53), {
			Name = "Thigh",
			Pair = true,
			Shade = -0.1,
			Far = true,
		}),
		-- The back, until terraces grow over it
		stone(
			"UpperTorso",
			"Stone",
			v(-0.16, -0.1, 0.5),
			v(1.72, 0.7, 0.22),
			{ Name = "Hump", Turn = v(0, 0, 4), Far = true }
		),
		stone("UpperTorso", "Stone", v(0.12, -0.78, 0.5), v(1.78, 0.62, 0.22), {
			Name = "Hump",
			Turn = v(0, 0, -3),
			Shade = -0.08,
			Far = true,
		}),
	}
	local function add(on: string, paint: Paint, at: Vector3, size: Vector3, name: string, more: { [string]: any })
		more.Name, more.Pair = name, true
		table.insert(all, stone(on, paint, at, size, more))
	end
	if round then
		add(
			"UpperTorso",
			"Stone",
			v(1.58, 1.075, -0.1),
			v(0.61, 1.62, 1.62),
			"Cap",
			{ Shape = "Cylinder", Turn = UPRIGHT, Far = true }
		)
		add("UpperTorso", "Stone", v(2.5, 0.75, -0.08), v(1.5, 0.56, 0.56), "Slope", {
			Shape = "Cylinder",
			Turn = FORWARD,
			Shade = 0.05,
			Far = true,
		})
		add(
			"RightUpperArm",
			"Stone",
			v(0.16, 0.394, 0),
			v(0.86, 0.86, 0.86),
			"Shoulder",
			{ Shape = "Ball", Shade = 0.04, Far = true }
		)
		add("RightUpperArm", "Stone", v(0.3, 0.011, 0), v(0.56, 1.0, 1.0), "Arm", {
			Shape = "Cylinder",
			Turn = UPRIGHT,
			Shade = -0.08,
			Far = true,
		})
		if mat then
			add(
				"UpperTorso",
				mat,
				v(1.58, 1.377, -0.1),
				v(0.014, 1.72, 1.72),
				"Mat",
				{ Shape = "Cylinder", Turn = UPRIGHT }
			)
		end
	else
		add("UpperTorso", "Stone", v(1.61, 1.075, -0.175), v(1.28, 0.61, 1.55), "Cap", { Shade = 0.04, Far = true })
		add("UpperTorso", "Stone", v(2.435, 0.715, -0.15), v(1.5, 0.63, 0.37), "Slope", {
			Shape = "Wedge",
			Turn = OUTWARD,
			Shade = -0.02,
			Far = true,
		})
		add("UpperTorso", "Stone", v(1.64, 0.75, 0.8), v(1.22, 0.56, 0.4), "Blade", {
			Shape = "Wedge",
			Turn = BACKWARD,
			Shade = -0.05,
			Far = true,
		})
		add("RightUpperArm", "Stone", v(0.3, 0.436, 0), v(0.96, 0.41, 0.7), "Shoulder", { Shade = 0.05, Far = true })
		add("RightUpperArm", "Stone", v(0.3, 0.011, 0), v(1.06, 0.56, 1.0), "Arm", { Shade = -0.09, Far = true })
		if mat then
			add("UpperTorso", mat, v(1.6, 1.377, -0.17), v(1.36, 0.014, 1.64), "Mat", {})
		end
	end
	if seam then
		add("RightUpperArm", seam, v(0.3, 0.27, 0), v(1.0, 0.06, 0.84), "Seam", {})
	end
	return all
end

-- Eyes that lie deep under the brow, and a mouth between nose and chin
local FACE: { Stone } = {
	stone("Head", "Hollow", v(0.34, 0.06, -0.6), v(0.08, 0.46, 0.46), {
		Pair = true,
		Shape = "Cylinder",
		Turn = FORWARD,
		Far = true,
	}),
	stone("Head", "Glow", v(0.33, 0.05, -0.62), v(0.08, 0.34, 0.34), {
		Name = "Eye",
		Pair = true,
		Shape = "Cylinder",
		Turn = FORWARD,
		Far = true,
	}),
	stone("Head", "Dark", v(0.34, 0.295, -0.66), v(0.46, 0.07, 0.1), { Name = "Lid", Pair = true, Shade = 0.12 }),
	stone("Head", "Glint", v(0.27, 0.13, -0.655), v(0.04, 0.09, 0.09), {
		Name = "Glint",
		Pair = true,
		Shape = "Cylinder",
		Turn = FORWARD,
	}),
	stone("Head", "Hollow", v(0, -0.33, -0.69), v(0.5, 0.1, 0.06), { Name = "Mouth", Far = true }),
	stone("Head", "Hollow", v(0.32, -0.285, -0.69), v(0.2, 0.09, 0.06), { Pair = true, Turn = v(0, 0, 30) }),
}

local GolemShape = {
	Joints = JOINTS, -- hunched already
	Hunch = Hunched,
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
	Lid = { Open = v(0.34, 0.295, -0.66), Shut = v(0.34, 0.06, -0.66), Size = v(0.46, 0.07, 0.1), ShutHeight = 0.46 },
	-- How a seated golem holds himself, by R15 joint and in degrees, written for the right side: legs apart, so that one
	-- can see into the chest between the feet. The arms are too long to hang: he leans back on his hands
	Sit = {
		Hip = v(88, -32, 0),
		Ankle = v(-35, 0, 0),
		Shoulder = v(-50, 0, 2),
		Elbow = v(34, 0, 0), -- bent, or the hands and the lowest shelf in his packed rock would sink into the ground
		Wrist = v(-64, 0, 0), -- the hand lies flat on the ground
	} :: { [string]: Vector3 },
	-- How far limbs may swing, in degrees, whatever the animation asks for; see Golem.Limit
	-- The arms stay under the shoulders' tables, and a raised forearm's cave below them
	ArmSwing = { Front = 62, Back = 60, Out = 3.5, In = 3, Twist = 4 },
	LegSwing = { Front = 80, Back = 40, Out = 30, In = 5, Twist = 20 },
	ForearmFront = 92, -- upper arm and elbow together
	Chest = CHEST,
	Rim = RIM,
	Face = FACE,
	-- What a sculpted body does not have by itself: the heart, and eyes deep in its sockets
	Sculpted = {
		stone("UpperTorso", "Glow", v(0, 0.36, -0.05), v(0.23, 0.23, 0.23), {
			Name = "Heart",
			Turn = v(45, 0, 35.3),
			Far = true,
		}),
		stone("Head", "Glow", v(0.32, 0.11, -0.98), v(0.25, 0.25, 0.25), {
			Name = "Eye",
			Pair = true,
			Shape = "Ball", -- a "Blob" can't glow
			Far = true,
		}),
		-- Lids of the same stone, round like the eyes they close over
		stone("Head", "Stone", v(0.32, 0.28, -1.03), v(0.46, 0.05, 0.26), {
			Name = "Lid",
			Pair = true,
			Shape = "Blob",
		}),
	} :: { Stone },
	SculptedLid = {
		Open = v(0.32, 0.28, -1.03),
		Shut = v(0.32, 0.11, -1.03),
		Size = v(0.46, 0.05, 0.26),
		ShutHeight = 0.36,
	},
	SculptedOpens = v(0, -0.18, -1.1), -- the chest's stones make way from here on, the nearest first
	Picks = 3,
	Kinds = {} :: { [string]: { Stone } },
}

local KINDS = GolemShape.Kinds

-- A pile of big boulders, with moss in every joint and where the rain stays
KINDS.Fieldstone = list(
	core("Accent", nil),
	{
		-- 1: mushrooms on one arm; 2: a flower in the collar; 3: ivy on a door
		stone(
			"LeftLowerArm",
			"Pale",
			v(-0.94, 0.02, -0.2),
			v(0.26, 0.13, 0.13),
			{ Pick = 1, Shape = "Cylinder", Turn = UPRIGHT }
		),
		stone("LeftLowerArm", "Spot", v(-0.94, 0.16, -0.2), v(0.42, 0.22, 0.42), { Pick = 1, Shape = "Blob" }),
		stone(
			"UpperTorso",
			"Pale",
			v(-0.56, 1.0, -1.28),
			v(0.06, 0.34, 0.34),
			{ Pick = 2, Shape = "Cylinder", Turn = v(0, 78, 0) }
		),
		stone("UpperTorso", "Spot", v(-0.56, 1.0, -1.32), v(0.13, 0.13, 0.13), { Pick = 2, Shape = "Ball" }),
		stone(
			"ChestDoorRight",
			"Accent",
			v(0.24, 0.5, -0.21),
			v(0.4, 0.62, 0.12),
			{ Pick = 3, Shape = "Blob", Turn = v(0, 0, 24) }
		),
		stone("ChestDoorRight", "Accent", v(0.1, 0.06, -0.2), v(0.3, 0.6, 0.12), {
			Pick = 3,
			Shape = "Blob",
			Turn = v(0, 0, -14),
			Shade = -0.12,
		}),
		-- The head: a block right through, a jaw under it, and what is carved or laid on them
		stone("Head", "Stone", v(0, 0.1, 0.02), v(1.3, 1.0, 1.16), { Name = "Skull", Shade = -0.03, Far = true }),
		stone("Head", "Stone", v(0, -0.32, -0.06), v(1.44, 0.18, 1.22), { Name = "Jaw", Shade = 0.03, Far = true }),
		stone("Head", "Stone", v(0.585, 0.13, 0.06), v(0.22, 0.8, 0.98), {
			Name = "Temple",
			Pair = true,
			Rough = true,
			Turn = v(0, 0, -4),
			Shade = 0.07,
			Far = true,
		}),
		stone(
			"Head",
			"Stone",
			v(0, 0.5, -0.57),
			v(1.36, 0.24, 0.36),
			{ Name = "Forehead", Turn = v(-5, 0, 0), Shade = 0.09 }
		),
		stone("Head", "Accent", v(0.36, 0.31, -0.66), v(0.64, 0.2, 0.32), {
			Name = "Brow",
			Pair = true,
			Turn = v(0, 0, -9),
			Far = true,
		}),
		stone(
			"Head",
			"Stone",
			v(0, -0.07, -0.78),
			v(0.26, 0.36, 0.3),
			{ Name = "Nose", Shape = "Wedge", Shade = -0.14, Far = true }
		),
		stone("Head", "Stone", v(0.52, -0.16, -0.66), v(0.36, 0.15, 0.2), {
			Name = "Cheek",
			Pair = true,
			Turn = v(0, 0, 12),
			Shade = 0.08,
		}),
		stone("Head", "Stone", v(0, -0.51, -0.72), v(0.66, 0.2, 0.24), { Name = "Chin", Shade = 0.06 }),
		stone("Head", "Accent", v(0, 0.597, 0), v(1.42, 0.034, 1.34), { Name = "Moss" }),
		stone(
			"UpperTorso",
			"Stone",
			v(0, 0.89, -1.08),
			v(1.9, 0.14, 0.4),
			{ Name = "Collar", Turn = v(6, 0, 0), Far = true }
		),
		stone("UpperTorso", "Accent", v(0.62, 0.92, -1.28), v(0.5, 0.24, 0.1), { Name = "Moss", Shape = "Blob" }),
		stone(
			"ChestDoorRight",
			"Stone",
			v(-0.02, 0.44, -0.12),
			v(0.98, 0.9, 0.2),
			{ Pair = true, Turn = v(3, 0, 4), Far = true }
		),
		stone("ChestDoorRight", "Stone", v(-0.04, -0.5, -0.1), v(0.86, 0.8, 0.18), {
			Pair = true,
			Turn = v(-4, 0, -5),
			Shade = -0.08,
		}),
		stone(
			"RightLowerArm",
			"Accent",
			v(0.28, -0.21, -0.03),
			v(1.23, 0.1, 1.17),
			{ Name = "Moss", Pair = true, Turn = v(0, 5, 0) }
		),
		stone(
			"RightLowerLeg",
			"Accent",
			v(0.1, -0.17, -0.01),
			v(1.22, 0.09, 1.18),
			{ Name = "Moss", Pair = true, Turn = v(0, -4, 0) }
		),
	},
	pile("RightLowerArm", v(0.3, -0.28, -0.03), v(1.16, 1.24, 1.12), 0.45, "Forearm"),
	hand("Stone", 0.02),
	pile("RightLowerLeg", v(0.1, -0.255, -0.01), v(1.18, 0.81, 1.14), 0.42, "Shin"),
	foot("Stone", -0.05)
)

-- Thrown on a potter's wheel: everything is round, with painted bands and a thumbprint on the chest
local function thrown(
	on: string,
	paint: Paint,
	at: Vector3,
	height: number,
	wide: number,
	more: { [string]: any }
): Stone
	more.Shape, more.Turn = "Cylinder", UPRIGHT
	return stone(on, paint, at, v(height, wide, wide), more)
end
KINDS.Clay = list(core("Accent", nil, true), {
	thrown("Head", "Stone", v(0, 0.08, 0.02), 1.0, 1.3, { Name = "Skull", Far = true }),
	thrown("Head", "Accent", v(0, 0.57, 0.02), 0.14, 1.44, { Name = "Rim", Far = true }),
	thrown("Head", "Stone", v(0, -0.32, -0.02), 0.18, 1.46, { Name = "Jaw", Shade = -0.05, Far = true }),
	stone("Head", "Dark", v(0.36, 0.34, -0.63), v(0.52, 0.15, 0.15), {
		Name = "Brow",
		Pair = true,
		Shape = "Cylinder",
		Turn = v(0, 0, -7),
		Far = true,
	}),
	-- Glazed: 1 the head, 2 the wrists, 3 the shins
	thrown("Head", "Spot", v(0, 0.45, 0.02), 0.08, 1.33, { Pick = 1 }),
	thrown("RightLowerArm", "Spot", v(0.28, -0.72, -0.03), 0.16, 1.27, { Pick = 2, Pair = true }),
	thrown("RightLowerLeg", "Spot", v(0.1, -0.42, -0.01), 0.14, 1.21, { Pick = 3, Pair = true }),
	stone("Head", "Dark", v(0, -0.1, -0.7), v(0.34, 0.34, 0.34), { Name = "Nose", Shape = "Ball", Far = true }),
	stone(
		"Head",
		"Stone",
		v(0.685, -0.02, 0.04),
		v(0.1, 0.46, 0.46),
		{ Name = "Ear", Pair = true, Shape = "Cylinder", Shade = -0.1 }
	),
	stone("Head", "Accent", v(0.5, -0.19, -0.56), v(0.3, 0.3, 0.3), { Name = "Cheek", Pair = true, Shape = "Ball" }),
	stone("Head", "Stone", v(0, -0.5, -0.66), v(0.62, 0.22, 0.3), { Name = "Chin", Shape = "Blob", Shade = 0.05 }),
	stone(
		"UpperTorso",
		"Accent",
		v(0, 0.92, -1.1),
		v(1.9, 0.24, 0.24),
		{ Name = "Collar", Shape = "Cylinder", Far = true }
	),
	stone("ChestDoorRight", "Stone", v(-0.01, 0, -0.02), v(0.98, 1.84, 0.2), { Pair = true, Far = true }),
	-- Somebody pressed a thumb into the clay, over the heart
	stone("ChestDoorLeft", "Accent", v(0.02, 0.36, -0.1), v(0.08, 0.7, 0.7), { Shape = "Cylinder", Turn = FORWARD }),
	stone("ChestDoorLeft", "Stone", v(0.02, 0.35, -0.12), v(0.08, 0.5, 0.5), { Shape = "Cylinder", Turn = FORWARD }),
	stone("ChestDoorLeft", "Accent", v(0.02, 0.34, -0.14), v(0.08, 0.28, 0.28), { Shape = "Cylinder", Turn = FORWARD }),
	stone("ChestDoorRight", "Accent", v(-0.01, -0.47, -0.08), v(0.96, 0.15, 0.15), { Pair = true, Shape = "Cylinder" }),
	thrown("RightLowerArm", "Stone", v(0.28, 0.07, -0.03), 0.57, 1.1, { Name = "Forearm", Pair = true, Far = true }),
	thrown("RightLowerArm", "Stone", v(0.28, -0.56, -0.03), 0.7, 1.2, { Pair = true, Shade = -0.07, Far = true }),
	thrown("RightLowerArm", "Accent", v(0.28, -0.21, -0.03), 0.13, 1.27, { Name = "Band", Pair = true }),
	stone("RightHand", "Stone", v(0.3, -0.56, -0.05), v(1.26, 1.26, 1.26), {
		Name = "Fist",
		Pair = true,
		Shape = "Ball",
		Shade = -0.06,
		Far = true,
	}),
	stone(
		"RightHand",
		"Stone",
		v(-0.14, -0.6, -0.56),
		v(0.42, 0.42, 0.42),
		{ Name = "Thumb", Pair = true, Shape = "Ball" }
	),
	stone(
		"RightHand",
		"Stone",
		v(0.14, -0.9, -0.52),
		v(0.4, 0.4, 0.4),
		{ Name = "Finger", Pair = true, Shape = "Ball", Shade = 0.05 }
	),
	stone(
		"RightHand",
		"Stone",
		v(0.5, -0.94, -0.5),
		v(0.4, 0.4, 0.4),
		{ Name = "Finger", Pair = true, Shape = "Ball" }
	),
	stone(
		"RightHand",
		"Stone",
		v(0.82, -0.86, -0.4),
		v(0.38, 0.38, 0.38),
		{ Name = "Finger", Pair = true, Shape = "Ball", Shade = 0.06 }
	),
	thrown("RightLowerLeg", "Stone", v(0.1, -0.02, -0.01), 0.4, 1.08, { Name = "Shin", Pair = true, Far = true }),
	thrown("RightLowerLeg", "Stone", v(0.1, -0.44, -0.01), 0.5, 1.16, { Pair = true, Shade = -0.06, Far = true }),
	thrown("RightLowerLeg", "Accent", v(0.1, -0.18, -0.01), 0.12, 1.2, { Name = "Band", Pair = true }),
	thrown(
		"RightFoot",
		"Stone",
		v(0.13, 0.05, -0.14),
		0.4,
		1.22,
		{ Name = "Foot", Pair = true, Shade = -0.06, Far = true }
	),
	stone("RightFoot", "Dark", v(0.13, 0, -0.62), v(0.9, 0.3, 0.5), { Name = "Toes", Pair = true, Shape = "Blob" }),
})

-- Thin plates laid on each other, no two quite straight, with snow on every ledge
local function plates(on: string, at: Vector3, size: Vector3, count: number, name: string): { Stone }
	local all = {}
	local thick = size.Y / count
	for i = 1, count do
		local wide = if i % 2 == 1 then 0.92 + 0.04 * (i - 1) else 0.84
		table.insert(
			all,
			stone(
				on,
				if i % 2 == 1 then "Stone" else "Dark",
				at + v(0, size.Y / 2 - thick * (i - 0.5), 0),
				v(size.X * wide, thick * 1.02, size.Z * wide),
				{
					Name = if i == 1 then name else nil,
					Pair = true,
					Rough = true,
					Turn = v(if i % 2 == 1 then 2 else -3, if i % 2 == 1 then 6 else -10, if i % 2 == 1 then -4 else 3),
					Shade = if i % 2 == 1 then 0.03 * i else 0.12,
					Far = true,
				}
			)
		)
	end
	return all
end

KINDS.Slate = list(
	core("Accent", nil),
	{
		-- 1: icicles under a shoulder; 2: a vein of ice across a door; 3: ice on one arm
		stone(
			"UpperTorso",
			"Spot",
			v(1.3, 0.6, -0.9),
			v(0.1, 0.36, 0.1),
			{ Pick = 1, Pair = true, Turn = v(0, 45, 0) }
		),
		stone("ChestDoorLeft", "Spot", v(0, 0.3, -0.16), v(0.14, 1.36, 0.16), { Pick = 2, Turn = v(0, 0, -28) }),
		stone("RightLowerArm", "Spot", v(0.9, 0.1, 0), v(0.26, 0.6, 0.26), { Pick = 3, Turn = v(12, 45, -24) }),
		stone("RightLowerArm", "Spot", v(0.84, 0.12, 0.28), v(0.18, 0.4, 0.18), { Pick = 3, Turn = v(30, 45, -6) }),
		stone("Head", "Stone", v(0, 0.02, 0.02), v(1.26, 0.74, 1.14), { Name = "Skull", Far = true }),
		-- One slab over both eyes
		stone(
			"Head",
			"Stone",
			v(0, 0.46, -0.08),
			v(1.46, 0.16, 1.36),
			{ Name = "Brow", Turn = v(4, 0, 0), Shade = -0.12, Far = true }
		),
		stone("Head", "Accent", v(0.05, 0.575, 0.0), v(1.3, 0.07, 1.2), { Name = "Snow", Turn = v(4, 0, 0) }),
		stone(
			"Head",
			"Stone",
			v(0, -0.29, -0.04),
			v(1.42, 0.22, 1.26),
			{ Name = "Jaw", Turn = v(0, 0, 2), Shade = 0.06, Far = true }
		),
		stone("Head", "Dark", v(0, -0.37, -0.04), v(1.3, 0.1, 1.2), { Turn = v(0, 0, -2), Shade = 0.1, Far = true }),
		stone(
			"Head",
			"Dark",
			v(0, -0.07, -0.69),
			v(0.18, 0.36, 0.26),
			{ Name = "Nose", Turn = v(16, 0, 0), Far = true }
		),
		stone(
			"Head",
			"Stone",
			v(0.5, -0.16, -0.66),
			v(0.42, 0.09, 0.22),
			{ Name = "Cheek", Pair = true, Turn = v(0, 0, 10), Shade = 0.1 }
		),
		stone("Head", "Stone", v(0, -0.47, -0.72), v(0.76, 0.1, 0.26), { Name = "Chin", Shade = 0.08 }),
		stone(
			"UpperTorso",
			"Stone",
			v(0, 0.88, -1.07),
			v(1.96, 0.12, 0.44),
			{ Name = "Collar", Turn = v(4, 0, 2), Far = true }
		),
		stone("UpperTorso", "Accent", v(0, 0.96, -1.07), v(1.76, 0.07, 0.38), { Name = "Snow", Turn = v(4, 0, 2) }),
		stone(
			"ChestDoorRight",
			"Stone",
			v(-0.02, 0.48, -0.13),
			v(0.98, 0.84, 0.2),
			{ Pair = true, Turn = v(5, 0, 5), Far = true }
		),
		stone(
			"ChestDoorRight",
			"Stone",
			v(-0.02, -0.46, -0.1),
			v(0.94, 0.86, 0.16),
			{ Pair = true, Turn = v(5, 0, -4), Shade = -0.12 }
		),
		-- On one door, but across both
		stone("ChestDoorLeft", "Glow", v(0.51, 0.02, -0.08), v(1.7, 0.05, 0.12), { Turn = v(0, 0, 3) }),
		stone(
			"RightLowerArm",
			"Accent",
			v(0.3, -0.5, -0.03),
			v(1.2, 0.06, 1.14),
			{ Name = "Snow", Pair = true, Turn = v(2, 6, -4) }
		),
		stone(
			"RightFoot",
			"Accent",
			v(0.14, 0.11, -0.99),
			v(1.06, 0.05, 0.3),
			{ Name = "Snow", Pair = true, Chance = 0.8 }
		),
	},
	plates("RightLowerArm", v(0.28, -0.28, -0.03), v(1.2, 1.24, 1.14), 3, "Forearm"),
	hand("Dark", 0),
	plates("RightLowerLeg", v(0.1, -0.26, -0.01), v(1.2, 0.8, 1.16), 2, "Shin"),
	foot("Dark", -0.08)
)

-- Cooled lava: dark crust, fire in every joint, small horns
KINDS.Ember = list(core(nil, "Glow"), {
	-- 1: ash on the feet; 2: a glowing scar over one eye; 3: grey plates on the arms
	stone("RightFoot", "Spot", v(0.14, 0.1, -0.98), v(1.04, 0.12, 0.36), { Pick = 1, Pair = true, Shape = "Blob" }),
	stone("Head", "Glow", v(-0.5, 0.36, -0.84), v(0.06, 0.3, 0.06), { Pick = 2, Turn = v(0, 0, 24) }),
	stone("Head", "Glow", v(-0.56, -0.26, -0.67), v(0.06, 0.26, 0.06), { Pick = 2, Turn = v(0, 0, 24) }),
	stone(
		"RightLowerArm",
		"Spot",
		v(0.3, 0.08, -0.03),
		v(1.2, 0.2, 1.16),
		{ Pick = 3, Pair = true, Turn = v(0, 6, -3) }
	),
	stone("Head", "Stone", v(0, 0.2, 0.02), v(1.28, 0.8, 1.16), { Name = "Skull", Far = true }),
	stone("Head", "Glow", v(0, -0.2, -0.02), v(1.34, 0.08, 1.2), { Name = "Crack" }),
	stone("Head", "Stone", v(0, -0.32, -0.06), v(1.44, 0.18, 1.24), { Name = "Jaw", Shade = 0.06, Far = true }),
	stone(
		"Head",
		"Dark",
		v(0.36, 0.33, -0.65),
		v(0.68, 0.24, 0.32),
		{ Name = "Brow", Pair = true, Turn = v(0, 0, -6), Far = true }
	),
	stone("Head", "Dark", v(0, -0.02, -0.7), v(0.26, 0.3, 0.26), { Name = "Nose", Turn = v(14, 0, 0), Far = true }),
	stone("Head", "Stone", v(0, -0.52, -0.72), v(0.7, 0.18, 0.24), { Name = "Chin", Shade = 0.07 }),
	-- Horns keep out of the towns beside and above the head: they point forwards
	stone(
		"Head",
		"Accent",
		v(0.62, 0.42, -0.62),
		v(0.24, 0.3, 0.34),
		{ Name = "Horn", Pair = true, Turn = v(-24, 0, 8), Far = true }
	),
	stone("Head", "Accent", v(0.63, 0.52, -0.84), v(0.16, 0.2, 0.26), {
		Name = "HornTip",
		Pair = true,
		Turn = v(-40, 0, 8),
		Shade = 0.25,
	}),
	stone(
		"UpperTorso",
		"Stone",
		v(0, 0.89, -1.08),
		v(1.84, 0.16, 0.4),
		{ Name = "Collar", Turn = v(6, 0, 0), Far = true }
	),
	stone("ChestDoorRight", "Glow", v(-0.02, 0, -0.05), v(0.9, 1.7, 0.1), { Pair = true, Far = true }),
	stone(
		"ChestDoorRight",
		"Stone",
		v(-0.02, 0.5, -0.12),
		v(0.96, 0.78, 0.2),
		{ Pair = true, Turn = v(3, 0, 5), Far = true }
	),
	stone(
		"ChestDoorRight",
		"Dark",
		v(-0.04, -0.46, -0.11),
		v(0.9, 0.84, 0.18),
		{ Pair = true, Turn = v(-2, 0, -6), Shade = 0.05 }
	),
	stone("RightLowerArm", "Stone", v(0.28, 0.07, -0.03), v(1.12, 0.57, 1.08), {
		Name = "Forearm",
		Pair = true,
		Turn = v(0, 6, -3),
		Rough = true,
		Far = true,
	}),
	stone(
		"RightLowerArm",
		"Glow",
		v(0.28, -0.22, -0.03),
		v(1.0, 0.1, 0.96),
		{ Name = "Crack", Pair = true, Turn = v(0, 6, 0) }
	),
	stone("RightLowerArm", "Stone", v(0.28, -0.59, -0.03), v(1.2, 0.66, 1.14), {
		Pair = true,
		Turn = v(0, -5, 2),
		Rough = true,
		Shade = -0.08,
		Far = true,
	}),
	stone(
		"RightLowerArm",
		"Accent",
		v(0.9, 0.2, 0.1),
		v(0.26, 0.42, 0.32),
		{ Name = "Spike", Pair = true, Turn = v(0, 10, -30) }
	),
	stone("RightLowerLeg", "Stone", v(0.1, -0.2, -0.01), v(1.16, 0.74, 1.12), {
		Name = "Shin",
		Pair = true,
		Turn = v(0, -6, 2),
		Rough = true,
		Far = true,
	}),
	stone("RightLowerLeg", "Glow", v(0.1, -0.6, -0.01), v(1.02, 0.1, 1.0), { Name = "Crack", Pair = true }),
}, hand("Dark", 0.02), foot("Dark", 0.04))

-- Smooth pale stone with crystals growing out of it
local function crystal(on: string, at: Vector3, size: Vector3, turn: Vector3, paint: Paint?): Stone
	return stone(on, paint or "Accent", at, size, { Name = "Crystal", Pair = true, Turn = turn })
end

KINDS.Crystal = list(
	core(nil, nil),
	{
		-- Amethyst: 1 on a shin, 2 on the chin, 3 on the collar
		stone("LeftLowerLeg", "Spot", v(-0.7, 0.0, 0.2), v(0.28, 0.7, 0.28), { Pick = 1, Turn = v(14, 45, 26) }),
		stone("LeftLowerLeg", "Spot", v(-0.74, -0.16, -0.04), v(0.18, 0.5, 0.18), { Pick = 1, Turn = v(-10, 45, 44) }),
		stone("Head", "Spot", v(0, -0.45, -0.88), v(0.17, 0.24, 0.17), { Pick = 2, Turn = v(20, 45, 0) }),
		stone("UpperTorso", "Spot", v(0.58, 1.0, -1.16), v(0.18, 0.4, 0.18), { Pick = 3, Turn = v(-24, 45, -20) }),
		stone("UpperTorso", "Spot", v(0.4, 0.98, -1.18), v(0.13, 0.3, 0.13), { Pick = 3, Turn = v(-30, 45, 10) }),
		stone("Head", "Stone", v(0, 0.1, 0.02), v(1.28, 1.0, 1.16), { Name = "Skull", Far = true }),
		stone("Head", "Stone", v(0, -0.32, -0.06), v(1.42, 0.18, 1.24), { Name = "Jaw", Shade = 0.12, Far = true }),
		stone(
			"Head",
			"Dark",
			v(0.36, 0.32, -0.64),
			v(0.62, 0.17, 0.28),
			{ Name = "Brow", Pair = true, Turn = v(0, 0, -10), Far = true }
		),
		stone(
			"Head",
			"Dark",
			v(0, -0.06, -0.68),
			v(0.24, 0.24, 0.24),
			{ Name = "Nose", Turn = v(45, 0, 45), Far = true }
		),
		stone(
			"Head",
			"Stone",
			v(0.52, -0.16, -0.66),
			v(0.34, 0.14, 0.2),
			{ Name = "Cheek", Pair = true, Turn = v(0, 0, 12), Shade = 0.14 }
		),
		stone("Head", "Stone", v(0, -0.51, -0.72), v(0.62, 0.2, 0.24), { Name = "Chin", Shade = 0.16 }),
		-- A crest over the brow: beside and above the head is town
		crystal("Head", v(0.5, 0.44, -0.7), v(0.2, 0.4, 0.2), v(-44, 45, -8)),
		crystal("Head", v(0.66, 0.3, -0.62), v(0.15, 0.34, 0.15), v(-52, 45, 10), "Dark"),
		stone(
			"UpperTorso",
			"Stone",
			v(0, 0.89, -1.08),
			v(1.84, 0.16, 0.4),
			{ Name = "Collar", Turn = v(6, 0, 0), Shade = 0.12, Far = true }
		),
		stone("ChestDoorRight", "Stone", v(-0.02, 0.4, -0.12), v(0.96, 0.96, 0.2), {
			Pair = true,
			Turn = v(3, 0, 5),
			Shade = 0.06,
			Far = true,
		}),
		stone(
			"ChestDoorRight",
			"Stone",
			v(-0.02, -0.52, -0.1),
			v(0.94, 0.76, 0.18),
			{ Pair = true, Turn = v(-4, 0, -4), Shade = -0.06 }
		),
		-- On one door, but in the middle of the chest
		stone("ChestDoorLeft", "Glow", v(0.51, -0.05, -0.2), v(0.36, 0.36, 0.12), { Turn = v(0, 0, 45) }),
		-- They grow where a shoulder slopes away, and lean out from under its town
		crystal("UpperTorso", v(2.5, 0.62, -0.4), v(0.26, 0.7, 0.26), v(16, 45, -58)),
		crystal("RightLowerArm", v(0.92, 0.0, 0.1), v(0.32, 0.9, 0.32), v(10, 45, -30)),
		crystal("RightLowerArm", v(0.98, -0.3, -0.24), v(0.2, 0.56, 0.2), v(-24, 45, -54), "Glow"),
		stone("RightLowerLeg", "Stone", v(0.1, -0.22, -0.01), v(1.16, 0.78, 1.12), {
			Name = "Shin",
			Pair = true,
			Turn = v(0, -5, 0),
			Rough = true,
			Far = true,
		}),
		crystal("RightLowerLeg", v(0.7, -0.02, -0.2), v(0.22, 0.6, 0.22), v(-8, 45, -26)),
	},
	pile("RightLowerArm", v(0.28, -0.28, -0.03), v(1.16, 1.24, 1.1), 0.45, "Forearm"),
	hand("Stone", 0.1),
	foot("Stone", 0.1)
)

return GolemShape
