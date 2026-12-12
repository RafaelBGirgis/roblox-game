--!strict
-- UI toolkit for the client: the "storybook" theme plus builders for buttons, icon buttons, labels and
-- list rows. Light cream cards with dark ink text; chunky coloured buttons with a darker bottom lip,
-- outlined white text and a press bounce. Icons are emoji (no image assets).
-- Everything is sized for touch first (big buttons) and scaled for the screen by the HUD's UIScale.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local SproutModel = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SproutModel"))

local UI = {}

-- Touch devices get larger tap targets and compact corner grids instead of side columns.
UI.Touch = UserInputService.TouchEnabled

UI.Theme = table.freeze({
	-- Surfaces
	Panel = Color3.fromRGB(252, 245, 230), -- cream card
	PanelLight = Color3.fromRGB(255, 251, 242),
	Row = Color3.fromRGB(255, 255, 255),
	Line = Color3.fromRGB(226, 214, 190), -- thin borders on cards
	Ink = Color3.fromRGB(58, 48, 82), -- outlines and dark text
	-- Text
	Text = Color3.fromRGB(58, 48, 82), -- on cream / white
	SubText = Color3.fromRGB(124, 112, 146),
	Heading = Color3.fromRGB(196, 112, 16), -- section titles on cream
	OnColor = Color3.fromRGB(255, 255, 255), -- on coloured buttons and pills
	-- Colours
	Accent = Color3.fromRGB(64, 196, 178),
	Good = Color3.fromRGB(86, 196, 92),
	Bad = Color3.fromRGB(238, 92, 96),
	Gold = Color3.fromRGB(255, 190, 48),
	Blue = Color3.fromRGB(78, 156, 250),
	Purple = Color3.fromRGB(170, 112, 232),
	Pink = Color3.fromRGB(240, 110, 178),
	Disabled = Color3.fromRGB(160, 156, 172),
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

-- Border outline. Defaults to the theme's ink colour.
function UI.Stroke(color: Color3?, thickness: number?): UIStroke
	return UI.new("UIStroke", {
		Color = color or Theme.Ink,
		Thickness = thickness or 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

-- Outline around the text itself (white text on coloured buttons).
function UI.TextStroke(thickness: number?): UIStroke
	return UI.new("UIStroke", {
		Name = "TextStroke",
		Color = Theme.Ink,
		Thickness = thickness or 1.6,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
	})
end

function UI.Padding(pixels: number): UIPadding
	local p = UDim.new(0, pixels)
	return UI.new("UIPadding", { PaddingTop = p, PaddingBottom = p, PaddingLeft = p, PaddingRight = p })
end

-- Fraction of a button's height taken by the darker lip along its bottom edge.
local LIP = 0.16

-- Shades the bottom of a button darker so it reads as a raised, pressable block. Being a gradient, it
-- follows the button's BackgroundColor3 when that changes.
local function lipGradient(): UIGradient
	return UI.new("UIGradient", {
		Name = "Lip",
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(1 - LIP - 0.001, Color3.new(0.93, 0.93, 0.93)),
			ColorSequenceKeypoint.new(1 - LIP, Color3.new(0.7, 0.7, 0.7)),
			ColorSequenceKeypoint.new(1, Color3.new(0.7, 0.7, 0.7)),
		}),
	})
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

local clickSound: (() -> ())? = nil

-- Lets the SoundController hook a click sound onto every button.
function UI.SetClickSound(fn: () -> ())
	clickSound = fn
end

-- Press bounce + click handling shared by every button type. A button is "enabled" while its
-- AutoButtonColor is true (the builders set that from props.Enabled).
local function wireButton(button: GuiButton, onClick: (() -> ())?)
	local pressScale = UI.new("UIScale", { Name = "Press", Parent = button }) :: UIScale
	local function press(target: number)
		TweenService:Create(pressScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad), { Scale = target }):Play()
	end
	button.MouseButton1Down:Connect(function()
		if button.AutoButtonColor then
			press(0.94)
		end
	end)
	button.MouseButton1Up:Connect(function()
		press(1)
	end)
	button.MouseLeave:Connect(function()
		press(1)
	end)
	if onClick then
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
		TextColor3 = Theme.OnColor,
		Font = Theme.Font,
		TextScaled = true,
		LayoutOrder = props.LayoutOrder or 0,
		Selectable = enabled,
		Parent = props.Parent,
	}, {
		UI.Corner(14),
		UI.Stroke(Theme.Ink, 2),
		UI.TextStroke(),
		lipGradient(),
		UI.new("UITextSizeConstraint", { MaxTextSize = 30, MinTextSize = 8 }),
		-- Extra bottom padding keeps the text clear of the lip.
		UI.new("UIPadding", {
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
			PaddingTop = UDim.new(0.08, 0),
			PaddingBottom = UDim.new(LIP + 0.06, 0),
		}),
	}) :: TextButton
	wireButton(button, props.OnClick)
	return button
