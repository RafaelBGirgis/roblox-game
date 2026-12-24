--!strict
-- Workshops, each with one very big thing that says what is made there: a saw, a loaf, a hammer, a pot. On a deck they are small
-- houses; in a cave the same thing stands before a front in the rock.
local Ctx = require(script.Parent.Ctx)
local Strokes = require(script.Parent.Strokes)

type Ctx = Ctx.Ctx

local v, at = Vector3.new, Ctx.At
local Disc, Moss = Strokes.Disc, Strokes.Moss

local Workshops: { [string]: (ctx: Ctx) -> () } = {}

-- The building behind the big thing: `x` is its middle, `wide` its width. 8 parts on a deck, 6 in a cave; 3 and 2 from further
-- away; 2 as a block.
type Shop = { X: number, Wide: number, Wall: string, Roof: string, Trim: string?, Window: number? }
local function shop(ctx: Ctx, look: Shop)
	local x, wide, trim = look.X, look.Wide, look.Trim or "Beam"
	if ctx.Cave then
		local high = ctx.Fit.H - 0.55
		ctx:Block("Wall", v(wide, high, 1.6), at(x, high / 2, 0.68), look.Wall)
		if ctx.Rank == 1 then
			ctx:Block("Awning", v(wide + 0.1, 0.36, 2), at(x, high + 0.18, 0.45), look.Roof)
			return
		end
		Strokes.Awning(ctx, wide + 0.1, 0.8, 0.45, at(x, high + 0.3, -0.05), look.Roof)
		if ctx.Rank == 3 then
			ctx:Block("Lintel", v(wide + 0.1, 0.24, 0.3), at(x, high * 0.52, -0.1), trim)
			Strokes.Door(ctx, 0.62, 1, at(x, 0, -0.16), trim)
			ctx:Window(v(look.Window or 0.8, 0.42, 0.12), at(x, high * 0.69, -0.15))
		end
		return
	end
	if ctx.Rank < 3 then
		ctx:Block("Wall", v(wide, 1.3, 1.8), at(x, 0.65, 0.45), look.Wall)
		if ctx.Rank == 1 then
			Strokes.Tent(ctx, wide * 1.1, 1.76, at(x, 1.3, 0.45), look.Roof)
		else
			Strokes.Roof(ctx, wide, 1.8, 0.9, at(x, 1.28, 0.45), look.Roof, look.Wall, 0.12)
		end
		return
	end
	ctx:Block("Footing", v(wide + 0.2, 0.24, 2), at(x, 0.12, 0.45), "StoneDark")
	ctx:Block("Wall", v(wide, 1.1, 1.8), at(x, 0.75, 0.45), look.Wall)
	Strokes.Roof(ctx, wide, 1.8, 0.95, at(x, 1.28, 0.45), look.Roof, look.Wall, 0.12)
	Strokes.Door(ctx, 0.56, 0.9, at(x, 0.12, -0.48), trim)
end

