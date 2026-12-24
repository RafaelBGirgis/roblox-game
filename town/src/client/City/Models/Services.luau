--!strict
-- What the people need besides goods, see Ctx for how to draw.
local Ctx = require(script.Parent.Ctx)
local Trim = require(script.Parent.Trim)

type C = Ctx.Ctx
local at, v = Ctx.At, Vector3.new

local Services: { [string]: (ctx: C) -> () } = {}

-- A long barrel-roofed barn, with what does not fit inside piled up in front
function Services.Storehouse(ctx)
	local roof = ctx:Pick({ "RoofGreen", "RoofTeal", "RoofOrange" })
	if ctx.Rank == 1 then
		ctx:Block("Wall", v(4.5, 1.3, 2.3), at(0, 0.65, 0.1), "PlasterWarm")
		ctx:Cylinder("Roof", v(2.5, 4.7, 2.5), at(0, 1.25, 0.1, 0, 0, 90), roof)
		return
	end
	ctx:Block("Wall", v(4.4, 1.3, 2.2), at(0, 0.65, 0.2), "PlasterWarm")
	ctx:Cylinder("Roof", v(2.4, 4.6, 2.4), at(0, 1.3, 0.2, 0, 0, 90), roof)
	ctx:Block("Porch", v(1.8, 1.7, 0.7), at(0, 0.85, -0.8), "WoodLight")
	if ctx.Rank == 2 then
		ctx:Gable(1.8, 0.8, 0.75, at(0, 1.6, -0.75), roof .. "Dark", "WoodLight", 0.2)
		return
	end
	for _, x in { -2.2, 2.2 } do
		ctx:Cylinder("Rib", v(2.56, 0.22, 2.56), at(x, 1.3, 0.2, 0, 0, 90), roof .. "Dark")
	end
	ctx:Gable(1.8, 0.9, 0.75, at(0, 1.6, -0.75), roof, "WoodLight", 0.2)
	-- Double doors, a round eye above
	for _, side in { -1, 1 } do
		ctx:Block("Door", v(0.62, 1.2, 0.1), at(side * 0.33, 0.6, -1.17), "Beam")
	end
	Trim.Porthole(ctx, 0.36, at(0, 1.72, -1.22))
	-- Sacks and crates
	ctx:Block("Crate", v(0.7, 0.7, 0.6), at(-1.55, 0.35, -1.12, 0, 12), "Wood")
	ctx:Block("Crate", v(0.45, 0.45, 0.45), at(-1.5, 0.92, -1.1, 0, -16), "WoodLight")
	ctx:Ball("Sack", v(0.66, 0.8, 0.6), at(1.35, 0.32, -1.15), "Path")
	ctx:Ball("Sack", v(0.58, 0.66, 0.54), at(1.95, 0.26, -1.15), "Straw")
	Trim.Barrel(ctx, 0.75, at(-2.15, 0, -1.15))
	if ctx.Cave then
		Trim.Lamp(ctx, at(1.35, 1.35, -0.9))
	else
		Trim.Moss(ctx, 1.3, 0.3, 0.9, at(1.4, 2.4, 0.1, 0, 0, 0))
	end
end

-- Three stalls under striped cloth round a pole with a pennant
function Services.Market(ctx)
	if ctx.Rank == 1 then
		ctx:Block("Stalls", v(4.6, 0.9, 1.8), at(0, 0.45, 0.2), "WoodLight")
		ctx:Block("Awning", v(4.8, 0.3, 2.4), at(0, 1.7, 0.1, -14), "Red")
		return
	end
	local cloths = { "Red", "Yellow", "RoofTeal" }
	if ctx.Rank == 2 then
		ctx:Block("Stalls", v(4.6, 0.8, 1.5), at(0, 0.4, 0.1), "WoodLight")
		for i, color in cloths do
			ctx:Block("Awning", v(1.5, 0.16, 2), at((i - 2) * 1.6, if i == 2 then 2.05 else 1.75, 0.1, -18), color)
		end
		return
	end
	ctx:Block("Ground", v(4.9, 0.12, 2.9), at(0, 0.04, 0), "Path")
	local goods = { { "Pumpkin", "Red" }, { "Bread", "Straw" }, { "LeafLight", "Purple" } }
	for i, color in cloths do
		local x = (i - 2) * 1.6
		local high = if i == 2 then 0.35 else 0
		ctx:Block("Table", v(1.36, 0.62, 0.8), at(x, 0.36, -0.5), if i == 2 then "WoodLight" else "Wood")
		-- White cloth with a coloured band down the middle and a coloured hem
		ctx:Block("Awning", v(1.5, 0.12, 2), at(x, 1.75 + high, 0, -20), color)
		ctx:Block("Stripe", v(0.44, 0.14, 2.02), at(x, 1.76 + high, 0, -20), "White")
		for j, good in goods[i] do
			ctx:Ball("Goods", v(0.52, 0.42, 0.52), at(x + (j - 1.5) * 0.62, 0.78, -0.55), good)
		end
	end
	-- Two back posts carry it all, so the front stays open
	for _, side in { -1, 1 } do
		ctx:Block("Post", v(0.13, 2.1, 0.13), at(side * 0.8, 1.05, 0.7), "Beam")
	end
	ctx:Block("Back", v(4.5, 0.9, 0.12), at(0, 0.5, 0.95), "Beam")
	if ctx.Cave then
		ctx:Ball("Lamp", Vector3.one * 0.34, at(0, 1.45, -0.7), "Glow")
	else
		Trim.Flag(ctx, 2.95, 0.6, at(0, 0, 0.98), "Purple")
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

