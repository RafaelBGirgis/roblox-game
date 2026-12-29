--!strict
-- He walks past the player's golem on his way to the castle. So the camera turns round the golem by itself until the giant is
-- in view behind it. Whoever turns the camera by hand has it for a while.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GiantsConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.Modes.Giants)

export type Look = {
	Aim: (him: Vector3?, mine: Vector3?) -> (), -- nil: nothing to turn to
	Destroy: () -> (),
}

local LOOK = GiantsConfig.Show.Look
local STEP = "GiantsLook"

local Look = {}

local function yawOf(way: Vector3): number
	return math.atan2(-way.X, -way.Z)
end

local function apart(from: number, to: number): number
	return (to - from + math.pi) % (2 * math.pi) - math.pi
end

function Look.new(): Look
	local him: Vector3?, mine: Vector3? = nil, nil
	local last: number? = nil -- where the camera looked after the last frame
	local freeAt = 0 -- until then the player's own hand counts
	local turning = false

	-- Before Roblox' own camera, which goes on from wherever the camera looks
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value - 1, function(dt: number)
		local camera = workspace.CurrentCamera
		if camera == nil or camera.CameraType ~= Enum.CameraType.Custom then
			last = nil
			return
		end
		local yaw = yawOf(camera.CFrame.LookVector)
		if last and math.abs(apart(last, yaw)) > LOOK.Hand then
			freeAt = os.clock() + LOOK.Rest
			turning = false
		end
		last = yaw
		local goal, golem = him, mine
		if goal == nil or golem == nil or os.clock() < freeAt then
			return
		end
		local way = Vector3.new(goal.X - golem.X, 0, goal.Z - golem.Z)
		if way.Magnitude < LOOK.Near then
			return -- he stands over the golem: no side is better
		end
		local off = apart(yaw, yawOf(way))
		turning = math.abs(off) > (if turning then LOOK.Until else LOOK.From)
		if turning then
			local turn = math.clamp(off, -1, 1) * math.min(1, dt * LOOK.Speed)
			camera.CFrame = CFrame.new(golem) * CFrame.Angles(0, turn, 0) * CFrame.new(-golem) * camera.CFrame
			last = yawOf(camera.CFrame.LookVector)
		end
	end)

	return {
		Aim = function(giant: Vector3?, golem: Vector3?)
			him, mine = giant, golem
		end,
		Destroy = function()
			RunService:UnbindFromRenderStep(STEP)
		end,
	}
end

return Look
