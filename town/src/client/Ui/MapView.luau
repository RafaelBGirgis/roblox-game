--!strict
-- The map of the world: the land in coloured tiles, signs on it, and a card for what was tapped. Also what belongs to
-- it: the key that opens it, the name of a region one walks into, and the curtain that covers a jump.
-- It shows what it is told and reports taps; MapController knows the town.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local MapLayout = require(script.Parent.MapLayout)
local RegionConfig = require(Shared.Config.RegionConfig)
local Theme = require(script.Parent.Theme)
local TravelConfig = require(Shared.Config.TravelConfig)

local MAP = TravelConfig.Map

local MapView = {}

-- X and Y are shares of the map
export type Stone = { Id: string, Name: string, X: number, Y: number, Found: boolean }
export type Sign = {
	Id: string,
	X: number,
	Y: number,
	Look: "Place" | "Unknown" | "Good" | "Door" | "Moss",
	Icon: string,
	Color: Color3?,
}
export type Walker = { Id: number, Name: string, X: number, Y: number, Look: "Me" | "Player", Turn: number }
export type Card = { Name: string, Text: string, Go: string?, CanGo: boolean }
export type Tone = "Info" | "Good" | "Bad"
export type Actions = {
	Close: () -> (),
	Stone: (id: string) -> (),
	Look: (x: number, y: number) -> (), -- a tap beside the stones, in shares of the map
	Go: () -> (),
}

local BACKS: { [string]: Color3 } = { Door = Theme.Sky, Moss = Theme.Leaf:Lerp(Theme.Paper, 0.5) }
local TONES: { [string]: Color3 } = { Info = Theme.InkSoft, Good = Theme.Leaf:Lerp(Theme.Ink, 0.3), Bad = Theme.Berry }

-- Words that stand on the land itself.
local function outlined(label: TextLabel, color: Color3, thickness: number): UIStroke
	return Kit.new("UIStroke", {
		Color = color,
		Thickness = thickness,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		Parent = label,
	})
end

local function round(parent: Instance, name: string, size: number, color: Color3): Frame
	local badge = Kit.new("Frame", {
		Name = name,
		BackgroundColor3 = color,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		Parent = parent,
	})
	Kit.Corner(badge, size)
	return badge
end

