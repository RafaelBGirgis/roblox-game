--!strict
-- The home of a family in its four ages: a hut of thatch, a timber house, a tall brick guild house and a townhouse with a copper
-- dome. On a deck they stand free; in a cave they are fronts set into the rock, held up by posts.
local Ctx = require(script.Parent.Ctx)
local CityStyle = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.CityStyle)
local Strokes = require(script.Parent.Strokes)

type Ctx = Ctx.Ctx
type Draw = (ctx: Ctx, side: number, roof: string, roofDark: string) -> ()

local v, at = Vector3.new, Ctx.At
local Disc, Door, Moss, Roof, Tiers, Window, RoundWindow =
	Strokes.Disc, Strokes.Door, Strokes.Moss, Strokes.Roof, Strokes.Tiers, Strokes.Window, Strokes.RoundWindow

-- Level 1: huts ---------------------------------------------------------------------------------------------------

local function roundHut(ctx: Ctx, side: number)
	if ctx.Rank < 3 then
		ctx:Cylinder("Wall", v(1.9, 1.05, 1.9), at(0, 0.52, 0), "PlasterWarm")
		if ctx.Rank == 1 then
			ctx:Cylinder("Roof", v(2.3, 0.9, 2.3), at(0, 1.4, 0), "Thatch")
			return
		end
		Tiers(ctx, at(0, 1, 0), { 2.6, 1.7, 0.8 }, 0.36, { "Thatch", "ThatchDark" })
		ctx:Block("Door", v(0.56, 0.75, 0.1), at(0, 0.5, -0.95), "Beam")
		return
	end
	ctx:Cylinder("Footing", v(2.25, 0.24, 2.25), at(0, 0.12, 0), "StoneDark")
	ctx:Cylinder("Wall", v(1.9, 0.9, 1.9), at(0, 0.6, 0), "PlasterWarm")
	ctx:In(at(0, 0.98, 0, 0, 0, side * 4), function()
		Tiers(ctx, at(0, 0, 0), { 2.6, 2.05, 1.4, 0.7 }, 0.27, { "Thatch", "ThatchDark" })
		ctx:Ball("Knot", v(0.4, 0.5, 0.4), at(0, 1.15, 0), "Beam")
		Moss(ctx, 0.8, 0.36, at(side * -0.7, 0.5, -0.45, 0, 0, 12))
	end)
	Door(ctx, 0.58, 0.82, at(0, 0.2, -0.94), "Beam")
	RoundWindow(ctx, 0.3, at(side * 0.66, 0.66, -0.72, 0, side * -42), "WoodLight")
	ctx:Cylinder("Butt", v(0.42, 0.5, 0.42), at(side * -0.95, 0.25, -0.75), "Wood")
	ctx:Block("Step", v(0.8, 0.12, 0.4), at(0, 0.06, -1.25), "Stone")
	ctx:Smoke(at(0, 2.2, 0))
end

local function tentHut(ctx: Ctx, side: number)
	if ctx.Rank < 3 then
		if ctx.Rank == 1 then
			Roof(ctx, 2, 1.9, 1.75, at(0, 0, 0.15), "Thatch", "Thatch", 0, 0)
			return
		end
		Roof(ctx, 1.9, 1.9, 1.75, at(0, 0.1, 0.15), "Thatch", "WoodLight", 0.2)
		ctx:Block("Door", v(0.6, 0.9, 0.1), at(0, 0.5, -0.98), "Beam")
		return
	end
	ctx:Block("Footing", v(2.1, 0.16, 2.1), at(0, 0.08, 0.1), "StoneDark")
	ctx:In(at(0, 0.14, 0.15, 0, 0, side * 2), function()
		Roof(ctx, 1.9, 1.9, 1.75, at(0, 0, 0), "Thatch", "WoodLight", 0.12, 0.3)
		ctx:Block("Ridge", v(0.34, 0.24, 2.3), at(0, 1.98, 0), "ThatchDark")
		for _, x in { -1, 1 } do
			ctx:Block("Horn", v(0.14, 0.75, 0.14), at(x * 0.16, 2.05, -1.02, 0, 0, x * -38), "Beam")
		end
	end)
	Door(ctx, 0.6, 0.9, at(0, 0.16, -0.78), "Beam")
	RoundWindow(ctx, 0.28, at(0, 1.3, -0.78), "Beam")
	Moss(ctx, 0.8, 0.6, at(side * 0.98, 0.5, -0.62, 0, 0, side * -60))
	Moss(ctx, 0.6, 0.4, at(side * -1.02, 0.18, -0.75), "Leaf")
	ctx:Ball("Pumpkin", v(0.36, 0.3, 0.36), at(side * 0.85, 0.25, -1), "Pumpkin")
	ctx:Smoke(at(0, 2.2, 0.4))
end

local function crookedHut(ctx: Ctx, side: number)
	if ctx.Rank < 3 then
		Strokes.Far(ctx, v(2, 1, 1.7), at(0, 0, 0.1), "Plaster", "Thatch", 0.95)
		if ctx.Rank == 2 then
			ctx:Block("Chimney", v(0.46, 2, 0.46), at(side * -0.76, 1, 0.55), "Stone")
		end
		return
	end
	ctx:Block("Footing", v(2.3, 0.24, 2), at(0, 0.12, 0.1), "StoneDark")
	ctx:Block("Wall", v(2, 0.8, 1.7), at(0, 0.6, 0.1), "Plaster")
	ctx:In(at(0, 0.95, 0.1, 0, 0, side * 5), function()
		Roof(ctx, 2, 1.8, 0.95, at(0, 0, 0), "Thatch", "Plaster", 0.36, 0.32)
	end)
	ctx:Block("Chimney", v(0.46, 1.7, 0.46), at(side * -0.72, 1.15, 0.55, 0, 0, side * 4), "Stone")
	ctx:Block("Chimney", v(0.58, 0.16, 0.58), at(side * -0.79, 2.02, 0.55, 0, 0, side * 4), "StoneDark")
	Door(ctx, 0.56, 0.86, at(side * -0.42, 0.18, -0.77), "Beam")
	Window(ctx, 0.42, 0.4, at(side * 0.45, 0.68, -0.77), "Beam")
	Moss(ctx, 0.85, 0.6, at(side * 1.05, 1.12, -0.7, 0, 0, side * -36))
	ctx:Cylinder("Log", v(0.34, 0.8, 0.34), at(side * 1.2, 0.2, -0.2, 90), "Wood")
	ctx:Smoke(at(side * -0.79, 2.15, 0.55))
