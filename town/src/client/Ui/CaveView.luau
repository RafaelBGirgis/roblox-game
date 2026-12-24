--!strict
-- What a cave adds to building mode: the tools, soft dots on rock that can be dug, a ring at the pointer, the size of
-- the thing in hand, a hand that shows how it goes, and what jumps out of the rock. CaveController decides all of it.
local Kit = require(script.Parent.Kit)
local Icons = require(script.Parent.Icons)
local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)

export type Actions = { Tool: (tool: Layout.Tool) -> (), Undo: () -> (), DigOut: () -> () }
export type Dot = { Position: Vector2, Size: number, Color: Color3, Transparency: number }
export type Footprint = {
	Low: Vector2, -- corners on screen, layout pixels
	High: Vector2,
	Good: boolean,
	Text: string?,
	DigOut: string?, -- the key that makes room, with its words
}

local TOOLS: { { Name: string, Icon: string, Keys: string, Pad: string } } = {
	{ Name = "Dig", Icon = "Dig", Keys = "G", Pad = "" },
	{ Name = "Fill", Icon = "Fill", Keys = "F", Pad = "" },
	{ Name = "Place", Icon = "House", Keys = "P", Pad = "" },
	{ Name = "Undo", Icon = "Undo", Keys = "Z", Pad = "Y" },
}
local KEY_H = 44
local BUBBLE_H = 26

local CaveView = {}

function CaveView.new(root: Frame, actions: Actions)
	local view = {}
	local free: Layout.Rect? = nil
	local input = "Touch"

	local drawings =
		Kit.Box({ Name = "Cave", Size = UDim2.fromScale(1, 1), ZIndex = 1, Visible = false, Parent = root })
	local controls =
		Kit.Box({ Name = "Tools", Size = UDim2.fromScale(1, 1), ZIndex = 3, Visible = false, Parent = root })

	-- Tools
	local keys: { [string]: Kit.Key } = {}
	local hints: { [string]: TextLabel } = {}
	for _, info in TOOLS do
		local key = Kit.Key({
			Name = info.Name,
			Icon = info.Icon,
			IconSize = 21,
			Text = info.Name,
			TextSize = 14,
			Stack = true,
			Color = if info.Name == "Undo" then Theme.Stone else Theme.Sky,
			Parent = controls,
		}, function()
			if info.Name == "Undo" then
				actions.Undo()
			else
				actions.Tool(info.Name :: Layout.Tool)
			end
		end)
		hints[info.Name] = Kit.Label({
			Name = "KeyHint",
			Heading = true,
			TextSize = 12,
			TextColor3 = Theme.OnColor,
			TextTransparency = 0.15,
			TextXAlignment = Enum.TextXAlignment.Right,
			Position = UDim2.fromOffset(0, 3),
			Size = UDim2.new(1, -8, 0, 12),
			ZIndex = 20,
			Parent = key.Face,
		})
		keys[info.Name] = key
	end

	local tip = Kit.Panel({ Name = "Tip", Radius = 18, Visible = false, Parent = controls })
	local tipText = Kit.Label({
		Name = "Text",
		TextSize = 14,
		TextWrapped = true,
		Position = UDim2.fromOffset(16, 6),
		Size = UDim2.new(1, -32, 1, -12),
		Parent = tip,
	})

	function view.SetTool(tool: Layout.Tool, canUndo: boolean)
		tipText.Text = if tool == "Fill"
			then "Changed your mind? Draw the rock back. Undo takes back your last stroke."
			elseif input == "Touch" then "Shiny rock hides something! Two fingers move and zoom."
			elseif input == "Keys" then "Shiny rock hides something! Scroll to zoom, hold the right button to turn."
			else "Shiny rock hides something! The right stick turns, the triggers zoom."
		for _, info in TOOLS do
			local key = keys[info.Name]
			if info.Name == "Undo" then
				key.SetColor(if canUndo then Theme.Leaf else Theme.Stone)
				key.SetEnabled(canUndo)
				-- The hole in the arrow shows what is behind it
				local hole = key.Icon and key.Icon:GetChildren()[2]
				if hole and hole:IsA("Frame") then
					hole.BackgroundColor3 = key.Face.BackgroundColor3
				end
			else
				key.SetColor(if info.Name == tool then Theme.Persimmon else Theme.Sky)
				key.SetFocus(info.Name == tool)
			end
		end
	end

	function view.Bump(name: string)
		Kit.Bump(keys[name].Root, 0.08)
	end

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
	}, actions.DigOut)
	digOut.Root.Visible = false
	digOut.Root.ZIndex = 6
	digOut.Root.Parent = drawings

	function view.SetFootprint(info: Footprint?)
		plate.Visible = info ~= nil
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

	function view.SetShown(shown: boolean)
		drawings.Visible = shown
		controls.Visible = shown
		if not shown then
			view.SetFootprint(nil)
			view.SetRing(nil, 0, Theme.OnColor)
			view.SetHand(nil, false)
			view.SetDots({})
		end
	end

	-- `inspecting` puts the tools away: repair and remove are there instead.
	function view.SetInspecting(inspecting: boolean)
		controls.Visible = drawings.Visible and not inspecting
	end

	function view.Apply(layout: Layout.Build, newInput: "Touch" | "Gamepad" | "Keys")
		free = layout.Free
		input = newInput
		local rects = layout.Tools
		if rects == nil then
			return
		end
		for index, info in TOOLS do
			Layout.Place(keys[info.Name].Root, rects[index])
			hints[info.Name].Text = if newInput == "Keys"
				then info.Keys
				elseif newInput == "Gamepad" then info.Pad
				else ""
		end
		tip.Visible = layout.Tip ~= nil
		if layout.Tip then
			Layout.Place(tip, layout.Tip)
		end
	end

	return view
end

return CaveView
