--!strict
-- The sheet about the whole kingdom, over everything: every good with its stock, limit and what comes and goes; the
-- people rank by rank with their work and their needs; and the castle. One page at a time.
local CityWords = require(script.Parent.CityWords)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Pieces = require(script.Parent.Pieces)
local Theme = require(script.Parent.Theme)

export type Page = "Goods" | "People" | "Castle" | "Path"
export type Data = {
	Coins: number,
	CoinsPerMinute: number,
	Lines: { CityWords.Line },
	Ranks: { CityWords.RankInfo },
	Tip: string,
	CastleName: string,
	CastleRank: number,
	CastleSteps: { CityWords.Step },
	ShowCastle: boolean,
	Path: { CityWords.PathStep },
	PathTip: string,
}
export type Actions = {
	Close: () -> (),
	Turn: (page: Page) -> (),
}

local PAGES: { { Id: Page, Text: string, Icon: string, Title: string } } = {
	{ Id = "Goods", Text = "Goods", Icon = "Planks", Title = "What your town has" },
	{ Id = "People", Text = "People", Icon = "People", Title = "Who lives here" },
	{ Id = "Castle", Text = "Castle", Icon = "Castle", Title = "Your castle" },
	{ Id = "Path", Text = "Path", Icon = "Places", Title = "What opens next" },
}
local HEAD = 58
local RAIL = 132 -- the pages down the left side, where the sheet is wide enough
local RAIL_FROM = 560

local CitySheet = {}

local function card(parent: Instance, where: Layout.Rect): Frame
	local frame = Kit.new("Frame", { Name = "Card", BackgroundColor3 = Theme.Card, Selectable = true, Parent = parent })
	Layout.Place(frame, where)
	Kit.Row(frame)
	return frame
end

local function text(parent: Instance, words: string, x: number, y: number, w: number, h: number, more: any?): TextLabel
	local props: any = {
		Text = words,
		TextSize = 13,
		TextWrapped = true,
		LineHeight = 0.95,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		Parent = parent,
	}
	for key, value in more or {} do
		props[key] = value
	end
	return Kit.Label(props)
end

