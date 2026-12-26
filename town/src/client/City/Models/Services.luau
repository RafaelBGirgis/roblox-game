--!strict
-- What the people need besides goods, see Ctx for how to draw.
local Ctx = require(script.Parent.Ctx)
local Trim = require(script.Parent.Trim)

type C = Ctx.Ctx
local at, v = Ctx.At, Vector3.new

local Services: { [string]: (ctx: C) -> () } = {}

-- A long barrel-roofed barn, with what does not fit inside piled up in front. Raised, it gets a loft on a brick foot, a
-- hoist and a roof lantern; at level 3 a silo with a hat stands at its corner.
function Services.Storehouse(ctx)
	local roof = ctx:Pick({ "RoofGreen", "RoofTeal", "RoofOrange" })
	local level = math.clamp(ctx.Level, 1, 3)
	local cave = ctx.Cave
	local lift = if level == 1 then 0 elseif cave then 0.3 else 0.55
	local silo = level == 3
	local siloHigh = if cave then 1.85 else 2.8
	local siloAt = at(1.65, 0, -0.68)
	if ctx.Rank == 1 then
		if silo then
			-- From far away the barn is its roof, and the silo stands over it
			local wide = if cave then 2.9 else 3
			ctx:Cylinder("Roof", v(wide, 3.4, wide), at(-0.7, wide / 2 + (if cave then 0 else 0.05), 0, 0, 0, 90), roof)
			local high = if cave then 2.95 else 3.7
			ctx:Cylinder("Silo", v(1.3, high, 1.3), at(1.75, high / 2, 0), "StoneLight")
			return
		end
		ctx:Block("Wall", v(4.5, 1.3 + lift, 2.3), at(0, (1.3 + lift) / 2, 0.1), "PlasterWarm")
		ctx:Cylinder("Roof", v(2.5, 4.7, 2.5), at(0, 1.25 + lift, 0.1, 0, 0, 90), roof)
		return
	end
	ctx:Block("Wall", v(4.4, 1.3 + lift, 2.2), at(0, (1.3 + lift) / 2, 0.2), "PlasterWarm")
	ctx:Cylinder("Roof", v(2.4, 4.6, 2.4), at(0, 1.3 + lift, 0.2, 0, 0, 90), roof)
	ctx:Block("Porch", v(1.8, 1.7 + lift, 0.7), at(0, (1.7 + lift) / 2, -0.8), "WoodLight")
	if ctx.Rank == 2 then
		if silo then
			ctx:Cylinder("Silo", v(1.1, siloHigh, 1.1), siloAt * at(0, siloHigh / 2, 0), "StoneLight")
			Trim.Cap(ctx, 1.1, siloAt * at(0, siloHigh, 0), roof .. "Dark")
		else
			ctx:Gable(1.8, 0.8, 0.75, at(0, 1.6 + lift, -0.75), roof .. "Dark", "WoodLight", 0.2)
		end
		return
	end
	for _, x in { -2.2, 2.2 } do
		ctx:Cylinder(
			"Rib",
			v(2.56, 0.22, 2.56),
			at(x, 1.3 + lift, 0.2, 0, 0, 90),
			if silo then "Gold" else roof .. "Dark"
		)
	end
	ctx:Gable(1.8, 0.9, 0.75, at(0, 1.6 + lift, -0.75), roof, "WoodLight", 0.2)
	-- Double doors, a round eye above
	for _, side in { -1, 1 } do
		ctx:Block("Door", v(0.62, 1.2, 0.1), at(side * 0.33, 0.6, -1.17), "Beam")
	end
	if level == 1 then
		Trim.Porthole(ctx, 0.36, at(0, 1.72, -1.22))
	else
		-- The loft: a brick foot under it, windows, and a hoist that swings a crate up to the gable
		ctx:Block("Foot", v(4.52, 0.5, 2.32), at(0, 0.25, 0.2), "Brick")
		for _, x in if silo then { -1.6 } else { -1.6, 1.6 } do
			ctx:Window(v(0.5, 0.4, 0.1), at(x, 1.15, -0.93))
		end
		local hook = at(0, 2.2 + lift, -1.3)
		ctx:Block("Hoist", v(0.12, 0.12, 0.4), hook * at(0, 0, 0.02), "BeamDark")
		local rope = ctx:Block("Rope", v(0.05, 0.4, 0.05), hook * at(0, -0.24, -0.02), "Path")
		ctx:Sway(rope, Vector3.zAxis, 7, hook)
		ctx:On(rope, function()
			ctx:Block("Load", v(0.32, 0.3, 0.3), hook * at(0, -0.58, -0.02), "Wood")
		end)
	end
	-- Sacks and crates
	ctx:Block("Crate", v(0.7, 0.7, 0.6), at(-1.55, 0.35, -1.12, 0, 12), "Wood")
	if not silo then
		ctx:Block("Crate", v(0.45, 0.45, 0.45), at(-1.5, 0.92, -1.1, 0, -16), "WoodLight")
		ctx:Ball("Sack", v(0.66, 0.8, 0.6), at(1.35, 0.32, -1.15), "Path")
		ctx:Ball("Sack", v(0.58, 0.66, 0.54), at(1.95, 0.26, -1.15), "Straw")
	end
	Trim.Barrel(ctx, 0.75, at(-2.15, 0, -1.15))
	if silo then
		ctx:Cylinder("Silo", v(1.1, siloHigh, 1.1), siloAt * at(0, siloHigh / 2, 0), "StoneLight")
		ctx:Cylinder("Band", v(1.18, 0.14, 1.18), siloAt * at(0, siloHigh - 0.3, 0), "Gold")
		Trim.Cap(ctx, 1.1, siloAt * at(0, siloHigh, 0), roof)
	end
	if cave then
		Trim.Lamp(ctx, at(if silo then 1 else 1.35, if silo then 1.5 else 1.35, -0.9))
		if level > 1 then
			Trim.Lamp(ctx, at(-1.05, 1.55, -0.9))
		end
	else
		Trim.Moss(ctx, 1.3, 0.3, 0.9, at(1.4, 2.4 + lift, 0.1, 0, 0, 0))
		if level > 1 then
			-- A lantern on the ridge lets the air through
			ctx:Block("Lantern", v(0.9, 0.5, 0.8), at(0, 2.6 + lift, 0.2), "WoodLight")
			ctx:Ball("Roof", v(1.25, 0.56, 1.1), at(0, 2.86 + lift, 0.2), roof .. "Dark")
		end
	end