end

-- Level 2: timber houses --------------------------------------------------------------------------------------------

local function jetty(ctx: Ctx, side: number, roof: string)
	if ctx.Rank < 3 then
		Strokes.Far(ctx, v(2.2, 1.78, 2), at(0, 0, 0.05), ctx:Pick(CityStyle.Walls), roof, 0.9)
		if ctx.Rank == 2 then
			ctx:Block("Beam", v(2.35, 0.16, 2.2), at(0, 1.02, 0.02), "Beam")
		end
		return
	end
	local wall = ctx:Pick(CityStyle.Walls)
	ctx:Block("Ground", v(1.95, 1.05, 1.8), at(0, 0.52, 0.15), "Stone")
	ctx:Block("Beam", v(2.4, 0.16, 2.25), at(0, 1.05, 0.05), "Beam")
	ctx:Block("Upper", v(2.2, 0.68, 2.1), at(0, 1.45, 0.05), wall)
	Roof(ctx, 2.2, 2.1, 0.84, at(0, 1.78, 0.05), roof, wall, 0.26)
	for _, x in { -1, 1 } do
		ctx:Block("Post", v(0.16, 0.7, 0.12), at(x * 1.03, 1.45, -1.02), "Beam")
		ctx:Block("Brace", v(0.14, 0.86, 0.1), at(x * 0.7, 1.45, -1.02, 0, 0, x * 38), "Beam")
	end
	Window(ctx, 0.46, 0.46, at(0, 1.48, -1.04), "Beam")
	ctx:Block("Flowers", v(0.72, 0.18, 0.22), at(0, 1.13, -1.15), ctx:Pick(CityStyle.Flowers))
	Door(ctx, 0.6, 0.86, at(side * 0.3, 0.06, -0.8), "Wood")
	ctx:Window(v(0.36, 0.36, 0.12), at(side * -0.5, 0.58, -0.75))
	ctx:Block("Chimney", v(0.4, 1, 0.4), at(side * 0.62, 2.25, 0.55), "StoneDark")
	Moss(ctx, 0.7, 0.5, at(side * -1.05, 0.12, -0.7))
	ctx:Smoke(at(side * 0.62, 2.78, 0.55))
end

local function dormer(ctx: Ctx, side: number, roof: string, roofDark: string)
	if ctx.Rank < 3 then
		Strokes.Far(ctx, v(2.5, 1.2, 1.7), at(0, 0, 0.15), ctx:Pick(CityStyle.Walls), roof, 1.1, true)
		if ctx.Rank == 2 then
			ctx:Block("Chimney", v(0.42, 2.5, 0.5), at(side * 1.28, 1.25, 0.3), "Stone")
		end
		return
	end
	local wall = ctx:Pick(CityStyle.Walls)
	ctx:Block("Footing", v(2.7, 0.3, 1.9), at(0, 0.15, 0.15), "StoneDark")
	ctx:Block("Wall", v(2.5, 0.95, 1.7), at(0, 0.75, 0.15), wall)
	Roof(ctx, 1.7, 2.5, 1.15, at(0, 1.2, 0.15, 0, 90), roof, wall, 0.24)
	-- The dormer over the door
	ctx:Block("Dormer", v(0.86, 1.9, 0.9), at(0, 0.95, -0.42), wall)
	Roof(ctx, 0.86, 0.9, 0.5, at(0, 1.9, -0.42), roofDark, wall, 0.16, 0.18)
	RoundWindow(ctx, 0.4, at(0, 1.72, -0.88), "Beam")
	Door(ctx, 0.56, 0.95, at(0, 0.16, -0.88), "Beam")
	for _, x in { -1, 1 } do
		ctx:Window(v(0.44, 0.44, 0.12), at(x * 0.84, 0.8, -0.72))
	end
	ctx:Block("Chimney", v(0.42, 2.5, 0.5), at(side * 1.3, 1.25, 0.3), "Stone")
	Moss(ctx, 0.8, 0.5, at(side * -0.85, 1.72, -0.5, -52))
	ctx:Smoke(at(side * 1.3, 2.55, 0.3))
end

local function leanTo(ctx: Ctx, side: number, roof: string, roofDark: string)
	if ctx.Rank < 3 then
		Strokes.Far(ctx, v(1.6, 1.7, 1.8), at(side * -0.42, 0, 0.1), ctx:Pick(CityStyle.Walls), roof, 0.95)
		if ctx.Rank == 2 then
			ctx:Block("Shed", v(0.95, 1, 1.5), at(side * 0.84, 0.5, 0.2), roofDark)
		end
		return
	end
	local wall = ctx:Pick(CityStyle.Walls)
	local x = side * -0.42
	ctx:Block("Footing", v(2.7, 0.24, 2), at(0, 0.12, 0.1), "StoneDark")
	ctx:Block("Wall", v(1.6, 1.5, 1.8), at(x, 0.95, 0.1), wall)
	Roof(ctx, 1.6, 1.8, 0.95, at(x, 1.65, 0.1), roof, wall, 0.2)
	ctx:Block("Shed", v(0.9, 0.8, 1.5), at(side * 0.8, 0.6, 0.2), "Wood")
	ctx:Block("Roof", v(1.15, 0.2, 1.8), at(side * 0.84, 1.18, 0.15, 0, 0, side * -26), roofDark)
	for _, y in { 0.98, 1.66 } do
		ctx:Block("Beam", v(1.68, 0.14, 0.1), at(x, y, -0.82), "Beam")
	end
	ctx:Block("Brace", v(0.12, 0.8, 0.09), at(x - 0.52, 1.32, -0.81, 0, 0, 40), "Beam")
	ctx:Block("Brace", v(0.12, 0.8, 0.09), at(x + 0.52, 1.32, -0.81, 0, 0, -40), "Beam")
	RoundWindow(ctx, 0.42, at(x, 1.34, -0.83), "Beam")
	Door(ctx, 0.56, 0.84, at(x, 0.12, -0.84), "BeamDark")
	ctx:Window(v(0.38, 0.32, 0.12), at(side * 0.84, 0.68, -0.54))
	ctx:Block("Chimney", v(0.36, 0.95, 0.36), at(x + side * 0.44, 2.4, 0.6), "Stone")
	ctx:Smoke(at(x + side * 0.44, 2.9, 0.6))
