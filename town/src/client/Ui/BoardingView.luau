--!strict
-- The picture of the second battle: who goes over with the next wave, the Board key, how the gemstones are doing, and the
-- sheet of the barracks. BoardingController feeds it; it knows no rules.
local Boarding = script.Parent.Parent:WaitForChild("Boarding")
local BoardingLayout = require(Boarding.BoardingLayout)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)

export type Actions = {
	Board: () -> (),
	Home: () -> (),
	Toggle: (kind: string) -> (),
	Train: (kind: string) -> (),
	Close: () -> (),
}
export type Line = { Text: string, Share: number?, Color: Color3 }
export type Course = { Kind: string, Name: string, Text: string, Have: number, Cost: string, Can: boolean, Why: string? }

type Shape = { any }

local PAPER = Theme.OnColor
local SKIN = Color3.fromRGB(234, 186, 142)
local COAT = Theme.Sky
local WOOD = Theme.Wood
local STEEL = Color3.fromRGB(196, 206, 218)

-- { x, y, width, height, colour, corner (share of the short side), rotation? } in a 0..1 box, like Ui/Icons
local ICONS: { [string]: { Shape } } = {
	Spears = {
		{ 0.1, 0.08, 0.08, 0.88, WOOD, 0.3 },
		{ 0.06, 0, 0.16, 0.2, STEEL, 0.2, 45 },
		{ 0.3, 0.5, 0.42, 0.46, COAT, 0.25 },
		{ 0.32, 0.18, 0.38, 0.38, SKIN, 0.5 },
		{ 0.29, 0.12, 0.44, 0.22, STEEL, 0.5 },
		{ 0.54, 0.48, 0.42, 0.42, PAPER, 0.5 },
		{ 0.65, 0.59, 0.2, 0.2, COAT, 0.5 },
	},
	Archers = {
		{ 0.24, 0.5, 0.42, 0.46, COAT, 0.25 },
		{ 0.24, 0.06, 0.42, 0.5, Theme.Leaf, 0.5 },
		{ 0.29, 0.28, 0.32, 0.26, SKIN, 0.5 },
		{ 0.74, 0.16, 0.08, 0.38, WOOD, 0.4, -18 },
		{ 0.74, 0.5, 0.08, 0.38, WOOD, 0.4, 18 },
		{ 0.52, 0.5, 0.44, 0.05, PAPER, 0.3 },
	},
	Climbers = {
		{ 0.08, 0.4, 0.42, 0.5, Theme.Honey, 0.5 },
		{ 0.19, 0.53, 0.2, 0.24, WOOD, 0.5 },
		{ 0.32, 0.5, 0.42, 0.46, COAT, 0.25 },
		{ 0.34, 0.16, 0.38, 0.38, SKIN, 0.5 },
		{ 0.82, 0.2, 0.08, 0.7, WOOD, 0.3 },
		{ 0.66, 0.16, 0.34, 0.1, STEEL, 0.4, 12 },
	},
	Board = { -- a hook on a rope
		{ 0.46, 0.02, 0.09, 0.56, PAPER, 0.4 },
		{ 0.16, 0.46, 0.68, 0.46, PAPER, 0.5 },
		{ 0.27, 0.36, 0.46, 0.44, Theme.Plum, 0.5 },
		{ 0.46, 0.3, 0.09, 0.56, PAPER, 0.4 },
		{ 0.1, 0.44, 0.2, 0.2, PAPER, 0.15, 45 },
		{ 0.7, 0.44, 0.2, 0.2, PAPER, 0.15, 45 },
	},
	Gem = {
		{ 0.22, 0.22, 0.56, 0.56, PAPER, 0.12, 45 },
		{ 0.34, 0.34, 0.32, 0.32, Theme.Honey, 0.12, 45 },
	},
}

