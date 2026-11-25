--!strict
-- Tiny UI toolkit for the client: theme colours plus builders for buttons, labels and list rows.
-- Everything is sized for touch first (big buttons) and scaled for the screen by the HUD's UIScale.
local UserInputService = game:GetService("UserInputService")

local UI = {}

-- Touch devices get larger tap targets and compact corner grids instead of side columns.
UI.Touch = UserInputService.TouchEnabled

UI.Theme = table.freeze({
	Panel = Color3.fromRGB(34, 44, 64),
	PanelLight = Color3.fromRGB(48, 62, 88),
	Row = Color3.fromRGB(56, 72, 100),
	Text = Color3.fromRGB(245, 245, 250),
	SubText = Color3.fromRGB(185, 195, 215),
	Accent = Color3.fromRGB(120, 210, 190),
	Good = Color3.fromRGB(90, 200, 110),
	Bad = Color3.fromRGB(230, 90, 90),
	Gold = Color3.fromRGB(255, 205, 70),
	Blue = Color3.fromRGB(90, 160, 255),
	Disabled = Color3.fromRGB(95, 100, 115),
	Font = Enum.Font.FredokaOne,
	BodyFont = Enum.Font.GothamBold,
})

local Theme = UI.Theme

-- Instance.new + property table + children.
function UI.new(className: string, props: { [string]: any }?, children: { Instance }?): any
	local instance = Instance.new(className) :: any
	local parent = nil
	if props then
		for key, value in props do
			if key == "Parent" then
				parent = value
			else
				instance[key] = value
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

function UI.Corner(radius: number?): UICorner
	return UI.new("UICorner", { CornerRadius = UDim.new(0, radius or 12) })
end

function UI.Stroke(color: Color3?, thickness: number?): UIStroke
	return UI.new("UIStroke", {
		Color = color or Color3.new(0, 0, 0),
		Thickness = thickness or 2,
		Transparency = 0.4,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function UI.Padding(pixels: number): UIPadding
	local p = UDim.new(0, pixels)
	return UI.new("UIPadding", { PaddingTop = p, PaddingBottom = p, PaddingLeft = p, PaddingRight = p })
end

export type LabelProps = {
	Text: string,
	Size: UDim2,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Color: Color3?,
	Font: Enum.Font?,
	Align: Enum.TextXAlignment?,
	LayoutOrder: number?,
	Parent: Instance?,
	Name: string?,
}

function UI.Label(props: LabelProps): TextLabel
	return UI.new("TextLabel", {
		Name = props.Name or "Label",
		BackgroundTransparency = 1,
		Size = props.Size,
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		Text = props.Text,
		TextColor3 = props.Color or Theme.Text,
		Font = props.Font or Theme.Font,
		TextScaled = true,
		TextXAlignment = props.Align or Enum.TextXAlignment.Center,
		LayoutOrder = props.LayoutOrder or 0,
		Parent = props.Parent,
	}, {
		UI.new("UITextSizeConstraint", { MaxTextSize = 40, MinTextSize = 8 }),
	})
end

export type ButtonProps = {
	Text: string,
	Size: UDim2,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Color: Color3?,
	LayoutOrder: number?,
	Enabled: boolean?,
	Parent: Instance?,
	Name: string?,
	OnClick: (() -> ())?,
}

local clickSound: (() -> ())? = nil

-- Lets the SoundController hook a click sound onto every button.
function UI.SetClickSound(fn: () -> ())
	clickSound = fn
end

function UI.Button(props: ButtonProps): TextButton
	local enabled = props.Enabled ~= false
	local button = UI.new("TextButton", {
		Name = props.Name or "Button",
		Size = props.Size,
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundColor3 = if enabled then props.Color or Theme.Accent else Theme.Disabled,
		AutoButtonColor = enabled,
		Text = props.Text,
		TextColor3 = Theme.Text,
		Font = Theme.Font,
		TextScaled = true,
		LayoutOrder = props.LayoutOrder or 0,
		Selectable = enabled,
		Parent = props.Parent,
	}, {
		UI.Corner(12),
		UI.Stroke(Color3.new(0, 0, 0), 2),
		UI.new("UITextSizeConstraint", { MaxTextSize = 30, MinTextSize = 8 }),
		UI.new(
			"UIPadding",
			{
				PaddingLeft = UDim.new(0, 6),
				PaddingRight = UDim.new(0, 6),
				PaddingTop = UDim.new(0, 4),
				PaddingBottom = UDim.new(0, 4),
			}
		),
	}) :: TextButton
	if props.OnClick then
		local onClick = props.OnClick
		button.Activated:Connect(function()
			if not button.AutoButtonColor then
				return
			end
			if clickSound then
				clickSound()
			end
			onClick()
		end)
	end
	return button
end

export type RowProps = {
	Title: string,
	Subtitle: string?,
	SwatchColor: Color3?,
	ButtonText: string?,
	ButtonColor: Color3?,
	ButtonEnabled: boolean?,
	OnClick: (() -> ())?,
	LayoutOrder: number?,
	Parent: Instance,
}

-- A list row: colour swatch, title + subtitle, optional action button on the right.
function UI.Row(props: RowProps): Frame
	local row = UI.new("Frame", {
		Name = "Row",
		BackgroundColor3 = Theme.Row,
		Size = UDim2.new(1, 0, 0, if UI.Touch then 96 else 74),
		LayoutOrder = props.LayoutOrder or 0,
		Parent = props.Parent,
	}, { UI.Corner(12) }) :: Frame

	local textLeft = 12
	if props.SwatchColor then
		UI.new("Frame", {
			Name = "Swatch",
			BackgroundColor3 = props.SwatchColor,
			Size = UDim2.fromOffset(46, 46),
			Position = UDim2.new(0, 12, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			Parent = row,
		}, { UI.Corner(23), UI.Stroke(Color3.new(1, 1, 1), 2) })
		textLeft = 70
	end
	local buttonWidth = if props.ButtonText then (if UI.Touch then 150 else 130) else 0
	UI.Label({
		Name = "Title",
		Text = props.Title,
		Size = UDim2.new(1, -(textLeft + buttonWidth + 20), 0, if UI.Touch then 38 else 30),
		Position = UDim2.fromOffset(textLeft, if UI.Touch then 10 else 8),
		Align = Enum.TextXAlignment.Left,
		Parent = row,
	})
	if props.Subtitle then
		UI.Label({
			Name = "Subtitle",
			Text = props.Subtitle,
			Size = UDim2.new(1, -(textLeft + buttonWidth + 20), 0, if UI.Touch then 32 else 24),
			Position = UDim2.fromOffset(textLeft, if UI.Touch then 52 else 40),
			Color = Theme.SubText,
			Font = Theme.BodyFont,
			Align = Enum.TextXAlignment.Left,
			Parent = row,
		})
	end
	if props.ButtonText then
		UI.Button({
			Name = "Action",
			Text = props.ButtonText,
			Size = UDim2.fromOffset(buttonWidth, if UI.Touch then 78 else 54),
			Position = UDim2.new(1, -10, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Color = props.ButtonColor,
			Enabled = props.ButtonEnabled,
			OnClick = props.OnClick,
			Parent = row,
		})
	end
	return row
end

return UI