function Workshops.Sawmill(ctx)
	local side = ctx:Pick({ -1, 1 })
	local top = if ctx.Cave then 2.35 else 1.95
	if ctx.Rank == 1 then
		ctx:Block("Shed", v(4.4, 1.5, 1.8), at(0, 0.75, 0.4), "Wood")
		ctx:Block("Roof", v(4.8, 0.3, 2.5), at(0, 1.95, 0.2, -14), "RoofRed")
		return
	end
	ctx:Block("Floor", v(4.7, 0.16, 2.6), at(0, 0.08, 0.1), "Stone")
	ctx:Block("Roof", v(3.5, 0.24, 2.3), at(side * -0.65, top, 0.35, -17), "RoofRed")
	local blade = Disc(ctx, "Saw", 1.5, 0.1, at(side * 0.3, 1.02, -0.72), "Iron")
	ctx:Spin(blade, Vector3.yAxis)
	if ctx.Rank == 2 then
		Disc(ctx, "Logs", 1.3, 1.8, at(side * 1.6, 0.65, 0.2), "Wood")
		ctx:Block("Back", v(3.2, 1.9, 0.3), at(side * -0.65, 0.95, 1.2), "Beam")
		return
	end
	-- Teeth: two plates that look out all round
	ctx:On(blade, function()
		ctx:Block("Teeth", v(1.3, 1.3, 0.06), at(side * 0.3, 1.02, -0.72, 0, 0, 20), "StoneLight")
		ctx:Block("Teeth", v(1.3, 1.3, 0.06), at(side * 0.3, 1.02, -0.72, 0, 0, 65), "StoneLight")
		Disc(ctx, "Hub", 0.4, 0.2, at(side * 0.3, 1.02, -0.72), "Red")
	end)
	for _, x in { -1, 1 } do
		ctx:Block("Post", v(0.22, top - 0.25, 0.22), at(side * -0.65 + x * 1.45, top / 2 - 0.12, -0.45), "Beam")
	end
	ctx:Block("Back", v(3.1, top + 0.2, 0.2), at(side * -0.65, top / 2 + 0.1, 1.2), "Wood")
	ctx:Block("Bench", v(2.9, 0.5, 0.8), at(side * -0.7, 0.4, -0.45), "Beam")
	-- The log that is being sawn, bark outside, light inside
	ctx:Cylinder("Log", v(0.62, 2.1, 0.62), at(side * -0.95, 0.95, -0.45, 0, 0, 90), "Bark")
	ctx:Cylinder("Cut", v(0.5, 0.06, 0.5), at(side * 0.12, 0.95, -0.45, 0, 0, 90), "WoodLight")
	for _, log in { { 1.4, 0.42 }, { 2.02, 0.42 }, { 1.7, 0.94 } } do
		Disc(ctx, "Log", 0.6, 1.9, at(side * log[1], log[2] + 0.03, 0.35), "Bark")
		Disc(ctx, "Rings", 0.46, 1.96, at(side * log[1], log[2] + 0.03, 0.35), "WoodLight")
	end
	ctx:Block("Planks", v(1.5, 0.36, 0.5), at(side * 1.45, 0.34, -1.05, 0, side * 6), "WoodLight")
	ctx:Ball("Sawdust", v(0.95, 0.4, 0.6), at(side * 0.3, 0.18, -1.05), "Straw")
	Moss(ctx, 0.9, 0.5, at(side * -1.75, top - 0.2, -0.62, -17))
end

function Workshops.Weaver(ctx)
	shop(ctx, { X = -0.45, Wide = 1.62, Wall = "PlasterWarm", Roof = "RoofPlum" })
	if ctx.Rank == 1 then
		return
	end
	if ctx.Rank == 2 then
		ctx:Block("Cloth", v(0.8, 1.7, 0.12), at(1, 1.4, -0.5), "Coral")
		ctx:Ball("Yarn", v(0.9, 0.9, 0.9), at(0.4, 0.45, -1), "Pink")
		return
	end
	-- New cloth in the wind
	for _, x in { 0.52, 1.4 } do
		ctx:Block("Post", v(0.12, 2.5, 0.12), at(x, 1.25, -0.62), "Beam")
	end
	ctx:Block("Bar", v(1.14, 0.14, 0.14), at(0.92, 2.48, -0.62), "Beam")
	for i, color in { "Coral", "Yellow", "RoofTeal" } do
		local x = 0.66 + (i - 1) * 0.29
		local cloth = ctx:Block("Cloth", v(0.28, 1.9 - (i % 2) * 0.35, 0.08), at(x, 1.5 + (i % 2) * 0.17, -0.72), color)
		ctx:Sway(cloth, Vector3.xAxis, 7, at(x, 2.44, -0.72))
	end
	-- A ball of wool as big as the weaver
	ctx:Ball("Yarn", v(0.94, 0.94, 0.94), at(0.12, 0.47, -0.98), "Pink")
	ctx:Cylinder("Thread", v(0.99, 0.12, 0.99), at(0.12, 0.47, -0.98, 0, 0, 38), "Red")
	ctx:Cylinder("Thread", v(0.99, 0.12, 0.99), at(0.12, 0.47, -0.98, 40, 0, -30), "Red")
	ctx:Ball("Yarn", v(0.46, 0.46, 0.46), at(0.82, 0.23, -1.15), "Blue")
	if not ctx.Cave then
		Strokes.RoundWindow(ctx, 0.36, at(-0.45, 1.62, -0.46), "Beam")
		Moss(ctx, 0.7, 0.5, at(-0.95, 1.95, 0.5, 0, 0, 42))
	end
end

