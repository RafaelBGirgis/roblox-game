--!strict
-- The small sheet over everything: the player's settings, or the door to Battle Isle.
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)

local MenuView = {}

export type Page = "Settings" | "Battle"
export type Actions = {
	Close: () -> (),
	Toggle: (name: string) -> (),
	Quality: (level: Settings.Quality) -> (),
	Fight: () -> (),
}

local PAGES: { [Page]: { Title: string, Height: number } } = {
	Settings = { Title = "Settings", Height = 278 },
	Battle = { Title = "Battle Isle", Height = 264 },
}
local ROW = 52

function MenuView.new(root: Frame, actions: Actions)
	local view = {}
	local bounds: Layout.Rect? = nil
	local page: Page? = nil

	local shade: TextButton = Kit.new("TextButton", {
		Name = "Shade",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BackgroundColor3 = Theme.Ink,
		BackgroundTransparency = 0.55,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 10,
		Parent = root,
	})
	shade.Activated:Connect(function()
		actions.Close()
	end)
	local panel = Kit.Panel({ Name = "Panel", Radius = 22, Active = true, Parent = shade })
	local title = Kit.Label({
		Name = "Title",
		Heading = true,
		TextSize = 24,
		Position = UDim2.fromOffset(18, 8),
		Size = UDim2.new(1, -80, 0, 44),
		Parent = panel,
	})
	local close = Kit.Key({
		Name = "Close",
		Icon = "Close",
		IconSize = 18,
		Color = Theme.Stone,
		Position = UDim2.new(1, -54, 0, 8),
		Parent = panel,
	}, actions.Close)

	-- Settings
	local settings = Kit.Box({
		Name = "Settings",
		Position = UDim2.fromOffset(14, 58),
		Size = UDim2.new(1, -28, 1, -68),
		Parent = panel,
	})
	local function row(name: string, text: string, y: number, height: number): Frame
		local frame = Kit.new("Frame", {
			Name = name,
			BackgroundColor3 = Theme.PaperDeep,
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, height),
			Parent = settings,
		})
		Kit.Corner(frame, 14)
		Kit.Label({
			Text = text,
			TextSize = 17,
			Position = UDim2.fromOffset(14, 0),
			Size = UDim2.new(1, -100, 0, math.min(height, ROW)),
			Parent = frame,
		})
		return frame
	end
	local switches: { [string]: Kit.Key } = {}
	for index, entry in { { "Music", "Music" }, { "Shake", "Shake and rumble" } } do
		switches[entry[1]] = Kit.Key({
			Name = "Switch",
			Text = "On",
			TextSize = 17,
			Position = UDim2.new(1, -78, 0, 4),
			Size = UDim2.fromOffset(72, Theme.Tap),
			Parent = row(entry[1], entry[2], (index - 1) * (ROW + 5), ROW),
		}, function()
			actions.Toggle(entry[1])
		end)
	end
	local graphics = row("Graphics", "Graphics", 2 * (ROW + 5), 92)
	local graphicsLabel = graphics:FindFirstChildOfClass("TextLabel") :: TextLabel
	graphicsLabel.Size = UDim2.new(1, -28, 0, 38)
	local levels: { [string]: Kit.Key } = {}
	for index, level in Settings.Levels do
		levels[level] = Kit.Key({
			Name = level,
			Text = level,
			TextSize = 15,
			Position = UDim2.new((index - 1) / 4, 5, 0, 42),
			Size = UDim2.new(0.25, -10, 0, Theme.Tap),
			Parent = graphics,
		}, function()
			actions.Quality(level)
		end)
	end

	function view.SetSwitch(name: string, on: boolean)
		local switch = switches[name]
		if switch then
			switch.SetText(if on then "On" else "Off")
			switch.SetColor(if on then Theme.Leaf else Theme.Stone)
		end
	end

	function view.SetQuality(level: Settings.Quality)
		for name, key in levels do
			key.SetColor(if name == level then Theme.Leaf else Theme.Stone)
		end
	end

	-- Battle
	local battle = Kit.Box({
		Name = "Battle",
		Position = UDim2.fromOffset(14, 58),
		Size = UDim2.new(1, -28, 1, -68),
		Parent = panel,
	})
	local well = Kit.new("Frame", {
		BackgroundColor3 = Theme.Plum,
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.fromOffset(60, 60),
		Parent = battle,
	})
	Kit.Corner(well, 18)
	Kit.Icon("Swords", { Position = UDim2.fromOffset(9, 9), Size = UDim2.fromOffset(42, 42), Parent = well })
	Kit.Label({
		Name = "Text",
		Text = "Fight other giants and the towns on their bodies. What you built fights with you!",
		TextSize = 15,
		TextWrapped = true,
		Position = UDim2.fromOffset(72, 0),
		Size = UDim2.new(1, -74, 0, 64),
		Parent = battle,
	})
	local note = Kit.new("Frame", {
		Name = "Note",
		BackgroundColor3 = Theme.PaperDeep,
		Position = UDim2.fromOffset(0, 74),
		Size = UDim2.new(1, 0, 0, 50),
		Parent = battle,
	})
	Kit.Corner(note, 14)
	local noteText = Kit.Label({
		Name = "Text",
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -24, 1, 0),
		Parent = note,
	})
	Kit.Key({
		Name = "Stay",
		Text = "Stay here",
		TextSize = 17,
		Color = Theme.Stone,
		Position = UDim2.fromOffset(0, 136),
		Size = UDim2.new(0.42, -5, 0, 56),
		Parent = battle,
	}, actions.Close)
	local go = Kit.Key({
		Name = "Go",
		Text = "Go fight!",
		TextSize = 20,
		Color = Theme.Plum,
		Position = UDim2.new(0.42, 5, 0, 136),
		Size = UDim2.new(0.58, -5, 0, 56),
		Parent = battle,
	}, actions.Fight)

	-- What to know before going; `ready` false when the town isn't big enough yet.
	function view.SetBattle(text: string, ready: boolean)
		noteText.Text = text
		noteText.TextColor3 = if ready then Theme.Ink else Theme.Berry
		go.SetEnabled(ready)
	end

	local function arrange()
		if bounds and page then
			local height = math.min(PAGES[page].Height, bounds.H)
			Layout.Place(panel, {
				X = bounds.X,
				Y = bounds.Y + (bounds.H - height) / 2,
				W = bounds.W,
				H = height,
			})
		end
	end

	function view.Apply(layout: Layout.Hud)
		bounds = layout.Panel
		arrange()
	end

	-- nil closes the sheet.
	function view.Open(name: Page?)
		page = name
		shade.Visible = name ~= nil
		if name == nil then
			return
		end
		title.Text = PAGES[name].Title
		settings.Visible = name == "Settings"
		battle.Visible = name == "Battle"
		arrange()
		Kit.Bump(panel, 0.05)
	end

	-- Where a gamepad starts.
	function view.First(): GuiObject
		return if page == "Battle" then go.Root else close.Root
	end

	return view
end

return MenuView
