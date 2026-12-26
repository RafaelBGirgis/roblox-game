--!strict
-- Small things that make a place a home, see Ctx for how to draw. They are many, so they are made of few parts.
-- What hangs from a cave's ceiling reaches up to Fit.H.
local Ctx = require(script.Parent.Ctx)

type C = Ctx.Ctx
local at, v = Ctx.At, Vector3.new

local Small: { [string]: (ctx: C) -> () } = {}

function Small.CaveLamp(ctx)
	if ctx.Rank == 1 then
		ctx:Ball("Lamp", v(0.5, 0.5, 0.5), at(0, 0.5, 0), "Glow")
		return
	end
	ctx:Cylinder("Chain", v(0.06, 0.36, 0.06), at(0, 0.82, 0), "IronDark")
	local lamp = ctx:Ball("Lamp", v(0.5, 0.54, 0.5), at(0, 0.36, 0), "Glow")
	ctx:Sway(lamp, Vector3.zAxis, 7, at(0, 1, 0))
	ctx:On(lamp, function()
		ctx:Ball("Hat", v(0.7, 0.26, 0.7), at(0, 0.64, 0), "RoofRed")
		if ctx.Rank == 3 then
			ctx:Cylinder("Dish", v(0.42, 0.07, 0.42), at(0, 0.1, 0), "IronDark")
			ctx:Block("Rib", v(0.06, 0.5, 0.52), at(0, 0.36, 0), "IronDark")
			ctx:Block("Rib", v(0.52, 0.5, 0.06), at(0, 0.36, 0), "IronDark")
		end
	end)
end

function Small.GlowCaps(ctx)
	if ctx.Rank == 1 then
		ctx:Ball("Cap", v(0.8, 0.6, 0.7), at(0, 0.45, 0), "GlowTeal")
		return
	end
	local caps = { { -0.12, 0.05, 0.6, 0.62 }, { 0.24, -0.18, 0.36, 0.4 }, { -0.28, -0.26, 0.24, 0.26 } }
	for i = 1, if ctx.Rank == 3 then 3 else 2 do
		local x, z, height, wide = caps[i][1], caps[i][2], caps[i][3], caps[i][4]
		ctx:Cylinder("Stem", v(wide * 0.32, height, wide * 0.32), at(x, height / 2, z), "MushroomStem")
		ctx:Ball("Cap", v(wide, wide * 0.62, wide), at(x, height, z), "GlowTeal")
	end
	if ctx.Rank == 3 then
		ctx:Ball("Spot", v(0.14, 0.06, 0.14), at(-0.2, 0.77, -0.06, 0, 0, 24), "White")
		ctx:Ball("Moss", v(0.86, 0.16, 0.8), at(0, 0.02, 0), "Moss")
	end
end

function Small.Bunk(ctx)
	if ctx.Rank == 1 then
		ctx:Block("Bunk", v(0.9, 0.3, 0.8), at(0, 0.35, 0), "Blue")
		ctx:Block("Bunk", v(0.9, 0.3, 0.8), at(0, 1.25, 0), "Coral")
		return
	end
	for i, color in { "Blue", "Coral" } do
		local y = 0.3 + (i - 1) * 0.86
		ctx:Block("Bed", v(0.92, 0.14, 0.86), at(0, y, 0), "Wood")
		ctx:Ball("Blanket", v(0.78, 0.4, 0.84), at(-0.1, y + 0.12, 0), color)
		if ctx.Rank == 3 then
			ctx:Ball("Pillow", v(0.3, 0.24, 0.62), at(0.3, y + 0.16, 0), "White")
		end
	end
	if ctx.Rank == 3 then
		for _, side in { -1, 1 } do
			ctx:Block("Post", v(0.1, 1.8, 0.1), at(side * 0.44, 0.9, 0.38), "Beam")
			ctx:Block("Post", v(0.1, 1.5, 0.1), at(side * 0.44, 0.75, -0.38), "Beam")
		end
		ctx:Ball("Sleeper", Vector3.one * 0.26, at(0.26, 1.36, -0.05), "Skin")
	end
end

