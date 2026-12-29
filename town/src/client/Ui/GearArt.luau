--!strict
-- Pictures of the heroes' gear (Config/GearConfig), drawn from rounded frames like Ui/Icons:
-- { x, y, width, height, colour, corner (share of the short side), rotation? } in a 0..1 box, where colour 1 is the piece's
-- own, 2 its accent, and 3 to 5 leather, iron and dark.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GearConfig = require(Shared.Config.GearConfig)

type Shape = { any }

local rgb = Color3.fromRGB
local PLAIN = { [3] = rgb(112, 76, 50), [4] = rgb(150, 154, 160), [5] = rgb(58, 48, 46) }
local UNKNOWN = rgb(176, 160, 138)

local shapes: { [string]: { Shape } } = {
	Blade = { -- a tusk, bent a little
		{ 0.44, 0.06, 0.16, 0.36, 1, 0.5, 14 },
		{ 0.39, 0.28, 0.21, 0.38, 1, 0.3, 4 },
		{ 0.24, 0.6, 0.5, 0.1, 2, 0.5 },
		{ 0.42, 0.68, 0.14, 0.26, 3, 0.4 },
	},
	Sword = {
		{ 0.4, 0.03, 0.2, 0.62, 1, 0.3 },
		{ 0.47, 0.1, 0.06, 0.5, rgb(255, 226, 150), 0.5 },
		{ 0.2, 0.62, 0.6, 0.1, 2, 0.5 },
		{ 0.43, 0.7, 0.14, 0.2, 3, 0.4 },
		{ 0.41, 0.86, 0.18, 0.12, 2, 0.5 },
	},
	Hammer = {
		{ 0.44, 0.3, 0.12, 0.67, 3, 0.4 },
		{ 0.14, 0.08, 0.72, 0.34, 1, 0.18 },
		{ 0.24, 0.08, 0.08, 0.34, 2, 0.1 },
		{ 0.68, 0.08, 0.08, 0.34, 2, 0.1 },
	},
	Staff = {
		{ 0.45, 0.24, 0.1, 0.74, 1, 0.5 },
		{ 0.26, 0.02, 0.48, 0.36, 2, 0.5 },
		{ 0.34, 0.12, 0.09, 0.11, 1, 0.5 },
		{ 0.55, 0.09, 0.09, 0.11, 1, 0.5 },
		{ 0.46, 0.21, 0.09, 0.1, 1, 0.5 },
	},
	Glaive = {
		{ 0.46, 0.34, 0.08, 0.64, 3, 0.5 },
		{ 0.4, 0.02, 0.2, 0.42, 1, 0.5 },
		{ 0.54, 0.08, 0.13, 0.3, 1, 0.5, 16 },
		{ 0.44, 0.18, 0.12, 0.12, 2, 0.5 },
		{ 0.34, 0.42, 0.32, 0.07, 4, 0.5 },
	},
	Shield = {
		{ 0.14, 0.06, 0.72, 0.52, 1, 0.16 },
		{ 0.14, 0.2, 0.72, 0.74, 1, 0.5 },
		{ 0.46, 0.12, 0.08, 0.74, 5, 0.5 },
		{ 0.36, 0.34, 0.28, 0.28, 2, 0.5 },
	},
	Coat = {
		{ 0.08, 0.12, 0.84, 0.3, 1, 0.4 },
		{ 0.22, 0.1, 0.56, 0.82, 1, 0.16 },
		{ 0.47, 0.12, 0.06, 0.78, 5, 0.3 },
		{ 0.3, 0.26, 0.09, 0.09, 2, 0.5 },
		{ 0.61, 0.26, 0.09, 0.09, 2, 0.5 },
		{ 0.3, 0.46, 0.09, 0.09, 2, 0.5 },
		{ 0.61, 0.46, 0.09, 0.09, 2, 0.5 },
		{ 0.22, 0.64, 0.56, 0.09, 3, 0.2 },
	},
	Mail = {
		{ 0.06, 0.1, 0.32, 0.3, 4, 0.5 },
		{ 0.62, 0.1, 0.32, 0.3, 4, 0.5 },
		{ 0.2, 0.1, 0.6, 0.8, 1, 0.24 },
		{ 0.32, 0.28, 0.16, 0.18, 2, 0.5 },
		{ 0.52, 0.28, 0.16, 0.18, 2, 0.5 },
		{ 0.24, 0.6, 0.52, 0.07, 5, 0.4 },
		{ 0.24, 0.74, 0.52, 0.07, 5, 0.4 },
	},
	Cloak = {
		{ 0.16, 0.24, 0.68, 0.7, 1, 0.22 },
		{ 0.28, 0.04, 0.44, 0.46, 1, 0.5 },
		{ 0.36, 0.14, 0.28, 0.3, 5, 0.5 },
		{ 0.44, 0.46, 0.12, 0.12, 2, 0.5 },
		{ 0.16, 0.82, 0.68, 0.07, 2, 0.4 },
	},
	Helm = {
		{ 0.18, 0.08, 0.64, 0.6, 1, 0.5 },
		{ 0.18, 0.36, 0.64, 0.52, 1, 0.14 },
		{ 0.26, 0.4, 0.48, 0.18, 5, 0.5 },
		{ 0.41, 0.4, 0.18, 0.18, 2, 0.5 },
		{ 0.46, 0.62, 0.08, 0.26, 5, 0.3 },
	},
	Stone = {
		{ 0.16, 0.06, 0.68, 0.88, 1, 0.36 },
	},
}

