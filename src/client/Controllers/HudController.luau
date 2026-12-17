--!strict
-- HudController: the always-on HUD. Coin card + status pill at the top, a carry warning, the menu as an
-- icon dock (bottom centre on desktop/console, a compact grid in the top-left on touch), Daily / Bloom
-- Shield / Home / Hub on the right, and toast notifications.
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
local topStack: Frame
local scale: UIScale
local coinsLabel: TextLabel
local incomeLabel: TextLabel
local statusLabel: TextLabel
local carryBanner: TextLabel
local shieldButton: TextButton
local shieldLabel: TextLabel
local shieldFill: Frame
local dailyButton: TextButton
local dailyLabel: TextLabel
local dailyBadge: Frame
local toastHolder: Frame
local coinPop: UIScale? = nil
local lastCoins = math.huge -- so the first snapshot doesn't count as a gain

-- More than this covers the character, which hides the very thing the message is about.
local MAX_TOASTS = if UI.Touch then 2 else 3
local TOAST_COLORS = {
	Good = Color3.fromRGB(70, 176, 88),
	Bad = Color3.fromRGB(226, 84, 90),
	Info = Color3.fromRGB(84, 122, 204),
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
		-- Banners under the coin card (status, carry warning, race timer, glide hint, tutorial) stack in
		-- one column so they can never overlap. Other controllers add theirs with GetTopStack().
		topStack = UI.new("Frame", {
			Name = "TopStack",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(if UI.Touch then 440 else 560, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Position = UDim2.new(0.5, 0, 0, 78),
			AnchorPoint = Vector2.new(0.5, 0),
			Parent = screen,
		}, {
			UI.new("UIListLayout", {
				Padding = UDim.new(0, 6),
				SortOrder = Enum.SortOrder.LayoutOrder,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
			}),
		})
		screen.Parent = player:WaitForChild("PlayerGui")
		gui = screen
	end
	return gui :: ScreenGui
end

-- The column of banners under the coin card. LayoutOrder: 1 status, 2 carry, 3 race, 4 glide, 5 tutorial.
function HudController.GetTopStack(self: any): Frame
	HudController.GetGui(self)
	return topStack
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

-- How much of the HUD a newcomer sees. A first screen with fifteen buttons hides the one thing there is to do.
-- 0 = coins and the current instruction, 1 = also Home and Hub, 2 = everything.
local stage = 0
local menusVisible = true
local highlighted: string? = nil

local function applyVisibility()
	local screen = gui
	if screen == nil then
		return
	end
	local function show(parent: Instance?, name: string, visible: boolean)
		local element = parent and parent:FindFirstChild(name)
		if element and element:IsA("GuiObject") then
			element.Visible = visible
		end
	end
	local actions = screen:FindFirstChild("Actions")
	show(screen, "Menu", menusVisible and stage >= 2)
	show(screen, "Actions", menusVisible and stage >= 1)
	show(screen, "Gust", menusVisible and stage >= 2)
	for _, name in { "Daily", "Shield", "Gust" } do
		show(actions, name, stage >= 2)
	end
end

function HudController.SetStage(_self: any, newStage: number)
	if newStage ~= stage then
		stage = newStage
		applyVisibility()
	end
end

-- On small touch screens the corner menus are hidden while a panel is open.
function HudController.SetMenusVisible(_self: any, visible: boolean)
	menusVisible = visible
	applyVisibility()
end

-- Makes "Home" or "Hub" pulse while the instructions ask for it (nil = neither).
function HudController.Highlight(_self: any, name: string?)
	if name == highlighted then
		return
	end
	highlighted = name
	local actions = gui and gui:FindFirstChild("Actions")
	for _, buttonName in { "Home", "Hub" } do
		local button = actions and actions:FindFirstChild(buttonName, true)
		if button then
			local pulse = button:FindFirstChild("Pulse") :: UIScale?
			if pulse then
				pulse:Destroy()
			end
			if buttonName == name then
				local created = UI.new("UIScale", { Name = "Pulse", Parent = button })
				local beat = TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
				TweenService:Create(created, beat, { Scale = 1.14 }):Play()
			end
		end
	end
end

-- Outlines the dock button of the open panel in white (nil = none).
function HudController.SetActiveMenu(_self: any, name: string?)
	local screen = gui
	local menu = screen and screen:FindFirstChild("Menu")
	if menu == nil then
		return
	end
	for _, button in menu:GetChildren() do
		local stroke = button:FindFirstChildOfClass("UIStroke")
		if button:IsA("GuiButton") and stroke then
			local active = button.Name == name
			stroke.Color = if active then Theme.OnColor else Theme.Ink
			stroke.Thickness = if active then 4 else 2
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
		Size = UDim2.new(1, 0, 0, 46),
		Text = message,
		TextColor3 = Theme.OnColor,
		Font = Theme.Font,
		TextScaled = true,
		LayoutOrder = math.floor(os.clock() * 100),
		Parent = toastHolder,
	}, {
		UI.Corner(23),
		UI.Stroke(Theme.Ink, 2),
		UI.TextStroke(1.4),
		UI.new("UIPadding", {
			PaddingTop = UDim.new(0, 7),
			PaddingBottom = UDim.new(0, 7),
			PaddingLeft = UDim.new(0, 18),
			PaddingRight = UDim.new(0, 18),
		}),
		UI.new("UITextSizeConstraint", { MaxTextSize = 24 }),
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
	while #toasts > MAX_TOASTS do
		table.remove(toasts, 1):Destroy()
	end
	task.delay(4.5, function()
		if toast.Parent then
			local fade = TweenInfo.new(0.4)
			local tween = TweenService:Create(toast, fade, { BackgroundTransparency = 1, TextTransparency = 1 })
			-- The outlines fade too, or they'd linger as ghost shapes.
			for _, child in toast:GetChildren() do
				if child:IsA("UIStroke") then
					TweenService:Create(child, fade, { Transparency = 1 }):Play()
				end
			end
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
	local perSecond = if typeof(income) == "number" then income else state.IncomePerSecond
	incomeLabel.Text = `+{Format.Number(perSecond)}/s`
	-- Bounce the coin card on a lump gain (a sale, a reward) - not on ordinary income ticks.
	local gained = state.Coins - lastCoins
	lastCoins = state.Coins
	if coinPop and gained >= math.max(10, perSecond * 4) and not state.Settings.ReduceMotion then
		coinPop.Scale = 1.14
		TweenService:Create(coinPop, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
	end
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
	local bounty = player:GetAttribute("Bounty")
	if typeof(bounty) == "number" and bounty > 0 then
		table.insert(parts, 1, `WANTED: {Format.Number(bounty)} bounty on you`)
	end
	if workspace:GetAttribute("Festival") then
		table.insert(parts, `Bloom Festival: x{WeatherConfig.FestivalMutationMultiplier} mutations`)
	end
	-- One item at a time (rotating every few seconds) so the text stays readable on phones.
	if #parts > 0 then
		local index = math.floor(now / STATUS_ROTATE_SECONDS) % #parts + 1
		statusLabel.Text = if #parts > 1 then `{parts[index]}  ({index}/{#parts})` else parts[1]
	end
	statusLabel.Visible = #parts > 0 and stage >= 2
	applyVisibility() -- other controllers add buttons after the HUD is built

	if state then
		local anyClaim = state.DailyClaimable or (state :: any).QuestClaimable
		dailyBadge.Visible = anyClaim == true
		if anyClaim then
			dailyLabel.Text = if state.DailyClaimable then "Daily Reward!" else "Quest done!"
			-- Gentle pulse so it gets noticed.
			dailyButton.BackgroundColor3 = Theme.Gold:Lerp(Color3.new(1, 1, 1), (math.sin(os.clock() * 4) + 1) * 0.15)
		else
			dailyLabel.Text = "Daily"
			dailyButton.BackgroundColor3 = Theme.Purple
		end
		carryBanner.Visible = state.Carrying
		local charge = math.clamp(state.ShieldCharge or 0, 0, 100)
		if (state.JoinShieldUntil or 0) > now then
			shieldLabel.Text = `Free Shield {Format.Time(state.JoinShieldUntil - now)}`
			shieldButton.BackgroundColor3 = Theme.Blue
			shieldFill.Size = UDim2.fromScale(1, 1)
		elseif state.ShieldActive then
			shieldLabel.Text = `Shield ON {charge}%`
			shieldButton.BackgroundColor3 = Theme.Blue
			shieldFill.Size = UDim2.fromScale(charge / 100, 1)
		else
			shieldLabel.Text = `Bloom Shield {charge}%`
			shieldButton.BackgroundColor3 = if charge >= GameConfig.ShieldMinChargeToRaise
				then Theme.Good
				else Theme.Disabled
			shieldFill.Size = UDim2.fromScale(charge / 100, 1)
		end
	end
end

local MENU = {
	{ "Bag", "🎒", Theme.Accent },
	{ "Index", "📖", Theme.Good },
	{ "Awards", "🏆", Color3.fromRGB(246, 160, 64) },
	{ "Upgrades", "⚡", Theme.Blue },
	{ "Decor", "🎨", Theme.Purple },
	{ "Rebirth", "🌟", Theme.Pink },
	{ "Store", "🛒", Theme.Gold },
	{ "Settings", "⚙", Color3.fromRGB(132, 140, 166) },
}

local function openPanel(name: string)
	if PanelController:IsOpen() then
		PanelController:Close()
	end
	PanelController:Open(name)
end

-- A wide button with an emoji on the left and a text label. Returns the button and its label.
local function cardButton(
	name: string,
	icon: string,
	color: Color3,
	size: UDim2,
	order: number,
	parent: Instance,
	onClick: () -> ()
): (TextButton, TextLabel)
	local button = UI.Button({
		Name = name,
		Text = "",
		Size = size,
		Color = color,
		LayoutOrder = order,
		OnClick = onClick,
		Parent = parent,
	})
	UI.new("TextLabel", {
		Name = "Icon",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0.26, 1),
		Text = icon,
		TextColor3 = Theme.OnColor,
		Font = Theme.Font,
		TextScaled = true,
		Parent = button,
	})
	local label = UI.new("TextLabel", {
		Name = "Text",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0.7, 1),
		Position = UDim2.fromScale(0.3, 0),
		Text = name,
		TextColor3 = Theme.OnColor,
		Font = Theme.Font,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = button,
	}, { UI.TextStroke(1.5), UI.new("UITextSizeConstraint", { MaxTextSize = 24 }) }) :: TextLabel
	return button, label
end

local function buildHud(self: any)
	local screen = HudController.GetGui(self)
	updateScale()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	end

	-- Coin card
	local pill = UI.new("Frame", {
		Name = "Coins",
		BackgroundColor3 = Theme.Panel,
		Size = UDim2.fromOffset(280, 64),
		Position = UDim2.new(0.5, 0, 0, 8),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = screen,
	}, { UI.Corner(32), UI.Stroke(Theme.Ink, 3) })
	coinPop = UI.new("UIScale", { Name = "Pop", Parent = pill })
	local coin = UI.new("Frame", {
		Name = "CoinIcon",
		BackgroundColor3 = Theme.Gold,
		Size = UDim2.fromOffset(46, 46),
		Position = UDim2.new(0, 9, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Parent = pill,
	}, { UI.Corner(23), UI.Stroke(Color3.fromRGB(176, 112, 10), 3) })
	UI.new("TextLabel", {
		Name = "Star",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0.7, 0.7),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Text = "★",
		TextColor3 = Color3.fromRGB(255, 240, 170),
		Font = Theme.Font,
		TextScaled = true,
		Parent = coin,
	})
	coinsLabel = UI.Label({
		Text = "0",
		Size = UDim2.new(1, -76, 0, 36),
		Position = UDim2.fromOffset(64, 4),
		Color = Theme.Ink,
		Align = Enum.TextXAlignment.Left,
		Parent = pill,
	})
	incomeLabel = UI.Label({
		Text = "+0/s",
		Size = UDim2.new(1, -76, 0, 20),
		Position = UDim2.fromOffset(64, 40),
		Color = Color3.fromRGB(46, 150, 70),
		Font = Theme.BodyFont,
		Align = Enum.TextXAlignment.Left,
		Parent = pill,
	})

	statusLabel = UI.new("TextLabel", {
		Name = "Status",
		BackgroundColor3 = Color3.fromRGB(74, 88, 160),
		Size = if UI.Touch then UDim2.fromOffset(330, 32) else UDim2.fromOffset(400, 32),
		LayoutOrder = 1,
		Text = "",
		TextColor3 = Theme.OnColor,
		Font = Theme.Font,
		TextScaled = true,
		Visible = false,
		Parent = topStack,
	}, { UI.Corner(16), UI.Stroke(Theme.Ink, 2), UI.Padding(5) })

	carryBanner = UI.new("TextLabel", {
		Name = "Carrying",
		BackgroundColor3 = Theme.Bad,
		Size = if UI.Touch then UDim2.fromOffset(420, 44) else UDim2.fromOffset(520, 44),
		LayoutOrder = 2,
		Text = "Carrying a Sprout! Get back to your island - don't get tagged!",
		TextColor3 = Theme.OnColor,
		Font = Theme.Font,
		TextScaled = true,
		Visible = false,
		Parent = topStack,
	}, { UI.Corner(22), UI.Padding(7), UI.Stroke(Theme.Ink, 2), UI.TextStroke(1.4) })

	-- Menu
	-- Desktop / console: an icon dock along the bottom centre.
	-- Touch: a 4-wide icon grid in the top-left, clear of the thumbstick and jump button.
	local menu: Frame
	if UI.Touch then
		menu = UI.new("Frame", {
			Name = "Menu",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(330, 162),
			Position = UDim2.fromOffset(10, 44),
			Parent = screen,
		}, {
			UI.new("UIGridLayout", {
				CellSize = UDim2.fromOffset(78, 78),
				CellPadding = UDim2.fromOffset(6, 6),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
	else
		menu = UI.new("Frame", {
			Name = "Menu",
			BackgroundColor3 = Theme.Panel,
			Size = UDim2.fromOffset(#MENU * 70 + (#MENU - 1) * 8 + 24, 96),
			Position = UDim2.new(0.5, 0, 1 - EDGE, -10),
			AnchorPoint = Vector2.new(0.5, 1),
			Parent = screen,
		}, {
			UI.Corner(24),
			UI.Stroke(Theme.Ink, 3),
			UI.new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
	end
	for i, entry in MENU do
		UI.IconButton({
			Name = entry[1],
			Icon = entry[2],
			Label = entry[1],
			Size = UDim2.fromOffset(70, 74),
			Color = entry[3],
			LayoutOrder = i,
			OnClick = function()
				openPanel(entry[1])
			end,
			Parent = menu,
		})
	end

	-- Right actions: Daily, Bloom Shield, then Home / Hub.
	local right = UI.new("Frame", {
		Name = "Actions",
		BackgroundTransparency = 1,
		Size = if UI.Touch then UDim2.fromOffset(288, 168) else UDim2.fromOffset(176, 250),
		Position = if UI.Touch then UDim2.new(1, -10, 0, 44) else UDim2.new(1 - EDGE, -12, 0.5, 0),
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
	dailyButton, dailyLabel = cardButton("Daily", "🎁", Theme.Purple, UDim2.fromOffset(176, 66), 0, right, function()
		openPanel("Daily")
	end)
	dailyBadge = UI.new("Frame", {
		Name = "Badge",
		BackgroundColor3 = Theme.Bad,
		Size = UDim2.fromOffset(18, 18),
		Position = UDim2.new(1, 4, 0, -8),
		AnchorPoint = Vector2.new(1, 0),
		Visible = false,
		ZIndex = 2,
		Parent = dailyButton,
	}, { UI.Corner(9), UI.Stroke(Theme.OnColor, 2) })

	shieldButton, shieldLabel = cardButton("Shield", "🛡", Theme.Good, UDim2.fromOffset(176, 82), 1, right, function()
		Remotes.FireServer("ActivateShield")
	end)
	-- Charge bar under the shield text.
	shieldLabel.Size = UDim2.fromScale(0.7, 0.66)
	local bar = UI.new("Frame", {
		Name = "Charge",
		BackgroundColor3 = Theme.Ink,
		BackgroundTransparency = 0.45,
		Size = UDim2.fromScale(0.68, 0.2),
		Position = UDim2.fromScale(0.3, 0.76),
		Parent = shieldButton,
	}, { UI.Corner(6) })
	shieldFill = UI.new("Frame", {
		Name = "Fill",
		BackgroundColor3 = Theme.OnColor,
		Size = UDim2.fromScale(0, 1),
		Parent = bar,
	}, { UI.Corner(6) })

	-- Home and Hub share a row on desktop; on touch they are two cells of the grid.
	local travel: Instance = right
	if not UI.Touch then
		travel = UI.new("Frame", {
			Name = "Travel",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(176, 78),
			LayoutOrder = 2,
			Parent = right,
		}, {
			UI.new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, 10),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
	end
	for i, entry in { { "Home", "🏠" }, { "Hub", "🧭" } } do
		UI.IconButton({
			Name = entry[1],
			Icon = entry[2],
			Label = entry[1],
			Size = UDim2.fromOffset(83, 78),
			Color = Theme.Accent,
			LayoutOrder = 1 + i,
			OnClick = function()
				Remotes.FireServer("Teleport", entry[1])
			end,
			Parent = travel,
		})
	end

	toastHolder = UI.new("Frame", {
		Name = "Toasts",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(540, 220),
		-- Desktop: just above the dock.
		Position = UDim2.new(0.5, 0, 1 - EDGE, if UI.Touch then -110 else -116),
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
	-- World events wait until a newcomer knows the basics.
	Remotes.OnClientEvent("News", function(message: string, kind: string?)
		if stage >= 2 then
			HudController.Toast(self, message, kind)
		end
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
