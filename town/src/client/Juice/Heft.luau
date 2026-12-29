--!strict
-- The weight in a golem's body, on top of whatever animation plays: it sinks into its knees under every step and landing,
-- shifts over the foot that carries it, leans into a start and rocks after a stop, its chest and arms follow late. The feet
-- stay where the animation put them. Numbers are in Config/HeftConfig.
--
-- Joints are written once a frame, after the animations. An animation does not always pose anew in every frame, so Undo first
-- takes back what is left of the last frame.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Golem = require(Shared.Golem)
local GolemShape = require(Shared.Config.GolemShape)
local HeftConfig = require(Shared.Config.HeftConfig)

local HeftRules = require(script.Parent.HeftRules)

type Motor = Motor6D -- or an AnimationConstraint, which has a Transform just the same
type Joint = { Motor: Motor, C0: Vector3, C1: Vector3, Base: CFrame, Wrote: CFrame? }
type Body = {
	Root: BasePart,
	Joints: { [string]: Joint },
	Weight: number, -- 0..1, how much of all this shows
	Sink: HeftRules.Spring,
	Sway: HeftRules.Spring,
	Lean: HeftRules.Spring,
	Twist: HeftRules.Spring,
	Arm: { [string]: CFrame }, -- where the shoulders hang now
	Slow: Vector3, -- the speed it was used to, in its own axes
	Look: Vector3,
	Crouch: number,
	Dip: number, -- 0..1, since the last step
}

local SINK, SWAY, LEAN, TWIST, ARMS =
	HeftConfig.Sink, HeftConfig.Sway, HeftConfig.Lean, HeftConfig.Twist, HeftConfig.Arms
local SIDES: { [string]: number } = { Left = -1, Right = 1 }

local Heft = {}

local bodies: { [Model]: Body } = {}

-- 0 for a small golem, 1 for a full-grown one
local function growth(scale: number): number
	return math.clamp((scale - HeftConfig.SmallScale) / (HeftConfig.BigScale - HeftConfig.SmallScale), 0, 1)
end

function Heft.Mix(pair: { number }, scale: number): number
	return pair[1] + (pair[2] - pair[1]) * growth(scale)
end

-- Big things swing slower
local function pace(scale: number): number
	return math.sqrt(HeftConfig.SmallScale / math.max(1, scale))
end

local function read(host: Model): Body?
	local root = host:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return nil
	end
	local joints: { [string]: Joint } = {}
	for _, shape in GolemShape.Joints do
		local part = host:FindFirstChild(shape.Part)
		local motor = part and part:FindFirstChild(shape.Name)
		if motor == nil or not (motor:IsA("Motor6D") or motor:IsA("AnimationConstraint")) then
			return nil -- still arriving, or not a body that walks
		end
		joints[shape.Name] =
			{ Motor = motor :: any, C0 = shape.C0, C1 = shape.C1, Base = CFrame.identity, Wrote = nil :: CFrame? }
	end
	return {
		Root = root,
		Joints = joints,
		Weight = 0,
		Sink = HeftRules.Spring(),
		Sway = HeftRules.Spring(),
		Lean = HeftRules.Spring(),
		Twist = HeftRules.Spring(),
		Arm = {},
		Slow = Vector3.zero,
		Look = root.CFrame.LookVector,
		Crouch = 0,
		Dip = 0,
	}
end

-- Before anything else looks at the joints in a frame
function Heft.Undo()
	for host, body in bodies do
		if not host:IsDescendantOf(workspace) then
			bodies[host] = nil
			continue
		end
		for _, joint in body.Joints do
			if joint.Wrote and joint.Motor.Transform == joint.Wrote then
				joint.Motor.Transform = joint.Base
			end
			joint.Wrote = nil
		end
	end
end

local function write(joint: Joint, turn: CFrame)
	joint.Motor.Transform = turn
	joint.Wrote = joint.Motor.Transform -- as the engine keeps it
end

-- Where the lower end of a joint is, in units; its Transform's position is in studs
local function follow(from: CFrame, joint: Joint, turn: CFrame, scale: number): CFrame
	return from * CFrame.new(joint.C0) * (turn.Rotation + turn.Position / scale) * CFrame.new(-joint.C1)
