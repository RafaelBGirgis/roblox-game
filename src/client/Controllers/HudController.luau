--!strict
-- HudController: the always-on HUD. Coins + income at the top, weather/night status, a carry warning,
-- menu buttons down the left, Shield / Home / Hub down the right, and toast notifications.
-- Scales with the screen (UIScale) and keeps buttons large for touch. Gamepad: Y = shield, X = bag.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local WeatherConfig = require(Shared.Config.WeatherConfig)
local SeasonConfig = require(Shared.Config.SeasonConfig)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local UI = require(script.Parent.Parent:WaitForChild("UI"))

local Theme = UI.Theme
local player = Players.LocalPlayer
-- TVs cut off the screen edges (overscan), so consoles keep the HUD 5% in from each edge.
local EDGE = if GuiService:IsTenFootInterface() then 0.05 else 0

local HudController = {}

local StateController: any
local PanelController: any

local gui: ScreenGui? = nil
local scale: UIScale
local coinsLabel: TextLabel
local incomeLabel: TextLabel
local statusLabel: TextLabel
local carryBanner: TextLabel
local shieldButton: TextButton
local dailyButton: TextButton
local toastHolder: Frame

local TOAST_COLORS = {
	Good = Color3.fromRGB(60, 150, 80),
	Bad = Color3.fromRGB(170, 60, 60),
	Info = Color3.fromRGB(50, 80, 130),
}

function HudController.GetGui(_self: any): ScreenGui
	if gui == nil then
		local screen = Instance.new("ScreenGui")
		screen.Name = "SkyOrchardHud"
		screen.ResetOnSpawn = false
		screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		screen.IgnoreGuiInset = false
		scale = Instance.new("UIScale")
		scale.Parent = screen
		screen.Parent = player:WaitForChild("PlayerGui")
		gui = screen
	end
	return gui :: ScreenGui
end

local function updateScale()
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local viewport = camera.ViewportSize
	-- Touch keeps a higher floor so buttons stay >= ~44 px on small phones.
	scale.Scale = math.clamp(math.min(viewport.X / 1100, viewport.Y / 650), if UI.Touch then 0.62 else 0.55, 1.25)
end

-- On small touch screens the corner menus are hidden while a panel is open.
function HudController.SetMenusVisible(_self: any, visible: boolean)
	local screen = gui
	if screen == nil then
		return
	end
	for _, name in { "Menu", "Actions" } do
		local frame = screen:FindFirstChild(name)
		if frame and frame:IsA("GuiObject") then
			frame.Visible = visible
		end
	end
end

function HudController.GetScale(_self: any): number
	return if scale then scale.Scale else 1
end

