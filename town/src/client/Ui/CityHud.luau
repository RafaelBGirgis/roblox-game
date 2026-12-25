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
local Skin = require(script.Parent.Skin)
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
	Request: () -> (), -- shows where it is done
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

local SEAL = 42 -- of wax, on the letter
local SLOT = 34 -- height of a toast
local TONES: { [string]: { Back: Color3, Text: Color3, Icon: string } } = {
	Info = { Back = Theme.Slate, Text = Theme.Text, Icon = "Check" },
	Good = { Back = Theme.Leaf, Text = Theme.OnColor, Icon = "Check" },
	Bad = { Back = Theme.Berry, Text = Theme.OnColor, Icon = "Alert" },
}

local CityHud = {}

function CityHud.new(root: Frame, actions: Actions)
	local view = {}
	local layout: CityLayout.Hud? = nil
	local building: CityLayout.Build? = nil -- set while the player is building
	local fighting, celebrating = false, false
	local hasRequest, hasCastle = false, false

	-- The town's banner: how many live here, for how many beds, how happy. Its line fills up until something new opens
	local people = Kit.Panel({ Name = "People", Piece = "Banner", BackgroundColor3 = Theme.Berry, Parent = root })
	local count = Kit.Label({
		Name = "Count",
		Heading = true,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = people,
	})
	Kit.Outline(count, 2)
	local tier = Kit.Label({
		Name = "Tier",
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = people,
	})
	local growth = Kit.Bar({ Name = "Growth", BackgroundColor3 = Theme.Shade, Parent = people }, Theme.Accent)
	local face = Kit.Icon("Fine", { Name = "Face", AnchorPoint = Vector2.new(0.5, 0), Parent = people })
	local function fitBanner(where: Layout.Rect)
		Layout.Place(people, where)
		local h = where.H
		count.TextSize = math.round(h * 0.27)
		count.Position, count.Size = UDim2.fromScale(0, 0.13), UDim2.fromScale(1, 0.26)
		tier.TextSize = if h < 100 then 11 else 14
		tier.Position, tier.Size = UDim2.fromScale(0, 0.39), UDim2.fromScale(1, 0.15)
		growth.Root.Position, growth.Root.Size = UDim2.fromScale(0.22, 0.56), UDim2.new(0.56, 0, 0, 4)
		face.Position = UDim2.fromScale(0.5, 0.63)
		face.Size = UDim2.fromOffset(math.round(h * 0.21), math.round(h * 0.21))
	end
	Pieces.Touch(people, "Open", actions.People)

	local goods = Pieces.GoodsBar(root, actions.Goods)

	local castle =
		Kit.Key({ Name = "Castle", Icon = "Castle", IconSize = 40, Bare = true, Parent = root }, actions.Castle)
	local rank = Kit.Label({
		Name = "Rank",
		Heading = true,
		TextSize = 12,
		TextColor3 = Theme.Text,
		BackgroundColor3 = Theme.Honey,
		BackgroundTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(1, -13, 0, -4),
		Size = UDim2.fromOffset(18, 18),
		ZIndex = 6,
		Parent = castle.Root,
	})
	Kit.Corner(rank, 9)
	local book = Kit.Key({ Name = "Book", Icon = "Book", IconSize = 40, Bare = true, Parent = root }, actions.Book)
	local dot = BookView.Dot(book.Root)
	local settings =
		Kit.Key({ Name = "Settings", Icon = "Gear", IconSize = 38, Bare = true, Parent = root }, actions.Settings)

	-- What the town asks for: a letter. All of it leads there, and the seal says so
	local request =
		Kit.Panel({ Name = "Request", Piece = "Note", BackgroundColor3 = Theme.Paper, Visible = false, Parent = root })
	local words = Kit.Label({
		Name = "Words",
		TextSize = 14,
		TextWrapped = true,
		LineHeight = 0.95,
		TextColor3 = Theme.Ink,
		Parent = request,
	})
	local progress = Kit.Bar({ Name = "Progress", BackgroundColor3 = Theme.InkSoft, Parent = request }, Theme.Persimmon)
	local counted = Kit.Label({
		Name = "Counted",
		Heading = true,
		TextSize = 14,
		TextColor3 = Theme.Ink,
		TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.fromOffset(60, 16),
		Visible = false,
		Parent = request,
	})
	local go = Kit.Box({
		Name = "Go",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -7, 0.5, 0),
		Size = UDim2.fromOffset(SEAL, SEAL),
		Parent = request,
	})
	if Skin.Has("Piece", "Seal") then
		Skin.Back(go, "Seal", 0)
	else
		go.BackgroundTransparency, go.BackgroundColor3 = 0, Theme.Berry
		Kit.Corner(go, SEAL / 2)
	end
	local sign = Kit.Icon("Onward", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.52, 0.5),
		Size = UDim2.fromScale(0.36, 0.36),
		Parent = go,
	})
	local show = Pieces.Touch(request, "Show", actions.Request)
	show.Selectable = true

	-- Words that come and go
	local function notice(parent: Instance, text: string, tone: string, icon: string, color: Color3?): Frame
		local colors = TONES[tone]
		local back = color or colors.Back
		local onColor = tone ~= "Info" or color ~= nil
		local dark = back:Lerp(Theme.Shade, 0.3)
		local panel = Kit.Panel({
			Name = "Notice",
			BackgroundColor3 = back,
			Edge = if onColor then dark else Theme.Edge,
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

	-- Into the golem, and onto it: always there, side by side, in the middle of the row at the foot
	local function tile(
		name: string,
		icon: string,
		text: string,
		color: Color3,
		press: () -> (),
		base: string?
	): Kit.Key
		local key = Kit.Key({
			Name = name,
			Icon = icon,
			IconSize = 26,
			Text = text,
			TextSize = 13,
			Stack = true,
			Token = base or "Slice",
			Color = color,
			Parent = root,
		}, press)
		return key
	end
	local function letter(key: Kit.Key): TextLabel
		return Kit.Label({
			Name = "Hint",
			TextSize = 12,
			TextTransparency = 0.25,
			TextColor3 = Theme.OnColor,
			TextXAlignment = Enum.TextXAlignment.Right,
			Position = UDim2.new(1, -30, 0, 3),
			Size = UDim2.fromOffset(24, 13),
			ZIndex = 4,
			Parent = key.Face,
		})
	end
	local build = tile("Outside", "Shoulder", "Outside", Theme.Leaf, actions.Outside, "Round")
	local inside = tile("Inside", "Caves", "Inside", Theme.Persimmon, actions.Inside, "Round")
	local buildHint, insideHint = letter(build), letter(inside)
	local wayIn = false -- until the player knows the way, the key glows
	local wayOut = false -- or the other one, while the first house is wanted outside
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
		build.Root.Visible = playing
		inside.Root.Visible = playing
		-- To the caves, or for a hero to the plan of the city
		build.SetFocus(if hero then wayIn else wayOut)
		inside.SetFocus(wayIn and not hero)
		request.Visible = playing and hasRequest and not celebrating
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
		if layout == nil then
			return
		end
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
		fitBanner(new.People)
		goods.Apply(new.Goods, new.GoodsShown)
		Layout.Place(castle.Root, new.Castle)
		Layout.Place(book.Root, new.Book)
		Layout.Place(settings.Root, new.Settings)
		Layout.Place(request, new.Request)
		Layout.Place(warning, new.Warning)
		Layout.Place(build.Root, new.Build)
		Layout.Place(inside.Root, new.Inside)
		Pieces.FitTile(build, new.Build)
		Pieces.FitTile(inside, new.Inside)
		for _, entry in added do
			Pieces.FitTile(entry.Key, new.Slots[1])
		end
		words.TextSize = if new.Request.W > 260 then 15 else 13
		buildHint.Text, insideHint.Text = buildKey, insideKey
		buildHint.Visible, insideHint.Visible = not touch, not touch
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

	function view.SetPeople(living: number, beds: number, mood: number)
		local text = CityWords.Number(living)
		if count.Text ~= text and count.Text ~= "" then
			Kit.Bump(people)
		end
		count.Text = text
		count.TextColor3 = if living >= beds then Theme.Accent else Theme.OnColor
		tier.Text = if beds == 0
			then "no homes"
			elseif living >= beds then "full up!"
			else `of {CityWords.Number(beds)} beds`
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

	-- `numbers` says it as "5 of 9"; `shows` is whether a tap leads anywhere.
	function view.SetRequest(text: string?, share: number, done: boolean, numbers: string?, shows: boolean)
		hasRequest = text ~= nil
		counted.Visible = numbers ~= nil
		counted.Text = numbers or ""
		show.Visible, go.Visible = shows, shows
		local left, right = 16, if shows then SEAL + 12 else 14
		local tag = if numbers then 62 else 0
		local bar = share > 0 or numbers ~= nil
		progress.Root.Visible = bar
		words.Position = UDim2.fromOffset(left, 6)
		words.Size = UDim2.new(1, -left - right, 1, if bar then -26 else -12)
		progress.Root.Position = UDim2.new(0, left, 1, -15)
		progress.Root.Size = UDim2.new(1, -left - right - tag, 0, 5)
		counted.Position = UDim2.new(1, -right - 60, 1, -21)
		if text then
			if words.Text ~= text then
				Kit.Bump(request, 0.04)
			end
			words.Text = text
			Icons.Draw(sign, if done then "Check" else "Onward")
			progress.Set(share, if done then Theme.Leaf else Theme.Persimmon)
		end
		refresh()
	end

	-- How far it is to the next thing that opens; nil once everything is open.
	function view.SetGrowth(share: number?)
		growth.Root.Visible = share ~= nil
		growth.Set(share or 0)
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

	-- One more key in the row; those with a lower `order` stand nearer to the middle. Four of them fit.
	function view.AddSlot(id: string, icon: string, text: string, order: number, color: Color3, press: () -> ()): Slot
		for index, entry in added do
			if entry.Id == id then
				entry.Key.Root:Destroy()
				table.remove(added, index)
				break
			end
		end
		local key = tile(id, icon, text, color, press)
		if layout then
			Pieces.FitTile(key, layout.Slots[1])
		end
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

	-- Until the player has found the way in.
	function view.SetWayIn(on: boolean)
		if on ~= wayIn then
			wayIn = on
			refresh()
		end
	end

	function view.SetWayOut(on: boolean)
		if on ~= wayOut then
			wayOut = on
			refresh()
		end
	end

	-- A hero's two keys: back out of the golem, and the plan of the city around it.
	function view.SetHero(on: boolean)
		if on ~= hero then
			hero = on
			inside.SetText(if on then "Back out" else "Inside")
			build.SetText(if on then "Plan city" else "Outside")
			refresh()
		end
	end

	function view.PulseWayIn()
		if hero then
			view.PulseBuild()
		else
			view.PulseInside()
		end
	end

	function view.PulseBuild()
		Kit.Bump(build.Root, 0.08)
	end

	function view.PulseInside()
		Kit.Bump(inside.Root, 0.08)
	end

	return view
end

return CityHud
