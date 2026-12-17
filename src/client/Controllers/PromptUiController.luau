--!strict
-- PromptUiController: draws the game's own ProximityPrompt UI in the storybook style (prompts are created
-- with Style = Custom on the server). Each shown prompt gets a small card in the HUD, kept over its part
-- every frame (HUD layer rather than a BillboardGui, so it scales with the UI and stays crisp): a key cap
-- (keyboard key, gamepad button or a tap hint), the action text, the object text, and a fill bar while
-- the prompt is held. The card is also a button, so it works with mouse and touch.
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local UI = require(script.Parent.Parent:WaitForChild("UI"))

local Theme = UI.Theme

local PromptUiController = {}

local HudController: any

-- Bigger on touch so the card stays a comfortable tap target on small phones.
local CARD_WIDTH = if UI.Touch then 270 else 230
local CARD_HEIGHT = if UI.Touch then 74 else 58
local LIFT = 46 -- cards sit this far above the part's centre, clear of the character

local GAMEPAD_NAMES: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.ButtonX] = "X",
	[Enum.KeyCode.ButtonY] = "Y",
	[Enum.KeyCode.ButtonA] = "A",
	[Enum.KeyCode.ButtonB] = "B",
}

-- Cards currently on screen. Slot = position in the stack when one part shows several prompts.
type Card = { Frame: TextButton, Adornee: Instance, Slot: number }
local cards: { [ProximityPrompt]: Card } = {}

local function worldPosition(adornee: Instance): Vector3?
	if adornee:IsA("BasePart") then
		return adornee.Position
	elseif adornee:IsA("Attachment") then
		return adornee.WorldPosition
	elseif adornee:IsA("Model") then
		return adornee:GetPivot().Position
	end
	return nil
end

