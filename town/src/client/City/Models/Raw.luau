--!strict
-- Where raw goods come from. On the decks open ground with crops, trees and sheep; in the caves holes in the golem's own rock.
local Ctx = require(script.Parent.Ctx)
local Strokes = require(script.Parent.Strokes)

type Ctx = Ctx.Ctx

local v, at = Vector3.new, Ctx.At
local Disc, Moss = Strokes.Disc, Strokes.Moss

local Raw: { [string]: (ctx: Ctx) -> () } = {}

-- Bits that several places share ------------------------------------------------------------------------------------

-- A cart seen from its side: box, load and two wheels (4 parts)
local function cart(ctx: Ctx, place: CFrame, box: string, load: string)
	ctx:In(place, function()
		ctx:Block("Cart", v(1, 0.5, 0.7), at(0, 0.55, 0), box)
		ctx:Ball("Load", v(0.94, 0.62, 0.64), at(0, 0.82, 0), load)
		for _, x in { -1, 1 } do
			Disc(ctx, "Wheel", 0.4, 0.8, at(x * 0.28, 0.22, 0), "IronDark")
		end
	end)
end

-- A lump of rock or ore, standing on one of its corners
local function lump(ctx: Ctx, size: number, place: CFrame, color: string)
	ctx:Block("Lump", v(size, size, size), place * at(0, 0, 0, 38, 24, 32), color)
end

-- Two props, a lintel and the dark behind them (4 parts)
local function mouth(ctx: Ctx, wide: number, high: number, place: CFrame)
	ctx:In(place, function()
		ctx:Block("Dark", v(wide, high, 0.2), at(0, high / 2, 0.1), "Dark")
		for _, x in { -1, 1 } do
			ctx:Block("Prop", v(0.26, high, 0.3), at(x * wide / 2, high / 2, -0.06, 0, 0, x * 5), "Beam")
		end
		ctx:Block("Lintel", v(wide + 0.7, 0.28, 0.36), at(0, high, -0.08, 0, 0, 2), "Beam")
	end)
end

-- On the decks ------------------------------------------------------------------------------------------------------

function Raw.RainBarrel(ctx)
	ctx:Cylinder("Barrel", v(1.5, 1.35, 1.5), at(0, 0.9, 0.1), "Wood")
	if ctx.Rank == 1 then
		ctx:Ball("Leaf", v(2.8, 0.5, 2.4), at(0, 2.2, 0.1, -10), "LeafLight")
		return
	end
	ctx:Ball("Leaf", v(2.3, 0.4, 1.7), at(0.34, 2.44, 0.25, -14, 0, 16), "LeafLight")
	ctx:Ball("Leaf", v(1.9, 0.36, 1.5), at(-0.5, 2.34, 0.2, -14, 0, -20), "Leaf")
	ctx:Cylinder("Water", v(1.3, 0.1, 1.3), at(0, 1.56, 0.1), "Water")
	if ctx.Rank == 2 then
		return
	end
	ctx:Cylinder("Footing", v(1.9, 0.26, 1.9), at(0, 0.13, 0.1), "StoneDark")
	ctx:Cylinder("Hoop", v(1.6, 0.14, 1.6), at(0, 0.6, 0.1), "Iron")
	ctx:Cylinder("Hoop", v(1.6, 0.14, 1.6), at(0, 1.28, 0.1), "Iron")
	ctx:Cylinder("Stalk", v(0.18, 2.3, 0.18), at(0.1, 1.2, 1.02, 6), "LeafDark")
	ctx:Block("Vein", v(1.9, 0.07, 0.1), at(0.36, 2.64, 0.2, -14, 0, 16), "GrassLight")
	local drop = ctx:Ball("Drop", v(0.24, 0.36, 0.24), at(-0.05, 1.92, -0.25), "Water")
	ctx:Sway(drop, Vector3.zAxis, 6, at(-0.05, 2.3, -0.25))
	ctx:Block("Tap", v(0.14, 0.14, 0.4), at(0, 0.6, -0.8), "Gold")
	ctx:Cylinder("Bucket", v(0.56, 0.44, 0.56), at(0, 0.24, -1.12), "WoodLight")
	ctx:Cylinder("Water", v(0.46, 0.06, 0.46), at(0, 0.46, -1.12), "Water")
	ctx:Cylinder("Keg", v(0.6, 0.76, 0.6), at(1.08, 0.38, -0.55), "WoodLight")
	ctx:Cylinder("Hoop", v(0.66, 0.1, 0.66), at(1.08, 0.5, -0.55), "Iron")
	Moss(ctx, 0.8, 0.4, at(-0.95, 0.16, -0.35))
	ctx:Ball("Puddle", v(0.9, 0.06, 0.6), at(-0.85, 0.03, -1), "Water")