function MapView.new(root: Frame, actions: Actions)
	local view = {}
	local sheet: MapLayout.Sheet? = nil
	local stones: { Stone } = {}
	local signs: { Sign } = {}
	local spread: { [string]: { X: number, Y: number } } = {} -- pixels on the map
	local buttons: { [string]: TextButton } = {}
	local chosen: string? = nil

	local shade: TextButton = Kit.new("TextButton", {
		Name = "Shade",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = root,
	})
	shade.Activated:Connect(function()
		actions.Close()
	end)
	Kit.Dim(shade, 0.45)
	local panel = Kit.Panel({ Name = "Panel", Radius = 22, Active = true, Parent = shade })
	local title = Kit.Label({ Name = "Title", Heading = true, Text = "Map", TextSize = 23, Parent = panel })
	local sub = Kit.Label({
		Name = "Sub",
		TextSize = 13,
		TextWrapped = true,
		LineHeight = 0.95,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = panel,
	})
	local close = Kit.Key({
		Name = "Close",
		Icon = "Close",
		IconSize = 18,
		Color = Theme.Stone,
		Parent = panel,
	}, actions.Close)

	local map: TextButton = Kit.new("TextButton", {
		Name = "Map",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		ClipsDescendants = true,
		BackgroundColor3 = MAP.Sea,
		Parent = panel,
	})
	Kit.Corner(map, 14)
	map.Activated:Connect(function(input: InputObject)
		local size = map.AbsoluteSize
		if input and size.X > 0 and size.Y > 0 then
			local at = Vector2.new(input.Position.X, input.Position.Y) - map.AbsolutePosition
			actions.Look(at.X / size.X, at.Y / size.Y)
		end
	end)
	local function layer(name: string, order: number): Frame
		return Kit.Box({ Name = name, Size = UDim2.fromScale(1, 1), ZIndex = order, Parent = map })
	end
	local land, lines = layer("Land", 1), layer("Lines", 2)
	local signLayer, stoneLayer, walkers = layer("Signs", 3), layer("Stones", 4), layer("Walkers", 5)

	local card = Kit.new("Frame", { Name = "Card", BackgroundColor3 = Theme.PaperDeep, Parent = panel })
	Kit.Corner(card, 14)
	local cardName = Kit.Label({
		Name = "CardName",
		Heading = true,
		TextSize = 17,
		TextWrapped = true,
		LineHeight = 0.95,
		Parent = card,
	})
	local cardText = Kit.Label({
		Name = "CardText",
		TextSize = 14,
		TextWrapped = true,
		LineHeight = 0.95,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = card,
	})
	local go = Kit.Key({ Name = "Go", Text = "Go!", TextSize = 20, Color = Theme.Persimmon, Parent = card }, actions.Go)
	go.Root.Visible = false

	-- The land ---------------------------------------------------------------------------------------------------------

	-- Tiles `from` to `to`; a little too large, so that no sea shows between them.
	function view.AddTiles(tiles: { MapLayout.Tile }, from: number, to: number)
		for index = from, math.min(to, #tiles) do
			local tile = tiles[index]
			local color = MAP.Colors[tile.Ground]
			if tile.Shade == 1 then
				color = color:Lerp(Color3.new(1, 1, 1), MAP.Shades[1])
			elseif tile.Shade == 3 then
				color = color:Lerp(Theme.Ink, MAP.Shades[3])
			end
			Kit.new("Frame", {
				Name = "Tile",
				BackgroundColor3 = color,
				Position = UDim2.fromScale(tile.X / MAP.Columns, tile.Y / MAP.Rows),
				Size = UDim2.new(tile.W / MAP.Columns, 1, tile.H / MAP.Rows, 1),
				Parent = land,
			})
		end
	end

	local drawn: { { Line: MapLayout.Line, Studs: number, Frame: Frame } } = {}
	local function placeLines()
		local now = sheet
		if now == nil then
			return
		end
		for _, entry in drawn do
			-- Rotated, so in pixels: shares of the width and height are not equally long
			local thick = math.max(2, entry.Studs / RegionConfig.SeaWall.ReachX / 2 * now.Map.W)
			entry.Frame.Size = UDim2.fromOffset(entry.Line.Long * now.Map.W + thick * 0.7, thick)
		end
	end

	function view.AddLines(list: { MapLayout.Line }, color: Color3, studs: number)
		for _, line in list do
			local frame: Frame = Kit.new("Frame", {
				Name = "Line",
				BackgroundColor3 = color,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(line.X, line.Y),
				Rotation = line.Turn,
				Parent = lines,
			})
			table.insert(drawn, { Line = line, Studs = studs, Frame = frame })
		end
		placeLines()
	end

	-- What stands on it ------------------------------------------------------------------------------------------------

	local function ring()
		for id, button in buttons do
			local mark = button:FindFirstChild("Badge") :: Frame
			local stroke = mark:FindFirstChildOfClass("UIStroke") :: UIStroke
			stroke.Thickness = if id == chosen then 4 else 2
			stroke.Color = if id == chosen then Theme.Persimmon else Theme.Ink
		end
	end

	local function drawStone(stone: Stone, now: MapLayout.Sheet): Layout.Rect
		local size = if now.Small then 26 else 38
		local x, y = stone.X * now.Map.W, stone.Y * now.Map.H
		local button: TextButton = Kit.new("TextButton", {
			Name = stone.Id,
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(stone.X, stone.Y),
			Size = UDim2.fromOffset(math.max(Theme.Tap, size + 10), math.max(Theme.Tap, size + 10)),
			Parent = stoneLayer,
		})
		buttons[stone.Id] = button
		if stone.Found then
			local glow = round(button, "Glow", size + 16, Theme.Honey)
			glow.Position = UDim2.fromScale(0.5, 0.5)
			glow.BackgroundTransparency = 0.45
		end
		local badge = round(button, "Badge", size, if stone.Found then Theme.Honey else Theme.Stone)
		badge.Position = UDim2.fromScale(0.5, 0.5)
		badge.ZIndex = 2
		Kit.Stroke(badge, Theme.Ink, 2)
		local rock = Kit.new("Frame", {
			Name = "Rock",
			BackgroundColor3 = if stone.Found then Theme.Ink else Theme.Stone:Lerp(Theme.Ink, 0.45),
			Position = UDim2.fromScale(0.32, 0.14),
			Size = UDim2.fromScale(0.36, 0.68),
			Parent = badge,
		})
		Kit.Corner(rock, size * 0.14)
		local light = Kit.new("Frame", {
			Name = "Light",
			BackgroundColor3 = if stone.Found then Theme.OnColor else Theme.Stone,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.36),
			Rotation = 45,
			Size = UDim2.fromScale(0.42, 0.22),
			Parent = rock,
		})
		light.Size = UDim2.fromOffset(size * 0.15, size * 0.15)

		local text = if now.Small then string.gsub(stone.Name, " ", "\n") else stone.Name
		local textSize = if now.Small then 11 else 17
		local longest, count = 0, 0
		for _, word in string.split(text, "\n") do
			longest = math.max(longest, #word)
			count += 1
		end
		local w, h = longest * textSize * 0.62 + 6, count * textSize + 2
		local label = Kit.Label({
			Name = "Name",
			Heading = true,
			Text = text,
			TextSize = textSize,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Top,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.5, size / 2 + 3),
			Size = UDim2.fromOffset(w, h),
			ZIndex = 3,
			Parent = button,
		})
		outlined(label, Theme.Paper, 2)
		button.Activated:Connect(function()
			actions.Stone(stone.Id)
		end)
		return { X = x - w / 2, Y = y + size / 2 + 2, W = w, H = h + 1 }
	end

	local function drawSign(sign: Sign, at: MapLayout.Sign)
		local size = at.Half * 2
		local badge: Frame
		if sign.Look == "Good" then
			badge = round(signLayer, sign.Id, size, sign.Color or Theme.Leaf)
			Kit.Stroke(badge, Theme.OnColor, 1.5)
		elseif sign.Look == "Unknown" then
			badge = round(signLayer, sign.Id, size, Theme.PaperDeep)
			Kit.Label({
				Name = "Text",
				Heading = true,
				Text = "?",
				TextSize = math.round(size * 0.85),
				TextColor3 = Theme.InkSoft,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.fromScale(1, 1),
				Parent = badge,
			})
		else
			badge = round(signLayer, sign.Id, size, BACKS[sign.Look] or Theme.Paper)
			Kit.Stroke(badge, Theme.Ink, 1.5)
			Kit.Icon(if Icons.Exists(sign.Icon) then sign.Icon else "Places", {
				Name = "Icon",
				Position = UDim2.fromScale(0.14, 0.14),
				Size = UDim2.fromScale(0.72, 0.72),
				Parent = badge,
			})
		end
		badge.Position = UDim2.fromOffset(at.X, at.Y)
	end

	local function drawSigns()
		local now = sheet
		if now == nil then
			return
		end
		stoneLayer:ClearAllChildren()
		signLayer:ClearAllChildren()
		table.clear(buttons)
		table.clear(spread)
		local fixed: { Layout.Rect } = {}
		for _, stone in stones do
			table.insert(fixed, drawStone(stone, now))
			local half = if now.Small then 15 else 22
			table.insert(fixed, {
				X = stone.X * now.Map.W - half,
				Y = stone.Y * now.Map.H - half,
				W = half * 2,
				H = half * 2,
			})
		end
		local places: { MapLayout.Sign } = {}
		for index, sign in signs do
			local half = if sign.Look == "Good" then 5 else 8
			places[index] = {
				X = sign.X * now.Map.W,
				Y = sign.Y * now.Map.H,
				Half = if now.Small then half else half * 1.6,
			}
		end
		MapLayout.Spread(places, fixed, now.Map.W, now.Map.H)
		for index, sign in signs do
			drawSign(sign, places[index])
			spread[sign.Id] = places[index]
		end
		ring()
	end

	function view.SetSigns(newStones: { Stone }, newSigns: { Sign })
		stones, signs = newStones, newSigns
		drawSigns()
	end

	-- The sign nearest to a tap, if there is one close to it.
	function view.SignAt(x: number, y: number): string?
		local now = sheet
		local best: string?, nearest = nil, TravelConfig.Client.LookReach
		if now then
			for id, at in spread do
				local far = math.sqrt((at.X - x * now.Map.W) ^ 2 + (at.Y - y * now.Map.H) ^ 2)
				if far < nearest then
					best, nearest = id, far
				end
			end
		end
		return best
	end

	type Shown = { Root: Frame, Point: Frame? }
	local people: { [number]: Shown } = {}
	function view.SetWalkers(list: { Walker })
		local small = if sheet then sheet.Small else true
		local seen: { [number]: boolean } = {}
		for _, walker in list do
			seen[walker.Id] = true
			local shown = people[walker.Id]
			if shown == nil then
				local me = walker.Look == "Me"
				local size = if me then 18 else 13
				local holder = Kit.Box({
					Name = `Walker{walker.Id}`,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.fromOffset(size, size),
					ZIndex = if me then 3 else 2,
					Parent = walkers,
				})
				local point: Frame? = nil
				if me then
					local tip: Frame = Kit.new("Frame", {
						Name = "Point",
						BackgroundColor3 = Theme.OnColor,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Size = UDim2.fromOffset(13, 13),
						Parent = holder,
					})
					Kit.Corner(tip, 2)
					point = tip
				end
				local color = if me then Theme.Persimmon else Theme.Sky
				local badge = round(holder, "Badge", size, color)
				badge.Position = UDim2.fromScale(0.5, 0.5)
				badge.ZIndex = 2
				Kit.Stroke(badge, Theme.OnColor, 2)
				if not me then
					local label = Kit.Label({
						Name = "Name",
						Text = walker.Name,
						TextSize = 11,
						TextXAlignment = Enum.TextXAlignment.Center,
						AnchorPoint = Vector2.new(0.5, 1),
						Position = UDim2.new(0.5, 0, 0, -1),
						Size = UDim2.fromOffset(110, 12),
						Parent = holder,
					})
					outlined(label, Theme.Paper, 2)
				end
				local new: Shown = { Root = holder, Point = point }
				shown = new
				people[walker.Id] = new
			end
			shown.Root.Position = UDim2.fromScale(walker.X, walker.Y)
			local name = shown.Root:FindFirstChild("Name")
			if name and name:IsA("TextLabel") then
				name.Visible = not small -- small maps are full enough
			end
			local tip = shown.Point
			if tip then
				local x, y = math.cos(math.rad(walker.Turn)), math.sin(math.rad(walker.Turn))
				tip.Position = UDim2.new(0.5, x * 10, 0.5, y * 10)
				tip.Rotation = walker.Turn + 45
			end
		end
		for id, shown in people do
			if not seen[id] then
				shown.Root:Destroy()
				people[id] = nil
			end
		end
	end

	-- The sheet ----------------------------------------------------------------------------------------------------------

	local hasGo = false
	local function placeCard()
		local now = sheet
		if now then
			local text = table.clone(now.CardText)
			if not hasGo then
				text.H += now.Go.H + 6
			end
			Layout.Place(cardText, text)
		end
	end

	function view.Apply(width: number, height: number)
		local now = MapLayout.Sheet(width, height)
		sheet = now
		Layout.Place(panel, now.Panel)
		Layout.Place(map, now.Map)
		Layout.Place(title, now.Title)
		Layout.Place(sub, now.Sub)
		Layout.Place(close.Root, now.Close)
		Layout.Place(card, now.Card)
		Layout.Place(cardName, now.CardName)
		Layout.Place(go.Root, now.Go)
		placeCard()
		placeLines()
		drawSigns()
	end

	function view.SetOpen(open: boolean)
		shade.Visible = open
	end

	function view.SetSub(text: string, tone: Tone)
		sub.Text = text
		sub.TextColor3 = TONES[tone]
	end

	-- `stone`: the one the card is about, if it is about one.
	function view.SetCard(new: Card, stone: string?)
		cardName.Text = new.Name
		cardText.Text = new.Text
		hasGo = new.Go ~= nil
		go.Root.Visible = hasGo
		if new.Go then
			go.SetText(new.Go)
			go.SetEnabled(new.CanGo)
		end
		placeCard()
		if chosen ~= stone then
			chosen = stone
			ring()
		end
	end

	-- Where a gamepad starts: the key to go, a found stone, any stone.
	function view.First(stone: string?): GuiObject
		if hasGo then
			return go.Root
		elseif stone and buttons[stone] then
			return buttons[stone]
		end
		for _, entry in stones do
			if entry.Found and buttons[entry.Id] then
				return buttons[entry.Id]
			end
		end
		return if stones[1] and buttons[stones[1].Id] then buttons[stones[1].Id] else close.Root
	end

	return view
