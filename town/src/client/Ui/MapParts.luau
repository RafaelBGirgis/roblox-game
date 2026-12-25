--!strict
-- What belongs to the map but is not on its sheet: the key that opens it, the name of a region one walks into, and
-- the curtain that covers a jump.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)
local TravelConfig = require(Shared.Config.TravelConfig)

local MapParts = {}

-- Words that stand on the land itself.
local function outlined(label: TextLabel, color: Color3, thickness: number): UIStroke
	return Kit.new("UIStroke", {
		Color = color,
		Thickness = thickness,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		Parent = label,
	})
end

-- The key beside the HUD: a folded map with a way on it.
function MapParts.Key(root: Frame, onPress: () -> ())
	local key = Kit.Key({
		Name = "MapKey",
		Icon = "Map", -- not one of Ui/Icons: drawn below
		IconSize = 26,
		Text = "Map",
		TextSize = 13,
		Stack = true,
		Color = Theme.Leaf,
		Parent = root,
	}, onPress)
	local icon = key.Icon :: Frame
	for index = 0, 2 do
		Kit.new("Frame", {
			BackgroundColor3 = if index == 1 then Theme.PaperEdge else Theme.OnColor,
			Position = UDim2.fromScale(0.02 + index * 0.32, if index == 1 then 0.18 else 0.08),
			Size = UDim2.fromScale(0.32, 0.74),
			Parent = icon,
		})
	end
	for _, dot in { { 0.14, 0.6 }, { 0.34, 0.46 }, { 0.54, 0.5 } } do
		local step = Kit.new("Frame", {
			BackgroundColor3 = Theme.Ink,
			Position = UDim2.fromScale(dot[1], dot[2]),
			Size = UDim2.fromScale(0.12, 0.12),
			ZIndex = 2,
			Parent = icon,
		})
		Kit.Corner(step, 4)
	end
	local goal = Kit.new("Frame", {
		BackgroundColor3 = Theme.Persimmon,
		Position = UDim2.fromScale(0.68, 0.18),
		Size = UDim2.fromScale(0.26, 0.26),
		ZIndex = 2,
		Parent = icon,
	})
	Kit.Corner(goal, 6)
	local letter = Kit.Label({
		Name = "Hint",
		Heading = true,
		TextSize = 12,
		TextColor3 = Theme.Leaf:Lerp(Theme.Ink, 0.35),
		BackgroundColor3 = Theme.OnColor,
		BackgroundTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(1, -24, 0, 4),
		Size = UDim2.fromOffset(20, 18),
		ZIndex = 4,
		Parent = key.Root,
	})
	Kit.Corner(letter, 6)
	return {
		SetVisible = function(visible: boolean)
			key.Root.Visible = visible
		end,
		-- `hint`: the key on a keyboard or gamepad; nil on a phone
		Apply = function(where: Layout.Rect, hint: string?)
			Layout.Place(key.Root, where)
			letter.Visible = hint ~= nil
			letter.Text = hint or ""
		end,
	}
end

-- A region's name for a moment. No box around it: it stands over the world and covers little of it.
function MapParts.Region(root: Frame)
	local box = Kit.Box({ Name = "Region", Visible = false, Parent = root })
	local name = Kit.Label({
		Name = "Name",
		Heading = true,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 32),
		Parent = box,
	})
	local text = Kit.Label({
		Name = "Text",
		TextSize = 13,
		TextWrapped = true,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(0, 32),
		Size = UDim2.new(1, 0, 1, -32),
		Parent = box,
	})
	local edges = { outlined(name, Theme.Ink, 3), outlined(text, Theme.Ink, 2) }
	local width = 300
	local shown = 0
	local region = {}
	local function clear(seconds: number, transparency: number)
		Kit.Tween(name, seconds, { TextTransparency = transparency })
		Kit.Tween(text, seconds, { TextTransparency = transparency })
		for _, edge in edges do
			Kit.Tween(edge, seconds, { Transparency = transparency })
		end
	end
	function region.Apply(where: Layout.Rect)
		width = where.W
		Layout.Place(box, where)
	end
	function region.Hide()
		shown += 1
		box.Visible = false
	end
	-- Waits until it is over.
	function region.Show(title: string, words: string, seconds: number)
		shown += 1
		local mine = shown
		name.Text = title
		name.TextSize = math.floor(math.clamp((width - 8) / (#title * 0.56), 14, 30))
		text.Text = words
		clear(0, 1)
		box.Visible = true
		clear(0.35, 0)
		task.wait(seconds - 0.4)
		if shown == mine then
			clear(0.4, 1)
			task.wait(0.4)
			if shown == mine then
				box.Visible = false
			end
		end
	end
	return region
end

-- Covers the whole screen while a golem jumps from stone to stone.
function MapParts.Curtain(root: Frame)
	local color = Theme.Honey:Lerp(Theme.Paper, 0.72)
	local cloth = Kit.new("Frame", {
		Name = "Curtain",
		Active = true,
		BackgroundColor3 = color,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(-200, -200),
		Size = UDim2.new(1, 400, 1, 400),
		Visible = false,
		Parent = root,
	})
	local words = Kit.Label({
		Name = "Words",
		Heading = true,
		TextSize = 24,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = cloth,
	})
	return {
		Close = function(text: string)
			words.Text = text
			cloth.Visible = true
			Kit.Tween(cloth, TravelConfig.Client.FadeIn, { BackgroundTransparency = 0 })
			Kit.Tween(words, TravelConfig.Client.FadeIn, { TextTransparency = 0 })
		end,
		Fade = function()
			Kit.Tween(cloth, TravelConfig.Client.FadeOut, { BackgroundTransparency = 1 })
			Kit.Tween(words, TravelConfig.Client.FadeOut * 0.5, { TextTransparency = 1 })
		end,
		Hide = function()
			cloth.Visible = false
		end,
	}
end

return MapParts
