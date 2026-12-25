--!strict
-- How Amber Tunnels look: what grows there, its mobs, sites and sounds. The numbers are in Config/Deep/Amber.
local DeepModels = require(script.Parent.Parent.DeepModels)
local AreaTypes = require(script.Parent.AreaTypes)

local WOOD, IRON, LAMP = Color3.fromRGB(142, 98, 60), Color3.fromRGB(96, 102, 116), Color3.fromRGB(255, 206, 120)

type Piece = DeepModels.Piece

local box, egg, piece, rad, shade = DeepModels.Box, DeepModels.Egg, DeepModels.Piece, DeepModels.Turn, DeepModels.Shade

local function growth(roll: DeepModels.Roll, glow: Color3): { Piece }
	if roll(0, 1) < 0.45 then
		-- An old pit prop
		return {
			box(-7, 15, 0, 3, 30, 3, WOOD),
			box(7, 15, 0, 3, 30, 3, shade(WOOD, -0.1)),
			box(0, 30.6, 0, 21, 3.2, 4, shade(WOOD, 0.1)),
			piece("Ball", 0, 26.6, -1, Vector3.one * 3, LAMP, { Neon = true }),
			box(0, 28.6, -1, 0.5, 3, 0.5, IRON),
		}
	end
	return {
		box(0, 5, 0, 5.4, 12, 5.4, glow, { Neon = true, Clear = 0.25, Turn = rad(12, 40, 14) }),
		box(-4.4, 3, -1, 4, 8, 4, shade(glow, -0.2), { Clear = 0.1, Turn = rad(-8, 20, 28) }),
		box(4.6, 2.4, -1, 3.4, 6.4, 3.4, shade(glow, 0.15), { Clear = 0.1, Turn = rad(0, 60, -30) }),
		egg(0, 0.6, 0, 15, 3, 11, Color3.fromRGB(96, 70, 52)),
	}
end

local Area: AreaTypes.Area = {
	Growth = growth,
	Mobs = {},
	Sites = {},
}

return table.freeze(Area)
