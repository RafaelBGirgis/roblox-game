--!strict
-- How Violet Depths look: what grows there, its mobs, sites and sounds. The numbers are in Config/Deep/Violet.
local DeepModels = require(script.Parent.Parent.DeepModels)
local AreaTypes = require(script.Parent.AreaTypes)

type Piece = DeepModels.Piece

local box, egg, rad, shade = DeepModels.Box, DeepModels.Egg, DeepModels.Turn, DeepModels.Shade

local function growth(roll: DeepModels.Roll, glow: Color3): { Piece }
	local h = roll(14, 26)
	local deep = Color3.fromRGB(112, 76, 176)
	return {
		box(0, h * 0.4, 1, 5.4, h, 5.4, deep, { Turn = rad(roll(-10, 6), 45, roll(-8, 8)) }),
		box(-4.4, h * 0.26, -1, 4, h * 0.7, 4, glow, { Neon = true, Clear = 0.15, Turn = rad(-14, 20, 26) }),
		box(4.8, h * 0.22, -1, 3.8, h * 0.6, 3.8, shade(deep, 0.2), { Turn = rad(-12, 50, -28) }),
		box(0.6, h * 0.14, -4.4, 2.8, h * 0.4, 2.8, glow, { Neon = true, Turn = rad(-34, 30, 0) }),
		egg(0, 0.4, 0, 16, 2.6, 12, shade(deep, -0.45)),
	}
end

local Area: AreaTypes.Area = {
	Growth = growth,
	Mobs = {},
	Sites = {},
}

return table.freeze(Area)
