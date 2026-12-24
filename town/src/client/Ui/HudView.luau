--!strict
-- The picture of the HUD during play. HudController feeds it; it knows nothing about the town's state.
local Kit = require(script.Parent.Kit)
local Icons = require(script.Parent.Icons)
local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)

export type Tone = "Info" | "Good" | "Bad"

local ORDER = { "Water", "Food", "Wood", "Ore" }
local SLOT = 34 -- height of a toast
local TONES: { [Tone]: { Back: Color3, Text: Color3 } } = {
	Info = { Back = Theme.Paper, Text = Theme.Ink },
	Good = { Back = Theme.Leaf, Text = Theme.OnColor },
	Bad = { Back = Theme.Berry, Text = Theme.OnColor },
}

local HudView = {}
HudView.Order = ORDER

function HudView.new(root: Frame, actions: { Build: () -> (), Menu: () -> () })
	local layout: Layout.Hud? = nil
	local building: Layout.Build? = nil -- set while the player is building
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

	-- Menu key, with a dot when there is a new legend
	local menu =
		Kit.Key({ Name = "Menu", Icon = "Book", IconSize = 26, Color = Theme.Honey, Parent = root }, actions.Menu)
	local dot = Kit.new("Frame", {
		Name = "Dot",
		BackgroundColor3 = Theme.Berry,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -5, 0, 5),
		Size = UDim2.fromOffset(12, 12),
		ZIndex = 5,
		Visible = false,
		Parent = menu.Root,
	})
	Kit.Corner(dot, 6)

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

	-- Big moments
	local banner = Kit.Box({ Name = "Banner", Visible = false, ZIndex = 6, Parent = root })
	local ribbon = Kit.Panel({
		Name = "Ribbon",
		BackgroundColor3 = Theme.Persimmon,
		Edge = Theme.OnColor,
		Radius = 22,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = banner,
	})
	local bannerScale = Kit.new("UIScale", { Parent = ribbon })
	local bannerTop = Kit.Label({
		Name = "Over",
		TextSize = 14,
		TextColor3 = Color3.fromRGB(255, 226, 170),
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(8, 12),
		Size = UDim2.new(1, -16, 0, 16),
		Parent = ribbon,
	})
	local bannerTitle = Kit.Label({
		Name = "Title",
		Heading = true,
		TextSize = 34,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(8, 28),
		Size = UDim2.new(1, -16, 0, 40),
		Parent = ribbon,
	})
	local bannerSub = Kit.Label({
		Name = "Sub",
		TextSize = 14,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = true,
		Position = UDim2.fromOffset(12, 68),
		Size = UDim2.new(1, -24, 0, 22),
		Parent = ribbon,
	})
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
	local hint = Kit.Label({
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
		Parent = wideBuild.Root,
	})
	Kit.Corner(hint, 8)

	local hasRequest, wide = false, false
	local function refresh()
		local playing = building == nil
		town.Visible = playing
		mood.Visible = playing
		menu.Root.Visible = playing
		build.Root.Visible = playing and not wide
		wideBuild.Root.Visible = playing and wide
		request.Visible = playing and hasRequest and not celebrating
		notices.Visible = not celebrating
		if layout == nil then
			return
		end
		local resources = if building then building.Resources else layout.Resources
		for index, id in ORDER do
			Layout.Place(chips[id].Holder, resources[index])
		end
		Layout.Place(notices, if building then building.Notices else layout.Notices)
	end

	function view.Apply(newLayout: Layout.Hud, touch: boolean, key: string)
		layout = newLayout
		wide = not touch
		Layout.Place(town, newLayout.Town)
		Layout.Place(mood, newLayout.Mood)
		Layout.Place(menu.Root, newLayout.Menu)
		Layout.Place(request, newLayout.Request)
		Layout.Place(banner, newLayout.Banner)
		Layout.Place(build.Root, newLayout.Build)
		Layout.Place(wideBuild.Root, newLayout.Build)
		tail.Position = if newLayout.Tail == "Down" then UDim2.new(0.5, 0, 1, -2) else UDim2.new(1, -2, 0.5, 0)
		words.TextSize = if newLayout.Tail == "Down" then 15 else 14
		hint.Text = key
		bannerTitle.TextSize = math.min(34, newLayout.Banner.W / 10.5)
		refresh()
	end

	-- The build screen's layout while building, nil in normal play.
	function view.SetBuilding(newLayout: Layout.Build?)
		building = newLayout
		refresh()
	end

	function view.SetPeople(count: number, homes: number, tierName: string)
		local text = `{count}/{homes}`
		if people.Text ~= text and people.Text ~= "" then
			Kit.Bump(town)
		end
		people.Text = text
		people.TextColor3 = if count >= homes then Theme.Persimmon else Theme.Ink
		tier.Text = if homes == 0 then "No homes" elseif count >= homes then "Full up!" else tierName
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

	function view.SetRequest(text: string?, share: number, done: boolean)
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

	-- Yields until the moment has passed.
	function view.Celebrate(over: string, title: string, sub: string, seconds: number, still: boolean)
		bannerTop.Text, bannerTitle.Text, bannerSub.Text = over, title, sub
		celebrating = true
		refresh()
		banner.Visible = true
		bannerScale.Scale = if still then 1 else 0.4
		if not still then
			confetti(36)
			Kit.Tween(bannerScale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		task.wait(seconds)
		banner.Visible = false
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

	return view
end

return HudView