end

-- Three stalls under striped cloth round a pole with a pennant. Raised, the middle stall grows into a round tent of rings;
-- at level 3 the tent is higher, its top gilded, and banners stand at both ends.
function Services.Market(ctx)
	local level = math.clamp(ctx.Level, 1, 3)
	local cave = ctx.Cave
	if ctx.Rank == 1 then
		ctx:Block("Stalls", v(4.6, 0.9, 1.8), at(0, 0.45, 0.2), "WoodLight")
		if level == 1 then
			ctx:Block("Awning", v(4.8, 0.3, 2.4), at(0, 1.7, 0.1, -14), "Red")
		elseif cave then
			ctx:Ball("Tent", if level == 2 then v(2.6, 1.8, 2.4) else v(3.6, 2, 2.8), at(0, 1.95, 0.1), "Red")
		else
			ctx:Ball("Tent", if level == 2 then v(2.6, 2.2, 2.4) else v(3.1, 2.7, 2.8), at(0, 1.95, 0.1), "Red")
		end
		return
	end
	local cloths = { "Red", "Yellow", "RoofTeal" }
	-- The tent: where its lowest ring hangs, and its rings from the widest up
	local tentAt = at(0, if cave then 2.05 else 2.3, 0.05)
	local thick = if cave then (if level == 3 then 0.22 else 0.28) else 0.36
	if ctx.Rank == 2 then
		ctx:Block("Stalls", v(4.6, 0.8, 1.5), at(0, 0.4, 0.1), "WoodLight")
		for i, color in cloths do
			if i ~= 2 or level == 1 then
				ctx:Block("Awning", v(1.5, 0.16, 2), at((i - 2) * 1.6, if i == 2 then 2.05 else 1.75, 0.1, -18), color)
			end
		end
		if level > 1 then
			local wide = if level == 3 then 2.7 else 2.3
			local high = if cave then (if level == 3 then 0.44 else 0.4) else (if level == 3 then 0.7 else 0.5)
			ctx:Cylinder("Tent", v(wide, high, wide), tentAt * at(0, high / 2, 0), "Yellow")
			ctx:Cylinder("Tent", v(wide * 0.5, high, wide * 0.5), tentAt * at(0, high * 1.5, 0), "White")
		end
		return
	end
	ctx:Block("Ground", v(4.9, 0.12, 2.9), at(0, 0.04, 0), if level == 3 then "StoneLight" else "Path")
	local goods = { { "Pumpkin", "Red" }, { "Bread", "Straw" }, { "LeafLight", "Purple" } }
	for i, color in cloths do
		local x = (i - 2) * 1.6
		local high = if i == 2 then 0.35 else 0
		ctx:Block("Table", v(1.36, 0.62, 0.8), at(x, 0.36, -0.5), if i == 2 then "WoodLight" else "Wood")
		if i ~= 2 or level == 1 then
			-- White cloth with a coloured band down the middle and a coloured hem
			ctx:Block("Awning", v(1.5, 0.12, 2), at(x, 1.75 + high, 0, -20), color)
			ctx:Block("Stripe", v(0.44, 0.14, 2.02), at(x, 1.76 + high, 0, -20), "White")
		end
		for j, good in goods[i] do
			ctx:Ball("Goods", v(0.52, 0.42, 0.52), at(x + (j - 1.5) * 0.62, 0.78, -0.55), good)
		end
	end
	-- Two back posts carry it all, so the front stays open
	local post = if level == 1 then 2.1 elseif cave then 2.1 else 2.4
	for _, side in { -1, 1 } do
		ctx:Block("Post", v(0.13, post, 0.13), at(side * 0.8, post / 2, 0.7), "Beam")
	end
	ctx:Block("Back", v(4.5, 0.9, 0.12), at(0, 0.5, 0.95), "Beam")
	local top = 0
	if level > 1 then
		local rings = if level == 3 then { 2.7, 2, 1.3, 0.6 } else { 2.3, 1.6, 0.9 }
		local colors = if level == 3 then { "Yellow", "White", "Purple", "Gold" } else { "Yellow", "White", "Yellow" }
		for i, wide in rings do
			ctx:Cylinder("Tent", v(wide, thick, wide), tentAt * at(0, thick * (i - 0.5), 0), colors[i])
		end
		top = tentAt.Position.Y + thick * #rings
		-- Lights hang from its rim
		for _, side in { -1, 1 } do
			ctx:Ball("Lamp", Vector3.one * 0.24, tentAt * at(side * rings[1] * 0.42, -0.14, -rings[1] * 0.22), "Glow")
		end
	end
	if level == 3 then
		for _, side in { -1, 1 } do
			local high = if cave then 2.7 else 3
			ctx:Block("Pole", v(0.1, high, 0.1), at(side * 2.32, high / 2, 0.95), "Beam")
			ctx:Block("Banner", v(0.06, 1.1, 0.5), at(side * 2.32, high - 0.65, 0.66), "Purple")
		end
	end
	if cave then
		ctx:Ball("Lamp", Vector3.one * 0.34, at(0, 1.45, -0.7), "Glow")
	elseif level == 1 then
		Trim.Flag(ctx, 2.95, 0.6, at(0, 0, 0.98), "Purple")
	else
		Trim.Flag(ctx, 0.9, 0.6, at(0, top - 0.05, 0.05), "Purple")
	end
end