end

-- Level 3: brick guild houses -----------------------------------------------------------------------------------------

local function stepped(ctx: Ctx, side: number, roof: string)
	if ctx.Rank < 3 then
		ctx:Block("Wall", v(2.1, 2.1, 2), at(0, 1.05, 0.15), "Brick")
		if ctx.Rank == 1 then
			Strokes.Tent(ctx, 1.76, 1.8, at(0, 2, 0.2), roof)
			return
		end
		Roof(ctx, 1.9, 1.8, 0.68, at(0, 2.05, 0.3), roof, "Brick", 0.1, 0.1)
		ctx:Block("Step", v(1.2, 0.8, 0.3), at(0, 2.45, -0.8), "Brick")
		ctx:Window(v(1.5, 0.5, 0.1), at(0, 1.56, -0.86))
		return
	end
	ctx:Block("Footing", v(2.4, 0.26, 2.3), at(0, 0.13, 0.15), "StoneDark")
	ctx:Block("Wall", v(2.1, 1.75, 2), at(0, 1.1, 0.15), "Brick")
	ctx:In(at(0, 1.95, 0.3), function()
		for _, x in { -1, 1 } do
			ctx:Wedge("Roof", v(1.8, 0.85, 1.12), at(x * 0.56, 0.42, 0, 0, x * -90), roof)
		end
	end)
	for i, width in { 2.2, 1.55, 0.9 } do
		ctx:Block("Step", v(width, 0.32, 0.34), at(0, 1.98 + (i - 1) * 0.31, -0.8), "Brick")
	end
	ctx:Block("Cap", v(1, 0.1, 0.44), at(0, 2.8, -0.8), "StoneLight")
	ctx:Block("Band", v(2.3, 0.12, 2.12), at(0, 1.1, 0.12), "StoneLight")
	for _, x in { -1, 1 } do
		ctx:Window(v(0.42, 0.56, 0.12), at(x * 0.62, 1.56, -0.86))
	end
	ctx:Window(v(0.42, 0.44, 0.12), at(side * -0.62, 0.68, -0.86))
	RoundWindow(ctx, 0.34, at(0, 2.28, -0.98), "StoneLight")
	Door(ctx, 0.62, 0.95, at(side * 0.4, 0.14, -0.88), "BeamDark")
	ctx:Block("Step", v(0.9, 0.16, 0.5), at(side * 0.4, 0.08, -1.2), "Stone")
	Moss(ctx, 0.5, 1.1, at(side * -1.02, 0.7, -0.75), "LeafDark")
	Disc(ctx, "Sign", 0.44, 0.1, at(side * 1.28, 1.36, -0.95), "Gold")
	ctx:Block("Bracket", v(0.44, 0.08, 0.08), at(side * 1.16, 1.62, -0.92), "IronDark")
	ctx:Block("Chimney", v(0.4, 1, 0.4), at(side * -0.7, 2.45, 0.7), "BrickDark")
	ctx:Smoke(at(side * -0.7, 2.98, 0.7))
end

local function turret(ctx: Ctx, side: number, roof: string, roofDark: string)
	if ctx.Rank < 3 then
		ctx:Block("Wall", v(1.8, 1.9, 1.9), at(side * 0.3, 0.95, 0.25), "Brick")
		if ctx.Rank == 1 then
			Strokes.Tent(ctx, 1.95, 1.86, at(side * 0.3, 1.9, 0.25), roof)
			return
		end
		Roof(ctx, 1.8, 1.9, 0.82, at(side * 0.3, 1.86, 0.25), roof, "Brick", 0.2, 0.18)
		ctx:Cylinder("Tower", v(1.05, 2.15, 1.05), at(side * -0.78, 1.08, -0.6), "BrickDark")
		Strokes.Acorn(ctx, 1.25, 0.78, at(side * -0.78, 2.1, -0.6), roofDark)
		return
	end
	local x = side * 0.3
	ctx:Block("Footing", v(2.5, 0.26, 2.2), at(x * 0.6, 0.13, 0.25), "StoneDark")
	ctx:Block("Wall", v(1.8, 1.65, 1.9), at(x, 1.05, 0.25), "Brick")
	Roof(ctx, 1.8, 1.9, 0.88, at(x, 1.86, 0.25), roof, "Brick", 0.2)
	ctx:Cylinder("Tower", v(1.05, 2.15, 1.05), at(side * -0.78, 1.08, -0.6), "BrickDark")
	ctx:Cylinder("Band", v(1.24, 0.16, 1.24), at(side * -0.78, 2.1, -0.6), "StoneLight")
	Strokes.Acorn(ctx, 1.2, 0.7, at(side * -0.78, 2.15, -0.6), roofDark, "Gold")
	ctx:Block("Band", v(1.9, 0.12, 2), at(x, 1.08, 0.25), "StoneLight")
	ctx:Window(v(0.34, 0.6, 0.14), at(side * -0.78, 1.55, -1.1))
	ctx:Window(v(0.34, 0.5, 0.14), at(side * -0.78, 0.7, -1.1))
	ctx:Window(v(0.34, 0.5, 0.12), at(side * 0.22, 1.48, -0.7))
	ctx:Window(v(0.34, 0.5, 0.12), at(side * 0.78, 1.48, -0.7))
	RoundWindow(ctx, 0.34, at(side * 0.36, 2.15, -0.68), "StoneLight")
	Door(ctx, 0.6, 0.92, at(side * 0.45, 0.14, -0.73), "BeamDark")
	ctx:Block("Step", v(0.9, 0.16, 0.5), at(side * 0.45, 0.08, -1.05), "Stone")
	ctx:Ball("Ivy", v(0.3, 1.5, 1), at(side * 1.2, 0.85, -0.05), "LeafDark")
	ctx:Smoke(at(x + side * 0.4, 2.8, 0.6))