end

-- Bends a leg so that its foot stays where the animation has it although the hips have moved
local function plant(body: Body, side: string, hips: CFrame, moved: CFrame, scale: number)
	local hip, knee, ankle = body.Joints[side .. "Hip"], body.Joints[side .. "Knee"], body.Joints[side .. "Ankle"]
	local thigh = follow(hips, hip, hip.Base, scale)
	local shin = follow(thigh, knee, knee.Base, scale)
	local foot = follow(shin, ankle, ankle.Base, scale)
	local upper, lower = hip.C1.Y - knee.C0.Y, knee.C1.Y - ankle.C0.Y

	local top = moved * hip.C0
	local way = shin * ankle.C0 - top
	if way.Magnitude < 0.05 then
		return
	end
	local line = way.Unit
	local bend, reach = HeftRules.Knee(upper, lower, way.Magnitude)
	local right = thigh.RightVector
	local across = (right - line * line:Dot(right)).Unit
	local down = CFrame.fromAxisAngle(across, bend) * line -- the knee goes forwards
	local below = (line * reach - down * upper).Unit
	local newThigh = CFrame.fromMatrix(Vector3.zero, across, -down)
	local newShin = CFrame.fromMatrix(Vector3.zero, across, -below)

	write(hip, moved.Rotation:ToObjectSpace(newThigh) + hip.Base.Position)
	write(knee, newThigh:ToObjectSpace(newShin) + knee.Base.Position)
	write(ankle, newShin:ToObjectSpace(foot.Rotation) + ankle.Base.Position)
end

-- How much higher the left foot is than the right one, as the animation has them
local function lifted(body: Body, hips: CFrame, scale: number): number
	local heights: { [string]: number } = {}
	for side in SIDES do
		local at = hips
		for _, name in { "Hip", "Knee", "Ankle" } do
			local joint = body.Joints[side .. name]
			at = follow(at, joint, joint.Base, scale)
		end
		heights[side] = at.Y
	end
	return heights.Left - heights.Right
end

