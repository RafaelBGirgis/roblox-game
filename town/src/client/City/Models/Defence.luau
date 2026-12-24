--!strict
-- What stands between the heart and everybody else, see Ctx for how to draw. The wall itself: Walls.
local Ctx = require(script.Parent.Ctx)
local Trim = require(script.Parent.Trim)

type C = Ctx.Ctx
local at, v = Ctx.At, Vector3.new

local Defence: { [string]: (ctx: C) -> () } = {}

-- A mushroom of a tower: thin stalk, wide lookout, a hat and a horn
function Defence.Watchtower(ctx)
	if ctx.Rank == 1 then
		ctx:Cylinder("Tower", v(0.66, 3, 0.66), at(0, 1.5, 0), "Stone")
		ctx:Ball("Roof", v(0.98, 1.5, 0.98), at(0, 3.1, 0), "RoofRed")
		return
	end
	ctx:Cylinder("Tower", v(0.62, 2.4, 0.62), at(0, 1.2, 0), "Stone")
	ctx:Cylinder("Lookout", v(0.86, 0.5, 0.86), at(0, 2.45, 0), "WoodLight")
	ctx:Ball("Roof", v(0.98, 1.3, 0.98), at(0, 3.3, 0), "RoofRed")
	if ctx.Rank == 2 then
		return
	end
	ctx:Cylinder("Foot", v(0.8, 0.36, 0.8), at(0, 0.18, 0), "StoneDark")
	ctx:Cylinder("Dark", v(0.6, 0.5, 0.6), at(0, 2.9, 0), "Glow")
	for i = 0, 3 do
		ctx:Block("Post", v(0.1, 0.62, 0.1), at(0, 0, 0, 0, 45 + i * 90) * at(0, 2.95, -0.36), "Beam")
	end
	ctx:Cylinder("Belt", v(0.94, 0.12, 0.94), at(0, 2.26, 0), "Beam")
	-- One flat hat brim keeps the lower half of the roof out of sight
	ctx:Cylinder("Brim", v(0.99, 0.12, 0.99), at(0, 3.24, 0), "RoofRedDark")
	ctx:Ball("Tip", Vector3.one * 0.14, at(0, 3.92, 0), "Gold")
	ctx:Block("Window", v(0.16, 0.36, 0.1), at(0, 1.5, -0.29), "Dark")
	Trim.Door(ctx, 0.3, 0.66, at(0, 0, -0.38), "Beam")
	ctx:Block("Shield", v(0.3, 0.34, 0.08), at(0, 2.45, -0.44), "Red")
	Trim.Moss(ctx, 0.4, 0.5, 0.2, at(0.2, 0.7, -0.2))
end

-- An arch over a road in the line of a wall. Three cells wide, one deep; the wall comes in from both sides.
function Defence.Gatehouse(ctx)
	if ctx.Rank == 1 then
		ctx:Block("Gate", v(2.9, 2, 0.86), at(0, 1.55, 0), "Stone")
		ctx:Block("Gap", v(0.96, 1.1, 0.9), at(0, 0.55, 0), "BeamDark")
		return
	end
	for _, side in { -1, 1 } do
		ctx:Cylinder("Tower", v(0.9, 2.3, 0.9), at(side * 1.02, 1.15, 0), "Stone")
	end
	ctx:Block("Arch", v(1.3, 0.9, 0.8), at(0, 1.75, 0), "StoneLight")
	if ctx.Rank == 2 then
		ctx:Block("Roof", v(2.8, 0.34, 0.9), at(0, 2.45, 0), "RoofRed")
		return
	end
	for _, side in { -1, 1 } do
		ctx:Cylinder("Crown", v(0.98, 0.24, 0.98), at(side * 1.01, 2.22, 0), "StoneDark")
		ctx:Ball("Roof", v(0.9, 1.1, 0.9), at(side * 1.02, 2.36, 0), "RoofRed")
		ctx:Block("Banner", v(0.34, 0.8, 0.06), at(side * 1.02, 1.45, -0.46), "Yellow")
		-- The round top of the gate
		ctx:Wedge("Corner", v(0.7, 0.3, 0.3), at(side * 0.41, 1.17, 0, 0, side * 90, 180), "StoneLight")
		ctx:Block("Merlon", v(0.3, 0.26, 0.82), at(side * 0.33, 2.32, 0), "StoneLight")
	end
	-- A portcullis, half up, with teeth
	for _, x in { -0.3, 0, 0.3 } do
		ctx:Block("Bar", v(0.09, 0.62, 0.09), at(x, 1.12, -0.2), "IronDark")
	end
	ctx:Block("Bar", v(1, 0.09, 0.09), at(0, 0.98, -0.2), "IronDark")
	Trim.Porthole(ctx, 0.34, at(0, 1.8, -0.42))
	ctx:Ball("Lamp", Vector3.one * 0.2, at(0, 1.42, -0.4), "Glow")
	Trim.Moss(ctx, 0.5, 0.3, 0.4, at(-1.1, 0.15, -0.28))