end

local function twins(ctx: Ctx, side: number, roof: string, roofDark: string)
	if ctx.Rank < 3 then
		if ctx.Rank == 1 then
			Strokes.Far(ctx, v(2.4, 1.9, 1.9), at(0, 0, 0.15), "Brick", roof, 0.95)
			return
		end
		ctx:Block("Wall", v(1.35, 2.1, 2), at(side * -0.62, 1.05, 0.15), "Brick")
		Roof(ctx, 1.35, 2, 0.68, at(side * -0.62, 2.1, 0.15), roof, "Brick", 0.14, 0.18)
		ctx:Block("Wall", v(1.2, 1.8, 1.8), at(side * 0.66, 0.9, 0.2), "PlasterWarm")
		ctx:Block("Roof", v(1.4, 0.24, 2), at(side * 0.7, 1.9, 0.2, 0, 0, side * -22), roofDark)
		return
	end
	ctx:Block("Footing", v(2.7, 0.24, 2.2), at(0, 0.12, 0.2), "StoneDark")
	ctx:Block("Wall", v(1.35, 1.95, 2), at(side * -0.62, 1.15, 0.15), "Brick")
	Roof(ctx, 1.35, 2, 0.68, at(side * -0.62, 2.1, 0.15), roof, "Brick", 0.14, 0.18)
	ctx:Block("Wall", v(1.2, 1.4, 1.8), at(side * 0.66, 0.9, 0.2), "PlasterWarm")
	Roof(ctx, 1.2, 1.8, 0.75, at(side * 0.66, 1.58, 0.2), roofDark, "PlasterWarm", 0.14, 0.18)
	ctx:Block("Band", v(1.45, 0.12, 0.2), at(side * -0.62, 1.12, -0.82), "StoneLight")
	ctx:Window(v(0.62, 0.6, 0.12), at(side * -0.62, 1.58, -0.88))
	ctx:Block("Hoist", v(0.12, 0.12, 0.6), at(side * -0.62, 2.4, -1.05), "Beam")
	ctx:Block("Crate", v(0.36, 0.34, 0.36), at(side * -0.62, 2.02, -1.25), "WoodLight")
	ctx:Window(v(0.46, 0.5, 0.12), at(side * 0.66, 1.3, -0.72))
	ctx:Window(v(0.62, 0.42, 0.12), at(side * 0.66, 0.6, -0.72))
	Door(ctx, 0.6, 0.92, at(side * -0.62, 0.12, -0.88), "BeamDark")
	ctx:Block("Chimney", v(0.36, 1.1, 0.36), at(side * 0.98, 2.2, 0.6), "BrickDark")
	ctx:Block("Step", v(0.9, 0.14, 0.4), at(side * -0.62, 0.07, -1.05), "Stone")
	ctx:Smoke(at(side * 0.98, 2.8, 0.6))
end

-- Level 4: townhouses -------------------------------------------------------------------------------------------------

local function domed(ctx: Ctx, side: number, roof: string, roofDark: string)
	local wall = ctx:Pick({ "PlasterRose", "Plaster", "PlasterMint" })
	if ctx.Rank < 3 then
		ctx:Block("Wall", v(2.5, 1.75, 2.1), at(0, 0.87, 0.2), wall)
		Strokes.Acorn(
			ctx,
			if ctx.Rank == 1 then 1.9 else 1.25,
			1.1,
			at(0, 1.75, if ctx.Rank == 1 then 0.2 else 0),
			roof
		)
		if ctx.Rank == 2 then
			ctx:Block("Roof", v(2.6, 0.42, 1.9), at(0, 1.95, 0.25), roofDark)
			ctx:Block("Bay", v(1, 1.95, 0.6), at(0, 0.98, -0.95), "Marble")
			ctx:Window(v(0.5, 1.2, 0.1), at(0, 1.1, -1.26))
		end
		return
	end
	ctx:Block("Terrace", v(2.9, 0.2, 2.8), at(0, 0.1, 0), "Marble")
	ctx:Block("Wall", v(2.5, 1.5, 1.9), at(0, 0.95, 0.3), wall)
	ctx:Block("Cornice", v(2.72, 0.16, 2.1), at(0, 1.72, 0.3), "Marble")
	ctx:Block("Roof", v(2.3, 0.42, 1.7), at(0, 1.98, 0.3), roofDark)
	ctx:Block("Bay", v(1, 1.95, 0.6), at(0, 1.1, -0.72), "Marble")
	ctx:Cylinder("Drum", v(1.15, 0.24, 1.15), at(0, 2.15, -0.3), "Marble")
	Strokes.Acorn(ctx, 1.15, 0.62, at(0, 2.2, -0.3), roof, "Gold")
	Door(ctx, 0.52, 0.86, at(0, 0.2, -1.03), roofDark)
	RoundWindow(ctx, 0.42, at(0, 1.56, -1.03), "Gold")
	for _, x in { -1, 1 } do
		ctx:Window(v(0.38, 0.92, 0.12), at(x * 0.86, 1.05, -0.66))
		ctx:Block("Chimney", v(0.28, 0.6, 0.28), at(x * 0.95, 2.35, 0.7), "Marble")
		ctx:Ball("Hedge", v(0.52, 0.52, 0.52), at(x * 1.08, 0.42, -1), "Leaf")
	end
	ctx:Block("Step", v(0.8, 0.12, 0.2), at(0, 0.06, -1.42), "Stone")
	ctx:Smoke(at(side * 0.95, 2.7, 0.7))
end