function Workshops.Windmill(ctx)
	if ctx.Rank == 1 then
		ctx:Cylinder("Tower", v(1.7, 3.2, 1.7), at(0, 1.6, 0.35), "Plaster")
		ctx:Ball("Cap", v(1.75, 1.9, 1.75), at(0, 3.2, 0.35), "RoofRed")
		return
	end
	local hub = at(0, 3.45, -0.95)
	local wide = if ctx.Rank == 3 then 0.14 else 0.34 -- from afar the arms are the sails
	ctx:Cylinder("Tower", v(1.75, 1.7, 1.75), at(0, 0.85, 0.35), "Plaster")
	ctx:Ball("Cap", v(1.7, 1.7, 1.75), at(0, 3.15, 0.35), "RoofRed")
	local arm =
		ctx:Block("Arm", v(wide, 2.75, 0.1), hub * at(0, 0, 0, 0, 0, 20), if ctx.Rank == 3 then "Beam" else "White")
	ctx:Spin(arm, Vector3.zAxis, hub)
	ctx:On(arm, function()
		ctx:Block("Arm", v(wide, 2.75, 0.1), hub * at(0, 0, 0, 0, 0, 110), if ctx.Rank == 3 then "Beam" else "White")
	end)
	ctx:Cylinder("Tower", v(1.45, 1.6, 1.45), at(0, 2.35, 0.35), "Plaster")
	if ctx.Rank == 2 then
		return
	end
	ctx:On(arm, function()
		for i = 0, 3 do
			ctx:Block(
				"Sail",
				v(0.44, 1, 0.06),
				hub * at(0, 0, 0, 0, 0, 20 + i * 90) * at(0.22, 0.84, 0.02),
				if i % 2 == 0 then "White" else "Yellow"
			)
		end
		ctx:Ball("Hub", v(0.36, 0.36, 0.36), hub, "Gold")
	end)
	ctx:Cylinder("Axle", v(0.24, 0.6, 0.24), at(0, 3.45, -0.6, 90), "Beam")
	ctx:Cylinder("Footing", v(2, 0.6, 2), at(0, 0.3, 0.35), "StoneDark")
	ctx:Cylinder("Gallery", v(2.2, 0.16, 2.2), at(0, 1.68, 0.35), "Beam")
	Strokes.Door(ctx, 0.58, 1.05, at(0, 0.1, -0.62), "Beam")
	Strokes.RoundWindow(ctx, 0.36, at(0, 2.35, -0.36), "Beam")
	for i, x in { -0.95, -1.15 } do
		ctx:Ball("Flour", v(0.5, 0.56, 0.44), at(x, 0.26, -0.5 - i * 0.36), if i == 1 then "Sand" else "Marble")
	end
	Moss(ctx, 0.9, 0.5, at(0.8, 0.5, -0.42))
end

local function loaf(ctx: Ctx, size: number, place: CFrame)
	ctx:In(place, function()
		ctx:Ball("Loaf", v(1.5, 0.72, 0.7) * size, at(0, 0, 0), "Bread")
		for _, x in { -0.36, 0, 0.36 } do
			ctx:Block("Cut", v(0.1, 0.5, 0.5) * size, at(x * size, 0.13 * size, -0.05 * size, 0, 0, -24), "Sand")
		end
	end)
end

function Workshops.Bakery(ctx)
	shop(ctx, { X = -0.45, Wide = 1.62, Wall = "Plaster", Roof = "RoofOrange" })
	if ctx.Rank == 1 then
		return
	end
	-- The oven leans on the house
	ctx:Ball("Oven", v(1.5, 1.9, 1.7), at(0.72, 0.55, 0.05), "Brick")
	if ctx.Rank == 2 then
		ctx:Ball("Loaf", v(1.5, 0.7, 0.6), at(-0.55, if ctx.Cave then 1.9 else 1.75, -0.62), "Bread")
		return
	end
	ctx:Block("Chimney", v(0.44, 1.5, 0.44), at(0.95, 1.75, 0.4), "BrickDark")
	Strokes.Door(ctx, 0.76, 0.76, at(0.72, 0.12, -0.72), "StoneLight")
	Strokes.Door(ctx, 0.54, 0.6, at(0.72, 0.12, -0.78), "GlowHot")
	loaf(ctx, 0.95, at(-0.55, if ctx.Cave then 1.42 else 1.7, -0.66, 0, 0, 4))
	ctx:Block("Table", v(0.95, 0.42, 0.44), at(-0.85, 0.21, -1.12), "WoodLight")
	ctx:Ball("Bun", v(0.36, 0.28, 0.36), at(-1.05, 0.52, -1.12), "Bread")
	ctx:Ball("Bun", v(0.36, 0.28, 0.36), at(-0.68, 0.52, -1.12), "Sand")
	ctx:Smoke(at(0.95, 2.52, 0.4))
