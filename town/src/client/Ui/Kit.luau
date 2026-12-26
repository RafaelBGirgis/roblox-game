--!strict
-- Small UI toolkit: cloth in oak edges, words, painted oak keys that sink when pressed, bars and icons.
-- Builds instances only; it knows nothing about the town.
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local Icons = require(script.Parent.Icons)
local Skin = require(script.Parent.Skin)
local Theme = require(script.Parent.Theme)

local Kit = {}

type Props = { [string]: any }

local LIP = 3 -- pixels of shadow under a key
local LIGHT = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(208, 204, 198)) -- falls from above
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

-- Pale wood takes a colour a little darker than it is; this makes up for it.
local function brighter(color: Color3): Color3
	return Color3.new(math.min(1, color.R * 1.18), math.min(1, color.G * 1.18), math.min(1, color.B * 1.18))
end

-- Gives a frame one of the pieces for a body. It keeps following the frame's BackgroundColor3: `plain` shows the piece as
-- it is, any other colour a painted board. Without pictures the frame stays what it is, with an edge.
local function dress(frame: Frame, piece: string, plain: Color3, edge: Color3?)
	if not Skin.Has("Piece", piece) then
		Kit.Corner(frame, Theme.Radius)
		Kit.Stroke(frame, edge)
		lit(frame)
		return
	end
	frame.BackgroundTransparency = 1
	-- A page's beams stand outside it, so that nothing on the page touches them
	local back = Skin.Back(frame, piece, if piece == "Sheet" then 7 else 2)
	Kit.Corner(frame)
	-- Only seen where something has to stand out
	Kit.Stroke(frame, edge).Enabled = edge ~= nil
	local shown = plain
	local function follow()
		local color = frame.BackgroundColor3
		if color == shown then
			return
		end
		shown = color
		Skin.Show(back, "Piece", if color == plain then piece else "Key")
		back.ImageColor3 = if color == plain then Color3.new(1, 1, 1) else brighter(color)
	end
	frame:GetPropertyChangedSignal("BackgroundColor3"):Connect(follow)
	follow()
end

-- A frame that only looks like a key: a painted board in the frame's colour.
function Kit.Paint(frame: Frame)
	if Skin.Has("Piece", "Key") then
		frame.BackgroundTransparency = 1
		Skin.Back(frame, "Key", 1, brighter(frame.BackgroundColor3))
	else
		Kit.Corner(frame)
	end
end

-- Shows or hides what `Panel` drew, not what is on it.
function Kit.ShowBody(frame: Frame, shown: boolean)
	local skin = frame:FindFirstChild("Skin") :: ImageLabel?
	if skin then
		skin.Visible = shown
	else
		frame.BackgroundTransparency = if shown then 0 else 1
	end
end

-- One entry of a list on a page: no box, only a seam under it. Any colour but Theme.Card washes the whole row.
function Kit.Row(frame: Frame)
	local seam = Kit.new("Frame", {
		Name = "Seam",
		BackgroundColor3 = Theme.Seam,
		Position = UDim2.new(0, 4, 1, 1),
		Size = UDim2.new(1, -8, 0, 1),
		ZIndex = 0,
		Parent = frame,
	})
	Kit.Corner(frame)
	local function follow()
		local plain = frame.BackgroundColor3 == Theme.Card
		seam.Visible = plain
		frame.BackgroundTransparency = if plain then 1 else 0
	end
	frame:GetPropertyChangedSignal("BackgroundColor3"):Connect(follow)
	follow()
end

-- Something to pick from many: a small board. Gives back its edge, which shows what is wanted or in focus.
function Kit.Slip(frame: Frame, soft: boolean, edge: Color3?): UIStroke
	Kit.Corner(frame)
	if Skin.Has("Piece", "Panel") then
		frame.BackgroundTransparency = 1
		Skin.Back(frame, "Panel", 0, if soft then Color3.fromRGB(150, 150, 150) else nil)
	end
	return Kit.Stroke(frame, edge)
end

-- Cloth in an oak edge. `Carved` gives a whole page its frame of beams; `Piece` picks another body (Beam, Note).
function Kit.Panel(props: Props): Frame
	local frame = Kit.new("Frame", { BackgroundColor3 = Theme.Slate })
	for key, value in props do
		if key ~= "Parent" and key ~= "Radius" and key ~= "Edge" and key ~= "Carved" and key ~= "Piece" then
			frame[key] = value
		end
	end
	local piece = props.Piece or if props.Carved then "Sheet" else "Panel"
	dress(frame, piece, if props.Piece then frame.BackgroundColor3 else Theme.Slate, props.Edge)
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
		label.FontFace = if props.Heading == "Title" then Theme.Title else Theme.Heading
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
	Base: ImageLabel?, -- what a Token stands on
	Ring: Frame?, -- lights up round it
	SetText: (text: string) -> (),
	SetColor: (color: Color3) -> (),
	SetEnabled: (enabled: boolean) -> (),
	SetFocus: (focused: boolean) -> (),
	Press: () -> (), -- as if tapped (keys and gamepads)
}

