--!strict
-- The body of a golem that is far bigger than a player's: where its fifteen parts are at any moment of what it does. Pure
-- maths, no physics and no Humanoid, so the server and every client agree about a fist without telling each other.
--
-- Lengths are in body units, as in Config/GolemShape: multiply by the size. Frames are measured from the ground under the
-- middle of the body; -Z is ahead, Y = 0 the soles on level ground.
--
--     local posture = Colossus.Posture(base, act, seconds)      what it does, `seconds` after the move began
--     local frames = Colossus.Frames(posture, ground)           by R15 name; client/Colossus/Rig puts a golem there
--
-- A move has four parts: WindUp (the warning), Strike (it lands at the end of it), Hold and Recover. Afterwards the body is
-- back where it was. Walking goes by the way walked, so feet stay where they stepped at any speed.
local GolemShape = require(script.Parent.Config.GolemShape)

export type Side = "Left" | "Right"
export type Frames = { [string]: CFrame }

-- What it is all the time
export type Base = {
	Walked: number, -- body units it has gone, ever
	Pace: number, -- 0 stands .. 1 walks
	Time: number, -- seconds, for its breath
	Look: number?, -- it turns head and chest this way, radians to the left
	Nod: number?, -- and down
	Kneel: number?, -- 0 on its feet .. 1 on its knees
	Sit: number?, -- 0 .. 1 sits on the ground, asleep: head sunk
	Fallen: number?, -- 0 .. 1 lies on its face
	Limp: { [Side]: number }?, -- 0 .. 1: an arm that only hangs
}

export type Act = {
	Move: string, -- a key of Colossus.Moves
	Side: Side?,
	At: Vector3?, -- Slam, Sweep: a point on the ground. Swat: the place on the body itself. From the ground under it, turned with it
	Hold: number?, -- instead of the move's own
}

export type Move = { WindUp: number, Strike: number, Hold: number, Recover: number }

export type Hand = { At: Vector3, Share: number } -- where the middle of the fist is to be, and how much it obeys
export type Posture = {
	Drop: number, -- how much lower than standing the hips are
	Lean: number, -- radians forwards, at the waist
	Roll: number, -- to the right
	Twist: number, -- the chest, to the left
	Nod: number, -- the head, down
	Turn: number, -- the head, to the left
	Aside: number, -- the hips, to the right
	Tilt: number, -- the whole body, forwards
	Walked: number,
	Pace: number,
	Feet: { [Side]: Vector3 }, -- away from where they stand
	Loose: number, -- 0: feet are held by the ground .. 1: by the body
	Swing: { [Side]: number }, -- arm forwards, radians
	Out: { [Side]: number }, -- and sideways
	Bend: { [Side]: number }, -- elbow
	Hands: { [Side]: Hand },
}

local V = Vector3.new
local SIDES: { Side } = { "Left", "Right" }
local SIGN: { [Side]: number } = { Left = -1, Right = 1 }

local Colossus = {
	Moves = table.freeze({
		Slam = { WindUp = 1.5, Strike = 0.22, Hold = 1.2, Recover = 1.1 },
		Sweep = { WindUp = 1.3, Strike = 0.55, Hold = 0.15, Recover = 0.9 },
		Swat = { WindUp = 1.5, Strike = 0.25, Hold = 0.2, Recover = 0.8 },
		Stomp = { WindUp = 1.2, Strike = 0.2, Hold = 0.3, Recover = 0.7 },
		Shake = { WindUp = 1.1, Strike = 0.1, Hold = 1.7, Recover = 0.6 },
		Stagger = { WindUp = 0.01, Strike = 0.3, Hold = 0.9, Recover = 1 },
		Roar = { WindUp = 0.5, Strike = 0.3, Hold = 1.2, Recover = 0.7 },
	}) :: { [string]: Move },
	-- Seconds of the changes that last, for whoever moves Kneel, Sit and Fallen from 0 to 1
	Seconds = table.freeze({ Kneel = 1.6, Rise = 4.5, Sit = 4, Fall = 2.6 }),
	Height = 5.4, -- standing
	Stride = 2.6, -- of both legs together
	FistRadius = 0.7,
	ReachMost = 2.45, -- how far ahead of its middle a fist comes down at the most
	ReachLeast = 1.15,
	SlamAside = math.rad(75), -- how far to a side of straight ahead
}

-- The skeleton, from GolemShape.Joints ------------------------------------------------------------------------

