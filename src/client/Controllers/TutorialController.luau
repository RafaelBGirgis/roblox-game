--!strict
-- TutorialController: for a new player's first TutorialSeconds, a glowing beam from the character to the
-- next thing to do, plus a hint banner: buy seeds → plant → harvest → place on a pedestal.
-- Ends early once a Sprout is earning coins, then tells the server it's done.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Economy = require(Shared.Economy)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local UI = require(script.Parent.Parent:WaitForChild("UI"))

local TutorialController = {}

local StateController: any
local HudController: any
local player = Players.LocalPlayer

local beam: Beam
local fromAttachment: Attachment
local toAttachment: Attachment
local anchor: Part
local hint: TextLabel

local function island(): Model?
	local index = player:GetAttribute("PlotIndex")
	local world = workspace:FindFirstChild("World")
	local islands = world and world:FindFirstChild("Islands")
	return if islands and index then islands:FindFirstChild(`Island{index}`) :: Model? else nil
end

-- Returns hint text and the part to point at (nil = done).
local function nextStep(state: Types.PlayerState): (string?, BasePart?)
	local myIsland = island()
	if myIsland == nil then
		return nil, nil
	end
	local soilFolder = myIsland:FindFirstChild("Soil")
	local pedestalFolder = myIsland:FindFirstChild("Pedestals")

	if next(state.Pedestals) ~= nil then
		return nil, nil
	end
	if #state.Inventory > 0 then
		local target = pedestalFolder and pedestalFolder:FindFirstChild("Pedestal1") :: BasePart?
		return "Place your Sprout on a pedestal - it earns coins every second!", target
	end
	for key, record in state.Soil do
		local tile = soilFolder and soilFolder:FindFirstChild(`Soil{key}`) :: BasePart?
		if record.ReadyAt <= workspace:GetServerTimeNow() then
			return "Your Sprout is ripe - harvest it!", tile
		end
		return "Your seed is growing... wait for it to ripen.", tile
	end
	local hasSeeds = next(state.Seeds) ~= nil
	if hasSeeds then
		local unlocked = Economy.UnlockedSoil(state.Upgrades, (state :: any).Perks)
		for i = 1, unlocked do
			if state.Soil[tostring(i)] == nil then
				return "Plant a seed on your soil.", soilFolder and soilFolder:FindFirstChild(`Soil{i}`) :: BasePart?
			end
		end
	end
	local world = workspace:FindFirstChild("World")
	local stall = world and world:FindFirstChild("SeedStall", true)
	return "Buy seeds at the Seed Stall in the hub (use an Updraft or the Hub button).",
		stall and stall:FindFirstChild("Counter") :: BasePart?
end

local function setTarget(part: BasePart?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if part and root then
		fromAttachment.Parent = root
		anchor.CFrame = CFrame.new(part.Position + Vector3.new(0, 3, 0))
		beam.Enabled = true
	else
		beam.Enabled = false
	end
end

function TutorialController.Init(_self: any, controllers: any)
	StateController = controllers.StateController
	HudController = controllers.HudController
end

function TutorialController.Start(_self: any)
	local state = StateController:Wait()
	if state.TutorialDone then
		return
	end

	anchor = Instance.new("Part")
	anchor.Name = "TutorialTarget"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Parent = workspace.CurrentCamera
	toAttachment = Instance.new("Attachment")
	toAttachment.Parent = anchor
	fromAttachment = Instance.new("Attachment")
	beam = Instance.new("Beam")
	beam.Attachment0 = fromAttachment
	beam.Attachment1 = toAttachment
	beam.Width0 = 0.8
	beam.Width1 = 0.8
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 230, 90))
	beam.Transparency = NumberSequence.new(0.2)
	beam.Segments = 20
	beam.CurveSize0 = 4
	beam.Enabled = false
	beam.Parent = anchor

	hint = UI.new("TextLabel", {
		Name = "TutorialHint",
		BackgroundColor3 = Color3.fromRGB(255, 220, 90),
		Size = UDim2.fromOffset(560, 46),
		Position = UDim2.new(0.5, 0, 0, if UI.Touch then 300 else 170),
		AnchorPoint = Vector2.new(0.5, 0),
		Text = "",
		TextColor3 = Color3.fromRGB(40, 30, 10),
		Font = UI.Theme.Font,
		TextScaled = true,
		Parent = HudController:GetGui(),
	}, { UI.Corner(14), UI.Padding(6), UI.Stroke(Color3.new(0, 0, 0), 2) })

	local deadline = os.clock() + GameConfig.TutorialSeconds
	while os.clock() < deadline do
		local text, target = nextStep(StateController.State)
		if text == nil and island() ~= nil then
			break
		end
		hint.Text = text or "Welcome to Sky Orchard!"
		setTarget(target)
		task.wait(0.5)
	end

	hint.Text = "Nice! Pedestals earn coins. Ride an Updraft, glide through Wind Rings and raid other islands!"
	beam.Enabled = false
	Remotes.FireServer("TutorialDone")
	task.wait(6)
	hint:Destroy()
	anchor:Destroy()
	fromAttachment:Destroy()
end

return TutorialController
