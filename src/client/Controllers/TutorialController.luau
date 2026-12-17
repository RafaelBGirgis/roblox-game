--!strict
-- TutorialController: walks a new player through one whole round, so there is never a moment without a next step:
-- plant, plant the other seed while the first grows, harvest, place, buy more in the hub, come home, plant again.
-- A banner says what to do, a beam points at it, and the Home / Hub button pulses when it is the way there. The rest of
-- the HUD appears when the round is complete (HudController:SetStage).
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

type Step = {
	Text: string,
	Target: BasePart?, -- what the beam points at
	Button: string?, -- "Home" or "Hub", when that is the way there
}

local HOME_RANGE = 70 -- studs from the spawn pad that count as being at home
local shopping = false -- reached the "buy more seeds" step

local function distanceTo(part: BasePart?): number
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root and part then (root.Position - part.Position).Magnitude else math.huge
end

-- The next thing to do, or nil once the round is complete.
local function nextStep(state: Types.PlayerState, myIsland: Model): Step?
	local soilFolder = myIsland:FindFirstChild("Soil")
	local pedestalFolder = myIsland:FindFirstChild("Pedestals")
	local atHome = distanceTo(myIsland:FindFirstChild("SpawnPad") :: BasePart?) < HOME_RANGE
	local hasSeeds = next(state.Seeds) ~= nil

	local growing: BasePart? = nil
	for key, record in state.Soil do
		local tile = soilFolder and soilFolder:FindFirstChild(`Soil{key}`) :: BasePart?
		if record.ReadyAt <= workspace:GetServerTimeNow() then
			if shopping then
				return nil -- bought, came home, planted and grew: that is the whole game
			end
			return { Text = "It's ripe - harvest it!", Target = tile }
		end
		growing = tile
	end
	if shopping and growing then
		return nil
	end

	if #state.Inventory > 0 then
		for i = 1, GameConfig.TutorialPedestals do
			if state.Pedestals[tostring(i)] == nil then
				local target = pedestalFolder and pedestalFolder:FindFirstChild(`Pedestal{i}`) :: BasePart?
				local text = if next(state.Pedestals) == nil
					then "Put it on a pedestal - it earns coins every second!"
					else "Put this one on a pedestal too!"
				return { Text = text, Target = target }
			end
		end
	end

	if hasSeeds then
		if not atHome then
			return { Text = "Great! Tap Home and plant your new seeds.", Button = "Home" }
		end
		for i = 1, Economy.UnlockedSoil(state.Upgrades, (state :: any).Perks) do
			if state.Soil[tostring(i)] == nil then
				local target = soilFolder and soilFolder:FindFirstChild(`Soil{i}`) :: BasePart?
				local text = if growing
					then "Plant your other seed while that one grows!"
					elseif shopping then "Plant your new seeds!"
					else "Plant a seed in your soil!"
				return { Text = text, Target = target }
			end
		end
	end

	if growing then
		return { Text = "Your seed is growing - almost there...", Target = growing }
	end

	-- Nothing left to plant, grow or place: this is where players used to be left alone.
	shopping = true
	local world = workspace:FindFirstChild("World")
	local stall = world and world:FindFirstChild("SeedStall", true)
	local counter = stall and stall:FindFirstChild("Counter") :: BasePart?
	if distanceTo(counter) < 150 then
		return { Text = "Buy a few seeds at the Seed Stall!", Target = counter }
	end
	return { Text = "Time to grow more! Tap Hub to buy seeds.", Button = "Hub" }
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
		HudController:SetStage(2)
		return
	end
	HudController:SetStage(0)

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
		BackgroundColor3 = Color3.fromRGB(255, 226, 110),
		Size = UDim2.fromOffset(if UI.Touch then 440 else 560, 46),
		LayoutOrder = 5,
		Text = "",
		TextColor3 = UI.Theme.Ink,
		Font = UI.Theme.Font,
		TextScaled = true,
		Parent = HudController:GetTopStack(),
	}, { UI.Corner(23), UI.Padding(7), UI.Stroke(UI.Theme.Ink, 2) })

	local deadline = os.clock() + GameConfig.TutorialSeconds
	while os.clock() < deadline do
		local myIsland = island()
		local step = if myIsland then nextStep(StateController.State, myIsland) else nil
		if myIsland and step == nil then
			break
		end
		hint.Text = if step then step.Text else "Welcome to Sky Orchard!"
		setTarget(if step then step.Target else nil)
		if step and step.Button then
			HudController:SetStage(1)
		end
		HudController:Highlight(if step then step.Button else nil)
		task.wait(0.25)
	end

	HudController:Highlight(nil)
	HudController:SetStage(2)
	beam.Enabled = false
	Remotes.FireServer("TutorialDone")
	hint.Text = "You've got it! Fill your pedestals, then save up for rarer seeds."
	task.wait(7)
	hint:Destroy()
	anchor:Destroy()
	fromAttachment:Destroy()
end

return TutorialController