end

function Workshops.Brickworks(ctx)
	local side = ctx:Pick({ -1, 1 })
	local x = side * -1.35
	ctx:Cylinder("Kiln", v(2, 1.2, 2), at(x, 0.6, 0.35), "Brick")
	if ctx.Rank == 1 then
		ctx:Block("Shed", v(2.4, 1.5, 1.9), at(side * 1.1, 0.75, 0.4), "RoofOrange")
		return
	end
	ctx:Cylinder("Kiln", v(1.25, 0.75, 1.25), at(x, 1.75, 0.35), "Brick")
	ctx:Block("Roof", v(2.6, 0.24, 2.3), at(side * 1.1, 1.9, 0.25, -16), "RoofOrange")
	if ctx.Rank == 2 then
		ctx:Block("Bricks", v(1.9, 1.1, 1), at(side * 1.15, 0.55, 0.3), "BrickDark")
		ctx:Block("Fire", v(0.66, 0.7, 0.2), at(x, 0.42, -0.66), "GlowHot")
		return
	end
	ctx:Cylinder("Kiln", v(1.65, 0.5, 1.65), at(x, 1.3, 0.35), "BrickDark")
	ctx:Cylinder("Kiln", v(0.9, 0.7, 0.9), at(x, 2.35, 0.35), "Brick")
	ctx:Cylinder("Rim", v(1.1, 0.18, 1.1), at(x, 2.68, 0.35), "BrickDark")
	ctx:Cylinder("Footing", v(2.2, 0.24, 2.2), at(x, 0.12, 0.35), "StoneDark")
	Strokes.Door(ctx, 0.94, 1.04, at(x, 0.1, -0.64), "StoneLight")
	Strokes.Door(ctx, 0.68, 0.86, at(x, 0.1, -0.7), "GlowHot")
	ctx:Block("Back", v(2.4, 2, 0.2), at(side * 1.1, 1, 1.15), "Wood")
	for _, way in { -1, 1 } do
		ctx:Block("Post", v(0.22, 1.6, 0.22), at(side * 1.1 + way * 1.1, 0.8, -0.65), "Beam")
	end
	-- Bricks, laid crosswise
	ctx:Block("Bricks", v(1.7, 0.36, 0.8), at(side * 1.1, 0.18, 0.05), "Brick")
	ctx:Block("Bricks", v(1.5, 0.36, 0.7), at(side * 1.12, 0.54, 0.05), "BrickDark")
	ctx:Block("Bricks", v(1.1, 0.36, 0.7), at(side * 0.98, 0.9, 0.05, 0, 4), "Brick")
	for i = 0, 2 do
		ctx:Block("Brick", v(0.44, 0.24, 0.3), at(side * (0.35 + i * 0.62), 0.12, -1.1, 0, i * 24 - 20), "Copper")
	end
	Moss(ctx, 0.8, 0.5, at(side * 1.95, 1.72, -0.7, -16))
	ctx:Smoke(at(x, 2.82, 0.35))
end

