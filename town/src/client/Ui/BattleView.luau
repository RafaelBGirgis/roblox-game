--!strict
-- The picture of the fight: courage, clock, points, who beat whom, the moves, names over the giants, and the card
-- before the first fight. BattleController feeds it; it knows no rules.
local Battle = script.Parent.Parent:WaitForChild("Battle")
local BattleIcons = require(Battle.BattleIcons)
local BattleLayout = require(Battle.BattleLayout)
local MoveKey = require(Battle.MoveKey)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)

export type Row = { Name: string, Points: number, Mine: boolean, Down: boolean }
export type Tag = { At: Vector2, Name: string, Share: number, Target: boolean, Down: boolean }
export type Line = { Icon: string, Color: Color3, Title: string, Text: string }
export type CardText = {
	Title: string,
	Sub: string,
	Lines: { Line },
	Foot: string,
	Yes: string,
	No: string?,
}
export type Actions = {
	Down: (move: string) -> (),
	Up: (move: string) -> (),
	Leave: () -> (), -- the player said yes
	CardYes: () -> (),
	CardNo: () -> (),
}

local MOVES = {
	{ Name = "Shove", Color = Theme.Persimmon },
	{ Name = "Volley", Color = Theme.Berry },
	{ Name = "Stomp", Color = Theme.Wood },
	{ Name = "Dash", Color = Theme.Sky },
	{ Name = "Brace", Color = Theme.Leaf },
}
local MAX_ROWS = 8
local MAX_FEED = 3
local TAG = Vector2.new(96, 32)

local BattleView = {}
BattleView.Moves = MOVES

local function icon(name: string, props: { [string]: any }): Frame
	local holder = Kit.Box(props)
	BattleIcons.Draw(name, holder)
	return holder
end