-- One big light on a crooked post
function Services.Lantern(ctx)
	if ctx.Rank == 1 then
		ctx:Block("Post", v(0.26, 1.8, 0.26), at(0, 0.9, 0), "Beam")
		ctx:Ball("Lamp", v(0.8, 0.9, 0.8), at(0, 2.2, 0), "Glow")
		return
	end
	ctx:Cylinder("Foot", v(0.8, 0.32, 0.8), at(0, 0.16, 0), "Stone")
	ctx:Cylinder("Post", v(0.2, 1.7, 0.2), at(0, 1, 0, 0, 0, 3), "Beam")
	ctx:Ball("Lamp", v(0.66, 0.78, 0.66), at(-0.04, 2.2, 0), "Glow")
	ctx:Ball("Hat", v(0.94, 0.36, 0.94), at(-0.04, 2.6, 0), "RoofRed")
	if ctx.Rank == 3 then
		ctx:Cylinder("Dish", v(0.62, 0.1, 0.62), at(-0.04, 1.84, 0), "IronDark")
		ctx:Block("Rib", v(0.07, 0.76, 0.72), at(-0.04, 2.2, 0), "IronDark")
		ctx:Block("Rib", v(0.72, 0.76, 0.07), at(-0.04, 2.2, 0), "IronDark")
		ctx:Ball("Button", Vector3.one * 0.18, at(-0.04, 2.82, 0), "Gold")
		Trim.Moss(ctx, 0.5, 0.2, 0.4, at(0.18, 0.3, -0.14))
		ctx:Ball("Flower", Vector3.one * 0.15, at(0.22, 0.42, -0.24), "Pink")
	end
end

-- A tall guest house with a lower wing; signs to everywhere and a packed bag at the door
function Services.WayfarersHall(ctx)
	local wood = "PlasterMint"
	if ctx.Rank == 1 then
		ctx:Block("Wall", v(4.4, 1.6, 2.2), at(0, 0.8, 0.1), wood)
		ctx:Peak(2.9, 2.18, at(-0.9, 1.5, 0.1), "RoofBlue")
		return
	end
	ctx:Block("House", v(2.4, 1.7, 2.2), at(-1, 0.85, 0.2), wood)
	ctx:Block("Wing", v(2, 1.1, 1.8), at(1.2, 0.55, 0.35), "PlasterWarm")
	if ctx.Rank == 2 then
		ctx:Gable(2.4, 2.2, 1.75, at(-1, 1.7, 0.2), "RoofBlue", wood, 0.2)
		ctx:Wedge("Roof", v(2.3, 0.9, 2.3), at(1.25, 1.5, 0.25), "RoofBlueDark")
		return
	end
	ctx:Gable(2.4, 2.2, 1.75, at(-1, 1.7, 0.2), "RoofBlue", wood, 0.2)
	ctx:Wedge("Roof", v(2.3, 0.9, 2.3), at(1.25, 1.5, 0.25), "RoofBlueDark")
	-- Its emblem is a compass rose
	ctx:Cylinder("Compass", v(0.96, 0.12, 0.96), at(-1, 2.3, -0.92, 90), "Gold")
	ctx:Cylinder("Compass", v(0.74, 0.16, 0.74), at(-1, 2.3, -0.93, 90), "White")
	ctx:Block("Needle", v(0.12, 0.62, 0.08), at(-1, 2.3, -1.02, 0, 0, -35), "Red")
	Trim.Door(ctx, 0.72, 1.25, at(-1, 0, -0.93), "RoofBlueDark")
	ctx:Window(v(0.42, 0.5, 0.1), at(-1.85, 0.95, -0.92))
	ctx:Window(v(0.9, 0.42, 0.1), at(1.3, 0.62, -0.57))
	-- Signs on a crooked post
	ctx:Block("Post", v(0.13, 1.7, 0.13), at(0.55, 0.85, -1.15, 0, 0, -4), "Beam")
	ctx:Block("Sign", v(0.86, 0.24, 0.09), at(0.72, 1.5, -1.24, 0, 14, 5), "Yellow")
	ctx:Block("Sign", v(0.78, 0.24, 0.09), at(0.34, 1.18, -1.24, 0, -12, -6), "Coral")
	-- Backpack with a rolled blanket
	ctx:Block("Bag", v(0.62, 0.66, 0.46), at(1.7, 0.33, -1.1, 0, -14), "Wood")
	ctx:Cylinder("Blanket", v(0.32, 0.86, 0.32), at(1.7, 0.78, -1.1, 0, -14, 90), "Red")
	if ctx.Cave then
		Trim.Lamp(ctx, at(-0.35, 1.3, -0.9))
	else
		ctx:Block("Chimney", v(0.4, 1.1, 0.4), at(1.9, 1.75, 0.8), "StoneDark")
		ctx:Smoke(at(1.9, 2.35, 0.8))
	end
end

