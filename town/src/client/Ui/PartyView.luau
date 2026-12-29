--!strict
-- The sheet where a party for the mine is put together: who leads, how deep, who goes along, and whether the player leads them
-- or sends them. It shows what it is told and reports taps; PartyController knows the town.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GearConfig = require(Shared.Config.GearConfig)

local GearArt = require(script.Parent.GearArt)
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
	Floor: number?, -- the one chosen or offered in the endless depths; nil while nobody has been there
	Kinds: { KindRow },
	Count: string,
	Ready: number, -- 1 is ready
	ReadyText: string,
	Time: string,
	CanGo: boolean,
	CanSend: boolean, -- without the player
}
-- The page with the gear, for the hero of the plan
export type Wardrobe = {
	Grades: { [string]: number }, -- by piece; one that is not found yet is missing
	Worn: { [string]: boolean }, -- by the hero
	Piece: string, -- the one that is told about
	Name: string,
	Words: string,
	Text: string,
	Note: string,
	Key: string,
	CanWear: boolean,
}
export type Actions = {
	Gear: () -> (), -- to the gear, and back
	Piece: (id: string) -> (),
	Wear: (id: string) -> (),
	Close: () -> (),
	Hero: (id: string) -> (),
	Level: (level: number) -> (),
	Floor: () -> (), -- the endless depths, or the next floor to start on there
	People: (kind: string, change: number) -> (),
	Lead: () -> (),
	Send: () -> (),
	Time: () -> (), -- the next one
}

local CENTER = Enum.TextXAlignment.Center
local NUMERALS = { "I", "II", "III", "IV", "V" }
local WORN = Theme.Well:Lerp(Theme.Honey, 0.55)

local PartyView = {}