function Workshops.SoapMaker(ctx)
	shop(ctx, { X = -0.45, Wide = 1.62, Wall = "PlasterMint", Roof = "RoofTeal" })
	if ctx.Rank == 1 then
		return
	end
	ctx:Cylinder("Vat", v(1.3, 0.85, 1.3), at(0.72, 0.5, -0.65), "Copper")
	ctx:Ball("Foam", v(1.4, 0.75, 1.4), at(0.72, 0.98, -0.65), "White")
	if ctx.Rank == 2 then
		return
	end
	ctx:Cylinder("Hoop", v(1.38, 0.12, 1.38), at(0.72, 0.66, -0.65), "Gold")
	-- Bubbles, up and away
	for i, bubble in
		{
			{ 0.45, 1.6, -0.75, 0.5 },
			{ 1.02, 1.98, -0.55, 0.66 },
			{ 0.62, 2.55, -0.65, 0.42 },
			{ 1.24, 1.38, -0.95, 0.3 },
		}
	do
		local one = ctx:Ball(
			"Bubble",
			v(bubble[4], bubble[4], bubble[4]),
			at(bubble[1], bubble[2], bubble[3]),
			if i % 2 == 0 then "Crystal" else "Pink"
		)
		one.Transparency = 0.25
		ctx:Sway(one, Vector3.zAxis, 10, at(bubble[1], bubble[2] - 0.7, bubble[3]))
	end
	for i, color in { "Pink", "GrassLight", "Purple" } do
		ctx:Block("Soap", v(0.4, 0.22, 0.3), at(-1.05 + (i % 2) * 0.24, 0.11 + (i - 1) * 0.22, -1.12, 0, i * 14), color)
	end
	if not ctx.Cave then
		ctx:Window(v(0.44, 0.4, 0.12), at(-0.5, 1.58, -0.46))
		ctx:Block("Pipe", v(0.24, 1.1, 0.24), at(-0.95, 2, 0.8), "Copper")
	end
	ctx:Smoke(at(-0.95, 2.6, 0.8))
end

function Workshops.HeartForge(ctx)
	ctx:Block("Hearth", v(2.9, 2.7, 1.7), at(0, 1.35, 0.6), "StoneShade")
	if ctx.Rank == 1 then
		ctx:Ball("Heart", v(1.5, 1.4, 0.4), at(0, 1.45, -0.3), "GlowHot")
		return
	end
	-- The forge's mouth is a heart: two round lobes over a box on its corner
	local pulse = ctx:Block("Heart", v(0.92, 0.92, 0.2), at(0, 1.35, -0.34, 0, 0, 45), "GlowHot")
	ctx:Sway(pulse, Vector3.zAxis, 2)
	ctx:On(pulse, function()
		for _, x in { -1, 1 } do
			Disc(ctx, "Heart", 0.92, 0.2, at(x * 0.325, 1.675, -0.34), "GlowHot")
		end
	end)
	ctx:Block("Chimney", v(1.7, 1.25, 1.3), at(0, 3.32, 0.75), "StoneDark")
	if ctx.Rank == 2 then
		return
	end
	Disc(ctx, "Arch", 2.2, 0.16, at(0, 1.5, -0.28), "Dark")
	ctx:Block("Mantel", v(3.3, 0.3, 2), at(0, 2.72, 0.5), "StoneDark")
	ctx:Block("Sill", v(2.5, 0.34, 0.7), at(0, 0.36, -0.5), "Stone")
	-- Copper veins that run from it into the rock
	for _, x in { -1, 1 } do
		ctx:Cylinder("Vein", v(0.24, 1, 0.24), at(x * 1.9, 1.9, 0.2, 0, 0, 90), "Copper")
		ctx:Cylinder("Vein", v(0.24, 1.8, 0.24), at(x * 2.28, 2.8, 0.2, 0, 0, 0), "Copper")
	end
	-- Bellows, as fat as a frog
	local bellows = ctx:Ball("Bellows", v(1, 0.8, 0.9), at(-1.95, 0.72, -0.5), "Red")
	ctx:Sway(bellows, Vector3.zAxis, 6, at(-2.35, 0.3, -0.5))
	ctx:On(bellows, function()
		ctx:Block("Board", v(1.05, 0.14, 0.7), at(-1.93, 1.08, -0.5, 0, 0, 12), "WoodLight")
	end)
	ctx:Block("Board", v(1.1, 0.2, 0.8), at(-1.93, 0.32, -0.5), "Beam")
	-- The anvil and what is on it
	ctx:Cylinder("Stump", v(0.7, 0.5, 0.7), at(1.65, 0.25, -0.85), "Bark")
	ctx:Block("Anvil", v(1.1, 0.3, 0.42), at(1.65, 0.76, -0.85), "IronDark")
	ctx:Block("Iron", v(0.62, 0.12, 0.18), at(1.7, 0.96, -0.85, 0, 12), "Glow")
	ctx:Block("Iron", v(0.8, 0.3, 0.36), at(0.1, 0.15, -1.15, 0, -10), "Iron")
	ctx:Smoke(at(0, 3.9, 0.3))
