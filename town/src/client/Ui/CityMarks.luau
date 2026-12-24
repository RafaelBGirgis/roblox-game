--!strict
-- What building mode draws over the view of a district: soft dots on cells, a ring at the pointer, the size of the thing
-- in hand, signs over buildings, a hand that shows how it goes, and what jumps out of the rock. All of it is only
-- drawn; CityController finds out what a finger means.
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)

export type Dot = { Position: Vector2, Size: number, Color: Color3, Transparency: number }
export type Footprint = {
	Low: Vector2, -- corners on screen, layout pixels
	High: Vector2,
	Plate: boolean, -- draw the size; only where the view is straight on
	Good: boolean,
	Text: string?,
	DigOut: string?, -- the key that makes room, with its words
}
export type Look = "Broken" | "Road" | "Rise" | "Focus"
export type Marker = { Position: Vector2, Look: Look }

local LOOKS: { [string]: { Icon: string, Color: Color3 } } = {
	Broken = { Icon = "Alert", Color = Theme.Berry },
	Road = { Icon = "Road", Color = Theme.Berry },
	Rise = { Icon = "Up", Color = Theme.Leaf },
	Focus = { Icon = "House", Color = Theme.Honey },
}
local KEY_H = 44
local BUBBLE_H = 26

local CityMarks = {}

function CityMarks.new(root: Frame, onDigOut: () -> ())
	local view = {}
	local free: Layout.Rect? = nil
	local input = "Touch"

	local drawings = Kit.Box({ Name = "Marks", Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = root })

	-- Dots
	local dots: { Frame } = {}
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
				Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = frame })
				dots[index] = frame
			end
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
	Kit.Corner(plate, 10)
	local plateEdge = Kit.Stroke(plate, Theme.Leaf, 3)
	local bubble = Kit.new("Frame", {
		Name = "Reason",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Theme.Berry,
		Visible = false,
		ZIndex = 5,
		Parent = drawings,
	})
	Kit.Corner(bubble, 9)
	local bubbleText = Kit.Label({
		Name = "Text",
		TextSize = 13,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = bubble,
	})
	local digOut = Kit.Key({
		Name = "DigOut",
		Icon = "Dig",
		IconSize = 22,
		Text = "Dig it out",
		TextSize = 16,
		Color = Theme.Persimmon,
	}, onDigOut)
	digOut.Root.Visible = false
	digOut.Root.ZIndex = 6
	digOut.Root.Parent = drawings

	function view.SetFootprint(info: Footprint?)
		plate.Visible = info ~= nil and info.Plate
		bubble.Visible = info ~= nil and info.Text ~= nil
		digOut.Root.Visible = info ~= nil and info.DigOut ~= nil
		local area = free
		if info == nil or area == nil then
			return
		end
		local size = info.High - info.Low
		local color = if info.Good then Theme.Leaf else Theme.Berry
		plate.Position = UDim2.fromOffset(info.Low.X, info.Low.Y)
		plate.Size = UDim2.fromOffset(size.X, size.Y)
		plate.BackgroundColor3 = color
		plateEdge.Color = color
		if info.Text == nil then
			return
		end
		-- Words and key under the thing, or over it when there is no room below; never off the screen
		local text = info.Text
		local width = math.min(area.W - 8, #text * 7 + 24)
		local keyW = 138 + (if input == "Touch" then 0 else 14)
		local tall = BUBBLE_H + (if info.DigOut then KEY_H + 6 else 0)
		local y = info.High.Y + 8
		if y + tall > area.Y + area.H then
			y = math.max(area.Y, info.Low.Y - 8 - tall)
		end
		local middle = (info.Low.X + info.High.X) / 2
		local function center(w: number): number
			return math.clamp(middle, area.X + w / 2 + 2, math.max(area.X + w / 2 + 2, area.X + area.W - w / 2 - 2))
		end
		bubbleText.Text = text
		bubble.Position = UDim2.fromOffset(center(width), y)
		bubble.Size = UDim2.fromOffset(width, BUBBLE_H)
		if info.DigOut then
			digOut.SetText(info.DigOut)
			digOut.Root.AnchorPoint = Vector2.new(0.5, 0)
			digOut.Root.Position = UDim2.fromOffset(center(keyW), y + BUBBLE_H + 6)
			digOut.Root.Size = UDim2.fromOffset(keyW, KEY_H)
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
			sign.Size = UDim2.fromOffset(28, 28)
			sign.BackgroundTransparency = 0.1
			sign.BackgroundColor3 = LOOKS[marker.Look].Color
			edge.Color = Theme.OnColor
			Icons.Draw(icon, LOOKS[marker.Look].Icon)
		end
		for index = #wanted + 1, #pool do
			pool[index].Visible = false
		end
	end

	function view.Clear()
		view.SetFootprint(nil)
		view.SetRing(nil, 0, Theme.OnColor)
		view.SetHand(nil, false)
		view.SetDots({})
		view.SetMarkers({})
	end

	function view.Apply(area: Layout.Rect, newInput: "Touch" | "Gamepad" | "Keys")
		free, input = area, newInput
	end

	return view
end

return CityMarks
