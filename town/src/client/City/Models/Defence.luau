--!strict
-- What stands between the heart and everybody else, see Ctx for how to draw. The wall itself: Walls.
local Ctx = require(script.Parent.Ctx)
local Trim = require(script.Parent.Trim)

type C = Ctx.Ctx
local at, v = Ctx.At, Vector3.new

local Defence: { [string]: (ctx: C) -> () } = {}

-- A mushroom of a tower: thin stalk, wide lookout, a hat and a horn. Raised, it is taller and flies a flag; at level 3
-- taller still, with a second gallery halfway up and a beacon under a little roof on top of the hat. In a cave it cannot
-- rise: the stalk gets thicker, with the second gallery and then a ring of fire.
function Defence.Watchtower(ctx)
	local level = math.clamp(ctx.Level, 1, 3)
	local cave = ctx.Cave
	local lift = if level == 1 or cave then 0 elseif level == 2 then 0.8 else 1.3
	local wide = if level == 1 or not cave then 0.62 elseif level == 2 then 0.68 else 0.74
	local gallery = if cave then level >= 2 else level == 3
	local galleryAt = if cave then 1.95 else 2
	if ctx.Rank == 1 then
		local thick = if level == 1 or not cave then 0.66 else 0.66 + (level - 1) * 0.1
		ctx:Cylinder("Tower", v(thick, 3 + lift, thick), at(0, (3 + lift) / 2, 0), "Stone")
		ctx:Ball("Roof", v(0.98, 1.5, 0.98), at(0, 3.1 + lift, 0), "RoofRed")
		return
	end
	ctx:Cylinder("Tower", v(wide, 2.4 + lift, wide), at(0, (2.4 + lift) / 2, 0), "Stone")
	ctx:Cylinder("Lookout", v(0.86, 0.5, 0.86), at(0, 2.45 + lift, 0), "WoodLight")
	ctx:Ball("Roof", v(0.98, 1.3, 0.98), at(0, 3.3 + lift, 0), "RoofRed")
	if ctx.Rank == 2 then
		if gallery then
			ctx:Cylinder("Gallery", v(0.9, 0.3, 0.9), at(0, galleryAt, 0), "WoodLight")
		end
		if cave then
			if level == 3 then
				ctx:Cylinder("Fire", v(0.92, 0.14, 0.92), at(0, 2.15, 0), "GlowHot")
			end
		elseif level == 2 then
			Trim.Flag(ctx, 0.75, 0.42, at(0, 3.85 + lift, 0))
		elseif level == 3 then
			ctx:Ball("Beacon", v(0.44, 0.56, 0.44), at(0, 4 + lift, 0), "GlowHot")
		end
		return
	end
	local front = if level == 1 or not cave then -0.38 else -(wide / 2 + 0.07)
	ctx:Cylinder("Foot", v(0.8, 0.36, 0.8), at(0, 0.18, 0), "StoneDark")
	ctx:Cylinder("Dark", v(0.6, 0.5, 0.6), at(0, 2.9 + lift, 0), "Glow")
	for i = 0, 3 do
		ctx:Block("Post", v(0.1, 0.62, 0.1), at(0, 0, 0, 0, 45 + i * 90) * at(0, 2.95 + lift, -0.36), "Beam")
	end
	ctx:Cylinder("Belt", v(0.94, 0.12, 0.94), at(0, 2.26 + lift, 0), if level == 3 then "Gold" else "Beam")
	-- One flat hat brim keeps the lower half of the roof out of sight
	ctx:Cylinder("Brim", v(0.99, 0.12, 0.99), at(0, 3.24 + lift, 0), "RoofRedDark")
	ctx:Block("Window", v(0.16, 0.36, 0.1), at(0, 1.5, front + 0.09), "Dark")
	Trim.Door(ctx, 0.3, 0.66, at(0, 0, front), "Beam")
	ctx:Block("Shield", v(0.3, 0.34, 0.08), at(0, 2.45 + lift, -0.44), "Red")
	Trim.Moss(ctx, 0.4, 0.5, 0.2, at(0.2, 0.7, -0.2))
	if level == 1 then
		ctx:Ball("Tip", Vector3.one * 0.14, at(0, 3.92, 0), "Gold")
		return
	end
	if gallery then
		ctx:Cylinder("Gallery", v(0.9, 0.3, 0.9), at(0, galleryAt, 0), "WoodLight")
		ctx:Cylinder("Belt", v(0.94, 0.1, 0.94), at(0, galleryAt - 0.18, 0), if level == 3 then "Gold" else "Beam")
	end
	ctx:Ball("Lamp", Vector3.one * 0.18, at(0.27, 0.82, front + 0.02), "Glow")
	if cave then
		ctx:Ball("Tip", Vector3.one * 0.14, at(0, 3.92, 0), "Gold")
		if level == 3 then
			ctx:Cylinder("Fire", v(0.84, 0.14, 0.84), at(0, 2.15, 0), "GlowHot")
			ctx:Block("Banner", v(0.28, 0.5, 0.06), at(0, 1, front - 0.02), "Red")
		end
	elseif level == 2 then
		ctx:Cylinder("Belt", v(0.74, 0.12, 0.74), at(0, 1.95, 0), "Beam")
		ctx:Block("Window", v(0.16, 0.36, 0.1), at(0, 2.45, -0.29), "Dark")
		Trim.Flag(ctx, 0.75, 0.42, at(0, 3.85 + lift, 0))
	else
		-- A fire that is seen from afar, under a roof of its own
		ctx:Cylinder("Beacon", v(0.36, 0.36, 0.36), at(0, 4.05 + lift, 0), "GlowHot")
		ctx:Ball("Roof", v(0.58, 0.62, 0.58), at(0, 4.2 + lift, 0), "RoofRed")
		ctx:Ball("Tip", Vector3.one * 0.14, at(0, 4.54 + lift, 0), "Gold")
		ctx:Block("Banner", v(0.28, 0.7, 0.06), at(0, 1.78 + lift, -0.34), "Red")
	end