end

function Raw.TreeNursery(ctx)
	ctx:Block("Ground", v(4.8, 0.14, 4.8), at(0, 0.07, 0), "Grass")
	if ctx.Rank == 1 then
		ctx:Ball("Trees", v(4.2, 3, 3.2), at(0, 1.6, 0.5), "Leaf")
		return
	end
	local side = ctx:Pick({ -1, 1 })
	local trees = {
		{ -1.35, 1.35, 3.5, 1.7, "Leaf" },
		{ 0.35, 1.5, 2.9, 1.5, "LeafLight" },
		{ 1.65, 0.75, 2.3, 1.25, "Leaf" },
		{ -1.7, -0.45, 1.8, 1.05, "LeafLight" },
		{ -0.35, -0.15, 1.35, 0.85, "LeafDark" },
	}
	for i, tree in trees do
		local x, z, high, wide = side * tree[1] :: number, tree[2] :: number, tree[3] :: number, tree[4] :: number
		local crown = v(wide, high * 0.72, wide)
		if ctx.Rank == 3 then
			ctx:Cylinder("Trunk", v(0.24, high * 0.45, 0.24), at(x, high * 0.22, z), "Bark")
			ctx:Ball("Crown", crown, at(x, high * 0.64, z), tree[5] :: string)
		elseif i <= 4 then
			ctx:Ball("Crown", crown, at(x, high * 0.6, z), tree[5] :: string)
		end
	end
	if ctx.Rank == 2 then
		return
	end
	-- Next year's: a row of seedlings
	ctx:Block("Bed", v(2.4, 0.16, 0.6), at(side * -1.05, 0.18, -1.7), "Soil")
	for i = 0, 2 do
		ctx:Ball("Seedling", v(0.36, 0.5, 0.36), at(side * (-1.85 + i * 0.8), 0.45, -1.7), "GrassLight")
	end
	ctx:Cylinder("Stump", v(0.7, 0.4, 0.7), at(side * 1.05, 0.3, -0.85), "Bark")
	ctx:Cylinder("Rings", v(0.58, 0.06, 0.58), at(side * 1.05, 0.52, -0.85), "WoodLight")
	ctx:Block("Axe", v(0.1, 0.95, 0.1), at(side * 1.35, 0.88, -0.85, 0, 0, side * -38), "Wood")
	ctx:Block("AxeHead", v(0.4, 0.3, 0.12), at(side * 1.1, 0.68, -0.85, 0, 0, side * -38), "Iron")
	Disc(ctx, "Log", 0.44, 1.3, at(side * 1.3, 0.34, -1.75), "Wood")
	Disc(ctx, "Log", 0.44, 1.3, at(side * 1.78, 0.34, -1.75), "Wood")
	Disc(ctx, "Log", 0.44, 1.3, at(side * 1.54, 0.72, -1.75), "Wood")
end

local function sheep(ctx: Ctx, place: CFrame, size: number)
	ctx:In(place, function()
		ctx:Ball("Sheep", v(0.72, 0.66, 0.92) * size, at(0, 0.52 * size, 0), "Wool")
		ctx:Ball("Head", v(0.34, 0.4, 0.42) * size, at(0, 0.66 * size, -0.5 * size), "Dark")
	end)
end