end

function Workshops.Toolsmith(ctx)
	shop(ctx, { X = -0.45, Wide = 1.62, Wall = "Stone", Roof = "RoofBlue", Trim = "BeamDark" })
	if ctx.Rank == 1 then
		return
	end
	-- One hammer for a golem's hand
	ctx:In(at(0.7, 0, -0.72, 0, 0, -4), function()
		ctx:Block("Handle", v(0.24, 2.1, 0.24), at(0, 1.1, 0), "WoodLight")
		ctx:Block("Head", v(1.05, 0.6, 0.56), at(0, 2.3, 0), "Iron")
		if ctx.Rank == 3 then
			ctx:Block("Face", v(0.16, 0.72, 0.66), at(0.5, 2.3, 0), "IronDark")
			ctx:Block("Band", v(0.32, 0.16, 0.32), at(0, 1.9, 0), "Gold")
		end
	end)
	if ctx.Rank == 2 then
		return
	end
	ctx:Cylinder("Stump", v(0.56, 0.42, 0.56), at(0.05, 0.21, -1.12), "Bark")
	ctx:Block("Anvil", v(0.86, 0.26, 0.36), at(0.05, 0.54, -1.12), "IronDark")
	ctx:Block("Iron", v(0.44, 0.1, 0.14), at(0.02, 0.71, -1.12, 0, 14), "GlowHot")
	-- A cog over the door
	ctx:In(at(-0.5, if ctx.Cave then 1.45 else 1.62, -0.5), function()
		local cog = Disc(ctx, "Cog", 0.5, 0.12, at(0, 0, 0), "Gold")
		ctx:Spin(cog, Vector3.yAxis * 0.5)
		ctx:On(cog, function()
			ctx:Block("Tooth", v(0.66, 0.16, 0.1), at(0, 0, 0, 0, 0, 20), "Gold")
			ctx:Block("Tooth", v(0.66, 0.16, 0.1), at(0, 0, 0, 0, 0, 80), "Gold")
			ctx:Block("Tooth", v(0.66, 0.16, 0.1), at(0, 0, 0, 0, 0, 140), "Gold")
		end)
	end)
	if not ctx.Cave then
		ctx:Block("Chimney", v(0.42, 1.3, 0.42), at(-0.98, 2.1, 0.85), "StoneDark")
	end
	Moss(ctx, 0.6, 0.4, at(-1.2, 0.18, -0.75))
	ctx:Smoke(at(-0.98, 2.8, 0.85))
end

function Workshops.Cookhouse(ctx)
	shop(ctx, { X = -0.45, Wide = 1.62, Wall = "PlasterRose", Roof = "RoofRed" })
	if ctx.Rank == 1 then
		return
	end
	-- The pot could bathe a family
	local x, z = 0.62, -0.72
	ctx:Ball("Pot", v(1.55, 1.36, 1.45), at(x, 0.84, z), "IronDark")
	ctx:Cylinder("Stew", v(1.3, 0.14, 1.22), at(x, 1.49, z), "Pumpkin")
	if ctx.Rank == 2 then
		return
	end
	ctx:Cylinder("Rim", v(1.5, 0.22, 1.4), at(x, 1.36, z), "Iron")
	ctx:Ball("Fire", v(1.1, 0.5, 1), at(x, 0.12, z), "GlowHot")
	for _, turn in { 20, 100 } do
		ctx:Cylinder("Log", v(0.22, 1.35, 0.22), at(x, 0.12, z, 0, turn) * at(0, 0, 0, 0, 0, 90), "Bark")
	end
	local spoon = ctx:Block("Spoon", v(0.16, 1.7, 0.12), at(x + 0.32, 2, z + 0.1, 8, 0, -20), "WoodLight")
	ctx:Sway(spoon, Vector3.yAxis, 14, at(x, 1.4, z))
	ctx:Ball("Dumpling", v(0.42, 0.3, 0.42), at(x - 0.3, 1.56, z - 0.24), "Bread")
	ctx:Ball("Mushroom", v(0.36, 0.3, 0.36), at(x + 0.12, 1.56, z - 0.4), "Mushroom")
	ctx:Ball("Leaf", v(0.32, 0.18, 0.2), at(x - 0.1, 1.58, z + 0.16), "LeafLight")
	ctx:Block("Table", v(0.8, 0.36, 0.5), at(-0.98, 0.18, -1.12), "WoodLight")
	ctx:Cylinder("Bowl", v(0.36, 0.18, 0.36), at(-1.1, 0.45, -1.12), "Blue")
	ctx:Cylinder("Bowl", v(0.36, 0.18, 0.36), at(-0.76, 0.45, -1.12), "Yellow")
	if not ctx.Cave then
		ctx:Block("Chimney", v(0.42, 1.2, 0.42), at(-0.98, 2.1, 0.8), "Stone")
	end
	ctx:Smoke(at(x, 1.7, z))