-- A key of painted oak. Props: Name, Position, Size, Color, Text, TextSize, Icon, IconSize, Stack (icon over text), Parent.
-- `Bare` leaves only the icon; `Token` stands it on a slice of wood ("Slice") or the golem's stone ("Round").
function Kit.Key(props: Props, onPress: () -> ()): Key
	local color: Color3 = props.Color or Theme.Persimmon
	local enabled = true
	local root: TextButton = Kit.new("TextButton", {
		Name = props.Name or "Key",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Position = props.Position or UDim2.new(),
		Size = props.Size or UDim2.fromOffset(Theme.Tap, Theme.Tap),
	})
	local face = Kit.new("Frame", {
		Name = "Face",
		Size = UDim2.new(1, 0, 1, -LIP),
		BackgroundColor3 = color,
		ZIndex = 2,
		Parent = root,
	})
	local base: ImageLabel? = nil
	local paint: (shown: Color3) -> ()
	local token: string? = if props.Token and Skin.Has("Piece", props.Token) then props.Token :: string else nil
	if props.Bare or token then
		face.BackgroundTransparency = 1
		if token then
			base = Skin.Back(face, token, 0)
		end
		paint = function() end
	elseif Skin.Has("Piece", "Key") then
		face.BackgroundTransparency = 1
		local wood = Skin.Back(face, "Key", 1)
		wood.Size = UDim2.new(1, 2, 1, LIP + 2)
		paint = function(shown: Color3)
			wood.ImageColor3 = brighter(shown)
		end
	else
		Kit.Corner(face)
		lit(face)
		local lip = Kit.new("Frame", {
			Name = "Lip",
			Size = UDim2.new(1, 0, 1, -LIP),
			Position = UDim2.fromOffset(0, LIP),
			Parent = root,
		})
		Kit.Corner(lip)
		paint = function(shown: Color3)
			face.BackgroundColor3 = shown
			lip.BackgroundColor3 = shown:Lerp(Theme.Shade, 0.6)
		end
	end
	paint(color)
	local ring = face
	if token then
		ring = Kit.Box({
			Name = "Ring",
			ZIndex = 0,
			Parent = face,
		})
		Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = ring })
	elseif not face:FindFirstChildOfClass("UICorner") then
		Kit.Corner(face, 8)
	end
	local focus = Kit.new("UIStroke", {
		Name = "Focus",
		Color = Theme.Accent,
		Thickness = 4,
		Enabled = false,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = ring,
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
		Kit.Outline(label :: TextLabel, if token then 2.5 else 1.2)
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
		Base = base,
		Ring = if token then ring else nil,
		SetText = function(text: string)
			if label then
				label.Text = text
			end
		end,
		SetColor = function(newColor: Color3)
			color = newColor
			paint(if enabled then color else Theme.Idle)
		end,
		SetEnabled = function(newEnabled: boolean)
			enabled = newEnabled
			paint(if enabled then color else Theme.Idle)
		end,
		SetFocus = function(focused: boolean)
			focus.Enabled = focused
		end,
		Press = press,
	}
end

-- The key of the keyboard that does the same: a scrap of parchment on the corner of `key`, its letter in the middle.
-- Clear its Text to hide it.
function Kit.Shortcut(key: GuiObject, text: string): TextLabel
	local chip = Kit.Label({
		Name = "KeyHint",
		Heading = true,
		Text = text,
		TextSize = 12,
		TextColor3 = Theme.Ink,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		BackgroundColor3 = Theme.Paper,
		BackgroundTransparency = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.92, 0, 0.08, 1),
		Size = UDim2.fromOffset(18, 18),
		Visible = text ~= "",
		ZIndex = 20,
		Parent = key,
	})
	Kit.new("UICorner", { CornerRadius = UDim.new(0, 5), Parent = chip })
	Kit.new(
		"UIStroke",
		{ Color = Theme.Shade, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = chip }
	)
	chip:GetPropertyChangedSignal("Text"):Connect(function()
		chip.Visible = chip.Text ~= ""
	end)
	return chip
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

-- A dark line round letters, so that they read on wood and on the world.
function Kit.Outline(label: TextLabel, thickness: number?): UIStroke
	return Kit.new("UIStroke", {
		Name = "Outline",
		Color = Theme.Shade,
		Thickness = thickness or 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		Parent = label,
	})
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
