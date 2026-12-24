--!strict
-- The part of BodyService that only the owner of a body can do: which states its Humanoid may enter.
local Players = game:GetService("Players")

local player = Players.LocalPlayer

local BodyController = { Priority = 15 }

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
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
end

return BodyController