end

function Workshops.Brewery(ctx)
	local side = ctx:Pick({ -1, 1 })
	shop(ctx, { X = side * -1.2, Wide = 2, Wall = "PlasterWarm", Roof = "RoofGreen", Window = 1 })
	if ctx.Rank == 1 then
		return
	end
	local x = side * 1.2
	Disc(ctx, "Barrel", 2, 2, at(x, 1.24, 0.3), "Wood")
	if ctx.Rank == 2 then
		Disc(ctx, "Lid", 1.7, 0.2, at(x, 1.24, -0.72), "WoodLight")
		return
	end
	Disc(ctx, "Lid", 1.76, 0.16, at(x, 1.24, -0.68), "WoodLight")
	for _, z in { -0.45, 1.05 } do
		Disc(ctx, "Hoop", 2.12, 0.2, at(x, 1.24, z), "Iron")
	end
	ctx:Block("Cradle", v(1.9, 0.44, 1.7), at(x, 0.22, 0.3), "Beam")
	ctx:Block("Tap", v(0.18, 0.18, 0.5), at(x, 0.72, -0.95), "Gold")
	-- A mug that is always full
	ctx:Cylinder("Mug", v(0.5, 0.56, 0.5), at(x, 0.28, -1.15), "Yellow")
	ctx:Ball("Foam", v(0.6, 0.34, 0.6), at(x, 0.6, -1.15), "White")
	ctx:Cylinder("Keg", v(0.56, 0.72, 0.56), at(side * 2.1, 0.36, -1.05), "WoodLight")
	ctx:Cylinder("Hoop", v(0.62, 0.1, 0.62), at(side * 2.1, 0.5, -1.05), "Iron")
	Moss(ctx, 0.9, 0.4, at(x + side * 0.4, 2.18, 0.3, 0, 0, side * -24))
	if ctx.Cave then
		ctx:Block("Hops", v(1, 0.3, 0.2), at(side * -1.2, 1.45, -0.32), "LeafLight")
	else
		Strokes.RoundWindow(ctx, 0.42, at(side * -1.2, 1.68, -0.46), "Beam")
		ctx:Block("Chimney", v(0.4, 1.1, 0.4), at(side * -1.75, 2.1, 0.8), "Copper")
	end
	ctx:Smoke(at(side * -1.75, 2.7, 0.8))
end

