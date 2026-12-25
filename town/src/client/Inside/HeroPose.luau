--!strict
-- Keeps the limbs of the player's own hero where its figure has room for them (HeroLook.Turn), whatever Roblox's animations
-- ask for. Nobody else is near enough to see this hero: every stage has one player.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HeroLook = require(ReplicatedStorage.Shared.HeroLook)

local HeroPose = {}

local LIMBS: { [string]: string } = {
	LeftHip = "LeftUpperLeg",
	RightHip = "RightUpperLeg",
	LeftShoulder = "LeftUpperArm",
	RightShoulder = "RightUpperArm",
}
local written: { [string]: CFrame } = {} -- the turn this script last wrote, by joint

-- Every frame, after the animations and before their poses are used
function HeroPose.Step(character: Model?)
	local kit = if character then character:FindFirstChild(HeroLook.Folder) else nil
	local kind = if kit and kit:GetAttribute("Meshed") == true then kit:GetAttribute("Kind") else nil
	if character == nil or type(kind) ~= "string" then
		return
	end
	for name, part in LIMBS do
		local limb = character:FindFirstChild(part)
		local joint = (limb and limb:FindFirstChild(name)) :: any
		if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
			local turn = joint.Transform :: CFrame
			-- A turn that is still ours was not animated anew this frame
			if turn ~= written[name] then
				joint.Transform = HeroLook.Turn(kind, name, turn)
				written[name] = joint.Transform
			end
		end
	end
end

return table.freeze(HeroPose)