function Small.Bookshelf(ctx)
	if ctx.Rank == 1 then
		ctx:Block("Shelf", v(0.9, 1.7, 0.5), at(0, 0.85, 0.2), "Beam")
		ctx:Block("Books", v(0.7, 1.3, 0.1), at(0, 0.9, -0.08), "Coral")
		return
	end
	ctx:Block("Shelf", v(0.92, 1.76, 0.4), at(0, 0.88, 0.26), "Beam")
	local rows: { { any } } = { { "Red", 0.5, -0.1 }, { "RoofTeal", 0.42, 0.12 }, { "Yellow", 0.56, -0.06 } }
	for i, row in rows do
		local y = 0.32 + (i - 1) * 0.54
		ctx:Block("Books", v(row[2], 0.36, 0.3), at(row[3], y, 0), row[1])
		if ctx.Rank == 3 then
			ctx:Block("Plank", v(0.96, 0.08, 0.5), at(0, y - 0.22, 0.18), "Wood")
		end
	end
	if ctx.Rank == 3 then
		ctx:Block("Book", v(0.12, 0.38, 0.3), at(0.3, 0.32, 0, 0, 0, 14), "Blue")
		ctx:Block("Book", v(0.12, 0.34, 0.3), at(-0.28, 0.86, 0, 0, 0, -10), "Purple")
		ctx:Block("Book", v(0.1, 0.34, 0.3), at(0.34, 1.4, 0), "Coral")
		-- A small stone golem keeps the place
		ctx:Ball("Golem", v(0.26, 0.22, 0.24), at(-0.12, 1.86, 0.14), "Stone")
		ctx:Ball("Moss", v(0.2, 0.08, 0.2), at(-0.12, 1.95, 0.14), "Moss")
	end
end

function Small.LongTable(ctx)
	ctx:Block("Table", v(2.7, 0.14, 0.52), at(0, 0.52, 0.04), "WoodLight")
	if ctx.Rank == 1 then
		return
	end
	ctx:Block("Runner", v(1.9, 0.05, 0.24), at(0, 0.61, 0.04), "Red")
	ctx:Block("Bench", v(2.4, 0.1, 0.2), at(0, 0.28, -0.38), "Wood")
	if ctx.Rank == 2 then
		return
	end
	for _, side in { -1, 1 } do
		ctx:Block("Leg", v(0.14, 0.48, 0.4), at(side * 1.05, 0.24, 0.04), "Beam")
	end
	ctx:Ball("Pie", v(0.4, 0.2, 0.36), at(0.3, 0.68, 0.02), "Bread")
	ctx:Ball("Pumpkin", v(0.32, 0.28, 0.32), at(-0.42, 0.74, 0.08), "Pumpkin")
	ctx:Cylinder("Mug", v(0.15, 0.2, 0.15), at(0.92, 0.7, -0.04), "Yellow")
	ctx:Cylinder("Mug", v(0.15, 0.2, 0.15), at(-1, 0.7, -0.02), "Yellow")
	ctx:Cylinder("Candle", v(0.08, 0.24, 0.08), at(-0.02, 0.72, 0.1), "White")
	ctx:Ball("Flame", v(0.1, 0.16, 0.1), at(-0.02, 0.9, 0.1), "Glow")
end

function Small.Pond(ctx)
	if ctx.Rank == 1 then
		ctx:Ball("Water", v(2.8, 0.24, 0.94), at(0, 0, 0), "Water")
		return
	end
	ctx:Ball("Shore", v(2.94, 0.26, 0.98), at(0, 0, 0), "Sand")
	ctx:Ball("Water", v(2.5, 0.3, 0.74), at(0, 0.02, 0), "Water")
	ctx:Ball("Lily", v(0.44, 0.06, 0.3), at(-0.5, 0.17, 0.04), "LeafLight")
	if ctx.Rank == 2 then
		return
	end
	ctx:Ball("Lily", v(0.3, 0.06, 0.22), at(0.1, 0.18, -0.16), "Leaf")
	ctx:Ball("Blossom", v(0.18, 0.18, 0.18), at(-0.5, 0.25, 0.04), "Pink")
	ctx:Ball("Rock", v(0.44, 0.4, 0.36), at(1.1, 0.12, -0.12), "Stone")
	ctx:Ball("Rock", v(0.3, 0.26, 0.3), at(1.24, 0.08, 0.14), "StoneDark")
	-- A frog on the bigger one
	ctx:Ball("Frog", v(0.22, 0.17, 0.22), at(1.08, 0.36, -0.12), "Leaf")
	for _, x in { -1.28, -1.16 } do
		ctx:Cylinder("Reed", v(0.05, 0.6, 0.05), at(x, 0.3, 0.12, 0, 0, -x * 4 - 2), "LeafDark")
		ctx:Ball("Reed", v(0.1, 0.24, 0.1), at(x - 0.01, 0.62, 0.12), "Beam")
	end
