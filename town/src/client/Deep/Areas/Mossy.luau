--!strict
-- How Mossy Halls look: what grows there, its mobs, sites and sounds. The numbers are in Config/Deep/Mossy.
local DeepModels = require(script.Parent.Parent.DeepModels)
local AreaTypes = require(script.Parent.AreaTypes)

type Piece = DeepModels.Piece

local box, egg, drum, rad, shade = DeepModels.Box, DeepModels.Egg, DeepModels.Drum, DeepModels.Turn, DeepModels.Shade

local function growth(roll: DeepModels.Roll, glow: Color3): { Piece }
	local green = Color3.fromRGB(96, 150, 72)
	local list = {
		egg(0, 0.3, 0, roll(13, 20), 1.8, roll(10, 16), green),
		egg(3, 2.2, 3, 9, 6.4, 8, shade(green, -0.2)),
	}
	if roll(0, 1) < 0.6 then
		for index = 1, 3 do
			local x, h = index * 3.4 - 7, roll(4, 8)
			table.insert(list, drum(x, h / 2, -2, 0.5, h, Color3.fromRGB(214, 230, 190)))
			table.insert(list, egg(x, h, -2, 3.4, 2.2, 3.4, glow, { Neon = true }))
		end
	else
		for index = 1, 4 do
			table.insert(
				list,
				box(roll(-3, 3), 4, -2, 1.6, 9, 0.5, shade(green, 0.2), { Turn = rad(roll(20, 40), index * 90, 0) })
			)
		end
	end
	return list
end

local Area: AreaTypes.Area = {
	Growth = growth,
	Mobs = {},
	Sites = {},
}

return table.freeze(Area)
