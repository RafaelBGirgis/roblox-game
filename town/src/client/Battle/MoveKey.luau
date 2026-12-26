--!strict
-- One move: a chunky key that acts the moment it is touched, not when it is let go, with a cooldown that sweeps away
-- like a clock hand. It can be held.
local UserInputService = game:GetService("UserInputService")

local BattleIcons = require(script.Parent.BattleIcons)
local Kit = require(script.Parent.Parent:WaitForChild("Ui").Kit)
local Layout = require(script.Parent.Parent.Ui.Layout)
local Skin = require(script.Parent.Parent.Ui.Skin)
local Theme = require(script.Parent.Parent.Ui.Theme)

export type MoveKey = {
	Root: TextButton,
	Apply: (rect: Layout.Rect, round: boolean, hint: string?) -> (),
	-- `share` of the cooldown left (0..1), seconds left, being held, usable at all
	Set: (share: number, seconds: number, held: boolean, enabled: boolean) -> (),
	Flash: () -> (),
	LetGo: () -> (),
}

local LIP = 4
local HALF = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.499, 0),
	NumberSequenceKeypoint.new(0.501, 1),
	NumberSequenceKeypoint.new(1, 1),
})

local MoveKey = {}

function MoveKey.new(
	parent: Instance,
	name: string,
	text: string,
	color: Color3,
	onDown: () -> (),
	onUp: () -> ()
): MoveKey
	local root: TextButton = Kit.new("TextButton", {
		Name = name,
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Selectable = false, -- a gamepad has its own button for every move
		Parent = parent,
	})
	local lip = Kit.new("Frame", {
		Name = "Lip",
		Size = UDim2.new(1, 0, 1, -LIP),
		Position = UDim2.fromOffset(0, LIP),
		BackgroundColor3 = color:Lerp(Theme.Shade, 0.38),
		Parent = root,
	})
	local face = Kit.new("Frame", {
		Name = "Face",
		Size = UDim2.new(1, 0, 1, -LIP),
		BackgroundColor3 = color,
		ZIndex = 2,
		Parent = root,
	})
	local edge = Kit.Stroke(face, Theme.OnColor, 2)
	local corners = { Kit.Corner(lip), Kit.Corner(face) }
	-- A painted board, or a slice of wood where the key is round: then the ring round it has the colour
	local wood: ImageLabel? = nil
	local isRound = false
	if Skin.Has("Piece", "Key") then
		lip.Visible = false
		face.BackgroundTransparency = 1
		wood = Skin.Back(face, "Key", 1)
	end
	local function paint(shown: Color3, held: boolean)
		face.BackgroundColor3 = shown
		lip.BackgroundColor3 = shown:Lerp(Theme.Shade, 0.38)
		edge.Color = if held then Theme.Honey elseif wood then shown else Theme.OnColor
		edge.Thickness = if held then 5 elseif wood then 3 else 2
		edge.Enabled = held or isRound or wood == nil
		if wood then
			wood.ImageColor3 = if isRound then Color3.new(1, 1, 1) else shown:Lerp(Color3.new(1, 1, 1), 0.12)
		end
	end
	paint(color, false)

	local icon = Kit.Box({ Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), Parent = face })
	BattleIcons.Draw(name, icon)
	local label = Kit.Label({
		Name = "Text",
		Heading = true,
		Text = text,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 1),
		ZIndex = 4, -- stays readable under the sweep
		Parent = face,
	})
	Kit.Outline(label, 2)

	-- The sweep: two halves, each showing part of a dark copy of the face.
	local sweep = Kit.Box({ Name = "Sweep", Size = UDim2.fromScale(1, 1), ZIndex = 3, Visible = false, Parent = face })
	local gradients: { UIGradient } = {}
	local halves: { Frame } = {}
	for index = 1, 2 do
		local half = Kit.Box({
			Name = if index == 1 then "Right" else "Left",
			Position = UDim2.fromScale(if index == 1 then 0.5 else 0, 0),
			Size = UDim2.fromScale(0.5, 1),
			ClipsDescendants = true,
			Parent = sweep,
		})
		local disc = Kit.new("Frame", {
			Name = "Disc",
			BackgroundColor3 = Theme.Shade,
			BackgroundTransparency = 0.35,
			Position = UDim2.fromScale(if index == 1 then -1 else 0, 0),
			Size = UDim2.fromScale(2, 1),
			Parent = half,
		})
		table.insert(corners, Kit.Corner(disc))
		table.insert(gradients, Kit.new("UIGradient", { Transparency = HALF, Parent = disc }))
		table.insert(halves, half)
	end
	local count = Kit.Label({
		Name = "Seconds",
		Heading = true,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 4,
		Visible = false,
		Parent = face,
	})
	local badge = Kit.Label({
		Name = "Hint",
		Heading = true,
		TextSize = 13,
		TextColor3 = Theme.Ink,
		BackgroundColor3 = Theme.Paper,
		BackgroundTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0),
		ZIndex = 5,
		Visible = false,
		Parent = root,
	})
	Kit.Corner(badge, 5)
	Kit.Stroke(badge, Theme.Shade, 1.5)

	local holding: InputObject? = nil
	local function letGo()
		if holding then
			holding = nil
			onUp()
		end
	end
	root.InputBegan:Connect(function(input: InputObject)
		if
			holding == nil
			and (
				input.UserInputType == Enum.UserInputType.Touch
				or input.UserInputType == Enum.UserInputType.MouseButton1
			)
		then
			holding = input
			onDown()
		end
	end)
	-- The finger may have wandered off the key before it is lifted.
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input == holding then
			letGo()
		end
	end)

	local shownShare, shownEnabled, shownHeld = -1, true, false
	return {
		Root = root,
		Apply = function(rect: Layout.Rect, round: boolean, hint: string?)
			Layout.Place(root, rect)
			local radius = if round then UDim.new(0.5, 0) else UDim.new(0, 18)
			for _, corner in corners do
				corner.CornerRadius = radius
			end
			isRound = round
			if wood then
				Skin.Show(wood, "Piece", if round then "Slice" else "Key")
				wood.Size = if round then UDim2.new(1, 2, 1, 2) else UDim2.new(1, 2, 1, LIP + 2)
			end
			paint(if shownEnabled then color else Theme.Idle, shownHeld)
			local size = math.floor(rect.W * (if wood then 0.5 else 0.42))
			icon.Size = UDim2.fromOffset(size, size)
			icon.Position = UDim2.fromScale(0.5, if hint then 0.46 else 0.41)
			label.TextSize = if rect.W >= 80 then 15 else 12
			label.Size = UDim2.new(1, 0, 0, label.TextSize + 4)
			label.Position = UDim2.new(0.5, 0, 1, if round then -math.floor(rect.W * 0.11) else -5)
			count.TextSize = math.floor(rect.W * 0.4)
			badge.Visible = hint ~= nil
			badge.Text = hint or ""
			badge.Size = UDim2.fromOffset(if hint and #hint > 2 then 44 else 26, 20)
		end,
		Set = function(share: number, seconds: number, held: boolean, enabled: boolean)
			share = math.clamp(share, 0, 1)
			if held ~= shownHeld or enabled ~= shownEnabled then
				shownHeld, shownEnabled = held, enabled
				paint(if enabled then color else Theme.Idle, held)
				face.Position = UDim2.fromOffset(0, if held then LIP - 1 else 0)
			end
			if share ~= shownShare then
				shownShare = share
				sweep.Visible = share > 0
				-- Clock angle at which the dark part begins; it always ends at twelve.
				local from = (1 - share) * 360
				halves[1].Visible = from < 180
				gradients[1].Rotation = from + 180
				gradients[2].Rotation = math.max(from, 180) + 180
			end
			count.Visible = share > 0 and not held and seconds > 0.95
			icon.Visible = not count.Visible
			if count.Visible then
				count.Text = tostring(math.ceil(seconds))
			end
		end,
		Flash = function()
			Kit.Bump(root, 0.1)
		end,
		LetGo = letGo,
	}
end

return MoveKey