local joints: { [string]: { C0: Vector3, C1: Vector3 } } = {}
for _, joint in GolemShape.Joints do
	joints[joint.Name] = { C0 = joint.C0, C1 = joint.C1 }
end
local ROOT = GolemShape.RootHeight
local HIPS = ROOT + joints.Root.C0.Y -- height of the joint the legs hang from, before RightHip.C0
local THIGH = joints.RightHip.C1.Y - joints.RightKnee.C0.Y
local SHIN = joints.RightKnee.C1.Y - joints.RightAnkle.C0.Y
local ANKLE = joints.RightAnkle.C1.Y + 0.15 -- over the sole
local STANCE = joints.RightHip.C0.X
local UPPER = joints.RightShoulder.C1.Y - joints.RightElbow.C0.Y
local LOWER = joints.RightElbow.C1.Y - joints.RightWrist.C0.Y
local FIST = joints.RightWrist.C1.Y + 0.62 -- from the wrist to the middle of the fist
local SHOULDER = V(joints.RightShoulder.C0.X - joints.RightShoulder.C1.X, joints.RightShoulder.C0.Y, 0) -- on the UpperTorso
local ARM = UPPER + LOWER + FIST

-- Small helpers -------------------------------------------------------------------------------------------------

local function smooth(share: number): number
	local s = math.clamp(share, 0, 1)
	return s * s * (3 - 2 * s)
end

local function mix(a: number, b: number, share: number): number
	return a + (b - a) * share
end

local function fall(share: number): number -- slow, then faster and faster, like something heavy
	local s = math.clamp(share, 0, 1)
	return s * s
end

-- A part between two joints: `top` and `low` where its own ends are, `right` roughly its right side
local function between(from: Vector3, to: Vector3, up: number, right: Vector3): CFrame
	local axis = (from - to).Unit
	local back = right:Cross(axis)
	back = if back.Magnitude > 1e-3 then back.Unit else V(0, 0, 1)
	local side = axis:Cross(back)
	local middle = from - axis * up
	return CFrame.fromMatrix(middle, side, axis, back)
end

-- The joint in the middle of a limb of two bones; `way` is where it points
local function bent(from: Vector3, to: Vector3, first: number, second: number, way: Vector3): (Vector3, Vector3)
	local line = to - from
	local far = math.max(1e-3, line.Magnitude)
	local most = (first + second) * 0.999
	local ahead = line / far
	if far > most then
		far = most
		to = from + ahead * far
	end
	far = math.max(far, math.abs(first - second) + 1e-3)
	local along = (first * first - second * second + far * far) / (2 * far)
	local out = math.sqrt(math.max(0, first * first - along * along))
	local side = way - ahead * way:Dot(ahead)
	side = if side.Magnitude > 1e-3 then side.Unit else V(0, 0, -1)
	return from + ahead * along + side * out, to
end

-- Postures ------------------------------------------------------------------------------------------------------

function Colossus.Rest(): Posture
	return {
		Drop = 0,
		Lean = 0,
		Roll = 0,
		Twist = 0,
		Nod = 0,
		Turn = 0,
		Aside = 0,
		Tilt = 0,
		Walked = 0,
		Pace = 0,
		Feet = { Left = Vector3.zero, Right = Vector3.zero },
		Loose = 0,
		Swing = { Left = 0, Right = 0 },
		Out = { Left = 0.03, Right = 0.03 },
		Bend = { Left = 0.14, Right = 0.14 },
		Hands = {
			Left = { At = Vector3.zero, Share = 0 },
			Right = { At = Vector3.zero, Share = 0 },
		},
	}
end

-- Clinging to a wall before it. `phase` goes up as it climbs; `held` 0 .. 1 presses close; `blow` 0 .. 1 of a hammer's swing
function Colossus.Cling(phase: number, held: number, blow: number?): Posture
	local posture = Colossus.Rest()
	local reach = math.sin(phase)
	posture.Loose = 1
	posture.Lean = 0.06 + 0.12 * held
	posture.Swing.Left = 2.1 + 0.45 * reach * (1 - held)
	posture.Swing.Right = 2.1 - 0.45 * reach * (1 - held)
	posture.Bend.Left, posture.Bend.Right = 0.35 + 0.4 * held, 0.35 + 0.4 * held
	posture.Out.Left, posture.Out.Right = 0.12, 0.12
	posture.Roll = 0.06 * reach * (1 - held)
	posture.Nod = -0.2 + 0.5 * held
	if blow then
		posture.Swing.Right = 2.9 - 1.7 * blow
		posture.Bend.Right = 0.9 - 0.6 * blow
		posture.Twist = 0.35 * (blow - 0.5)
	end
	return posture