function Raw.Sheepfold(ctx)
	ctx:Block("Ground", v(4.8, 0.14, 4.8), at(0, 0.07, 0), "GrassLight")
	if ctx.Rank == 1 then
		ctx:Ball("Sheep", v(2.4, 1.3, 1.8), at(-0.4, 0.7, -0.5), "Wool")
		return
	end
	if ctx.Rank == 2 then
		sheep(ctx, at(-0.9, 0.12, -0.7, 0, 35), 1.8)
		sheep(ctx, at(1, 0.12, 0.5, 0, -50), 1.8)
		return
	end
	local side = ctx:Pick({ -1, 1 })
	-- A fence of one rail each way, open at the gate
	ctx:Block("Rail", v(4.7, 0.16, 0.14), at(0, 0.62, 2.3), "WoodLight")
	for _, x in { -1, 1 } do
		ctx:Block("Rail", v(0.14, 0.16, 4.7), at(x * 2.3, 0.62, 0), "WoodLight")
		ctx:Block("Rail", v(1.5, 0.16, 0.14), at(x * 1.55, 0.62, -2.3), "WoodLight")
		ctx:Block("GatePost", v(0.26, 1.15, 0.26), at(x * 0.8, 0.62, -2.3), "Beam")
		ctx:Block("Post", v(0.22, 0.95, 0.22), at(x * 2.3, 0.5, -2.3), "Beam")
	end
	sheep(ctx, at(side * -1.3, 0.12, -0.9, 0, side * 35), 1.15)
	sheep(ctx, at(side * 0.55, 0.12, -1.05, 0, side * -60), 1.2)
	sheep(ctx, at(side * -1.1, 0.12, 0.85, 0, side * 120), 1.1)
	sheep(ctx, at(side * -0.05, 0.12, 0.2, 0, side * 15), 0.75)
	ctx:Block("Shed", v(1.9, 1.3, 0.2), at(side * 1.15, 0.75, 2.05), "Wood")
	ctx:Block("Roof", v(2.2, 0.3, 1.9), at(side * 1.12, 1.55, 1.3, -16), "Thatch")
	ctx:Block("Post", v(0.18, 1.2, 0.18), at(side * 0.3, 0.66, 0.6), "Beam")
	ctx:Ball("Hay", v(1.2, 0.8, 0.8), at(side * 1.4, 0.42, 1.1), "Straw")
end

function Raw.GrainFarm(ctx)
	ctx:Block("Ground", v(4.8, 0.14, 4.8), at(0, 0.07, 0), "Soil")
	if ctx.Rank == 1 then
		ctx:Block("Grain", v(4.4, 0.7, 4.2), at(0, 0.45, 0.2), "Straw")
		return
	end
	local side = ctx:Pick({ -1, 1 })
	if ctx.Rank == 2 then
		for i = -1, 1 do
			ctx:Block("Grain", v(1.15, 0.8 + i * side * 0.1, 4.2), at(i * 1.5, 0.45, 0.2), "Straw")
		end
		ctx:Ball("Stack", v(1.7, 2.6, 1.7), at(side * 1.4, 0.9, 1.3), "ThatchDark")
		return
	end
	-- Rows of green stalks with gold on top; two are cut already where the stack stands
	for i = 1, 5 do
		local x = side * (-2 + (i - 1) * 0.84)
		local high, long = ctx.Random:NextNumber(0.45, 0.65), if i >= 4 then 2.1 else 4.3
		local z = if i >= 4 then -1.1 else 0
		ctx:Block("Stalks", v(0.42, high, long), at(x, 0.12 + high / 2, z), "LeafLight")
		ctx:Block(
			"Grain",
			v(0.6, 0.4, long + 0.12),
			at(x, 0.3 + high, z, 0, 0, ctx.Random:NextNumber(-14, 14)),
			if i % 2 == 0 then "Straw" else "Thatch"
		)
	end
	-- The scarecrow
	ctx:In(at(side * -0.05, 0, -1.2, 0, 0, side * 5), function()
		ctx:Block("Pole", v(0.16, 2.1, 0.16), at(0, 1.05, 0), "Beam")
		ctx:Block("Arms", v(1.7, 0.26, 0.26), at(0, 1.5, 0), "Blue")
		ctx:Block("Coat", v(0.72, 0.8, 0.36), at(0, 1.3, -0.02), "Blue")
		ctx:Ball("Head", v(0.54, 0.54, 0.54), at(0, 1.98, -0.04), "Sand")
		ctx:Cylinder("Brim", v(0.98, 0.1, 0.98), at(0, 2.2, 0), "Wood")
		ctx:Cylinder("Hat", v(0.5, 0.36, 0.5), at(0, 2.4, 0), "Wood")
		ctx:Block("Scarf", v(0.6, 0.16, 0.44), at(0, 1.72, -0.02), "Red")
	end)
	-- Stooks, brought in
	ctx:In(at(side * 1.45, 0.1, 1.3), function()
		ctx:Cylinder("Stack", v(1.5, 0.9, 1.5), at(0, 0.45, 0), "Straw")
		ctx:Cylinder("Eaves", v(1.8, 0.3, 1.8), at(0, 0.95, 0), "ThatchDark")
		ctx:Ball("Top", v(1.6, 2, 1.6), at(0, 1.05, 0), "Thatch")
	end)
	ctx:Ball("Crow", v(0.3, 0.3, 0.44), at(side * 0.62, 1.78, -1.2, 0, side * 60), "Coal")
end

