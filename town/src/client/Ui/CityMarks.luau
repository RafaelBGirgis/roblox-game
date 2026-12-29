--!strict
-- What building mode draws over the view of a district: soft dots on cells, a ring at the pointer, the size of the thing
-- in hand, signs over buildings, a hand that shows how it goes, and what jumps out of the rock. All of it is only
-- drawn; CityController finds out what a finger means.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityReach = require(script.Parent.CityReach)
local CityUiConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.CityUiConfig)
local Icons = require(script.Parent.Icons)
local KingdomTypes = require(ReplicatedStorage:WaitForChild("Shared").KingdomTypes)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)

export type Dot = { Position: Vector2, Size: number, Color: Color3, Transparency: number, Square: boolean? }
export type Footprint = {
	Low: Vector2, -- corners on screen, layout pixels
	High: Vector2,
	Plate: boolean, -- draw the size; only where the view is straight on
	Good: boolean,
	Calm: boolean?, -- nothing is wrong, it only takes a while
	Warn: boolean?, -- it can stand there, and lacks something
	Text: string?,
	Help: { Icon: string, Text: string }?, -- a key that puts right what is wrong: digs, or lays a floor
}
-- The last six are for check mode and for plans: how a building does, a site, and a plan that is not begun
export type Look = "Broken" | "Road" | "Rise" | "Focus" | "Fine" | "Slow" | "Stopped" | "Waiting" | "Site" | "Plan"
-- `Icon` instead of the look's own: what it lacks; `Size` in pixels, 28 without one
export type Marker = { Position: Vector2, Look: Look, Icon: string?, Size: number? }
export type Line = { From: Vector2, To: Vector2, Pale: number } -- of the grid; `Pale` 0 .. 1 towards the rim

local LOOKS: { [string]: { Icon: string, Color: Color3 } } = {
	Broken = { Icon = "Alert", Color = Theme.Berry },
	Road = { Icon = "Road", Color = Theme.Berry },
	Rise = { Icon = "Up", Color = Theme.Leaf },
	Focus = { Icon = "House", Color = Theme.Honey },
	Fine = { Icon = "Check", Color = Theme.Leaf },
	Slow = { Icon = "Alert", Color = Theme.Honey },
	Stopped = { Icon = "Alert", Color = Theme.Berry },
	Waiting = { Icon = "Alert", Color = Theme.Sky },
	Site = { Icon = "Hammer", Color = Theme.Stone },
	Plan = { Icon = "Plus", Color = Theme.Sky:Lerp(Theme.OnColor, 0.25) },
}
local KEY_H = 44
local BUBBLE_H = 26

local CLEAR = 4 -- pixels between words and a key that lies on the view

local CityMarks = {}

-- The keys and words that lie on the view of a district (Ui/CityLayout): bubbles and hints keep clear of them. `shown`
-- says which of those that come and go are there now; without it all of them count.
function CityMarks.Taken(layout: any, shown: { [string]: boolean }?): { Layout.Rect }
	local taken: { Layout.Rect } = {}
	for _, rect in layout.Corner or {} do
		table.insert(taken, rect)
	end
	if layout.Compass then
		table.insert(taken, layout.Compass)
	end
	for _, name in { "Check", "Plans", "Digging" } do
		local rect = layout[name]
		if rect and rect.W > 0 and rect.H > 0 and (shown == nil or shown[name]) then
			table.insert(taken, rect)
		end
	end
	return taken
end

local function lies(x: number, y: number, w: number, h: number, taken: { Layout.Rect }): boolean
	for _, rect in taken do
		if
			x < rect.X + rect.W + CLEAR
			and x + w + CLEAR > rect.X
			and y < rect.Y + rect.H + CLEAR
			and y + h + CLEAR > rect.Y
		then
			return true
		end
	end
	return false
end

-- A box as near as can be to where it is wanted, inside the view and on none of the keys that lie on it. The nearest
-- such place has the box against an edge of the view or of a key, so those are all there is to try. Returns its top
-- left corner, and whether it is clear of everything: if nothing is, the place that was wanted, on the view.
function CityMarks.Clear(
	area: Layout.Rect,
	taken: { Layout.Rect },
	x: number,
	y: number,
	w: number,
	h: number
): (number, number, boolean)
	local right, bottom = area.X + area.W - w, area.Y + area.H - h
	x = math.clamp(x, area.X, math.max(area.X, right))
	y = math.clamp(y, area.Y, math.max(area.Y, bottom))
	if not lies(x, y, w, h, taken) then
		return x, y, true
	end
	local xs, ys = { x, area.X, right }, { y, area.Y, bottom }
	for _, rect in taken do
		table.insert(xs, rect.X + rect.W + CLEAR)
		table.insert(xs, rect.X - CLEAR - w)
		table.insert(ys, rect.Y + rect.H + CLEAR)
		table.insert(ys, rect.Y - CLEAR - h)
	end
	local bestX, bestY, least = x, y, math.huge
	for _, tryX in xs do
		if tryX < area.X or tryX > right then
			continue
		end
		for _, tryY in ys do
			local far = math.abs(tryX - x) + math.abs(tryY - y)
			if far < least and tryY >= area.Y and tryY <= bottom and not lies(tryX, tryY, w, h, taken) then
				bestX, bestY, least = tryX, tryY, far
			end
		end
	end
	return bestX, bestY, least < math.huge