end

export type IconButtonProps = {
	Icon: string, -- emoji
	Label: string?,
	Size: UDim2,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Color: Color3?,
	LayoutOrder: number?,
	Parent: Instance?,
	Name: string?,
	OnClick: (() -> ())?,
}

-- Square button with a big emoji and an optional small caption. Children: "Icon", "Caption", "Badge"
-- (a red dot, hidden by default, for "something to claim").
function UI.IconButton(props: IconButtonProps): TextButton
	local button = UI.new("TextButton", {
		Name = props.Name or "IconButton",
		Size = props.Size,
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundColor3 = props.Color or Theme.Accent,
		AutoButtonColor = true,
		Text = "",
		LayoutOrder = props.LayoutOrder or 0,
		Parent = props.Parent,
	}, { UI.Corner(16), UI.Stroke(Theme.Ink, 2), lipGradient() }) :: TextButton
	local hasLabel = props.Label ~= nil
	UI.new("TextLabel", {
		Name = "Icon",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0.74, if hasLabel then 0.5 else 0.62),
		Position = UDim2.fromScale(0.5, if hasLabel then 0.07 else 0.11),
		AnchorPoint = Vector2.new(0.5, 0),
		Text = props.Icon,
		TextColor3 = Theme.OnColor,
		Font = Theme.Font,
		TextScaled = true,
		Parent = button,
	})
	if hasLabel then
		UI.new("TextLabel", {
			Name = "Caption",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(0.94, 0.25),
			Position = UDim2.fromScale(0.5, 0.57),
			AnchorPoint = Vector2.new(0.5, 0),
			Text = props.Label,
			TextColor3 = Theme.OnColor,
			Font = Theme.Font,
			TextScaled = true,
			Parent = button,
		}, { UI.TextStroke(1.4) })
	end
	UI.new("Frame", {
		Name = "Badge",
		BackgroundColor3 = Theme.Bad,
		Size = UDim2.fromOffset(18, 18),
		Position = UDim2.new(1, -2, 0, 2),
		AnchorPoint = Vector2.new(1, 0),
		Visible = false,
		ZIndex = 2,
		Parent = button,
	}, { UI.Corner(9), UI.Stroke(Theme.OnColor, 2) })
	wireButton(button, props.OnClick)
	return button
end

export type RowProps = {
	Title: string,
	Subtitle: string?,
	SwatchColor: Color3?,
	ButtonText: string?,
	ButtonColor: Color3?,
	ButtonEnabled: boolean?,
	-- Show this Sprout's 3D model in the colour tile (Silhouette = an all-dark "not found yet" shape).
	Sprout: { SeedId: string, Mutation: string?, Silhouette: boolean? }?,
	-- Show any model in the colour tile (Key identifies it for caching).
	Preview: { Key: string, Build: () -> Model }?,
	Progress: number?, -- 0..1 draws a thin progress bar along the bottom of the row
	OnClick: (() -> ())?,
	LayoutOrder: number?,
	Parent: Instance,
}

-- One template model per preview key; rows clone it (panels rebuild their rows often).
local previewTemplates: { [string]: Model } = {}

-- A small 3D preview of any model, filling `parent`. `build` makes the model the first time `key` is seen.
function UI.ModelPreview(parent: Instance, key: string, build: () -> Model, silhouette: boolean?): ViewportFrame?
	local template = previewTemplates[key]
	if template == nil then
		local ok, built = pcall(build)
		if not ok then
			return nil
		end
		template = built
		-- Effects don't render in a ViewportFrame; drop them so clones stay light.
		for _, descendant in template:GetDescendants() do
			if descendant:IsA("ParticleEmitter") or descendant:IsA("Light") or descendant:IsA("BillboardGui") then
				descendant:Destroy()
			end
		end
		template:PivotTo(CFrame.new())
		previewTemplates[key] = template
	end
	local viewport = UI.new("ViewportFrame", {
		Name = "Preview",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Ambient = Color3.fromRGB(200, 200, 200),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-1, -2, -1),
		Parent = parent,
	}) :: ViewportFrame
	local model = template:Clone()
	if silhouette then
		for _, descendant in model:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.Color = Color3.fromRGB(70, 62, 92)
				descendant.Material = Enum.Material.SmoothPlastic
			end
		end
		viewport.Ambient = Color3.fromRGB(255, 255, 255)
		viewport.LightColor = Color3.fromRGB(0, 0, 0)
	end
	model.Parent = viewport
	local boxCFrame, size = model:GetBoundingBox()
	local radius = math.max(size.X, size.Y, size.Z) / 2
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	-- Far enough to fit the whole model, looking at its front from slightly above.
	local distance = radius / math.tan(math.rad(15)) * 1.08
	local target = boxCFrame.Position
	camera.CFrame = CFrame.lookAt(target + Vector3.new(0.25, 0.3, -1).Unit * distance, target)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	return viewport