-- A barrel big enough to live in
function Services.Tavern(ctx)
	local lying = 90
	if ctx.Rank == 1 then
		ctx:Cylinder("Barrel", v(2.3, 2.5, 2.3), at(0, 1.15, 0.1, lying), "Wood")
		ctx:Peak(2, 2.48, at(0, 1.75, 0.1), "RoofRed")
		return
	end
	ctx:Cylinder("Barrel", v(2.3, 2.3, 2.3), at(0, 1.15, 0.2, lying), "Wood")
	ctx:Cylinder("Face", v(1.96, 0.1, 1.96), at(0, 1.15, -0.96, lying), "WoodLight")
	if ctx.Rank == 2 then
		ctx:Gable(1.9, 2.3, 1, at(0, 1.8, 0.12), "RoofRed", "Wood", 0.3)
		ctx:Block("Door", v(0.66, 1.1, 0.1), at(0, 0.6, -1.03), "BeamDark")
		return
	end
	for _, z in { -0.72, 1.1 } do
		ctx:Cylinder("Hoop", v(2.42, 0.2, 2.42), at(0, 1.2, z, lying), "IronDark")
	end
	-- A crooked little roof sits on it like a hat
	for _, side in { -1, 1 } do
		ctx:Block("Roof", v(1.5, 0.2, 2.6), at(side * 0.62, 2.28, 0.12, 0, 0, side * -36), "RoofRed")
	end
	ctx:Block("Ridge", v(0.3, 0.2, 2.8), at(0, 2.76, 0.08), "RoofRedDark")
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
	Trim.Barrel(ctx, 0.62, at(1.2, 0, -1.15))
	ctx:Smoke(at(0, 2.8, 0.9))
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

-- A bell, a slate and two pencils as tall as a door
function Services.School(ctx)
	if ctx.Rank == 1 then
		ctx:Block("Wall", v(4.6, 1.5, 2), at(0, 0.75, 0.2), "Plaster")
		ctx:Peak(2.4, 4.58, at(0, 1.4, 0.2, 0, 90), "RoofTeal")
		return
	end
	ctx:Block("Wall", v(4.4, 1.3, 1.8), at(0, 0.65, 0.35), "Plaster")
	ctx:Block("Tower", v(1.4, 1.9, 0.9), at(0, 0.95, -0.6), "PlasterWarm")
	if ctx.Rank == 2 then
		ctx:Peak(2.1, 4.38, at(0, 1.25, 0.35, 0, 90), "RoofTeal")
		ctx:Gable(1.4, 0.9, 0.7, at(0, 1.9, -0.6), "RoofTealDark", "Plaster", 0.2)
		return
	end
	for _, side in { -1, 1 } do
		ctx:Wedge(
			"Roof",
			v(4.7, 1.05, 1.15),
			at(0, 1.8, 0.35 + side * 0.57, 0, if side < 0 then 0 else 180),
			"RoofTeal"
		)
	end
	-- The bell hangs under its own little roof
	for _, side in { -1, 1 } do
		ctx:Block("Post", v(0.14, 0.5, 0.7), at(side * 0.55, 2.1, -0.6), "Beam")
	end
	local bell = ctx:Ball("Bell", v(0.5, 0.56, 0.5), at(0, 2.08, -0.65), "Gold")
	ctx:Sway(bell, Vector3.zAxis, 22, at(0, 2.35, -0.65))
	for _, side in { -1, 1 } do
		ctx:Wedge("Roof", v(1.25, 0.6, 0.9), at(side * 0.45, 2.62, -0.62, 0, side * -90), "RoofTealDark")
	end
	Trim.Door(ctx, 0.66, 1.15, at(0, 0, -1.07), "Beam")
	for _, x in { -1.75, -1.05, 1.05, 1.75 } do
		ctx:Window(v(0.44, 0.62, 0.1), at(x, 0.72, -0.56))
	end
	for _, side in { -1, 1 } do
		ctx:Cylinder("Pencil", v(0.26, 1.1, 0.26), at(side * 1, 0.55, -1.2), if side < 0 then "Yellow" else "Coral")
		ctx:Ball("Tip", v(0.26, 0.5, 0.26), at(side * 1, 1.1, -1.2), "WoodLight")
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