local function vaulted(ctx: Ctx, side: number, roof: string, roofDark: string)
	local wall = ctx:Pick({ "Plaster", "PlasterRose", "Marble" })
	if ctx.Rank < 3 then
		if ctx.Rank == 1 then
			ctx:Block("Wall", v(2.7, 1.5, 2.1), at(0, 0.75, 0.2), wall)
		else
			ctx:Block("Wall", v(1.7, 1.9, 2.1), at(0, 0.95, 0.2), wall)
			ctx:Block("Wing", v(2.8, 1.4, 1.6), at(0, 0.7, 0.3), "PlasterRose")
			ctx:Block("Roof", v(2.86, 0.18, 1.75), at(0, 1.45, 0.3), roofDark)
			Disc(ctx, "Window", 0.8, 0.1, at(0, 2, -1.02), "Window"):SetAttribute("Window", true)
		end
		Disc(ctx, "Roof", 1.9, 2.3, at(0, 1.92, 0.2), roof)
		return
	end
	ctx:Block("Terrace", v(2.9, 0.2, 2.8), at(0, 0.1, 0), "StoneLight")
	ctx:Block("Wall", v(1.7, 1.75, 2.1), at(0, 1.05, 0.2), wall)
	Disc(ctx, "Roof", 1.9, 2.16, at(0, 1.92, 0.25), roof)
	Disc(ctx, "Pediment", 1.55, 0.2, at(0, 1.92, -0.95), wall)
	Disc(ctx, "Rosette", 0.86, 0.16, at(0, 2.12, -1.02), "Gold")
	Disc(ctx, "Window", 0.66, 0.2, at(0, 2.12, -1.04), "Window"):SetAttribute("Window", true)
	for _, x in { -1, 1 } do
		ctx:Block("Wing", v(0.62, 1.15, 1.6), at(x * 1.06, 0.75, 0.3), wall)
		ctx:Block("Roof", v(0.7, 0.18, 1.75), at(x * 1.07, 1.4, 0.3), roofDark)
		ctx:Window(v(0.3, 0.62, 0.12), at(x * 1.06, 0.82, -0.52))
		ctx:Cylinder("Column", v(0.2, 1.12, 0.2), at(x * 0.6, 0.76, -1.08), "Marble")
		ctx:Ball("Hedge", v(0.44, 0.6, 0.44), at(x * 1.1, 0.42, -0.95), "Leaf")
	end
	ctx:Block("Balcony", v(1.6, 0.16, 0.6), at(0, 1.38, -1.02), "Marble")
	Door(ctx, 0.56, 0.92, at(0, 0.2, -0.88), roofDark)
	ctx:Ball("Knob", v(0.24, 0.24, 0.24), at(0, 2.88, -0.85), "Gold")
	ctx:Smoke(at(side * 1.06, 1.55, 0.8))
end

local function towered(ctx: Ctx, side: number, roof: string, roofDark: string)
	local wall = ctx:Pick({ "PlasterRose", "PlasterMint", "PlasterWarm" })
	if ctx.Rank < 3 then
		if ctx.Rank == 1 then
			Strokes.Far(ctx, v(2.5, 1.7, 1.8), at(0, 0, 0.2), wall, roof, 0.8, true)
			return
		end
		ctx:Block("Wall", v(1.9, 1.75, 1.8), at(side * 0.38, 0.87, 0.35), wall)
		Roof(ctx, 1.7, 1.75, 0.72, at(side * 0.42, 1.72, 0.35, 0, 90), roof, wall, 0.16, 0.2)
		ctx:Cylinder("Tower", v(1.05, 2.2, 1.05), at(side * -0.85, 1.1, -0.5), "Marble")
		Strokes.Acorn(ctx, 1.1, 0.75, at(side * -0.85, 2.18, -0.5), roofDark)
		return
	end
	local tower = side * -0.85
	ctx:Block("Terrace", v(2.9, 0.2, 2.8), at(0, 0.1, 0), "Marble")
	ctx:Block("Wall", v(1.9, 1.5, 1.8), at(side * 0.38, 0.95, 0.35), wall)
	ctx:Block("Cornice", v(2.1, 0.14, 2), at(side * 0.38, 1.7, 0.35), "Marble")
	Roof(ctx, 1.7, 1.75, 0.72, at(side * 0.42, 1.72, 0.35, 0, 90), roof, wall, 0.16, 0.2)
	ctx:Cylinder("Tower", v(1.05, 2.05, 1.05), at(tower, 1.12, -0.5), "Marble")
	ctx:Cylinder("Cornice", v(1.22, 0.14, 1.22), at(tower, 2.14, -0.5), "Gold")
	Strokes.Acorn(ctx, 1.1, 0.62, at(tower, 2.18, -0.5), roofDark, "Gold")
	ctx:Window(v(0.36, 0.7, 0.16), at(tower, 1.55, -0.98))
	ctx:Window(v(0.36, 0.56, 0.16), at(tower, 0.65, -0.98))
	ctx:Block("Balcony", v(1.2, 0.3, 0.42), at(side * 0.5, 1.12, -0.7), "Marble")
	ctx:Window(v(0.62, 0.46, 0.12), at(side * 0.5, 1.42, -0.56))
	Door(ctx, 0.52, 0.8, at(side * 0.5, 0.2, -0.58), roofDark)
	ctx:Ball("Hedge", v(0.5, 0.5, 0.5), at(side * 1.12, 0.42, -0.85), "Leaf")
	ctx:Ball("Blossom", v(0.8, 0.24, 0.3), at(side * 0.5, 1.3, -0.8), ctx:Pick(CityStyle.Flowers))
	ctx:Block("Step", v(0.8, 0.12, 0.2), at(side * 0.5, 0.06, -1.42), "Stone")
	ctx:Smoke(at(side * 0.9, 2.5, 0.5))
end

-- In the rock: fronts that fill the height of a cave ---------------------------------------------------------------------

-- Two posts and a lintel that hold the ceiling
local function props(ctx: Ctx, post: string, lintel: string, thick: number)
	for _, x in { -1, 1 } do
		ctx:Block("Post", v(thick, 2.76, thick), at(x * (1.48 - thick / 2), 1.38, -0.55), post)
	end
	ctx:Block("Lintel", v(3, 0.26, thick + 0.12), at(0, 2.86, -0.55), lintel)
end