function BattleView.new(root: Frame, actions: Actions)
	local view = {}
	local layout: BattleLayout.Fight? = nil
	local fight = Kit.Box({ Name = "Fight", Size = UDim2.fromScale(1, 1), Visible = false, Parent = root })
	local tags = Kit.Box({ Name = "Tags", Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = fight })
	local hud = Kit.Box({ Name = "Hud", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = fight })

	-- Courage
	local courage = Kit.Panel({ Name = "Courage", Parent = hud })
	icon("Heart", { Position = UDim2.new(0, 7, 0.5, -14), Size = UDim2.fromOffset(28, 28), Parent = courage })
	local courageBar = Kit.Bar({
		Name = "Bar",
		Position = UDim2.new(0, 42, 1, -17),
		Size = UDim2.new(1, -52, 0, 11),
		Parent = courage,
	}, Theme.Leaf)
	local courageText = Kit.Label({
		Name = "Number",
		Heading = true,
		TextSize = 17,
		Position = UDim2.fromOffset(42, 3),
		Size = UDim2.fromOffset(44, 22),
		Parent = courage,
	})
	local courageWord = Kit.Label({
		Name = "Word",
		TextSize = 12,
		TextColor3 = Theme.InkSoft,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(86, 5),
		Size = UDim2.new(1, -96, 0, 18),
		Parent = courage,
	})

	-- Clock
	local clock = Kit.Panel({ Name = "Clock", Parent = hud })
	local clockTime = Kit.Label({
		Name = "Time",
		Heading = true,
		TextSize = 21,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.new(1, 0, 0, 26),
		Parent = clock,
	})
	local clockWord = Kit.Label({
		Name = "Word",
		TextSize = 11,
		TextColor3 = Theme.InkSoft,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 26),
		Size = UDim2.new(1, 0, 0, 14),
		Parent = clock,
	})

	-- Leaving, asked twice
	local confirm: Frame
	local function askLeave(open: boolean)
		confirm.Visible = open
	end
	local leave = Kit.Key({ Name = "Leave", Color = Theme.Stone, Parent = hud }, function()
		askLeave(not confirm.Visible)
	end)
	icon("Leave", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(24, 24),
		Parent = leave.Face,
	})
	confirm = Kit.Panel({ Name = "Confirm", Radius = 18, Visible = false, Active = true, ZIndex = 8, Parent = hud })
	Kit.Label({
		Text = "Leave the fight?",
		Heading = true,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 8),
		Size = UDim2.new(1, 0, 0, 28),
		Parent = confirm,
	})
	local leaveYes = Kit.Key({
		Name = "Yes",
		Text = "Leave",
		TextSize = 17,
		Color = Theme.Berry,
		Position = UDim2.fromOffset(12, 46),
		Size = UDim2.new(0.5, -18, 0, 46),
		Parent = confirm,
	}, function()
		askLeave(false)
		actions.Leave()
	end)
	Kit.Key({
		Name = "No",
		Text = "Stay",
		TextSize = 17,
		Color = Theme.Leaf,
		Position = UDim2.new(0.5, 6, 0, 46),
		Size = UDim2.new(0.5, -18, 0, 46),
		Parent = confirm,
	}, function()
		askLeave(false)
	end)

	-- Points
	local points = Kit.Panel({ Name = "Points", BackgroundTransparency = 0.12, Radius = 12, Parent = hud })
	local rows: { { Root: Frame, Name: TextLabel, Points: TextLabel } } = {}
	for index = 1, MAX_ROWS do
		local row = Kit.new("Frame", {
			Name = "Row" .. index,
			BackgroundColor3 = Theme.Honey,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(4, 4 + (index - 1) * BattleLayout.PointRow),
			Size = UDim2.new(1, -8, 0, BattleLayout.PointRow),
			Visible = false,
			Parent = points,
		})
		Kit.Corner(row, 8)
		rows[index] = {
			Root = row,
			Name = Kit.Label({
				Name = "Name",
				TextSize = 13,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(6, 0),
				Size = UDim2.new(1, -38, 1, 0),
				Parent = row,
			}),
			Points = Kit.Label({
				Name = "Points",
				Heading = true,
				TextSize = 15,
				TextXAlignment = Enum.TextXAlignment.Right,
				Position = UDim2.new(1, -34, 0, 0),
				Size = UDim2.new(0, 28, 1, 0),
				Parent = row,
			}),
		}
	end

	-- Who beat whom
	local feed = Kit.Box({ Name = "Feed", Parent = hud })
	local feedItems: { { Root: Frame, Label: TextLabel } } = {}
	local function arrangeFeed()
		for index, item in feedItems do
			item.Root.Position = UDim2.fromOffset(0, (index - 1) * BattleLayout.FeedRow)
		end
	end
	local function dropFeed(item: { Root: Frame, Label: TextLabel })
		local index = table.find(feedItems, item)
		if index then
			table.remove(feedItems, index)
			item.Root:Destroy()
			arrangeFeed()
		end
	end

	-- One line of help or warning
	local notice = Kit.Panel({ Name = "Notice", Radius = 12, Visible = false, Parent = hud })
	local noticeText = Kit.Label({
		Name = "Text",
		Heading = true,
		TextSize = 16,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = true,
		Position = UDim2.fromOffset(6, 0),
		Size = UDim2.new(1, -12, 1, 0),
		Parent = notice,
	})
	local noticeEdge = notice:FindFirstChildOfClass("UIStroke")
	local noticeOn = false

	-- Round start, winner, knockout
	local banner = Kit.Panel({
		Name = "Banner",
		BackgroundColor3 = Theme.Persimmon,
		Edge = Theme.OnColor,
		Radius = 20,
		ZIndex = 4,
		Visible = false,
		Parent = hud,
	})
	local bannerTitle = Kit.Label({
		Name = "Title",
		Heading = true,
		TextSize = 34,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(8, 12),
		Size = UDim2.new(1, -16, 0, 42),
		Parent = banner,
	})
	local bannerSub = Kit.Label({
		Name = "Sub",
		TextSize = 15,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = true,
		Position = UDim2.fromOffset(10, 56),
		Size = UDim2.new(1, -20, 0, 26),
		Parent = banner,
	})
	local bannerCount = 0

	local keys: { [string]: MoveKey.MoveKey } = {}
	for _, move in MOVES do
		local name = move.Name
		keys[name] = MoveKey.new(hud, name, name, move.Color, function()
			actions.Down(name)
		end, function()
			actions.Up(name)
		end)
	end

	-- Names and courage over the other giants
	type TagView = { Root: Frame, Name: TextLabel, Bar: Kit.Bar, Edge: UIStroke, Point: Frame }
	local tagViews: { TagView } = {}
	for index = 1, MAX_ROWS do
		local tag = Kit.Box({
			Name = "Tag" .. index,
			AnchorPoint = Vector2.new(0.5, 1),
			Size = UDim2.fromOffset(TAG.X, TAG.Y),
			Visible = false,
			Parent = tags,
		})
		local point = Kit.new("Frame", {
			Name = "Point",
			BackgroundColor3 = Theme.Persimmon,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 1, 1),
			Rotation = 45,
			Size = UDim2.fromOffset(14, 14),
			Parent = tag,
		})
		local card = Kit.Panel({ Name = "Card", Radius = 10, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = tag })
		tagViews[index] = {
			Root = tag,
			Point = point,
			Edge = card:FindFirstChildOfClass("UIStroke") :: UIStroke,
			Name = Kit.Label({
				Name = "Name",
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(4, 2),
				Size = UDim2.new(1, -8, 0, 16),
				Parent = card,
			}),
			Bar = Kit.Bar({
				Name = "Bar",
				Position = UDim2.new(0, 7, 1, -11),
				Size = UDim2.new(1, -14, 0, 6),
				Parent = card,
			}, Theme.Berry),
		}
	end

	-- Points to the nearest giant when none is in view
	local seeker = Kit.new("Frame", {
		Name = "Seeker",
		BackgroundColor3 = Theme.Persimmon,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(40, 40),
		Visible = false,
		Parent = tags,
	})
	Kit.Corner(seeker, 20)
	Kit.Stroke(seeker, Theme.OnColor)
	local seekerArrow = Kit.Icon("Right", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(24, 24),
		Parent = seeker,
	})

	-- The card before the first fight
	local shade: TextButton = Kit.new("TextButton", {
		Name = "Shade",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BackgroundColor3 = Theme.Ink,
		BackgroundTransparency = 0.5,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 10,
		Visible = false,
		Parent = root,
	})
	local panel = Kit.Panel({ Name = "Panel", Radius = 22, Active = true, Parent = shade })
	local cardTitle = Kit.Label({
		Name = "Title",
		Heading = true,
		TextSize = 25,
		Position = UDim2.fromOffset(18, 10),
		Size = UDim2.new(1, -36, 0, 32),
		Parent = panel,
	})
	local cardSub = Kit.Label({
		Name = "Sub",
		TextSize = 14,
		TextColor3 = Theme.InkSoft,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(18, 42),
		Size = UDim2.new(1, -36, 0, 36),
		Parent = panel,
	})
	local list: ScrollingFrame = Kit.new("ScrollingFrame", {
		Name = "List",
		BackgroundTransparency = 1,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = Theme.PaperEdge,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		CanvasSize = UDim2.new(),
		Parent = panel,
	})
	local foot = Kit.Label({
		Name = "Foot",
		TextSize = 14,
		TextColor3 = Theme.Leaf,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(0, 14, 1, -BattleLayout.CardBottom + 2),
		Size = UDim2.new(1, -28, 0, 34),
		Parent = panel,
	})
	local no = Kit.Key({
		Name = "No",
		Text = "Not now",
		TextSize = 18,
		Color = Theme.Stone,
		Parent = panel,
	}, actions.CardNo)
	local yes = Kit.Key({
		Name = "Yes",
		Text = "Enter",
		TextSize = 20,
		Parent = panel,
	}, actions.CardYes)
	local card: CardText? = nil
	local width, height = 360, 640

	local function drawCard()
		local text = card
		shade.Visible = text ~= nil
		if text == nil then
			return
		end
		local place = BattleLayout.Card(width, height, #text.Lines)
		Layout.Place(panel, place.Panel)
		list.Position = UDim2.fromOffset(12, place.Top)
		list.Size = UDim2.new(1, -24, 1, -place.Top - BattleLayout.CardBottom)
		cardTitle.Text, cardSub.Text, foot.Text = text.Title, text.Sub, text.Foot
		yes.SetText(text.Yes)
		no.Root.Visible = text.No ~= nil
		no.SetText(text.No or "")
		local split = text.No ~= nil
		no.Root.Position, no.Root.Size = UDim2.new(0, 14, 1, -60), UDim2.new(0.42, -18, 0, 50)
		yes.Root.Position = if split then UDim2.new(0.42, 4, 1, -60) else UDim2.new(0, 14, 1, -60)
		yes.Root.Size = if split then UDim2.new(0.58, -18, 0, 50) else UDim2.new(1, -28, 0, 50)
		list:ClearAllChildren()
		local across = (place.Panel.W - 24) / place.Columns
		for index, line in text.Lines do
			local column, row = (index - 1) % place.Columns, (index - 1) // place.Columns
			local entry = Kit.new("Frame", {
				Name = "Line",
				BackgroundColor3 = Theme.PaperDeep,
				Position = UDim2.fromOffset(column * across + 2, row * place.RowHeight),
				Size = UDim2.fromOffset(across - 8, place.RowHeight - 6),
				Parent = list,
			})
			Kit.Corner(entry, 12)
			local round = Kit.new("Frame", {
				BackgroundColor3 = line.Color,
				Position = UDim2.new(0, 7, 0.5, -16),
				Size = UDim2.fromOffset(32, 32),
				Parent = entry,
			})
			Kit.Corner(round, 16)
			icon(line.Icon, { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(20, 20), Parent = round })
			Kit.Label({
				Name = "Title",
				Heading = true,
				Text = line.Title,
				TextSize = 14,
				Position = UDim2.fromOffset(47, 2),
				Size = UDim2.new(1, -52, 0, 16),
				Parent = entry,
			})
			Kit.Label({
				Name = "Text",
				Text = line.Text,
				TextSize = 12,
				TextWrapped = true,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextYAlignment = Enum.TextYAlignment.Top,
				Position = UDim2.fromOffset(47, 17),
				Size = UDim2.new(1, -52, 0, 28),
				Parent = entry,
			})
		end
		list.CanvasSize = UDim2.fromOffset(0, math.ceil(#text.Lines / place.Columns) * place.RowHeight - 6)
	end

	function view.ShowCard(text: CardText?)
		card = text
		drawCard()
		if text then
			Kit.Bump(panel, 0.05)
		end
	end

	-- `hints`: move → name of its key; nil on a touch screen
	function view.Apply(newLayout: BattleLayout.Fight, w: number, h: number, hints: { [string]: string }?)
		layout = newLayout
		width, height = w, h
		Layout.Place(courage, newLayout.Courage)
		Layout.Place(clock, newLayout.Clock)
		Layout.Place(leave.Root, newLayout.Leave)
		Layout.Place(confirm, newLayout.Confirm)
		Layout.Place(points, newLayout.Points)
		Layout.Place(feed, newLayout.Feed)
		Layout.Place(notice, newLayout.Notice)
		Layout.Place(banner, newLayout.Banner)
		local low = newLayout.Banner.H < 90
		bannerTitle.TextSize = math.min(if low then 28 else 34, newLayout.Banner.W / 10)
		bannerTitle.Position = UDim2.fromOffset(8, if low then 4 else 12)
		bannerSub.Position = UDim2.fromOffset(10, if low then 44 else 56)
		noticeText.TextSize = if newLayout.Notice.W < 300 then 14 else 16
		for name, key in keys do
			key.Apply(newLayout.Moves[name], newLayout.Round, if hints then hints[name] else nil)
		end
		arrangeFeed()
		drawCard()
	end

	function view.SetFighting(on: boolean)
		fight.Visible = on
		askLeave(false)
		banner.Visible = false
		if not on then
			for _, key in keys do
				key.LetGo()
			end
			for _, item in table.clone(feedItems) do
				dropFeed(item)
			end
		end
	end

	function view.SetCourage(value: number, most: number, word: string, color: Color3?)
		local share = if most > 0 then value / most else 0
		courageText.Text = tostring(math.ceil(value))
		courageBar.Set(share, if share > 0.55 then Theme.Leaf elseif share > 0.25 then Theme.Honey else Theme.Berry)
		courageWord.Text = word
		courageWord.TextColor3 = color or Theme.InkSoft
	end

	function view.BumpCourage()
		Kit.Bump(courage, 0.07)
	end

	function view.SetClock(time: string, word: string, hurry: boolean)
		clockTime.Text = time
		clockTime.TextColor3 = if hurry then Theme.Berry else Theme.Ink
		clockWord.Text = word
	end

	function view.SetPoints(entries: { Row })
		local shown = if layout then layout.PointRows else MAX_ROWS
		points.Visible = #entries > 0
		points.Size = UDim2.fromOffset(
			if layout then layout.Points.W else 150,
			math.min(#entries, shown) * BattleLayout.PointRow + 8
		)
		-- You are always on the list, even in last place
		local mine = 0
		for index, entry in entries do
			if entry.Mine then
				mine = index
			end
		end
		for index, row in rows do
			local at = if index == shown and mine > shown then mine else index
			local entry = if index <= shown then entries[at] else nil
			row.Root.Visible = entry ~= nil
			if entry then
				row.Name.Text = `{at}. {entry.Name}`
				row.Points.Text = tostring(entry.Points)
				row.Name.TextColor3 = if entry.Down then Theme.InkSoft else Theme.Ink
				row.Root.BackgroundTransparency = if entry.Mine then 0.25 else 1
			end
		end
	end

	-- A new line in the feed; gives back a function that changes its text while it is still there.
	function view.Feed(text: string, tone: "Info" | "Good" | "Bad", seconds: number): (string) -> boolean
		local most = if layout then layout.FeedRows else MAX_FEED
		while #feedItems >= most do
			dropFeed(feedItems[1])
		end
		local back = if tone == "Good" then Theme.Leaf elseif tone == "Bad" then Theme.Berry else Theme.Paper
		local item = Kit.new("Frame", {
			Name = "Line",
			BackgroundColor3 = back,
			BackgroundTransparency = 0.12,
			Size = UDim2.new(1, 0, 0, BattleLayout.FeedRow - 4),
			Parent = feed,
		})
		Kit.Corner(item, 9)
		local label = Kit.Label({
			Name = "Text",
			Text = text,
			TextSize = 12,
			TextColor3 = if tone == "Info" then Theme.Ink else Theme.OnColor,
			TextWrapped = true,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(6, 0),
			Size = UDim2.new(1, -12, 1, 0),
			Parent = item,
		})
		local entry = { Root = item, Label = label }
		table.insert(feedItems, entry)
		arrangeFeed()
		Kit.Bump(item, 0.06)
		task.delay(seconds, dropFeed, entry)
		return function(newText: string): boolean
			if table.find(feedItems, entry) == nil then
				return false
			end
			label.Text = newText
			return true
		end
	end

	function view.SetNotice(text: string?, color: Color3?)
		local new = text ~= nil and not noticeOn
		noticeOn = text ~= nil
		notice.Visible = noticeOn and not banner.Visible
		if text then
			local back = color or Theme.Berry
			noticeText.Text = text
			notice.BackgroundColor3 = back
			if noticeEdge then
				noticeEdge.Color = back:Lerp(Color3.new(0.2, 0.08, 0), 0.3)
			end
			if new then
				Kit.Bump(notice, 0.1)
			end
		end
	end

	function view.Banner(title: string, sub: string, color: Color3, seconds: number)
		bannerCount += 1
		local mine = bannerCount
		bannerTitle.Text, bannerSub.Text = title, sub
		banner.BackgroundColor3 = color
		banner.Visible = true
		notice.Visible = false
		Kit.Bump(banner, 0.2)
		task.delay(seconds, function()
			if bannerCount == mine then
				banner.Visible = false
				notice.Visible = noticeOn
			end
		end)
	end

	function view.SetMove(name: string, share: number, seconds: number, held: boolean, enabled: boolean)
		keys[name].Set(share, seconds, held, enabled)
	end

	function view.FlashMove(name: string)
		keys[name].Flash()
	end

	-- Points are layout pixels, at the top of the giant's head.
	function view.SetTags(entries: { Tag })
		for index, one in tagViews do
			local entry = entries[index]
			one.Root.Visible = entry ~= nil
			if entry then
				one.Root.Position = UDim2.fromOffset(entry.At.X, entry.At.Y)
				one.Root.ZIndex = if entry.Target then 3 else 2
				one.Name.Text = entry.Name
				one.Name.TextColor3 = if entry.Down then Theme.InkSoft else Theme.Ink
				one.Bar.Set(entry.Share)
				one.Edge.Color = if entry.Target then Theme.Persimmon else Theme.PaperEdge
				one.Edge.Thickness = if entry.Target then 3 else 2
				one.Point.Visible = entry.Target
			end
		end
	end

	-- `turn` is degrees, 0 = to the right, clockwise; nil hides it.
	function view.SetSeeker(at: Vector2?, turn: number?)
		seeker.Visible = at ~= nil
		if at then
			seeker.Position = UDim2.fromOffset(at.X, at.Y)
			seekerArrow.Rotation = turn or 0
		end
	end

	function view.AskLeave(): boolean
		askLeave(not confirm.Visible)
		return confirm.Visible
	end

	function view.SetLeaving(leaving: boolean)
		leave.SetEnabled(not leaving)
		if leaving then
			askLeave(false)
		end
	end

	view.CardFirst = yes.Root
	view.LeaveFirst = leaveYes.Root
	return view
end

return BattleView
