--!strict
-- Small pieces that several of the kingdom's screens share: rows of icons and words, costs, the bar of goods.
local CityWords = require(script.Parent.CityWords)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)

export type Item = { Icon: string?, Text: string?, Color: Color3? }

local Pieces = {}

Pieces.Good = Theme.Good
Pieces.Bad = Theme.Bad

-- About how wide a word is; both fonts run close to this.
function Pieces.Width(text: string, size: number): number
	return math.ceil(#text * size * 0.57) + 2
end

-- Icons and words one after the other from the left; a new line where the room ends. Returns the height used.
function Pieces.Row(parent: Instance, items: { Item }, x: number, y: number, width: number, size: number): number
	local line, at = 0, 0
	local icon = size + 4
	local height = icon + 2
	for _, item in items do
		local wide = if item.Icon then icon + 2 else Pieces.Width(item.Text or "", size) + 3
		if at > 0 and at + wide > width then
			line += 1
			at = 0
		end
		if item.Icon then
			Kit.Icon(item.Icon, {
				Position = UDim2.fromOffset(x + at, y + line * height),
				Size = UDim2.fromOffset(icon, icon),
				Parent = parent,
			})
		else
			Kit.Label({
				Text = item.Text,
				TextSize = size,
				TextColor3 = item.Color or Theme.Text,
				Position = UDim2.fromOffset(x + at, y + line * height),
				Size = UDim2.fromOffset(math.min(wide, width), icon),
				Parent = parent,
			})
		end
		at += wide
	end
	return (line + 1) * height
end

-- "12 [wood] 3 [stone]", what is short in red. With `have` it says "3/12".
function Pieces.CostItems(parts: { CityWords.CostPart }, have: boolean?): { Item }
	local items: { Item } = {}
	for _, part in parts do
		table.insert(items, { Icon = part.Good })
		local amount = CityWords.Number(math.ceil(part.Amount - 1e-6))
		table.insert(items, {
			Text = if have and part.Short then `{CityWords.Number(part.Have)}/{amount} ` else `{amount} `,
			Color = if part.Short then Pieces.Bad else Theme.Text,
		})
	end
	if #items == 0 then
		table.insert(items, { Text = "Free", Color = Pieces.Good })
	end
	return items
end

-- How wide a row is on one line.
function Pieces.RowWidth(items: { Item }, size: number): number
	local wide = 0
	for _, item in items do
		wide += if item.Icon then size + 6 else Pieces.Width(item.Text or "", size) + 3
	end
	return wide
end

-- A price on one line, whatever the width: "3/12" where there is room for it, else "12", still red, and smaller words
-- when that is too wide as well.
function Pieces.CostLine(
	parent: Instance,
	parts: { CityWords.CostPart },
	x: number,
	y: number,
	width: number,
	size: number
): number
	local items = Pieces.CostItems(parts, true)
	if Pieces.RowWidth(items, size) > width then
		items = Pieces.CostItems(parts)
		for _, item in items do
			item.Text = if item.Text then string.gsub(item.Text, "%s+$", "") else nil
		end
		while size > 10 and Pieces.RowWidth(items, size) > width do
			size -= 1
		end
	end
	return Pieces.Row(parent, items, x, y, math.max(width, Pieces.RowWidth(items, size)), size)
end

function Pieces.FlowItems(flow: CityWords.Flow): { Item }
	local items: { Item } = {}
	for _, part in flow.From do
		table.insert(items, { Text = CityWords.Rate(part.Rate) })
		table.insert(items, { Icon = part.Good })
	end
	if flow.To then
		if #items > 0 then
			table.insert(items, { Icon = "Into" })
		end
		table.insert(items, { Text = CityWords.Rate(flow.To.Rate) })
		table.insert(items, { Icon = flow.To.Good })
		table.insert(items, { Text = "a minute", Color = Theme.TextSoft })
	elseif #items > 0 then
		table.insert(items, { Text = "a minute", Color = Theme.TextSoft })
	end
	return items
end

-- A button without a look of its own over the whole of `parent`.
function Pieces.Touch(parent: Instance, name: string, onPress: () -> ()): TextButton
	local button: TextButton = Kit.new("TextButton", {
		Name = name,
		Text = "",
		BackgroundTransparency = 1,
		Selectable = false,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
		Parent = parent,
	})
	button.Activated:Connect(function()
		onPress()
	end)
	return button
end

-- A key in the row at the foot of the screen: a round of wood or stone, the picture standing on it, the word across its
-- lower edge.
function Pieces.FitTile(key: Kit.Key, where: Layout.Rect)
	local icon, label, base, ring = key.Icon, key.Label, key.Base, key.Ring
	if icon == nil or label == nil then
		return
	end
	local small = where.W < 56
	label.TextWrapped = false
	label.TextSize = if small then 12 elseif where.W < 90 then 14 else 17
	label.Size = UDim2.new(1, 24, 0, label.TextSize)
	if base then
		local across = math.min(where.W, where.H - 4)
		local size = math.round(across * 0.66)
		base.AnchorPoint = Vector2.new(0.5, 0)
		base.Position = UDim2.fromScale(0.5, 0)
		base.Size = UDim2.fromOffset(across, across)
		if ring then
			ring.AnchorPoint = Vector2.new(0.5, 0)
			ring.Position = UDim2.new(0.5, 0, 0, 4)
			ring.Size = UDim2.fromOffset(across - 8, across - 8)
		end
		icon.Size = UDim2.fromOffset(size, size)
		icon.Position = UDim2.new(0.5, 0, 0, math.round(across * 0.46))
		label.Position = UDim2.new(0, -12, 0, where.H - label.TextSize - 1)
	else
		local size = if small then 24 else 28
		icon.Size = UDim2.fromOffset(size, size)
		icon.Position = UDim2.new(0.5, 0, 0.5, -8)
		label.Position = UDim2.new(0, -12, 0.5, if small then 5 else 7)
	end
end

-- Coins and the few goods that matter now, each with an arrow for where it is going. All of it is one button.
export type GoodsBar = {
	Root: Frame,
	Apply: (where: Layout.Rect, count: number) -> (),
	Set: (chips: { CityWords.Chip }) -> (),
}
type ChipParts = { Root: Frame, Icon: Frame, Amount: TextLabel, Arrow: Frame, Bar: Kit.Bar }

function Pieces.GoodsBar(parent: Instance, onPress: () -> ()): GoodsBar
	local panel = Kit.Panel({ Name = "Goods", Piece = "Beam", BackgroundColor3 = Theme.Edge, Parent = parent })
	local parts: { ChipParts } = {}
	local width, count = 0, 0
	Pieces.Touch(panel, "Open", onPress)

	local function part(index: number): ChipParts
		local known = parts[index]
		if known then
			return known
		end
		local root = Kit.Box({ Name = `Chip{index}`, Parent = panel })
		local new: ChipParts = {
			Root = root,
			Icon = Kit.Box({
				Name = "Icon",
				Position = UDim2.new(0, 0, 0.5, -14),
				Size = UDim2.fromOffset(28, 28),
				Parent = root,
			}),
			Amount = Kit.Label({
				Name = "Amount",
				Heading = true,
				TextSize = 15,
				Position = UDim2.new(0, 33, 0.5, -15),
				Size = UDim2.new(1, -33, 0, 20),
				Parent = root,
			}),
			Arrow = Kit.Box({
				Name = "Arrow",
				Position = UDim2.new(1, -12, 0.5, 4),
				Size = UDim2.fromOffset(11, 11),
				Parent = root,
			}),
			Bar = Kit.Bar({
				Name = "Bar",
				Position = UDim2.new(0, 33, 0.5, 7),
				Size = UDim2.new(1, -48, 0, 5),
				BackgroundColor3 = Theme.Shade,
				Parent = root,
			}, Theme.Leaf),
		}
		Kit.Outline(new.Amount, 1.5)
		parts[index] = new
		return new
	end

	local function arrange()
		local inset = if width < 340 then 28 else 34 -- the iron at both ends
		if width < 300 then
			inset = 25
		end
		local room = width - inset * 2
		local each = room / math.max(1, count)
		for index, chip in parts do
			chip.Root.Position = UDim2.fromOffset(math.round(inset + (index - 1) * each), 0)
			chip.Root.Size = UDim2.new(0, math.round(each) - 3, 1, 0)
			chip.Root.Visible = index <= count
			-- Side by side with little room the picture gives way to the number
			local size = if each < 52 then 20 elseif each < 72 then 23 else 28
			chip.Icon.Size = UDim2.fromOffset(size, size)
			chip.Icon.Position = UDim2.new(0, 0, 0.5, -size / 2 - (if each < 72 then 2 else 0))
			chip.Amount.TextSize = if each < 52 then 12 elseif each < 72 then 13 else 15
			chip.Amount.Position = UDim2.new(0, size + 3, 0.5, -15)
			chip.Amount.Size = UDim2.new(1, -size - 3, 0, 20)
			chip.Bar.Root.Position = UDim2.new(0, size + 3, 0.5, 7)
			chip.Bar.Root.Size = UDim2.new(1, -size - (if each < 52 then 4 else 17), 0, 5)
			chip.Arrow.Position = if each < 52 then UDim2.new(0, -2, 0.5, 6) else UDim2.new(1, -12, 0.5, 4)
		end
	end

	return {
		Root = panel,
		Apply = function(where: Layout.Rect, _most: number)
			width = where.W
			Layout.Place(panel, where)
			arrange()
		end,
		Set = function(chips: { CityWords.Chip })
			for index, chip in chips do
				local shown = part(index)
				Icons.Draw(shown.Icon, chip.Good)
				shown.Amount.Text = CityWords.Number(chip.Amount)
				shown.Amount.TextColor3 = if chip.Low then Theme.Bad else Theme.Text
				-- Red only where it hurts: a full store that is being used is no trouble
				if chip.Trend == "Rising" or (chip.Trend == "Falling" and not chip.Full) then
					Icons.Draw(shown.Arrow, chip.Trend)
				else
					Icons.Draw(shown.Arrow, "")
				end
				shown.Bar.Root.Visible = chip.Limit > 0
				shown.Bar.Set(
					if chip.Limit > 0 then chip.Amount / chip.Limit else 0,
					if chip.Low then Theme.Berry elseif chip.Full then Theme.Honey else Theme.Good
				)
			end
			if count ~= #chips then
				count = #chips
				arrange()
			end
		end,
	}
end

-- Three empty-looking parts of a scrolling list, the same everywhere.
function Pieces.List(parent: Instance, name: string): ScrollingFrame
	return Kit.new("ScrollingFrame", {
		Name = name,
		BackgroundTransparency = 1,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = Theme.Edge,
		CanvasSize = UDim2.new(),
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		Selectable = false,
		Parent = parent,
	})
end

return Pieces
