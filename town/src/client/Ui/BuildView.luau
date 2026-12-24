--!strict
-- The picture of building mode: district bar, building cards, repair and remove, and the rings over the plots.
-- BuildController decides what it shows. Nothing here needs exact aim: rings are only drawings, the controller
-- finds the plot nearest to a tap.
local Kit = require(script.Parent.Kit)
local Icons = require(script.Parent.Icons)
local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)

export type Card = {
	Kind: string,
	Name: string,
	Description: string,
	Costs: { { Resource: string, Amount: number, Short: boolean } },
	Locked: string?, -- "Needs 8 people"
	Wanted: boolean, -- the people are asking for one
	Wonder: boolean,
	Owned: boolean, -- a wonder that already stands; one of each is enough
	Progress: number?, -- 0..1 towards a wonder's culture, nil once there
	Place: ("Inside" | "Outside")?, -- the only sort of place it can stand in
	Elsewhere: string?, -- "Only outside", when it cannot stand in the district on screen
}

export type Marker = {
	Position: Vector2, -- layout pixels
	Look: "Empty" | "Broken" | "None",
	Focus: boolean,
}

export type Inspect = {
	Title: string,
	Text: string,
	Health: number?, -- nil for things that never break
	Repair: string?, -- nil when nothing is broken
	CanRepair: boolean,
	Remove: string,
	Focus: number?, -- 1 repair, 2 remove, 3 close
}

export type Actions = {
	Done: () -> (),
	Step: (direction: number) -> (),
	Pick: (kind: string) -> (),
	Repair: () -> (),
	Remove: () -> (),
	CloseInspect: () -> (),
	Preview: (kind: string, viewport: ViewportFrame) -> (), -- puts the live model in
	Group: (name: Group) -> (),
	SwipeDistance: number,
}

-- In a cave the cards come in two groups: what people live and work in, and what is only nice to look at.
export type Group = "Build" | "Decor"

type CardParts = {
	Root: TextButton,
	Panel: Frame,
	Edge: UIStroke,
	Costs: { TextLabel },
	Progress: { Bar: Kit.Bar, Text: TextLabel }?,
	Viewport: ViewportFrame,
}

local BuildView = {}

local TAB_GAP = 5 -- between the tabs and the cards

-- What the tabs take from the cards.
local function tabsWidth(layout: Layout.Build): number
	return if layout.Tabs then layout.Tabs + TAB_GAP else 0
end

local GROUPS: { { Name: Group, Icon: string, Text: string } } = {
	{ Name = "Build", Icon = "House", Text = "Rooms" },
	{ Name = "Decor", Icon = "Decor", Text = "Decor" },
}
local INSET = 5
local PAD = 3 -- room for a picked card's thick edge

