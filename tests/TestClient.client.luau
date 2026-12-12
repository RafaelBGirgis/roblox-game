--!strict
-- Generic client helper for multiplayer tests (not part of the Rojo build).
-- The server test sets ReplicatedStorage attribute "TestCmd" to a JSON object:
--   { "UserId": n, "Action": "Fire", "Remote": "TradeOffer", "Args": [...] }
--   { "UserId": n, "Action": "HoldTradePrompt", "Target": targetUserId }
-- Only the named player acts. Install as StarterPlayerScripts.__TestClient.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ScriptContext = game:GetService("ScriptContext")

local player = Players.LocalPlayer
local clientErrors: { string } = {}
ScriptContext.Error:Connect(function(message: string, _trace: string, source: Instance?)
	if source and source:IsDescendantOf(player) then
		table.insert(clientErrors, message)
	end
end)

-- Every toast this client receives, for tests that check notifications.
local notifies: { string } = {}
task.spawn(function()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notify") :: RemoteEvent
	remote.OnClientEvent:Connect(function(message: string)
		table.insert(notifies, message)
	end)
end)

ReplicatedStorage:GetAttributeChangedSignal("TestCmd"):Connect(function()
	local raw = ReplicatedStorage:GetAttribute("TestCmd")
	if typeof(raw) ~= "string" then
		return
	end
	local ok, command = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or command.UserId ~= player.UserId then
		return
	end
	if command.Action == "Fire" then
		local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(command.Remote) :: RemoteEvent
		remote:FireServer(table.unpack(command.Args or {}))
	elseif command.Action == "ReportUI" then
		local hud = player.PlayerGui:FindFirstChild("SkyOrchardHud")
		local panel = hud and hud:FindFirstChild("Panel")
		local rows = 0
		local title = ""
		if panel then
			for _, child in panel.List:GetChildren() do
				if child:IsA("Frame") then
					rows += 1
				end
			end
			local label = panel:FindFirstChild("Title")
			title = if label and label:IsA("TextLabel") then label.Text else ""
		end
		local diag = ReplicatedStorage:FindFirstChild("__TestDiag") :: RemoteEvent?
		if diag then
			diag:FireServer({
				PanelVisible = panel ~= nil and panel.Visible,
				Title = title,
				Rows = rows,
				Errors = clientErrors,
				Notifies = notifies,
			})
		end
	elseif command.Action == "HoldPrompt" then
		-- Path: names from workspace down to the ProximityPrompt
		local inst: Instance? = workspace
		for _, name in command.Path do
			inst = inst and inst:FindFirstChild(name)
		end
		if inst and inst:IsA("ProximityPrompt") then
			-- A prompt can only be held while it is on screen, so look at it like a player would.
			local camera = workspace.CurrentCamera
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local parent = inst.Parent
			if camera and root and parent and parent:IsA("BasePart") then
				camera.CameraType = Enum.CameraType.Scriptable
				local back = (root.Position - parent.Position).Unit
				camera.CFrame = CFrame.lookAt(root.Position + back * 10 + Vector3.new(0, 6, 0), parent.Position)
				task.wait(0.3)
			end
			inst:InputHoldBegin()
			task.wait(inst.HoldDuration + 0.3)
			inst:InputHoldEnd()
			if camera then
				camera.CameraType = Enum.CameraType.Custom
			end
		end
	elseif command.Action == "HoldTradePrompt" then
		local target = Players:GetPlayerByUserId(command.Target)
		local root = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
		local prompt = root and root:FindFirstChild("TradePrompt") :: ProximityPrompt?
		if prompt then
			-- A prompt can only be held while it is on screen, so look at the other player first.
			local camera = workspace.CurrentCamera
			local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if camera and myRoot and root and root:IsA("BasePart") then
				camera.CameraType = Enum.CameraType.Scriptable
				local back = (myRoot.Position - root.Position).Unit
				camera.CFrame = CFrame.lookAt(myRoot.Position + back * 10 + Vector3.new(0, 6, 0), root.Position)
				task.wait(0.3)
			end
			prompt:InputHoldBegin()
			task.wait(prompt.HoldDuration + 0.3)
			prompt:InputHoldEnd()
			if camera then
				camera.CameraType = Enum.CameraType.Custom
			end
		else
			warn("[TestClient] trade prompt not found")
		end
	end
end)
