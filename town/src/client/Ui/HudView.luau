--!strict
-- The picture of the HUD during play. HudController feeds it; it knows nothing about the town's state.
local BookView = require(script.Parent.BookView)
local Kit = require(script.Parent.Kit)
local Icons = require(script.Parent.Icons)
local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)

export type Tone = "Info" | "Good" | "Bad"

-- Something worth stopping for. With a picture the text stands beside it, otherwise in the middle.
export type Moment = {
	Over: string,
	Title: string,
	Sub: string,
	Seconds: number,
	Color: Color3,
	Confetti: boolean,
	Icon: string?,
	Person: { Coat: Color3, Hat: string }?,
}

export type Actions = {
	Build: () -> (),
	Inside: () -> (),
	Book: () -> (),
	Settings: () -> (),
	Battle: () -> (),
	Request: () -> (), -- a tap on what the people ask for
}

local ORDER = { "Water", "Food", "Wood", "Ore" }
local SLOT = 34 -- height of a toast
local TONES: { [Tone]: { Back: Color3, Text: Color3 } } = {
	Info = { Back = Theme.Paper, Text = Theme.Ink },
	Good = { Back = Theme.Leaf, Text = Theme.OnColor },
	Bad = { Back = Theme.Berry, Text = Theme.OnColor },
}

local HudView = {}
HudView.Order = ORDER

