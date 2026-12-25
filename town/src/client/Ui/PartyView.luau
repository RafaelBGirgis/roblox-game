--!strict
-- The sheet where a party for the mine is put together: who leads, how deep, who goes along, and whether the player leads them
-- or sends them. It shows what it is told and reports taps; PartyController knows the town.
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local PartyArt = require(script.Parent.PartyArt)
local PartyLayout = require(script.Parent.PartyLayout)
local Theme = require(script.Parent.Theme)

export type HeroCard = { Id: string, Name: string, Job: string, Level: number, Locked: boolean }
export type KindRow = { Id: string, Name: string, Text: string, Count: number, CanLess: boolean, CanMore: boolean }
export type Plan = {
	Hero: string,
	Heroes: { HeroCard },
	HeroText: string,
	Level: number,
	Deepest: number,
	Kinds: { KindRow },
	Count: string,
	Ready: number, -- 1 is ready
	ReadyText: string,
	Time: string,
	CanGo: boolean,
}
export type Actions = {
	Close: () -> (),
	Hero: (id: string) -> (),
	Level: (level: number) -> (),
	People: (kind: string, change: number) -> (),
	Lead: () -> (),
	Send: () -> (),
	Time: () -> (), -- the next one
}

local CENTER = Enum.TextXAlignment.Center

local PartyView = {}

