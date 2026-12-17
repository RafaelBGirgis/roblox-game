--!strict
-- PromptController: island prompts are shared by everyone, so each client decides locally which ones it
-- sees. A prompt with an "Audience" attribute is enabled only when its "Active" attribute is true and:
--   Owner  → this client owns the island,  Others → someone else owns it and this client has an island.
-- The server never writes ProximityPrompt.Enabled, so these local changes are never overwritten.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.GameConfig)

local PromptController = {}

local StateController: any
local player = Players.LocalPlayer
local canAffordSnare = false
local tracked: { [ProximityPrompt]: Model } = {}

local function update(prompt: ProximityPrompt)
	local island = tracked[prompt]
	if island == nil then
		return
	end
	local ownerId = island:GetAttribute("OwnerUserId")
	local isMine = ownerId == player.UserId
	local hasIsland = player:GetAttribute("PlotIndex") ~= nil
	local audience = prompt:GetAttribute("Audience")
	local active = prompt:GetAttribute("Active") == true and not player:GetAttribute("Carrying")
	if audience == "Owner" then
		prompt.Enabled = active and isMine and (prompt.Name ~= "SnarePrompt" or canAffordSnare)
	elseif audience == "Others" then
		prompt.Enabled = active and hasIsland and not isMine and ownerId ~= 0 and ownerId ~= nil
	end
end

local function track(prompt: ProximityPrompt, island: Model)
	if tracked[prompt] then
		return
	end
	tracked[prompt] = island
	prompt:GetAttributeChangedSignal("Active"):Connect(function()
		update(prompt)
	end)
	prompt.Destroying:Connect(function()
		tracked[prompt] = nil
	end)
	update(prompt)
end

local function trackIsland(island: Instance)
	if not island:IsA("Model") then
		return
	end
	for _, descendant in island:GetDescendants() do
		if descendant:IsA("ProximityPrompt") and descendant:GetAttribute("Audience") then
			track(descendant, island)
		end
	end
	island.DescendantAdded:Connect(function(descendant)
		if descendant:IsA("ProximityPrompt") and descendant:GetAttribute("Audience") then
			track(descendant, island)
		end
	end)
	island:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
		for prompt, owner in tracked do
			if owner == island then
				update(prompt)
			end
		end
	end)
end

local function updateAll()
	for prompt in tracked do
		update(prompt)
	end
end

-- Offering a 2,500-coin trap to someone with 100 coins is only noise.
local function refreshSnares()
	local state = StateController.State
	local can = state ~= nil and state.TutorialDone and state.Coins >= GameConfig.SnareCost
	if can ~= canAffordSnare then
		canAffordSnare = can
		updateAll()
	end
end

-- Trade prompts live on characters; hide the one on your own character.
local function trackCharacterPrompt(prompt: Instance)
	if prompt:IsA("ProximityPrompt") and prompt:GetAttribute("CharacterOwner") ~= nil then
		prompt.Enabled = prompt:GetAttribute("CharacterOwner") ~= player.UserId
	end
end

function PromptController.Init(_self: any, controllers: any)
	StateController = controllers.StateController
end

function PromptController.Start(_self: any)
	StateController.Changed:Connect(refreshSnares)
	StateController.CoinsChanged:Connect(refreshSnares)
	for _, descendant in workspace:GetDescendants() do
		trackCharacterPrompt(descendant)
	end
	workspace.DescendantAdded:Connect(trackCharacterPrompt)

	local world = workspace:WaitForChild("World")
	local islands = world:WaitForChild("Islands")
	for _, island in islands:GetChildren() do
		trackIsland(island)
	end
	islands.ChildAdded:Connect(trackIsland)
	player:GetAttributeChangedSignal("PlotIndex"):Connect(updateAll)
	player:GetAttributeChangedSignal("Carrying"):Connect(updateAll)
end

return PromptController