function Raw.HerbGarden(ctx)
	ctx:Block("Bed", v(2.8, 0.3, 2.8), at(0, 0.15, 0), "WoodLight")
	if ctx.Rank == 1 then
		ctx:Ball("Herbs", v(2.6, 1.3, 2.4), at(0, 0.4, 0.1), "LeafLight")
		return
	end
	local side = ctx:Pick({ -1, 1 })
	if ctx.Rank == 2 then
		ctx:Ball("Lavender", v(1.2, 0.9, 2.4), at(side * -0.7, 0.4, 0), "Purple")
		ctx:Ball("Herbs", v(1.2, 0.8, 1.3), at(side * 0.7, 0.4, -0.6), "LeafLight")
		ctx:Ball("Beans", v(1.1, 2.4, 1.1), at(side * 0.65, 1.1, 0.7), "Leaf")
		return
	end
	ctx:Block("Soil", v(2.56, 0.1, 2.56), at(0, 0.29, 0), "SoilDark")
	-- Lavender in rows
	for i = 0, 2 do
		ctx:Ball("Bush", v(0.62, 0.5, 0.74), at(side * -0.88, 0.48, -0.9 + i * 0.86), "LeafDark")
		ctx:Ball("Lavender", v(0.56, 0.62, 0.66), at(side * -0.88, 0.76, -0.9 + i * 0.86), "Purple")
	end
	-- Beans up a wigwam of sticks
	ctx:In(at(side * 0.62, 0.3, 0.66), function()
		for _, turn in { 0, 120, 240 } do
			ctx:Block("Stick", v(0.1, 2.3, 0.1), at(0, 0, 0, 0, turn) * at(0, 1.08, -0.28, 15), "Beam")
		end
		ctx:Ball("Beans", v(0.9, 1.5, 0.9), at(0, 0.72, 0), "Leaf")
		ctx:Ball("Bean", v(0.2, 0.42, 0.2), at(side * -0.28, 0.9, -0.38), "Red")
		ctx:Ball("Bean", v(0.2, 0.42, 0.2), at(side * 0.22, 0.55, -0.42), "Red")
	end)
	-- Somebody has to do the flying
	ctx:In(at(side * 0.7, 0.3, -0.72), function()
		Strokes.Tiers(ctx, at(0, 0, 0), { 0.84, 0.72, 0.46 }, 0.24, { "Thatch", "Straw" })
		ctx:Ball("Hole", v(0.22, 0.24, 0.1), at(0, 0.18, -0.42), "Dark")
	end)
	ctx:Ball("Mint", v(0.5, 0.4, 0.5), at(side * -0.08, 0.42, -1), "GrassLight")
	ctx:Ball("Sage", v(0.5, 0.4, 0.5), at(side * -0.08, 0.42, -0.3), "Pink")
end

local function fish(ctx: Ctx, size: number, place: CFrame, color: string, eye: boolean?)
	ctx:In(place, function()
		ctx:Ball("Fish", v(1.1, 0.56, 0.3) * size, at(0, 0, 0), color)
		ctx:Block("Tail", v(0.36, 0.36, 0.12) * size, at(0.56 * size, 0, 0, 0, 0, 45), color)
		if eye then
			ctx:Ball("Eye", v(0.15, 0.15, 0.1) * size, at(-0.32 * size, 0.08 * size, -0.14 * size), "White")
		end
	end)
end