end

-- The key beside the HUD: a folded map with a way on it.
function MapView.Key(root: Frame, onPress: () -> ())
	local key = Kit.Key({
		Name = "MapKey",
		Icon = "Map", -- not one of Ui/Icons: drawn below
		IconSize = 26,
		Text = "Map",
		TextSize = 13,
		Stack = true,
		Color = Theme.Leaf,
		Parent = root,
	}, onPress)
	local icon = key.Icon :: Frame
	for index = 0, 2 do
		Kit.new("Frame", {
			BackgroundColor3 = if index == 1 then Theme.PaperEdge else Theme.OnColor,
			Position = UDim2.fromScale(0.02 + index * 0.32, if index == 1 then 0.18 else 0.08),
			Size = UDim2.fromScale(0.32, 0.74),
			Parent = icon,
		})
	end
	for _, dot in { { 0.14, 0.6 }, { 0.34, 0.46 }, { 0.54, 0.5 } } do
		local step = Kit.new("Frame", {
			BackgroundColor3 = Theme.Ink,
			Position = UDim2.fromScale(dot[1], dot[2]),
			Size = UDim2.fromScale(0.12, 0.12),
			ZIndex = 2,
			Parent = icon,
		})
		Kit.Corner(step, 4)
	end
	local goal = Kit.new("Frame", {
		BackgroundColor3 = Theme.Persimmon,
		Position = UDim2.fromScale(0.68, 0.18),
		Size = UDim2.fromScale(0.26, 0.26),
		ZIndex = 2,
		Parent = icon,
	})
	Kit.Corner(goal, 6)
	local letter = Kit.Label({
		Name = "Hint",
		Heading = true,
		TextSize = 12,
		TextColor3 = Theme.Leaf:Lerp(Theme.Ink, 0.35),
		BackgroundColor3 = Theme.OnColor,
		BackgroundTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(1, -24, 0, 4),
		Size = UDim2.fromOffset(20, 18),
		ZIndex = 4,
		Parent = key.Root,
	})
	Kit.Corner(letter, 6)
	return {
		SetVisible = function(visible: boolean)
			key.Root.Visible = visible
		end,
		-- `hint`: the key on a keyboard or gamepad; nil on a phone
		Apply = function(where: Layout.Rect, hint: string?)
			Layout.Place(key.Root, where)
			letter.Visible = hint ~= nil
			letter.Text = hint or ""
		end,
	}