end

-- How long a move takes from its beginning to its end, and until it lands
function Colossus.Length(act: Act): number
	local move = Colossus.Moves[act.Move]
	return move.WindUp + move.Strike + (act.Hold or move.Hold) + move.Recover
end

function Colossus.LandsAt(move: string): number
	return Colossus.Moves[move].WindUp + Colossus.Moves[move].Strike
end

-- The nearest point to `at` that a fist can come down on, and the arm that does it
function Colossus.Aim(at: Vector3): (Vector3, Side)
	local angle = math.clamp(math.atan2(-at.X, -at.Z), -Colossus.SlamAside, Colossus.SlamAside)
	local far = math.clamp(math.sqrt(at.X * at.X + at.Z * at.Z), Colossus.ReachLeast, Colossus.ReachMost)
	local point = V(-math.sin(angle) * far, at.Y, -math.cos(angle) * far)
	return point, if point.X < 0 then "Left" else "Right"
end

-- Where the shoulder of an arm is, for a posture
local function hipsOf(posture: Posture): CFrame
	local tilt = CFrame.Angles(-posture.Tilt, 0, 0)
	return CFrame.new(posture.Aside, 0, 0) * tilt * CFrame.new(0, HIPS - posture.Drop, 0) * CFrame.new(-joints.Root.C1)
end

local function chestOf(posture: Posture, hips: CFrame): CFrame
	return hips
		* CFrame.new(joints.Waist.C0)
		* CFrame.Angles(0, posture.Twist, 0)
		* CFrame.Angles(-posture.Lean, 0, -posture.Roll)
		* CFrame.new(-joints.Waist.C1)
end

local function shoulderOf(chest: CFrame, side: Side): Vector3
	return chest * V(SHOULDER.X * SIGN[side], SHOULDER.Y, 0)
end

-- Bends the body so far that the fist gets to `at`: 0 .. 1 of the most it can
local function stoop(posture: Posture, at: Vector3, side: Side, share: number)
	local yaw = math.clamp(math.atan2(-at.X, -at.Z) * 0.8, -0.95, 0.95)
	-- The arm's own shoulder goes ahead
	local turn = yaw - SIGN[side] * -0.18
	local low, high = 0, 1
	local try = table.clone(posture)
	try.Twist = turn
	for _ = 1, 7 do
		local middle = (low + high) / 2
		try.Lean, try.Drop = 1.12 * middle, 0.85 * middle
		local from = shoulderOf(chestOf(try, hipsOf(try)), side)
		if (at - from).Magnitude > ARM * 0.985 then
			low = middle
		else
			high = middle
		end
	end
	posture.Twist = mix(posture.Twist, turn, share)
	posture.Lean = mix(posture.Lean, 1.12 * high, share)
	posture.Drop = mix(posture.Drop, math.max(posture.Drop, 0.85 * high), share)
	posture.Nod = mix(posture.Nod, -0.35 * high, share)
end

type Doing = (posture: Posture, act: Act, wind: number, strike: number, back: number, seconds: number) -> ()

