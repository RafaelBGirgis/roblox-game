--!strict
-- Little pictures of the places people are sent to, drawn from rounded frames like the icons.
-- Shapes are { x, y, width, height, colour, corner (share of the short side, 0..0.5) } in a square that sits at the
-- bottom of the picture; nothing is rotated, so everything is clipped cleanly.
local Theme = require(script.Parent.Theme)

type Shape = { any }
type Art = { Sky: Color3, Ground: Color3, Shapes: { Shape } }

local rgb = Color3.fromRGB
local GROUND = 0.24 -- height of the ground, over the whole width

local ART: { [string]: Art } = {
	Wood = {
		Sky = rgb(190, 222, 200),
		Ground = rgb(104, 146, 78),
		Shapes = {
			{ 0.2, 0.55, 0.08, 0.3, rgb(118, 80, 52), 0.2 },
			{ 0.06, 0.16, 0.36, 0.5, rgb(72, 124, 78), 0.5 },
			{ 0.7, 0.5, 0.09, 0.36, rgb(118, 80, 52), 0.2 },
			{ 0.52, 0.04, 0.44, 0.56, rgb(94, 150, 84), 0.5 },
			{ 0.62, 0.14, 0.12, 0.12, rgb(140, 188, 112), 0.5 },
			{ 0.45, 0.74, 0.05, 0.12, rgb(250, 236, 214), 0.3 },
			{ 0.38, 0.65, 0.19, 0.13, rgb(206, 88, 70), 0.5 },
		},
	},
	Meadow = {
		Sky = rgb(255, 226, 158),
		Ground = rgb(222, 180, 78),
		Shapes = {
			{ 0.64, 0.08, 0.26, 0.26, rgb(255, 188, 66), 0.5 },
			{ 0.08, 0.38, 0.05, 0.44, rgb(188, 142, 50), 0.5 },
			{ 0.05, 0.28, 0.11, 0.24, rgb(240, 200, 88), 0.5 },
			{ 0.24, 0.46, 0.05, 0.36, rgb(188, 142, 50), 0.5 },
			{ 0.21, 0.36, 0.11, 0.24, rgb(240, 200, 88), 0.5 },
			{ 0.52, 0.72, 0.06, 0.16, Theme.Ink, 0.3 },
			{ 0.72, 0.72, 0.06, 0.16, Theme.Ink, 0.3 },
			{ 0.44, 0.48, 0.42, 0.3, rgb(255, 250, 240), 0.5 },
			{ 0.8, 0.46, 0.17, 0.19, rgb(110, 84, 66), 0.45 },
		},
	},
	Shore = {
		Sky = rgb(186, 226, 240),
		Ground = rgb(232, 206, 156),
		Shapes = {
			{ -0.6, 0.52, 2.2, 0.27, rgb(84, 160, 204), 0 },
			{ 0.42, 0.1, 0.05, 0.42, rgb(122, 84, 54), 0.2 },
			{ 0.49, 0.12, 0.28, 0.3, rgb(255, 248, 232), 0.12 },
			{ 0.2, 0.5, 0.56, 0.16, rgb(196, 98, 62), 0.4 },
			{ 0.06, 0.82, 0.18, 0.12, rgb(160, 156, 150), 0.5 },
			{ 0.28, 0.87, 0.12, 0.08, rgb(190, 184, 174), 0.5 },
			{ 0.68, 0.8, 0.22, 0.14, rgb(184, 112, 84), 0.4 },
		},
	},
	Mine = {
		Sky = rgb(58, 52, 58),
		Ground = rgb(92, 78, 66),
		Shapes = {
			{ -0.5, 0, 0.72, 0.9, rgb(98, 88, 82), 0.3 },
			{ 0.8, 0, 0.72, 0.9, rgb(98, 88, 82), 0.3 },
			{ 0.02, -0.16, 0.96, 0.32, rgb(112, 100, 92), 0.4 },
			{ 0.3, 0.42, 0.4, 0.4, rgb(255, 196, 110), 0.5 },
			{ 0.37, 0.49, 0.26, 0.26, rgb(255, 232, 170), 0.5 },
			{ 0.44, 0.56, 0.12, 0.26, rgb(70, 50, 44), 0.4 },
			{ 0.45, 0.46, 0.1, 0.12, rgb(70, 50, 44), 0.5 },
		},
	},
	Quarry = {
		Sky = rgb(214, 220, 224),
		Ground = rgb(138, 134, 130),
		Shapes = {
			{ 0.52, 0.16, 0.6, 0.7, rgb(168, 166, 162), 0.06 },
			{ 0.3, 0.38, 0.6, 0.48, rgb(154, 151, 147), 0.06 },
			{ 0.08, 0.58, 0.6, 0.28, rgb(140, 137, 133), 0.06 },
			{ 0.62, 0.24, 0.16, 0.1, rgb(66, 63, 70), 0.4 },
			{ 0.42, 0.46, 0.14, 0.1, rgb(66, 63, 70), 0.4 },
			{ 0.2, 0.66, 0.2, 0.13, rgb(66, 63, 70), 0.4 },
		},
	},
	Gems = {
		Sky = rgb(70, 56, 104),
		Ground = rgb(48, 40, 74),
		Shapes = {
			{ 0.14, 0.4, 0.16, 0.44, rgb(150, 110, 220), 0.4 },
			{ 0.17, 0.46, 0.05, 0.22, rgb(220, 200, 255), 0.5 },
			{ 0.4, 0.14, 0.22, 0.7, rgb(186, 140, 246), 0.4 },
			{ 0.45, 0.22, 0.06, 0.34, rgb(240, 226, 255), 0.5 },
			{ 0.7, 0.46, 0.16, 0.38, rgb(110, 190, 226), 0.4 },
			{ 0.73, 0.52, 0.05, 0.18, rgb(214, 244, 255), 0.5 },
			{ 0.1, 0.14, 0.05, 0.05, rgb(255, 236, 170), 0.5 },
			{ 0.8, 0.2, 0.06, 0.06, rgb(255, 236, 170), 0.5 },
		},
	},
	Hills = {
		Sky = rgb(250, 206, 168),
		Ground = rgb(150, 82, 58),
		Shapes = {
			{ 0.36, 0.22, 0.86, 1.1, rgb(196, 112, 76), 0.5 },
			{ -0.2, 0.42, 0.8, 0.9, rgb(174, 94, 64), 0.5 },
			{ 0.58, 0.38, 0.14, 0.1, rgb(236, 168, 108), 0.45 },
			{ 0.8, 0.54, 0.12, 0.09, rgb(236, 168, 108), 0.45 },
			{ 0.12, 0.58, 0.14, 0.1, rgb(236, 168, 108), 0.45 },
		},
	},
}