-- A barrel big enough to live in. Raised, a timbered room sits on it under the crooked roof and a chimney; at level 3 a
-- stair turret with a hat stands behind and the hoops are gilded. In a cave it grows a porch, kegs and lights instead.
function Services.Tavern(ctx)
	local lying = 90
	local level = math.clamp(ctx.Level, 1, 3)
	local cave = ctx.Cave
	-- How far the roof is lifted by the room under it
	local up = if level == 1 or cave then 0 else 0.8
	local turret = level == 3 and not cave
	local turretAt = at(-0.95, 0, 0.95)
	if ctx.Rank == 1 then
		if cave then
			local wide = 2.3 + (level - 1) * 0.1
			ctx:Cylinder("Barrel", v(wide, 2.5, wide), at(0, wide / 2, 0.1, lying), "Wood")
			ctx:Peak(
				1.8 + level * 0.2,
				2.48,
				at(0, if level == 1 then 1.75 else 1.9 - (level - 1) * 0.12, 0.1),
				"RoofRed"
			)
		else
			ctx:Cylinder("Barrel", v(2.3, 2.5, 2.3), at(0, 1.15, 0.1, lying), "Wood")
			ctx:Peak(1.8 + level * 0.2, 2.48, at(0, 1.75 + (level - 1) * 0.25, 0.1), "RoofRed")
		end
		return
	end
	ctx:Cylinder("Barrel", v(2.3, 2.3, 2.3), at(0, 1.15, 0.2, lying), "Wood")
	if ctx.Rank == 2 then
		if level < 3 or cave then
			ctx:Cylinder("Face", v(1.96, 0.1, 1.96), at(0, 1.15, -0.96, lying), "WoodLight")
		end
		if level == 1 then
			ctx:Gable(1.9, 2.3, 1, at(0, 1.8, 0.12), "RoofRed", "Wood", 0.3)
			ctx:Block("Door", v(0.66, 1.1, 0.1), at(0, 0.6, -1.03), "BeamDark")
		elseif cave then
			if level == 2 then
				ctx:Gable(1.9, 2.3, 1, at(0, 1.8, 0.12), "RoofRed", "Wood", 0.3)
			else
				ctx:Peak(2.1, 2.3, at(0, 1.9, 0.12), "RoofRed")
				ctx:Ball("Lamp", Vector3.one * 0.3, at(-0.7, 1.75, -1.1), "Glow")
			end
			ctx:Block("Porch", v(1.1, 0.16, 0.5), at(0, 1.45, -1.2, -20), "RoofRedDark")
		else
			ctx:Block("Room", v(1.7, 0.9, 2.1), at(0, 2.25, 0.15), "Plaster")
			if turret then
				ctx:Peak(1.9, 2.04, at(0, 2.7, 0.15), "RoofRed")
				ctx:Cylinder("Turret", v(0.7, 3.5, 0.7), turretAt * at(0, 1.75, 0), "StoneLight")
				Trim.Cap(ctx, 0.7, turretAt * at(0, 3.5, 0), "RoofRedDark")
			else
				ctx:Gable(1.9, 2.3, 1, at(0, 2.6, 0.12), "RoofRed", "Plaster", 0.3)
			end
		end
		return
	end
	ctx:Cylinder("Face", v(1.96, 0.1, 1.96), at(0, 1.15, -0.96, lying), "WoodLight")
	for _, z in { -0.72, 1.1 } do
		ctx:Cylinder("Hoop", v(2.42, 0.2, 2.42), at(0, 1.2, z, lying), if level == 3 then "Gold" else "IronDark")
	end
	-- A crooked little roof sits on it like a hat
	for _, side in { -1, 1 } do
		ctx:Block("Roof", v(1.5, 0.2, 2.6), at(side * 0.62, 2.28 + up, 0.12, 0, 0, side * -36), "RoofRed")
	end
	ctx:Block("Ridge", v(0.3, 0.2, 2.8), at(0, 2.76 + up, 0.08), "RoofRedDark")
	if up > 0 then
		-- The room under the roof, its gables filled up to the ridge
		ctx:Block("Room", v(1.7, 0.94, 2.1), at(0, 2.32, 0.15), "Plaster")
		for _, side in { -1, 1 } do
			ctx:Wedge("Gable", v(2.1, 0.62, 0.85), at(side * 0.425, 3.1, 0.15, 0, side * -90), "Plaster")
		end
		ctx:Window(v(0.56, 0.5, 0.1), at(0, 2.5, -0.91))
	end
	Trim.Door(ctx, 0.72, 1.2, at(0, 0.12, -1.03), "BeamDark")
	for _, side in { -1, 1 } do
		Trim.Porthole(ctx, 0.36, at(side * 0.62, if side < 0 then 1.25 else 1, -1.02))
		ctx:Block("Sill", v(0.44, 0.6, 1.8), at(side * 0.95, 0.25, 0.2), "StoneDark")
	end
	ctx:Block("Step", v(1.1, 0.14, 0.36), at(0, 0.07, -1.22), "Stone")
	-- The sign: a foaming mug
	ctx:Block("Arm", v(0.1, 0.1, 0.5), at(0.86, 1.8, -1.1), "Beam")
	local mug = ctx:Cylinder("Mug", v(0.34, 0.4, 0.34), at(0.86, 1.48, -1.28), "Yellow")
	ctx:Sway(mug, Vector3.zAxis, 9, at(0.86, 1.8, -1.28))
	ctx:On(mug, function()
		ctx:Ball("Foam", v(0.42, 0.24, 0.4), at(0.86, 1.7, -1.28), "White")
	end)
	if not turret then
		Trim.Barrel(ctx, 0.62, at(1.2, 0, -1.15))
	end
	if level == 1 then
		ctx:Smoke(at(0, 2.8, 0.9))
	elseif cave then
		-- No room to rise under the rock: a porch, more kegs and lights
		ctx:Block("Porch", v(0.96, 0.12, 0.5), at(0, 1.47, -1.2, -22), if level == 3 then "Red" else "RoofRedDark")
		Trim.Barrel(ctx, 0.62, at(-1.2, 0, -1.15))
		for _, side in { -1, 1 } do
			ctx:Ball("Lamp", Vector3.one * 0.22, at(side * 0.62, 1.72, -1.1), "Glow")
		end
		if level == 3 then
			Trim.Barrel(ctx, 0.5, at(1.2, 0.62, -1.15))
			ctx:Ball("Lamp", Vector3.one * 0.26, at(0, 2.02, -1.1), "Glow")
		end
		ctx:Smoke(at(0, 2.8, 0.9))
	elseif turret then
		ctx:Cylinder("Turret", v(0.7, 3.5, 0.7), turretAt * at(0, 1.75, 0), "StoneLight")
		Trim.Cap(ctx, 0.7, turretAt * at(0, 3.5, 0), "RoofRedDark")
		for _, side in { -1, 1 } do
			ctx:Ball("Lamp", Vector3.one * 0.24, at(side * 0.72, 2.1, -1), "Glow")
		end
		ctx:Smoke(at(0, 3.7, 0.9))
	else
		ctx:Block("Chimney", v(0.36, 1, 0.36), at(0.5, 3.45, 0.9), "StoneDark")
		Trim.Lamp(ctx, at(-0.5, 2.02, -0.98))
		ctx:Smoke(at(0.5, 4, 0.9))
	end
end