-- What a front in the rock looks like from further away
local function farFront(ctx: Ctx, wall: string, high: number, awning: string, trim: string)
	ctx:Block("Wall", v(2.6, high, 1.9), at(0, high / 2, 0.5), wall)
	if ctx.Rank == 1 then
		ctx:Block("Awning", v(2.8, 0.4, 2.2), at(0, high + 0.1, 0.35), awning)
		return
	end
	Strokes.Awning(ctx, 2.9, 0.75, 0.5, at(0, high + 0.12, -0.35), awning)
	ctx:Window(v(1.5, 0.5, 0.1), at(0, high * 0.68, -0.48))
	ctx:Block("Door", v(0.6, 0.85, 0.12), at(0, 0.42, -0.48), trim)
end

-- The same for the houses of courtiers: a dome under the ceiling and a rose window
local function farPalace(ctx: Ctx, wall: string, roof: string, roofDark: string)
	ctx:Block("Wall", v(2.7, 2.1, 1.7), at(0, 1.05, 0.5), wall)
	ctx:Ball("Roof", v(2.5, 1.7, 1.6), at(0, 2.12, 0.55), roof)
	if ctx.Rank == 1 then
		return
	end
	ctx:Block("Cornice", v(2.95, 0.24, 2), at(0, 2.12, 0.4), "Marble")
	Disc(ctx, "Window", 0.8, 0.12, at(0, 1.55, -0.36), "Window"):SetAttribute("Window", true)
	ctx:Block("Door", v(0.66, 0.95, 0.12), at(0, 0.48, -0.38), roofDark)
end

-- The end of a huge old barrel
local function barrelHome(ctx: Ctx, side: number)
	Disc(ctx, "Barrel", 2.5, 1.9, at(0, 1.27, 0.5), "Wood")
	if ctx.Rank == 1 then
		return
	end
	Disc(ctx, "Hoop", 2.62, 0.22, at(0, 1.31, -0.32), "Beam")
	Disc(ctx, "Front", 2.2, 0.2, at(0, 1.27, -0.46), "WoodLight")
	Door(ctx, 0.74, 1.05, at(0, 0.2, -0.58), "BeamDark")
	if ctx.Rank == 2 then
		return
	end
	RoundWindow(ctx, 0.4, at(side * 0.66, 1.5, -0.56), "Beam")
	RoundWindow(ctx, 0.26, at(side * -0.62, 1.42, -0.56), "Beam")
	Strokes.Awning(ctx, 1.05, 0.5, 0.26, at(0, 1.62, -0.5), "Thatch")
	ctx:Block("Step", v(0.9, 0.18, 0.5), at(0, 0.09, -0.85), "Stone")
	ctx:Block("Pipe", v(0.22, 0.6, 0.22), at(side * 0.75, 2.6, 0.1), "IronDark")
	ctx:Cylinder("Stem", v(0.14, 0.4, 0.14), at(side * -1.12, 0.2, -0.85), "MushroomStem")
	ctx:Ball("Cap", v(0.52, 0.36, 0.52), at(side * -1.12, 0.45, -0.85), "GlowTeal")
	Moss(ctx, 0.9, 0.44, at(side * -0.6, 2.4, 0, 0, 0, side * 28))
	ctx:Smoke(at(side * 0.75, 2.92, 0.1))
end

-- A hollow mushroom
local function capHome(ctx: Ctx, side: number)
	ctx:Cylinder("Stem", v(1.7, 1.5, 1.7), at(0, 0.75, 0.3), "MushroomStem")
	ctx:Ball("Cap", v(2.9, 1.9, 2.4), at(0, 1.72, 0.3), "Mushroom")
	if ctx.Rank == 1 then
		return
	end
	Door(ctx, 0.62, 0.92, at(0, 0.04, -0.54), "Beam")
	if ctx.Rank == 2 then
		return
	end
	ctx:Cylinder("Gills", v(2.3, 0.16, 1.9), at(0, 1.16, 0.3), "Sand")
	for _, spot in { { -0.72, 2.12, 0.42 }, { 0.12, 2.36, 0.56 }, { 0.86, 1.96, 0.36 } } do
		ctx:Ball("Spot", v(spot[3], spot[3] * 0.8, 0.2), at(spot[1] * side, spot[2], -0.64, 28), "White")
	end
	RoundWindow(ctx, 0.44, at(0, 1.68, -0.92), "Beam")
	ctx:Block("Step", v(0.8, 0.12, 0.4), at(0, 0.06, -0.85), "Stone")
	ctx:Cylinder("Stem", v(0.16, 0.5, 0.16), at(side * 1.1, 0.25, -0.8), "MushroomStem")
	ctx:Ball("Cap", v(0.6, 0.42, 0.6), at(side * 1.1, 0.55, -0.8), "Mushroom")
	Moss(ctx, 0.7, 0.4, at(side * -0.95, 0.15, -0.5))
	ctx:Smoke(at(0, 2.7, 0.3))
end

-- Planks and a patched awning
local function nook(ctx: Ctx, side: number)
	if ctx.Rank < 3 then
		farFront(ctx, "WoodLight", 1.7, "Thatch", "Beam")
		return
	end
	ctx:Block("Wall", v(2.3, 1.75, 1.8), at(0, 0.87, 0.55), "PlasterWarm")
	for _, x in { -1, 1 } do
		ctx:Block("Post", v(0.24, 2.4, 0.24), at(x * 1.24, 1.2, -0.45, 0, 0, x * 4), "Bark")
	end
	ctx:Block("Lintel", v(3, 0.3, 0.34), at(0, 2.42, -0.45, 0, 0, side * 3), "Bark")
	for i = 1, 4 do
		local x = (i - 2.5) * 0.62
		Strokes.Awning(ctx, 0.62, 0.8, 0.45, at(x, 2.28, -0.3), if i % 2 == 0 then "Straw" else "Coral")
	end
	Door(ctx, 0.66, 1.1, at(side * -0.4, 0.04, -0.4), "Beam")
	RoundWindow(ctx, 0.46, at(side * 0.52, 0.95, -0.38), "WoodLight")
	ctx:Block("String", v(0.05, 0.4, 0.05), at(side * 1.3, 2.05, -0.75), "BeamDark")
	ctx:Ball("Lantern", v(0.3, 0.36, 0.3), at(side * 1.3, 1.75, -0.75), "Glow")
	Moss(ctx, 0.9, 0.34, at(side * -0.7, 2.54, -0.45))
	ctx:Ball("Sack", v(0.5, 0.5, 0.46), at(side * 0.75, 0.24, -0.75), "Sand")