function HudController.Toast(_self: any, message: string, kind: string?)
	local color = TOAST_COLORS[kind or "Info"] or TOAST_COLORS.Info
	local toast = UI.new("TextLabel", {
		Name = "Toast",
		BackgroundColor3 = color,
		BackgroundTransparency = 0.1,
		Size = UDim2.new(1, 0, 0, 48),
		Text = message,
		TextColor3 = Theme.Text,
		Font = Theme.Font,
		TextScaled = true,
		LayoutOrder = math.floor(os.clock() * 100),
		Parent = toastHolder,
	}, {
		UI.Corner(12),
		UI.Stroke(Color3.new(0, 0, 0), 2),
		UI.Padding(6),
		UI.new("UITextSizeConstraint", { MaxTextSize = 26 }),
	})
	local toasts = {}
	for _, child in toastHolder:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(toasts, child)
		end
	end
	table.sort(toasts, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	while #toasts > 4 do
		table.remove(toasts, 1):Destroy()
	end
	task.delay(4.5, function()
		if toast.Parent then
			local tween =
				TweenService:Create(toast, TweenInfo.new(0.4), { BackgroundTransparency = 1, TextTransparency = 1 })
			tween:Play()
			tween.Completed:Wait()
			toast:Destroy()
		end
	end)
end

local function refreshCoins()
	local state = StateController.State
	if state == nil then
		return
	end
	coinsLabel.Text = Format.Number(math.floor(state.Coins))
	local income = player:GetAttribute("IncomePerSecond")
	incomeLabel.Text = `+{Format.Number(if typeof(income) == "number" then income else state.IncomePerSecond)}/s`
end

local STATUS_ROTATE_SECONDS = 3

local function refreshTimers()
	local state = StateController.State
	local now = workspace:GetServerTimeNow()

	local weather = workspace:GetAttribute("Weather")
	local endsAt = workspace:GetAttribute("WeatherEndsAt")
	local parts = {}
	if typeof(weather) == "string" and weather ~= "Clear" and WeatherConfig.Types[weather] then
		local left = if typeof(endsAt) == "number" then Format.Time(endsAt - now) else ""
		table.insert(parts, `{WeatherConfig.Types[weather].DisplayName} {left}`)
	end
	if workspace:GetAttribute("IsNight") then
		table.insert(parts, "Night - Starlit chance!")
	end
	local seasonEvent = SeasonConfig.ById[workspace:GetAttribute("SeasonEvent") :: any]
	if seasonEvent then
		table.insert(parts, `{seasonEvent.DisplayName}: {seasonEvent.BoostMutation} x{seasonEvent.BoostMultiplier}`)
	end
	if workspace:GetAttribute("Festival") then
		table.insert(parts, `Bloom Festival: x{WeatherConfig.FestivalMutationMultiplier} mutations`)
	end
	-- One item at a time (rotating every few seconds) so the text stays readable on phones.
	if #parts > 0 then
		local index = math.floor(now / STATUS_ROTATE_SECONDS) % #parts + 1
		statusLabel.Text = if #parts > 1 then `{parts[index]}  ({index}/{#parts})` else parts[1]
	end
	statusLabel.Visible = #parts > 0

	if state then
		local anyClaim = state.DailyClaimable or (state :: any).QuestClaimable
		if anyClaim then
			dailyButton.Text = if state.DailyClaimable then "Daily Reward!" else "Quest done!"
			-- Gentle pulse so it gets noticed.
			dailyButton.BackgroundColor3 = Theme.Gold:Lerp(Color3.new(1, 1, 1), (math.sin(os.clock() * 4) + 1) * 0.15)
		else
			dailyButton.Text = "Daily"
			dailyButton.BackgroundColor3 = Theme.Disabled
		end
		carryBanner.Visible = state.Carrying
		if (state.JoinShieldUntil or 0) > now then
			shieldButton.Text = `Free Shield {Format.Time(state.JoinShieldUntil - now)}`
			shieldButton.BackgroundColor3 = Theme.Blue
		elseif state.ShieldActive then
			shieldButton.Text = `Shield ON {state.ShieldCharge}%`
			shieldButton.BackgroundColor3 = Theme.Blue
		else
			shieldButton.Text = `Bloom Shield {state.ShieldCharge}%`
			shieldButton.BackgroundColor3 = if state.ShieldCharge >= GameConfig.ShieldMinChargeToRaise
				then Theme.Good
				else Theme.Disabled
		end
	end
end

local function buildHud(self: any)
	local screen = HudController.GetGui(self)
	updateScale()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	end

	-- Coins pill
	local pill = UI.new("Frame", {
		Name = "Coins",
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 0.1,
		Size = UDim2.fromOffset(300, 66),
		Position = UDim2.new(0.5, 0, 0, 8),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = screen,
	}, { UI.Corner(33), UI.Stroke(Color3.new(0, 0, 0), 3) })
	UI.new("Frame", {
		Name = "CoinIcon",
		BackgroundColor3 = Theme.Gold,
		Size = UDim2.fromOffset(46, 46),
		Position = UDim2.new(0, 10, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Parent = pill,
	}, { UI.Corner(23), UI.Stroke(Color3.fromRGB(180, 130, 20), 3) })
	coinsLabel = UI.Label({
		Text = "0",
		Size = UDim2.new(1, -70, 0, 38),
		Position = UDim2.fromOffset(64, 4),
		Color = Theme.Gold,
		Align = Enum.TextXAlignment.Left,
		Parent = pill,
	})
	incomeLabel = UI.Label({
		Text = "+0/s",
		Size = UDim2.new(1, -70, 0, 20),
		Position = UDim2.fromOffset(64, 42),
		Color = Theme.SubText,
		Font = Theme.BodyFont,
		Align = Enum.TextXAlignment.Left,
		Parent = pill,
	})

	statusLabel = UI.new("TextLabel", {
		Name = "Status",
		BackgroundColor3 = Color3.fromRGB(40, 60, 110),
		BackgroundTransparency = 0.2,
		Size = if UI.Touch then UDim2.fromOffset(330, 34) else UDim2.fromOffset(420, 34),
		Position = UDim2.new(0.5, 0, 0, 80),
		AnchorPoint = Vector2.new(0.5, 0),
		Text = "",
		TextColor3 = Theme.Text,
		Font = Theme.Font,
		TextScaled = true,
		Visible = false,
		Parent = screen,
	}, { UI.Corner(17), UI.Padding(4) })

	carryBanner = UI.new("TextLabel", {
		Name = "Carrying",
		BackgroundColor3 = Theme.Bad,
		Size = if UI.Touch then UDim2.fromOffset(420, 44) else UDim2.fromOffset(520, 44),
		Position = UDim2.new(0.5, 0, 0, if UI.Touch then 244 else 120),
		AnchorPoint = Vector2.new(0.5, 0),
		Text = "Carrying a Sprout! Get back to your island - don't get tagged!",
		TextColor3 = Theme.Text,
		Font = Theme.Font,
		TextScaled = true,
		Visible = false,
		Parent = screen,
	}, { UI.Corner(14), UI.Padding(6), UI.Stroke(Color3.new(0, 0, 0), 2) })

	-- Left menu
	-- Desktop: a column in the bottom-left (chat covers the top-left).
	-- Touch: a 3x2 grid in the top-left, clear of the thumbstick (bottom-left) and jump button (bottom-right).
	local left = UI.new("Frame", {
		Name = "Menu",
		BackgroundTransparency = 1,
		Size = if UI.Touch then UDim2.fromOffset(328, 256) else UDim2.fromOffset(96, 420),
		Position = if UI.Touch then UDim2.fromOffset(10, 44) else UDim2.new(EDGE, 10, 1 - EDGE, -16),
		AnchorPoint = if UI.Touch then Vector2.zero else Vector2.new(0, 1),
		Parent = screen,
	}, {
		if UI.Touch
			then UI.new("UIGridLayout", {
				CellSize = UDim2.fromOffset(104, 80),
				CellPadding = UDim2.fromOffset(8, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			})
			else UI.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, entry in
		{
			{ "Bag", "Bag", Theme.Accent },
			{ "Index", "Index", Color3.fromRGB(120, 190, 120) },
			{ "Awards", "Awards", Color3.fromRGB(240, 170, 80) },
			{ "Upgrades", "Upgrades", Theme.Blue },
			{ "Rebirth", "Rebirth", Color3.fromRGB(220, 100, 190) },
			{ "Store", "Store", Theme.Gold },
			{ "Settings", "Settings", Theme.Disabled },
		}
	do
		UI.Button({
			Name = entry[1],
			Text = entry[1],
			Size = UDim2.fromOffset(96, 55),
			Color = entry[3],
			LayoutOrder = i,
			OnClick = function()
				if PanelController:IsOpen() then
					PanelController:Close()
				end
				PanelController:Open(entry[2])
			end,
			Parent = left,
		})
	end

	-- Right actions
	local right = UI.new("Frame", {
		Name = "Actions",
		BackgroundTransparency = 1,
		Size = if UI.Touch then UDim2.fromOffset(288, 168) else UDim2.fromOffset(150, 370),
		Position = if UI.Touch then UDim2.new(1, -10, 0, 44) else UDim2.new(1 - EDGE, -10, 0.45, 0),
		AnchorPoint = if UI.Touch then Vector2.new(1, 0) else Vector2.new(1, 0.5),
		Parent = screen,
	}, {
		if UI.Touch
			then UI.new("UIGridLayout", {
				CellSize = UDim2.fromOffset(140, 80),
				CellPadding = UDim2.fromOffset(8, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			})
			else UI.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	dailyButton = UI.Button({
		Name = "Daily",
		Text = "Daily",
		Size = UDim2.fromOffset(150, 70),
		Color = Theme.Disabled,
		LayoutOrder = 0,
		OnClick = function()
			if PanelController:IsOpen() then
				PanelController:Close()
			end
			PanelController:Open("Daily")
		end,
		Parent = right,
	})
	shieldButton = UI.Button({
		Name = "Shield",
		Text = "Bloom Shield",
		Size = UDim2.fromOffset(150, 84),
		Color = Theme.Good,
		LayoutOrder = 1,
		OnClick = function()
			Remotes.FireServer("ActivateShield")
		end,
		Parent = right,
	})
	UI.Button({
		Name = "Home",
		Text = "Home",
		Size = UDim2.fromOffset(150, 74),
		Color = Theme.Accent,
		LayoutOrder = 2,
		OnClick = function()
			Remotes.FireServer("Teleport", "Home")
		end,
		Parent = right,
	})
	UI.Button({
		Name = "Hub",
		Text = "Hub",
		Size = UDim2.fromOffset(150, 74),
		Color = Theme.Accent,
		LayoutOrder = 3,
		OnClick = function()
			Remotes.FireServer("Teleport", "Hub")
		end,
		Parent = right,
	})

	toastHolder = UI.new("Frame", {
		Name = "Toasts",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(560, 230),
		Position = UDim2.new(0.5, 0, 1, -120),
		AnchorPoint = Vector2.new(0.5, 1),
		Parent = screen,
	}, {
		UI.new("UIListLayout", {
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
		}),
	})
end

function HudController.Init(_self: any, controllers: any)
	StateController = controllers.StateController
	PanelController = controllers.PanelController
end

function HudController.Start(self: any)
	buildHud(self)
	Remotes.OnClientEvent("Notify", function(message: string, kind: string?)
		HudController.Toast(self, message, kind)
	end)
	StateController.Changed:Connect(refreshCoins)
	StateController.CoinsChanged:Connect(refreshCoins)
	player:GetAttributeChangedSignal("IncomePerSecond"):Connect(refreshCoins)

	ContextActionService:BindAction("SkyOrchardShield", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			Remotes.FireServer("ActivateShield")
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.ButtonY)
	ContextActionService:BindAction("SkyOrchardBag", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			if PanelController:IsOpen() then
				PanelController:Close()
			else
				PanelController:Open("Bag")
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.ButtonX)

	while true do
		refreshTimers()
		task.wait(0.25)
	end
end

return HudController