function Workshops.Armory(ctx)
	local side = ctx:Pick({ -1, 1 })
	local x = side * -0.75
	local high = if ctx.Cave then 2.3 else 1.9
	ctx:Block("Wall", v(3.1, high, 1.9), at(x, high / 2, 0.45), "StoneDark")
	if ctx.Rank == 1 then
		ctx:Block("Roof", v(3.4, 0.5, 2.1), at(x, high + 0.2, 0.4), "Red")
		return
	end
	for _, way in { -1, 0, 1 } do
		if ctx.Rank == 3 then
			ctx:Block("Merlon", v(0.6, 0.55, 0.5), at(x + way * 1.22, high + 0.3, -0.35), "Stone")
		end
	end
	local shield = at(x + side * 0.12, high * 0.6, -0.76)
	Disc(ctx, "Shield", 1.16, 0.16, shield, "Red")
	if ctx.Rank == 2 then
		ctx:Block("Roof", v(3.4, 0.4, 2.1), at(x, high + 0.2, 0.4), "Stone")
		Disc(ctx, "Boss", 0.6, 0.3, shield, "Gold")
		return
	end
	ctx:Block("Ledge", v(3.3, 0.18, 2.1), at(x, high, 0.45), "Stone")
	Disc(ctx, "Rim", 1.36, 0.12, shield * at(0, 0, 0.04), "Gold")
	ctx:Ball("Boss", v(0.42, 0.42, 0.36), shield * at(0, 0, -0.06), "Gold")
	-- Two spears crossed behind it
	for _, way in { -1, 1 } do
		ctx:In(shield * at(0, 0, 0.13, 0, 0, way * 50), function()
			ctx:Block("Spear", v(0.13, 2.5, 0.12), at(0, 0, 0), "WoodLight")
			ctx:Block("Tip", v(0.3, 0.3, 0.13), at(0, 1.22, 0, 0, 0, 45), "Iron")
		end)
	end
	Strokes.Door(ctx, 0.6, 0.86, at(x + side * -1.12, 0, -0.52), "BeamDark")
	if not ctx.Cave then
		Strokes.Tent(ctx, 1.5, 2.8, at(x, high, 0.62, 0, 90), "RoofRed")
	end
	-- For practice
	ctx:In(at(side * 1.65, 1.05, -0.3, -10, side * 10), function()
		Disc(ctx, "Target", 1.4, 0.2, at(0, 0, 0), "White")
		Disc(ctx, "Target", 0.94, 0.26, at(0, 0, 0), "Blue")
		Disc(ctx, "Target", 0.42, 0.32, at(0, 0, 0), "Yellow")
		ctx:Block("Arrow", v(0.09, 0.09, 0.7), at(0.12, 0.08, -0.42, 8, 12), "Beam")
	end)
	ctx:Block("Stand", v(0.2, 2, 0.2), at(side * 1.65, 0.95, 0.05, 14), "Beam")
end

function Workshops.Jeweller(ctx)
	if ctx.Rank == 1 then
		ctx:Cylinder("Wall", v(2.2, 1.6, 2.2), at(0, 0.8, 0.2), "Marble")
		ctx:Block("Gem", v(1, 1, 1), at(0, 2, 0.2, 45, 0, 35), "Gem")
		return
	end
	ctx:Cylinder("Wall", v(2.1, 1.3, 2.1), at(0, 0.8, 0.25), "Marble")
	ctx:Ball("Roof", v(2.3, 1.2, 2.3), at(0, 1.55, 0.25), "RoofPlum")
	local gem = ctx:Block("Gem", v(0.62, 0.62, 0.62), at(0, 2.45, 0.25, 45, 0, 35.3), "Gem")
	ctx:Spin(gem, Vector3.yAxis * 0.5, at(0, 2.45, 0.25))
	ctx:Window(v(0.7, 0.6, 0.12), at(0, 0.9, -0.82))
	if ctx.Rank == 2 then
		return
	end
	ctx:Cylinder("Footing", v(2.6, 0.2, 2.6), at(0, 0.1, 0.15), "StoneLight")
	ctx:Cylinder("Cornice", v(2.36, 0.16, 2.36), at(0, 1.48, 0.25), "Gold")
	-- The gem sits in a ring like everything they sell
	ctx:Cylinder("Setting", v(0.7, 0.22, 0.7), at(0, 2.12, 0.25), "Gold")
	-- A shop window with today's work
	ctx:Block("Sill", v(1.05, 0.16, 0.4), at(0, 0.5, -0.9), "Gold")
	ctx:Ball("Awning", v(1.3, 0.5, 0.7), at(0, 1.26, -0.8), "Pink")
	for i, color in { "GemTeal", "Red", "Gold" } do
		ctx:Block("Jewel", v(0.2, 0.2, 0.2), at((i - 2) * 0.32, 0.68, -0.96, 45, 0, 35.3), color)
	end
	for _, x in { -1, 1 } do
		ctx:In(at(0, 0, 0.25, 0, x * -62), function()
			Strokes.Door(ctx, 0.5, 0.9, at(0, 0.18, -1.03), if x == 1 then "RoofPlumDark" else "RoofPlum")
		end)
		ctx:Ball("Hedge", v(0.44, 0.44, 0.44), at(x * 0.95, 0.36, -0.85), "Leaf")
	end
	ctx:Ball("Lantern", v(0.2, 0.26, 0.2), at(0.72, 1.1, -0.78), "Glow")
end

return table.freeze(Workshops)