function Raw.FishingDock(ctx)
	ctx:Block("Pier", v(2.8, 0.18, 2.8), at(0, 0.36, 0), "WoodLight")
	if ctx.Rank == 1 then
		ctx:Block("Hut", v(1.5, 1.6, 1.4), at(-0.55, 1.1, 0.6), "RoofTeal")
		return
	end
	local side = ctx:Pick({ -1, 1 })
	ctx:Block("Hut", v(1.35, 0.95, 1.3), at(side * -0.65, 0.92, 0.65), if ctx.Rank == 2 then "Blue" else "PlasterMint")
	if ctx.Rank == 2 then
		ctx:Block("Roof", v(1.7, 0.24, 1.8), at(side * -0.65, 1.62, 0.6, -20), "RoofTeal")
		ctx:Ball("Fish", v(1.4, 0.7, 0.34), at(side * 0.6, 2.3, -0.3), "Coral")
		ctx:Block("Pole", v(0.16, 2, 0.16), at(side * 0.7, 1.2, -0.3), "Beam")
		return
	end
	for _, x in { -1, 1 } do
		ctx:Cylinder("Pile", v(0.3, 0.95, 0.3), at(x * 1.24, 0.46, -1.24), "Beam")
	end
	Strokes.Roof(ctx, 1.35, 1.3, 0.62, at(side * -0.65, 1.38, 0.65), "RoofTeal", "PlasterMint", 0.1, 0.18)
	Strokes.Door(ctx, 0.5, 0.76, at(side * -0.65, 0.45, -0.02), "Beam")
	-- A fish on a pole tells everybody what is for supper
	ctx:Block("Pole", v(0.14, 1.75, 0.14), at(side * 0.66, 1.25, 0.1), "Beam")
	fish(ctx, 1.12, at(side * 0.55, 2.42, 0.1, 0, 0, side * 6), "Coral", true)
	-- The rod and what is on it
	ctx:Block("Rod", v(0.08, 1.5, 0.08), at(side * 0.95, 1, -0.95, -30), "Beam")
	local line = ctx:Block("Line", v(0.04, 0.62, 0.04), at(side * 0.95, 1.34, -1.34), "White")
	ctx:Sway(line, Vector3.zAxis, 8, at(side * 0.95, 1.65, -1.34))
	ctx:On(line, function()
		ctx:Ball("Catch", v(0.2, 0.44, 0.24), at(side * 0.95, 0.86, -1.34), "Blue")
	end)
	ctx:Cylinder("Basket", v(0.6, 0.4, 0.6), at(side * -0.55, 0.65, -0.8), "Wood")
	ctx:Ball("Catch", v(0.5, 0.36, 0.4), at(side * -0.55, 0.88, -0.8), "Crystal")
end

-- In the rock -------------------------------------------------------------------------------------------------------

function Raw.DripWell(ctx)
	ctx:Cylinder("Well", v(2, 0.85, 2), at(0, 0.42, 0), "Stone")
	if ctx.Rank == 1 then
		ctx:Cylinder("Water", v(1.6, 0.1, 1.6), at(0, 0.86, 0), "Water")
		return
	end
	ctx:Cylinder("Water", v(1.56, 0.1, 1.56), at(0, 0.88, 0), "Water")
	ctx:Cylinder("Stalactite", v(1.5, 0.4, 1.3), at(0, 2.8, 0.1), "StoneDark")
	if ctx.Rank == 2 then
		ctx:Cylinder("Stalactite", v(0.7, 0.8, 0.7), at(0, 2.3, 0.1), "StoneDark")
		return
	end
	ctx:Cylinder("Stalactite", v(1, 0.4, 0.9), at(0.04, 2.45, 0.08), "Stone")
	ctx:Cylinder("Stalactite", v(0.6, 0.4, 0.6), at(0.02, 2.12, 0.04), "StoneDark")
	ctx:Ball("Stalactite", v(0.34, 0.66, 0.34), at(0, 1.88, 0), "Stone")
	ctx:Ball("Drop", v(0.24, 0.36, 0.24), at(0, 1.3, 0), "Crystal")
	ctx:Cylinder("Ripple", v(0.8, 0.04, 0.8), at(0, 0.95, 0), "Foam")
	ctx:Cylinder("Ripple", v(0.6, 0.06, 0.6), at(0, 0.96, 0), "Water")
	ctx:Cylinder("Rim", v(2.2, 0.2, 2.2), at(0, 0.72, 0), "StoneLight")
	ctx:Cylinder("Water", v(1.7, 0.03, 1.7), at(0, 0.83, 0), "Water")
	ctx:Cylinder("Stalactite", v(0.46, 0.7, 0.46), at(-1.15, 2.65, 0.5), "StoneDark")
	ctx:Cylinder("Bucket", v(0.5, 0.42, 0.5), at(0.95, 0.21, -1.12), "WoodLight")
	ctx:Cylinder("Water", v(0.4, 0.05, 0.4), at(0.95, 0.42, -1.12), "Water")
	ctx:Block("Ladle", v(0.08, 0.95, 0.08), at(-0.72, 1.1, -0.5, 25, 0, 30), "Wood")
	Moss(ctx, 0.9, 0.42, at(-0.85, 0.78, -0.62))
	Moss(ctx, 0.7, 0.36, at(0.35, 2.68, -0.45), "MossDark")
	ctx:Ball("Glow", v(0.34, 0.26, 0.34), at(-1.2, 0.42, -0.85), "GlowTeal")
	ctx:Cylinder("Stem", v(0.12, 0.36, 0.12), at(-1.2, 0.18, -0.85), "MushroomStem")
end

