--!strict
-- The sheets of the war (WAR.md): all modes that are on, the squads one can call, and how a war ended. They show what they are
-- told; ModeController knows the war.
local War = script.Parent
local Client = War.Parent
local Kit = require(Client:WaitForChild("Ui").Kit)
local Theme = require(Client.Ui.Theme)
local WarIcons = require(War.WarIcons)
local WarLayout = require(War.WarLayout)

export type Row = {
	Id: string,
	Icon: string,
	Name: string,
	Text: string,
	Key: string, -- what its key says
	Can: boolean,
}
export type Result = { Id: string, Won: boolean, Title: string, Text: string, Coins: number }
export type Actions = {
	Close: () -> (),
	Pick: (sheet: string, id: string) -> (),
	Again: (id: string) -> (),
}

local ROW = 76

local WarSheets = {}

function WarSheets.new(root: Frame, actions: Actions)
	local view = {}
	local size = { W = 0, H = 0 }
	local open: string? = nil -- "Modes" | "Calls" | "Result"
	local rows: { { Row: Row, Root: Frame, Key: Kit.Key, Text: TextLabel, Name: TextLabel } } = {}
	local drawnFor = ""
	local result: Result? = nil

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
	Kit.Dim(shade, 0.45)
	local panel = Kit.Panel({ Name = "Panel", Carved = true, Active = true, Parent = shade })
	shade.Activated:Connect(function(input: InputObject)
		-- A click between two rows reaches the shade as well: only one beside the panel closes it
		if input then
			local at = Vector2.new(input.Position.X, input.Position.Y) - panel.AbsolutePosition
			local size = panel.AbsoluteSize
			if at.X >= 0 and at.Y >= 0 and at.X <= size.X and at.Y <= size.Y then
				return
			end
		end
		actions.Close()
	end)
	local title = Kit.Label({
		Name = "Title",
		Heading = "Title",
		TextSize = 26,
		Position = UDim2.fromOffset(16, 8),
		Size = UDim2.new(1, -76, 0, 40),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = panel,
	})
	local close = Kit.Key({
		Name = "Close",
		Icon = "Close",
		IconSize = 18,
		Color = Theme.Stone,
		Position = UDim2.new(1, -52, 0, 6),
		Size = UDim2.fromOffset(44, 44),
		Parent = panel,
	}, actions.Close)
	local list: ScrollingFrame = Kit.new("ScrollingFrame", {
		Name = "List",
		BackgroundTransparency = 1,
		ScrollBarThickness = 4,
		CanvasSize = UDim2.new(),
		ClipsDescendants = true,
		Parent = panel,
	})

	-- How it ended
	local ending = Kit.Box({ Name = "Ending", Size = UDim2.fromScale(1, 1), Visible = false, Parent = panel })
	local endText = Kit.Label({
		Name = "EndText",
		TextSize = 16,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(18, 58),
		Size = UDim2.new(1, -36, 1, -160),
		Parent = ending,
	})
	local endCoins = Kit.Label({
		Name = "EndCoins",
		Heading = true,
		TextSize = 18,
		TextColor3 = Theme.Accent,
		Position = UDim2.new(0, 18, 1, -98),
		Size = UDim2.new(1, -36, 0, 26),
		Parent = ending,
	})
	Kit.Key({
		Name = "Again",
		Text = "Once more",
		Color = Theme.Persimmon,
		Position = UDim2.new(0, 14, 1, -62),
		Size = UDim2.new(0.5, -20, 0, 50),
		Parent = ending,
	}, function()
		local now = result
		if now then
			actions.Again(now.Id)
		end
	end)
	Kit.Key({
		Name = "Home",
		Text = "Back to my town",
		TextSize = 15,
		Color = Theme.Leaf,
		Position = UDim2.new(0.5, 6, 1, -62),
		Size = UDim2.new(0.5, -20, 0, 50),
		Parent = ending,
	}, actions.Close)

	local function place()
		if size.W <= 0 or open == nil then
			return
		end
		local layout = WarLayout.Sheet(size.W, size.H, if open == "Result" then 3 else math.max(1, #rows), ROW)
		local at, inner = layout.Panel, layout.List
		panel.Position, panel.Size = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(at.W, at.H)
		list.Position, list.Size = UDim2.fromOffset(inner.X, inner.Y), UDim2.fromOffset(inner.W, inner.H)
		list.CanvasSize = UDim2.fromOffset(0, #rows * (ROW + 6))
	end

	local function clear()
		for _, one in rows do
			one.Root:Destroy()
		end
		table.clear(rows)
		drawnFor = ""
	end

	local function build(sheet: string, wanted: { Row })
		clear()
		for index, row in wanted do
			local id = row.Id
			local frame: Frame = Kit.new("Frame", {
				Name = id,
				BackgroundColor3 = Theme.Card,
				Position = UDim2.fromOffset(0, (index - 1) * (ROW + 6)),
				Size = UDim2.new(1, -6, 0, ROW),
				Parent = list,
			})
			Kit.Row(frame)
			local picture = Kit.Box({
				Name = "Icon",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 4, 0.5, 0),
				Size = UDim2.fromOffset(38, 38),
				Parent = frame,
			})
			WarIcons.Draw(picture, row.Icon)
			local name = Kit.Label({
				Name = "Name",
				Heading = true,
				TextSize = 16,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(50, 3),
				Size = UDim2.new(1, -50 - 100, 0, 20),
				Parent = frame,
			})
			local text = Kit.Label({
				Name = "Text",
				TextSize = 13,
				LineHeight = 0.95,
				TextWrapped = true,
				TextColor3 = Theme.TextSoft,
				TextYAlignment = Enum.TextYAlignment.Top,
				Position = UDim2.fromOffset(50, 24),
				Size = UDim2.new(1, -50 - 100, 0, ROW - 26),
				Parent = frame,
			})
			local key = Kit.Key({
				Name = `Go{id}`,
				Text = row.Key,
				TextSize = 15,
				Color = Theme.Persimmon,
				Position = UDim2.new(1, -92, 0.5, -24),
				Size = UDim2.fromOffset(90, 48),
				Parent = frame,
			}, function()
				actions.Pick(sheet, id)
			end)
			table.insert(rows, { Row = row, Root = frame, Key = key, Text = text, Name = name })
		end
	end

	-- Opens "Modes" or "Calls", or brings it up to date
	function view.Show(sheet: string, name: string, wanted: { Row })
		local key = sheet
		for _, row in wanted do
			key ..= " " .. row.Id
		end
		if key ~= drawnFor then
			build(sheet, wanted)
			drawnFor = key
		end
		for index, row in wanted do
			local one = rows[index]
			one.Name.Text, one.Text.Text = row.Name, row.Text
			one.Key.SetText(row.Key)
			one.Key.SetEnabled(row.Can)
		end
		title.Text = name
		open, result = sheet, nil
		list.Visible, ending.Visible, shade.Visible = true, false, true
		place()
	end

	function view.ShowResult(new: Result)
		clear()
		open, result = "Result", new
		title.Text = new.Title
		title.TextColor3 = if new.Won then Theme.Accent else Theme.Text
		endText.Text = new.Text
		endCoins.Text = if new.Coins > 0 then `{new.Coins} coins for your treasury` else ""
		list.Visible, ending.Visible, shade.Visible = false, true, true
		place()
	end

	function view.Close()
		open, result = nil, nil
		title.TextColor3 = Theme.Text
		shade.Visible = false
	end

	function view.Open(): string?
		return open
	end

	function view.Apply(w: number, h: number)
		size = { W = w, H = h }
		place()
	end

	function view.First(): GuiObject
		return if rows[1] then rows[1].Key.Root else close.Root
	end
	return view
end

return WarSheets
