--!strict
-- Small UI toolkit: plates of carved stone, words, stone keys that sink when pressed, bars and icons.
-- Builds instances only; it knows nothing about the town.
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)

local Kit = {}

type Props = { [string]: any }

local LIP = 3 -- pixels of shadow under a key
local LIGHT = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(196, 198, 204)) -- falls on stone from above
local clickSound: (() -> ())? = nil

-- SoundController sets what a key press sounds like.
function Kit.OnClick(fn: () -> ())
	clickSound = fn
end

function Kit.new(className: string, props: Props?): any
	local instance = Instance.new(className) :: any
	local parent = nil
	for key, value in props or {} :: Props do
		if key == "Parent" then
			parent = value
		else
			instance[key] = value
		end
	end
	if instance:IsA("GuiObject") and (props == nil or props.BorderSizePixel == nil) then
		instance.BorderSizePixel = 0
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

-- The corner of something cut from stone; asking for a rounder one gives this one.
local function cut(radius: number?): number
	return math.min(radius or Theme.Radius, Theme.Radius)
end

local function lit(parent: Instance)
	Kit.new("UIGradient", { Name = "Light", Color = LIGHT, Rotation = 90, Parent = parent })
end

function Kit.Corner(parent: Instance, radius: number?): UICorner
	return Kit.new("UICorner", { CornerRadius = UDim.new(0, radius or Theme.Radius), Parent = parent })
end

