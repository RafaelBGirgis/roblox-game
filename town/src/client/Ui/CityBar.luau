--!strict
-- What the panel of the city view holds (an open district, CityLayout.City), where the city itself must stay in sight:
-- the cards of a group as one low row of tiles, the thing in hand as a slim bar, and a brush as a slim bar.
-- CityBuildView shows these pages instead of its own while the layout is a city view.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityUiConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.CityUiConfig)

local CityCheck = require(script.Parent.CityCheck)
local CityLayout = require(script.Parent.CityLayout)
local CityWords = require(script.Parent.CityWords)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Pieces = require(script.Parent.Pieces)
local Theme = require(script.Parent.Theme)

-- As CityBuildView's, which requires this module
export type Card = {
	Kind: string,
	Name: string,
	Text: string,
	Flow: CityWords.Flow,
	Workers: string?,
	Cost: { CityWords.CostPart },
	Reason: string?,
	Locked: boolean,
	Elsewhere: boolean,
	Wanted: boolean,
	Progress: number?,
}
export type Hold = {
	Card: Card,
	Status: string,
	Good: boolean,
	CanTurn: boolean,
	CanPlace: boolean,
	Place: string,
	Keys: boolean,
	Plan: boolean?,
	Row: boolean?,
	Rowing: boolean?,
	Reach: string?,
	Services: { CityCheck.Service }?,
}
export type Paint = {
	Tool: "Place" | "Dig" | "Raise" | "Unmark" | "Fill" | "Floor" | "Road" | "Water" | "Wall" | "Clear",
	Title: string,
	Text: string,
	Now: string?,
	Cost: { CityWords.CostPart },
	Problem: string?,
	Tip: string,
	Brush: number | "Box",
	Digging: string?,
	Round: boolean?, -- a round brush: its keys show circles, and it draws no rectangle
}
export type Actions = {
	Group: (group: string) -> (),
	Pick: (kind: string) -> (),
	Turn: () -> (),
	Place: () -> (),
	Plan: () -> (),
	Row: () -> (),
	PutBack: () -> (),
	Brush: (brush: any) -> (),
	StopDigging: () -> (),
}
type Picture = (parent: Instance, kind: string, size: number, dim: boolean) -> ViewportFrame

local CityBar = {}

local KEY = 46 -- the keys of a bar
local PICTURE = 42

