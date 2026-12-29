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
local MapParts = require(script.Parent.MapParts)
local RegionConfig = require(Shared.Config.RegionConfig)
local Pieces = require(script.Parent.Pieces)
local Skin = require(script.Parent.Skin)
local Theme = require(script.Parent.Theme)
local TravelConfig = require(Shared.Config.TravelConfig)

local MAP = TravelConfig.Map
local SIGN_REACH = 20 -- pixels: a tap nearer than this to a sign is about the sign, any other about the region

local MapView = {}

-- X and Y are shares of the map
export type Stone = { Id: string, Name: string, X: number, Y: number, Found: boolean, Star: boolean? }
export type Sign = {
	Id: string,
	X: number,
	Y: number,
	Look: "Place" | "Unknown" | "Good" | "Door" | "Moss" | "Deed",
	Icon: string,
	Color: Color3?,
	Faint: boolean?, -- a deed nobody is at
	Go: boolean?, -- the golem can travel there: it glows
	Key: boolean?, -- a gamepad can choose it; fingers and mice tap the map, which finds the nearest sign
}
-- A circle on the land, in shares of the map (MapLayout.Circle)
export type Glow = { Name: string, At: Layout.Rect, Look: "Moment" | "Next" | "Chosen" }
export type Walker = { Id: number, Name: string, X: number, Y: number, Look: "Me" | "Player", Turn: number }
-- `More`: what the key that turns the card's pages says, when there are more
-- `Walk`: what the key that sets the golem walking says, or stops it
export type Card = { Name: string, Text: string, Go: string?, CanGo: boolean, More: string?, Walk: string? }
export type Dot = { X: number, Y: number, Along: number }
export type Tone = "Info" | "Good" | "Bad"
export type Actions = {
	Close: () -> (),
	Stone: (id: string) -> (),
	Sign: (id: string) -> (), -- a sign chosen with a gamepad
	Look: (x: number, y: number) -> (), -- a tap beside the stones, in shares of the map
	Go: () -> (),
	Walk: () -> (),
	More: () -> (), -- the next page of the card
}

