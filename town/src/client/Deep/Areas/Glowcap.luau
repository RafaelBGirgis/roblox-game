--!strict
-- How Glowcap Hollows look: what grows there, its mobs, sites and sounds. The numbers are in Config/Deep/Glowcap.
local DeepModels = require(script.Parent.Parent.DeepModels)
local AreaTypes = require(script.Parent.AreaTypes)

type Piece = DeepModels.Piece

local egg, drum, rad = DeepModels.Egg, DeepModels.Drum, DeepModels.Turn

local function growth(roll: DeepModels.Roll, glow: Color3): { Piece }
	local tall, wide = roll(14, 30), roll(13, 20)
	local cap = if roll(0, 1) < 0.5 then Color3.fromRGB(64, 116, 170) else Color3.fromRGB(126, 92, 176)
	local stem = Color3.fromRGB(196, 214, 224)
	return {
		drum(0, tall / 2, 0, 1.7, tall, stem, { Turn = rad(roll(-5, 5), 0, roll(-5, 5)) }),
		egg(0, tall, 0, wide, wide * 0.5, wide, cap),
		drum(0, tall - wide * 0.07, 0, wide * 0.42, 0.8, glow, { Neon = true }),
		egg(wide * 0.2, tall + wide * 0.18, -wide * 0.2, 3, 1.8, 3, glow, { Neon = true }),
		drum(5, 3, -3, 0.8, 6, stem),
		egg(5, 6, -3, 6, 3.4, 6, glow, { Neon = true }),
	}
end

local Area: AreaTypes.Area = {
	Growth = growth,
	Mobs = {},
	Sites = {},
}

return table.freeze(Area)