function Raw.MushroomCellar(ctx)
	local side = ctx:Pick({ -1, 1 })
	ctx:Block("Bed", v(4.7, 0.3, 2), at(0, 0.15, 0.4), "Soil")
	if ctx.Rank == 1 then
		ctx:Ball("Cap", v(4, 1.9, 2.4), at(0, 1.6, 0.3), "Mushroom")
		return
	end
	-- x, z, height, width of the cap, colour
	local list = {
		{ -1.2, 0.5, 2.6, 2.2, "Mushroom" },
		{ 0.72, 0.7, 1.95, 1.7, "Straw" },
		{ 1.8, 0.1, 1.3, 1.1, "Purple" },
	}
	for i, one in list do
		local x, z, high, wide = side * one[1] :: number, one[2] :: number, one[3] :: number, one[4] :: number
		if ctx.Rank == 3 or i == 1 then
			ctx:Cylinder("Stem", v(wide * 0.3, high - 0.3, wide * 0.3), at(x, high / 2, z), "MushroomStem")
		end
		ctx:Ball("Cap", v(wide, wide * 0.6, wide * 0.92), at(x, high - wide * 0.24, z), one[5] :: string)
	end
	if ctx.Rank == 2 then
		return
	end
	ctx:Cylinder("Gills", v(1.7, 0.14, 1.6), at(side * -1.2, 1.78, 0.5), "Sand")
	for _, spot in { { -1.72, 2.38, 0.4 }, { -1.1, 2.5, 0.5 }, { -0.55, 2.24, 0.34 } } do
		ctx:Ball("Spot", v(spot[3], spot[3] * 0.8, 0.24), at(side * spot[1], spot[2], -0.3, 30), "White")
	end
	for _, small in { { -0.15, -0.65, 0.5 }, { 0.35, -0.85, 0.36 }, { -2.1, -0.75, 0.44 } } do
		ctx:Cylinder(
			"Stem",
			v(0.13, small[3] + 0.15, 0.13),
			at(side * small[1], small[3] / 2 + 0.05, small[2]),
			"MushroomStem"
		)
		ctx:Ball("Glow", v(1, 0.7, 1) * small[3], at(side * small[1], small[3] + 0.2, small[2]), "GlowTeal")
	end
	ctx:Cylinder("Basket", v(0.84, 0.46, 0.84), at(side * 1.35, 0.23, -1), "WoodLight")
	ctx:Ball("Picked", v(0.72, 0.5, 0.72), at(side * 1.35, 0.52, -1), "Mushroom")
end

function Raw.Quarry(ctx)
	local side = ctx:Pick({ -1, 1 })
	ctx:Block("Stone", v(2.6, 1.9, 1.5), at(side * -1, 0.95, 0.7), "Stone")
	ctx:Block("Stone", v(2, 0.95, 1.4), at(side * 1.1, 0.48, 0.75), "StoneLight")
	if ctx.Rank == 1 then
		return
	end
	ctx:Block("Mast", v(0.26, 2.85, 0.26), at(side * 0.62, 1.42, -0.35), "Beam")
	ctx:Block("Arm", v(2.1, 0.2, 0.2), at(side * 1.2, 2.72, -0.35), "Beam")
	if ctx.Rank == 2 then
		ctx:Block("Load", v(0.8, 0.6, 0.6), at(side * 1.75, 1.7, -0.35), "StoneLight")
		return
	end
	ctx:Block("Stone", v(1.4, 0.75, 1.1), at(side * -1.55, 2.25, 0.8), "StoneLight")
	ctx:Block("Stone", v(1.1, 0.95, 0.8), at(side * -1.85, 0.48, -0.45), "StoneLight")
	-- Where the next block will come loose
	ctx:Block("Cut", v(2.62, 0.08, 1.52), at(side * -1, 1.25, 0.7), "StoneDark")
	ctx:Block("Cut", v(0.08, 1.24, 1.52), at(side * -0.7, 0.62, 0.7), "StoneDark")
	ctx:Block("Strut", v(0.16, 1.1, 0.16), at(side * 0.98, 2.35, -0.35, 0, 0, side * -48), "Beam")
	local rope = ctx:Block("Rope", v(0.07, 0.75, 0.07), at(side * 1.85, 2.3, -0.35), "Sand")
	ctx:Sway(rope, Vector3.zAxis, 5, at(side * 1.85, 2.66, -0.35))
	ctx:On(rope, function()
		ctx:Block("Load", v(0.86, 0.6, 0.62), at(side * 1.85, 1.65, -0.35), "StoneLight")
		ctx:Block("Sling", v(0.12, 0.64, 0.66), at(side * 1.85, 1.65, -0.35), "Beam")
	end)
	ctx:Block("Pick", v(0.12, 1.3, 0.12), at(side * -0.25, 0.65, -0.55, 12, 0, side * 20), "Wood")
	ctx:Block("PickHead", v(0.95, 0.17, 0.15), at(side * -0.45, 1.24, -0.42, 12, 0, side * 20), "Iron")
	ctx:Block("Block", v(0.75, 0.55, 0.6), at(side * 1.85, 0.28, -1.05, 0, 14), "Stone")
	lump(ctx, 0.36, at(side * 0.9, 0.2, -1), "StoneDark")
	lump(ctx, 0.28, at(side * -1.05, 0.16, -1.1), "StoneLight")
	Moss(ctx, 0.8, 0.36, at(side * -0.35, 1.92, 0.4))