-- Two towers with a drawbridge between them; its planks reach out to a friend
function Services.BridgeHouse(ctx)
	if ctx.Rank == 1 then
		ctx:Block("Gate", v(2.7, 2.1, 1), at(0, 1.05, 0.6), "Stone")
		ctx:Block("Deck", v(1.2, 0.2, 2.7), at(0, 0.15, -0.1), "WoodLight")
		return
	end
	for _, side in { -1, 1 } do
		ctx:Cylinder("Tower", v(0.86, 2, 0.86), at(side * 0.86, 1, 0.6), "Stone")
		if ctx.Rank == 3 then
			Trim.Cap(ctx, 0.86, at(side * 0.86, 2, 0.6), "RoofOrange")
		end
	end
	ctx:Block("Deck", v(1.1, 0.16, 2.8), at(0, 0.14, -0.05), "WoodLight")
	if ctx.Rank == 2 then
		ctx:Block("Beam", v(2.6, 0.6, 1), at(0, 2.1, 0.6), "RoofOrange")
		return
	end
	for _, z in { -1.05, -0.35 } do
		ctx:Block("Plank", v(1.16, 0.08, 0.3), at(0, 0.23, z), "Wood")
	end
	ctx:Block("Beam", v(1.3, 0.3, 0.5), at(0, 1.6, 0.6), "Beam")
	-- The winch turns, two ropes hold the bridge
	local winch = ctx:Cylinder("Winch", v(0.36, 1, 0.36), at(0, 1.95, 0.6, 0, 0, 90), "Wood")
	ctx:Spin(winch, Vector3.yAxis * 0.5)
	for _, side in { -1, 1 } do
		local from, to = v(side * 0.48, 1.9, 0.5), v(side * 0.5, 0.3, -1.25)
		local rope = to - from
		ctx:Block("Rope", v(0.07, 0.07, rope.Magnitude), CFrame.lookAt(from + rope / 2, to), "Path")
	end
	-- Two hearts of one kind: the flags of both towns
	ctx:Block("Banner", v(0.44, 0.9, 0.08), at(-0.86, 1.2, 0.14), "Red")
	ctx:Block("Banner", v(0.44, 0.9, 0.08), at(0.86, 1.2, 0.14), "Blue")
	ctx:Ball("Lamp", Vector3.one * 0.3, at(0, 1.3, 0.35), "Glow")
	Trim.Moss(ctx, 0.8, 0.3, 0.5, at(-1, 0.1, 0.3))
end

-- A bell, a slate and two pencils as tall as a door. Raised, it has a second floor and a clock under the bell; at level 3
-- a round tower with a dome and a telescope stands at its end. In a cave it gets the clock and lamps, then a low tower.
function Services.School(ctx)
	local level = math.clamp(ctx.Level, 1, 3)
	local cave = ctx.Cave
	local lift = if level == 1 or cave then 0 else 0.9
	local dome = level == 3
	local domeAt = at(1.75, 0, -0.15)
	local domeHigh = if cave then 2.2 else 3.5
	if ctx.Rank == 1 then
		if cave then
			local more = (level - 1) * 0.1
			ctx:Block("Wall", v(4.6 + more, 1.5 + more, 2 + more * 2), at(0, 0.75 + more / 2, 0.2), "Plaster")
			ctx:Peak(2.4, 4.58 + more, at(0, 1.4 + more, 0.2, 0, 90), "RoofTeal")
		else
			local more = if level == 1 then 0 elseif level == 2 then 0.9 else 1.25
			ctx:Block("Wall", v(4.6, 1.5 + more, 2), at(0, (1.5 + more) / 2, 0.2), "Plaster")
			ctx:Peak(2.4, 4.58, at(0, 1.4 + more, 0.2, 0, 90), "RoofTeal")
		end
		return
	end
	ctx:Block("Wall", v(4.4, 1.3 + lift, 1.8), at(0, (1.3 + lift) / 2, 0.35), "Plaster")
	ctx:Block("Tower", v(1.4, 1.9 + lift, 0.9), at(0, (1.9 + lift) / 2, -0.6), "PlasterWarm")
	if ctx.Rank == 2 then
		ctx:Peak(2.1, 4.38, at(0, 1.25 + lift, 0.35, 0, 90), "RoofTeal")
		if dome then
			ctx:Cylinder("Tower", v(1.3, domeHigh, 1.3), domeAt * at(0, domeHigh / 2, 0), "PlasterWarm")
			ctx:Ball("Dome", v(1.3, 1.1, 1.3), domeAt * at(0, domeHigh, 0), "Marble")
		elseif cave and level == 2 then
			ctx:Peak(1.2, 0.86, at(0, 1.9, -0.6), "RoofTealDark")
			ctx:Cylinder("Clock", v(0.5, 0.1, 0.5), at(0, 1.5, -1.07, 90), "White")
		else
			ctx:Gable(1.4, 0.9, 0.7, at(0, 1.9 + lift, -0.6), "RoofTealDark", "Plaster", 0.2)
		end
		return
	end
	for _, side in { -1, 1 } do
		ctx:Wedge(
			"Roof",
			v(4.7, 1.05, 1.15),
			at(0, 1.8 + lift, 0.35 + side * 0.57, 0, if side < 0 then 0 else 180),
			"RoofTeal"
		)
	end
	-- The bell hangs under its own little roof
	for _, side in { -1, 1 } do
		ctx:Block("Post", v(0.14, 0.5, 0.7), at(side * 0.55, 2.1 + lift, -0.6), "Beam")
	end
	local bell = ctx:Ball("Bell", v(0.5, 0.56, 0.5), at(0, 2.08 + lift, -0.65), "Gold")
	ctx:Sway(bell, Vector3.zAxis, 22, at(0, 2.35 + lift, -0.65))
	for _, side in { -1, 1 } do
		ctx:Wedge("Roof", v(1.25, 0.6, 0.9), at(side * 0.45, 2.62 + lift, -0.62, 0, side * -90), "RoofTealDark")
	end
	Trim.Door(ctx, 0.66, 1.15, at(0, 0, -1.07), "Beam")
	for _, x in { -1.75, -1.05, 1.05, 1.75 } do
		-- The tower of level 3 stands where the last window was
		if not (dome and x > 1.5) then
			ctx:Window(v(0.44, 0.62, 0.1), at(x, 0.72, -0.56))
			if lift > 0 then
				ctx:Window(v(0.44, 0.62, 0.1), at(x, 1.68, -0.56))
			end
		end
	end
	for _, side in { -1, 1 } do
		ctx:Cylinder("Pencil", v(0.26, 1.1, 0.26), at(side * 1, 0.55, -1.2), if side < 0 then "Yellow" else "Coral")
		ctx:Ball("Tip", v(0.26, 0.5, 0.26), at(side * 1, 1.1, -1.2), "WoodLight")
	end
	if level == 1 then
		return
	end
	local clock = if cave then at(0, 1.52, -1.06, 90) else at(0, 2.05, -1.06, 90)
	local face = if cave then 0.46 else 0.62
	ctx:Cylinder("Clock", v(face + 0.16, 0.08, face + 0.16), clock, if dome then "Gold" else "RoofTealDark")
	ctx:Cylinder("Clock", v(face, 0.12, face), clock, "White")
	if dome then
		ctx:Cylinder("Tower", v(1.3, domeHigh, 1.3), domeAt * at(0, domeHigh / 2, 0), "PlasterWarm")
		ctx:Cylinder("Band", v(1.4, 0.14, 1.4), domeAt * at(0, domeHigh - 0.05, 0), "Gold")
		ctx:Ball("Dome", v(1.3, 1.1, 1.3), domeAt * at(0, domeHigh, 0), "Marble")
		local long = if cave then 0.6 else 0.9
		ctx:Cylinder("Telescope", v(0.22, long, 0.22), domeAt * at(0, domeHigh + 0.38, -0.3, -50), "Copper")
	elseif not cave then
		ctx:Block("Band", v(4.46, 0.12, 1.86), at(0, 1.25, 0.35), "RoofTealDark")
	end
	if cave then
		Trim.Lamp(ctx, at(-1.4, 1.2, -0.56))
		if not dome then
			Trim.Lamp(ctx, at(1.4, 1.2, -0.56))
		end
	end