end

-- A region's name for a moment. No box around it: it stands over the world and covers little of it.
function MapView.Region(root: Frame)
	local box = Kit.Box({ Name = "Region", Visible = false, Parent = root })
	local name = Kit.Label({
		Name = "Name",
		Heading = true,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 32),
		Parent = box,
	})
	local text = Kit.Label({
		Name = "Text",
		TextSize = 13,
		TextWrapped = true,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(0, 32),
		Size = UDim2.new(1, 0, 1, -32),
		Parent = box,
	})
	local edges = { outlined(name, Theme.Ink, 3), outlined(text, Theme.Ink, 2) }
	local width = 300
	local shown = 0
	local region = {}
	local function clear(seconds: number, transparency: number)
		Kit.Tween(name, seconds, { TextTransparency = transparency })
		Kit.Tween(text, seconds, { TextTransparency = transparency })
		for _, edge in edges do
			Kit.Tween(edge, seconds, { Transparency = transparency })
		end
	end
	function region.Apply(where: Layout.Rect)
		width = where.W
		Layout.Place(box, where)
	end
	function region.Hide()
		shown += 1
		box.Visible = false
	end
	-- Waits until it is over.
	function region.Show(title: string, words: string, seconds: number)
		shown += 1
		local mine = shown
		name.Text = title
		name.TextSize = math.floor(math.clamp((width - 8) / (#title * 0.56), 14, 30))
		text.Text = words
		clear(0, 1)
		box.Visible = true
		clear(0.35, 0)
		task.wait(seconds - 0.4)
		if shown == mine then
			clear(0.4, 1)
			task.wait(0.4)
			if shown == mine then
				box.Visible = false
			end
		end
	end
	return region
end

-- Covers the whole screen while a golem jumps from stone to stone.
function MapView.Curtain(root: Frame)
	local color = Theme.Honey:Lerp(Theme.Paper, 0.72)
	local cloth = Kit.new("Frame", {
		Name = "Curtain",
		Active = true,
		BackgroundColor3 = color,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(-200, -200),
		Size = UDim2.new(1, 400, 1, 400),
		Visible = false,
		Parent = root,
	})
	local words = Kit.Label({
		Name = "Words",
		Heading = true,
		TextSize = 24,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = cloth,
	})
	return {
		Close = function(text: string)
			words.Text = text
			cloth.Visible = true
			Kit.Tween(cloth, TravelConfig.Client.FadeIn, { BackgroundTransparency = 0 })
			Kit.Tween(words, TravelConfig.Client.FadeIn, { TextTransparency = 0 })
		end,
		Fade = function()
			Kit.Tween(cloth, TravelConfig.Client.FadeOut, { BackgroundTransparency = 1 })
			Kit.Tween(words, TravelConfig.Client.FadeOut * 0.5, { TextTransparency = 1 })
		end,
		Hide = function()
			cloth.Visible = false
		end,
	}
end

return MapView
