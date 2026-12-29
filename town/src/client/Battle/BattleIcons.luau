--!strict
-- Icons of the fight screen, drawn from rounded frames like Ui/Icons:
-- { x, y, width, height, colour, corner (share of the short side), rotation? } in a 0..1 box.
local Ui = script.Parent.Parent:WaitForChild("Ui")
local Icons = require(Ui.Icons)
local Skin = require(Ui.Skin)
local Theme = require(Ui.Theme)

type Shape = { any }

local PAPER = Theme.OnColor

local function heart(color: Color3): { Shape }
	return {
		{ 0.05, 0.12, 0.52, 0.52, color, 0.5 },
		{ 0.43, 0.12, 0.52, 0.52, color, 0.5 },
		{ 0.23, 0.27, 0.54, 0.54, color, 0.06, 45 },
	}
end

local shapes: { [string]: { Shape } } = {
	Heart = heart(Theme.Berry),
	HeartPale = heart(PAPER),
	Shove = { -- an open hand
		{ 0.2, 0.44, 0.52, 0.48, PAPER, 0.35 },
		{ 0.2, 0.16, 0.115, 0.5, PAPER, 0.5 },
		{ 0.335, 0.06, 0.115, 0.6, PAPER, 0.5 },
		{ 0.47, 0.08, 0.115, 0.6, PAPER, 0.5 },
		{ 0.605, 0.18, 0.115, 0.5, PAPER, 0.5 },
		{ 0.6, 0.5, 0.36, 0.13, PAPER, 0.5, -48 },
	},
	Stomp = { -- a boot and the ground it hits
		{ 0.28, 0.02, 0.3, 0.6, PAPER, 0.15 },
		{ 0.28, 0.4, 0.56, 0.28, PAPER, 0.4 },
		{ 0.04, 0.8, 0.26, 0.11, PAPER, 0.5, 18 },
		{ 0.38, 0.84, 0.26, 0.11, PAPER, 0.5 },
		{ 0.72, 0.8, 0.26, 0.11, PAPER, 0.5, -18 },
	},
	Volley = { -- shots in the air
		{ 0.54, 0.08, 0.38, 0.38, PAPER, 0.5 },
		{ 0.3, 0.4, 0.26, 0.26, PAPER, 0.5 },
		{ 0.1, 0.66, 0.18, 0.18, PAPER, 0.5 },
		{ 0.62, 0.62, 0.28, 0.28, PAPER, 0.5 },
	},
	Dash = {
		{ 0.04, 0.27, 0.5, 0.17, PAPER, 0.5, 45 },
		{ 0.04, 0.56, 0.5, 0.17, PAPER, 0.5, -45 },
		{ 0.44, 0.27, 0.5, 0.17, PAPER, 0.5, 45 },
		{ 0.44, 0.56, 0.5, 0.17, PAPER, 0.5, -45 },
	},
	Brace = { -- a shield
		{ 0.15, 0.08, 0.7, 0.5, PAPER, 0.16 },
		{ 0.15, 0.2, 0.7, 0.72, PAPER, 0.5 },
		{ 0.45, 0.2, 0.1, 0.56, Theme.Leaf, 0.5 },
		{ 0.28, 0.36, 0.44, 0.1, Theme.Leaf, 0.5 },
	},
	Leave = { -- out of the door
		{ 0.08, 0.1, 0.42, 0.8, PAPER, 0.14 },
		{ 0.16, 0.18, 0.26, 0.64, Theme.Stone, 0.1 },
		{ 0.34, 0.43, 0.5, 0.14, PAPER, 0.5 },
		{ 0.62, 0.33, 0.34, 0.14, PAPER, 0.5, 45 },
		{ 0.62, 0.53, 0.34, 0.14, PAPER, 0.5, -45 },
	},
}

local BattleIcons = {}

-- The modelled pictures (art/ui) of the same things
local PICTURES = {
	Heart = "Heart",
	Shove = "Shove",
	Stomp = "Stomp",
	Volley = "Volley",
	Dash = "Dash",
	Brace = "Shield",
	Leave = "Leave",
}

function BattleIcons.Draw(name: string, holder: Frame)
	local picture = PICTURES[name]
	if picture and Skin.Has("Icon", picture) then
		Icons.Draw(holder, picture)
		return
	end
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

return BattleIcons