end

-- Steaming pools that spill from one into the next
function Services.Springs(ctx)
	if ctx.Rank == 1 then
		ctx:Block("Rock", v(4.6, 0.5, 2.6), at(0, 0.25, 0), "Stone")
		ctx:Cylinder("Water", v(2.3, 0.1, 2.3), at(0, 0.52, 0), "Water")
		return
	end
	ctx:Cylinder("Rim", v(2.5, 1.3, 2.5), at(-1.15, 0.65, 0.2), "Stone")
	ctx:Cylinder("Water", v(2.05, 0.1, 2.05), at(-1.15, 1.28, 0.2), "Water")
	ctx:Cylinder("Rim", v(2.5, 0.6, 2.5), at(1.15, 0.3, -0.15), "StoneLight")
	ctx:Cylinder("Water", v(2.1, 0.1, 2.1), at(1.15, 0.58, -0.15), "WaterDeep")
	if ctx.Rank == 2 then
		ctx:Ball("Rock", v(1.6, 2.6, 1.2), at(0.2, 0.9, 0.85), "StoneDark")
		return
	end
	ctx:Block("Fall", v(0.7, 0.12, 0.5), at(0.1, 1.27, 0, 0, 10), "Water")
	ctx:Block("Fall", v(0.14, 0.75, 0.5), at(0.42, 0.95, -0.06, 0, 10, 8), "Foam")
	ctx:Ball("Foam", v(0.7, 0.2, 0.7), at(0.55, 0.62, -0.1), "Foam")
	-- Boulders lean over the pools
	ctx:Ball("Rock", v(1.5, 2.9, 1.1), at(-0.3, 1, 0.92, 0, 0, 8), "StoneDark")
	ctx:Ball("Rock", v(1.1, 1.7, 0.9), at(0.8, 0.7, 1.02), "Stone")
	Trim.Moss(ctx, 1.1, 0.5, 0.9, at(-0.5, 2.3, 0.9, 0, 0, 8))
	ctx:Ball("Rock", v(0.7, 0.6, 0.6), at(-0.05, 0.2, -1.15), "StoneDark")
	-- Someone left a duck, a bucket and a towel
	ctx:Ball("Duck", v(0.34, 0.24, 0.26), at(1.5, 0.72, -0.4), "Yellow")
	ctx:Ball("Duck", Vector3.one * 0.18, at(1.4, 0.88, -0.44), "Yellow")
	ctx:Block("Rail", v(0.7, 0.08, 0.08), at(-1.9, 0.75, -1.15), "Beam")
	ctx:Block("Towel", v(0.46, 0.5, 0.1), at(-1.9, 0.56, -1.17), "Coral")
	ctx:Ball("Bather", Vector3.one * 0.36, at(-1.5, 1.42, 0.1), "Skin")
	ctx:Ball("Bather", v(0.4, 0.2, 0.4), at(-1.5, 1.6, 0.1), "White")
	ctx:Smoke(at(-1.15, 1.5, 0.2))
	if ctx.Cave then
		Trim.GlowCap(ctx, 0.4, at(2.2, 0, 1.15))
		ctx:Ball("Lamp", Vector3.one * 0.24, at(1.1, 1.5, 0.75), "GlowTeal")
	else
		ctx:Ball("Fern", v(0.8, 0.9, 0.6), at(1.95, 0.4, 1.1), "LeafLight")
		ctx:Ball("Flower", Vector3.one * 0.2, at(1.8, 0.86, 0.95), "Pink")
	end
end