end

-- A long house behind a palisade: straw men, shields and a drum
function Defence.Barracks(ctx)
	if ctx.Rank == 1 then
		ctx:Block("Wall", v(4.5, 1.2, 1.9), at(0, 0.6, 0.35), "Stone")
		ctx:Peak(2.2, 4.48, at(0, 1.15, 0.35, 0, 90), "RoofRed")
		return
	end
	ctx:Block("Wall", v(4.4, 1.2, 1.7), at(0, 0.6, 0.5), "Stone")
	if ctx.Rank == 2 then
		ctx:Peak(1.94, 4.38, at(0, 1.2, 0.5, 0, 90), "RoofRed")
		ctx:Block("Tower", v(1.3, 2.3, 1.2), at(0, 1.15, -0.1), "StoneLight")
		ctx:Block("Top", v(1.5, 0.3, 1.4), at(0, 2.3, -0.1), "RoofRedDark")
		return
	end
	for _, side in { -1, 1 } do
		ctx:Wedge("Roof", v(4.7, 1, 1), at(0, 1.7, 0.45 + side * 0.5, 0, if side < 0 then 0 else 180), "RoofRed")
	end
	ctx:Block("Tower", v(1.3, 2.2, 1.2), at(0, 1.1, -0.1), "StoneLight")
	ctx:Block("Top", v(1.5, 0.26, 1.4), at(0, 2.26, -0.1), "StoneDark")
	for _, x in { -0.55, 0, 0.55 } do
		ctx:Block("Merlon", v(0.34, 0.26, 0.26), at(x, 2.5, -0.66), "StoneDark")
	end
	Trim.Door(ctx, 0.7, 1.15, at(0, 0, -0.74), "BeamDark")
	-- Two spears crossed behind a round shield
	for _, side in { -1, 1 } do
		ctx:Block("Spear", v(0.07, 1.3, 0.07), at(0, 1.7, -0.74, 0, 0, side * 42), "WoodLight")
	end
	ctx:Cylinder("Shield", v(0.66, 0.14, 0.66), at(0, 1.66, -0.78, 90), "Red")
	ctx:Ball("Boss", v(0.26, 0.26, 0.2), at(0, 1.66, -0.86), "Gold")
	for _, x in { -1.6, 1.6 } do
		ctx:Window(v(0.6, 0.36, 0.1), at(x, 0.8, -0.36))
	end
	-- The straw man has seen better days
	ctx:In(at(1.55, 0, -1, 0, -10, 5), function()
		ctx:Block("Pole", v(0.1, 1.3, 0.1), at(0, 0.55, 0), "Beam")
		ctx:Ball("Straw", v(0.5, 0.66, 0.4), at(0, 0.72, 0), "Straw")
		ctx:Ball("Head", Vector3.one * 0.36, at(0, 1.16, 0), "Path")
		ctx:Block("Arms", v(1, 0.09, 0.09), at(0, 0.88, 0), "Beam")
	end)
	-- A rack of shields
	for i, color in { "Yellow", "Blue" } do
		ctx:Cylinder("Shield", v(0.62, 0.1, 0.62), at(-1 - i * 0.55, 0.36, -0.85 - i * 0.1, -72), color)
	end
end

return Defence