end

function Small.Fern(ctx)
	if ctx.Rank == 1 then
		ctx:Ball("Fern", v(0.8, 0.7, 0.8), at(0, 0.3, 0), "Leaf")
		return
	end
	local count = if ctx.Rank == 3 then 6 else 3
	for i = 1, count do
		local turn = i * 360 / count + 20
		ctx:Ball(
			"Leaf",
			v(0.2, 0.09, 0.66),
			at(0, 0.08, 0, 0, turn) * at(0, 0.16, -0.19, 44),
			if i % 2 == 0 then "Leaf" else "LeafLight"
		)
	end
	ctx:Ball("Heart", v(0.2, 0.66, 0.2), at(0, 0.36, 0), "LeafLight")
end

function Small.Tree(ctx)
	local blossom = ctx.Random:NextNumber() < 0.3
	local main = if blossom then "Pink" else ctx:Pick({ "Leaf", "LeafLight", "Moss" })
	if ctx.Rank == 1 then
		ctx:Block("Trunk", v(0.2, 1.4, 0.2), at(0, 0.7, 0), "Bark")
		ctx:Ball("Crown", v(0.96, 1.6, 0.96), at(0, 2, 0), main)
		return
	end
	ctx:Cylinder("Trunk", v(0.22, 1.4, 0.22), at(0.02, 0.7, 0, 0, 0, 3), "Bark")
	ctx:Ball("Crown", v(0.96, 1.05, 0.96), at(0, 1.6, 0), main)
	ctx:Ball("Crown", v(0.74, 0.9, 0.74), at(-0.04, 2.3, 0.02), if blossom then "White" else "LeafLight")
	if ctx.Rank == 3 then
		ctx:Ball("Crown", v(0.42, 0.4, 0.42), at(0.24, 1.98, -0.24), if blossom then "Pink" else "LeafLight")
		ctx:Ball("Root", v(0.56, 0.22, 0.5), at(0, 0.03, 0), "MossDark")
		for _, place in { v(-0.3, 1.5, -0.36), v(0.16, 1.34, -0.42), v(-0.1, 2.24, -0.34) } do
			ctx:Ball("Fruit", Vector3.one * 0.15, CFrame.new(place), if blossom then "White" else "Red")
		end
	end
end

function Small.Bench(ctx)
	ctx:Block("Seat", v(0.94, 0.1, 0.34), at(0, 0.34, 0), "Wood")
	if ctx.Rank == 1 then
		return
	end
	ctx:Block("Back", v(0.94, 0.26, 0.08), at(0, 0.64, 0.2, 10), "WoodLight")
	for _, side in { -1, 1 } do
		ctx:Ball("Foot", v(0.24, 0.42, 0.4), at(side * 0.32, 0.15, 0.02), "Stone")
	end
	if ctx.Rank == 3 then
		ctx:Ball("Cushion", v(0.32, 0.2, 0.28), at(0.24, 0.45, 0), "Coral")
		ctx:Ball("Cat", v(0.34, 0.2, 0.22), at(-0.18, 0.47, 0), "Pumpkin")
		ctx:Ball("Cat", Vector3.one * 0.17, at(-0.36, 0.54, -0.04), "Pumpkin")
	end
end