end

function Raw.ClayPit(ctx)
	local side = ctx:Pick({ -1, 1 })
	ctx:Block("Pit", v(4.8, 0.3, 2.8), at(0, 0.15, 0), "Brick")
	if ctx.Rank == 1 then
		ctx:Ball("Jar", v(1.7, 2, 1.7), at(side * 1.2, 1.1, 0.2), "BrickDark")
		return
	end
	-- One very big jar, so that everybody knows
	ctx:Ball("Jar", v(1.5, 1.5, 1.5), at(side * 1.4, 0.98, 0.4), "Copper")
	if ctx.Rank == 2 then
		ctx:Cylinder("Jar", v(0.9, 0.5, 0.9), at(side * 1.4, 1.85, 0.4), "Copper")
		ctx:Ball("Clay", v(2.4, 1.5, 1.8), at(side * -1.1, 0.55, 0.4), "BrickDark")
		return
	end
	ctx:Cylinder("Jar", v(0.7, 0.5, 0.7), at(side * 1.4, 1.76, 0.4), "Copper")
	ctx:Cylinder("Rim", v(0.96, 0.16, 0.96), at(side * 1.4, 2.04, 0.4), "Brick")
	ctx:Cylinder("Mouth", v(0.7, 0.06, 0.7), at(side * 1.4, 2.12, 0.4), "Dark")
	ctx:Cylinder("Stripe", v(1.54, 0.14, 1.54), at(side * 1.4, 1.02, 0.4), "Sand")
	-- The bank they cut from, in steps, with wet in the bottom
	ctx:Block("Clay", v(2.5, 0.9, 0.9), at(side * -1, 0.7, 0.9), "BrickDark")
	ctx:Block("Clay", v(1.5, 0.6, 0.8), at(side * -1.5, 1.4, 0.92), "Brick")
	ctx:Block("Clay", v(0.9, 0.5, 0.9), at(side * -1.85, 0.52, 0.1), "BrickDark")
	ctx:Ball("Puddle", v(1.7, 0.1, 1), at(side * -0.7, 0.31, -0.35), "Water")
	ctx:Block("Spade", v(0.12, 1.3, 0.12), at(side * -0.7, 1, 0.3, -14, 0, side * 14), "WoodLight")
	ctx:Block("Blade", v(0.36, 0.4, 0.1), at(side * -0.55, 0.45, 0.42, -14, 0, side * 14), "Iron")
	for i = 0, 2 do
		local x = side * (0.35 + i * 0.72)
		ctx:Ball("Pot", v(0.5, 0.46, 0.5), at(x, 0.5, -0.98), if i == 1 then "BrickDark" else "Copper")
		ctx:Cylinder("Rim", v(0.36, 0.18, 0.36), at(x, 0.76, -0.98), "Brick")
	end
	Moss(ctx, 0.9, 0.36, at(side * -1.6, 1.74, 0.85))
	Moss(ctx, 0.7, 0.4, at(side * -2, 0.3, -1.05), "MossDark")
end