function PartyView.new(root: Frame, heroes: { string }, levels: number, kinds: { string }, actions: Actions)
	local view = {}
	local sheet: PartyLayout.Sheet? = nil
	local plan: Plan? = nil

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
	Kit.Dim(shade, 0.5)
	local panel = Kit.Panel({ Name = "Panel", Radius = 22, Active = true, Parent = shade })
	local title = Kit.Label({ Name = "Title", Heading = true, TextSize = 23, Text = "Into the mine", Parent = panel })
	local sub = Kit.Label({
		Name = "Sub",
		TextSize = 14,
		TextColor3 = Theme.InkSoft,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = panel,
	})
	local close = Kit.Key({
		Name = "Close",
		Icon = "Close",
		IconSize = 18,
		Color = Theme.Stone,
		Parent = panel,
	}, actions.Close)

	local cards = {}
	for _, id in heroes do
		local key: TextButton = Kit.new("TextButton", {
			Name = "Hero" .. id,
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = Theme.PaperDeep,
			Parent = panel,
		})
		Kit.Corner(key, 12)
		local face = Kit.new("Frame", { Name = "Picture", ClipsDescendants = true, Parent = key })
		Kit.Corner(face, 10)
		local night = Kit.new("Frame", {
			Name = "Night",
			BackgroundColor3 = Theme.Ink,
			BackgroundTransparency = 0.4,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 20,
			Parent = face,
		})
		Kit.Corner(night, 10)
		Kit.Icon("Lock", {
			Name = "Lock",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(22, 22),
			Parent = night,
		})
		key.Activated:Connect(function()
			actions.Hero(id)
		end)
		table.insert(cards, {
			Key = key,
			Face = face,
			Night = night,
			Ring = Kit.Stroke(key, Theme.Persimmon, 3),
			Name = Kit.Label({ Name = "Name", Heading = true, TextSize = 14, TextXAlignment = CENTER, Parent = key }),
			Job = Kit.Label({
				Name = "Job",
				TextSize = 12,
				TextColor3 = Theme.InkSoft,
				TextXAlignment = CENTER,
				Parent = key,
			}),
		})
	end
	local heroText = Kit.Label({
		Name = "HeroText",
		TextSize = 14,
		TextWrapped = true,
		TextColor3 = Theme.InkSoft,
		Parent = panel,
	})

	local depths: { Kit.Key } = {}
	for level = 1, levels do
		depths[level] = Kit.Key({
			Name = `Level{level}`,
			Text = tostring(level),
			TextSize = 19,
			Color = Theme.Stone,
			Radius = 11,
			Parent = panel,
		}, function()
			actions.Level(level)
		end)
	end
	local bar = Kit.Bar({ Name = "Bar", BackgroundColor3 = Theme.PaperEdge, Parent = panel }, Theme.Leaf)
	local ready = Kit.Label({
		Name = "Ready",
		TextSize = 13,
		TextWrapped = true,
		TextColor3 = Theme.InkSoft,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = panel,
	})

	local rows = {}
	for _, id in kinds do
		local row = Kit.new("Frame", { Name = "Row" .. id, BackgroundColor3 = Theme.PaperDeep, Parent = panel })
		Kit.Corner(row, 12)
		local face = Kit.new("Frame", { Name = "Picture", ClipsDescendants = true, Parent = row })
		Kit.Corner(face, 9)
		table.insert(rows, {
			Row = row,
			Face = face,
			Name = Kit.Label({ Name = "Name", Heading = true, TextSize = 16, Parent = row }),
			Text = Kit.Label({ Name = "Text", TextSize = 12, TextColor3 = Theme.InkSoft, Parent = row }),
			Less = Kit.Key({ Name = "Less", Text = "-", TextSize = 24, Color = Theme.Sky, Parent = row }, function()
				actions.People(id, -1)
			end),
			Number = Kit.Label({
				Name = "Number",
				Heading = true,
				TextSize = 21,
				TextXAlignment = CENTER,
				Parent = row,
			}),
			More = Kit.Key({ Name = "More", Text = "+", TextSize = 22, Color = Theme.Sky, Parent = row }, function()
				actions.People(id, 1)
			end),
		})
	end
	local count = Kit.Label({ Name = "Count", TextSize = 13, TextColor3 = Theme.InkSoft, Parent = panel })

	local lead = Kit.Key(
		{ Name = "Lead", Text = "Lead them", TextSize = 17, Color = Theme.Persimmon, Parent = panel },
		function()
			if plan and plan.CanGo then
				actions.Lead()
			end
		end
	)
	local send = Kit.Key(
		{ Name = "Send", Text = "Send them", TextSize = 17, Color = Theme.Leaf, Parent = panel },
		function()
			if plan and plan.CanGo then
				actions.Send()
			end
		end
	)
	local time = Kit.Key({ Name = "Time", Text = "", TextSize = 15, Color = Theme.Stone, Parent = panel }, actions.Time)

	local function show()
		local at, now = sheet, plan
		if at == nil or now == nil then
			return
		end
		for index, card in cards do
			local hero = now.Heroes[index]
			card.Ring.Enabled = hero.Id == now.Hero
			card.Key.BackgroundColor3 = if hero.Id == now.Hero then Theme.Paper else Theme.PaperDeep
			card.Night.Visible = hero.Locked
			card.Name.Text = hero.Name
			card.Job.Text = hero.Job
			PartyArt.Hero(card.Face, hero.Id)
		end
		heroText.Text = now.HeroText
		for level, key in depths do
			key.SetColor(if level == now.Level then Theme.Persimmon else Theme.Stone)
			key.SetEnabled(level <= now.Deepest)
		end
		local share = math.clamp(now.Ready, 0, 1)
		bar.Set(share, if share >= 0.95 then Theme.Leaf elseif share > 0.55 then Theme.Honey else Theme.Berry)
		ready.Text = now.ReadyText
		for index, row in rows do
			local kind = now.Kinds[index]
			row.Name.Text = kind.Name
			row.Text.Text = kind.Text
			row.Number.Text = tostring(kind.Count)
			row.Less.SetEnabled(kind.CanLess)
			row.More.SetEnabled(kind.CanMore)
			if at.Row.Picture then
				PartyArt.Kind(row.Face, kind.Id)
			end
		end
		count.Text = now.Count
		lead.SetEnabled(now.CanGo)
		send.SetEnabled(now.CanGo)
		time.SetText(now.Time)
	end

	-- Shows it at this place, or not at all
	local function put(thing: GuiObject, where: Layout.Rect?)
		thing.Visible = where ~= nil
		if where then
			Layout.Place(thing, where)
		end
	end

	function view.Apply(width: number, height: number)
		local at = PartyLayout.Sheet(width, height, #heroes, levels, #kinds)
		sheet = at
		put(panel, at.Panel)
		put(title, at.Title)
		put(sub, at.Sub)
		put(close.Root, at.Close)
		for index, card in cards do
			put(card.Key, at.Heroes[index])
			put(card.Face, at.Face)
			put(card.Name, at.HeroName)
			put(card.Job, at.HeroJob)
		end
		put(heroText, at.HeroText)
		for level, key in depths do
			put(key.Root, at.Levels[level])
		end
		put(bar.Root, at.Bar)
		put(ready, at.Ready)
		for index, row in rows do
			put(row.Row, at.Rows[index])
			put(row.Face, at.Row.Picture)
			put(row.Name, at.Row.Name)
			put(row.Text, at.Row.Text)
			put(row.Less.Root, at.Row.Less)
			put(row.Number, at.Row.Number)
			put(row.More.Root, at.Row.More)
		end
		put(count, at.Count)
		put(lead.Root, at.Lead)
		put(send.Root, at.Send)
		put(time.Root, at.Time)
		show()
	end

	function view.Open(open: boolean)
		shade.Visible = open
		if open then
			Kit.Bump(panel, 0.05)
		end
	end

	function view.SetSub(text: string, bad: boolean)
		sub.Text = text
		sub.TextColor3 = if bad then Theme.Berry else Theme.InkSoft
	end

	function view.SetPlan(now: Plan)
		plan = now
		show()
	end

	-- The meshes came: draw the faces anew
	function view.Redraw()
		show()
	end

	-- Where a gamepad starts.
	function view.First(): GuiObject
		return lead.Root
	end

	return view
end

return PartyView
