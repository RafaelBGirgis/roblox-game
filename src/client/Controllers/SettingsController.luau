--!strict
-- SettingsController: applies display settings that don't belong to another controller.
-- * ShowTitles: hides other players' achievement titles locally (your own always shows).
local Players = game:GetService("Players")

local SettingsController = {}

local StateController: any
local player = Players.LocalPlayer

local function applyTitles()
	local state = StateController.State
	local show = state == nil or state.Settings.ShowTitles ~= false
	for _, other in Players:GetPlayers() do
		local head = other.Character and other.Character:FindFirstChild("Head")
		local tag = head and head:FindFirstChild("TitleTag")
		if tag and tag:IsA("BillboardGui") then
			tag.Enabled = show or other == player
		end
	end
end

function SettingsController.Init(_self: any, controllers: any)
	StateController = controllers.StateController
end

function SettingsController.Start(_self: any)
	StateController.Changed:Connect(applyTitles)
	-- Titles appear as characters spawn or players equip them; re-apply periodically (cheap).
	while true do
		task.wait(2)
		applyTitles()
	end
end

return SettingsController
