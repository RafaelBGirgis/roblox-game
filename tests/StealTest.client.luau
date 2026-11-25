--!strict
-- Client half of the 2-player steal test (see StealTest.server.luau). When the server names this player,
-- hold the Steal prompt on the given pedestal like a real player would.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

ReplicatedStorage:GetAttributeChangedSignal("StealTestCmd"):Connect(function()
	local command = ReplicatedStorage:GetAttribute("StealTestCmd")
	if typeof(command) ~= "string" then
		return
	end
	-- Studio test players have negative UserIds, so allow a sign.
	local userId, plotIndex, pedestalIndex = string.match(command, "^(%-?%d+)|(%d+)|(%d+)|")
	if tonumber(userId) ~= player.UserId then
		return
	end
	local island = workspace:WaitForChild("World"):WaitForChild("Islands"):WaitForChild(`Island{plotIndex}`, 5)
	local pedestal = island and island:WaitForChild("Pedestals"):WaitForChild(`Pedestal{pedestalIndex}`, 5)
	local prompt = pedestal and pedestal:WaitForChild("StealPrompt", 5) :: ProximityPrompt?
	if prompt == nil then
		warn("[StealTestClient] prompt not found")
		return
	end
	task.wait(0.3)
	local triggered = false
	local connection = (prompt :: ProximityPrompt).Triggered:Connect(function()
		triggered = true
	end)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local before = string.format(
		"enabled=%s active=%s audience=%s dist=%.1f maxDist=%.1f",
		tostring(prompt.Enabled),
		tostring(prompt:GetAttribute("Active")),
		tostring(prompt:GetAttribute("Audience")),
		if root and pedestal then (root.Position - (pedestal :: BasePart).Position).Magnitude else -1,
		prompt.MaxActivationDistance
	)
	prompt:InputHoldBegin()
	task.wait(prompt.HoldDuration + 0.4)
	prompt:InputHoldEnd()
	task.wait(0.2)
	connection:Disconnect()
	local diag = ReplicatedStorage:FindFirstChild("__StealTestDiag") :: RemoteEvent?
	if diag then
		diag:FireServer(`{before} triggeredLocally={triggered}`)
	end
end)