-- `pages`: the frames "Tiles", "Bar" and "Brush" inside the panel.
function CityBar.new(pages: { [string]: Frame }, actions: Actions, picture: Picture)
	local view = {}

	-- Tiles -----------------------------------------------------------------------------------------------------------

	local tabsBox = Kit.Box({ Name = "Tabs", Parent = pages.Tiles })
	local tabs: { [string]: Kit.Key } = {}
	local tabDots: { [string]: Frame } = {}
	for _, info in CityWords.Groups do
		local key = Kit.Key({
			Name = info.Id,
			Icon = info.Icon,
			IconSize = 20,
			Text = info.Name,
			TextSize = 12,
			Stack = true,
			Radius = 14,
			Color = Theme.Stone,
			Parent = tabsBox,
		}, function()
			actions.Group(info.Id)
		end)
		tabs[info.Id] = key
		local dot = Kit.new("Frame", {
			Name = "Wanted",
			BackgroundColor3 = Theme.Persimmon,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -5, 0, 5),
			Size = UDim2.fromOffset(12, 12),
			ZIndex = 6,
			Visible = false,
			Parent = key.Root,
		})
		Kit.Corner(dot, 6)
		tabDots[info.Id] = dot
	end
	local list = Pieces.List(pages.Tiles, "List")
	local tiles: { [string]: { Root: TextButton, Edge: UIStroke, Wanted: boolean } } = {}
	local order: { string } = {}
	local signature = ""
	local focused: string? = nil

	-- A picture, the name, and the price or why not.
	local function makeTile(info: Card, where: Layout.Rect)
		local soft = info.Locked or info.Elsewhere
		local root: TextButton = Kit.new("TextButton", {
			Name = info.Kind,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			BackgroundTransparency = 1,
			Parent = list,
		})
		Layout.Place(root, where)
		local face = Kit.new("Frame", {
			Name = "Panel",
			BackgroundColor3 = if soft then Theme.Well else Theme.Card,
			Size = UDim2.fromScale(1, 1),
			Parent = root,
		})
		local edge = Kit.Slip(face, soft, if info.Wanted then Theme.Persimmon else Theme.Edge)
		local large = where.H >= 80
		local side = if large then where.H - 16 else PICTURE
		local window = picture(face, info.Kind, side, soft)
		window.Position = UDim2.fromOffset(if large then 8 else 6, (where.H - side) / 2)
		local x = side + (if large then 18 else 12)
		local w = where.W - x - 5
		local big, small = if large then 18 else 14, if large then 14 else 12
		local long = Pieces.Width(info.Name, big) > w
		Kit.Label({
			Name = "Title",
			Heading = true,
			Text = info.Name,
			TextSize = if long then big - 3 else big,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextColor3 = if soft then Theme.TextSoft else Theme.Text,
			Position = UDim2.fromOffset(x, if large then 9 else 7),
			Size = UDim2.fromOffset(w, big + 3),
			Parent = face,
		})
		local top = if large then 34 else 25
		if info.Reason and (soft or #info.Cost == 0) then
			Kit.Label({
				Name = "Reason",
				Text = info.Reason,
				TextSize = small,
				TextWrapped = true,
				TextTruncate = Enum.TextTruncate.AtEnd,
				LineHeight = 0.9,
				TextColor3 = if soft then Theme.TextSoft else Pieces.Bad,
				TextYAlignment = Enum.TextYAlignment.Top,
				Position = UDim2.fromOffset(x, top),
				Size = UDim2.fromOffset(w, where.H - top - 6),
				Parent = face,
			})
		elseif info.Progress then
			local bar = Kit.Bar({
				Name = "Progress",
				Position = UDim2.fromOffset(x, top + 9),
				Size = UDim2.fromOffset(w, 8),
				Parent = face,
			}, Theme.Honey)
			bar.Set(info.Progress)
		else
			local tall = Pieces.Row(
				face,
				Pieces.CostItems(info.Cost, true),
				x - 2,
				top,
				math.max(w + 8, 124),
				if large then 15 else 11
			)
			if info.Wanted and tall < (if large then 26 else 24) then
				Kit.Label({
					Name = "Wanted",
					Text = "Asked for!",
					TextSize = small,
					TextColor3 = Theme.Accent,
					Position = UDim2.fromOffset(x, where.H - small - 9),
					Size = UDim2.fromOffset(w, small + 2),
					Parent = face,
				})
			elseif large and tall < 26 then
				Kit.Label({
					Name = "Text",
					Text = info.Text,
					TextSize = 13,
					TextWrapped = true,
					TextTruncate = Enum.TextTruncate.AtEnd,
					LineHeight = 0.9,
					TextColor3 = Theme.TextSoft,
					TextYAlignment = Enum.TextYAlignment.Top,
					Position = UDim2.fromOffset(x, top + tall + 1),
					Size = UDim2.fromOffset(w, where.H - top - tall - 7),
					Parent = face,
				})
			end
		end
		root.Activated:Connect(function()
			actions.Pick(info.Kind)
		end)
		tiles[info.Kind] = { Root = root, Edge = edge, Wanted = info.Wanted }
	end

	local function signOf(info: Card): string
		local parts =
			{ info.Kind, info.Reason or "", tostring(info.Wanted), tostring(info.Locked), tostring(info.Elsewhere) }
		for _, part in info.Cost do
			table.insert(parts, if part.Short then `{part.Good}{math.floor(part.Have)}` else part.Good)
		end
		return table.concat(parts, ",")
	end

	function view.FocusCard(kind: string?)
		local before = if focused then tiles[focused] else nil
		if before then
			before.Edge.Color = if before.Wanted then Theme.Persimmon else Theme.Edge
			before.Edge.Thickness = 2
		end
		focused = kind
		local tile = if kind then tiles[kind] else nil
		if tile == nil then
			return
		end
		tile.Edge.Color = Theme.Sky
		tile.Edge.Thickness = 4
		local at, size, seen = tile.Root.Position, tile.Root.Size, list.CanvasPosition
		local x = math.clamp(seen.X, at.X.Offset + size.X.Offset - list.Size.X.Offset, math.max(0, at.X.Offset - 4))
		list.CanvasPosition = Vector2.new(math.max(0, x), 0)
	end

	function view.Order(): { string }
		return order
	end

	-- `group` is the one shown; `open` the groups that have anything in them yet.
	function view.SetCards(
		layout: CityLayout.Build,
		cards: { Card },
		group: string,
		open: { [string]: boolean },
		wanted: string?
	)
		local parts = { group, `{layout.Cards.W}x{layout.Cards.H}` }
		for _, info in cards do
			table.insert(parts, signOf(info))
		end
		for _, info in CityWords.Groups do
			table.insert(parts, tostring(open[info.Id]))
		end
		table.insert(parts, wanted or "")
		local sign = table.concat(parts, "|")
		if sign == signature then
			return
		end
		local sameGroup = string.match(signature, "^%w+") == group
		signature = sign
		local room = layout.Panel
		Layout.Place(tabsBox, { X = 0, Y = 0, W = layout.Tabs.W, H = layout.Tabs.H })
		-- No wider than its tiles: a list takes every touch on it, and beside them the land is to be moved
		local size, gap = layout.Card, CityLayout.CardGap
		local all = #cards * (size.W + gap) + 4
		Layout.Place(
			list,
			{ X = 0, Y = layout.Cards.Y - room.Y, W = math.min(layout.Cards.W, all), H = layout.Cards.H }
		)
		local x = 0
		for _, info in CityWords.Groups do
			local key = tabs[info.Id]
			key.Root.Visible = open[info.Id] == true
			if open[info.Id] then
				Layout.Place(key.Root, { X = x, Y = 0, W = layout.Tabs.H, H = layout.Tabs.H })
				x += layout.Tabs.H + 4
				key.SetColor(if info.Id == group then Theme.Persimmon else Theme.Stone)
				tabDots[info.Id].Visible = info.Id == wanted and wanted ~= group
			end
		end
		list:ClearAllChildren()
		table.clear(tiles)
		order = {}
		for place, info in cards do
			makeTile(info, { X = 2 + (place - 1) * (size.W + gap), Y = 2, W = size.W, H = size.H })
			table.insert(order, info.Kind)
		end
		list.ScrollingDirection = Enum.ScrollingDirection.X
		list.CanvasSize = UDim2.fromOffset(all, 0)
		if not sameGroup then
			list.CanvasPosition = Vector2.zero
		end
		view.FocusCard(focused)
	end

	function view.Forget()
		signature = ""
	end

	-- The thing in hand ----------------------------------------------------------------------------------------------------

	local about = Kit.Box({ Name = "About", Parent = pages.Bar })
	local status = Kit.Label({
		Name = "Status",
		TextSize = 12,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LineHeight = 0.9,
		Parent = pages.Bar,
	})
	local reach = Kit.Box({ Name = "Reach", Visible = false, Parent = pages.Bar })
	local turn =
		Kit.Key({ Name = "Turn", Icon = "Turn", IconSize = 22, Color = Theme.Stone, Parent = pages.Bar }, actions.Turn)
	local row =
		Kit.Key({ Name = "Row", Text = "Row", TextSize = 13, Color = Theme.Stone, Parent = pages.Bar }, actions.Row)
	local planKey =
		Kit.Key({ Name = "Plan", Text = "Plan", TextSize = 13, Color = Theme.Stone, Parent = pages.Bar }, actions.Plan)
	local place = Kit.Key({
		Name = "Place",
		Text = "Build here",
		TextSize = 15,
		Color = Theme.Leaf,
		Parent = pages.Bar,
	}, actions.Place)
	local back = Kit.Key({
		Name = "PutBack",
		Icon = "Close",
		IconSize = 16,
		Color = Theme.Stone,
		Parent = pages.Bar,
	}, actions.PutBack)
	local hints: { [string]: TextLabel } = {}
	for name, key in { R = turn, L = planKey } :: { [string]: Kit.Key } do
		hints[name] = Kit.Shortcut(key.Root, name)
	end
	local holdSign, reachSign = "", ""

	-- What has to be said on a short line.
	local function brief(text: string): string
		text = string.gsub(text, "^Reaches (%d+ homes?), (%d+) of them new%.$", "%1, %2 new")
		text = string.gsub(text, "^Reaches (%d+ homes?), .+new%.$", "%1, all new")
		text = string.gsub(text, "^Reaches ", "")
		return (string.gsub(string.gsub(text, ", then .+$", ""), "%.$", ""))
	end

	local function showReach(info: Hold, room: number)
		local services = info.Services or {}
		local sign = `{info.Reach} {room}`
		for _, service in services do
			sign ..= ` {service.Id}{service.On}`
		end
		if sign == reachSign then
			return
		end
		reachSign = sign
		reach:ClearAllChildren()
		if info.Reach then
			Kit.Label({
				Name = "Text",
				Text = info.Reach,
				TextSize = 12,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextColor3 = Theme.Rune,
				Size = UDim2.fromScale(1, 1),
				Parent = reach,
			})
			return
		end
		-- The services that reach a house there: pictures, lit or pale
		local x = 0
		for _, service in services do
			if x + 20 > room then
				break
			end
			local holder = Kit.Box({
				Name = service.Id,
				Position = UDim2.fromOffset(x, 0),
				Size = UDim2.fromOffset(18, 16),
				Parent = reach,
			})
			-- On a dark chip, since many of the pictures are pale themselves
			local chip = Kit.new("Frame", {
				Name = "Chip",
				BackgroundColor3 = if service.On then Theme.Leaf else Theme.Edge,
				Size = UDim2.fromScale(1, 1),
				Parent = holder,
			})
			Kit.Corner(chip, 5)
			local icon = Kit.Box({
				Name = "Icon",
				Position = UDim2.fromOffset(3, 2),
				Size = UDim2.fromOffset(12, 12),
				Parent = chip,
			})
			Icons.Draw(icon, service.Icon, if service.On then nil else Theme.Slate)
			x += 22
		end
	end

	-- `room`: the bar's size. Wide, it is one line: picture, name and price, where it goes, the keys. Narrow and
	-- high, the keys have a line of their own.
	function view.SetHold(room: Layout.Rect, info: Hold)
		local w, h = room.W, room.H
		local two = h >= 100
		type Slot = { Key: Kit.Key, Wide: number }
		local keys: { Slot } = {}
		turn.Root.Visible = info.CanTurn
		row.Root.Visible = info.Row == true
		planKey.Root.Visible = info.Plan == true
		if info.CanTurn then
			table.insert(keys, { Key = turn, Wide = KEY })
		end
		if info.Row then
			table.insert(keys, { Key = row, Wide = KEY + 4 })
		end
		if info.Plan then
			table.insert(keys, { Key = planKey, Wide = KEY + 4 })
		end
		local placeW = math.clamp(Pieces.Width(info.Place, 15) + 26, 96, if two then w else 190)
		table.insert(keys, { Key = place, Wide = placeW })
		table.insert(keys, { Key = back, Wide = KEY })
		local keysW = (#keys - 1) * 4
		for _, slot in keys do
			keysW += slot.Wide
		end
		if two then
			-- The build key takes what the line has left
			local spare = w - 12 - keysW
			keysW += spare
			placeW += spare
			for _, slot in keys do
				if slot.Key == place then
					slot.Wide = placeW
				end
			end
		end
		local x = w - 6 - keysW
		for _, slot in keys do
			slot.Key.Root.Position = UDim2.fromOffset(math.round(x), h - 6 - KEY)
			slot.Key.Root.Size = UDim2.fromOffset(math.round(slot.Wide), KEY)
			x += slot.Wide + 4
		end
		row.SetColor(if info.Rowing then Theme.Persimmon else Theme.Stone)
		row.SetFocus(info.Rowing == true)
		place.SetText(info.Place)
		if place.Label then
			place.Label.TextSize = if Pieces.Width(info.Place, 15) + 14 > placeW then 12 else 15
		end
		place.SetEnabled(info.CanPlace)
		hints.R.Visible, hints.L.Visible = info.Keys, info.Keys

		-- What is in hand
		local textW = if two then w - 12 else w - 12 - keysW - 6
		local narrow = not two and textW < 300 -- everything under each other: the name, the price, and how it stands
		-- A long price takes room from the words beside it, which keep at least 80
		local priceW = Pieces.RowWidth(Pieces.CostItems(info.Card.Cost), 12) + 44
		local aboutW = if narrow
			then textW
			elseif two then math.min(textW, math.max(190, priceW))
			else math.max(math.clamp(textW * 0.46, 120, 200), math.min(priceW, textW - 88))
		local sign = `{info.Card.Kind} {info.Card.Name} {w}x{h} {aboutW}`
		for _, part in info.Card.Cost do
			sign ..= if part.Short
				then ` {part.Good}{math.floor(part.Have)}/{math.ceil(part.Amount)}`
				else ` {part.Good}{math.ceil(part.Amount)}`
		end
		if sign ~= holdSign then
			holdSign = sign
			about:ClearAllChildren()
			about.Position = UDim2.fromOffset(6, 6)
			about.Size = UDim2.fromOffset(aboutW, 46)
			local window = picture(about, info.Card.Kind, 40, false)
			window.Position = UDim2.fromOffset(0, 3)
			local nameY, priceY = if narrow then -2 else 3, if narrow then 14 else 23
			local long = Pieces.Width(info.Card.Name, 15) > aboutW - 48
			Kit.Label({
				Name = "Title",
				Heading = true,
				Text = info.Card.Name,
				TextSize = if long then 12 else 15,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(47, nameY),
				Size = UDim2.fromOffset(aboutW - 48, 18),
				Parent = about,
			})
			if #info.Card.Cost > 0 then
				Pieces.CostLine(about, info.Card.Cost, 45, priceY, aboutW - 44, 12)
			else
				Kit.Label({
					Name = "Free",
					Text = "Free",
					TextSize = 12,
					TextColor3 = Pieces.Good,
					Position = UDim2.fromOffset(47, priceY),
					Size = UDim2.fromOffset(aboutW - 48, 16),
					Parent = about,
				})
			end
		end
		-- Where it goes, and what the place is worth
		local worth = info.Reach ~= nil or (info.Services ~= nil and #info.Services > 0)
		local wordsX = 6 + aboutW + 8
		local wordsW = textW - aboutW - 8
		status.Text = info.Status
		status.TextColor3 = if info.Good then Pieces.Good else Pieces.Bad
		status.Visible = wordsW >= 80
		reach.Visible = worth and wordsW >= 60
		status.TextSize = 12
		if narrow then
			-- What is wrong; else what the place is worth; else what to do
			local good = info.Good and worth
			status.Visible, reach.Visible = not good, good
			status.Text = brief(info.Status)
			status.TextSize = if Pieces.Width(status.Text, 12) > textW - 48 then 11 else 12
			status.TextWrapped = false
			status.Position = UDim2.fromOffset(53, 37)
			status.Size = UDim2.fromOffset(textW - 48, 16)
			reach.Position = UDim2.fromOffset(53, 37)
			reach.Size = UDim2.fromOffset(textW - 48, 16)
			if good then
				local short = table.clone(info)
				short.Reach = if info.Reach then brief(info.Reach) else nil
				showReach(short, textW - 48)
			end
		elseif worth then
			status.Position = UDim2.fromOffset(wordsX, 8)
			status.Size = UDim2.fromOffset(wordsW, 16)
			status.TextWrapped = false
			reach.Position = UDim2.fromOffset(wordsX, 28)
			reach.Size = UDim2.fromOffset(wordsW, 18)
			showReach(info, wordsW)
		else
			status.Position = UDim2.fromOffset(wordsX, 6)
			status.Size = UDim2.fromOffset(wordsW, 44)
			status.TextWrapped = true
		end
	end

	-- A brush -----------------------------------------------------------------------------------------------------------------

	local paintIcon = Kit.new("Frame", {
		Name = "Icon",
		BackgroundColor3 = Theme.Persimmon,
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.fromOffset(40, 40),
		Parent = pages.Brush,
	})
	Kit.Corner(paintIcon)
	local paintPicture = Kit.Box({
		Name = "Picture",
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.fromOffset(24, 24),
		Parent = paintIcon,
	})
	local paintTitle = Kit.Label({
		Name = "Title",
		Heading = true,
		TextSize = 15,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(53, 6),
		Parent = pages.Brush,
	})
	local paintNow = Kit.Box({ Name = "Now", Position = UDim2.fromOffset(53, 26), Parent = pages.Brush })
	local stop = Kit.Key({
		Name = "Stop",
		Text = "Stop",
		TextSize = 13,
		Color = Theme.Berry,
		Parent = pages.Brush,
	}, actions.StopDigging)
	stop.Root.Visible = false
	local brushes: { { Brush: number | "Box", Key: Kit.Key, Squares: Frame?, Circle: Frame? } } = {}
	local function brushKey(brush: number | "Box")
		local wide = brush == "Box"
		local key = Kit.Key({
			Name = `Brush{brush}`,
			Icon = if wide then "Box" else nil,
			IconSize = 22,
			Radius = 12,
			Color = Theme.Stone,
			Parent = pages.Brush,
		}, function()
			actions.Brush(brush)
		end)
		local squares: Frame?, circle: Frame? = nil, nil
		if not wide then
			local across = brush :: number
			local holder = Kit.Box({ Name = "Squares", Size = UDim2.fromScale(1, 1), Parent = key.Face })
			squares = holder
			local round = Kit.new("Frame", {
				Name = "Circle",
				BackgroundColor3 = Theme.OnColor,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(across * 8 + 2, across * 8 + 2),
				Visible = false,
				Parent = key.Face,
			})
			Kit.Corner(round, across * 4 + 1)
			circle = round
			for index = 0, across * across - 1 do
				local square = Kit.new("Frame", {
					Name = "Square",
					BackgroundColor3 = Theme.OnColor,
					Position = UDim2.new(
						0.5,
						math.floor((index % across - across / 2) * 9),
						0.5,
						math.floor((index // across - across / 2) * 9)
					),
					Size = UDim2.fromOffset(8, 8),
					Parent = holder,
				})
				Kit.Corner(square, 2)
			end
		end
		table.insert(brushes, { Brush = brush, Key = key, Squares = squares, Circle = circle })
	end
	for _, size in CityUiConfig.Brushes do
		brushKey(size)
	end
	brushKey("Box")
	local paintSign = ""

	-- One line: which brush, what a piece costs or what is wrong, and how wide it paints. Narrow and high: the keys
	-- have a line of their own.
	function view.SetPaint(room: Layout.Rect, info: Paint)
		local w, h = room.W, room.H
		local two = h >= 100
		Icons.Draw(paintPicture, CityWords.ToolInfo[info.Tool].Icon)
		paintTitle.Text = info.Now or info.Title
		local round = info.Round == true
		for _, entry in brushes do
			entry.Key.Root.Visible = not (round and entry.Brush == "Box")
			if entry.Squares and entry.Circle then
				entry.Squares.Visible, entry.Circle.Visible = not round, round
			end
			entry.Key.SetColor(if entry.Brush == info.Brush then Theme.Persimmon else Theme.Stone)
			entry.Key.SetFocus(entry.Brush == info.Brush)
		end
		stop.Root.Visible = info.Digging ~= nil
		local keysW = (#brushes - (if round then 1 else 0)) * (KEY + 4) - 4 + (if info.Digging then 64 else 0)
		local x = w - 6 - keysW
		for _, entry in brushes do
			if not entry.Key.Root.Visible then
				continue
			end
			entry.Key.Root.Position = UDim2.fromOffset(x, h - 6 - KEY)
			entry.Key.Root.Size = UDim2.fromOffset(KEY, KEY)
			x += KEY + 4
		end
		stop.Root.Position = UDim2.fromOffset(x, h - 6 - KEY)
		stop.Root.Size = UDim2.fromOffset(60, KEY)
		local textW = (if two then w - 12 else w - 12 - keysW - 6) - 47
		-- What is wrong may need two lines on an upright phone: then it has the title's too
		local long = info.Problem ~= nil and Pieces.Width(info.Problem, 12) > textW
		paintTitle.Visible = not long
		paintTitle.Size = UDim2.fromOffset(textW, 18)
		paintNow.Position = UDim2.fromOffset(53, if long then 8 else 26)
		paintNow.Size = UDim2.fromOffset(textW, if long then 38 else 20)
		local sign = `{info.Now} {info.Problem} {info.Tool} {textW}`
		for _, part in info.Cost do
			sign ..= `{part.Good}{math.ceil(part.Amount)}/{math.floor(part.Have)}`
		end
		if sign == paintSign then
			return
		end
		paintSign = sign
		paintNow:ClearAllChildren()
		if info.Problem then
			Kit.Label({
				Name = "Problem",
				Text = info.Problem,
				TextSize = 12,
				TextWrapped = long,
				LineHeight = 0.95,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextColor3 = Pieces.Bad,
				Size = UDim2.fromScale(1, 1),
				Parent = paintNow,
			})
			return
		end
		local items: { Pieces.Item } = {}
		for _, part in info.Cost do
			local amount = if part.Amount < 1
				then CityWords.Rate(part.Amount)
				else CityWords.Number(math.ceil(part.Amount - 1e-6))
			table.insert(items, { Icon = part.Good })
			table.insert(items, { Text = amount, Color = if part.Short then Pieces.Bad else Theme.Text })
			table.insert(items, { Text = `of {CityWords.Number(part.Have)}`, Color = Theme.TextSoft })
		end
		if #items == 0 then
			local free = if info.Tool == "Clear" then "Free. The price comes back" else "Free"
			table.insert(items, { Text = free, Color = Pieces.Good })
		elseif info.Now == nil then
			table.insert(items, 1, { Text = "A piece:", Color = Theme.TextSoft })
		end
		Pieces.Row(paintNow, items, -2, 0, textW + 4, 12)
	end

	function view.Reset()
		signature, holdSign, reachSign, paintSign = "", "", "", ""
	end

	return view
end

return CityBar