-- Domes over warm water, columns in front. Raised, the great dome stands on an upper hall with round windows; at level 3
-- two slim steam towers with golden heads rise behind. In a cave the side domes swell and the towers stay low.
function Services.Bathhouse(ctx)
	local level = math.clamp(ctx.Level, 1, 3)
	local cave = ctx.Cave
	local lift = if level == 1 or cave then 0 else 0.8
	local towers = level == 3
	local towerHigh = if cave then 2.5 else 3.6
	if ctx.Rank == 1 then
		if level == 1 then
			ctx:Block("Wall", v(4.6, 1.3, 2.2), at(0, 0.65, 0.2), "Marble")
			ctx:Ball("Dome", v(2, 2.8, 2), at(0, 1.3, 0.2), "RoofTeal")
		elseif cave then
			local high = if level == 2 then 1.3 else 1.5
			ctx:Block("Wall", v(4.6, high, 2.2), at(0, high / 2, 0.2), "Marble")
			ctx:Ball("Dome", if level == 2 then v(2.6, 3.2, 2.2) else v(3.3, 2.8, 2.4), at(0, high, 0.2), "RoofTeal")
		else
			local high = if level == 2 then 1.7 else 2
			ctx:Block("Wall", v(4.6, high, 2.2), at(0, high / 2, 0.2), "Marble")
			ctx:Ball("Dome", if level == 2 then v(2, 2.8, 2) else v(2.3, 3, 2.3), at(0, high + 0.2, 0.2), "RoofTeal")
		end
		return
	end
	ctx:Block("Wall", v(4.4, 1.2, 2), at(0, 0.6, 0.4), "Marble")
	ctx:Ball("Dome", v(2, 2.5, 2), at(0, 1.4 + lift, 0.4), "RoofTeal")
	local side = if cave and level > 1 then v(1.5, 2.3, 1.5) else v(1.3, 1.5, 1.3)
	if ctx.Rank == 3 or not towers then
		for _, way in { -1, 1 } do
			ctx:Ball("Dome", side, at(way * 1.5, 1.25, 0.4), "RoofTealDark")
		end
	end
	if ctx.Rank == 2 then
		if level == 1 then
			ctx:Block("Water", v(1.8, 0.16, 0.7), at(0, 0.1, -1.05), "Water")
			return
		end
		if towers then
			for _, way in { -1, 1 } do
				ctx:Cylinder("Tower", v(0.5, towerHigh, 0.5), at(way * 2.15, towerHigh / 2, 1.05), "StoneLight")
			end
		end
		if cave then
			ctx:Block("Porch", v(4.4, 0.16, 0.5), at(0, 1.22, -0.78), "Coral")
		else
			ctx:Block("Hall", v(2.5, lift, 1.9), at(0, 1.2 + lift / 2, 0.4), "Marble")
		end
		return
	end
	ctx:Block("Cornice", v(4.6, 0.16, 2.2), at(0, 1.24, 0.4), if towers then "Gold" else "Coral")
	ctx:Cylinder("Drum", v(2.1, 0.3, 2.1), at(0, 1.42 + lift, 0.4), "White")
	ctx:Ball("Tip", Vector3.one * 0.28, at(0, 2.7 + lift, 0.4), "Gold")
	for _, x in { -2, -1, 1, 2 } do
		ctx:Cylinder("Column", v(0.26, 1.15, 0.26), at(x, 0.58, -0.78), "White")
	end
	ctx:Block("Dark", v(1, 1, 0.1), at(0, 0.5, -0.62), "RoofTealDark")
	for _, way in { -1, 1 } do
		Trim.Porthole(ctx, 0.46, at(way * 1.5, 0.66, -0.62))
	end
	ctx:Block("Basin", v(1.9, 0.3, 0.75), at(0, 0.15, -1.08), "StoneLight")
	ctx:Block("Water", v(1.6, 0.06, 0.5), at(0, 0.31, -1.08), "Water")
	for i, place in { v(-0.3, 0.42, -1.1), v(0.1, 0.5, -1.05), v(0.42, 0.4, -1.12) } do
		ctx:Ball("Bubble", Vector3.one * (0.26 + i % 2 * 0.08), CFrame.new(place), "White")
	end
	ctx:Smoke(at(1.5, 2, 0.4))
	if level == 1 then
		return
	end
	if cave then
		-- A roof over the columns, lit from below
		ctx:Block("Porch", v(4.5, 0.16, 0.5), at(0, 1.23, -0.78), "Coral")
	else
		ctx:Block("Hall", v(2.5, lift, 1.9), at(0, 1.2 + lift / 2, 0.4), "Marble")
		ctx:Block("Cornice", v(2.7, 0.14, 2.1), at(0, 1.22 + lift, 0.4), "Coral")
		for _, way in { -1, 1 } do
			Trim.Porthole(ctx, 0.4, at(way * 0.62, 1.2 + lift * 0.55, -0.57))
		end
	end
	if towers then
		for _, way in { -1, 1 } do
			ctx:Cylinder("Tower", v(0.5, towerHigh, 0.5), at(way * 2.15, towerHigh / 2, 1.05), "StoneLight")
			ctx:Ball("Head", v(0.64, if cave then 0.7 else 0.9, 0.64), at(way * 2.15, towerHigh, 1.05), "Gold")
		end
	else
		for _, way in { -1, 1 } do
			ctx:Ball("Lamp", Vector3.one * 0.26, at(way * 1, 1.3 + (if cave then 0.12 else 0), -0.78), "Glow")
		end
	end
end