-- The word on each rune stone, by its level
local words: { { Shape } } = {
	{ { 0.46, 0.2, 0.08, 0.6, 2, 0.5 }, { 0.5, 0.26, 0.24, 0.08, 2, 0.5, 40 }, { 0.5, 0.44, 0.24, 0.08, 2, 0.5, 40 } },
	{
		{ 0.36, 0.22, 0.08, 0.56, 2, 0.5 },
		{ 0.36, 0.26, 0.3, 0.08, 2, 0.5, 35 },
		{ 0.36, 0.46, 0.3, 0.08, 2, 0.5, -35 },
	},
	{ { 0.46, 0.2, 0.08, 0.6, 2, 0.5 }, { 0.3, 0.32, 0.4, 0.08, 2, 0.5, 45 }, { 0.3, 0.32, 0.4, 0.08, 2, 0.5, -45 } },
	{ { 0.34, 0.22, 0.08, 0.56, 2, 0.5 }, { 0.58, 0.22, 0.08, 0.56, 2, 0.5 }, { 0.32, 0.46, 0.36, 0.08, 2, 0.5, 28 } },
	{
		{ 0.29, 0.34, 0.42, 0.08, 2, 0.5, -45 },
		{ 0.29, 0.5, 0.42, 0.08, 2, 0.5, 45 },
		{ 0.46, 0.2, 0.08, 0.6, 2, 0.5 },
	},
}

local GearArt = {}

local function draw(list: { Shape }, colors: { [number]: Color3 }, unknown: boolean, box: Frame)
	for _, shape in list do
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(shape[1] + shape[3] / 2, shape[2] + shape[4] / 2)
		frame.Size = UDim2.fromScale(shape[3], shape[4])
		frame.BackgroundColor3 = if unknown
			then UNKNOWN
			elseif type(shape[5]) == "number" then colors[shape[5]]
			else shape[5]
		frame.BorderSizePixel = 0
		frame.Rotation = shape[7] or 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(shape[6], 0)
		corner.Parent = frame
		frame.Parent = box
	end
end

-- Fills an empty square box. `known` false: only the shape of it.
function GearArt.Draw(box: Frame, id: string, known: boolean)
	local piece = GearConfig.Pieces[id]
	local colors = table.clone(PLAIN) :: { [number]: Color3 }
	colors[1], colors[2] = piece.Color, piece.Accent
	draw(shapes[piece.Shape], colors, not known, box)
	if piece.Shape == "Stone" and known then
		draw(words[piece.Level], colors, false, box)
	end
end

return GearArt
