--!strict
-- Icons drawn from rounded frames, so they look the same on every platform and need no images.
-- Shapes are { x, y, width, height, colour, corner (share of the short side, 0..0.5), rotation? } in a 0..1 box.
-- Rotated frames are not clipped by scrolling frames, so icons used inside lists (Wood, Ore, Lock) have none.
local Theme = require(script.Parent.Theme)

type Shape = { any }

local INK = Theme.Ink
local PAPER = Theme.OnColor
local rgb = Color3.fromRGB

local function face(skin: Color3, mouth: { Shape }): { Shape }
	local shapes: { Shape } = {
		{ 0.04, 0.04, 0.92, 0.92, skin, 0.5 },
		{ 0.27, 0.32, 0.12, 0.17, INK, 0.5 },
		{ 0.61, 0.32, 0.12, 0.17, INK, 0.5 },
	}
	for _, shape in mouth do
		table.insert(shapes, shape)
	end
	return shapes
end

local SUNNY = rgb(255, 205, 84)
local PALE = rgb(247, 190, 110)
local GLUM = rgb(166, 186, 206)

local shapes: { [string]: { Shape } } = {
	Water = {
		{ 0.29, 0.14, 0.42, 0.42, Theme.Water, 0.12, 45 },
		{ 0.18, 0.3, 0.64, 0.64, Theme.Water, 0.5 },
		{ 0.3, 0.56, 0.14, 0.22, rgb(190, 228, 248), 0.5 },
	},
	Food = { -- an apple
		{ 0.47, 0.04, 0.09, 0.26, rgb(122, 80, 48), 0.5 },
		{ 0.54, 0.08, 0.3, 0.16, Theme.Leaf, 0.5 },
		{ 0.1, 0.24, 0.5, 0.7, Theme.Food, 0.5 },
		{ 0.4, 0.24, 0.5, 0.7, Theme.Food, 0.5 },
		{ 0.2, 0.38, 0.12, 0.22, rgb(250, 168, 150), 0.5 },
	},
	Wood = { -- two logs
		{ 0.06, 0.18, 0.88, 0.32, rgb(150, 96, 52), 0.5 },
		{ 0.06, 0.18, 0.32, 0.32, rgb(236, 196, 140), 0.5 },
		{ 0.16, 0.28, 0.12, 0.12, rgb(176, 118, 66), 0.5 },
		{ 0.06, 0.54, 0.88, 0.32, rgb(176, 118, 66), 0.5 },
		{ 0.06, 0.54, 0.32, 0.32, rgb(236, 196, 140), 0.5 },
		{ 0.16, 0.64, 0.12, 0.12, rgb(176, 118, 66), 0.5 },
	},
	Ore = {
		{ 0.06, 0.4, 0.88, 0.5, rgb(104, 116, 138), 0.34 },
		{ 0.24, 0.12, 0.5, 0.6, rgb(134, 147, 170), 0.3 },
		{ 0.32, 0.22, 0.18, 0.18, rgb(206, 218, 236), 0.35 },
		{ 0.64, 0.58, 0.16, 0.14, rgb(255, 205, 84), 0.4 },
		{ 0.2, 0.64, 0.12, 0.11, rgb(255, 205, 84), 0.4 },
	},
	Person = {
		{ 0.16, 0.52, 0.68, 0.6, Theme.Persimmon, 0.5 },
		{ 0.16, 0.82, 0.68, 0.14, Theme.Persimmon, 0.2 },
		{ 0.26, 0.06, 0.48, 0.48, rgb(250, 208, 164), 0.5 },
		{ 0.24, 0.04, 0.52, 0.2, rgb(122, 80, 48), 0.5 },
	},
	People = { -- the town talking
		{ 0.02, 0.46, 0.5, 0.5, Theme.Sky, 0.5 },
		{ 0.02, 0.72, 0.5, 0.24, Theme.Sky, 0.2 },
		{ 0.1, 0.14, 0.34, 0.34, rgb(224, 170, 124), 0.5 },
		{ 0.44, 0.52, 0.54, 0.46, Theme.Persimmon, 0.5 },
		{ 0.44, 0.76, 0.54, 0.22, Theme.Persimmon, 0.2 },
		{ 0.52, 0.18, 0.38, 0.38, rgb(250, 208, 164), 0.5 },
		{ 0.6, 0.33, 0.06, 0.08, INK, 0.5 },
		{ 0.76, 0.33, 0.06, 0.08, INK, 0.5 },
	},
	Happy = face(SUNNY, {
		{ 0.27, 0.46, 0.46, 0.34, INK, 0.5 },
		{ 0.25, 0.43, 0.5, 0.18, SUNNY, 0.2 },
	}),
	Fine = face(PALE, { { 0.32, 0.64, 0.36, 0.09, INK, 0.5 } }),
	Sad = face(GLUM, {
		{ 0.3, 0.6, 0.4, 0.3, INK, 0.5 },
		{ 0.27, 0.71, 0.46, 0.2, GLUM, 0.2 },
	}),
	Hammer = {
		{ 0.42, 0.3, 0.17, 0.66, rgb(236, 196, 140), 0.4, -45 },
		{ 0.1, 0.2, 0.62, 0.28, PAPER, 0.25, -45 },
	},
	Plus = { { 0.4, 0.12, 0.2, 0.76, PAPER, 0.5 }, { 0.12, 0.4, 0.76, 0.2, PAPER, 0.5 } },
	Check = { { 0.1, 0.52, 0.44, 0.18, PAPER, 0.5, 45 }, { 0.28, 0.41, 0.7, 0.18, PAPER, 0.5, -50 } },
	Close = { { 0.06, 0.41, 0.88, 0.18, PAPER, 0.5, 45 }, { 0.06, 0.41, 0.88, 0.18, PAPER, 0.5, -45 } },
	Left = { { 0.2, 0.28, 0.56, 0.18, PAPER, 0.5, -45 }, { 0.2, 0.54, 0.56, 0.18, PAPER, 0.5, 45 } },
	Right = { { 0.24, 0.28, 0.56, 0.18, PAPER, 0.5, 45 }, { 0.24, 0.54, 0.56, 0.18, PAPER, 0.5, -45 } },
	Up = { { 0.06, 0.4, 0.56, 0.2, PAPER, 0.5, -45 }, { 0.38, 0.4, 0.56, 0.2, PAPER, 0.5, 45 } },
	Lock = {
		{ 0.24, 0.06, 0.52, 0.62, INK, 0.5 },
		{ 0.36, 0.18, 0.28, 0.4, PAPER, 0.5 },
		{ 0.12, 0.42, 0.76, 0.52, INK, 0.25 },
		{ 0.44, 0.58, 0.12, 0.2, PAPER, 0.5 },
	},
	Book = {
		{ 0.08, 0.14, 0.4, 0.7, PAPER, 0.14 },
		{ 0.52, 0.14, 0.4, 0.7, PAPER, 0.14 },
		{ 0.16, 0.28, 0.24, 0.07, Theme.Stone, 0.5 },
		{ 0.16, 0.42, 0.24, 0.07, Theme.Stone, 0.5 },
		{ 0.16, 0.56, 0.16, 0.07, Theme.Stone, 0.5 },
		{ 0.6, 0.28, 0.24, 0.07, Theme.Stone, 0.5 },
		{ 0.6, 0.42, 0.24, 0.07, Theme.Stone, 0.5 },
	},
	Drain = { -- waves, for the flood
		{ 0.06, 0.2, 0.88, 0.16, PAPER, 0.5 },
		{ 0.2, 0.44, 0.74, 0.16, PAPER, 0.5 },
		{ 0.06, 0.68, 0.6, 0.16, PAPER, 0.5 },
	},
	Alert = { { 0.4, 0.08, 0.2, 0.54, PAPER, 0.5 }, { 0.39, 0.72, 0.22, 0.22, PAPER, 0.5 } },
}

local Icons = {}

function Icons.Exists(name: string): boolean
	return shapes[name] ~= nil
end

-- Fills `holder` with the icon, replacing the one there. Does nothing when it already shows that icon.
function Icons.Draw(holder: Frame, name: string)
	if holder:GetAttribute("Icon") == name then
		return
	end
	holder:SetAttribute("Icon", name)
	holder:ClearAllChildren()
	for index, shape in shapes[name] or {} do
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

return Icons