-- wind: 0..1 of the warning. strike: 0..1 of the blow. back: 1..0 while it recovers.
local DOING: { [string]: Doing } = {
	Slam = function(posture, act, wind, strike, back)
		local side: Side = act.Side or "Right"
		local other: Side = if side == "Left" then "Right" else "Left"
		local at = act.At or V(0, 0, -2)
		local up = smooth(wind) * (1 - fall(strike)) * back
		-- The arm goes up beside the head, and the body leans back under it
		posture.Swing[side] += 2.75 * up
		posture.Out[side] += 0.22 * up
		posture.Bend[side] += 0.5 * up
		posture.Swing[other] -= 0.35 * up
		posture.Lean -= 0.2 * up
		posture.Twist += SIGN[side] * -0.3 * up
		posture.Drop += 0.12 * up
		local down = fall(strike) * back
		if down > 0 then
			stoop(posture, at, side, smooth(down))
			posture.Hands[side] = { At = at + V(0, 0.42, 0), Share = down }
			posture.Swing[other] -= 0.5 * down
		end
	end,
	Sweep = function(posture, act, wind, strike, back)
		local side: Side = act.Side or "Right"
		local sign = SIGN[side]
		local reach = 2.1
		local from, to = -sign * 1.35, sign * 0.9 -- angles to the left
		local angle = mix(from, to, smooth(strike))
		local at = V(-math.sin(angle) * reach, 0.5, -math.cos(angle) * reach)
		local share = smooth(wind) * back
		stoop(posture, at, side, share)
		posture.Hands[side] = { At = at + V(0, 0.25 * (1 - strike), 0), Share = share }
	end,
	Swat = function(posture, act, wind, strike, back)
		local side: Side = act.Side or "Right"
		local at = act.At or V(0, 3, 0)
		local up = smooth(wind) * (1 - fall(strike)) * back
		posture.Swing[side] += 1.2 * up
		posture.Out[side] += 0.7 * up
		posture.Bend[side] += 0.9 * up
		posture.Turn += (if at.X < 0 then 0.5 else -0.5) * smooth(wind) * back
		posture.Nod += (if at.Y < 3 then 0.45 else 0) * smooth(wind) * back
		posture.Lean += (if at.Y < 2.4 then 0.55 else 0) * smooth(wind) * back
		posture.Hands[side] = { At = at, Share = fall(strike) * back }
	end,
	Stomp = function(posture, act, wind, strike, back)
		local side: Side = act.Side or "Right"
		local up = smooth(wind) * (1 - fall(strike)) * back
		posture.Feet[side] += V(0, 0.85 * up, -0.5 * up)
		posture.Aside -= SIGN[side] * 0.42 * up
		posture.Roll -= SIGN[side] * 0.12 * up
		posture.Lean -= 0.1 * up
		posture.Out.Left += 0.4 * up
		posture.Out.Right += 0.4 * up
		local thud = smooth(strike) * back
		posture.Drop += 0.28 * thud
		posture.Lean += 0.22 * thud
	end,
	Shake = function(posture, _, wind, strike, back, seconds)
		local gather = smooth(wind) * (1 - strike) * back
		posture.Drop += 0.15 * smooth(wind) * back
		posture.Lean += 0.3 * gather
		local wild = strike * back
		local turn = math.sin(seconds * 15) * wild
		posture.Twist += 0.42 * turn
		posture.Roll += 0.13 * math.sin(seconds * 15 + 0.7) * wild
		posture.Turn -= 0.3 * turn
		posture.Out.Left += 0.5 * wild
		posture.Out.Right += 0.5 * wild
		posture.Swing.Left += 0.35 * turn
		posture.Swing.Right -= 0.35 * turn
	end,
	Stagger = function(posture, _, _, strike, back, seconds)
		local hit = smooth(strike) * back
		posture.Lean -= 0.28 * hit
		posture.Drop += 0.3 * hit
		posture.Roll += 0.12 * math.sin(seconds * 3.2) * hit
		posture.Nod -= 0.4 * hit
		posture.Out.Left += 0.5 * hit
		posture.Out.Right += 0.5 * hit
		posture.Swing.Left += 0.6 * hit
		posture.Swing.Right += 0.4 * hit
	end,
	Roar = function(posture, _, wind, strike, back, seconds)
		local crouch = smooth(wind) * (1 - smooth(strike)) * back
		local open = smooth(strike) * back
		posture.Lean += 0.3 * crouch - 0.2 * open
		posture.Drop += 0.25 * crouch
		posture.Nod += 0.4 * crouch - 0.5 * open + math.sin(seconds * 40) * 0.015 * open
		posture.Out.Left += 0.75 * open
		posture.Out.Right += 0.75 * open
		posture.Bend.Left += 0.6 * open
		posture.Bend.Right += 0.6 * open
	end,
}

