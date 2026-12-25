--!strict
-- The picture of the screen during play: people, goods, the request, one warning, and the keys that lead into
-- everything else. HudController feeds it; it knows nothing about the kingdom's state.
local BookView = require(script.Parent.BookView)
local CityLayout = require(script.Parent.CityLayout)
local CityWords = require(script.Parent.CityWords)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local MomentView = require(script.Parent.MomentView)
local Pieces = require(script.Parent.Pieces)
local Theme = require(script.Parent.Theme)

export type Tone = "Info" | "Good" | "Bad"

export type Actions = {
	Inside: () -> (), -- into the caves
	Outside: () -> (), -- to the shoulders and the rest
	Book: () -> (),
	Settings: () -> (),
	People: () -> (),
	Goods: () -> (),
	Castle: () -> (),
	Request: () -> (), -- "Show me"
	Path: () -> (), -- everything that opens on the way
	Warning: () -> (),
}

-- What HudController.AddButton gives back.
export type Slot = {
	SetVisible: (visible: boolean) -> (),
	SetText: (text: string) -> (),
	SetDot: (visible: boolean) -> (), -- something new waits behind it
	SetColor: (color: Color3) -> (),
	Pulse: () -> (),
}

local SLOT = 34 -- height of a toast
local TONES: { [string]: { Back: Color3, Text: Color3, Icon: string } } = {
	Info = { Back = Theme.Paper, Text = Theme.Ink, Icon = "Check" },
	Good = { Back = Theme.Leaf, Text = Theme.OnColor, Icon = "Check" },
	Bad = { Back = Theme.Berry, Text = Theme.OnColor, Icon = "Alert" },
}

local CityHud = {}