local function draw(holder: Frame, name: string)
	for index, shape in ICONS[name] or {} do
		local part = Kit.new("Frame", {
			Position = UDim2.fromScale(shape[1], shape[2]),
			Size = UDim2.fromScale(shape[3], shape[4]),
			BackgroundColor3 = shape[5],
			Rotation = shape[7] or 0,
			ZIndex = index,
			Parent = holder,
		})
		Kit.new("UICorner", { CornerRadius = UDim.new(shape[6], 0), Parent = part })
	end
end

local function hintLabel(parent: Instance): TextLabel
	local label = Kit.Label({
		Name = "Hint",
		Heading = true,
		TextSize = 12,
		BackgroundColor3 = Theme.Card,
		BackgroundTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(22, 18),
		ZIndex = 6,
		Visible = false,
		Parent = parent,
	})
	Kit.Corner(label)
	return label
end

local BoardingView = {}

function BoardingView.new(root: Frame, kinds: { string }, actions: Actions)
	local view = {}
	local fight = Kit.Box({ Name = "Boarding", Size = UDim2.fromScale(1, 1), Visible = false, Parent = root })

	-- Who goes with the next wave
	type Chip = { Key: Kit.Key, Count: TextLabel, Hint: TextLabel }
	local chips: { [string]: Chip } = {}
	for _, kind in kinds do
		local key = Kit.Key({ Name = kind, Color = Theme.Plum, Radius = 12, Parent = fight }, function()
			actions.Toggle(kind)
		end)
		local icon = Kit.Box({
			Name = "Icon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.42, 0.46),
			Size = UDim2.fromOffset(30, 30),
			Parent = key.Face,
		})
		draw(icon, kind)
		local count = Kit.Label({
			Name = "Count",
			Heading = true,
			TextSize = 14,
			TextColor3 = Theme.OnColor,
			BackgroundColor3 = Theme.Shade,
			BackgroundTransparency = 0.15,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, 2, 1, 2),
			Size = UDim2.fromOffset(20, 18),
			ZIndex = 5,
			Parent = key.Face,
		})
		Kit.Corner(count, 8)
		chips[kind] = { Key = key, Count = count, Hint = hintLabel(key.Root) }
	end

	local board = Kit.Key({ Name = "Board", Color = Theme.Plum, Radius = 18, Parent = fight }, actions.Board)
	local boardIcon = Kit.Box({
		Name = "Icon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.38),
		Size = UDim2.fromOffset(28, 28),
		Parent = board.Face,
	})
	draw(boardIcon, "Board")
	local boardText = Kit.Label({
		Name = "Text",
		Heading = true,
		Text = "Board",
		TextSize = 14,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(0, 0, 1, -21),
		Size = UDim2.new(1, 0, 0, 18),
		Parent = board.Face,
	})
	local boardWait = Kit.Label({
		Name = "Seconds",
		Heading = true,
		TextSize = 24,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromScale(0, 0),
		Size = UDim2.fromScale(1, 0.72),
		Visible = false,
		Parent = board.Face,
	})
	local boardHint = hintLabel(board.Root)

	local home = Kit.Key({
		Name = "Home",
		Text = "Call home",
		TextSize = 14,
		Color = Theme.Stone,
		Radius = 12,
		Parent = fight,
	}, actions.Home)
	local homeHint = hintLabel(home.Root)
	home.Root.Visible = false

	-- The gemstones: a line that fills while somebody holds on to one
	type LineView = { Root: Frame, Fill: Frame, Text: TextLabel, On: boolean }
	local lines: { LineView } = {}
	for index = 1, 2 do
		local line = Kit.Panel({ Name = "Line" .. index, Visible = false, Parent = fight })
		-- It fills inside the wooden edge
		local inside = Kit.Box({
			Name = "Inside",
			Position = UDim2.fromOffset(4, 4),
			Size = UDim2.new(1, -8, 1, -8),
			Parent = line,
		})
		local fill = Kit.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), Parent = inside })
		Kit.Corner(fill, 5)
		local gem = Kit.Box({
			Name = "Gem",
			Position = UDim2.new(0, 7, 0.5, -11),
			Size = UDim2.fromOffset(22, 22),
			ZIndex = 2,
			Parent = line,
		})
		draw(gem, "Gem")
		lines[index] = {
			Root = line,
			Fill = fill,
			On = false,
			Text = Kit.Label({
				Name = "Text",
				Heading = true,
				TextSize = 15,
				TextColor3 = Theme.OnColor,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(35, 0),
				Size = UDim2.new(1, -43, 1, 0),
				ZIndex = 3,
				Parent = line,
			}),
		}
	end

	-- Barracks
	local shade: TextButton = Kit.new("TextButton", {
		Name = "Shade",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 10,
		Visible = false,
		Parent = root,
	})
	Kit.Dim(shade, 0.5)
	local sheet = Kit.Panel({ Name = "Barracks", Carved = true, Active = true, Parent = shade })
	local title = Kit.Label({
		Name = "Title",
		Heading = true,
		TextSize = 23,
		Position = UDim2.fromOffset(18, 10),
		Size = UDim2.new(1, -80, 0, 28),
		Parent = sheet,
	})
	local sub = Kit.Label({
		Name = "Sub",
		TextSize = 13,
		TextColor3 = Theme.TextSoft,
		TextWrapped = true,
		Position = UDim2.fromOffset(18, 38),
		Size = UDim2.new(1, -80, 0, 18),
		Parent = sheet,
	})
	Kit.Key({
		Name = "Close",
		Icon = "Close",
		Color = Theme.Stone,
		Position = UDim2.new(1, -54, 0, 10),
		Size = UDim2.fromOffset(44, 44),
		Parent = sheet,
	}, actions.Close)
	local list: ScrollingFrame = Kit.new("ScrollingFrame", {
		Name = "List",
		BackgroundTransparency = 1,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = Theme.Edge,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		CanvasSize = UDim2.fromOffset(0, #kinds * 82 - 6),
		Position = UDim2.fromOffset(12, 64),
		Size = UDim2.new(1, -24, 1, -74),
		Parent = sheet,
	})
	type RowView = { Name: TextLabel, Text: TextLabel, Cost: TextLabel, Train: Kit.Key }
	local rows: { [string]: RowView } = {}
	for index, kind in kinds do
		local row = Kit.new("Frame", {
			Name = kind,
			BackgroundColor3 = Theme.Well,
			Position = UDim2.fromOffset(0, (index - 1) * 82),
			Size = UDim2.new(1, -6, 0, 76),
			Parent = list,
		})
		Kit.Corner(row)
		local round = Kit.new("Frame", {
			BackgroundColor3 = Theme.Plum,
			Position = UDim2.new(0, 8, 0.5, -24),
			Size = UDim2.fromOffset(48, 48),
			Parent = row,
		})
		Kit.Corner(round, 14)
		draw(Kit.Box({ Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(36, 36), Parent = round }), kind)
		rows[kind] = {
			Name = Kit.Label({
				Name = "Name",
				Heading = true,
				TextSize = 16,
				Position = UDim2.fromOffset(66, 6),
				Size = UDim2.new(1, -152, 0, 18),
				Parent = row,
			}),
			Text = Kit.Label({
				Name = "Text",
				TextSize = 12,
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				Position = UDim2.fromOffset(66, 25),
				Size = UDim2.new(1, -152, 0, 28),
				Parent = row,
			}),
			Cost = Kit.Label({
				Name = "Cost",
				TextSize = 12,
				TextColor3 = Theme.TextSoft,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(66, 54),
				Size = UDim2.new(1, -152, 0, 16),
				Parent = row,
			}),
			Train = Kit.Key({
				Name = "Train",
				Text = "Train",
				TextSize = 16,
				Color = Theme.Leaf,
				Position = UDim2.new(1, -80, 0.5, -23),
				Size = UDim2.fromOffset(72, 46),
				Parent = row,
			}, function()
				actions.Train(kind)
			end),
		}
	end

	local fitting = 2 -- lines that fit

	-- `hints`: name of the key for "Board", "Home" and every kind; nil on a touch screen
	function view.Apply(place: BoardingLayout.Boarding, w: number, h: number, hints: { [string]: string }?)
		Layout.Place(board.Root, place.Board)
		Layout.Place(home.Root, place.Home)
		for index, kind in kinds do
			Layout.Place(chips[kind].Key.Root, place.Kinds[index])
		end
		fitting = #place.Lines
		for index, line in lines do
			local at = place.Lines[index] or place.Lines[1]
			Layout.Place(line.Root, at)
			line.Text.TextSize = if at.W < 330 then 13 else 15
		end
		Layout.Place(sheet, BoardingLayout.Barracks(w, h))
		local function hint(label: TextLabel, name: string)
			local text = if hints then hints[name] else nil
			label.Visible = text ~= nil
			label.Text = text or ""
			label.Size = UDim2.fromOffset(math.max(20, #(text or "") * 9 + 6), 18)
		end
		hint(boardHint, "Board")
		hint(homeHint, "Home")
		for _, kind in kinds do
			hint(chips[kind].Hint, kind)
		end
	end

	function view.SetVisible(on: boolean)
		fight.Visible = on
	end

	function view.SetKind(kind: string, count: number, picked: boolean)
		local chip = chips[kind]
		local text = tostring(count)
		if chip.Count.Text ~= text then
			chip.Count.Text = text
		end
		chip.Key.SetEnabled(picked and count > 0)
		chip.Key.SetFocus(picked and count > 0)
	end

	local wasReady = false
	-- `wait`: seconds until the ropes are ready
	function view.SetBoard(ready: boolean, wait: number, near: boolean)
		board.SetEnabled(ready)
		board.SetFocus(ready and near)
		boardWait.Visible = wait > 0
		boardIcon.Visible = wait <= 0
		if wait > 0 then
			boardWait.Text = tostring(math.ceil(wait))
		end
		boardText.Text = if near or wait > 0 then "Board" else "Too far"
		if ready and near and not wasReady then
			Kit.Bump(board.Root, 0.12)
		end
		wasReady = ready and near
	end

	function view.SetAway(away: number)
		home.Root.Visible = away > 0
		home.SetText(`Home ({away})`)
	end

	-- The first line is about the player's own gem: where only one fits, it wins.
	function view.SetLine(index: number, line: Line?)
		local one = lines[index]
		if index > fitting and lines[1].On then
			line = nil
		end
		one.Root.Visible = line ~= nil
		if line then
			one.Text.Text = line.Text
			one.Fill.BackgroundColor3 = line.Color
			one.Fill.Size = UDim2.fromScale(math.clamp(line.Share or 0, 0, 1), 1)
			one.Fill.Visible = (line.Share or 0) > 0.01
			if not one.On then
				Kit.Bump(one.Root, 0.08)
			end
		end
		one.On = line ~= nil
	end

	function view.ShowBarracks(have: number, room: number, courses: { Course }?)
		shade.Visible = courses ~= nil
		if courses == nil then
			return
		end
		title.Text = "Barracks"
		sub.Text = `{have} of {room} soldiers. After a fight they all come home.`
		for _, course in courses do
			local row = rows[course.Kind]
			row.Name.Text = `{course.Name}: {course.Have}`
			row.Text.Text = course.Text
			row.Cost.Text = course.Why or course.Cost
			row.Cost.TextColor3 = if course.Why then Theme.Bad else Theme.TextSoft
			row.Train.SetEnabled(course.Can)
		end
	end

	view.SheetFirst = rows[kinds[1]].Train.Root
	return view
end

return BoardingView