-- Domes over warm water, columns in front
function Services.Bathhouse(ctx)
	if ctx.Rank == 1 then
		ctx:Block("Wall", v(4.6, 1.3, 2.2), at(0, 0.65, 0.2), "Marble")
		ctx:Ball("Dome", v(2, 2.8, 2), at(0, 1.3, 0.2), "RoofTeal")
		return
	end
	ctx:Block("Wall", v(4.4, 1.2, 2), at(0, 0.6, 0.4), "Marble")
	ctx:Ball("Dome", v(2, 2.5, 2), at(0, 1.4, 0.4), "RoofTeal")
	for _, side in { -1, 1 } do
		ctx:Ball("Dome", v(1.3, 1.5, 1.3), at(side * 1.5, 1.25, 0.4), "RoofTealDark")
	end
	if ctx.Rank == 2 then
		ctx:Block("Water", v(1.8, 0.16, 0.7), at(0, 0.1, -1.05), "Water")
		return
	end
	ctx:Block("Cornice", v(4.6, 0.16, 2.2), at(0, 1.24, 0.4), "Coral")
	ctx:Cylinder("Drum", v(2.1, 0.3, 2.1), at(0, 1.42, 0.4), "White")
	ctx:Ball("Tip", Vector3.one * 0.28, at(0, 2.7, 0.4), "Gold")
	for _, x in { -2, -1, 1, 2 } do
		ctx:Cylinder("Column", v(0.26, 1.15, 0.26), at(x, 0.58, -0.78), "White")
	end
	ctx:Block("Dark", v(1, 1, 0.1), at(0, 0.5, -0.62), "RoofTealDark")
	for _, side in { -1, 1 } do
		Trim.Porthole(ctx, 0.46, at(side * 1.5, 0.66, -0.62))
	end
	ctx:Block("Basin", v(1.9, 0.3, 0.75), at(0, 0.15, -1.08), "StoneLight")
	ctx:Block("Water", v(1.6, 0.06, 0.5), at(0, 0.31, -1.08), "Water")
	for i, place in { v(-0.3, 0.42, -1.1), v(0.1, 0.5, -1.05), v(0.42, 0.4, -1.12) } do
		ctx:Ball("Bubble", Vector3.one * (0.26 + i % 2 * 0.08), CFrame.new(place), "White")
	end
	ctx:Smoke(at(1.5, 2, 0.4))
end

-- A shell of rings that throws the music out into the street
function Services.EchoHall(ctx)
	local back = ctx.Fit.D / 2
	if ctx.Rank == 1 then
		ctx:Block("Stage", v(4.6, 0.4, ctx.Fit.D - 0.4), at(0, 0.2, 0), "Wood")
		ctx:Cylinder("Shell", v(4.2, back * 0.8, 4.2), at(0, 1.7, back * 0.45, 90), "RoofPlum")
		return
	end
	if ctx.Cave then
		ctx:Block("Stage", v(4.7, 0.4, 2.7), at(0, 0.2, 0), "WoodLight")
	else
		ctx:Cylinder("Stage", v(4.7, 0.4, 4.7), at(0, 0.2, 0), "WoodLight")
	end
	local rings = if ctx.Rank == 3
		then {
			{ 4.3, "RoofPlum" },
			{ 3.7, "Coral" },
			{ 3.1, "Yellow" },
			{ 2.5, "White" },
			{ 1.9, "RoofPlumDark" },
		}
		else { { 4.3, "RoofPlum" }, { 3.4, "Coral" }, { 2.4, "Yellow" } }
	-- Each ring lies a little before the bigger one, so they read as steps into the shell
	for i, ring in rings :: { { any } } do
		local width: number, color: string = ring[1], ring[2]
		local thick = if i == 1 then back * 0.7 else 0.12
		local z = if i == 1 then back - 0.15 - thick / 2 else back - 0.15 - back * 0.7 - (i - 1) * 0.07
		ctx:Cylinder("Shell", v(width, thick, width), at(0, 1.75 - (4.3 - width) * 0.3, z, 90), color)
	end
	if ctx.Rank == 2 then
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
	if not ctx.Cave then
		for _, side in { -1, 1 } do
			ctx:Block("Bench", v(1.3, 0.24, 0.32), at(side * 1.1, 0.52, -1.75, 0, side * -14), "Beam")
		end
	end
	local star = ctx:Ball("Star", v(0.5, 0.5, 0.24), at(0, 3.62, if ctx.Cave then -0.02 else 0.35), "Glow")
	ctx:Sway(star, Vector3.zAxis, 12)
	ctx:Smoke(at(0, 2, -back * 0.4))
end

return Services
