--!strict
-- What the squads carry, and other signs of the war, drawn from frames like Ui/Icons. Names that are not here are drawn there.
local Ui = script.Parent.Parent:WaitForChild("Ui")
local Icons = require(Ui.Icons)
local Theme = require(Ui.Theme)

type Shape = { any }

local PAPER, WOOD, IRON = Theme.OnColor, Color3.fromRGB(196, 140, 84), Color3.fromRGB(206, 214, 220)

-- { x, y, width, height, colour, corner, rotation? } in a 0..1 box
local shapes: { [string]: { Shape } } = {
	Spears = {
		{ 0.46, 0.2, 0.09, 0.78, WOOD, 0.3, 24 },
		{ 0.6, 0.04, 0.19, 0.24, IRON, 0.35, 69 },
		{ 0.46, 0.2, 0.09, 0.78, WOOD, 0.3, -24 },
		{ 0.21, 0.04, 0.19, 0.24, IRON, 0.35, 21 },
	},
	Archers = {
		{ 0.52, 0.08, 0.1, 0.36, WOOD, 0.5, -22 },
		{ 0.52, 0.56, 0.1, 0.36, WOOD, 0.5, 22 },
		{ 0.6, 0.38, 0.1, 0.24, WOOD, 0.5 },
		{ 0.4, 0.1, 0.03, 0.8, PAPER, 0 },
		{ 0.08, 0.47, 0.76, 0.06, PAPER, 0.3 },
		{ 0.78, 0.42, 0.15, 0.15, IRON, 0.1, 45 },
	},
	Climbers = {
		{ 0.24, 0.06, 0.1, 0.88, WOOD, 0.3 },
		{ 0.66, 0.06, 0.1, 0.88, WOOD, 0.3 },
		{ 0.24, 0.18, 0.52, 0.09, PAPER, 0.3 },
		{ 0.24, 0.38, 0.52, 0.09, PAPER, 0.3 },
		{ 0.24, 0.58, 0.52, 0.09, PAPER, 0.3 },
		{ 0.24, 0.78, 0.52, 0.09, PAPER, 0.3 },
	},
	Hammer = {
		{ 0.45, 0.24, 0.11, 0.74, WOOD, 0.3, 20 },
		{ 0.32, 0.08, 0.58, 0.28, IRON, 0.2, 20 },
	},
	Mode = {
		{ 0.16, 0.2, 0.68, 0.6, PAPER, 0.5 },
		{ 0.3, 0.4, 0.13, 0.17, Theme.Shade, 0.5 },
		{ 0.57, 0.4, 0.13, 0.17, Theme.Shade, 0.5 },
	},
	Flag = {
		{ 0.22, 0.06, 0.09, 0.9, WOOD, 0.3 },
		{ 0.31, 0.1, 0.54, 0.4, PAPER, 0.12 },
	},
	Boulder = {
		{ 0.18, 0.3, 0.66, 0.6, IRON, 0.35 },
		{ 0.3, 0.38, 0.24, 0.16, PAPER, 0.5 },
	},
	Foot = {
		{ 0.36, 0.06, 0.26, 0.52, IRON, 0.2 },
		{ 0.3, 0.5, 0.56, 0.26, IRON, 0.35 },
		{ 0.12, 0.86, 0.78, 0.08, PAPER, 0.5 },
	},
	Ranks = {
		{ 0.1, 0.16, 0.2, 0.28, PAPER, 0.4 },
		{ 0.4, 0.16, 0.2, 0.28, PAPER, 0.4 },
		{ 0.7, 0.16, 0.2, 0.28, PAPER, 0.4 },
		{ 0.1, 0.56, 0.2, 0.28, IRON, 0.4 },
		{ 0.4, 0.56, 0.2, 0.28, IRON, 0.4 },
		{ 0.7, 0.56, 0.2, 0.28, IRON, 0.4 },
	},
	Follow = {
		{ 0.34, 0.06, 0.32, 0.32, PAPER, 0.4 },
		{ 0.12, 0.6, 0.2, 0.3, IRON, 0.4 },
		{ 0.4, 0.6, 0.2, 0.3, IRON, 0.4 },
		{ 0.68, 0.6, 0.2, 0.3, IRON, 0.4 },
	},
	Call = {
		{ 0.1, 0.38, 0.34, 0.26, WOOD, 0.4 },
		{ 0.36, 0.26, 0.24, 0.5, WOOD, 0.2 },
		{ 0.58, 0.14, 0.14, 0.74, PAPER, 0.4 },
		{ 0.8, 0.34, 0.14, 0.08, PAPER, 0.5 },
		{ 0.8, 0.6, 0.14, 0.08, PAPER, 0.5 },
	},
}

local WarIcons = {}

function WarIcons.Draw(holder: Frame, name: string)
	local list = shapes[name]
	if list == nil then
		Icons.Draw(holder, name)
		return
	end
	holder:ClearAllChildren()
	for index, shape in list do
		local piece = Instance.new("Frame")
		piece.Name = "Shape"
		piece.BorderSizePixel = 0
		piece.BackgroundColor3 = shape[5]
		piece.Position = UDim2.fromScale(shape[1], shape[2])
		piece.Size = UDim2.fromScale(shape[3], shape[4])
		piece.Rotation = shape[7] or 0
		piece.ZIndex = index
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(shape[6], 0)
		corner.Parent = piece
		piece.Parent = holder
	end
end

return table.freeze(WarIcons)