end

local function galleried(ctx: Ctx, side: number, roof: string, roofDark: string)
	local wall = ctx:Pick(CityStyle.Walls)
	if ctx.Rank < 3 then
		farFront(ctx, wall, 2.3, roof, "Beam")
		return
	end
	props(ctx, "Beam", "Beam", 0.24)
	ctx:Block("Wall", v(2.5, 2.45, 1.8), at(0, 1.22, 0.55), wall)
	Strokes.Awning(ctx, 2.9, 0.7, 0.5, at(0, 2.7, -0.4), roof)
	Strokes.Awning(ctx, 1.1, 0.5, 0.3, at(side * -0.6, 1.22, -0.35), roofDark)
	ctx:Block("Beam", v(2.5, 0.14, 0.1), at(0, 1.32, -0.38), "Beam")
	for _, x in { -1, 1 } do
		ctx:Block("Brace", v(0.13, 0.95, 0.1), at(x * 0.82, 1.82, -0.38, 0, 0, x * 34), "Beam")
	end
	Window(ctx, 0.6, 0.5, at(0, 1.85, -0.38), "Beam")
	ctx:Block("Flowers", v(0.86, 0.2, 0.26), at(0, 1.48, -0.5), ctx:Pick(CityStyle.Flowers))
	Door(ctx, 0.64, 0.98, at(side * -0.6, 0.04, -0.4), "Wood")
	Window(ctx, 0.56, 0.42, at(side * 0.52, 0.76, -0.38), "Beam")
	ctx:Ball("Lantern", v(0.24, 0.3, 0.24), at(side * 1.15, 1.7, -0.85), "Glow")
	Moss(ctx, 0.7, 0.4, at(side * 1, 0.14, -0.6))
end

-- A room on top of a room, with a ladder
local function stacked(ctx: Ctx, side: number, roof: string)
	local wall = ctx:Pick(CityStyle.Walls)
	if ctx.Rank < 3 then
		farFront(ctx, wall, 2.2, roof, "Wood")
		return
	end
	ctx:Block("Lower", v(2.7, 1.2, 2.1), at(0, 0.6, 0.4), "Stone")
	ctx:Block("Floor", v(2.9, 0.16, 2.3), at(0, 1.26, 0.3), "Beam")
	ctx:Block("Upper", v(1.6, 1.1, 1.6), at(side * -0.55, 1.88, 0.6), wall)
	Strokes.Awning(ctx, 1.85, 1, 0.4, at(side * -0.55, 2.86, 0.1), roof)
	for _, x in { -1, 1 } do
		ctx:Block("Beam", v(0.14, 1.1, 0.1), at(side * -0.55 + x * 0.72, 1.88, -0.22), "Beam")
	end
	RoundWindow(ctx, 0.52, at(side * -0.55, 1.95, -0.22), "Beam")
	Door(ctx, 0.62, 0.95, at(side * -0.55, 0.04, -0.68), "Beam")
	ctx:Window(v(0.44, 0.4, 0.1), at(side * 0.1, 0.72, -0.66))
	for _, x in { -1, 1 } do
		ctx:Block("Ladder", v(0.09, 1.7, 0.09), at(side * 0.88 + x * 0.2, 0.82, -0.98, 14), "WoodLight")
	end
	ctx:Block("Rungs", v(0.4, 0.09, 0.09), at(side * 0.88, 0.55, -1.05), "WoodLight")
	ctx:Block("Rungs", v(0.4, 0.09, 0.09), at(side * 0.88, 0.95, -0.95), "WoodLight")
	ctx:Block("Line", v(0.9, 0.05, 0.05), at(side * 0.8, 2.25, -0.4, 0, 0, side * 5), "Beam")
	ctx:Block("Shirt", v(0.36, 0.42, 0.06), at(side * 0.6, 2.02, -0.4), "Blue")
	ctx:Block("Shirt", v(0.3, 0.36, 0.06), at(side * 1.02, 2.06, -0.4), "Red")
end

local function arcade(ctx: Ctx, side: number, roof: string, roofDark: string)
	if ctx.Rank < 3 then
		farFront(ctx, "Brick", 2.5, roof, "StoneLight")
		return
	end
	ctx:Block("Wall", v(2.7, 2.7, 1.8), at(0, 1.35, 0.55), "Brick")
	for _, x in { -1, 1 } do
		ctx:Block("Pilaster", v(0.34, 2.7, 0.34), at(x * 1.28, 1.35, -0.42), "BrickDark")
		ctx:Window(v(0.4, 0.66, 0.1), at(x * 0.76, 1.92, -0.38))
		ctx:Window(v(0.34, 0.5, 0.1), at(x * 0.86, 0.78, -0.38))
	end
	ctx:Block("Cornice", v(3, 0.26, 2.1), at(0, 2.8, 0.35), "StoneLight")
	ctx:Block("Band", v(2.3, 0.12, 0.16), at(0, 1.42, -0.38), "StoneLight")
	Door(ctx, 0.94, 1.24, at(0, 0, -0.4), "StoneLight")
	Door(ctx, 0.66, 1.06, at(0, 0, -0.46), "BeamDark")
	Strokes.Awning(ctx, 1.2, 0.5, 0.2, at(0, 1.5, -0.4), roof)
	Disc(ctx, "Sign", 0.6, 0.16, at(0, 2.02, -0.42), "Gold")
	ctx:Block("Banner", v(0.3, 0.9, 0.06), at(side * -1.28, 1.9, -0.64), roofDark)
	ctx:Ball("Lantern", v(0.26, 0.32, 0.26), at(side * 1.28, 1.5, -0.72), "Glow")
	Moss(ctx, 0.5, 1.2, at(side * 1.25, 0.5, -0.5), "LeafDark")
end