end

-- An arch over a road in the line of a wall. Three cells wide, one deep; the wall comes in from both sides. Raised, its
-- towers are taller with flags and a roofed chamber sits over the gate; at level 3 the chamber is a tower of its own, higher
-- than the two beside it, with a golden tip and golden crowns.
function Defence.Gatehouse(ctx)
	local level = math.clamp(ctx.Level, 1, 3)
	local lift = if level == 1 then 0 elseif level == 2 then 0.4 else 0.7
	local room = if level == 3 then 1.5 else 0.75
	if ctx.Rank == 1 then
		local high = if level == 1 then 2 elseif level == 2 then 2.4 else 2.7
		ctx:Block("Gate", v(2.9, high, 0.86), at(0, 0.55 + high / 2, 0), "Stone")
		ctx:Block("Gap", v(0.96, 1.1, 0.9), at(0, 0.55, 0), "BeamDark")
		return
	end
	for _, side in { -1, 1 } do
		ctx:Cylinder("Tower", v(0.9, 2.3 + lift, 0.9), at(side * 1.02, (2.3 + lift) / 2, 0), "Stone")
	end
	if ctx.Rank == 2 then
		if level == 3 then
			ctx:Block("Arch", v(1.3, 2.2, 0.8), at(0, 2.4, 0), "StoneLight")
			ctx:Peak(1.3, 0.84, at(0, 3.5, 0), "RoofRed")
		else
			ctx:Block("Arch", v(1.3, 0.9, 0.8), at(0, 1.75, 0), "StoneLight")
			if level == 2 then
				ctx:Block("Chamber", v(1.3, 0.6, 0.84), at(0, 2.92 + lift, 0), "RoofRedDark")
			end
		end
		ctx:Block("Roof", v(2.8, 0.34, 0.9), at(0, 2.45 + lift, 0), "RoofRed")
		return
	end
	ctx:Block("Arch", v(1.3, 0.9, 0.8), at(0, 1.75, 0), "StoneLight")
	for _, side in { -1, 1 } do
		ctx:Cylinder(
			"Crown",
			v(0.98, 0.24, 0.98),
			at(side * 1.01, 2.22 + lift, 0),
			if level == 3 then "Gold" else "StoneDark"
		)
		ctx:Ball("Roof", v(0.9, 1.1, 0.9), at(side * 1.02, 2.36 + lift, 0), "RoofRed")
		ctx:Block("Banner", v(0.34, 0.8, 0.06), at(side * 1.02, 1.45 + lift, -0.46), "Yellow")
		-- The round top of the gate
		ctx:Wedge("Corner", v(0.7, 0.3, 0.3), at(side * 0.41, 1.17, 0, 0, side * 90, 180), "StoneLight")
		if level == 1 then
			ctx:Block("Merlon", v(0.3, 0.26, 0.82), at(side * 0.33, 2.32, 0), "StoneLight")
		else
			-- The chamber's roof, its ridge along the wall
			ctx:Wedge(
				"Roof",
				v(1.5, 0.5, 0.48),
				at(0, 2.45 + room, side * 0.24, 0, if side < 0 then 0 else 180),
				"RoofRed"
			)
			Trim.Flag(ctx, 0.6, 0.4, at(side * 1.02, 2.86 + lift, 0), if level == 3 then "Red" else "Yellow")
		end
	end
	-- A portcullis, half up, with teeth
	for _, x in { -0.3, 0, 0.3 } do
		ctx:Block("Bar", v(0.09, 0.62, 0.09), at(x, 1.12, -0.2), "IronDark")
	end
	ctx:Block("Bar", v(1, 0.09, 0.09), at(0, 0.98, -0.2), "IronDark")
	Trim.Porthole(ctx, 0.34, at(0, 1.8, -0.42))
	ctx:Ball("Lamp", Vector3.one * 0.2, at(0, 1.42, -0.4), "Glow")
	Trim.Moss(ctx, 0.5, 0.3, 0.4, at(-1.1, 0.15, -0.28))
	if level == 1 then
		return
	end
	ctx:Block("Chamber", v(1.3, room, 0.84), at(0, 2.2 + room / 2, 0), "StoneLight")
	ctx:Window(v(0.3, 0.36, 0.1), at(0, 2.58, -0.4))
	if level == 3 then
		ctx:Window(v(0.3, 0.36, 0.1), at(0, 3.3, -0.4))
		ctx:Ball("Tip", Vector3.one * 0.18, at(0, 4.24, 0), "Gold")
	end