end

-- A small 3D preview of a Sprout, filling `parent`.
function UI.SproutPreview(parent: Instance, seedId: string, mutation: string?, silhouette: boolean?): ViewportFrame?
	return UI.ModelPreview(parent, `sprout|{seedId}|{mutation or ""}`, function()
		return SproutModel.Build(seedId, mutation)
	end, silhouette)
end

-- A list row: a white card with a colour tile, title + subtitle, and an optional action button.
function UI.Row(props: RowProps): Frame
	local row = UI.new("Frame", {
		Name = "Row",
		BackgroundColor3 = Theme.Row,
		Size = UDim2.new(1, 0, 0, if UI.Touch then 96 else 74),
		LayoutOrder = props.LayoutOrder or 0,
		Parent = props.Parent,
	}, { UI.Corner(14), UI.Stroke(Theme.Line, 2) }) :: Frame

	local textLeft = 14
	if props.SwatchColor then
		local swatch = UI.new("Frame", {
			Name = "Swatch",
			BackgroundColor3 = props.SwatchColor,
			Size = UDim2.fromOffset(48, 48),
			Position = UDim2.new(0, 12, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			Parent = row,
		}, { UI.Corner(14), UI.Stroke(Theme.Ink, 2) })
		-- Soft highlight so the tile looks glossy rather than flat.
		UI.new("Frame", {
			Name = "Shine",
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.55,
			Size = UDim2.fromScale(0.5, 0.26),
			Position = UDim2.fromScale(0.16, 0.14),
			Parent = swatch,
		}, { UI.Corner(8) })
		if props.Preview then
			swatch.BackgroundColor3 = props.SwatchColor:Lerp(Color3.new(1, 1, 1), 0.62)
			if UI.ModelPreview(swatch, props.Preview.Key, props.Preview.Build) then
				local shine = swatch:FindFirstChild("Shine")
				if shine then
					shine:Destroy()
				end
			end
		end
		if props.Sprout then
			-- Pale tile so the model stands out against it.
			swatch.BackgroundColor3 = props.SwatchColor:Lerp(Color3.new(1, 1, 1), 0.62)
			if UI.SproutPreview(swatch, props.Sprout.SeedId, props.Sprout.Mutation, props.Sprout.Silhouette) then
				local shine = swatch:FindFirstChild("Shine")
				if shine then
					shine:Destroy()
				end
			end
		end
		textLeft = 72
	end
	local buttonWidth = if props.ButtonText then (if UI.Touch then 150 else 130) else 0
	local barLift = if props.Progress then 3 else 0 -- text moves up slightly to make room for the bar
	UI.Label({
		Name = "Title",
		Text = props.Title,
		Size = UDim2.new(1, -(textLeft + buttonWidth + 20), 0, if UI.Touch then 38 else 30),
		Position = UDim2.fromOffset(textLeft, (if UI.Touch then 10 else 8) - barLift),
		Align = Enum.TextXAlignment.Left,
		Parent = row,
	})
	if props.Subtitle then
		UI.Label({
			Name = "Subtitle",
			Text = props.Subtitle,
			Size = UDim2.new(1, -(textLeft + buttonWidth + 20), 0, if UI.Touch then 32 else 24),
			Position = UDim2.fromOffset(textLeft, (if UI.Touch then 52 else 40) - barLift * 2),
			Color = Theme.SubText,
			Font = Theme.BodyFont,
			Align = Enum.TextXAlignment.Left,
			Parent = row,
		})
	end
	if props.Progress then
		local track = UI.new("Frame", {
			Name = "Progress",
			BackgroundColor3 = Theme.Line,
			Size = UDim2.new(1, -(textLeft + buttonWidth + 24), 0, 6),
			Position = UDim2.new(0, textLeft, 1, -9),
			AnchorPoint = Vector2.new(0, 1),
			Parent = row,
		}, { UI.Corner(3) })
		UI.new("Frame", {
			Name = "Fill",
			BackgroundColor3 = if props.Progress >= 1 then Theme.Good else Theme.Blue,
			Size = UDim2.fromScale(math.clamp(props.Progress, 0, 1), 1),
			Parent = track,
		}, { UI.Corner(3) })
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