function Small.Flowerbed(ctx)
	ctx:Block("Bed", v(0.92, 0.16, 0.92), at(0, 0.06, 0), if ctx.Rank == 1 then "Pink" else "Beam")
	if ctx.Rank == 1 then
		return
	end
	ctx:Ball("Green", v(0.84, 0.4, 0.84), at(0, 0.14, 0), "Leaf")
	local spots =
		{ v(-0.22, 0.42, -0.2), v(0.2, 0.48, 0), v(-0.06, 0.52, 0.24), v(0.22, 0.38, -0.28), v(-0.3, 0.44, 0.1) }
	local colors = { "Pink", "Yellow", "Purple", "White", "Red" }
	local shift = ctx.Random:NextInteger(0, 4)
	for i = 1, if ctx.Rank == 3 then 5 else 2 do
		ctx:Ball("Flower", v(0.27, 0.2, 0.27), CFrame.new(spots[i]), colors[(i + shift) % 5 + 1])
	end
	if ctx.Rank == 3 then
		ctx:Block("Edge", v(0.96, 0.1, 0.1), at(0, 0.16, -0.43), "WoodLight")
	end
end

function Small.Banner(ctx)
	ctx:Cylinder("Pole", v(0.1, 1.9, 0.1), at(0, 0.95, 0.06), "WoodLight")
	local cloth = ctx:Block("Cloth", v(0.62, 1.1, 0.06), at(0, 1.2, -0.05), "Red")
	if ctx.Rank == 1 then
		return
	end
	ctx:Sway(cloth, Vector3.xAxis, 7, at(0, 1.76, -0.05))
	ctx:On(cloth, function()
		ctx:Cylinder("Sun", v(0.36, 0.08, 0.36), at(0, 1.3, -0.06, 90), "Yellow")
		if ctx.Rank == 3 then
			-- Its lower end is cut into two tails
			for _, side in { -1, 1 } do
				ctx:Wedge("Tail", v(0.06, 0.24, 0.31), at(side * 0.155, 0.54, -0.05, 0, side * 90, 180), "Red")
			end
			ctx:Block("Hem", v(0.62, 0.1, 0.07), at(0, 0.78, -0.05), "Yellow")
		end
	end)
	if ctx.Rank == 3 then
		ctx:Block("Arm", v(0.8, 0.09, 0.09), at(0, 1.78, -0.03), "Beam")
		ctx:Ball("Tip", Vector3.one * 0.18, at(0, 1.9, 0.06), "Gold")
		ctx:Ball("Foot", v(0.4, 0.3, 0.4), at(0, 0.08, 0.06), "Stone")
	end
end

function Small.Swing(ctx)
	if ctx.Rank == 1 then
		ctx:Block("Seat", v(0.8, 0.12, 0.4), at(0, 0.7, 0), "Wood")
		ctx:Block("Ropes", v(0.6, 2.3, 0.04), at(0, 1.85, 0.05), "Path")
		return
	end
	ctx:Block("Beam", v(0.96, 0.16, 0.3), at(0, 2.92, 0), "Beam")
	local seat = ctx:Block("Seat", v(0.86, 0.1, 0.4), at(0, 0.6, 0), "WoodLight")
	ctx:Sway(seat, Vector3.xAxis, 9, at(0, 2.85, 0)) -- stays within its own three cells of depth
	ctx:On(seat, function()
		for _, side in { -1, 1 } do
			ctx:Block("Rope", v(0.06, 2.3, 0.06), at(side * 0.36, 1.72, 0), "Path")
			if ctx.Rank == 3 then
				ctx:Ball("Flower", Vector3.one * 0.18, at(side * 0.36, 1.9 + side * 0.3, -0.04), "Pink")
				ctx:Ball("Leaf", v(0.22, 0.12, 0.2), at(side * 0.36, 1.4 - side * 0.2, -0.02), "Leaf")
			end
		end
	end)
end