function Colossus.Posture(base: Base, act: Act?, seconds: number): Posture
	local posture = Colossus.Rest()
	posture.Walked, posture.Pace = base.Walked, base.Pace
	local breath = math.sin(base.Time * 1.1)
	posture.Lean += 0.05 + 0.018 * breath
	posture.Drop += 0.05 + 0.012 * breath
	posture.Turn += (base.Look or 0) * 0.6
	posture.Twist += (base.Look or 0) * 0.3
	posture.Nod += base.Nod or 0

	-- Steps: the hips go over the foot that carries, the chest turns against them, arms swing with the other leg
	local phase = base.Walked / Colossus.Stride * math.pi * 2
	local sway = math.sin(phase) * base.Pace
	posture.Aside += 0.13 * math.cos(phase) * base.Pace
	posture.Roll += 0.05 * math.cos(phase) * base.Pace
	posture.Twist += 0.12 * sway
	posture.Drop += (0.06 + 0.05 * math.cos(phase * 2)) * base.Pace
	posture.Lean += 0.08 * base.Pace
	posture.Swing.Left += 0.42 * sway
	posture.Swing.Right -= 0.42 * sway

	local kneel, sit, fallen = smooth(base.Kneel or 0), smooth(base.Sit or 0), fall(base.Fallen or 0)
	if kneel > 0 then
		posture.Drop = mix(posture.Drop, 0.98, kneel)
		posture.Feet.Left += V(-0.12, 0.06, 0.78) * kneel
		posture.Feet.Right += V(0.12, 0.06, 0.78) * kneel
		posture.Lean += 0.1 * kneel
	end
	if sit > 0 then
		posture.Drop = mix(posture.Drop, 1.12, sit)
		posture.Feet.Left += V(-0.42, 0.06, -1.42) * sit
		posture.Feet.Right += V(0.42, 0.06, -1.42) * sit
		posture.Lean += 0.24 * sit
		posture.Nod += 0.42 * sit
		posture.Out.Left += 0.12 * sit
		posture.Out.Right += 0.12 * sit
		posture.Swing.Left += 0.5 * sit
		posture.Swing.Right += 0.5 * sit
	end

	if act and seconds >= 0 then
		local move = Colossus.Moves[act.Move]
		local hold = act.Hold or move.Hold
		if seconds < move.WindUp + move.Strike + hold + move.Recover then
			local wind = math.clamp(seconds / move.WindUp, 0, 1)
			local strike = math.clamp((seconds - move.WindUp) / move.Strike, 0, 1)
			local back = 1 - smooth((seconds - move.WindUp - move.Strike - hold) / move.Recover)
			DOING[act.Move](posture, act, wind, strike, back, seconds)
		end
	end

	local limp = base.Limp
	if limp then
		for _, side in SIDES do
			local share = limp[side] or 0
			if share > 0 then
				posture.Hands[side].Share *= 1 - share
				posture.Swing[side] = mix(posture.Swing[side], 0.05 * sway - posture.Lean * -1, share)
				posture.Out[side] = mix(posture.Out[side], -0.05, share)
				posture.Bend[side] = mix(posture.Bend[side], 0.02, share)
			end
		end
	end
	if fallen > 0 then
		posture.Tilt = 1.45 * fallen
		posture.Loose = math.min(1, fallen * 1.6)
		posture.Drop = mix(posture.Drop, 0.1, fallen)
		posture.Lean = mix(posture.Lean, 0.02, fallen)
		posture.Nod = mix(posture.Nod, -0.3, fallen)
		posture.Swing.Left = mix(posture.Swing.Left, 1.3, fallen)
		posture.Swing.Right = mix(posture.Swing.Right, 0.7, fallen)
		posture.Out.Left = mix(posture.Out.Left, 0.5, fallen)
		posture.Out.Right = mix(posture.Out.Right, 0.6, fallen)
	end
	return posture
end

-- Frames --------------------------------------------------------------------------------------------------------

-- Where a foot of a walking body is, ahead of its place, and how high. The half of its turn that it carries, it goes back
-- exactly as fast as the body goes ahead.
local function stepOf(walked: number, pace: number, side: Side): (number, number)
	local turn = (walked / Colossus.Stride + (if side == "Left" then 0.5 else 0)) % 1
	local half = Colossus.Stride / 4
	if turn < 0.5 then
		return (half - turn * 2 * half * 2) * pace, 0
	end
	local share = (turn - 0.5) * 2
	return (-half + smooth(share) * half * 2) * pace, math.sin(share * math.pi) * 0.42 * pace
end

