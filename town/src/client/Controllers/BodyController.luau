--!strict
-- The parts of BodyService that only clients can do: which states the player's own Humanoid may enter, and keeping
-- every giant's feet on the ground, standing or sitting.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local BodyController = { Priority = 15 }

local HOST_TAG = "TownHost"
local SIDES = { "Left", "Right" }
local corrected: { [Instance]: CFrame } = {} -- hip joint -> the pose this script last wrote

-- After Model:ScaleTo the engine multiplies how far an animation moves the hips by the scale twice (measured: an idle
-- that dips 0.1 at scale 1 dips 1.74 at scale 4, not 0.4). That buries the feet, so one of the two is taken out again.
local function plantHips(host: Instance)
	local hips = host:FindFirstChild("LowerTorso")
	local joint = (hips and hips:FindFirstChild("Root")) :: any
	if joint == nil or not (joint:IsA("AnimationConstraint") or joint:IsA("Motor6D")) then
		return
	end
	local pose = joint.Transform :: CFrame
	-- A pose that is still ours was not animated anew this frame
	if pose ~= corrected[joint] then
		joint.Transform = pose.Rotation + pose.Position / (host :: Model):GetScale()
		corrected[joint] = joint.Transform
	end
end

-- Roblox's sitting pose is made for chairs: the lower legs hang down, which puts them under the grass
local function stretchLegs(host: Instance)
	for _, side in SIDES do
		local shin = host:FindFirstChild(side .. "LowerLeg")
		local knee = (shin and shin:FindFirstChild(side .. "Knee")) :: any
		if knee and (knee:IsA("AnimationConstraint") or knee:IsA("Motor6D")) then
			knee.Transform = CFrame.identity
		end
	end
end

local function plantFeet()
	for _, host in CollectionService:GetTagged(HOST_TAG) do
		plantHips(host)
		if host:GetAttribute("Sitting") == true then
			stretchLegs(host)
		end
	end
	for joint in corrected do
		if not joint:IsDescendantOf(workspace) then
			corrected[joint] = nil
		end
	end
end

local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 15)
	if not (humanoid and humanoid:IsA("Humanoid")) then
		return
	end
	-- A giant that trips would shake the town for nothing
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)

	local function onSitting()
		local sitting = character:GetAttribute("Sitting") == true
		-- Jumping would play the standing pose on a body that is still held in place
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, not sitting)
		if sitting then
			humanoid.Sit = true
		elseif humanoid.Sit then
			humanoid.Sit = false
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end
	character:GetAttributeChangedSignal("Sitting"):Connect(onSitting)
	onSitting()
end

function BodyController:Start()
	RunService.PreSimulation:Connect(plantFeet) -- after animation, before the pose is used
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
end

return BodyController