function HudView.new(root: Frame, actions: Actions)
	local layout: Layout.Hud? = nil
	local building: Layout.Build? = nil -- set while the player is building
	local fighting = false
	local canBattle = false
	local view = {}

	-- Town: people and tier
	local town = Kit.Panel({ Name = "Town", Parent = root })
	Kit.Icon("Person", {
		Position = UDim2.new(0, 8, 0.5, -14),
		Size = UDim2.fromOffset(26, 28),
		ClipsDescendants = true,
		Parent = town,
	})
	local people = Kit.Label({
		Name = "People",
		Heading = true,
		TextSize = 18,
		Position = UDim2.fromOffset(40, 4),
		Size = UDim2.new(1, -42, 0, 20),
		Parent = town,
	})
	local tier = Kit.Label({
		Name = "Tier",
		TextSize = 12,
		TextColor3 = Theme.InkSoft,
		Position = UDim2.fromOffset(40, 24),
		Size = UDim2.new(1, -42, 0, 14),
		Parent = town,
	})

	-- Mood
	local mood = Kit.Panel({ Name = "Mood", Parent = root })
	local face = Kit.Icon("Fine", {
		Name = "Face",
		Position = UDim2.new(0, 7, 0.5, -14),
		Size = UDim2.fromOffset(28, 28),
		Parent = mood,
	})
	local moodBar = Kit.Bar({
		Name = "Bar",
		Position = UDim2.new(0, 41, 0.5, -5),
		Size = UDim2.new(1, -50, 0, 10),
		Parent = mood,
	}, Theme.Leaf)

	-- Resources
	local chips: { [string]: any } = {}
	for _, id in ORDER do
		local color = (Theme :: any)[id]
		local holder = Kit.Box({ Name = id, Parent = root })
		local card = Kit.Panel({ Name = "Card", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = holder })
		Kit.Icon(id, { Position = UDim2.fromOffset(6, 7), Size = UDim2.fromOffset(22, 22), Parent = card })
		local amount = Kit.Label({
			Name = "Amount",
			Heading = true,
			TextSize = 17,
			Position = UDim2.fromOffset(32, 5),
			Size = UDim2.new(1, -34, 0, 25),
			Parent = card,
		})
		local bar = Kit.Bar({
			Name = "Bar",
			Position = UDim2.new(0, 7, 1, -11),
			Size = UDim2.new(1, -14, 0, 5),
			Parent = card,
		}, color)
		-- What is being made right now hangs below like a tag.
		local tag = Kit.new("Frame", {
			Name = "Rate",
			BackgroundColor3 = Theme.Leaf,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, -4),
			Size = UDim2.fromOffset(54, Layout.Rate + 4),
			Visible = false,
			Parent = holder,
		})
		Kit.Corner(tag, 8)
		local rate = Kit.Label({
			Name = "Text",
			TextSize = 12,
			TextColor3 = Theme.OnColor,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(0, 4),
			Size = UDim2.new(1, 0, 1, -4),
			Parent = tag,
		})
		chips[id] = { Holder = holder, Card = card, Amount = amount, Bar = bar, Tag = tag, Rate = rate, Color = color }
	end

	-- The book key, with a dot when something new came in, and the settings
	local book =
		Kit.Key({ Name = "Book", Icon = "Book", IconSize = 26, Color = Theme.Honey, Parent = root }, actions.Book)
	local dot = BookView.Dot(book.Root)
	local settings = Kit.Key(
		{ Name = "Settings", Icon = "Gear", IconSize = 26, Color = Theme.Stone, Parent = root },
		actions.Settings
	)

	-- The town talks
	local request = Kit.Box({ Name = "Request", Visible = false, Parent = root })
	local tail = Kit.new("Frame", {
		Name = "Tail",
		BackgroundColor3 = Theme.Paper,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = 45,
		Size = UDim2.fromOffset(18, 18),
		Parent = request,
	})
	Kit.Stroke(tail)
	local bubble =
		Kit.Panel({ Name = "Bubble", Size = UDim2.fromScale(1, 1), Radius = 18, ZIndex = 2, Parent = request })
	Kit.Icon("People", {
		Position = UDim2.new(0, 10, 0.5, -21),
		Size = UDim2.fromOffset(38, 38),
		Parent = bubble,
	})
	local words = Kit.Label({
		Name = "Words",
		TextSize = 15,
		TextWrapped = true,
		Position = UDim2.fromOffset(56, 5),
		Size = UDim2.new(1, -66, 1, -20),
		Parent = bubble,
	})
	local progress = Kit.Bar({
		Name = "Progress",
		Position = UDim2.new(0, 56, 1, -14),
		Size = UDim2.new(1, -70, 0, 7),
		Parent = bubble,
	}, Theme.Persimmon)
	local count = Kit.Label({
		Name = "Count",
		Heading = true,
		TextSize = 13,
		TextColor3 = Theme.Persimmon:Lerp(Theme.Ink, 0.25),
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.new(1, -72, 1, -18),
		Size = UDim2.fromOffset(60, 15),
		Visible = false,
		Parent = bubble,
	})
	local answer: TextButton = Kit.new("TextButton", {
		Name = "Answer",
		Text = "",
		BackgroundTransparency = 1,
		Selectable = false,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
		Visible = false,
		Parent = bubble,
	})
	answer.Activated:Connect(function()
		actions.Request()
	end)

	-- Notices: one warning, and toasts under it
	local notices = Kit.Box({ Name = "Notices", Parent = root })
	local function notice(text: string, tone: Tone, icon: string, color: Color3?): Frame
		local colors = TONES[tone]
		local back = color or colors.Back
		local onColor = tone ~= "Info" or color ~= nil
		local panel = Kit.Panel({
			Name = "Notice",
			BackgroundColor3 = back,
			Edge = if onColor then back:Lerp(Color3.new(0.2, 0.08, 0), 0.3) else Theme.PaperEdge,
			Radius = 12,
			Size = UDim2.new(1, 0, 0, SLOT),
			Parent = notices,
		})
		local round = Kit.new("Frame", {
			BackgroundColor3 = if onColor then back:Lerp(Color3.new(0.2, 0.08, 0), 0.3) else Theme.Honey,
			Position = UDim2.fromOffset(6, 6),
			Size = UDim2.fromOffset(22, 22),
			Parent = panel,
		})
		Kit.Corner(round, 11)
		Kit.Icon(icon, { Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(14, 14), Parent = round })
		Kit.Label({
			Name = "Text",
			Text = text,
			TextSize = 13,
			TextWrapped = true,
			TextColor3 = if onColor then Theme.OnColor else colors.Text,
			Position = UDim2.fromOffset(35, 0),
			Size = UDim2.new(1, -43, 1, 0),
			Parent = panel,
		})
		return panel
	end
	local warning: Frame? = nil
	local warningText = ""
	local toasts: { Frame } = {}
	local function arrange()
		local from = if warning then 1 else 0
		for index, toast in toasts do
			Kit.Tween(toast, 0.2, { Position = UDim2.fromOffset(0, (from + index - 1) * (SLOT + 6)) })
		end
	end
	local function dropToast(toast: Frame)
		local index = table.find(toasts, toast)
		if index then
			table.remove(toasts, index)
			toast:Destroy()
			arrange()
		end
	end

	-- Big moments. A tap sends one away early.
	local banner = Kit.Box({ Name = "Banner", Visible = false, ZIndex = 6, Parent = root })
	local ribbon = Kit.Panel({
		Name = "Ribbon",
		Edge = Theme.OnColor,
		Radius = 22,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = banner,
	})
	local bannerScale = Kit.new("UIScale", { Parent = ribbon })
	local portrait = Kit.new("Frame", {
		Name = "Portrait",
		BackgroundColor3 = Color3.fromRGB(255, 226, 160),
		AnchorPoint = Vector2.new(0, 0.5),
		Parent = ribbon,
	})
	Kit.Corner(portrait, 16)
	local portraitIcon = Kit.Box({
		Name = "Icon",
		Position = UDim2.fromScale(0.12, 0.12),
		Size = UDim2.fromScale(0.76, 0.76),
		Parent = portrait,
	})
	local bannerTop = Kit.Label({
		Name = "Over",
		TextSize = 13,
		TextColor3 = Color3.fromRGB(255, 232, 186),
		Parent = ribbon,
	})
	local bannerTitle = Kit.Label({ Name = "Title", Heading = true, TextColor3 = Theme.OnColor, Parent = ribbon })
	local bannerSub = Kit.Label({
		Name = "Sub",
		TextColor3 = Theme.OnColor,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = ribbon,
	})
	local dismissed = false
	local dismiss: TextButton = Kit.new("TextButton", {
		Name = "Dismiss",
		Text = "",
		BackgroundTransparency = 1,
		Selectable = false,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
		Parent = ribbon,
	})
	dismiss.Activated:Connect(function()
		dismissed = true
	end)
	local celebrating = false

	local build = Kit.Key({
		Name = "Build",
		Icon = "Hammer",
		IconSize = 34,
		Text = "Build",
		TextSize = 18,
		Stack = true,
		Radius = 22,
		Parent = root,
	}, actions.Build)
	local wideBuild = Kit.Key({
		Name = "BuildWide",
		Icon = "Hammer",
		IconSize = 32,
		Text = "Build",
		TextSize = 24,
		Radius = 18,
		Parent = root,
	}, actions.Build)
	if wideBuild.Label then
		wideBuild.Label.Size = UDim2.new(1, -90, 1, 0) -- room for the key name
	end
	local function keyHint(parent: GuiObject): TextLabel
		local label = Kit.Label({
			Name = "Hint",
			Heading = true,
			TextSize = 14,
			TextColor3 = Theme.Persimmon,
			BackgroundColor3 = Theme.OnColor,
			BackgroundTransparency = 0,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, -2),
			Size = UDim2.fromOffset(26, 26),
			ZIndex = 4,
			Parent = parent,
		})
		Kit.Corner(label, 8)
		return label
	end
	local hint = keyHint(wideBuild.Root)

	-- Into the rooms in the chest
	local inside = Kit.Key({
		Name = "Inside",
		Icon = "Chest",
		IconSize = 34,
		Text = "Inside",
		TextSize = 18,
		Stack = true,
		Radius = 22,
		Color = Theme.Honey,
		Parent = root,
	}, actions.Inside)
	local wideInside = Kit.Key({
		Name = "InsideWide",
		Icon = "Chest",
		IconSize = 32,
		Text = "Inside",
		TextSize = 24,
		Radius = 18,
		Color = Theme.Honey,
		Parent = root,
	}, actions.Inside)
	if wideInside.Label then
		wideInside.Label.Size = UDim2.new(1, -90, 1, 0)
	end
	local insideHint = keyHint(wideInside.Root)
	insideHint.Text = "I"

	-- The way to the fighting mode: a colour of its own and its own corner.
	local battle = Kit.Key({
		Name = "Battle",
		Icon = "Swords",
		IconSize = 30,
		Text = "Battle",
		TextSize = 14,
		Stack = true,
		Radius = 18,
		Color = Theme.Plum,
		Parent = root,
	}, actions.Battle)
	local wideBattle = Kit.Key({
		Name = "BattleWide",
		Icon = "Swords",
		IconSize = 28,
		Text = "Battle",
		TextSize = 18,
		Radius = 16,
		Color = Theme.Plum,
		Parent = root,
	}, actions.Battle)

	local hasRequest, wide, stackedBattle = false, false, false
	local function refresh()
		local playing = building == nil and not fighting
		town.Visible = playing
		mood.Visible = playing
		book.Root.Visible = playing
		settings.Root.Visible = playing
		battle.Root.Visible = playing and canBattle and stackedBattle
		wideBattle.Root.Visible = playing and canBattle and not stackedBattle
		build.Root.Visible = playing and not wide
		wideBuild.Root.Visible = playing and wide
		inside.Root.Visible = playing and not wide
		wideInside.Root.Visible = playing and wide
		request.Visible = playing and hasRequest and not celebrating
		notices.Visible = not celebrating or fighting -- messages from the server still show during a fight
		banner.Visible = celebrating and not fighting
		if layout == nil then
			return
		end
		local resources = if building then building.Resources else layout.Resources
		for index, id in ORDER do
			Layout.Place(chips[id].Holder, resources[index])
			chips[id].Holder.Visible = not fighting
		end
		Layout.Place(notices, if building then building.Notices else layout.Notices)
		local bannerAt = layout.Banner
		if building then
			bannerAt = { X = building.Notices.X, Y = building.Notices.Y, W = building.Notices.W, H = bannerAt.H }
		end
		Layout.Place(banner, bannerAt)
	end

	function view.Apply(newLayout: Layout.Hud, touch: boolean, key: string)
		layout = newLayout
		wide = not touch
		Layout.Place(town, newLayout.Town)
		Layout.Place(mood, newLayout.Mood)
		Layout.Place(book.Root, newLayout.Book)
		Layout.Place(settings.Root, newLayout.Settings)
		stackedBattle = newLayout.Battle.H > 50 and touch
		Layout.Place(battle.Root, newLayout.Battle)
		Layout.Place(wideBattle.Root, newLayout.Battle)
		Layout.Place(request, newLayout.Request)
		Layout.Place(build.Root, newLayout.Build)
		Layout.Place(wideBuild.Root, newLayout.Build)
		Layout.Place(inside.Root, newLayout.Inside)
		Layout.Place(wideInside.Root, newLayout.Inside)
		tail.Position = if newLayout.Tail == "Down" then UDim2.new(0.5, 0, 1, -2) else UDim2.new(1, -2, 0.5, 0)
		words.TextSize = if newLayout.Tail == "Down" then 15 else 14
		hint.Text = key
		insideHint.Visible = key == "B" -- a gamepad has no key for it
		refresh()
	end

	-- The build screen's layout while building, nil in normal play.
	function view.SetBuilding(newLayout: Layout.Build?)
		building = newLayout
		refresh()
	end

	-- On Battle Isle only messages stay on screen.
	function view.SetFighting(on: boolean)
		fighting = on
		refresh()
	end

	-- Shows the Battle key; there may be no fighting mode at all.
	function view.SetCanBattle(on: boolean)
		canBattle = on
		refresh()
	end

	function view.SetPeople(living: number, homes: number, tierName: string)
		local text = `{living}/{homes}`
		if people.Text ~= text and people.Text ~= "" then
			Kit.Bump(town)
		end
		people.Text = text
		people.TextColor3 = if living >= homes then Theme.Persimmon else Theme.Ink
		tier.Text = if homes == 0 then "No homes" elseif living >= homes then "Full up!" else tierName
	end

	function view.SetMood(value: number)
		Icons.Draw(face, if value >= 0.6 then "Happy" elseif value >= 0.3 then "Fine" else "Sad")
		moodBar.Set(value, if value >= 0.6 then Theme.Leaf elseif value >= 0.3 then Theme.Honey else Theme.Berry)
	end

	-- `rate` is what is coming in per second, or nil when nothing worth showing is.
	function view.SetResource(id: string, amount: number, capacity: number, rate: number?, low: boolean)
		local chip = chips[id]
		chip.Amount.Text = tostring(math.floor(amount))
		chip.Amount.TextColor3 = if low then Theme.Berry else Theme.Ink
		chip.Bar.Set(if capacity > 0 then amount / capacity else 0, if low then Theme.Berry else chip.Color)
		local full = capacity > 0 and amount >= capacity - 0.5
		if rate and not full then
			chip.Rate.Text = string.format("+%.1f/s", rate)
			chip.Tag.BackgroundColor3 = Theme.Leaf
		elseif full then
			chip.Rate.Text = "Full"
			chip.Tag.BackgroundColor3 = Theme.Stone:Lerp(Theme.Ink, 0.3)
		end
		chip.Tag.Visible = rate ~= nil or full
	end

	-- `counted` says it in numbers, "5 of 9"; `answerable` ones can be tapped to go and do it.
	function view.SetRequest(text: string?, share: number, done: boolean, counted: string?, answerable: boolean?)
		answer.Visible = answerable == true
		count.Visible = counted ~= nil
		count.Text = counted or ""
		progress.Root.Size = UDim2.new(1, if counted then -128 else -70, 0, 7)
		hasRequest = text ~= nil
		if text then
			if words.Text ~= text then
				Kit.Bump(request, 0.06)
			end
			words.Text = text
			bubble.BackgroundColor3 = if done then Color3.fromRGB(226, 240, 200) else Theme.Paper
			tail.BackgroundColor3 = bubble.BackgroundColor3
			progress.Set(share, if done then Theme.Leaf else Theme.Persimmon)
		end
		refresh()
	end

	function view.SetWarning(text: string?, icon: string, color: Color3)
		if (text or "") == warningText then
			return
		end
		warningText = text or ""
		if warning then
			warning:Destroy()
			warning = nil
		end
		if text then
			local panel = notice(text, "Bad", icon, color)
			panel.Name = "Warning"
			warning = panel
			Kit.Bump(panel, 0.08)
			-- Room for one toast below a warning.
			while #toasts > 1 do
				dropToast(toasts[1])
			end
		end
		arrange()
	end

	function view.Toast(text: string, tone: Tone, seconds: number)
		local most = if warning then 1 else 2
		while #toasts >= most do
			dropToast(toasts[1])
		end
		local toast = notice(text, tone, if tone == "Bad" then "Alert" else "Check", nil)
		toast.Position = UDim2.fromOffset(0, ((if warning then 1 else 0) + #toasts) * (SLOT + 6))
		table.insert(toasts, toast)
		Kit.Bump(toast, 0.08)
		task.delay(seconds, dropToast, toast)
	end

	-- Paper confetti from both ends of the ribbon.
	local function confetti(amount: number)
		local colors = { Theme.Honey, Theme.Leaf, Theme.Sky, Theme.OnColor, Theme.Berry }
		for index = 1, amount do
			local left = index % 2 == 0
			local scrap = Kit.new("Frame", {
				BackgroundColor3 = colors[index % #colors + 1],
				Size = UDim2.fromOffset(math.random(6, 11), math.random(8, 14)),
				Position = UDim2.fromScale(if left then 0.05 else 0.95, 0.5),
				Rotation = math.random(0, 360),
				Parent = banner,
			})
			local out = math.random(-60, 420) / 1000
			local x = if left then 0.05 + out else 0.95 - out
			local up = Kit.Tween(scrap, 0.4, {
				Position = UDim2.new(x, 0, 0.5, -math.random(50, 120)),
				Rotation = math.random(-360, 360),
			})
			up.Completed:Once(function()
				local down = Kit.Tween(scrap, math.random(12, 20) / 10, {
					Position = UDim2.new(x, math.random(-30, 30), 0.5, math.random(120, 240)),
					Rotation = math.random(-500, 500),
					BackgroundTransparency = 1,
				}, Enum.EasingStyle.Sine)
				down.Completed:Once(function()
					scrap:Destroy()
				end)
			end)
		end
	end

	local function dress(moment: Moment)
		local size = banner.Size
		local width, height = size.X.Offset, size.Y.Offset
		local pictured = moment.Icon ~= nil or moment.Person ~= nil
		local left, align = 12, Enum.TextXAlignment.Center
		if pictured then
			local side = if width < 320 then 48 else 64
			portrait.Size = UDim2.fromOffset(side, side)
			portrait.Position = UDim2.new(0, 12, 0.5, 0)
			left, align = 12 + side + 11, Enum.TextXAlignment.Left
			if moment.Person then
				Icons.DrawPerson(portraitIcon, moment.Person.Coat, moment.Person.Hat)
			elseif moment.Icon then
				Icons.Draw(portraitIcon, moment.Icon)
			end
		end
		portrait.Visible = pictured
		local room = width - left - 12
		local titleSize =
			math.clamp(math.floor(room / (math.max(1, #moment.Title) * 0.58)), 12, if pictured then 26 else 34)
		local titleHeight = titleSize + 4
		local subSize = if room < 200 then 12 else 14
		local lines = math.clamp(math.ceil(#moment.Sub * subSize * 0.54 / room), 1, 3)
		local top = math.max(5, (height - 16 - titleHeight - lines * subSize * 1.25) / 2)
		for label, place in
			{
				[bannerTop] = { top, 16 },
				[bannerTitle] = { top + 16, titleHeight },
				[bannerSub] = { top + 17 + titleHeight, height - top - 19 - titleHeight },
			} :: { [TextLabel]: { number } }
		do
			label.TextXAlignment = align
			label.Position = UDim2.fromOffset(left, place[1])
			label.Size = UDim2.new(1, -left - 12, 0, place[2])
		end
		bannerTitle.TextSize, bannerSub.TextSize = titleSize, subSize
		bannerTop.Text, bannerTitle.Text, bannerSub.Text = moment.Over, moment.Title, moment.Sub
		ribbon.BackgroundColor3 = moment.Color
	end

	-- Yields until the moment has passed.
	function view.Celebrate(moment: Moment, still: boolean)
		dismissed = false
		celebrating = true
		refresh()
		dress(moment)
		bannerScale.Scale = if still then 1 else 0.4
		if not still then
			if moment.Confetti then
				confetti(36)
			end
			Kit.Tween(bannerScale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		local over = os.clock() + moment.Seconds
		while os.clock() < over and not dismissed and not fighting do
			task.wait(0.1)
		end
		celebrating = false
		refresh()
	end

	function view.SetDot(visible: boolean)
		dot.Visible = visible
	end

	function view.PulseBuild(on: boolean)
		if on then
			Kit.Bump(if wide then wideBuild.Root else build.Root, 0.1)
		end
	end

	function view.PulseInside()
		Kit.Bump(if wide then wideInside.Root else inside.Root, 0.14)
	end

	return view
end

return HudView
