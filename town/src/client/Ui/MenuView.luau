--!strict
-- The town's book: legends, and a few switches.
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)

local MenuView = {}

local ROW = 50

export type Actions = { Close: () -> (), Toggle: (name: string) -> () }

function MenuView.new(root: Frame, actions: Actions)
	local view = {}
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
	Kit.Label({
		Name = "Title",
		Heading = true,
		Text = "Town book",
		TextSize = 24,
		Position = UDim2.fromOffset(18, 10),
		Size = UDim2.new(1, -80, 0, 44),
		Parent = panel,
	})
	local close = Kit.Key({
		Name = "Close",
		Icon = "Close",
		IconSize = 18,
		Color = Theme.Stone,
		Position = UDim2.new(1, -54, 0, 10),
		Parent = panel,
	}, actions.Close)

	local pages: { [string]: GuiObject } = {}
	local tabs: { [string]: Kit.Key } = {}
	local function open(name: string)
		for key, page in pages do
			page.Visible = key == name
			tabs[key].SetColor(if key == name then Theme.Persimmon else Theme.Stone)
		end
	end
	for index, name in { "Legends", "Settings" } do
		tabs[name] = Kit.Key({
			Name = name .. "Tab",
			Text = name,
			TextSize = 17,
			Position = UDim2.new((index - 1) * 0.5, if index == 1 then 14 else 4, 0, 62),
			Size = UDim2.new(0.5, -18, 0, 44),
			Parent = panel,
		}, function()
			open(name)
		end)
	end

	local legends: ScrollingFrame = Kit.new("ScrollingFrame", {
		Name = "Legends",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 116),
		Size = UDim2.new(1, -28, 1, -128),
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = Theme.PaperEdge,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		CanvasSize = UDim2.new(),
		Parent = panel,
	})
	pages.Legends = legends
	function view.SetLegends(list: { string })
		legends:ClearAllChildren()
		if #list == 0 then
			Kit.Label({
				Text = "No stories yet. Do something your people will talk about for years.",
				TextColor3 = Theme.InkSoft,
				TextSize = 15,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.new(1, 0, 0, 80),
				Parent = legends,
			})
		end
		for index = #list, 1, -1 do -- newest first
			local row = Kit.new("Frame", {
				Name = "Legend",
				BackgroundColor3 = Theme.PaperDeep,
				Position = UDim2.fromOffset(0, (#list - index) * (ROW + 6)),
				Size = UDim2.new(1, -10, 0, ROW),
				Parent = legends,
			})
			Kit.Corner(row, 12)
			Kit.Label({
				Text = list[index],
				TextSize = 14,
				TextWrapped = true,
				Position = UDim2.fromOffset(12, 0),
				Size = UDim2.new(1, -20, 1, 0),
				Parent = row,
			})
		end
		legends.CanvasSize = UDim2.fromOffset(0, #list * (ROW + 6))
	end

	local settings = Kit.Box({
		Name = "Settings",
		Position = UDim2.fromOffset(14, 116),
		Size = UDim2.new(1, -28, 1, -128),
		Parent = panel,
	})
	pages.Settings = settings
	local switches: { [string]: Kit.Key } = {}
	for index, entry in { { "Music", "Music" }, { "Shake", "Shake and rumble" } } do
		local row = Kit.new("Frame", {
			Name = entry[1],
			BackgroundColor3 = Theme.PaperDeep,
			Position = UDim2.fromOffset(0, (index - 1) * 64),
			Size = UDim2.new(1, 0, 0, 58),
			Parent = settings,
		})
		Kit.Corner(row, 14)
		Kit.Label({
			Text = entry[2],
			TextSize = 17,
			Position = UDim2.fromOffset(14, 0),
			Size = UDim2.new(1, -100, 1, 0),
			Parent = row,
		})
		switches[entry[1]] = Kit.Key({
			Name = "Switch",
			Text = "On",
			TextSize = 17,
			Position = UDim2.new(1, -80, 0, 7),
			Size = UDim2.fromOffset(72, 44),
			Parent = row,
		}, function()
			actions.Toggle(entry[1])
		end)
	end

	function view.SetSwitch(name: string, on: boolean)
		local switch = switches[name]
		switch.SetText(if on then "On" else "Off")
		switch.SetColor(if on then Theme.Leaf else Theme.Stone)
	end

	function view.Apply(layout: Layout.Hud)
		Layout.Place(panel, layout.Panel)
	end

	function view.SetOpen(isOpen: boolean)
		shade.Visible = isOpen
		if isOpen then
			Kit.Bump(panel, 0.05)
		end
	end

	-- Where a gamepad starts.
	view.First = close.Root
	view.Open = open
	open("Legends")
	return view
end

return MenuView