function BuildView.new(root: Frame, actions: Actions)
	local view = {}
	local layout: Layout.Build? = nil

	local markers = Kit.Box({ Name = "Markers", Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = root })
	local pool: { Frame } = {}

	-- District bar
	local bar = Kit.Box({ Name = "Bar", ZIndex = 3, Parent = root })
	local district = Kit.Panel({ Name = "District", Active = true, Parent = bar })
	local previous = Kit.Key({
		Name = "Previous",
		Icon = "Left",
		Color = Theme.Sky,
		Position = UDim2.new(0, 4, 0.5, -22),
		Parent = district,
	}, function()
		actions.Step(-1)
	end)
	local following = Kit.Key({
		Name = "Next",
		Icon = "Right",
		Color = Theme.Sky,
		Position = UDim2.new(1, -48, 0.5, -22),
		Parent = district,
	}, function()
		actions.Step(1)
	end)
	local keyHints: { TextLabel } = {}
	for index, key in { previous, following } do
		local label = Kit.Label({
			Name = "KeyHint",
			Heading = true,
			TextSize = 11,
			TextColor3 = Theme.OnColor,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.new(0, 0, 1, -14),
			Size = UDim2.new(1, 0, 0, 12),
			ZIndex = 20,
			Parent = key.Face,
		})
		keyHints[index] = label
	end
	local name = Kit.Label({
		Name = "Title",
		Heading = true,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(50, 3),
		Size = UDim2.new(1, -100, 0, 19),
		Parent = district,
	})
	local sub = Kit.Label({
		Name = "Sub",
		TextSize = 12,
		TextWrapped = true,
		TextColor3 = Theme.InkSoft,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		LineHeight = 0.95,
		Position = UDim2.fromOffset(50, 21),
		Size = UDim2.new(1, -100, 0, 30),
		Parent = district,
	})
	-- How far along a request is that is about digging
	local goalBar = Kit.Bar({
		Name = "Goal",
		Position = UDim2.new(0, 54, 1, -9),
		Size = UDim2.new(1, -108, 0, 5),
		Visible = false,
		Parent = district,
	}, Theme.Persimmon)
	local done = Kit.Key({
		Name = "Done",
		Text = "Done",
		TextSize = 18,
		Color = Theme.Leaf,
		Parent = bar,
	}, actions.Done)

	-- Swiping across the bar changes district too.
	district.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType ~= Enum.UserInputType.Touch
			and input.UserInputType ~= Enum.UserInputType.MouseButton1
		then
			return
		end
		local from = input.Position.X
		local connection: RBXScriptConnection
		connection = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				connection:Disconnect()
				local moved = input.Position.X - from
				if math.abs(moved) >= actions.SwipeDistance then
					actions.Step(if moved < 0 then 1 else -1)
				end
			elseif input.UserInputState == Enum.UserInputState.Cancel then
				connection:Disconnect()
			end
		end)
	end)

	-- Cards
	local tray = Kit.Panel({ Name = "Cards", Active = true, Radius = 18, ZIndex = 3, Parent = root })
	local list: ScrollingFrame = Kit.new("ScrollingFrame", {
		Name = "List",
		BackgroundTransparency = 1,
		-- Inside the tray's round corners, which a scrolling frame would not follow.
		Position = UDim2.fromOffset(INSET, INSET),
		Size = UDim2.new(1, -INSET * 2, 1, -INSET * 2),
		ScrollBarThickness = 0,
		CanvasSize = UDim2.new(),
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		Selectable = false,
		Parent = tray,
	})
	local tabs: { [string]: Kit.Key } = {}
	for _, info in GROUPS do
		tabs[info.Name] = Kit.Key({
			Name = info.Name .. "Tab",
			Icon = info.Icon,
			IconSize = 20,
			Text = info.Text,
			TextSize = 11,
			Stack = true,
			Radius = 11,
			Color = Theme.Stone,
			Parent = tray,
		}, function()
			actions.Group(info.Name)
		end)
	end
	local cards: { [string]: CardParts } = {}
	local order: { string } = {}
	local signature = ""
	local strangers = "" -- the kinds that could not stand in the district shown last
	local picked: string? = nil
	local focused: string? = nil

	local function paint(kind: string)
		local card = cards[kind]
		if card == nil then
			return
		end
		card.Panel.BackgroundColor3 = if kind == picked then Color3.fromRGB(255, 232, 178) else Theme.OnColor
		card.Edge.Color = if kind == focused
			then Theme.Sky
			elseif kind == picked then Theme.Persimmon
			else Theme.PaperEdge
		card.Edge.Thickness = if kind == picked or kind == focused then 4 else 2
	end

	-- `down` lays the cards in a column, `side` puts the picture beside the words
	local function makeCard(info: Card, index: number, down: boolean, side: boolean, size: Layout.Rect): CardParts
		local position = if down
			then UDim2.fromOffset(PAD, PAD + (index - 1) * (size.H + 8))
			else UDim2.fromOffset(PAD + (index - 1) * (size.W + 8), PAD)
		local card: TextButton = Kit.new("TextButton", {
			Name = info.Kind,
			Text = "",
			AutoButtonColor = false,
			Selectable = false, -- BuildController moves the focus itself
			BackgroundTransparency = 1,
			Position = position,
			Size = UDim2.fromOffset(size.W, size.H),
			Parent = list,
		})
		local panel = Kit.new("Frame", {
			Name = "Panel",
			BackgroundColor3 = Theme.OnColor,
			Size = UDim2.fromScale(1, 1),
			Parent = card,
		})
		Kit.Corner(panel, 12)
		local edge = Kit.Stroke(panel)
		local previewW = if side then 64 else size.W - 12
		local previewH = if side then size.H - 12 else size.H - 90
		local viewport: ViewportFrame = Kit.new("ViewportFrame", {
			Name = "Preview",
			BackgroundColor3 = if info.Wonder then Color3.fromRGB(255, 222, 150) else Color3.fromRGB(196, 224, 232),
			Position = UDim2.fromOffset(6, 6),
			Size = UDim2.fromOffset(previewW, previewH),
			Ambient = Color3.fromRGB(170, 165, 160),
			LightColor = Color3.fromRGB(255, 246, 226),
			LightDirection = Vector3.new(-1, -2, -1),
			ImageTransparency = if info.Locked or info.Progress or info.Elsewhere then 0.5 else 0,
			Parent = panel,
		})
		Kit.Corner(viewport, 9)
		if info.Place then
			-- Sky or cave, in the corner of the picture
			local well = Kit.new("Frame", {
				Name = "Place",
				BackgroundColor3 = if info.Place == "Inside" then Theme.Persimmon else Theme.Sky,
				Position = UDim2.fromOffset(6 + previewW - 25, 6 + previewH - 25),
				Size = UDim2.fromOffset(22, 22),
				ZIndex = 4,
				Parent = panel,
			})
			Kit.Corner(well, 11)
			Kit.Icon(info.Place, {
				Position = UDim2.fromOffset(4, 4),
				Size = UDim2.fromOffset(14, 14),
				Parent = well,
			})
		end
		local textX = if side then 78 else 7
		local textW = size.W - textX - 6
		local textY = if side then 6 else previewH + 9
		Kit.Label({
			Name = "Title",
			Heading = true,
			Text = info.Name,
			TextSize = if #info.Name <= 14 then 15 elseif side then 13 else 14,
			TextColor3 = if info.Locked or info.Progress or info.Elsewhere then Theme.InkSoft else Theme.Ink,
			Position = UDim2.fromOffset(textX, textY),
			Size = UDim2.fromOffset(textW, 17),
			Parent = panel,
		})
		Kit.Label({
			Name = "Text",
			Text = info.Description,
			TextSize = 12,
			TextWrapped = true,
			TextColor3 = Theme.InkSoft,
			TextYAlignment = Enum.TextYAlignment.Top,
			LineHeight = 0.9,
			Position = UDim2.fromOffset(textX, textY + 17),
			Size = UDim2.fromOffset(textW, size.H - 25 - textY - 17),
			Parent = panel,
		})
		local costs: { TextLabel } = {}
		local progress = nil
		local costY = size.H - 24
		if info.Owned then
			Kit.Label({
				Name = "Owned",
				Text = "Already built",
				TextSize = 13,
				TextColor3 = Theme.Leaf:Lerp(Theme.Ink, 0.35),
				Position = UDim2.fromOffset(textX, costY),
				Size = UDim2.fromOffset(textW, 18),
				Parent = panel,
			})
		elseif info.Progress then
			progress = {
				Bar = Kit.Bar({
					Name = "Progress",
					Position = UDim2.fromOffset(textX, costY + 5),
					Size = UDim2.fromOffset(textW - 40, 8),
					Parent = panel,
				}, Theme.Honey),
				Text = Kit.Label({
					Name = "Percent",
					Heading = true,
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Right,
					Position = UDim2.fromOffset(textX + textW - 38, costY),
					Size = UDim2.fromOffset(38, 18),
					Parent = panel,
				}),
			}
		elseif info.Locked then
			Kit.Icon("Lock", {
				Position = UDim2.fromOffset(textX, costY + 1),
				Size = UDim2.fromOffset(16, 16),
				Parent = panel,
			})
			Kit.Label({
				Name = "Needs",
				Text = info.Locked,
				TextSize = 12,
				Position = UDim2.fromOffset(textX + 19, costY),
				Size = UDim2.fromOffset(textW - 19, 18),
				Parent = panel,
			})
		elseif info.Elsewhere then
			Kit.Label({
				Name = "Elsewhere",
				Text = info.Elsewhere,
				TextSize = 13,
				TextColor3 = Theme.Berry,
				Position = UDim2.fromOffset(textX, costY),
				Size = UDim2.fromOffset(textW, 18),
				Parent = panel,
			})
		else
			for slot, cost in info.Costs do
				local x = textX + (slot - 1) * 48
				Kit.Icon(cost.Resource, {
					Position = UDim2.fromOffset(x, costY),
					Size = UDim2.fromOffset(18, 18),
					Parent = panel,
				})
				costs[slot] = Kit.Label({
					Name = "Cost",
					Heading = true,
					Text = tostring(cost.Amount),
					TextSize = 15,
					Position = UDim2.fromOffset(x + 21, costY),
					Size = UDim2.fromOffset(27, 18),
					Parent = panel,
				})
			end
		end
		if info.Wanted then
			local tag = Kit.new("Frame", {
				Name = "Wanted",
				BackgroundColor3 = Theme.Persimmon,
				Position = UDim2.fromOffset(10, 10),
				Size = UDim2.fromOffset(if side then 56 else 64, 18),
				ZIndex = 4,
				Parent = panel,
			})
			Kit.Corner(tag, 9)
			Kit.Label({
				Text = "Wanted",
				TextSize = 12,
				TextColor3 = Theme.OnColor,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.fromScale(1, 1),
				Parent = tag,
			})
		end
		card.Activated:Connect(function()
			actions.Pick(info.Kind)
		end)
		actions.Preview(info.Kind, viewport)
		return { Root = card, Panel = panel, Edge = edge, Costs = costs, Progress = progress, Viewport = viewport }
	end

	function view.SetCards(infos: { Card })
		local current = layout
		if current == nil then
			return
		end
		local parts = { tostring(current.Side), tostring(current.Wide), `{current.Card.W} {current.Card.H}` }
		local outOfPlace = if infos[1] then `{infos[1].Kind} ` else ""
		for _, info in infos do
			table.insert(
				parts,
				`{info.Kind}:{info.Locked or ""}:{info.Wanted}:{info.Owned}:{info.Progress ~= nil}:{info.Elsewhere or ""}`
			)
			outOfPlace ..= if info.Elsewhere then `{info.Kind} ` else ""
		end
		local newSignature = table.concat(parts, "|")
		if newSignature ~= signature then
			signature = newSignature
			if outOfPlace ~= strangers then
				-- From the outside to the inside or back: another choice, from its start
				strangers = outOfPlace
				list.CanvasPosition = Vector2.zero
			end
			list:ClearAllChildren()
			table.clear(cards)
			table.clear(order)
			for index, info in infos do
				cards[info.Kind] = makeCard(info, index, current.Side, current.Wide, current.Card)
				table.insert(order, info.Kind)
				paint(info.Kind)
			end
			local along = if current.Side then current.Card.H else current.Card.W
			local length = PAD * 2 + #infos * (along + 8) - 8
			list.CanvasSize = if current.Side then UDim2.fromOffset(0, length) else UDim2.fromOffset(length, 0)
			list.ScrollingDirection = if current.Side then Enum.ScrollingDirection.Y else Enum.ScrollingDirection.X
		end
		for _, info in infos do
			local card = cards[info.Kind]
			for slot, label in card.Costs do
				label.TextColor3 = if info.Costs[slot].Short then Theme.Berry else Theme.Ink
			end
			if card.Progress and info.Progress then
				card.Progress.Bar.Set(info.Progress)
				card.Progress.Text.Text = `{math.floor(info.Progress * 100)}%`
			end
		end
	end

	local function reveal(kind: string)
		local card, current = cards[kind], layout
		if card == nil or current == nil then
			return
		end
		local offset = card.Root.Position
		local goal: Vector2
		if current.Side then
			goal = Vector2.new(0, offset.Y.Offset - (current.Cards.H - INSET * 2 - current.Card.H) / 2)
			goal = Vector2.new(
				0,
				math.clamp(goal.Y, 0, math.max(0, list.CanvasSize.Y.Offset - current.Cards.H + INSET * 2))
			)
		else
			goal = Vector2.new(
				offset.X.Offset - (current.Cards.W - tabsWidth(current) - INSET * 2 - current.Card.W) / 2,
				0
			)
			goal = Vector2.new(
				math.clamp(
					goal.X,
					0,
					math.max(0, list.CanvasSize.X.Offset - current.Cards.W + tabsWidth(current) + INSET * 2)
				),
				0
			)
		end
		-- CanvasPosition is in screen pixels, the rest of the layout is not.
		local scale = if current.Cards.W > 0 then tray.AbsoluteSize.X / current.Cards.W else 1
		Kit.Tween(list, 0.25, { CanvasPosition = goal * scale })
	end

	function view.SetPicked(kind: string?, show: boolean)
		local before = picked
		picked = kind
		if before then
			paint(before)
		end
		if kind then
			paint(kind)
			if show then
				reveal(kind)
			end
			if kind ~= before and cards[kind] then
				Kit.Bump(cards[kind].Panel, 0.05)
			end
		end
	end

	-- Gamepad and arrow keys.
	function view.FocusCard(kind: string?)
		local before = focused
		focused = kind
		if before then
			paint(before)
		end
		if kind then
			paint(kind)
			reveal(kind)
		end
	end

	function view.Order(): { string }
		return order
	end

	function view.Viewport(kind: string): ViewportFrame?
		local card = cards[kind]
		return if card then card.Viewport else nil
	end

	-- Nudges the tray when someone taps a plot before picking a building.
	function view.NudgeCards()
		Kit.Bump(tray, 0.04)
	end

	-- Repair and remove take the place of the cards
	local sheet =
		Kit.Panel({ Name = "Inspect", Active = true, Radius = 18, Visible = false, ZIndex = 4, Parent = root })
	local sheetTitle = Kit.Label({
		Name = "Title",
		Heading = true,
		TextSize = 20,
		Position = UDim2.fromOffset(16, 8),
		Size = UDim2.new(1, -76, 0, 24),
		Parent = sheet,
	})
	local sheetText = Kit.Label({
		Name = "Text",
		TextSize = 13,
		TextWrapped = true,
		TextColor3 = Theme.InkSoft,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(16, 32),
		Size = UDim2.new(1, -76, 0, 32),
		Parent = sheet,
	})
	local sheetHealth = Kit.Bar({
		Name = "Health",
		Position = UDim2.fromOffset(16, 70),
		Size = UDim2.new(1, -32, 0, 10),
		Parent = sheet,
	}, Theme.Leaf)
	local repair = Kit.Key({
		Name = "Repair",
		Text = "Repair",
		TextSize = 16,
		Color = Theme.Leaf,
		Position = UDim2.fromOffset(14, 92),
		Size = UDim2.new(0.5, -18, 0, 56),
		Parent = sheet,
	}, actions.Repair)
	local remove = Kit.Key({
		Name = "Remove",
		Text = "Remove",
		TextSize = 16,
		Color = Theme.Berry,
		Position = UDim2.new(0.5, 4, 0, 92),
		Size = UDim2.new(0.5, -18, 0, 56),
		Parent = sheet,
	}, actions.Remove)
	local closeSheet = Kit.Key({
		Name = "Close",
		Icon = "Close",
		IconSize = 18,
		Color = Theme.Stone,
		Position = UDim2.new(1, -52, 0, 8),
		Parent = sheet,
	}, actions.CloseInspect)

	local trayShown, inspected = true, false
	-- Whether there are cards to choose from: not while digging.
	function view.SetTray(shown: boolean)
		trayShown = shown
		tray.Visible = shown and not inspected
	end

	function view.SetInspect(info: Inspect?)
		sheet.Visible = info ~= nil
		inspected = info ~= nil
		tray.Visible = trayShown and not inspected
		if info == nil then
			return
		end
		sheetTitle.Text = info.Title
		sheetText.Text = info.Text
		local health = info.Health or 1
		sheetHealth.Root.Visible = info.Health ~= nil
		sheetHealth.Set(health, if health > 0.7 then Theme.Leaf elseif health > 0.35 then Theme.Honey else Theme.Berry)
		repair.Root.Visible = info.Health ~= nil
		remove.Root.Position = if info.Health then UDim2.new(0.5, 4, 0, 92) else UDim2.new(0.25, 0, 0, 92)
		repair.SetText(info.Repair or "All good")
		repair.SetEnabled(info.Repair ~= nil and info.CanRepair)
		remove.SetText(info.Remove)
		repair.SetFocus(info.Focus == 1)
		remove.SetFocus(info.Focus == 2)
		closeSheet.SetFocus(info.Focus == 3)
	end

	-- `tone` colours the second line: plain hint, an instruction, or a reason.
	-- `share` shows how far along it is, 0..1.
	function view.SetDistrict(title: string, text: string, tone: "Hint" | "Do" | "No", share: number?)
		goalBar.Root.Visible = share ~= nil
		goalBar.Set(share or 0)
		name.Text = title
		sub.Text = text
		sub.TextColor3 = if tone == "Do"
			then Theme.Persimmon:Lerp(Theme.Ink, 0.25)
			elseif tone == "No" then Theme.Berry
			else Theme.InkSoft
	end

	function view.SetGroup(group: Group)
		for id, tab in tabs do
			tab.SetColor(if id == group then Theme.Persimmon else Theme.Stone)
		end
	end

	function view.SetMarkers(wanted: { Marker })
		for index, marker in wanted do
			local ring = pool[index]
			if ring == nil then
				ring = Kit.new("Frame", {
					Name = "Ring",
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = Theme.Leaf,
					Size = UDim2.fromOffset(28, 28),
					Parent = markers,
				})
				Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = ring })
				Kit.new("UIStroke", {
					Name = "Edge",
					Color = Theme.OnColor,
					Thickness = 3,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Parent = ring,
				})
				Kit.Box({
					Name = "Icon",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(16, 16),
					Parent = ring,
				})
				pool[index] = ring
			end
			local icon = ring:FindFirstChild("Icon") :: Frame
			local edge = ring:FindFirstChild("Edge") :: UIStroke
			local show = marker.Look ~= "None"
			ring.Visible = show or marker.Focus
			ring.Position = UDim2.fromOffset(marker.Position.X, marker.Position.Y)
			ring.Size = if marker.Focus then UDim2.fromOffset(48, 48) else UDim2.fromOffset(28, 28)
			ring.BackgroundTransparency = if marker.Focus then 1 else 0.1
			ring.BackgroundColor3 = if marker.Look == "Broken" then Theme.Berry else Theme.Leaf
			edge.Color = if marker.Focus then Theme.Honey else Theme.OnColor
			icon.Visible = show and not marker.Focus
			Icons.Draw(icon, if marker.Look == "Broken" then "Alert" else "Plus")
		end
		for index = #wanted + 1, #pool do
			pool[index].Visible = false
		end
	end

	function view.Apply(newLayout: Layout.Build, input: "Touch" | "Gamepad" | "Keys")
		layout = newLayout
		Layout.Place(bar, newLayout.Bar)
		Layout.Place(tray, newLayout.Cards)
		local tabW = newLayout.Tabs or 0
		local beside = tabsWidth(newLayout)
		list.Position = UDim2.fromOffset(INSET + beside, INSET)
		list.Size = UDim2.new(1, -INSET * 2 - beside, 1, -INSET * 2)
		local tabH = (newLayout.Cards.H - 12) / 2
		for index, info in GROUPS do
			local tab = tabs[info.Name].Root
			tab.Visible = beside > 0
			tab.Position = UDim2.fromOffset(4, 4 + (index - 1) * (tabH + 4))
			tab.Size = UDim2.fromOffset(tabW, tabH)
		end
		local sheetAt = newLayout.Sheet
		local sheetW = math.min(sheetAt.W, 460)
		Layout.Place(sheet, {
			X = sheetAt.X + (sheetAt.W - sheetW) / 2,
			Y = sheetAt.Y,
			W = sheetW,
			H = sheetAt.H,
		})
		local doneWidth = if input == "Touch" then 74 else 96
		district.Size = UDim2.new(1, -doneWidth - 6, 1, 0)
		done.Root.Position = UDim2.new(1, -doneWidth, 0, 0)
		done.Root.Size = UDim2.new(0, doneWidth, 1, 0)
		done.SetText(if input == "Touch" then "Done" else "Done [B]")
		for _, key in { previous, following } do
			if key.Icon then
				key.Icon.Position = UDim2.new(0.5, 0, 0.5, if input == "Touch" then 0 else -6)
			end
		end
		keyHints[1].Text = if input == "Keys" then "Q" elseif input == "Gamepad" then "LB" else ""
		keyHints[2].Text = if input == "Keys" then "E" elseif input == "Gamepad" then "RB" else ""
	end

	return view
end

return BuildView