function PartyView.new(root: Frame, heroes: { string }, levels: number, kinds: { string }, actions: Actions)
	local view = {}
	local sheet: PartyLayout.Sheet? = nil
	local plan: Plan? = nil
	local gear: Wardrobe? = nil -- while its page is open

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
	local panel = Kit.Panel({ Name = "Panel", Carved = true, Active = true, Parent = shade })
	local title =
		Kit.Label({ Name = "Title", Heading = "Title", TextSize = 26, Text = "Into the mine", Parent = panel })
	local sub = Kit.Label({
		Name = "Sub",
		TextSize = 14,
		TextColor3 = Theme.TextSoft,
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

	local toGear = Kit.Key({
		Name = "Gear",
		Icon = "Swords",
		IconSize = 18,
		Text = "Gear",
		TextSize = 13,
		Stack = true,
		Color = Theme.Leaf,
		Parent = panel,
	}, actions.Gear)

	local cards = {}
	for _, id in heroes do
		local key: TextButton = Kit.new("TextButton", {
			Name = "Hero" .. id,
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = Theme.Well,
			Parent = panel,
		})
		Kit.Corner(key)
		local face = Kit.new("Frame", { Name = "Picture", ClipsDescendants = true, Parent = key })
		Kit.Corner(face)
		local night = Kit.new("Frame", {
			Name = "Night",
			BackgroundColor3 = Theme.Shade,
			BackgroundTransparency = 0.4,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 20,
			Parent = face,
		})
		Kit.Corner(night)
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
			Id = id,
			Key = key,
			Face = face,
			Night = night,
			Ring = Kit.Stroke(key, Theme.Persimmon, 3),
			Name = Kit.Label({ Name = "Name", Heading = true, TextSize = 14, TextXAlignment = CENTER, Parent = key }),
			Job = Kit.Label({
				Name = "Job",
				TextSize = 12,
				TextColor3 = Theme.TextSoft,
				TextXAlignment = CENTER,
				Parent = key,
			}),
		})
	end
	-- What is on the first page only
	local home = Kit.Box({ Name = "Party", Size = UDim2.fromScale(1, 1), Parent = panel })
	local heroText = Kit.Label({
		Name = "HeroText",
		TextSize = 14,
		TextWrapped = true,
		TextColor3 = Theme.TextSoft,
		Parent = home,
	})

	local depths: { Kit.Key } = {}
	for level = 1, levels do
		depths[level] = Kit.Key({
			Name = `Level{level}`,
			Text = tostring(level),
			TextSize = 19,
			Color = Theme.Stone,
			Radius = 11,
			Parent = home,
		}, function()
			actions.Level(level)
		end)
	end
	local floorKey = Kit.Key({
		Name = "Floor",
		Text = "",
		TextSize = 17,
		Color = Theme.Stone,
		Radius = 11,
		Parent = home,
	}, actions.Floor)
	local bar = Kit.Bar({ Name = "Bar", BackgroundColor3 = Theme.Edge, Parent = home }, Theme.Leaf)
	local ready = Kit.Label({
		Name = "Ready",
		TextSize = 13,
		TextWrapped = true,
		TextColor3 = Theme.TextSoft,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = home,
	})

	local rows = {}
	for _, id in kinds do
		local row = Kit.new("Frame", { Name = "Row" .. id, BackgroundColor3 = Theme.Well, Parent = home })
		Kit.Corner(row)
		local face = Kit.new("Frame", { Name = "Picture", ClipsDescendants = true, Parent = row })
		Kit.Corner(face)
		table.insert(rows, {
			Row = row,
			Face = face,
			Name = Kit.Label({ Name = "Name", Heading = true, TextSize = 16, Parent = row }),
			Text = Kit.Label({ Name = "Text", TextSize = 12, TextColor3 = Theme.TextSoft, Parent = row }),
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
	local count = Kit.Label({ Name = "Count", TextSize = 13, TextColor3 = Theme.TextSoft, Parent = home })

	local lead = Kit.Key(
		{ Name = "Lead", Text = "Lead them", TextSize = 17, Color = Theme.Persimmon, Parent = home },
		function()
			if plan and plan.CanGo then
				actions.Lead()
			end
		end
	)
	local send = Kit.Key(
		{ Name = "Send", Text = "Send them", TextSize = 17, Color = Theme.Leaf, Parent = home },
		function()
			if plan and plan.CanGo and plan.CanSend then
				actions.Send()
			end
		end
	)
	local time = Kit.Key({ Name = "Time", Text = "", TextSize = 15, Color = Theme.Stone, Parent = home }, actions.Time)

	-- The other page: what there is to wear
	local wardrobe = Kit.Box({ Name = "Wardrobe", Size = UDim2.fromScale(1, 1), Visible = false, Parent = panel })
	local spots: { [string]: any } = {}
	for id, piece in GearConfig.Pieces do
		local key: TextButton = Kit.new("TextButton", {
			Name = id,
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = Theme.Well,
			Parent = wardrobe,
		})
		Kit.Corner(key)
		key.Activated:Connect(function()
			actions.Piece(id)
		end)
		spots[id] = {
			Key = key,
			Level = piece.Level,
			Slot = table.find(GearConfig.Slots, piece.Slot) :: number,
			Drawn = nil :: boolean?,
			Box = Kit.Box({
				Name = "Picture",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 9, 0.5, 0),
				Parent = key,
			}),
			Ring = Kit.Stroke(key, Theme.Persimmon, 3),
			Grade = Kit.Label({
				Name = "Grade",
				Heading = true,
				TextSize = 12,
				Position = UDim2.fromOffset(4, 1),
				Size = UDim2.fromOffset(16, 14),
				Parent = key,
			}),
		}
	end
	local detail = Kit.new("Frame", { Name = "Detail", BackgroundColor3 = Theme.Well, Parent = wardrobe })
	Kit.Corner(detail)
	local function line(name: string, y: number, height: number, props: { [string]: any }): TextLabel
		props.Name = name
		props.Position = UDim2.fromOffset(10, y)
		props.Size = UDim2.new(1, if y > 60 then -124 else -20, 0, height)
		props.Parent = detail
		return Kit.Label(props)
	end
	local pieceName = line("PieceName", 5, 20, { Heading = true, TextSize = 17 })
	local pieceWords = line("PieceWords", 25, 18, { TextSize = 14 })
	local pieceText = line("PieceText", 43, 17, { TextSize = 13, TextColor3 = Theme.TextSoft })
	local pieceNote = line("PieceNote", 62, 46, {
		TextSize = 13,
		TextColor3 = Theme.TextSoft,
		TextWrapped = true,
	})
	local wear = Kit.Key(
		{ Name = "Wear", Text = "Put on", TextSize = 16, Color = Theme.Leaf, Parent = detail },
		function()
			local now = gear
			if now and now.CanWear then
				actions.Wear(now.Piece)
			end
		end
	)

	local function showGear(now: Wardrobe)
		for id, spot in spots do
			local grade = now.Grades[id]
			local known = grade ~= nil
			if spot.Drawn ~= known then
				spot.Drawn = known
				spot.Box:ClearAllChildren()
				GearArt.Draw(spot.Box, id, known)
			end
			spot.Grade.Text = if grade then NUMERALS[grade] else ""
			spot.Ring.Enabled = id == now.Piece
			spot.Key.BackgroundColor3 = if now.Worn[id] then WORN else Theme.Well
		end
		pieceName.Text, pieceWords.Text, pieceText.Text = now.Name, now.Words, now.Text
		pieceNote.Text = now.Note
		wear.Root.Visible = now.Key ~= ""
		wear.SetText(now.Key)
		wear.SetEnabled(now.CanWear)
	end

	local function show()
		local at, now = sheet, plan
		if at == nil or now == nil then
			return
		end
		for index, card in cards do
			local hero = now.Heroes[index]
			card.Ring.Enabled = hero.Id == now.Hero
			card.Key.BackgroundColor3 = if hero.Id == now.Hero then Theme.Slate else Theme.Well
			card.Night.Visible = hero.Locked
			card.Name.Text = hero.Name
			card.Job.Text = hero.Job
			PartyArt.Hero(card.Face, hero.Id)
		end
		if gear then
			showGear(gear)
			return
		end
		heroText.Text = now.HeroText
		for level, key in depths do
			-- One that is shut still says why when it is pressed
			key.SetColor(
				if level > now.Deepest then Theme.Idle elseif level == now.Level then Theme.Persimmon else Theme.Stone
			)
		end
		local floor = now.Floor
		floorKey.SetText(`{floor or levels + 1}+`)
		floorKey.SetEnabled(floor ~= nil)
		floorKey.SetColor(if floor == now.Level then Theme.Persimmon else Theme.Stone)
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
		send.SetEnabled(now.CanGo and now.CanSend)
		time.SetText(now.Time)
	end

	-- Shows it at this place, or not at all
	local function put(thing: GuiObject, where: Layout.Rect?)
		thing.Visible = where ~= nil
		if where then
			Layout.Place(thing, where)
		end
	end

	local function putHeroes()
		local at = sheet
		if at == nil then
			return
		end
		local dressing = gear ~= nil
		for index, card in cards do
			put(card.Key, if dressing then at.GearHeroes[index] else at.Heroes[index])
			put(card.Face, if dressing then at.GearFace else at.Face)
			put(card.Name, if dressing then at.GearHeroName else at.HeroName)
			put(card.Job, if dressing then nil else at.HeroJob)
		end
	end

	function view.Apply(width: number, height: number)
		local at = PartyLayout.Sheet(width, height, #heroes, levels, #kinds, #GearConfig.Slots)
		sheet = at
		put(panel, at.Panel)
		put(title, at.Title)
		put(sub, at.Sub)
		put(close.Root, at.Close)
		put(toGear.Root, at.Gear)
		putHeroes()
		for _, spot in spots do
			local where = at.Pieces[spot.Slot][spot.Level]
			put(spot.Key, where)
			local size = math.min(where.W - 24, where.H - 8) -- beside the grade
			spot.Box.Size = UDim2.fromOffset(size, size)
		end
		put(detail, at.Detail)
		put(wear.Root, at.Wear)
		put(heroText, at.HeroText)
		for level, key in depths do
			put(key.Root, at.Levels[level])
		end
		put(floorKey.Root, at.Levels[levels + 1])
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
		sub.TextColor3 = if bad then Theme.Bad else Theme.TextSoft
	end

	function view.SetPlan(now: Plan)
		plan = now
		show()
	end

	-- The page with the gear, or nil for the party.
	function view.SetGear(now: Wardrobe?)
		local turned = (gear ~= nil) ~= (now ~= nil)
		gear = now
		if turned then
			home.Visible, wardrobe.Visible = now == nil, now ~= nil
			title.Text = if now then "Gear" else "Into the mine"
			toGear.SetText(if now then "Party" else "Gear")
			putHeroes()
		end
		if now then
			show()
		end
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
