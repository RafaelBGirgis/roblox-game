--!strict
-- TipsController: one-time contextual tips for mechanics the tutorial doesn't cover (gliding, Wind Rings,
-- the Bloom Shield, stealing, weather, grafting, snares, the Sky Race, likes, the festival, perks). Each tip shows once per player — the server remembers it in the
-- profile (TipSeen remote) — as a small card with a "Got it" button. Tips queue so only one shows at a time.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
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
		Text = "Someone is on your island! The Bloom Shield charges over time and every time you harvest - raise it to keep thieves out (at least 25%).",
	},
	Steal = {
		Title = "Stealing",
		Text = "Hold the Steal prompt to grab this Sprout, then glide it back to your own island. Anyone who touches you makes you drop it!",
	},
	Weather = {
		Title = "Weather",
		Text = "Weather can mutate Sprouts that are still growing into rarer, pricier versions. Plant before the next storm!",
	},
	Graft = {
		Title = "Grafting",
		Text = `You have {GameConfig.GraftInputCount} plain Sprouts of one kind. Open your Bag and tap Graft to turn them into one mutated Sprout!`,
	},
	Snare = {
		Title = "Thornvine Snares",
		Text = "Hold R (or tap Set Snare) on one of your pedestals to arm a trap. The next thief who tries it gets tangled up!",
	},
	Race = {
		Title = "Sky Race",
		Text = "Start the Sky Race at the flag, jump off the edge and glide through every gold ring. Beat your best time - the first finish each day pays coins!",
	},
	Like = {
		Title = "Island likes",
		Text = "Like this island at its heart post! The owner earns coins, and you can like each island once a day.",
	},
	Festival = {
		Title = "Bloom Festival",
		Text = "It's festival weekend: weather and night mutations are twice as likely. Keep your soil full!",
	},
	Gust = {
		Title = "Gust",
		Text = `Someone has your Sprout! Get close and {if UserInputService.TouchEnabled then "tap Gust" else "press Q"} to blow it out of their hands - it flies straight home.`,
	},
	Perks = {
		Title = "Star Tokens",
		Text = "Rebirthing earned you a Star Token. Spend it on permanent perks in the Rebirth menu!",
	},
}

-- Within `range` studs of a part found by name under World.<folderName>, optionally only if a prompt is enabled.
local function near(root: BasePart, container: Instance?, partName: string, range: number, promptName: string?): boolean
	if container == nil then
		return false
	end
	for _, descendant in container:GetDescendants() do
		if descendant.Name == partName and descendant:IsA("BasePart") then
			local prompt = if promptName then descendant:FindFirstChild(promptName) else nil
			local promptOk = promptName == nil or (prompt ~= nil and (prompt :: ProximityPrompt).Enabled)
			if promptOk and (descendant.Position - root.Position).Magnitude < range then
				return true
			end
		end
	end
	return false
end

-- Is another player or a bot standing on this player's island?
local function visitorOnMyIsland(): boolean
	local index = player:GetAttribute("PlotIndex")
	local world = workspace:FindFirstChild("World")
	local islands = world and world:FindFirstChild("Islands")
	local island: any = islands and index and islands:FindFirstChild(`Island{index}`)
	local pad = island and island:FindFirstChild("SpawnPad") :: BasePart?
	if pad == nil then
		return false
	end
	local characters: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and other.Character then
			table.insert(characters, other.Character)
		end
	end
	local bots = workspace:FindFirstChild("Bots")
	if bots then
		table.move(bots:GetChildren(), 1, #bots:GetChildren(), #characters + 1, characters)
	end
	for _, character in characters do
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - pad.Position).Magnitude < GameConfig.IslandRadius + 6 then
			return true
		end
	end
	return false
end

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
		Color = Theme.Heading,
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
	local state = StateController.State
	if TIPS[id] == nil or hasSeen(id) or (id ~= "Glide" and (state == nil or not state.TutorialDone)) then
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

	local function festivalTip()
		if workspace:GetAttribute("Festival") == true then
			TipsController.Show(self, "Festival")
		end
	end
	workspace:GetAttributeChangedSignal("Festival"):Connect(festivalTip)
	festivalTip()

	workspace:GetAttributeChangedSignal("Weather"):Connect(function()
		if workspace:GetAttribute("Weather") ~= "Clear" then
			TipsController.Show(self, "Weather")
		end
	end)

	while true do
		task.wait(0.5)
		local state = StateController.State
		if state then
			-- Free shield just ended
			local joinActive = (state.JoinShieldUntil or 0) > workspace:GetServerTimeNow()
			if not joinActive and not hasSeen("Shield") and visitorOnMyIsland() then
				TipsController.Show(self, "Shield")
			end

			local anyState = state :: any
			-- Grafting: 3+ plain Sprouts of one seed in the bag.
			if not hasSeen("Graft") then
				local plain: { [string]: number } = {}
				for _, record in state.Inventory do
					if record.Mutation == nil then
						plain[record.SeedId] = (plain[record.SeedId] or 0) + 1
						if plain[record.SeedId] >= GameConfig.GraftInputCount then
							TipsController.Show(self, "Graft")
							break
						end
					end
				end
			end
			-- Snares: something worth protecting and enough coins to arm one.
			if not hasSeen("Snare") and next(state.Pedestals) ~= nil and state.Coins >= GameConfig.SnareCost then
				TipsController.Show(self, "Snare")
			end
			-- Perks: an unspent Star Token.
			if not hasSeen("Perks") and (anyState.StarTokens or 0) > 0 then
				TipsController.Show(self, "Perks")
			end
			-- Gust: someone (a player or a bot) is carrying one of my Sprouts.
			if not hasSeen("Gust") then
				local carriers: { Instance } = {}
				for _, other in Players:GetPlayers() do
					if other.Character then
						table.insert(carriers, other.Character)
					end
				end
				local botFolder = workspace:FindFirstChild("Bots")
				if botFolder then
					for _, bot in botFolder:GetChildren() do
						table.insert(carriers, bot)
					end
				end
				for _, carrier in carriers do
					if carrier:GetAttribute("CarryingFrom") == player.UserId then
						TipsController.Show(self, "Gust")
						break
					end
				end
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local world = workspace:FindFirstChild("World")
			if root and world then
				if not hasSeen("Race") and near(root, world:FindFirstChild("SkyRace"), "RaceFlag", 20, nil) then
					TipsController.Show(self, "Race")
				end
				if
					not hasSeen("Like") and near(root, world:FindFirstChild("Islands"), "LikePost", 18, "LikePrompt")
				then
					TipsController.Show(self, "Like")
				end
			end

			-- Standing next to someone else's Sprout: the Steal prompt is enabled for us.
			if not hasSeen("Steal") then
				local islands = world and world:FindFirstChild("Islands")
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