function Raw.CoalPit(ctx)
	local side = ctx:Pick({ -1, 1 })
	if ctx.Rank == 1 then
		ctx:Block("Pit", v(4.4, 1.9, 1.4), at(0, 0.95, 0.7), "Coal")
		ctx:Block("Lintel", v(2.4, 0.4, 1.7), at(side * -0.9, 2, 0.6), "Beam")
		return
	end
	mouth(ctx, 1.7, 2, at(side * -1.05, 0, 0.35))
	if ctx.Rank == 2 then
		ctx:Ball("Coal", v(2.3, 2, 1.8), at(side * 1.25, 0.6, 0.5), "Coal")
		return
	end
	-- The heap
	ctx:Block("Coal", v(1.35, 1.35, 1.35), at(side * 1.3, 0.75, 0.35, 24, 36, 18), "Coal")
	ctx:Block("Coal", v(1, 1, 1), at(side * 0.72, 0.5, 0.55, 40, 10, 30), "IronDark")
	ctx:Block("Coal", v(0.9, 0.9, 0.9), at(side * 1.75, 0.48, -0.35, 30, 50, 12), "Coal")
	lump(ctx, 0.5, at(side * 0.95, 0.3, -0.4), "Coal")
	lump(ctx, 0.3, at(side * 2.05, 0.16, -1.1), "IronDark")
	ctx:Ball("Ember", v(0.2, 0.2, 0.2), at(side * 1.2, 0.98, -0.28), "GlowHot")
	for _, z in { -1, 1 } do
		ctx:Block("Rail", v(3.6, 0.08, 0.1), at(side * -0.6, 0.05, -0.78 + z * 0.24), "Iron")
	end
	cart(ctx, at(side * -1.05, 0.02, -0.78, 0, side * 6), "Wood", "Coal")
	ctx:Block("String", v(0.05, 0.3, 0.05), at(side * -1.05, 1.76, 0.12), "BeamDark")
	ctx:Ball("Lantern", v(0.3, 0.38, 0.3), at(side * -1.05, 1.48, 0.12), "Glow")
	ctx:Block("Shovel", v(0.1, 1.5, 0.1), at(side * 0.42, 0.85, -0.2, 14, 0, side * -14), "WoodLight")
	ctx:Ball("Hat", v(0.44, 0.3, 0.44), at(side * -2.1, 1.7, 0), "Yellow")
end

function Raw.OreMine(ctx)
	local side = ctx:Pick({ -1, 1 })
	local x = side * -0.9
	ctx:Block("Rock", v(4.4, 1.5, 1.2), at(0, 0.75, 0.9), "StoneShade")
	if ctx.Rank == 1 then
		ctx:Block("Tower", v(1.7, 3.6, 0.9), at(x, 1.8, 0.3), "Beam")
		return
	end
	local wheel = Disc(ctx, "Wheel", 1.35, 0.16, at(x, 3.2, -0.2), "Wood")
	ctx:Spin(wheel, Vector3.yAxis)
	if ctx.Rank == 2 then
		ctx:Block("Tower", v(1.4, 2.9, 0.4), at(x, 1.45, 0.1), "Beam")
		ctx:Block("Ore", v(0.9, 0.9, 0.9), at(side * 1.4, 1.5, 0.3, 38, 24, 32), "Ore")
		return
	end
	-- The winding tower
	ctx:On(wheel, function()
		ctx:Block("Spoke", v(1.24, 0.16, 0.24), at(x, 3.2, -0.2, 0, 0, 45), "Gold")
		ctx:Block("Spoke", v(1.24, 0.16, 0.24), at(x, 3.2, -0.2, 0, 0, -45), "Gold")
	end)
	for _, way in { -1, 1 } do
		ctx:Block("Leg", v(0.24, 3.3, 0.26), at(x + way * 0.75, 1.62, 0.1, 0, 0, way * 12), "Beam")
	end
	ctx:Block("Brace", v(1.7, 0.22, 0.22), at(x, 2.12, 0.1), "Beam")
	ctx:Block("Dark", v(1.3, 1.7, 0.2), at(x, 0.85, 0.25), "Dark")
	ctx:Block("Rope", v(0.08, 1.7, 0.08), at(x, 2.1, -0.28), "Sand")
	ctx:Cylinder("Bucket", v(0.7, 0.55, 0.7), at(x, 1.1, -0.28), "Copper")
	ctx:Ball("Load", v(0.6, 0.4, 0.6), at(x, 1.4, -0.28), "Ore")
	-- The vein
	ctx:Block("Rock", v(1.7, 1.2, 1.1), at(side * 1.35, 1.9, 0.92, 0, 0, side * 6), "StoneDark")
	for _, ore in { { 0.85, 1.05, 0.72 }, { 1.7, 1.75, 0.95 }, { 1.95, 0.62, 0.5 }, { 1, 2.3, 0.44 } } do
		lump(ctx, ore[3], at(side * ore[1], ore[2], 0.34), "Ore")
	end
	cart(ctx, at(side * 1.25, 0, -0.85, 0, side * -8), "Iron", "Ore")
	ctx:Ball("Lantern", v(0.28, 0.36, 0.28), at(x - side * 0.95, 1.85, -0.2), "Glow")
end

return table.freeze(Raw)