function Kit.Stroke(parent: Instance, color: Color3?, thickness: number?): UIStroke
	return Kit.new("UIStroke", {
		Color = color or Theme.Edge,
		Thickness = thickness or 1.5,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

function Kit.Tween(instance: Instance, seconds: number, goal: Props, style: Enum.EasingStyle?): Tween
	local reduced = GuiService.ReducedMotionEnabled
	local easing = if reduced then Enum.EasingStyle.Linear else style or Enum.EasingStyle.Quad
	local tween = TweenService:Create(instance, TweenInfo.new(if reduced then 0.01 else seconds, easing), goal)
	tween:Play()
	return tween
end

-- An invisible holder.
function Kit.Box(props: Props): Frame
	local frame = Kit.new("Frame", { BackgroundTransparency = 1 })
	for key, value in props do
		if key ~= "Parent" then
			frame[key] = value
		end
	end
	frame.Parent = props.Parent
	return frame
end

-- Darkens everything behind a sheet. Reaches past the edges, or the strip beside Roblox's own buttons stays bright.
function Kit.Dim(parent: GuiObject, transparency: number)
	Kit.new("Frame", {
		Name = "Dim",
		BackgroundColor3 = Theme.Shade,
		BackgroundTransparency = transparency,
		Position = UDim2.fromOffset(-200, -200),
		Size = UDim2.new(1, 400, 1, 400),
		ZIndex = 0,
		Parent = parent,
	})
end

-- A plate of stone. `Edge` sets the border colour; `Carved` cuts a second line and four studs into it, for whole sheets.
function Kit.Panel(props: Props): Frame
	local frame = Kit.new("Frame", { BackgroundColor3 = Theme.Slate })
	for key, value in props do
		if key ~= "Parent" and key ~= "Radius" and key ~= "Edge" and key ~= "Carved" then
			frame[key] = value
		end
	end
	Kit.Corner(frame, cut(props.Radius))
	Kit.Stroke(frame, props.Edge)
	lit(frame)
	if props.Carved then
		local line = Kit.Box({
			Name = "Line",
			Position = UDim2.fromOffset(4, 4),
			Size = UDim2.new(1, -8, 1, -8),
			ZIndex = 0,
			Parent = frame,
		})
		Kit.Corner(line, 3)
		Kit.Stroke(line, Theme.Edge:Lerp(Theme.Slate, 0.6), 1)
		for index = 0, 3 do
			Kit.new("Frame", {
				Name = "Stud",
				BackgroundColor3 = Theme.Honey,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(
					index % 2,
					if index % 2 == 0 then 4 else -4,
					index // 2,
					if index < 2 then 4 else -4
				),
				Size = UDim2.fromOffset(8, 8),
				Rotation = 45,
				Parent = frame,
			})
		end
	end
	frame.Parent = props.Parent
	return frame
end

function Kit.Label(props: Props): TextLabel
	local label = Kit.new("TextLabel", {
		BackgroundTransparency = 1,
		TextColor3 = Theme.Text,
		TextSize = 14,
		FontFace = Theme.Body,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	})
	for key, value in props do
		if key ~= "Parent" and key ~= "Heading" then
			label[key] = value
		end
	end
	if props.Heading then
		label.FontFace = Theme.Heading
	end
	label.Parent = props.Parent
	return label
end

function Kit.Icon(name: string, props: Props): Frame
	local holder = Kit.Box(props)
	Icons.Draw(holder, name)
	return holder
end

export type Bar = { Root: Frame, Fill: Frame, Set: (share: number, color: Color3?) -> () }

function Kit.Bar(props: Props, color: Color3): Bar
	local root = Kit.new("Frame", { BackgroundColor3 = Theme.Well })
	for key, value in props do
		if key ~= "Parent" then
			root[key] = value
		end
	end
	Kit.Corner(root, 2)
	local fill = Kit.new("Frame", {
		Name = "Fill",
		BackgroundColor3 = color,
		Size = UDim2.fromScale(0, 1),
		Visible = false,
		Parent = root,
	})
	Kit.Corner(fill, 2)
	lit(fill)
	root.Parent = props.Parent
	local shown = 0
	return {
		Root = root,
		Fill = fill,
		Set = function(share: number, newColor: Color3?)
			share = math.clamp(share, 0, 1)
			if newColor then
				fill.BackgroundColor3 = newColor
			end
			fill.Visible = share > 0.005
			if math.abs(share - shown) > 0.002 then
				shown = share
				Kit.Tween(fill, 0.35, { Size = UDim2.fromScale(share, 1) })
			end
		end,
	}
end

export type Key = {
	Root: TextButton,
	Face: Frame,
	Label: TextLabel?,
	Icon: Frame?,
	SetText: (text: string) -> (),
	SetColor: (color: Color3) -> (),
	SetEnabled: (enabled: boolean) -> (),
	SetFocus: (focused: boolean) -> (),
	Press: () -> (), -- as if tapped (keys and gamepads)
}

-- A stone key. Props: Name, Position, Size, Color, Text, TextSize, Icon, IconSize, Stack (icon over text), Parent.
function Kit.Key(props: Props, onPress: () -> ()): Key
	local color: Color3 = props.Color or Theme.Persimmon
	local enabled = true
	local radius = cut(props.Radius)
	local root: TextButton = Kit.new("TextButton", {
		Name = props.Name or "Key",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Position = props.Position or UDim2.new(),
		Size = props.Size or UDim2.fromOffset(Theme.Tap, Theme.Tap),
	})
	local lip = Kit.new("Frame", {
		Name = "Lip",
		Size = UDim2.new(1, 0, 1, -LIP),
		Position = UDim2.fromOffset(0, LIP),
		BackgroundColor3 = color:Lerp(Theme.Shade, 0.6),
		Parent = root,
	})
	Kit.Corner(lip, radius)
	local face = Kit.new("Frame", {
		Name = "Face",
		Size = UDim2.new(1, 0, 1, -LIP),
		BackgroundColor3 = color,
		ZIndex = 2,
		Parent = root,
	})
	Kit.Corner(face, radius)
	lit(face)
	local rim = Kit.Stroke(face, color:Lerp(Theme.OnColor, 0.28), 1)
	local focus = Kit.new("UIStroke", {
		Name = "Focus",
		Color = Theme.Rune,
		Thickness = 3,
		Enabled = false,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = face,
	})

	local iconSize = props.IconSize or 22
	local icon: Frame? = nil
	local label: TextLabel? = nil
	if props.Icon then
		local position = UDim2.fromScale(0.5, 0.5)
		if props.Text and props.Stack then
			position = UDim2.new(0.5, 0, 0.5, -(props.TextSize or 16) / 2 - 1)
		elseif props.Text then
			position = UDim2.new(0, 12 + iconSize / 2, 0.5, 0)
		end
		icon = Kit.Icon(props.Icon, {
			Name = "Icon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = position,
			Size = UDim2.fromOffset(iconSize, iconSize),
			Parent = face,
		})
	end
	if props.Text then
		local left = if props.Icon and not props.Stack then 12 + iconSize + 4 else 4
		label = Kit.Label({
			Name = "Text",
			Heading = true,
			Text = props.Text,
			TextSize = props.TextSize or 16,
			TextColor3 = Theme.OnColor,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextWrapped = true,
			Position = if props.Stack then UDim2.new(0, 0, 0.5, iconSize / 2 - 4) else UDim2.fromOffset(left, 0),
			Size = if props.Stack
				then UDim2.new(1, 0, 0, (props.TextSize or 16) + 4)
				else UDim2.new(1, -left - 4, 1, 0),
			Parent = face,
		})
	end

	local function sink(down: boolean)
		Kit.Tween(face, 0.07, { Position = UDim2.fromOffset(0, if down then LIP - 1 else 0) })
	end
	root.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			sink(true)
		end
	end)
	root.InputEnded:Connect(function()
		sink(false)
	end)
	local function press()
		if clickSound then
			clickSound()
		end
		onPress()
	end
	root.Activated:Connect(press)
	root.Parent = props.Parent

	return {
		Root = root,
		Face = face,
		Label = label,
		Icon = icon,
		SetText = function(text: string)
			if label then
				label.Text = text
			end
		end,
		SetColor = function(newColor: Color3)
			color = newColor
			local shown = if enabled then color else Theme.Stone
			face.BackgroundColor3 = shown
			lip.BackgroundColor3 = shown:Lerp(Theme.Shade, 0.6)
			rim.Color = shown:Lerp(Theme.OnColor, 0.28)
		end,
		SetEnabled = function(newEnabled: boolean)
			enabled = newEnabled
			local shown = if enabled then color else Theme.Stone
			face.BackgroundColor3 = shown
			lip.BackgroundColor3 = shown:Lerp(Theme.Shade, 0.6)
			rim.Color = shown:Lerp(Theme.OnColor, 0.28)
		end,
		SetFocus = function(focused: boolean)
			focus.Enabled = focused
		end,
		Press = press,
	}
end

-- A fat arrow that points down; its tip is where it is put. The caller moves it up and down.
function Kit.Arrow(parent: Instance, zIndex: number): Frame
	local arrow = Kit.Box({
		Name = "Arrow",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(40, 38),
		ZIndex = zIndex,
		Visible = false,
		Parent = parent,
	})
	for layer, color in { Theme.OnColor, Theme.Persimmon } do
		local grow = if layer == 1 then 4 else 0
		for _, shape in { { 20, 13, 13, 24, 0 }, { 11, 23, 25, 12, 45 }, { 29, 23, 25, 12, -45 } } do
			local bar = Kit.new("Frame", {
				Name = "Bar",
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = color,
				Position = UDim2.fromOffset(shape[1], shape[2]),
				Size = UDim2.fromOffset(shape[3] + grow, shape[4] + grow),
				Rotation = shape[5],
				ZIndex = layer,
				Parent = arrow,
			})
			Kit.Corner(bar, 4)
		end
	end
	return arrow
end

-- A quick swell, for numbers and cards that just changed.
function Kit.Bump(target: GuiObject, amount: number?)
	local scale = target:FindFirstChild("Bump") :: UIScale?
	if scale == nil then
		scale = Kit.new("UIScale", { Name = "Bump", Parent = target })
	end
	local swell = scale :: UIScale
	if not GuiService.ReducedMotionEnabled then
		swell.Scale = 1 + (amount or 0.12)
		Kit.Tween(swell, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end

return Kit