function CitySheet.new(root: Frame, actions: Actions)
	local view = {}
	local area: Layout.Rect? = nil
	local page: Page? = nil
	local data: Data? = nil
	local signature = ""

	local shade: TextButton = Kit.new("TextButton", {
		Name = "SheetShade",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 10,
		Parent = root,
	})
	shade.Activated:Connect(function()
		actions.Close()
	end)
	Kit.Dim(shade, 0.55)
	local panel = Kit.Panel({ Name = "Sheet", Carved = true, Active = true, Parent = shade })
	local close = Kit.Key({
		Name = "Close",
		Icon = "Close",
		IconSize = 18,
		Color = Theme.Stone,
		Position = UDim2.new(1, -54, 0, 8),
		Parent = panel,
	}, actions.Close)
	local title = Kit.Label({
		Name = "Title",
		Heading = "Title",
		TextSize = 30,
		Position = UDim2.fromOffset(RAIL + 24, 10),
		Size = UDim2.new(1, -RAIL - 90, 0, 40),
		Parent = panel,
	})
	local tabs: { [string]: Kit.Key } = {}
	for _, info in PAGES do
		tabs[info.Id] = Kit.Key({
			Name = info.Id .. "Tab",
			Icon = info.Icon,
			IconSize = 24,
			Text = info.Text,
			TextSize = 15,
			Parent = panel,
		}, function()
			actions.Turn(info.Id)
		end)
	end
	local list = Pieces.List(panel, "List")

	-- Pages ---------------------------------------------------------------------------------------

	local function drawGoods(now: Data, w: number): number
		local columns = if w >= 560 then 2 else 1
		local gap = 8
		local count = #now.Lines + 1
		-- A young town knows few goods: then each gets more room
		local rowH = if columns == 2 and count <= 10 then 72 else 58
		local each = (w - (columns - 1) * gap) / columns
		local function place(index: number): Layout.Rect
			return {
				X = (index % columns) * (each + gap),
				Y = (index // columns) * (rowH + gap),
				W = each,
				H = rowH,
			}
		end
		local tall = rowH - 20
		local left, up = tall + 18, (rowH - 58) / 2
		-- One good: what it is, where it comes from, how much there is and whether that grows. What runs low is lit up.
		local function row(
			index: number,
			good: string,
			name: string,
			hint: string,
			amount: number,
			net: number,
			low: boolean
		)
			local box = card(list, place(index))
			if low then
				box.BackgroundColor3 = Theme.BadWash
			end
			Kit.Icon(
				good,
				{ Position = UDim2.fromOffset(8, (rowH - tall) / 2), Size = UDim2.fromOffset(tall, tall), Parent = box }
			)
			text(box, name, left, up + 4, each - left - 96, 20, { Heading = true, TextSize = 16 })
			text(box, hint, left, up + 24, each - left - 104, 30, {
				TextColor3 = if low then Theme.OnColor else Theme.TextSoft,
				LineHeight = 0.9,
				TextYAlignment = Enum.TextYAlignment.Top,
			})
			text(box, CityWords.Number(amount), each - 98, up + 3, 88, 24, {
				Heading = true,
				TextSize = 19,
				TextColor3 = if low then Theme.OnColor else Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Right,
			})
			local still = math.abs(net) < 0.05
			local sign = if net > 0 then "+" else "-"
			text(
				box,
				if still then "steady" else `{sign}{CityWords.Rate(math.abs(net))} a min`,
				each - 98,
				up + 26,
				88,
				16,
				{
					TextColor3 = if low
						then Theme.OnColor
						elseif still then Theme.TextSoft
						elseif net > 0 then Pieces.Good
						else Pieces.Bad,
					TextXAlignment = Enum.TextXAlignment.Right,
				}
			)
			return box
		end
		row(
			0,
			"Coins",
			"Coins",
			"From happy homes, after upkeep",
			now.Coins,
			now.CoinsPerMinute,
			now.Coins < 1 and now.CoinsPerMinute < 0
		)
		-- What runs low comes first, the rest keeps its order
		local lines = {}
		for _, low in { true, false } do
			for _, line in now.Lines do
				if line.Low == low then
					table.insert(lines, line)
				end
			end
		end
		for index, line in lines do
			local box = row(index, line.Good, line.Name, line.Hint, line.Amount, line.In - line.Out, line.Low)
			local share = if line.Limit > 0 then line.Amount / line.Limit else 0
			local bar = Kit.Bar({
				Name = "Stock",
				Position = UDim2.fromOffset(each - 90, up + 46),
				Size = UDim2.fromOffset(80, 5),
				Parent = box,
			}, Theme.Leaf)
			bar.Set(share, if line.Low then Theme.Berry elseif share > 0.99 then Theme.Honey else Theme.Leaf)
		end
		local last = place(#now.Lines)
		text(
			list,
			"The bar shows how full the store is. New goods show up here once your town knows them.",
			4,
			last.Y + rowH + 6,
			w - 8,
			30,
			{ TextColor3 = Theme.TextSoft }
		)
		return last.Y + rowH + 40
	end

	local function drawNeed(parent: Frame, need: CityWords.Need, x: number, y: number, w: number)
		local met = need.Met >= 0.9
		local pill = Kit.new("Frame", {
			Name = "Need",
			BackgroundColor3 = if met then Theme.GoodWash else Theme.Well,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, 28),
			Parent = parent,
		})
		Kit.Corner(pill)
		Kit.Icon(need.Icon, { Position = UDim2.fromOffset(4, 3), Size = UDim2.fromOffset(22, 22), Parent = pill })
		text(
			pill,
			if need.Id == "Food" then "Food" else need.Name,
			30,
			1,
			w - 32,
			17,
			{ TextSize = 12, TextWrapped = false }
		)
		local bar = Kit.Bar({
			Name = "Met",
			Position = UDim2.fromOffset(30, 19),
			Size = UDim2.fromOffset(w - 38, 5),
			BackgroundColor3 = Theme.Shade,
			Parent = pill,
		}, Theme.Leaf)
		bar.Set(need.Met, if met then Theme.Leaf elseif need.Met >= 0.4 then Theme.Honey else Theme.Berry)
	end

	local function drawPeople(now: Data, w: number): number
		local y = 0
		local tip = card(list, { X = 0, Y = 0, W = w, H = 34 })
		tip.BackgroundColor3 = Theme.TipWash
		text(tip, now.Tip, 12, 0, w - 24, 34, { TextSize = 14 })
		y = 40
		for _, info in now.Ranks do
			local each = 108
			local per = math.max(1, math.floor((w - 16) / (each + 6)))
			local needW = (w - 16 - (per - 1) * 6) / per
			local lines = if info.Next then 0 else math.ceil(#info.Needs / per)
			local height = if info.Next then 52 else 38 + lines * 33 + 3
			local row = card(list, { X = 0, Y = y, W = w, H = height })
			text(row, info.Name, 12, 7, 110, 22, { Heading = true, TextSize = 17 })
			if info.Next then
				row.BackgroundColor3 = Theme.Well
				text(row, info.Next, 12, 27, w - 24, 18, { TextSize = 13, TextColor3 = Theme.TextSoft })
			else
				text(row, `{info.People} in {info.Beds} beds`, 122, 7, 116, 22, {
					TextSize = 13,
					TextColor3 = if info.People >= info.Beds then Theme.Accent else Theme.TextSoft,
				})
				local jobs = if info.Wanted > 0
					then `{info.Wanted} more workers needed`
					elseif info.Free > 0 then `{info.Free} free to work`
					else "Everyone has a job"
				text(row, jobs, 238, 7, w - 250, 22, {
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Right,
					TextColor3 = if info.Wanted > 0
						then Pieces.Bad
						elseif info.Free > 0 then Pieces.Good
						else Theme.TextSoft,
				})
				for index, need in info.Needs do
					local column, line = (index - 1) % per, (index - 1) // per
					drawNeed(row, need, 8 + column * (needW + 6), 34 + line * 33, needW)
				end
			end
			y += height + 6
		end
		return y
	end

	local function drawCastle(now: Data, w: number): number
		local head = card(list, { X = 0, Y = 0, W = w, H = 56 })
		head.BackgroundColor3 = Theme.RuneWash
		Kit.Icon("Castle", { Position = UDim2.fromOffset(12, 8), Size = UDim2.fromOffset(40, 40), Parent = head })
		text(head, now.CastleName, 62, 6, w - 74, 26, { Heading = true, TextSize = 20, TextColor3 = Theme.OnColor })
		text(
			head,
			if now.CastleRank > 0
				then `Rank {now.CastleRank} of 5. Each rank brings a gift, more coins and safer walls.`
				else "Do these in any order. Each one done makes your castle greater.",
			62,
			32,
			w - 74,
			18,
			{ TextSize = 12, TextColor3 = Theme.OnColor }
		)
		local y = 62
		for _, step in now.CastleSteps do
			local row = card(list, { X = 0, Y = y, W = w, H = 38 })
			local round = Kit.new("Frame", {
				BackgroundColor3 = if step.Done then Theme.Leaf else Theme.Well,
				Position = UDim2.fromOffset(8, 7),
				Size = UDim2.fromOffset(24, 24),
				Parent = row,
			})
			Kit.Corner(round, 12)
			if step.Done then
				Kit.Icon(
					"Check",
					{ Position = UDim2.fromOffset(5, 5), Size = UDim2.fromOffset(14, 14), Parent = round }
				)
			end
			local share = step.Share
			text(row, step.Text, 42, 0, w - 200, 38, { TextSize = 14 })
			if share and not step.Done then
				local bar = Kit.Bar({
					Name = "Share",
					Position = UDim2.fromOffset(w - 152, 15),
					Size = UDim2.fromOffset(94, 8),
					Parent = row,
				}, Theme.Honey)
				bar.Set(share)
				text(row, `{math.floor(share * 100)}%`, w - 54, 0, 42, 38, {
					Heading = true,
					TextXAlignment = Enum.TextXAlignment.Right,
				})
			end
			y += 44
		end
		return y
	end

	local function drawPath(now: Data, w: number): number
		local tip = card(list, { X = 0, Y = 0, W = w, H = 34 })
		tip.BackgroundColor3 = Theme.TipWash
		text(tip, now.PathTip, 12, 0, w - 24, 34, { TextSize = 14 })
		local y = 40
		for _, step in now.Path do
			local row = card(list, { X = 0, Y = y, W = w, H = 54 })
			if step.Next then
				row.BackgroundColor3 = Theme.RuneWash
			elseif not step.Open then
				row.BackgroundColor3 = Theme.Well
			end
			Kit.Icon(step.Icon, { Position = UDim2.fromOffset(9, 9), Size = UDim2.fromOffset(36, 36), Parent = row })
			text(row, step.Name, 56, 5, w - 160, 20, { Heading = true, TextSize = 15 })
			text(row, step.Text, 56, 24, w - 160, 28, {
				TextSize = 11.5,
				TextColor3 = Theme.TextSoft,
				LineHeight = 0.9,
			})
			if step.Open then
				local round = Kit.new("Frame", {
					BackgroundColor3 = Theme.Leaf,
					Position = UDim2.fromOffset(w - 38, 15),
					Size = UDim2.fromOffset(24, 24),
					Parent = row,
				})
				Kit.Corner(round, 12)
				Kit.Icon(
					"Check",
					{ Position = UDim2.fromOffset(5, 5), Size = UDim2.fromOffset(14, 14), Parent = round }
				)
			else
				text(row, step.Numbers, w - 98, 8, 86, 20, {
					Heading = true,
					TextSize = 14,
					TextXAlignment = Enum.TextXAlignment.Right,
				})
				if step.Next then
					local bar = Kit.Bar({
						Name = "Share",
						Position = UDim2.fromOffset(w - 98, 34),
						Size = UDim2.fromOffset(86, 7),
						Parent = row,
					}, Theme.Sky)
					bar.Set(step.Share)
				end
			end
			y += 60
		end
		return y
	end

	-- Everything the page shows, as one word: it is only built again when that changes
	local function sign(now: Data, w: number): string
		local parts = { tostring(page), tostring(w), now.Tip, now.CastleName, tostring(now.ShowCastle) }
		if page == "Goods" then
			table.insert(parts, `{CityWords.Number(now.Coins)} {CityWords.Rate(now.CoinsPerMinute)}`)
			for _, line in now.Lines do
				table.insert(
					parts,
					`{line.Good}{math.floor(line.Amount)}/{line.Limit}+{CityWords.Rate(line.In)}-{CityWords.Rate(
						line.Out
					)}`
				)
			end
		elseif page == "People" then
			for _, info in now.Ranks do
				table.insert(parts, `{info.Id}{info.People}/{info.Beds}/{info.Free}/{info.Wanted}`)
				for _, need in info.Needs do
					table.insert(parts, `{need.Id}{math.floor(need.Met * 20)}`)
				end
			end
		elseif page == "Path" then
			table.insert(parts, now.PathTip)
			for _, step in now.Path do
				table.insert(parts, `{step.Open}{step.Next}{step.Numbers}`)
			end
		else
			for _, step in now.CastleSteps do
				table.insert(parts, `{step.Done}{math.floor((step.Share or 0) * 100)}`)
			end
		end
		return table.concat(parts, "|")
	end

	local function draw()
		local now, where = data, area
		if now == nil or where == nil or page == nil then
			return
		end
		local rail = where.W >= RAIL_FROM
		local w = where.W - 24 - 10 - (if rail then RAIL + 10 else 0) -- room for the scroll bar
		local fresh = sign(now, w)
		if fresh == signature then
			return
		end
		signature = fresh
		local shown = 0
		for _, info in PAGES do
			local key = tabs[info.Id]
			key.Root.Visible = info.Id ~= "Castle" or now.ShowCastle or page == "Castle"
			key.SetColor(if info.Id == page then Theme.Persimmon else Theme.Stone)
			shown += if key.Root.Visible then 1 else 0
		end
		local wide = math.min(130, (where.W - 24 - 54 - (shown - 1) * 6) / shown)
		local index = 0
		for _, info in PAGES do
			local key = tabs[info.Id]
			if key.Root.Visible then
				key.Root.Position = if rail
					then UDim2.fromOffset(12, 12 + index * 52)
					else UDim2.fromOffset(12 + index * (wide + 6), 8)
				key.Root.Size = UDim2.fromOffset(if rail then RAIL else wide, 46)
				index += 1
			end
			if info.Id == page then
				title.Text = info.Title
			end
		end
		title.Visible = rail
		list:ClearAllChildren()
		local height = if page == "Goods"
			then drawGoods(now, w)
			elseif page == "People" then drawPeople(now, w)
			elseif page == "Path" then drawPath(now, w)
			else drawCastle(now, w)
		list.CanvasSize = UDim2.fromOffset(0, height + 4)
	end

	function view.Apply(layout: { Page: Layout.Rect })
		area = layout.Page
		Layout.Place(panel, layout.Page)
		local left = if layout.Page.W >= RAIL_FROM then RAIL + 22 else 12
		list.Position = UDim2.fromOffset(left, HEAD + 2)
		list.Size = UDim2.new(1, -left - 8, 1, -HEAD - 12)
		signature = ""
		draw()
	end

	function view.Set(new: Data)
		data = new
		draw()
	end

	-- nil closes the sheet.
	function view.Open(new: Page?)
		local before = page
		page = new
		shade.Visible = new ~= nil
		if new == nil then
			signature = ""
			list:ClearAllChildren()
			return
		end
		if new ~= before then
			list.CanvasPosition = Vector2.zero
		end
		draw()
		if before == nil then
			Kit.Bump(panel, 0.03)
		end
	end

	-- Where a gamepad starts.
	view.First = close.Root
	return view
end

return CitySheet