end

-- A long house behind a palisade: straw men, shields and a drum. Raised, it has a second floor, a higher gate tower and
-- a flag; at level 3 a round corner tower with a hat and a banner stands at its end.
function Defence.Barracks(ctx)
	local level = math.clamp(ctx.Level, 1, 3)
	local cave = ctx.Cave
	local wall = if level == 1 then 0 elseif cave then 0.25 else 0.7
	local tower = if level == 1 then 0 elseif cave then 0.3 else 0.7
	local turret = level == 3
	local turretAt = at(-1.85, 0, -0.25)
	local turretHigh = if cave then 2 else 3.2
	if ctx.Rank == 1 then
		local more = if level == 1 then 0 elseif cave then (level - 1) * 0.25 else 0.4 + (level - 1) * 0.3
		ctx:Block("Wall", v(4.5, 1.2 + more, 1.9), at(0, (1.2 + more) / 2, 0.35), "Stone")
		ctx:Peak(2.2, 4.48, at(0, 1.15 + more, 0.35, 0, 90), "RoofRed")
		return
	end
	ctx:Block("Wall", v(4.4, 1.2 + wall, 1.7), at(0, (1.2 + wall) / 2, 0.5), "Stone")
	if ctx.Rank == 2 then
		ctx:Peak(1.94, 4.38, at(0, 1.2 + wall, 0.5, 0, 90), "RoofRed")
		ctx:Block("Tower", v(1.3, 2.3 + tower, 1.2), at(0, (2.3 + tower) / 2, -0.1), "StoneLight")
		if turret then
			-- Its hat is one ball here, and that is higher than the hat itself
			local high = turretHigh - 0.1
			ctx:Cylinder("Turret", v(0.9, high, 0.9), turretAt * at(0, high / 2, 0), "StoneLight")
			Trim.Cap(ctx, 0.9, turretAt * at(0, high, 0), "RoofRedDark")
		else
			ctx:Block("Top", v(1.5, 0.3, 1.4), at(0, 2.3 + tower, -0.1), "RoofRedDark")
		end
		return
	end
	for _, side in { -1, 1 } do
		ctx:Wedge("Roof", v(4.7, 1, 1), at(0, 1.7 + wall, 0.45 + side * 0.5, 0, if side < 0 then 0 else 180), "RoofRed")
	end
	ctx:Block("Tower", v(1.3, 2.2 + tower, 1.2), at(0, (2.2 + tower) / 2, -0.1), "StoneLight")
	ctx:Block("Top", v(1.5, 0.26, 1.4), at(0, 2.26 + tower, -0.1), "StoneDark")
	for _, x in { -0.55, 0, 0.55 } do
		ctx:Block("Merlon", v(0.34, 0.26, 0.26), at(x, 2.5 + tower, -0.66), "StoneDark")
	end
	Trim.Door(ctx, 0.7, 1.15, at(0, 0, -0.74), "BeamDark")
	-- Two spears crossed behind a round shield
	for _, side in { -1, 1 } do
		ctx:Block("Spear", v(0.07, 1.3, 0.07), at(0, 1.7 + tower / 2, -0.74, 0, 0, side * 42), "WoodLight")
	end
	ctx:Cylinder("Shield", v(0.66, 0.14, 0.66), at(0, 1.66 + tower / 2, -0.78, 90), "Red")
	ctx:Ball("Boss", v(0.26, 0.26, 0.2), at(0, 1.66 + tower / 2, -0.86), "Gold")
	for _, x in { -1.6, 1.6 } do
		-- The corner tower of level 3 stands before the left windows
		if not (turret and x < 0) then
			ctx:Window(v(0.6, 0.36, 0.1), at(x, 0.8, -0.36))
			if level > 1 and not cave then
				ctx:Window(v(0.6, 0.36, 0.1), at(x, 1.5, -0.36))
			end
		end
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
	if level == 1 then
		return
	end
	if cave then
		Trim.Lamp(ctx, at(1, 1.15, -0.36))
		if not turret then
			Trim.Lamp(ctx, at(-1, 1.15, -0.36))
		end
	else
		ctx:Block("Course", v(4.46, 0.14, 1.76), at(0, 1.2, 0.5), "StoneDark")
		Trim.Flag(ctx, 0.8, 0.5, at(0.4, 2.39 + tower, 0.2))
		if not turret then
			ctx:Block("Slit", v(0.14, 0.4, 0.06), at(0, 2.55, -0.71), "Dark")
		end
	end
	if turret then
		ctx:Cylinder("Turret", v(0.9, turretHigh, 0.9), turretAt * at(0, turretHigh / 2, 0), "StoneLight")
		Trim.Cap(ctx, 0.9, turretAt * at(0, turretHigh, 0), "RoofRed")
		ctx:Block("Banner", v(0.3, 0.8, 0.06), turretAt * at(0, turretHigh - 0.75, -0.47), "Red")
	end
end

return Defence