-- Every frame, after the limbs were kept clear of the towns. `shown`: false while the body has to keep still.
function Heft.Step(host: Model, scale: number, shown: boolean, dt: number)
	local known = bodies[host]
	if known == nil or known.Root.Parent ~= host then
		known = read(host)
		bodies[host] = known :: any
	end
	if known == nil then
		return
	end
	local body = known :: Body
	dt = math.min(dt, 0.1)
	body.Weight = math.clamp(body.Weight + (if shown then dt else -dt) / HeftConfig.FadeSeconds, 0, 1)
	body.Dip = math.max(0, body.Dip - dt / Heft.Mix(HeftConfig.Move.DipSeconds, scale))

	-- How it moves, in its own axes and in units a second
	local root = body.Root
	local velocity = root.CFrame:VectorToObjectSpace(root.AssemblyLinearVelocity) / scale
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local look = root.CFrame.LookVector
	local turned = math.atan2(body.Look.Z * look.X - body.Look.X * look.Z, body.Look.X * look.X + body.Look.Z * look.Z)
	body.Look = look
	if math.abs(turned) > 1 then
		turned, body.Slow = 0, flat -- put somewhere else
	end
	local turning = math.clamp(-turned / math.max(dt, 1 / 240), -4, 4) -- to the left, radians a second
	local slowness = pace(scale)
	body.Slow = body.Slow:Lerp(flat, 1 - math.exp(-dt * slowness / LEAN.Remember))
	local rush = math.clamp((body.Slow.Z - flat.Z) / 2, -1, 1) -- 1: getting going, -1: stopping
	local going = math.clamp(flat.Magnitude / 2, 0, 1)

	if body.Weight <= 0 then
		table.clear(body.Arm)
		for _, spring in { body.Sink, body.Sway, body.Lean, body.Twist } do
			spring.At, spring.Speed = 0, 0
		end
		return
	end

	for _, joint in body.Joints do
		joint.Base = joint.Motor.Transform
	end
	local joints, weight = body.Joints, body.Weight
	local hips = follow(CFrame.identity, joints.Root, joints.Root.Base, scale)
	local carried = math.clamp(lifted(body, hips, scale) / HeftConfig.LiftFull, -1, 1) * going -- 1: by the right foot

	local sink =
		HeftRules.Swing(body.Sink, SINK.Bent * going + body.Crouch * SINK.Jump, SINK.Quick * slowness, SINK.Damping, dt)
	local sway = HeftRules.Swing(body.Sway, carried, SWAY.Quick * slowness, SWAY.Damping, dt)
	local lean = HeftRules.Swing(body.Lean, rush * LEAN.Degrees, LEAN.Quick * slowness, LEAN.Damping, dt)
	lean = math.rad(math.clamp(lean, -LEAN.Most, LEAN.Most)) * weight
	local twist = HeftRules.Swing(
		body.Twist,
		math.clamp(math.deg(turning) * TWIST.Share, -TWIST.Most, TWIST.Most),
		TWIST.Quick * slowness,
		TWIST.Damping,
		dt
	)
	twist = math.rad(math.clamp(twist, -TWIST.Most, TWIST.Most)) * weight
	sink = math.clamp(sink, 0, SINK.Most) * weight
	sway *= weight

	-- The hips
	local moved = CFrame.new(sway * SWAY.Aside, -sink, 0) * hips
	write(
		joints.Root,
		(CFrame.new(-joints.Root.C0) * moved * CFrame.new(joints.Root.C1)).Rotation
			+ joints.Root.Base.Position
			+ Vector3.new(sway * SWAY.Aside, -sink, 0) * scale
	)
	for side in SIDES do
		plant(body, side, hips, moved, scale)
	end

	-- The chest: forwards is a turn below zero. It hangs behind the hips in a turn and tips into it.
	local roll = -math.rad(SWAY.Roll) * sway + twist * (TWIST.Roll / TWIST.Most) * going
	local tilt = CFrame.Angles(-lean, 0, 0) * CFrame.Angles(0, -twist, roll)
	write(joints.Waist, tilt * joints.Waist.Base)
	write(
		joints.Neck,
		CFrame.Angles(lean * HeftConfig.HeadShare, twist * HeftConfig.HeadShare, -roll * HeftConfig.HeadShare)
			* joints.Neck.Base
	)

	-- The arms
	local alpha = 1 - math.exp(-dt * ARMS.Quick * slowness)
	for side, sign in SIDES do
		local shoulder = joints[side .. "Shoulder"]
		local goal = shoulder.Base.Rotation
		local hang = (body.Arm[side] or goal):Lerp(goal, alpha)
		body.Arm[side] = hang
		local turn = CFrame.Angles(lean * ARMS.Drag, 0, 0) * goal:Lerp(hang, weight) + shoulder.Base.Position
		write(shoulder, Golem.Limit("Shoulder", turn, sign))
	end
end

-- A foot has come down, `hard` 0..1
function Heft.Footfall(host: Model, scale: number, hard: number)
	local body = bodies[host]
	if body then
		local slowness = pace(scale)
		HeftRules.Knock(body.Sink, SINK.Step * hard, SINK.Quick * slowness, SINK.Damping)
		HeftRules.Knock(body.Lean, LEAN.Step * hard, LEAN.Quick * slowness, LEAN.Damping)
		body.Dip = 1
	end
end

-- It has landed on both, `hard` 0..1
function Heft.Land(host: Model, scale: number, hard: number)
	local body = bodies[host]
	if body then
		local slowness = pace(scale)
		local deep = SINK.Land[1] + (SINK.Land[2] - SINK.Land[1]) * hard
		HeftRules.Knock(body.Sink, deep, SINK.Quick * slowness, SINK.Damping)
		HeftRules.Knock(body.Lean, LEAN.Land * hard, LEAN.Quick * slowness, LEAN.Damping)
		body.Dip = 1
	end
end

-- 0..1, how far it bends its knees for a jump
function Heft.Crouch(host: Model, share: number)
	local body = bodies[host]
	if body then
		body.Crouch = share
	end
end

-- 1 as a foot comes down, 0 a moment later
function Heft.Dip(host: Model): number
	local body = bodies[host]
	return if body then body.Dip else 0
end

return table.freeze(Heft)
