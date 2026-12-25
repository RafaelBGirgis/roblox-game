--!strict
-- Icons of the Deep, drawn from rounded frames like Ui/Icons:
-- { x, y, width, height, colour, corner (share of the short side), rotation? } in a 0..1 box.
-- Names it does not know are looked for among the icons of the town and of the fights.
local BattleIcons = require(script.Parent.Parent:WaitForChild("Battle").BattleIcons)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)

type Shape = { any }

local PAPER = Theme.OnColor
local rgb = Color3.fromRGB

local shapes: { [string]: { Shape } } = {
	Bag = {
		{ 0.34, 0.04, 0.32, 0.24, rgb(150, 96, 52), 0.35 },
		{ 0.1, 0.26, 0.8, 0.7, rgb(176, 118, 66), 0.42 },
		{ 0.26, 0.22, 0.48, 0.11, rgb(246, 184, 62), 0.5 },
		{ 0.2, 0.44, 0.14, 0.26, rgb(214, 160, 104), 0.5 },
	},
	BagPale = {
		{ 0.34, 0.04, 0.32, 0.22, PAPER, 0.35 },
		{ 0.1, 0.32, 0.8, 0.64, PAPER, 0.42 },
	},
	Down = {
		{ 0.06, 0.4, 0.56, 0.2, PAPER, 0.5, 45 },
		{ 0.38, 0.4, 0.56, 0.2, PAPER, 0.5, -45 },
	},
	Lift = { -- a cage on its rope
		{ 0.455, 0, 0.09, 0.3, PAPER, 0.3 },
		{ 0.14, 0.24, 0.72, 0.14, PAPER, 0.4 },
		{ 0.14, 0.82, 0.72, 0.14, PAPER, 0.4 },
		{ 0.18, 0.3, 0.1, 0.6, PAPER, 0.2 },
		{ 0.45, 0.3, 0.1, 0.6, PAPER, 0.2 },
		{ 0.72, 0.3, 0.1, 0.6, PAPER, 0.2 },
	},
	Anvil = {
		{ 0.04, 0.18, 0.6, 0.18, PAPER, 0.5 },
		{ 0.24, 0.18, 0.72, 0.28, PAPER, 0.2 },
		{ 0.42, 0.38, 0.3, 0.34, PAPER, 0.1 },
		{ 0.24, 0.68, 0.66, 0.18, PAPER, 0.3 },
	},
	Core = {
		{ 0.24, 0.24, 0.52, 0.52, PAPER, 0.12, 45 },
		{ 0.4, 0.4, 0.2, 0.2, Theme.Honey, 0.12, 45 },
	},
	Talk = { -- a speech bubble
		{ 0.06, 0.1, 0.88, 0.58, PAPER, 0.4 },
		{ 0.22, 0.52, 0.24, 0.24, PAPER, 0.1, 45 },
		{ 0.24, 0.33, 0.12, 0.12, Theme.Ink, 0.5 },
		{ 0.44, 0.33, 0.12, 0.12, Theme.Ink, 0.5 },
		{ 0.64, 0.33, 0.12, 0.12, Theme.Ink, 0.5 },
	},
	Shelf = { -- boards with three finds
		{ 0.06, 0.06, 0.1, 0.88, PAPER, 0.2 },
		{ 0.84, 0.06, 0.1, 0.88, PAPER, 0.2 },
		{ 0.06, 0.42, 0.88, 0.1, PAPER, 0.3 },
		{ 0.06, 0.84, 0.88, 0.1, PAPER, 0.3 },
		{ 0.24, 0.16, 0.22, 0.22, Theme.Honey, 0.5 },
		{ 0.58, 0.18, 0.18, 0.18, Theme.Honey, 0.1, 45 },
		{ 0.4, 0.58, 0.22, 0.22, Theme.Honey, 0.5 },
	},
	Skull = { -- a gnawling's eyes in the dark
		{ 0.04, 0.24, 0.92, 0.6, Theme.Ink, 0.5 },
		{ 0.18, 0.38, 0.24, 0.28, Theme.Honey, 0.5 },
		{ 0.58, 0.38, 0.24, 0.28, Theme.Honey, 0.5 },
		{ 0.27, 0.42, 0.08, 0.2, Theme.Ink, 0.5 },
		{ 0.65, 0.42, 0.08, 0.2, Theme.Ink, 0.5 },
	},
}

local DeepIcons = {}

function DeepIcons.Draw(name: string, holder: Frame)
	local list = shapes[name]
	if list == nil then
		if Icons.Exists(name) then
			Icons.Draw(holder, name)
		else
			BattleIcons.Draw(name, holder)
		end
		return
	end
	for index, shape in list do
		local part = Instance.new("Frame")
		part.BorderSizePixel = 0
		part.Position = UDim2.fromScale(shape[1], shape[2])
		part.Size = UDim2.fromScale(shape[3], shape[4])
		part.BackgroundColor3 = shape[5]
		part.Rotation = shape[7] or 0
		part.ZIndex = index
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(shape[6], 0)
		corner.Parent = part
		part.Parent = holder
	end
end

return DeepIcons
