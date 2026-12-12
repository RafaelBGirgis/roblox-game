--!strict
-- RaceController: Sky Race HUD. Shows the running time and ring count, and highlights the next ring.
local RunService = game:GetService("RunService")

local UI = require(script.Parent.Parent:WaitForChild("UI"))
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)

local RaceController = {}

local HudController: any
local SoundController: any

local nextRing = 0
local startedAt = 0
local best = 0
local label: TextLabel
local highlight: Highlight

local function ringModel(index: number): Model?
	local world = workspace:FindFirstChild("World")
	local race = world and world:FindFirstChild("SkyRace")
	local ring = race and race:FindFirstChild(`RaceRing{index}`)
	return if ring and ring:IsA("Model") then ring else nil
end

function RaceController.Init(_self: any, controllers: any)
	HudController = controllers.HudController
	SoundController = controllers.SoundController
end

function RaceController.Start(_self: any)
	label = UI.new("TextLabel", {
		Name = "RaceTimer",
		BackgroundColor3 = UI.Theme.Gold,
		Size = UDim2.fromOffset(if UI.Touch then 330 else 360, 36),
		LayoutOrder = 3,
		TextColor3 = UI.Theme.OnColor,
		Font = UI.Theme.Font,
		TextScaled = true,
		Visible = false,
		Parent = HudController:GetTopStack(),
	}, { UI.Corner(18), UI.Padding(5), UI.Stroke(UI.Theme.Ink, 2), UI.TextStroke(1.4) }) :: TextLabel
	highlight = Instance.new("Highlight")
	highlight.FillColor = Color3.fromRGB(255, 210, 80)
	highlight.FillTransparency = 0.3
	highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Enabled = false
	highlight.Parent = workspace

	Remotes.OnClientEvent("RaceUpdate", function(next: number, started: number, bestTime: number)
		-- Chime for each ring passed, rising in pitch toward the finish.
		if SoundController and next > 1 and next > nextRing then
			SoundController:PlayPitched("Pop", 0.9 + (next - 1) / GameConfig.RaceRingCount * 0.8)
		end
		nextRing = next
		startedAt = started
		best = bestTime
		local ring = if next > 0 then ringModel(next) else nil
		highlight.Adornee = ring
		highlight.Enabled = ring ~= nil
	end)

	RunService.RenderStepped:Connect(function()
		if nextRing <= 0 then
			label.Visible = false
			return
		end
		local elapsed = workspace:GetServerTimeNow() - startedAt
		local bestText = if best > 0 then string.format("  •  best %.2fs", best) else ""
		label.Text = string.format("Sky Race %.1fs  •  ring %d/%d", elapsed, nextRing, GameConfig.RaceRingCount)
			.. bestText
		label.Visible = true
	end)
end

return RaceController
