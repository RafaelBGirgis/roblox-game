--!strict
-- What a giant's arms and legs do for a move. The joints are turned on this screen only, after his walking animation
-- has had its say, so no animation assets are needed. Bodies without these joints simply don't pose.
local RunService = game:GetService("RunService")

export type Pose = "Shove" | "Stomp" | "Throw" | "Brace" | "Dizzy" | "Cheer"

type Playing = { Name: Pose, Started: number, Length: number }

local Poses = {}

-- Joint → the body part it sits in
local JOINTS = {
	RightShoulder = "RightUpperArm",
	LeftShoulder = "LeftUpperArm",
	RightElbow = "RightLowerArm",
	LeftElbow = "LeftLowerArm",
	RightHip = "RightUpperLeg",
	RightKnee = "RightLowerLeg",
	Waist = "UpperTorso",
}

local playing: { [Model]: Playing } = {}

local function turn(x: number, y: number?, z: number?): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y or 0), math.rad(z or 0))
end

local function set(host: Model, joint: string, goal: CFrame, weight: number)
	local part = host:FindFirstChild(JOINTS[joint])
	local found = if part then part:FindFirstChild(joint) else nil
	if found and (found:IsA("Motor6D") or found:IsA("AnimationConstraint")) then
		local motor = found :: any
		motor.Transform = motor.Transform:Lerp(goal, weight)
	end
end

local function between(age: number, from: number, to: number): number
	return math.clamp((age - from) / (to - from), 0, 1)
end

local function apply(host: Model, pose: Playing, now: number)
	local age, left = now - pose.Started, pose.Started + pose.Length - now
	local weight = math.min(1, age / 0.05, math.max(0, left) / 0.15)
	if pose.Name == "Shove" then
		-- Back a little, then both hands forward
		local out = between(age, 0.05, 0.14)
		local arm = -25 + 110 * out
		for _, side in { "Right", "Left" } do
			set(host, side .. "Shoulder", turn(arm), weight)
			set(host, side .. "Elbow", turn(55 * (1 - out)), weight)
		end
		set(host, "Waist", turn(-14 * out), weight)
	elseif pose.Name == "Stomp" then
		-- The knee comes up during the wind-up and goes down at its end
		local down = between(left, 0.12, 0.2)
		set(host, "RightHip", turn(80 * down), weight)
		set(host, "RightKnee", turn(-85 * down), weight)
		set(host, "RightShoulder", turn(0, 0, 35 * down), weight)
		set(host, "LeftShoulder", turn(0, 0, -35 * down), weight)
	elseif pose.Name == "Throw" then
		set(host, "RightShoulder", turn(85), weight)
		set(host, "RightElbow", turn(0), weight)
	elseif pose.Name == "Brace" then
		set(host, "RightShoulder", turn(75, 0, -24), weight)
		set(host, "LeftShoulder", turn(75, 0, 24), weight)
		set(host, "RightElbow", turn(70), weight)
		set(host, "LeftElbow", turn(70), weight)
		set(host, "Waist", turn(-10), weight)
	elseif pose.Name == "Dizzy" then
		set(host, "Waist", turn(-22 + math.sin(now * 4) * 5, 0, math.cos(now * 3) * 9), weight)
		set(host, "RightShoulder", turn(12), weight)
		set(host, "LeftShoulder", turn(12), weight)
	elseif pose.Name == "Cheer" then
		local wave = math.sin(now * 12) * 12
		set(host, "RightShoulder", turn(80 + wave), weight)
		set(host, "LeftShoulder", turn(80 - wave), weight)
	end
end

function Poses.Play(host: Model, name: Pose, seconds: number)
	playing[host] = { Name = name, Started = os.clock(), Length = seconds }
end

-- Ends the pose, if it is still this one.
function Poses.Stop(host: Model, name: Pose)
	local pose = playing[host]
	if pose and pose.Name == name then
		pose.Length = math.min(pose.Length, os.clock() - pose.Started + 0.15)
	end
end

function Poses.Start()
	-- Stepped comes after the Animator and before physics.
	RunService.Stepped:Connect(function()
		local now = os.clock()
		for host, pose in playing do
			if now >= pose.Started + pose.Length or host.Parent == nil then
				playing[host] = nil
			else
				apply(host, pose, now)
			end
		end
	end)
end

return Poses