local function keyText(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		return "👆"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return GAMEPAD_NAMES[prompt.GamepadKeyCode] or "X"
	end
	return prompt.KeyboardKeyCode.Name
end

local function slotFor(adornee: Instance): number
	local used: { [number]: boolean } = {}
	for _, card in cards do
		if card.Adornee == adornee then
			used[card.Slot] = true
		end
	end
	local slot = 0
	while used[slot] do
		slot += 1
	end
	return slot
end

local function show(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom or cards[prompt] then
		return
	end
	local adornee = prompt.Parent
	if adornee == nil then
		return
	end
	local slot = slotFor(adornee)
	local card = UI.new("TextButton", {
		Name = "PromptCard",
		BackgroundColor3 = Theme.Panel,
		Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Text = "",
		AutoButtonColor = false,
		ClipsDescendants = true,
		Visible = false, -- placed on the next frame
		ZIndex = 3,
		Parent = HudController:GetGui(),
	}, { UI.Corner(18), UI.Stroke(Theme.Ink, 3) }) :: TextButton
	card:SetAttribute("Slot", slot)
	cards[prompt] = { Frame = card, Adornee = adornee, Slot = slot }

	-- Hold progress: fills the card from the left.
	local fill = UI.new("Frame", {
		Name = "Fill",
		BackgroundColor3 = Theme.Accent,
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		Parent = card,
	}, { UI.Corner(18) }) :: Frame

	local key = UI.new("TextLabel", {
		Name = "Key",
		BackgroundColor3 = Theme.Ink,
		Size = UDim2.fromOffset(CARD_HEIGHT - 18, CARD_HEIGHT - 18),
		Position = UDim2.new(0, 9, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Text = keyText(prompt, inputType),
		TextColor3 = Theme.OnColor,
		Font = Theme.Font,
		TextScaled = true,
		Parent = card,
	}, { UI.Corner(11), UI.Padding(6) }) :: TextLabel

	local hasObject = prompt.ObjectText ~= ""
	local action = UI.new("TextLabel", {
		Name = "Action",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -(CARD_HEIGHT + 8), if hasObject then 0.5 else 0.7, 0),
		Position = UDim2.new(0, CARD_HEIGHT, if hasObject then 0.08 else 0.15, 0),
		Text = prompt.ActionText,
		TextColor3 = Theme.Ink,
		Font = Theme.Font,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	}, { UI.new("UITextSizeConstraint", { MaxTextSize = 26 }) }) :: TextLabel
	local object = UI.new("TextLabel", {
		Name = "Object",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -(CARD_HEIGHT + 8), 0.3, 0),
		Position = UDim2.new(0, CARD_HEIGHT, 0.58, 0),
		Text = prompt.ObjectText,
		TextColor3 = Theme.SubText,
		Font = Theme.BodyFont,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Visible = hasObject,
		Parent = card,
	}, { UI.new("UITextSizeConstraint", { MaxTextSize = 15 }) }) :: TextLabel

	-- Texts change while the card is up (Pick Up <-> Place Sprout).
	local connections: { RBXScriptConnection } = {}
	table.insert(
		connections,
		prompt:GetPropertyChangedSignal("ActionText"):Connect(function()
			action.Text = prompt.ActionText
		end)
	)
	table.insert(
		connections,
		prompt:GetPropertyChangedSignal("ObjectText"):Connect(function()
			object.Text = prompt.ObjectText
		end)
	)

	local holdTween: Tween? = nil
	table.insert(
		connections,
		prompt.PromptButtonHoldBegan:Connect(function()
			if prompt.HoldDuration > 0 then
				fill.Size = UDim2.fromScale(0, 1)
				local tween = TweenService:Create(
					fill,
					TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear),
					{ Size = UDim2.fromScale(1, 1) }
				)
				holdTween = tween
				tween:Play()
			end
		end)
	)
	table.insert(
		connections,
		prompt.PromptButtonHoldEnded:Connect(function()
			if holdTween then
				holdTween:Cancel()
				holdTween = nil
			end
			fill.Size = UDim2.fromScale(0, 1)
		end)
	)
	table.insert(
		connections,
		prompt.Triggered:Connect(function()
			-- Quick flash so a tap prompt (no hold) still gives feedback.
			key.BackgroundColor3 = Theme.Good
			task.delay(0.15, function()
				if key.Parent then
					key.BackgroundColor3 = Theme.Ink
				end
			end)
		end)
	)

	-- Mouse / touch: pressing the card holds the prompt.
	table.insert(
		connections,
		card.InputBegan:Connect(function(input: InputObject)
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				prompt:InputHoldBegin()
			end
		end)
	)
	table.insert(
		connections,
		card.InputEnded:Connect(function(input: InputObject)
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				prompt:InputHoldEnd()
			end
		end)
	)

	card.Destroying:Once(function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end)

	-- Pop in.
	local scale = UI.new("UIScale", { Scale = 0.7, Parent = card }) :: UIScale
	TweenService:Create(scale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
end

local function hide(prompt: ProximityPrompt)
	local card = cards[prompt]
	if card then
		cards[prompt] = nil
		card.Frame:Destroy()
	end
end

-- Keeps every card over its part (stacked upward by slot).
local function place()
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local scale = HudController:GetScale()
	-- On small phones a prompt used to cover the very instruction it belongs to: keep it below the banners.
	local banners: Frame = HudController:GetTopStack()
	local top = (banners.AbsolutePosition.Y + banners.AbsoluteSize.Y) / scale + CARD_HEIGHT / 2 + 10
	local width = camera.ViewportSize.X / scale
	local highest: { [Instance]: number } = {}
	for _, card in cards do
		highest[card.Adornee] = math.max(highest[card.Adornee] or 0, card.Slot)
	end
	for _, card in cards do
		local position = worldPosition(card.Adornee)
		if position == nil then
			card.Frame.Visible = false
			continue
		end
		local point, onScreen = camera:WorldToScreenPoint(position)
		card.Frame.Visible = onScreen and point.Z > 0
		local row = CARD_HEIGHT + 8
		local base = math.max(point.Y / scale - LIFT, top + highest[card.Adornee] * row)
		local x =
			math.clamp(point.X / scale, CARD_WIDTH / 2 + 10, math.max(CARD_WIDTH / 2 + 10, width - CARD_WIDTH / 2 - 10))
		card.Frame.Position = UDim2.fromOffset(x, base - card.Slot * row)
	end
end

function PromptUiController.Init(_self: any, controllers: any)
	HudController = controllers.HudController
end

function PromptUiController.Start(_self: any)
	ProximityPromptService.PromptShown:Connect(show)
	ProximityPromptService.PromptHidden:Connect(hide)
	RunService.RenderStepped:Connect(place)
end

return PromptUiController
