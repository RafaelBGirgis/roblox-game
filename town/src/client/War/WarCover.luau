--!strict
-- What one sees on the way to a battlefield (WAR.md), while its ground is made and comes in: where to, and nothing else.
local Client = script.Parent.Parent
local Kit = require(Client:WaitForChild("Ui").Kit)
local Theme = require(Client.Ui.Theme)

local FADE = 0.45 -- seconds
local SETTLE = 1.6 -- the ground is there on the server; this long for it to come
local LONGEST = 25

local WarCover = {}

-- What fills the screen has to fill all of it, also beside a phone's notch and under Roblox's own bar, where our screens end
local PAST = 200
function WarCover.Shade(sheet: GuiObject): Frame
	return Kit.new("Frame", {
		Name = "Shade",
		BackgroundColor3 = Theme.Shade,
		BorderSizePixel = 0,
		Active = true,
		Position = UDim2.fromOffset(-PAST, -PAST),
		Size = UDim2.new(1, PAST * 2, 1, PAST * 2),
		ZIndex = 0,
		Parent = sheet,
	})
end

function WarCover.new(root: Frame)
	local cover = {}
	local sheet: TextButton = Kit.new("TextButton", {
		Name = "Cover",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 20,
		Parent = root,
	})
	local shade = WarCover.Shade(sheet)
	local title = Kit.Label({
		Name = "Where",
		Heading = "Title",
		TextSize = 34,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(0, 16, 0.5, -46),
		Size = UDim2.new(1, -32, 0, 46),
		Parent = sheet,
	})
	local text = Kit.Label({
		Name = "Text",
		Text = "Your soldiers are taking up arms.",
		TextSize = 16,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = true,
		Position = UDim2.new(0, 16, 0.5, 4),
		Size = UDim2.new(1, -32, 0, 44),
		Parent = sheet,
	})
	local shown = 0 -- 0..1
	local wanted = false
	local clock, since, last = 0, 0, 0

	local function paint()
		sheet.Visible = shown > 0
		shade.BackgroundTransparency = 1 - shown
		title.TextTransparency, text.TextTransparency = 1 - shown, 1 - shown
	end

	function cover.Show(where: string)
		if not wanted then
			since = clock
		end
		wanted, title.Text = true, where
	end

	-- It goes when the ground has had time to arrive
	function cover.Hide(atOnce: boolean?)
		if wanted then
			wanted = false
			last = if atOnce then 0 else clock + SETTLE
		end
	end

	function cover.IsShown(): boolean
		return shown > 0
	end

	function cover.Step(dt: number)
		clock += dt
		local on = (wanted and clock - since < LONGEST) or clock < last
		local before = shown
		shown = math.clamp(shown + (if on then dt else -dt) / FADE, 0, 1)
		if shown ~= before then
			paint()
		end
	end
	return cover
end

return WarCover