end

-- Of some places for a box, the one it has to leave least to be clear of the keys, the first of them when in doubt.
-- Returns where it goes, and whether that is clear.
function CityMarks.Beside(
	area: Layout.Rect,
	taken: { Layout.Rect },
	places: { Vector2 },
	w: number,
	h: number
): (number, number, boolean)
	local bestX, bestY, least = 0, 0, math.huge
	for index, place in places do
		local x, y, clear = CityMarks.Clear(area, taken, place.X, place.Y, w, h)
		local far = math.abs(x - place.X) + math.abs(y - place.Y) + index
		if clear and far < least then
			bestX, bestY, least = x, y, far
		end
	end
	if least < math.huge then
		return bestX, bestY, true
	end
	local x, y = CityMarks.Clear(area, {}, places[1].X, places[1].Y, w, h)
	return x, y, false
end

function CityMarks.new(root: Frame, onHelp: () -> ())
	local view = {}
	local free: Layout.Rect? = nil
	local keys: { Layout.Rect } = {} -- what lies on it
	local input = "Touch"

	local drawings = Kit.Box({ Name = "Marks", Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = root })

	-- The grid of cells, softly, around what is in hand
	local gridBox = Kit.Box({ Name = "Grid", Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = drawings })
	local lines: { Frame } = {}
	local linesShown = 0
	function view.SetGrid(wanted: { Line })
		for index, line in wanted do
			local frame = lines[index]
			if frame == nil then
				frame = Kit.new("Frame", {
					Name = "Line",
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = Theme.OnColor,
					Parent = gridBox,
				})
				Kit.new("UIGradient", {
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.85),
						NumberSequenceKeypoint.new(0.3, 0),
						NumberSequenceKeypoint.new(0.7, 0),
						NumberSequenceKeypoint.new(1, 0.85),
					}),
					Parent = frame,
				})
				lines[index] = frame
			end
			local way = line.To - line.From
			local middle = (line.From + line.To) / 2
			frame.Visible = true
			frame.Position = UDim2.fromOffset(middle.X, middle.Y)
			frame.Size = UDim2.fromOffset(way.Magnitude, 1.5)
			frame.Rotation = math.deg(math.atan2(way.Y, way.X))
			frame.BackgroundTransparency = 0.45 + 0.45 * line.Pale
		end
		for index = #wanted + 1, linesShown do
			lines[index].Visible = false
		end
		linesShown = #wanted
	end

	-- Dots
	local dots: { Frame } = {}
	local rounds: { UICorner } = {}
	local ROUND, SQUARE = UDim.new(0.5, 0), UDim.new(0.2, 0)
	local dotsShown = 0
	function view.SetDots(wanted: { Dot })
		for index, dot in wanted do
			local frame = dots[index]
			if frame == nil then
				frame = Kit.new("Frame", {
					Name = "Dot",
					AnchorPoint = Vector2.new(0.5, 0.5),
					ZIndex = 1,
					Parent = drawings,
				})
				rounds[index] = Kit.new("UICorner", { CornerRadius = ROUND, Parent = frame })
				dots[index] = frame
			end
			rounds[index].CornerRadius = if dot.Square then SQUARE else ROUND
			frame.Visible = true
			frame.Position = UDim2.fromOffset(dot.Position.X, dot.Position.Y)
			frame.Size = UDim2.fromOffset(dot.Size, dot.Size)
			frame.BackgroundColor3 = dot.Color
			frame.BackgroundTransparency = dot.Transparency
		end
		for index = #wanted + 1, dotsShown do
			dots[index].Visible = false
		end
		dotsShown = #wanted
	end

	-- The ring at the pointer
	local ring = Kit.new("Frame", {
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.OnColor,
		BackgroundTransparency = 0.8,
		Visible = false,
		ZIndex = 3,
		Parent = drawings,
	})
	Kit.new("UICorner", { CornerRadius = UDim.new(0.42, 0), Parent = ring })
	local ringEdge = Kit.Stroke(ring, Theme.OnColor, 3)
	function view.SetRing(at: Vector2?, size: number, color: Color3)
		ring.Visible = at ~= nil
		if at then
			ring.Position = UDim2.fromOffset(at.X, at.Y)
			ring.Size = UDim2.fromOffset(size, size)
			ringEdge.Color = color
		end
	end

	-- The size of the thing in hand
	local plate = Kit.new("Frame", {
		Name = "Footprint",
		BackgroundTransparency = 0.82,
		Visible = false,
		ZIndex = 2,
		Parent = drawings,
	})
	Kit.Corner(plate)
	local plateEdge = Kit.Stroke(plate, Theme.Leaf, 3)
	local bubble = Kit.new("Frame", {
		Name = "Reason",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Theme.Berry,
		Visible = false,
		ZIndex = 5,
		Parent = drawings,
	})
	Kit.Corner(bubble)
	local bubbleText = Kit.Label({
		Name = "Text",
		TextSize = 13,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = bubble,
	})
	local help = Kit.Key({
		Name = "Help",
		Icon = "Dig",
		IconSize = 24,
		Text = "Dig it out",
		TextSize = 16,
		Color = Theme.Persimmon,
	}, onHelp)
	help.Root.Visible = false
	help.Root.ZIndex = 6
	help.Root.Parent = drawings

	function view.SetFootprint(info: Footprint?)
		plate.Visible = info ~= nil and info.Plate
		bubble.Visible = info ~= nil and info.Text ~= nil
		help.Root.Visible = info ~= nil and info.Help ~= nil
		local area = free
		if info == nil or area == nil then
			return
		end
		local size = info.High - info.Low
		local color = if info.Warn
			then Theme.Persimmon
			elseif info.Good then Theme.Leaf
			elseif info.Calm then Theme.Sky
			else Theme.Berry
		bubble.BackgroundColor3 = color
		plate.Position = UDim2.fromOffset(info.Low.X, info.Low.Y)
		plate.Size = UDim2.fromOffset(size.X, size.Y)
		plate.BackgroundColor3 = color
		plateEdge.Color = color
		if info.Text == nil then
			return
		end
		-- Words and key under the thing, or over it, or beside it: never off the view, and never on the keys that lie
		-- on it
		local text = info.Text
		local keyW = if info.Help then 62 + #info.Help.Text * 9 else 0
		local width = math.min(area.W - 8, #text * 7 + 24)
		local middle = (info.Low + info.High) / 2
		-- Under the thing, over it, right of it, left of it
		local function beside(wide: number, tall: number): (number, number, boolean)
			return CityMarks.Beside(area, keys, {
				Vector2.new(middle.X - wide / 2, info.High.Y + 8),
				Vector2.new(middle.X - wide / 2, info.Low.Y - 8 - tall),
				Vector2.new(info.High.X + 8, middle.Y - tall / 2),
				Vector2.new(info.Low.X - 8 - wide, middle.Y - tall / 2),
			}, wide, tall)
		end
		local wide = math.min(area.W - 4, math.max(width, keyW))
		local x, y, clear = beside(wide, BUBBLE_H + (if info.Help then KEY_H + 6 else 0))
		local top = if info.Help then BUBBLE_H + 6 else 0
		if info.Help and not clear then
			-- A small view with many keys on it: the key alone says what to do
			wide = math.min(area.W - 4, keyW)
			x, y = beside(wide, KEY_H)
			top = 0
			bubble.Visible = false
		end
		bubbleText.Text = text
		bubble.Position = UDim2.fromOffset(x + wide / 2, y)
		bubble.Size = UDim2.fromOffset(math.min(width, wide), BUBBLE_H)
		if info.Help then
			help.SetText(info.Help.Text)
			if help.Icon then
				Icons.Draw(help.Icon, info.Help.Icon)
			end
			help.Root.AnchorPoint = Vector2.new(0.5, 0)
			help.Root.Position = UDim2.fromOffset(x + wide / 2, y + top)
			help.Root.Size = UDim2.fromOffset(math.min(keyW, wide), KEY_H)
		end
	end

	-- A hand, or a mouse, that shows how it goes
	local hand = Kit.Box({ Name = "Hand", ZIndex = 7, Visible = false, Parent = drawings })
	function view.SetHand(at: Vector2?, pressed: boolean)
		hand.Visible = at ~= nil
		if at then
			local touch = input == "Touch"
			local size = if pressed then 46 else 52
			Icons.Draw(hand, if touch then "Hand" else "Mouse")
			-- The fingertip is what points; a mouse stands beside the spot
			hand.Position = if touch
				then UDim2.fromOffset(at.X - size * 0.25, at.Y - size * 0.05)
				else UDim2.fromOffset(at.X + 6, at.Y + 6)
			hand.Size = UDim2.fromOffset(if touch then size else size * 0.72, size)
		end
	end

	-- One plain sentence with an arrow down to a place, or without one at the top of the view.
	local hint = Kit.Panel({
		Name = "Hint",
		Radius = 14,
		Edge = Theme.Honey,
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(250, 50),
		Visible = false,
		ZIndex = 6,
		Parent = drawings,
	})
	local hintText = Kit.Label({
		Name = "Text",
		Heading = true,
		TextSize = 15,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(10, 3),
		Size = UDim2.new(1, -20, 1, -6),
		Parent = hint,
	})
	local arrow = Kit.Arrow(drawings, 6)
	-- Where the hand is on its whole way over these points
	function view.HandWay(points: { Vector2 }): Layout.Rect
		local low, high = points[1], points[1]
		for _, point in points do
			low, high = low:Min(point), high:Max(point)
		end
		return { X = low.X - 13, Y = low.Y - 3, W = high.X - low.X + 13 + 43, H = high.Y - low.Y + 3 + 58 }
	end

	-- `card` is what lies unfolded over the view, and `way` where the hand goes, if anything.
	function view.SetHint(text: string?, at: Vector2?, lift: number, card: Layout.Rect?, way: Layout.Rect?)
		local area = free
		hint.Visible = text ~= nil and area ~= nil
		arrow.Visible = hint.Visible and at ~= nil
		if text == nil or area == nil then
			return
		end
		hintText.Text = text
		local taken = keys
		if card then
			taken = table.clone(keys)
			table.insert(taken, card)
		end
		-- Over the place it points at, or under it; without one at the top of the view. Clear of the keys on the view
		local width, tall = math.min(290, area.W - 6), 50
		local x, y = 0, 0
		if at then
			local places = {
				Vector2.new(at.X - width / 2, math.max(area.Y + 38, at.Y - 98)),
				Vector2.new(at.X - width / 2, at.Y + 40),
			}
			local clear = false
			if way then
				local more = table.clone(taken)
				table.insert(more, way)
				x, y, clear = CityMarks.Beside(area, more, places, width, tall)
			end
			if not clear then -- the keys matter more than the hand
				x, y = CityMarks.Beside(area, taken, places, width, tall)
			end
			arrow.Visible = y + tall <= at.Y
			arrow.Position = UDim2.fromOffset(at.X, math.max(at.Y - 4, y + tall + 42) + lift)
		else
			x, y =
				CityMarks.Beside(area, taken, { Vector2.new(area.X + (area.W - width) / 2, area.Y + 38) }, width, tall)
		end
		hint.Position = UDim2.fromOffset(x + width / 2, y)
		hint.Size = UDim2.fromOffset(width, tall)
	end

	-- Something jumps out of the rock and floats up.
	local popping = 0
	function view.Pop(at: Vector2, icon: string, text: string)
		local width = 44 + #text * 9
		local area = free
		if area then
			-- One above the other when several come at once
			at = Vector2.new(
				math.clamp(at.X, area.X + width / 2, math.max(area.X + width / 2, area.X + area.W - width / 2)),
				math.max(area.Y + 20, at.Y - popping * 38)
			)
		end
		popping += 1
		local pop = Kit.Panel({
			Name = "Pop",
			Radius = 16,
			Edge = Theme.Honey,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(at.X, at.Y),
			Size = UDim2.fromOffset(if text == "" then 36 else width, 34),
			ZIndex = 8,
			Parent = drawings,
		})
		Kit.Icon(icon, { Position = UDim2.fromOffset(6, 5), Size = UDim2.fromOffset(24, 24), Parent = pop })
		Kit.Label({
			Heading = true,
			Text = text,
			TextSize = 16,
			Position = UDim2.fromOffset(34, 0),
			Size = UDim2.new(1, -38, 1, 0),
			Parent = pop,
		})
		Kit.Bump(pop, 0.5)
		for index = 1, 6 do
			local angle = index / 6 * math.pi * 2
			local spark = Kit.new("Frame", {
				Name = "Spark",
				BackgroundColor3 = if index % 2 == 0 then Theme.Honey else Theme.OnColor,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(at.X, at.Y),
				Size = UDim2.fromOffset(9, 9),
				ZIndex = 7,
				Parent = drawings,
			})
			Kit.Corner(spark, 5)
			local tween = Kit.Tween(spark, 0.6, {
				Position = UDim2.fromOffset(at.X + math.cos(angle) * 52, at.Y + math.sin(angle) * 40),
				BackgroundTransparency = 1,
			})
			tween.Completed:Once(function()
				spark:Destroy()
			end)
		end
		task.delay(1.1, function()
			popping -= 1
			if pop.Parent then
				Kit.Tween(pop, 0.5, { Position = UDim2.fromOffset(at.X, at.Y - 46) })
				task.wait(0.5)
				pop:Destroy()
			end
		end)
	end

	-- Marked rock that nobody can get to (CityReach): a small dim red lock on some of its cells, over the chalk that
	-- the picture draws for every mark. `middle` says where a cell is on the screen.
	local locks: { Frame } = {}
	local locksShown = 0
	function view.SetStuck(
		state: KingdomTypes.KingdomState?,
		id: KingdomTypes.GridId,
		middle: (cell: number) -> Vector2?
	)
		local area = free
		local count = 0
		if state and area and state.Marks and state.Marks[id] then
			local size = CityUiConfig.StuckSignPixels
			for _, cell in CityReach.Signs(state, id, CityUiConfig.StuckSigns) do
				local at = middle(cell)
				if at == nil or at.X < area.X or at.X > area.X + area.W or at.Y < area.Y or at.Y > area.Y + area.H then
					continue
				end
				count += 1
				local lock = locks[count]
				if lock == nil then
					lock = Kit.new("Frame", {
						Name = "Stuck",
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundColor3 = Theme.Berry:Lerp(Theme.Shade, 0.25),
						BackgroundTransparency = 0.2,
						Size = UDim2.fromOffset(size, size),
						ZIndex = 1,
						Parent = drawings,
					})
					Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = lock })
					local icon = Kit.Box({
						Name = "Icon",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromScale(0.62, 0.62),
						Parent = lock,
					})
					Icons.Draw(icon, "Lock", Theme.OnColor)
					locks[count] = lock
				end
				lock.Visible = true
				lock.Position = UDim2.fromOffset(at.X, at.Y)
			end
		end
		for index = count + 1, locksShown do
			locks[index].Visible = false
		end
		locksShown = count
	end

	local pool: { Frame } = {}
	function view.SetMarkers(wanted: { Marker })
		for index, marker in wanted do
			local sign = pool[index]
			if sign == nil then
				sign = Kit.new("Frame", {
					Name = "Ring",
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = Theme.Leaf,
					Size = UDim2.fromOffset(28, 28),
					Parent = drawings,
				})
				Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = sign })
				Kit.new("UIStroke", {
					Name = "Edge",
					Color = Theme.OnColor,
					Thickness = 3,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Parent = sign,
				})
				Kit.Box({
					Name = "Icon",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(16, 16),
					Parent = sign,
				})
				pool[index] = sign
			end
			local icon = sign:FindFirstChild("Icon") :: Frame
			local edge = sign:FindFirstChild("Edge") :: UIStroke
			sign.Visible = true
			sign.Position = UDim2.fromOffset(marker.Position.X, marker.Position.Y)
			local size = marker.Size or 28
			sign.Size = UDim2.fromOffset(size, size)
			icon.Size = UDim2.fromOffset(math.round(size * 0.58), math.round(size * 0.58))
			edge.Thickness = if size < 24 then 2 else 3
			sign.BackgroundTransparency = 0.1
			sign.BackgroundColor3 = LOOKS[marker.Look].Color
			edge.Color = Theme.OnColor
			Icons.Draw(icon, marker.Icon or LOOKS[marker.Look].Icon)
		end
		for index = #wanted + 1, #pool do
			pool[index].Visible = false
		end
	end

	function view.Clear()
		view.SetFootprint(nil)
		view.SetRing(nil, 0, Theme.OnColor)
		view.SetHand(nil, false)
		view.SetHint(nil, nil, 0)
		view.SetDots({})
		view.SetGrid({})
		view.SetMarkers({})
		view.SetStuck(nil, "Chest", function(): Vector2?
			return nil
		end)
	end

	-- `taken` are the keys that lie on the view (CityMarks.Taken): what is said keeps clear of them.
	function view.Apply(area: Layout.Rect, newInput: "Touch" | "Gamepad" | "Keys", taken: { Layout.Rect }?)
		free, input = area, newInput
		keys = taken or keys
	end

	-- Which keys lie on the view now (CityMarks.Taken): some of them come and go.
	function view.SetTaken(taken: { Layout.Rect })
		keys = taken
	end

	return view
end

return CityMarks