-- `ground`: how much higher than under its middle the land is at a place beside it, in body units and turned with it
function Colossus.Frames(posture: Posture, ground: ((x: number, z: number) -> number)?): Frames
	local frames: Frames = {}
	local hips = hipsOf(posture)
	if posture.Tilt > 0 then
		-- It lies on its belly, not on its waist
		hips += V(0, 0.95 * math.sin(posture.Tilt), 0)
	end
	local feet: { [Side]: Vector3 } = {} :: any
	local lowest = 0
	for _, side in SIDES do
		local ahead, lift = stepOf(posture.Walked, posture.Pace, side)
		local at = V(STANCE * SIGN[side], 0, -ahead) + posture.Feet[side]
		local land = if ground then math.clamp(ground(at.X, at.Z), -0.8, 0.8) else 0
		feet[side] = at + V(0, lift + land, 0)
		lowest = math.min(lowest, land)
	end
	hips += V(0, lowest * (1 - posture.Loose), 0)
	frames.LowerTorso = hips
	local chest = chestOf(posture, hips)
	frames.UpperTorso = chest
	frames.Head = chest
		* CFrame.new(joints.Neck.C0)
		* CFrame.Angles(0, posture.Turn, 0)
		* CFrame.Angles(-posture.Nod + posture.Lean * 0.55, 0, posture.Roll * 0.5)
		* CFrame.new(-joints.Neck.C1)

	for _, side in SIDES do
		local sign = SIGN[side]
		-- Leg
		local hip = hips * V(STANCE * sign, joints.RightHip.C0.Y, 0)
		local hanging = hip - hips.UpVector * (THIGH + SHIN) * 0.99
		local ankle = (feet[side] + V(0, ANKLE, 0)):Lerp(hanging, posture.Loose)
		local right = hips.RightVector
		local forward = -hips.LookVector:Cross(Vector3.yAxis):Cross(Vector3.yAxis)
		forward = if posture.Loose > 0.5 then hips.LookVector else forward
		local knee, reached = bent(hip, ankle, THIGH, SHIN, forward + V(sign * 0.12, 0, 0))
		frames[side .. "UpperLeg"] = between(hip, knee, joints.RightHip.C1.Y, right)
		frames[side .. "LowerLeg"] = between(knee, reached, joints.RightKnee.C1.Y, right)
		-- The sole lies flat, but for a foot whose shin does (kneeling) or that hangs
		local shin = (knee - reached).Unit
		local flat = CFrame.fromMatrix(Vector3.zero, right, right:Cross(hips.LookVector).Unit)
		local level = CFrame.lookAlong(Vector3.zero, V(hips.LookVector.X, 0, hips.LookVector.Z) + V(0, 1e-4, 0))
		local along = CFrame.fromMatrix(Vector3.zero, right, shin)
		local loose = math.max(posture.Loose, smooth((0.62 - shin.Y) / 0.35))
		local turn = level:Lerp(if posture.Loose > 0.5 then flat else along, loose)
		frames[side .. "Foot"] = turn.Rotation + reached - turn:VectorToWorldSpace(V(0, joints.RightAnkle.C1.Y, 0))

		-- Arm: as it swings, then as far as the hand is wanted somewhere
		local shoulder = shoulderOf(chest, side)
		local arm = chest.Rotation
			* CFrame.Angles(0, 0, sign * posture.Out[side])
			* CFrame.Angles(posture.Swing[side], 0, 0)
		local elbow = shoulder - arm.UpVector * UPPER
		local fore = arm * CFrame.Angles(posture.Bend[side], 0, 0)
		local fist = elbow - fore.UpVector * (LOWER + FIST)
		local hand = posture.Hands[side]
		if hand.Share > 0 then
			local goal = fist:Lerp(hand.At, hand.Share)
			local way = chest:VectorToWorldSpace(V(sign * 1, 0.25, 0.35))
			local free = elbow - (shoulder + fist) / 2
			elbow, fist = bent(shoulder, goal, UPPER, LOWER + FIST, free * (1 - hand.Share) + way * hand.Share)
		end
		local side0 = chest.RightVector
		frames[side .. "UpperArm"] = between(shoulder, elbow, joints.RightShoulder.C1.Y, side0)
		frames[side .. "LowerArm"] = between(elbow, fist, joints.RightElbow.C1.Y, side0)
		local wrist = elbow + (fist - elbow).Unit * LOWER
		frames[side .. "Hand"] = between(wrist, fist, joints.RightWrist.C1.Y, side0)
	end
	return frames
end

-- The middle of a fist, for frames of any size
function Colossus.Fist(frames: Frames, side: Side, scale: number): Vector3
	return frames[side .. "Hand"] * V(0, -0.62 * scale, 0)
end

-- Everything `scale` times as big and standing at `base`: the ground under it, and the way it looks
function Colossus.Place(frames: Frames, base: CFrame, scale: number): Frames
	local placed: Frames = {}
	for name, frame in frames do
		placed[name] = base * (frame.Rotation + frame.Position * scale)
	end
	return placed
end

return table.freeze(Colossus)