local function bowed(ctx: Ctx, side: number, roof: string, roofDark: string)
	local x = side * -0.7
	if ctx.Rank < 3 then
		farFront(ctx, "Brick", 2.3, roof, "BeamDark")
		return
	end
	ctx:Block("Wall", v(2.7, 2.2, 1.8), at(0, 1.1, 0.55), "Brick")
	Strokes.Awning(ctx, 2.9, 0.95, 0.5, at(0, 2.76, 0.2), roof)
	ctx:Cylinder("Tower", v(1.3, 2.3, 1.3), at(x, 1.15, -0.3), "BrickDark")
	ctx:Cylinder("Band", v(1.46, 0.14, 1.46), at(x, 1.2, -0.3), "StoneLight")
	ctx:Cylinder("Band", v(1.46, 0.14, 1.46), at(x, 2.24, -0.3), "StoneLight")
	Strokes.Acorn(ctx, 1.4, 0.56, at(x, 2.3, -0.3), roofDark, "Gold")
	for _, y in { 0.7, 1.72 } do
		ctx:Window(v(0.5, 0.6, 0.14), at(x, y, -0.9))
	end
	Door(ctx, 0.86, 1.16, at(side * 0.62, 0, -0.4), "StoneLight")
	Door(ctx, 0.6, 1, at(side * 0.62, 0, -0.46), "BeamDark")
	Window(ctx, 0.6, 0.5, at(side * 0.62, 1.7, -0.36), "StoneLight")
	ctx:Block("Step", v(0.95, 0.12, 0.45), at(side * 0.62, 0.06, -0.72), "Stone")
	ctx:Ball("Lantern", v(0.24, 0.3, 0.24), at(side * 1.2, 1.25, -0.55), "Glow")
	Moss(ctx, 0.6, 0.36, at(x - side * 0.48, 0.14, -0.75))
end

local function colonnade(ctx: Ctx, side: number, roof: string, roofDark: string)
	local wall = ctx:Pick({ "PlasterRose", "Plaster", "PlasterMint" })
	if ctx.Rank < 3 then
		farPalace(ctx, wall, roof, roofDark)
		return
	end
	ctx:Block("Wall", v(2.8, 2.5, 1.7), at(0, 1.25, 0.6), wall)
	ctx:Block("Cornice", v(3, 0.24, 2.1), at(0, 2.5, 0.4), "Marble")
	ctx:Block("Roof", v(2.6, 0.36, 1.5), at(0, 2.8, 0.6), roof)
	for _, x in { -1.3, -0.62, 0.62, 1.3 } do
		ctx:Cylinder("Column", v(0.24, 2.4, 0.24), at(x, 1.2, -0.52), "Marble")
	end
	Disc(ctx, "Rosette", 0.96, 0.14, at(0, 1.88, -0.3), "Gold")
	Disc(ctx, "Window", 0.76, 0.2, at(0, 1.88, -0.32), "Window"):SetAttribute("Window", true)
	Door(ctx, 0.76, 1.16, at(0, 0.12, -0.32), roofDark)
	for _, x in { -1, 1 } do
		ctx:Window(v(0.36, 1.5, 0.12), at(x * 0.96, 1.4, -0.28))
		ctx:Ball("Hedge", v(0.46, 0.56, 0.46), at(x * 0.96, 0.34, -0.8), "Leaf")
	end
	ctx:Block("Step", v(2.9, 0.12, 0.9), at(0, 0.06, -0.6), "Marble")
	ctx:Ball("Crest", v(0.34, 0.34, 0.2), at(0, 2.52, -0.72), "Gold")
	ctx:Ball("Light", v(0.22, 0.28, 0.22), at(side * 0.46, 1.02, -0.72), "Glow")
end

local function grotto(ctx: Ctx, side: number, roof: string, roofDark: string)
	local wall = ctx:Pick({ "Plaster", "PlasterRose" })
	if ctx.Rank < 3 then
		farPalace(ctx, wall, roof, roofDark)
		return
	end
	ctx:Block("Wall", v(1.9, 2, 1.8), at(0, 1, 0.5), wall)
	ctx:Ball("Roof", v(2, 1.7, 1.6), at(0, 2.08, 0.5), roof)
	ctx:Cylinder("Cornice", v(2.06, 0.18, 1.8), at(0, 2.02, 0.45), "Marble")
	for _, x in { -1, 1 } do
		ctx:Cylinder("Tower", v(0.86, 1.95, 0.86), at(x * 1.04, 0.97, -0.05), "Marble")
		Strokes.Acorn(ctx, 0.9, 0.62, at(x * 1.04, 1.95, -0.05), roofDark, "Gold")
		ctx:Window(v(0.32, 0.9, 0.12), at(x * 1.04, 1.1, -0.45))
	end
	Door(ctx, 0.66, 1, at(0, 0.12, -0.44), roofDark)
	ctx:Block("Balcony", v(1.2, 0.26, 0.42), at(0, 1.32, -0.6), "Marble")
	ctx:Window(v(0.7, 0.52, 0.12), at(0, 1.66, -0.42))
	ctx:Ball("Blossom", v(0.95, 0.26, 0.34), at(0, 1.48, -0.7), ctx:Pick(CityStyle.Flowers))
	ctx:Block("Step", v(1.2, 0.12, 0.6), at(0, 0.06, -0.75), "Marble")
	for _, x in { -1, 1 } do
		ctx:Ball("Hedge", v(0.44, 0.5, 0.44), at(x * 0.86, 0.25, -0.75), "Leaf")
	end
	ctx:Smoke(at(side * 1.04, 2.5, 0.5))
end

local FREE: { { Draw } } = {
	{ roundHut, tentHut, crookedHut },
	{ jetty, dormer, leanTo },
	{ stepped, turret, twins },
	{ domed, vaulted, towered },
}

local INSIDE: { { Draw } } = {
	{ barrelHome, capHome, nook },
	{ galleried, stacked, jetty },
	{ arcade, bowed, twins },
	{ colonnade, grotto, vaulted },
}

return table.freeze({
	House = function(ctx: Ctx)
		local kind = ctx.Random:NextInteger(1, 3)
		local side = ctx:Pick({ -1, 1 })
		local roof = ctx:Pick(CityStyle.Roofs)
		local shapes = if ctx.Cave then INSIDE else FREE
		shapes[math.clamp(ctx.Level, 1, 4)][kind](ctx, side, roof[1], roof[2])
	end,
})
