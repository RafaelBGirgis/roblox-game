--!strict
-- Knockback: pushes a character's root part sideways for a moment.
-- Setting AssemblyLinearVelocity once is not enough - a walking Humanoid cancels it almost immediately -
-- so the horizontal push is held by a LinearVelocity constraint for `seconds`, while the upward kick is a
-- plain velocity so gravity still applies. Call it on whichever machine simulates the character: the
-- victim's client for players, the server for bots.
local Knockback = {}

function Knockback.Apply(root: BasePart, velocity: Vector3, seconds: number)
	local existing = root:FindFirstChild("GustPush")
	if existing then
		existing:Destroy()
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "GustPush"
	attachment.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = attachment
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	push.PrimaryTangentAxis = Vector3.new(1, 0, 0)
	push.SecondaryTangentAxis = Vector3.new(0, 0, 1)
	push.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
	push.MaxForce = 1e6
	push.Parent = attachment
	local current = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(current.X, math.max(current.Y, 0) + velocity.Y, current.Z)
	task.delay(seconds, function()
		attachment:Destroy()
	end)
end

return Knockback
