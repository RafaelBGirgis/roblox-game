--!strict
-- TipsController: one-time contextual tips for mechanics the tutorial doesn't cover (gliding, Wind Rings,
-- the Bloom Shield, stealing, weather). Each tip shows once per player — the server remembers it in the
-- profile (TipSeen remote) — as a small card with a "Got it" button. Tips queue so only one shows at a time.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local UI = require(script.Parent.Parent:WaitForChild("UI"))

local Theme = UI.Theme
local player = Players.LocalPlayer

local TipsController = {}

local StateController: any
local HudController: any

local dropKey = if UserInputService.TouchEnabled then "tap Jump" else "press Space"

local TIPS: { [string]: { Title: string, Text: string } } = {
	Glide = {
		Title = "You're gliding!",
		Text = `Steer with your movement controls. Fly through glowing Wind Rings for a speed boost, and {dropKey} to drop onto an island.`,
	},
	Shield = {
		Title = "Bloom Shield",
		Text = "Your free shield ended. The Bloom Shield charges over time and every time you harvest - raise it when thieves come near (at least 25%).",
	},
	Steal = {
		Title = "Stealing",
		Text = "Hold the Steal prompt to grab this Sprout, then glide it back to your own island. Anyone who touches you makes you drop it!",
	},
	Weather = {
		Title = "Weather",
		Text = "Weather can mutate Sprouts that are still growing into rarer, pricier versions. Plant before the next storm!",
	},
}

local seenLocally: { [string]: boolean } = {}
local queue: { string } = {}
local showing = false

local function hasSeen(id: string): boolean
	local state = StateController.State
	return seenLocally[id] == true or (state ~= nil and state.TipsSeen ~= nil and state.TipsSeen[id] == true)
end

local function showNext()
	if showing or #queue == 0 then
		return
	end
	local id = table.remove(queue, 1) :: string
	local tip = TIPS[id]
	showing = true
	local card = UI.new("Frame", {
		Name = "Tip",
		BackgroundColor3 = Theme.Panel,
		Size = UDim2.fromOffset(460, 150),
		Position = UDim2.new(0.5, 0, 0, if UI.Touch then 230 else 250),
		AnchorPoint = Vector2.new(0.5, 0),
		ZIndex = 8,
		Parent = HudController:GetGui(),
	}, { UI.Corner(16), UI.Stroke(Theme.Gold, 3) })
	UI.Label({
		Text = tip.Title,
		Size = UDim2.new(1, -24, 0, 32),
		Position = UDim2.fromOffset(12, 8),
		Color = Theme.Gold,
		Align = Enum.TextXAlignment.Left,
		Parent = card,
	})
	local body = UI.new("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -24, 0, 56),
		Position = UDim2.fromOffset(12, 40),
		Text = tip.Text,
		TextColor3 = Theme.Text,
		Font = Theme.BodyFont,
		TextScaled = true,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	}, { UI.new("UITextSizeConstraint", { MaxTextSize = 20 }) })
	local _ = body
	local function close()
		if card.Parent then
			card:Destroy()
		end
		showing = false
		task.delay(0.5, showNext)
	end
	UI.Button({
		Text = "Got it",
		Size = UDim2.fromOffset(140, 44),
		Position = UDim2.new(1, -12, 1, -10),
		AnchorPoint = Vector2.new(1, 1),
		Color = Theme.Good,
		OnClick = close,
		Parent = card,
	})
	task.delay(14, close)
end

-- Queues a tip if this player hasn't seen it yet.
function TipsController.Show(_self: any, id: string)
	if TIPS[id] == nil or hasSeen(id) then
		return
	end
	seenLocally[id] = true
	Remotes.FireServer("TipSeen", id)
	table.insert(queue, id)
	showNext()
end

function TipsController.Init(_self: any, controllers: any)
	StateController = controllers.StateController
	HudController = controllers.HudController
end

function TipsController.Start(self: any)
	StateController:Wait()

	-- Gliding: the server puts a "Glider" model on the character while the glider is open.
	local function watchCharacter(character: Model)
		character.ChildAdded:Connect(function(child)
			if child.Name == "Glider" then
				TipsController.Show(self, "Glide")
			end
		end)
	end
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end

	workspace:GetAttributeChangedSignal("Weather"):Connect(function()
		if workspace:GetAttribute("Weather") ~= "Clear" then
			TipsController.Show(self, "Weather")
		end
	end)

	local hadJoinShield = false
	while true do
		task.wait(0.5)
		local state = StateController.State
		if state then
			-- Free shield just ended
			local joinActive = (state.JoinShieldUntil or 0) > workspace:GetServerTimeNow()
			if hadJoinShield and not joinActive then
				TipsController.Show(self, "Shield")
			end
			hadJoinShield = joinActive

			-- Standing next to someone else's Sprout: the Steal prompt is enabled for us.
			if not hasSeen("Steal") then
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local islands = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Islands")
				if root and islands then
					for _, prompt in islands:GetDescendants() do
						if prompt:IsA("ProximityPrompt") and prompt.Name == "StealPrompt" and prompt.Enabled then
							local parent = prompt.Parent :: BasePart
							if (parent.Position - root.Position).Magnitude < 12 then
								TipsController.Show(self, "Steal")
								break
							end
						end
					end
				end
			end
		end
	end
end

return TipsController