local BACKS: { [string]: Color3 } = { Door = Theme.Sky, Moss = Theme.Leaf:Lerp(Theme.Slate, 0.5) }
local MIST = Color3.fromRGB(226, 230, 234) -- over a region that is still shut
local TONES: { [string]: Color3 } = { Info = Theme.TextSoft, Good = Theme.Good, Bad = Theme.Bad }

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
	local buttons: { [string]: TextButton } = {} -- on the stones
	local signKeys: { [string]: TextButton } = {} -- on the signs with a Key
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
	local panel = Kit.Panel({ Name = "Panel", Carved = true, Active = true, Parent = shade })
	local title = Kit.Label({ Name = "Title", Heading = "Title", Text = "Map", TextSize = 26, Parent = panel })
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
	Kit.Corner(map)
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
	local mist: CanvasGroup = Kit.new("CanvasGroup", {
		Name = "Mist",
		BackgroundTransparency = 1,
		GroupTransparency = 0.2,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Visible = false,
		Parent = map,
	})
	local glowLayer = layer("Glows", 3)
	local signLayer, stoneLayer, walkers = layer("Signs", 4), layer("Stones", 5), layer("Walkers", 6)
	local wayLayer = layer("Way", 4) -- after the signs' layer, so over them

	-- Beside the title: gold stars, and what goes on in the world
	local starBox = Kit.Box({ Name = "Stars", Parent = panel })
	Kit.Icon(
		"Star",
		{ Name = "Icon", Position = UDim2.fromOffset(0, 1), Size = UDim2.fromOffset(20, 20), Parent = starBox }
	)
	local starText = Kit.Label({
		Name = "StarsText",
		Heading = true,
		TextSize = 14,
		Position = UDim2.fromOffset(23, 0),
		Size = UDim2.new(1, -23, 1, 0),
		Parent = starBox,
	})
	local banner =
		Kit.Panel({ Name = "Moment", Piece = "Note", BackgroundColor3 = Theme.Paper, Visible = false, Parent = panel })
	local bannerText = Kit.Label({
		Name = "MomentText",
		TextSize = 13,
		TextWrapped = true,
		LineHeight = 0.95,
		TextColor3 = Theme.Ink,
		Position = UDim2.fromOffset(12, 1),
		Size = UDim2.new(1, -24, 1, -2),
		Parent = banner,
	})

	local card = Kit.Panel({ Name = "Card", Piece = "Note", BackgroundColor3 = Theme.Paper, Parent = panel })
	local cardName = Kit.Label({
		Name = "CardName",
		Heading = true,
		TextSize = 17,
		TextColor3 = Theme.Ink,
		TextWrapped = true,
		LineHeight = 0.95,
		Parent = card,
	})
	local cardText = Kit.Label({
		Name = "CardText",
		TextColor3 = Theme.Ink,
		TextSize = 14,
		TextWrapped = true,
		LineHeight = 0.95,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = card,
	})
	local go = Kit.Key({ Name = "Go", Text = "Go!", TextSize = 20, Color = Theme.Persimmon, Parent = card }, actions.Go)
	go.Root.Visible = false
	local more =
		Kit.Key({ Name = "More", Text = "More", TextSize = 16, Color = Theme.Sky, Parent = card }, actions.More)
	more.Root.Visible = false
	local walk =
		Kit.Key({ Name = "Walk", Text = "Walk", TextSize = 20, Color = Theme.Leaf, Parent = card }, actions.Walk)
	walk.Root.Visible = false

	-- The land ---------------------------------------------------------------------------------------------------------

	-- The painted map with its roads and rivers, all at once. False where pictures don't work: then tiles and lines do.
	function view.Paint(): boolean
		if not Skin.HasWorld() then
			return false
		end
		local picture: ImageLabel = Kit.new("ImageLabel", {
			Name = "World",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Parent = land,
		})
		Skin.Show(picture, "World", "World")
		picture.ScaleType = Enum.ScaleType.Stretch
		map.BackgroundColor3 = Theme.Paper
		return true
	end

	-- Tiles `from` to `to`; a little too large, so that no sea shows between them.
	function view.AddTiles(tiles: { MapLayout.Tile }, from: number, to: number)
		for index = from, math.min(to, #tiles) do
			local tile = tiles[index]
			local color = MAP.Colors[tile.Ground]
			if tile.Shade == 1 then
				color = color:Lerp(Color3.new(1, 1, 1), MAP.Shades[1])
			elseif tile.Shade == 3 then
				color = color:Lerp(Theme.Shade, MAP.Shades[3])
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
			stroke.Color = if id == chosen then Theme.Persimmon else Theme.Shade
			stroke.Enabled = id == chosen or not Skin.Has("Piece", "Round")
		end
	end

	-- `taken`: the names that are there already
	local function drawStone(stone: Stone, now: MapLayout.Sheet, all: { Stone }, taken: { Layout.Rect }): Layout.Rect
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
		Kit.Stroke(badge, Theme.Shade, 2)
		if Skin.Has("Piece", "Round") then
			-- The travel stone lies in a ring of the golem's own stone; the frame under it only lights up
			badge.BackgroundTransparency = 1
			Skin.Back(badge, "Round", 5, if stone.Found then Color3.new(1, 1, 1) else Color3.fromRGB(196, 184, 170))
		end
		local rock = Kit.new("Frame", {
			Name = "Rock",
			BackgroundColor3 = if stone.Found then Theme.Shade else Theme.Stone:Lerp(Theme.Shade, 0.45),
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

		if stone.Star then
			local star = if now.Small then 16 else 22
			Kit.Icon("Star", {
				Name = "Star",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, size * 0.42, 0.5, -size * 0.42),
				Size = UDim2.fromOffset(star, star),
				ZIndex = 4,
				Parent = button,
			})
		end

		local text = if now.Small then string.gsub(stone.Name, " ", "\n") else stone.Name
		local textSize = if now.Small then 11 else 17
		local longest, count = 0, 0
		for _, word in string.split(text, "\n") do
			longest = math.max(longest, #word)
			count += 1
		end
		local w, h = longest * textSize * 0.62 + 6, count * textSize + 2
		-- The name stands under its stone, or where that is not free above it or beside it
		local under: Layout.Rect = { X = x - w / 2, Y = y + size / 2 + 2, W = w, H = h + 1 }
		local spot = under
		for _, try in
			{
				under,
				{ X = x - w / 2, Y = y - size / 2 - h - 3, W = w, H = h + 1 },
				{ X = x + size / 2 + 3, Y = y - h / 2, W = w, H = h + 1 },
				{ X = x - size / 2 - 3 - w, Y = y - h / 2, W = w, H = h + 1 },
			} :: { Layout.Rect }
		do
			local free = try.X >= 0 and try.Y >= 0 and try.X + w <= now.Map.W and try.Y + h <= now.Map.H
			for _, name in taken do
				if
					try.X < name.X + name.W
					and name.X < try.X + try.W
					and try.Y < name.Y + name.H
					and name.Y < try.Y + try.H
				then
					free = false
				end
			end
			for _, other in all do
				local dx = math.abs(other.X * now.Map.W - try.X - w / 2)
				local dy = math.abs(other.Y * now.Map.H - try.Y - h / 2)
				if other ~= stone and dx < (w + size) / 2 + 1 and dy < (h + size) / 2 + 1 then
					free = false
				end
			end
			if free then
				spot = try
				break
			end
		end
		local label = Kit.Label({
			Name = "Name",
			Heading = true,
			Text = text,
			TextSize = textSize,
			TextColor3 = Theme.Ink,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.new(0.5, spot.X - x, 0.5, spot.Y - y + 1),
			Size = UDim2.fromOffset(w, h),
			ZIndex = 3,
			Parent = button,
		})
		outlined(label, Theme.Paper, 2.5)
		button.Activated:Connect(function()
			actions.Stone(stone.Id)
		end)
		return spot
	end

	local function drawSign(sign: Sign, at: MapLayout.Sign)
		local size = at.Half * 2
		local badge: Frame
		if sign.Look == "Good" then
			badge = round(signLayer, sign.Id, size, sign.Color or Theme.Leaf)
			Kit.Stroke(badge, Theme.OnColor, 1.5)
		elseif sign.Look == "Deed" then
			-- A small flag stone, standing on its corner
			badge = Kit.new("Frame", {
				Name = sign.Id,
				BackgroundColor3 = sign.Color or Theme.Persimmon,
				BackgroundTransparency = if sign.Faint then 0.4 else 0,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Rotation = 45,
				Size = UDim2.fromOffset(size * 0.8, size * 0.8),
				Parent = signLayer,
			})
			Kit.Corner(badge, 2)
			local edge = Kit.Stroke(badge, Theme.OnColor, 1.5)
			edge.Transparency = if sign.Faint then 0.3 else 0
		elseif sign.Look == "Unknown" then
			badge = round(signLayer, sign.Id, size, Theme.Well)
			Kit.Label({
				Name = "Text",
				Heading = true,
				Text = "?",
				TextSize = math.round(size * 0.85),
				TextColor3 = Theme.TextSoft,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.fromScale(1, 1),
				Parent = badge,
			})
		else
			badge = round(signLayer, sign.Id, size, if sign.Go then Theme.Honey else BACKS[sign.Look] or Theme.Slate)
			Kit.Stroke(badge, if sign.Go then Theme.OnColor else Theme.Shade, if sign.Go then 2 else 1.5)
			Kit.Icon(if Icons.Exists(sign.Icon) then sign.Icon else "Places", {
				Name = "Icon",
				Position = UDim2.fromScale(0.14, 0.14),
				Size = UDim2.fromScale(0.72, 0.72),
				Parent = badge,
			})
		end
		badge.Position = UDim2.fromOffset(at.X, at.Y)
		if sign.Key then
			local key: TextButton = Kit.new("TextButton", {
				Name = "SignKey",
				Text = "",
				AutoButtonColor = false,
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 3,
				Parent = badge,
			})
			key.Activated:Connect(function()
				actions.Sign(sign.Id)
			end)
			signKeys[sign.Id] = key
		end
	end

	local function drawSigns()
		local now = sheet
		if now == nil then
			return
		end
		stoneLayer:ClearAllChildren()
		signLayer:ClearAllChildren()
		table.clear(buttons)
		table.clear(signKeys)
		table.clear(spread)
		local fixed: { Layout.Rect } = {}
		for _, stone in stones do
			table.insert(fixed, drawStone(stone, now, stones, fixed))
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
			local half = if sign.Look == "Good" or sign.Look == "Deed" then 5 else 8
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
		local best: string?, nearest = nil, math.min(TravelConfig.Client.LookReach, SIGN_REACH)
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
					outlined(label, Theme.Slate, 2)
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

	-- The way of a golem that walks by itself: dots on the land, gone when they are behind it. `flag`: where it goes, or the
	-- spot that was tapped.
	local dots: { { Along: number, Frame: Frame } } = {}
	local dotted: { Dot }? = nil
	local pin: Frame? = nil
	function view.SetWay(list: { Dot }, along: number)
		if list ~= dotted then
			dotted = list
			for _, dot in dots do
				dot.Frame:Destroy()
			end
			table.clear(dots)
			for _, dot in list do
				local frame = round(wayLayer, "Dot", 5, Theme.Persimmon)
				frame.Position = UDim2.fromScale(dot.X, dot.Y)
				Kit.Stroke(frame, Theme.OnColor, 1)
				table.insert(dots, { Along = dot.Along, Frame = frame })
			end
		end
		for _, dot in dots do
			dot.Frame.Visible = dot.Along > along
		end
	end
	function view.SetFlag(flag: { X: number, Y: number }?)
		if flag == nil then
			if pin then
				pin.Visible = false
			end
			return
		end
		local mark = pin
		if mark == nil then
			local new = round(wayLayer, "Flag", 16, Theme.Persimmon)
			Kit.Stroke(new, Theme.OnColor, 3)
			local heart = round(new, "Heart", 6, Theme.OnColor)
			heart.Position = UDim2.fromScale(0.5, 0.5)
			new.ZIndex = 2
			pin, mark = new, new
		end
		local shown = mark :: Frame
		shown.Position = UDim2.fromScale(flag.X, flag.Y)
		shown.Visible = true
	end

	-- The sheet ----------------------------------------------------------------------------------------------------------

	local hasGo, hasMore, hasWalk = false, false, false
	local function placeCard()
		local now = sheet
		if now then
			-- Side by side: at once, on foot, more to read
			local shown: { Kit.Key } = {}
			for _, entry in { { go, hasGo }, { walk, hasWalk }, { more, hasMore } } :: { { any } } do
				if entry[2] then
					table.insert(shown, entry[1])
				end
			end
			for index, where in MapLayout.Keys(now, #shown) do
				local key = shown[index]
				if key then
					Layout.Place(key.Root, where)
					local label = key.Label
					if label then
						label.TextSize = if where.W < 74 then 14 elseif key == more then 16 else 20
					end
				end
			end
			local text = table.clone(now.CardText)
			if #shown == 0 then
				text.H += now.Go.H + 6
			end
			Layout.Place(cardText, text)
		end
	end

	-- Room for the card's words when a key stands under them: width, height, and the size of its letters.
	function view.CardRoom(): (number, number, number)
		local now = sheet
		if now == nil then
			return 180, 60, 13
		end
		return now.CardText.W, now.CardText.H, cardText.TextSize
	end

	function view.SetStars(have: number, all: number)
		starText.Text = `{have} of {all}`
	end

	-- What goes on in the world; nil when nothing is known. `on`: it is going on right now.
	function view.SetMoment(text: string?, on: boolean)
		banner.Visible = text ~= nil and sheet ~= nil and sheet.Moment.H > 0
		bannerText.Text = text or ""
		-- Three lines on a narrow sheet are only seen whole in smaller letters
		local long = sheet ~= nil and Pieces.Width(text or "", 13) > (sheet.Moment.W - 24) * 1.8
		bannerText.TextSize = if long then 12 else 13
		bannerText.LineHeight = if long then 0.85 else 0.95
		banner.BackgroundColor3 = if on then Theme.Honey else Theme.Paper
	end

	-- Whether the sheet has a place for the moment; without one it belongs in the line under the title.
	function view.HasBanner(): boolean
		return sheet ~= nil and sheet.Moment.H > 0
	end

	-- The puffs lie over each other, so the layer is see-through as a whole and not each of them
	function view.SetMist(puffs: { Layout.Rect })
		mist:ClearAllChildren()
		mist.Visible = #puffs > 0
		for _, puff in puffs do
			local cloud = Kit.new("Frame", {
				Name = "Puff",
				BackgroundColor3 = MIST,
				Position = UDim2.fromScale(puff.X, puff.Y),
				Size = UDim2.fromScale(puff.W, puff.H),
				Parent = mist,
			})
			Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = cloud })
		end
	end

	local glowing = ""
	function view.SetGlows(list: { Glow })
		local what = ""
		for _, glow in list do
			what ..= `{glow.Name} {glow.Look} {glow.At.X} {glow.At.Y};`
		end
		if what == glowing then
			return
		end
		glowing = what
		glowLayer:ClearAllChildren()
		for _, glow in list do
			local circle = Kit.new("Frame", {
				Name = glow.Name,
				BackgroundColor3 = Theme.Honey,
				BackgroundTransparency = if glow.Look == "Moment" then 0.55 else 1,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(glow.At.X, glow.At.Y),
				Size = UDim2.fromScale(glow.At.W, glow.At.H),
				Parent = glowLayer,
			})
			Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = circle })
			local edge = Kit.Stroke(
				circle,
				if glow.Look == "Chosen" then Theme.Persimmon else Theme.OnColor,
				if glow.Look == "Next" then 2 else 3
			)
			edge.Transparency = if glow.Look == "Next" then 0.35 else 0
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
		Layout.Place(starBox, now.Stars)
		Layout.Place(banner, now.Moment)
		banner.Visible = banner.Visible and now.Moment.H > 0
		cardText.TextSize = if now.Card.W < 260 then 13 else 14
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
		hasMore = new.More ~= nil
		hasWalk = new.Walk ~= nil
		walk.Root.Visible = hasWalk
		if new.Walk then
			walk.SetText(new.Walk)
			walk.SetColor(if new.Walk == "Stop" then Theme.Persimmon else Theme.Leaf)
		end
		go.Root.Visible = hasGo
		more.Root.Visible = hasMore
		if hasMore then
			more.SetText(new.More :: string)
		end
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
		elseif hasWalk then
			return walk.Root
		elseif hasMore then
			return more.Root
		elseif stone and buttons[stone] then
			return buttons[stone]
		elseif stone and signKeys[stone] then
			return signKeys[stone]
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

MapView.Key = MapParts.Key
MapView.Region = MapParts.Region
MapView.Curtain = MapParts.Curtain

return MapView