local ExpeditionArt = {}

function ExpeditionArt.Exists(place: string): boolean
	return ART[place] ~= nil
end

-- Fills `well`, a clipped frame of the given size, unless it already shows this place.
function ExpeditionArt.Draw(well: Frame, place: string, width: number, height: number)
	local art = ART[place]
	local key = `{place} {math.round(width)}x{math.round(height)}`
	if well:GetAttribute("Art") == key then
		return
	end
	well:SetAttribute("Art", key)
	local old = well:FindFirstChild("Art")
	if old then
		old:Destroy()
	end
	well.BackgroundColor3 = if art then art.Sky else Theme.PaperDeep
	if art == nil then
		return
	end
	local holder = Instance.new("Frame")
	holder.Name = "Art"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	local function add(x: number, y: number, w: number, h: number, color: Color3, corner: number, z: number)
		local part = Instance.new("Frame")
		part.BorderSizePixel = 0
		part.BackgroundColor3 = color
		part.Position = UDim2.fromOffset(x, y)
		part.Size = UDim2.fromOffset(w, h)
		part.ZIndex = z
		if corner > 0 then
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(corner, 0)
			round.Parent = part
		end
		part.Parent = holder
	end
	local side = math.min(width, height)
	local left = (width - side) / 2
	for index, shape in art.Shapes do
		add(
			left + shape[1] * side,
			height - side + shape[2] * side,
			shape[3] * side,
			shape[4] * side,
			shape[5],
			shape[6],
			index + 1
		)
	end
	-- The ground runs under trees and stones, but in front of hills
	local front = place == "Hills"
	add(0, height - side * GROUND, width, side * GROUND + 1, art.Ground, 0, if front then #art.Shapes + 2 else 1)
	holder.Parent = well
end

return ExpeditionArt