-- The golem himself, in small: moss on his shoulders, one hand on his heart
function Small.Statue(ctx)
	if ctx.Rank == 1 then
		ctx:Block("Foot", v(0.8, 0.8, 0.8), at(0, 0.4, 0), "StoneDark")
		ctx:Block("Golem", v(0.66, 1.7, 0.46), at(0, 1.6, 0), "Stone")
		return
	end
	ctx:Block("Foot", v(0.9, 0.6, 0.9), at(0, 0.3, 0), "StoneDark")
	ctx:Ball("Body", v(0.7, 0.86, 0.54), at(0, 1.62, 0), "Stone")
	ctx:Ball("Head", v(0.46, 0.44, 0.44), at(0, 2.3, -0.02), "StoneLight")
	ctx:Block("Legs", v(0.5, 0.66, 0.36), at(0, 0.92, 0), "Stone")
	if ctx.Rank == 2 then
		return
	end
	ctx:Ball("Arm", v(0.24, 0.9, 0.28), at(0.36, 1.5, -0.02, 0, 0, 8), "StoneLight")
	ctx:Ball("Arm", v(0.24, 0.62, 0.26), at(-0.34, 1.6, -0.12, 40, 0, -14), "StoneLight")
	ctx:Ball("Heart", v(0.24, 0.24, 0.16), at(0, 1.66, -0.25), "Glow")
	for _, side in { -1, 1 } do
		ctx:Ball("Eye", v(0.08, 0.09, 0.05), at(side * 0.1, 2.33, -0.225), "Dark")
		ctx:Ball("Moss", v(0.32, 0.18, 0.4), at(side * 0.24, 1.98, 0), "Moss")
	end
	ctx:Ball("Moss", v(0.38, 0.16, 0.36), at(0, 2.5, 0), "Moss")
	ctx:Block("Plate", v(0.46, 0.2, 0.06), at(0, 0.34, -0.46), "Gold")
	-- Someone always brings flowers
	ctx:Ball("Flower", Vector3.one * 0.17, at(0.3, 0.66, -0.36), "Pink")
	ctx:Ball("Flower", Vector3.one * 0.14, at(0.16, 0.66, -0.39), "Yellow")
end

-- A long trough for a tiny square: water leaps from the middle bowl into both ends
function Small.Fountain(ctx)
	if ctx.Rank == 1 then
		ctx:Block("Trough", v(2.8, 0.44, 0.9), at(0, 0.22, 0), "Water")
		ctx:Ball("Bowl", v(0.9, 1.9, 0.9), at(0, 1.1, 0), "StoneLight")
		return
	end
	ctx:Block("Trough", v(2.9, 0.42, 0.96), at(0, 0.21, 0), "Stone")
	ctx:Block("Water", v(2.6, 0.06, 0.7), at(0, 0.42, 0), "Water")
	ctx:Cylinder("Pillar", v(0.3, 1.6, 0.3), at(0, 0.9, 0), "StoneLight")
	ctx:Ball("Bowl", v(0.94, 0.46, 0.94), at(0, 1.35, 0), "Stone")
	ctx:Ball("Jet", v(0.3, 1, 0.3), at(0, 2.1, 0), "Foam")
	if ctx.Rank == 2 then
		return
	end
	ctx:Cylinder("Water", v(0.72, 0.06, 0.72), at(0, 1.56, 0), "Water")
	for _, side in { -1, 1 } do
		-- Each arc is two drops of falling water and a splash
		ctx:Block("Arc", v(0.52, 0.1, 0.16), at(side * 0.6, 1.5, 0, 0, 0, side * -28), "Water")
		ctx:Block("Arc", v(0.1, 0.94, 0.16), at(side * 0.88, 0.95, 0, 0, 0, side * 8), "Water")
		ctx:Ball("Splash", v(0.36, 0.2, 0.36), at(side * 0.95, 0.46, 0), "Foam")
		ctx:Ball("End", v(0.34, 0.6, 0.96), at(side * 1.32, 0.26, 0), "StoneDark")
	end
	ctx:Ball("Moss", v(0.6, 0.16, 0.24), at(-0.7, 0.42, -0.37), "Moss")
	ctx:Ball("Coin", v(0.12, 0.04, 0.12), at(0.4, 0.46, -0.16), "Gold")
	ctx:Ball("Bird", v(0.24, 0.18, 0.16), at(1.3, 0.62, -0.1), "Blue")
	ctx:Ball("Bird", Vector3.one * 0.13, at(1.2, 0.74, -0.12), "Blue")
end

return Small