-- A shell of rings that throws the music out into the street. Raised, the shell is wider and higher and two pylons stand
-- up behind it; at level 3 the pylons are taller with golden heads and banners, and the shell has a golden rim. In a cave
-- there is no room above: footlights and lamps on the rim, then gold.
function Services.EchoHall(ctx)
	local back = ctx.Fit.D / 2
	local level = math.clamp(ctx.Level, 1, 3)
	local cave = ctx.Cave
	local grown = level > 1 and not cave
	-- The widest ring and the height of its middle
	local shell = if grown then 4.8 else 4.3
	local middle = if grown then 2 else 1.75
	local pylon = if level == 3 then 5.2 else 4.3
	if ctx.Rank == 1 then
		if level == 1 then
			ctx:Block("Stage", v(4.6, 0.4, ctx.Fit.D - 0.4), at(0, 0.2, 0), "Wood")
			ctx:Cylinder("Shell", v(4.2, back * 0.8, 4.2), at(0, 1.7, back * 0.45, 90), "RoofPlum")
		elseif cave then
			local high = 0.4 + (level - 1) * 0.15
			ctx:Block("Stage", v(4.6 + (level - 1) * 0.1, high, ctx.Fit.D - 0.4), at(0, high / 2, 0), "Wood")
			ctx:Cylinder("Shell", v(4.2, back * (0.7 + level * 0.1), 4.2), at(0, 1.7, back * 0.45, 90), "RoofPlum")
		else
			local wide = if level == 2 then 4.7 else 4.9
			ctx:Block("Stage", v(4.6, 0.4, ctx.Fit.D - 0.4), at(0, 0.2, 0), "Wood")
			ctx:Cylinder("Shell", v(wide, back * 0.8, wide), at(0, wide / 2 - 0.4, back * 0.45, 90), "RoofPlum")
		end
		return
	end
	if cave then
		ctx:Block("Stage", v(4.7, 0.4, 2.7), at(0, 0.2, 0), "WoodLight")
	else
		ctx:Cylinder("Stage", v(4.7, 0.4, 4.7), at(0, 0.2, 0), "WoodLight")
	end
	local rings: { { any } }
	if ctx.Rank == 3 then
		rings = {
			{ shell, "RoofPlum" },
			{ shell - 0.6, "Coral" },
			{ shell - 1.2, "Yellow" },
			{ shell - 1.8, "White" },
			{ shell - 2.4, "RoofPlumDark" },
		}
		if grown then
			table.insert(rings, { shell - 3, "Coral" })
		end
	elseif level == 1 then
		rings = { { 4.3, "RoofPlum" }, { 3.4, "Coral" }, { 2.4, "Yellow" } }
	elseif cave then
		rings = { { 4.3, "RoofPlum" }, { 3.4, if level == 3 then "Gold" else "Coral" }, { 2.4, "Yellow" } }
	else
		rings = { { shell, "RoofPlum" }, { shell - 1.3, if level == 3 then "Gold" else "Coral" } }
	end
	-- Each ring lies a little before the bigger one, so they read as steps into the shell
	for i, ring in rings do
		local width: number, color: string = ring[1], ring[2]
		local thick = if i == 1 then back * 0.7 else 0.12
		local z = if i == 1 then back - 0.15 - thick / 2 else back - 0.15 - back * 0.7 - (i - 1) * 0.07
		ctx:Cylinder("Shell", v(width, thick, width), at(0, middle - (shell - width) * 0.3, z, 90), color)
	end
	local lights = if cave then -1.2 else -2
	if ctx.Rank == 2 then
		if grown then
			for _, side in { -1, 1 } do
				ctx:Cylinder(
					"Pylon",
					v(0.5, pylon, 0.5),
					at(side * 2.1, pylon / 2, 1.5),
					if level == 3 then "Gold" else "RoofPlumDark"
				)
			end
		elseif level > 1 then
			ctx:Block("Lights", v(3 + level * 0.4, 0.2, 0.2), at(0, 0.5, lights), "Glow")
		end
		return
	end
	-- The band: a big drum, a bass and two horns
	ctx:Cylinder("Drum", v(0.95, 0.6, 0.95), at(-0.75, 0.72, -back * 0.42, 0, 0, 0), "Red")
	ctx:Cylinder("Skin", v(0.86, 0.08, 0.86), at(-0.75, 1.04, -back * 0.42), "White")
	ctx:Ball("Bass", v(0.8, 0.86, 0.36), at(0.6, 0.84, -back * 0.38, 12, 0, -8), "Wood")
	ctx:Ball("Bass", v(0.6, 0.66, 0.34), at(0.66, 1.3, -back * 0.34, 12, 0, -8), "Wood")
	ctx:Block("Neck", v(0.12, 1.1, 0.1), at(0.76, 1.86, -back * 0.36, 12, 0, -8), "BeamDark")
	ctx:Block("Strings", v(0.05, 1.2, 0.05), at(0.65, 1.2, -back * 0.5, 12, 0, -8), "White")
	for _, side in { -1, 1 } do
		ctx:Cylinder("Horn", v(0.24, 1.7, 0.24), at(side * 2.1, 1.2, -back * 0.1, 0, 0, side * -4), "Copper")
		ctx:Ball("Bell", v(0.72, 0.3, 0.72), at(side * 2.04, 2.1, -back * 0.1 - 0.1, -60), "Gold")
	end
	-- Rows of seats fit only outdoors
	if not cave then
		for _, side in { -1, 1 } do
			ctx:Block("Bench", v(1.3, 0.24, 0.32), at(side * 1.1, 0.52, -1.75, 0, side * -14), "Beam")
		end
	end
	local star = ctx:Ball(
		"Star",
		if level == 3 then v(0.64, 0.64, 0.28) else v(0.5, 0.5, 0.24),
		at(0, middle + 1.87, if cave then -0.02 else 0.35),
		"Glow"
	)
	ctx:Sway(star, Vector3.zAxis, 12)
	ctx:Smoke(at(0, 2, -back * 0.4))
	if level == 1 then
		return
	end
	if level == 3 then
		-- A golden rim round the mouth of the shell
		local z = back - 0.15 - back * 0.7 - 0.03
		ctx:Cylinder("Rim", v(shell, 0.06, shell), at(0, middle, z, 90), "Gold")
	end
	if grown then
		for _, side in { -1, 1 } do
			ctx:Cylinder("Pylon", v(0.5, pylon, 0.5), at(side * 2.1, pylon / 2, 1.5), "RoofPlumDark")
			ctx:Ball("Head", v(0.74, 0.9, 0.74), at(side * 2.1, pylon, 1.5), if level == 3 then "Gold" else "RoofPlum")
			if level == 3 then
				ctx:Block("Banner", v(0.5, 1.1, 0.06), at(side * 2.1, pylon - 0.9, 1.22), "Coral")
			else
				ctx:Ball("Lamp", Vector3.one * 0.26, at(side * 1.1, 0.5, lights), "Glow")
			end
		end
	else
		-- Under the rock: footlights along the stage, and lamps on the rim of the shell
		for _, x in if level == 3 then { -1.8, -0.6, 0.6, 1.8 } else { -1.2, 0, 1.2 } do
			ctx:Ball("Lamp", Vector3.one * 0.26, at(x, 0.5, lights), "Glow")
		end
		for _, side in { -1, 1 } do
			ctx:Ball("Lamp", Vector3.one * 0.3, at(side * 1.6, 3.2, 0.2), if level == 3 then "GlowTeal" else "Glow")
		end
	end
end

return Services
