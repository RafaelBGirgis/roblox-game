--!strict
-- What belongs to the map but is not on its sheet: the key that opens it, the name of a region one walks into, and
-- the curtain that covers a jump.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Pieces = require(script.Parent.Pieces)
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
		Icon = "Map",
		Token = "Slice",
		IconSize = 26,
		Text = "Map",
		TextSize = 13,
		Stack = true,
		Color = Theme.Stone,
		Parent = root,
	}, onPress)
	local letter = Kit.Shortcut(key.Root, "")
	return {
		SetVisible = function(visible: boolean)
			key.Root.Visible = visible
		end,
		-- `hint`: the key on a keyboard or gamepad; nil on a phone
		Apply = function(where: Layout.Rect, hint: string?)
			Layout.Place(key.Root, where)
			Pieces.FitTile(key, where)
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
	local edges = { outlined(name, Theme.Shade, 3), outlined(text, Theme.Shade, 2) }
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
	function region.IsShown(): boolean
		return box.Visible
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

-- Where the golem walks by itself, how long it still takes, and the key that stops it.
function MapParts.Walk(root: Frame, onStop: () -> ())
	local note =
		Kit.Panel({ Name = "Walk", Piece = "Note", BackgroundColor3 = Theme.Paper, Visible = false, Parent = root })
	local name = Kit.Label({
		Name = "Name",
		Heading = true,
		TextSize = 15,
		TextColor3 = Theme.Ink,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = note,
	})
	local time = Kit.Label({ Name = "Time", TextSize = 13, TextColor3 = Theme.Ink, Parent = note })
	local stop =
		Kit.Key({ Name = "Stop", Text = "Stop", TextSize = 15, Color = Theme.Persimmon, Parent = root }, onStop)
	stop.Root.Visible = false
	local where: Layout.Rect = { X = 0, Y = 0, W = 300, H = 52 }
	local walk = {}
	function walk.Apply(new: Layout.Rect)
		where = new
	end
	function walk.Hide()
		note.Visible, stop.Root.Visible = false, false
	end
	-- `going`: there is something to stop. Without it these are the last words about a walk.
	function walk.Show(title: string, left: string, going: boolean)
		local narrow = where.W < 220
		local key = if going then 62 else 0
		note.Visible = not (narrow and going)
		stop.Root.Visible = going
		if narrow and going then
			Layout.Place(stop.Root, where)
			stop.SetText(`Stop\n{left}`)
			return
		end
		Layout.Place(note, where)
		Layout.Place(stop.Root, { X = where.X + where.W - key - 5, Y = where.Y + 4, W = key, H = 45 })
		stop.SetText("Stop")
		name.Text, time.Text = title, left
		name.TextWrapped = left == ""
		name.TextSize = if narrow then 12 else 15
		local width = where.W - 20 - (if going then key + 4 else 0)
		Layout.Place(name, { X = 12, Y = if left == "" then 4 else 6, W = width, H = if left == "" then 44 else 20 })
		Layout.Place(time, { X = 12, Y = 27, W = width, H = 18 })
	end
	return walk
end

-- Covers the whole screen while a golem jumps from stone to stone.
function MapParts.Curtain(root: Frame)
	local color = Theme.Honey:Lerp(Theme.Slate, 0.72)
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