function CityHud.new(root: Frame, actions: Actions)
	local view = {}
	local layout: CityLayout.Hud? = nil
	local building: CityLayout.Build? = nil -- set while the player is building
	local fighting, wide, celebrating = false, false, false
	local hasRequest, hasCastle = false, false

	-- People: how many, for how many beds, how happy
	local people = Kit.Panel({ Name = "People", Parent = root })
	local face = Kit.Icon("Fine", {
		Name = "Face",
		Position = UDim2.new(0, 7, 0.5, -15),
		Size = UDim2.fromOffset(30, 30),
		Parent = people,
	})
	local count = Kit.Label({
		Name = "Count",
		Heading = true,
		TextSize = 18,
		Position = UDim2.fromOffset(44, 4),
		Size = UDim2.new(1, -46, 0, 20),
		Parent = people,
	})
	local tier = Kit.Label({
		Name = "Tier",
		TextSize = 12,
		TextColor3 = Theme.InkSoft,
		Position = UDim2.fromOffset(44, 24),
		Size = UDim2.new(1, -46, 0, 14),
		Parent = people,
	})
	Pieces.Touch(people, "Open", actions.People)

	local goods = Pieces.GoodsBar(root, actions.Goods)

	local castle =
		Kit.Key({ Name = "Castle", Icon = "Castle", IconSize = 28, Color = Theme.Sky, Parent = root }, actions.Castle)
	local rank = Kit.Label({
		Name = "Rank",
		Heading = true,
		TextSize = 12,
		TextColor3 = Theme.Ink,
		BackgroundColor3 = Theme.Honey,
		BackgroundTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(1, -13, 0, -4),
		Size = UDim2.fromOffset(18, 18),
		ZIndex = 6,
		Parent = castle.Root,
	})
	Kit.Corner(rank, 9)
	local book =
		Kit.Key({ Name = "Book", Icon = "Book", IconSize = 26, Color = Theme.Honey, Parent = root }, actions.Book)
	local dot = BookView.Dot(book.Root)
	local settings = Kit.Key(
		{ Name = "Settings", Icon = "Gear", IconSize = 26, Color = Theme.Stone, Parent = root },
		actions.Settings
	)

	-- The town talks
	local request = Kit.Panel({ Name = "Request", Radius = 18, Visible = false, Parent = root })
	Kit.Icon("People", {
		Position = UDim2.new(0, 8, 0.5, -17),
		Size = UDim2.fromOffset(32, 32),
		Parent = request,
	})
	local words = Kit.Label({
		Name = "Words",
		TextSize = 13,
		TextWrapped = true,
		LineHeight = 0.95,
		Position = UDim2.fromOffset(46, 4),
		Size = UDim2.new(1, -122, 1, -22),
		Parent = request,
	})
	local progress = Kit.Bar({
		Name = "Progress",
		Position = UDim2.new(0, 46, 1, -14),
		Size = UDim2.new(1, -122, 0, 7),
		Parent = request,
	}, Theme.Persimmon)
	local counted = Kit.Label({
		Name = "Counted",
		Heading = true,
		TextSize = 12,
		TextColor3 = Theme.Persimmon:Lerp(Theme.Ink, 0.25),
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.new(1, -126, 1, -18),
		Size = UDim2.fromOffset(50, 15),
		Visible = false,
		Parent = request,
	})
	local show = Kit.Key({
		Name = "Show",
		Text = "Show me",
		TextSize = 14,
		Color = Theme.Persimmon,
		Position = UDim2.new(1, -72, 0.5, -23),
		Size = UDim2.fromOffset(64, 48),
		Parent = request,
	}, actions.Request)

	-- What opens next
	local coming = Kit.Panel({ Name = "Next", Radius = 12, Visible = false, Parent = root })
	Kit.Icon("Lock", {
		Position = UDim2.new(0, 9, 0.5, -9),
		Size = UDim2.fromOffset(18, 18),
		Parent = coming,
	})
	local comingWords = Kit.Label({
		Name = "Words",
		TextSize = 12,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(32, 1),
		Size = UDim2.new(1, -102, 1, -9),
		Parent = coming,
	})
	local comingCount = Kit.Label({
		Name = "Counted",
		Heading = true,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.new(1, -72, 0, 1),
		Size = UDim2.new(0, 62, 1, -9),
		Parent = coming,
	})
	local comingBar = Kit.Bar({
		Name = "Progress",
		Position = UDim2.new(0, 32, 1, -8),
		Size = UDim2.new(1, -42, 0, 4),
		Parent = coming,
	}, Theme.Sky)
	local hasNext = false
	-- Higher than the line looks, for thumbs
	local comingTouch = Pieces.Touch(coming, "Open", actions.Path)
	comingTouch.Position = UDim2.new(0, 0, 0.5, -22)
	comingTouch.Size = UDim2.new(1, 0, 0, 44)

	-- Words that come and go
	local function notice(parent: Instance, text: string, tone: string, icon: string, color: Color3?): Frame
		local colors = TONES[tone]
		local back = color or colors.Back
		local onColor = tone ~= "Info" or color ~= nil
		local dark = back:Lerp(Color3.new(0.2, 0.08, 0), 0.3)
		local panel = Kit.Panel({
			Name = "Notice",
			BackgroundColor3 = back,
			Edge = if onColor then dark else Theme.PaperEdge,
			Radius = 12,
			Size = UDim2.new(1, 0, 0, SLOT),
			Parent = parent,
		})
		local round = Kit.new("Frame", {
			BackgroundColor3 = if onColor then dark else Theme.Honey,
			Position = UDim2.fromOffset(6, 6),
			Size = UDim2.fromOffset(22, 22),
			Parent = panel,
		})
		Kit.Corner(round, 11)
		Kit.Icon(icon, { Position = UDim2.fromOffset(3, 3), Size = UDim2.fromOffset(16, 16), Parent = round })
		Kit.Label({
			Name = "Text",
			Text = text,
			TextSize = 13,
			TextWrapped = true,
			LineHeight = 0.9,
			TextColor3 = if onColor then Theme.OnColor else colors.Text,
			Position = UDim2.fromOffset(34, 0),
			Size = UDim2.new(1, -40, 1, 0),
			Parent = panel,
		})
		return panel
	end
	local warning = Kit.Box({ Name = "Warning", Visible = false, Parent = root })
	local warningText = ""
	local toastBox = Kit.Box({ Name = "Toasts", ZIndex = 7, Parent = root })
	local toasts: { Frame } = {}
	local function arrange()
		for index, toast in toasts do
			Kit.Tween(toast, 0.2, { Position = UDim2.fromOffset(0, (index - 1) * (SLOT + 6)) })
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

	local moments = MomentView.new(root)

	-- Into the golem, and onto it: always there, side by side
	local function pair(name: string, icon: string, text: string, color: Color3, letter: string, press: () -> ())
		local stacked = Kit.Key({
			Name = name,
			Icon = icon,
			IconSize = 42,
			Text = text,
			TextSize = 17,
			Stack = true,
			Radius = 22,
			Color = color,
			Parent = root,
		}, press)
		local long = Kit.Key({
			Name = name .. "Wide",
			Icon = icon,
			IconSize = 40,
			Text = text,
			TextSize = 21,
			Radius = 18,
			Color = color,
			Parent = root,
		}, press)
		if long.Label then
			long.Label.Size = UDim2.new(1, -92, 1, 0) -- room for the key's letter
		end
		local hint = Kit.Label({
			Name = "Hint",
			Heading = true,
			Text = letter,
			TextSize = 14,
			TextColor3 = color:Lerp(Theme.Ink, 0.35),
			BackgroundColor3 = Theme.OnColor,
			BackgroundTransparency = 0,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, -2),
			Size = UDim2.fromOffset(26, 26),
			ZIndex = 4,
			Parent = long.Root,
		})
		Kit.Corner(hint, 8)
		return stacked, long, hint
	end
	local build, wideBuild, buildHint = pair("Outside", "Shoulder", "Outside", Theme.Leaf, "B", actions.Outside)
	local inside, wideInside, insideHint = pair("Inside", "Caves", "Inside", Theme.Persimmon, "I", actions.Inside)

	-- Until the player knows the way: a sentence over the two, and an arrow down to "Inside"
	local hint =
		Kit.Panel({ Name = "WayIn", Radius = 14, Edge = Theme.Honey, Visible = false, ZIndex = 5, Parent = root })
	local hintText = Kit.Label({
		Name = "Text",
		Heading = true,
		TextSize = 15,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(8, 2),
		Size = UDim2.new(1, -16, 1, -4),
		Parent = hint,
	})
	local arrow = Kit.Arrow(root, 6)
	local hintShown: string? = nil
	local hero = false -- the player walks inside as the hero

	-- Keys of other parts of the game
	type Added = { Id: string, Order: number, Visible: boolean, Key: Kit.Key, Dot: Frame }
	local added: { Added } = {}

	local function refresh()
		local playing = building == nil and not fighting
		for _, thing in { people, goods.Root, book.Root, settings.Root } :: { GuiObject } do
			thing.Visible = playing
		end
		castle.Root.Visible = playing and hasCastle
		build.Root.Visible = playing and not wide
		wideBuild.Root.Visible = playing and wide
		inside.Root.Visible = playing and not wide
		wideInside.Root.Visible = playing and wide
		request.Visible = playing and hasRequest and not celebrating
		coming.Visible = playing and hasNext and not celebrating
		warning.Visible = playing and warningText ~= "" and not celebrating
		local current = layout
		local slot = 0
		for _, entry in added do
			local place: Layout.Rect? = nil
			if entry.Visible and current then
				slot += 1
				place = current.Slots[slot]
			end
			entry.Key.Root.Visible = playing and place ~= nil
			if place then
				Layout.Place(entry.Key.Root, place)
			end
		end
		hint.Visible = playing and hintShown ~= nil and layout ~= nil
		arrow.Visible = hint.Visible
		if layout == nil then
			return
		end
		-- To the caves, or for a hero to the plan of the city, clear of the hero's own key
		local goal, over = if hero then layout.Build else layout.Inside, layout.Hint
		if hero then
			local key = CityLayout.HeroKey(layout, not wide)
			if CityLayout.Overlap(over, key) then
				over = { X = over.X, Y = key.Y - 8 - over.H, W = over.W, H = over.H }
			end
		end
		Layout.Place(hint, over)
		arrow.Position = UDim2.fromOffset(goal.X + goal.W / 2, goal.Y + 14)
		Layout.Place(toastBox, if building then building.Toasts else layout.Toasts)
		local banner = layout.Banner
		if building then
			local free = building.Free
			local width = math.min(380, free.W)
			banner = { X = free.X + (free.W - width) / 2, Y = free.Y, W = width, H = 106 }
		end
		moments.Apply(banner)
	end

	function view.Apply(new: CityLayout.Hud, touch: boolean, buildKey: string, insideKey: string)
		layout = new
		wide = not touch
		Layout.Place(people, new.People)
		goods.Apply(new.Goods, new.GoodsShown)
		Layout.Place(castle.Root, new.Castle)
		Layout.Place(book.Root, new.Book)
		Layout.Place(settings.Root, new.Settings)
		Layout.Place(request, new.Request)
		Layout.Place(coming, new.Next)
		Layout.Place(warning, new.Warning)
		Layout.Place(build.Root, new.Build)
		Layout.Place(wideBuild.Root, new.Build)
		Layout.Place(inside.Root, new.Inside)
		Layout.Place(wideInside.Root, new.Inside)
		words.TextSize = if new.Request.W > 300 then 14 else 13
		buildHint.Text, insideHint.Text = buildKey, insideKey
		refresh()
	end

	-- The build screen's layout while building, nil in normal play.
	function view.SetBuilding(new: CityLayout.Build?)
		building = new
		refresh()
	end

	-- On Battle Isle only messages stay on screen.
	function view.SetFighting(on: boolean)
		fighting = on
		if on then
			moments.Dismiss()
		end
		refresh()
	end

	function view.SetPeople(living: number, beds: number, mood: number, name: string)
		local text = `{living}/{beds}`
		if count.Text ~= text and count.Text ~= "" then
			Kit.Bump(people)
		end
		count.Text = text
		count.TextSize = if #text > 6 then 15 else 18
		count.TextColor3 = if living >= beds then Theme.Persimmon else Theme.Ink
		tier.Text = if beds == 0 then "No homes" elseif living >= beds then "Full up!" else name
		Icons.Draw(face, if mood >= 0.6 then "Happy" elseif mood >= 0.3 then "Fine" else "Sad")
	end

	view.SetGoods = goods.Set :: (chips: { CityWords.Chip }) -> ()

	-- nil while there is nothing to say about a castle.
	function view.SetCastle(value: number?)
		if hasCastle ~= (value ~= nil) then
			hasCastle = value ~= nil
			refresh()
		end
		rank.Text = tostring(value or 0)
		rank.Visible = (value or 0) > 0
	end

	-- `numbers` says it as "5 of 9"; `shows` is whether "Show me" leads anywhere.
	function view.SetRequest(text: string?, share: number, done: boolean, numbers: string?, shows: boolean)
		hasRequest = text ~= nil
		counted.Visible = numbers ~= nil
		counted.Text = numbers or ""
		show.Root.Visible = shows
		local right = if shows then 76 else 10
		local tag = if numbers then 52 else 0
		local bar = share > 0 or numbers ~= nil
		progress.Root.Visible = bar
		words.Size = UDim2.new(1, -46 - right - 2, 1, if bar then -22 else -8)
		progress.Root.Size = UDim2.new(1, -46 - right - tag - 2, 0, 7)
		counted.Position = UDim2.new(1, -right - 52, 1, -18)
		if text then
			if words.Text ~= text then
				Kit.Bump(request, 0.06)
			end
			words.Text = text
			request.BackgroundColor3 = if done then Color3.fromRGB(226, 240, 200) else Theme.Paper
			progress.Set(share, if done then Theme.Leaf else Theme.Persimmon)
		end
		refresh()
	end

	-- nil once everything is open.
	function view.SetNext(name: string?, numbers: string, share: number)
		hasNext = name ~= nil
		if name then
			if comingWords.Text ~= name and comingWords.Text ~= "" then
				Kit.Bump(coming, 0.06)
			end
			comingWords.Text = name
			comingCount.Text = numbers
			comingBar.Set(share)
		end
		refresh()
	end

	function view.SetWarning(text: string?, icon: string)
		if (text or "") == warningText then
			return
		end
		warningText = text or ""
		warning:ClearAllChildren()
		if text then
			notice(warning, text, "Bad", icon, Theme.Berry)
			Pieces.Touch(warning, "Show", actions.Warning) -- a little taller than what is seen, for thumbs
			Kit.Bump(warning, 0.08)
		end
		refresh()
	end

	function view.Toast(text: string, tone: Tone, seconds: number)
		local room = math.max(1, (toastBox.Size.Y.Offset + 6) // (SLOT + 6))
		while #toasts >= room do
			dropToast(toasts[1])
		end
		local toast = notice(toastBox, text, tone, TONES[tone].Icon)
		toast.Position = UDim2.fromOffset(0, #toasts * (SLOT + 6))
		table.insert(toasts, toast)
		Kit.Bump(toast, 0.08)
		task.delay(seconds, dropToast, toast)
	end

	-- Yields until the moment has passed.
	function view.Celebrate(moment: MomentView.Moment, still: boolean)
		celebrating = true
		refresh()
		moments.Show(moment, still)
		celebrating = false
		refresh()
	end

	function view.SetDot(visible: boolean)
		dot.Visible = visible
	end

	-- One more key; those with a lower `order` come first. Four of them fit.
	function view.AddSlot(id: string, icon: string, text: string, order: number, color: Color3, press: () -> ()): Slot
		for index, entry in added do
			if entry.Id == id then
				entry.Key.Root:Destroy()
				table.remove(added, index)
				break
			end
		end
		local key = Kit.Key({
			Name = id,
			Icon = icon,
			IconSize = 26,
			Text = text,
			TextSize = if #text > 8 then 11 else 13,
			Stack = true,
			Radius = 16,
			Color = color,
			Parent = root,
		}, press)
		local entry: Added = { Id = id, Order = order, Visible = true, Key = key, Dot = BookView.Dot(key.Root) }
		table.insert(added, entry)
		table.sort(added, function(a: Added, b: Added): boolean
			return a.Order < b.Order
		end)
		refresh()
		return {
			SetVisible = function(visible: boolean)
				if entry.Visible ~= visible then
					entry.Visible = visible
					refresh()
				end
			end,
			SetText = key.SetText,
			SetDot = function(visible: boolean)
				entry.Dot.Visible = visible
			end,
			SetColor = key.SetColor,
			Pulse = function()
				Kit.Bump(key.Root, 0.14)
			end,
		}
	end

	-- nil once the player has found the way in.
	function view.SetWayIn(text: string?)
		if text ~= hintShown then
			hintShown = text
			hintText.Text = text or ""
			refresh()
		end
	end

	-- A hero's two keys: back out of the golem, and the plan of the city around it.
	function view.SetHero(on: boolean)
		if on ~= hero then
			hero = on
			for _, key in { inside, wideInside } do
				key.SetText(if on then "Back out" else "Inside")
			end
			for _, key in { build, wideBuild } do
				key.SetText(if on then "Plan city" else "Outside")
			end
			refresh()
		end
	end

	function view.PulseWayIn()
		Kit.Bump(arrow, 0.3)
		if hero then
			view.PulseBuild()
		else
			view.PulseInside()
		end
	end

	function view.PulseBuild()
		Kit.Bump(if wide then wideBuild.Root else build.Root, 0.1)
	end

	function view.PulseInside()
		Kit.Bump(if wide then wideInside.Root else inside.Root, 0.14)
	end

	return view
end

return CityHud
