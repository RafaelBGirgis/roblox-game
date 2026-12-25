--!strict
-- The Keep in six levels and the six wonders, see Ctx for how to draw. Full: up to 45 parts each, the Keep at levels 5 and
-- 6 up to 54.
local Ctx = require(script.Parent.Ctx)
local Trim = require(script.Parent.Trim)

type C = Ctx.Ctx
local at, v = Ctx.At, Vector3.new

local Kingdom: { [string]: (ctx: C) -> () } = {}

-- The Keep --------------------------------------------------------------------------------------------------------

type Tower = { X: number, Z: number, Wide: number, High: number, Flag: string? }
type Plan = {
	Core: { Wide: number, Deep: number, High: number, Z: number },
	Towers: { Tower },
	Hall: boolean,
	Gate: boolean,
	Drum: boolean,
	Roof: string,
	DrumHigh: number?, -- of the round tower on the core; 1.2 unless given
	Turrets: boolean?, -- little round towers on the front corners of the core
	Crown: boolean?, -- a second, narrower round tower on the first, and gold
}

-- Every level keeps what the one before had: the old tower house stays in the middle of the royal castle
local PLANS: { Plan } = {
	{
		Core = { Wide = 2.7, Deep = 2.5, High = 3, Z = 0.2 },
		Towers = {},
		Hall = false,
		Gate = false,
		Drum = false,
		Roof = "RoofRed",
	},
	{
		Core = { Wide = 2.7, Deep = 2.5, High = 3.2, Z = 0.5 },
		Towers = { { X = 1.85, Z = -0.5, Wide = 1.4, High = 3.5, Flag = "Yellow" } },
		Hall = true,
		Gate = false,
		Drum = false,
		Roof = "RoofRed",
	},
	{
		Core = { Wide = 2.7, Deep = 2.5, High = 3.5, Z = 1 },
		Towers = {
			{ X = 2.3, Z = -1.6, Wide = 1.4, High = 3.1, Flag = "Yellow" },
			{ X = -2.3, Z = -1.6, Wide = 1.4, High = 2.4, Flag = nil },
			{ X = 2.1, Z = 1.7, Wide = 1.3, High = 4.2, Flag = nil },
		},
		Hall = true,
		Gate = true,
		Drum = false,
		Roof = "RoofRed",
	},
	{
		Core = { Wide = 3, Deep = 2.6, High = 3.3, Z = 0.9 },
		Towers = {
			{ X = 2.4, Z = -1.9, Wide = 1.4, High = 3, Flag = "Yellow" },
			{ X = -2.4, Z = -1.9, Wide = 1.4, High = 3, Flag = "Yellow" },
			{ X = 2.35, Z = 1.8, Wide = 1.4, High = 4.4, Flag = "Red" },
			{ X = -2.35, Z = 1.8, Wide = 1.4, High = 3.9, Flag = nil },
		},
		Hall = false,
		Gate = true,
		Drum = true,
		Roof = "RoofBlue",
	},
	-- The great castle: everything higher, corner turrets on the core, a flag on every tower
	{
		Core = { Wide = 3, Deep = 2.6, High = 3.9, Z = 0.9 },
		Towers = {
			{ X = 2.4, Z = -1.9, Wide = 1.4, High = 3.3, Flag = "Yellow" },
			{ X = -2.4, Z = -1.9, Wide = 1.4, High = 3.3, Flag = "Yellow" },
			{ X = 2.35, Z = 1.8, Wide = 1.4, High = 5.2, Flag = "Red" },
			{ X = -2.35, Z = 1.8, Wide = 1.4, High = 4.6, Flag = "Red" },
		},
		Hall = false,
		Gate = true,
		Drum = true,
		Roof = "RoofBlue",
		DrumHigh = 1.8,
		Turrets = true,
	},
	-- The royal castle: a tower on the tower, crowned with gold
	{
		Core = { Wide = 3, Deep = 2.6, High = 4.3, Z = 0.9 },
		Towers = {
			{ X = 2.4, Z = -1.9, Wide = 1.4, High = 3.6, Flag = "Yellow" },
			{ X = -2.4, Z = -1.9, Wide = 1.4, High = 3.6, Flag = "Yellow" },
			{ X = 2.35, Z = 1.8, Wide = 1.4, High = 5.8, Flag = "Red" },
			{ X = -2.35, Z = 1.8, Wide = 1.4, High = 5.2, Flag = "Red" },
		},
		Hall = false,
		Gate = true,
		Drum = true,
		Roof = "RoofBlue",
		DrumHigh = 1.4,
		Turrets = true,
		Crown = true,
	},
}

-- In a cave the same castle is pressed flat against the rock behind it
local function flat(z: number): number
	return if z < -1 then -0.42 elseif z > 1.4 then 0.45 else z * 0.2
end

function Kingdom.Keep(ctx)
	local level = math.clamp(ctx.Level, 1, #PLANS)
	local plan = PLANS[level]
	local grown = level - 4 -- how far beyond the old royal castle
	local cave = ctx.Cave
	local core = plan.Core
	local deep = if cave then 1.55 else core.Deep
	local z = if cave then 0.33 else core.Z
	local high = core.High
	local front = z - deep / 2
	local roof, dark = plan.Roof, plan.Roof .. "Dark"

	if ctx.Rank == 1 then
		if grown > 0 then
			local walls = 2.8 + grown * 0.4
			ctx:Block("Walls", v(6.2, walls, if cave then 2.4 else 5.2), at(0, walls / 2, 0.1), "Stone")
			ctx:Ball(
				"Roof",
				v(2.7 + grown * 0.1, 6 + grown * 0.5, 2.7 + grown * 0.1),
				at(0, 3.9 + grown * 0.75, z),
				roof
			)
		elseif plan.Drum then
			ctx:Block("Walls", v(6.2, 2.8, if cave then 2.4 else 5.2), at(0, 1.4, 0.1), "Stone")
			ctx:Ball("Roof", if cave then v(2.7, 6, 2.2) else v(2.7, 6, 2.7), at(0, 3.9, z), roof)
		else
			local wide = 2 + level
			local thick = if cave then 2.1 else 1.8 + level * 0.8
			local middle = if cave then 0.2 else 0.3
			ctx:Block("Walls", v(wide, high + 0.4, thick), at(0, high / 2 + 0.2, middle), "Stone")
			ctx:Peak(wide * 0.98, thick - 0.04, at(0, high + 0.3, middle), roof)
		end
		return
	end

	if ctx.Rank == 2 then
		ctx:Block("Core", v(core.Wide, high + 0.6, deep), at(0, high / 2 + 0.3, z), "Stone")
		if grown > 0 then
			ctx:Ball("Roof", v(2.7, 4 + grown * 0.5, 2.7), at(0, high + 1.6 + grown * 0.3, z), roof)
		elseif plan.Drum then
			ctx:Ball("Roof", if cave then v(2.7, 4, 2.2) else v(2.7, 4, 2.7), at(0, 4.9, z), roof)
		else
			ctx:Peak(3, deep - 0.04, at(0, high + 0.5, z), roof)
		end
		if level >= 3 then
			local wall = if cave then -0.5 else -1.9
			local gate = if grown > 0 then 1.9 + grown * 0.3 else 1.9
			ctx:Block("Gate", v(5.8, gate, 0.9), at(0, gate / 2, wall), "StoneLight")
			for _, side in { -1, 1 } do
				ctx:Ball(
					"Roof",
					v(1.6, 3.4, 1.6),
					at(side * 2.35, if grown > 0 then 2.5 + grown * 0.3 else 2.5, if cave then -0.5 else wall + 0.2),
					roof
				)
			end
		elseif level == 2 then
			ctx:Cylinder("Tower", v(1.4, 3.6, 1.4), at(1.85, 1.8, if cave then -0.4 else -0.5), "StoneLight")
			ctx:Ball("Roof", v(1.8, 2.3, 1.8), at(1.85, 3.6, if cave then -0.4 else -0.5), dark)
		else
			ctx:Block("Steps", v(1.4, 0.7, 0.9), at(0, 0.35, front - 0.35), "StoneDark")
		end
		return
	end

	-- The rock it grew from
	if cave then
		ctx:Block("Rock", v(6.8, 0.3, 2.8), at(0, 0.15, 0), "StoneDark")
	else
		ctx:Cylinder(
			"Rock",
			v(if level == 1 then 5 else 6.9, 0.3, if level == 1 then 5 else 6.9),
			at(0, 0.15, 0),
			"StoneDark"
		)
		if level >= 3 then
			ctx:Cylinder("Yard", v(6.2, 0.06, 6.2), at(0, 0.31, 0), "Grass")
		end
	end
	ctx:Block("Core", v(core.Wide, high, deep), at(0, 0.3 + high / 2, z), "Stone")
	local top = 0.3 + high
	if level < 4 then
		Trim.Door(ctx, 0.9, 1.4, at(0, 0.3, front - 0.05), "BeamDark")
	end

	if plan.Drum then
		-- Battlements, and a crowned round tower on top of the old one
		ctx:Block("Coping", v(core.Wide + 0.3, 0.28, deep + 0.3), at(0, top, z), "StoneLight")
		for _, x in if plan.Turrets then { -0.68, 0.68 } else { -1.35, -0.68, 0.68, 1.35 } do
			ctx:Block("Merlon", v(0.42, 0.34, 0.3), at(x, top + 0.3, front), "StoneLight")
		end
		if plan.Turrets then
			-- Where the outer merlons stood, little towers hang on the corners
			for _, side in { -1, 1 } do
				ctx:Cylinder("Turret", v(0.74, 1.3, 0.74), at(side * 1.5, top + 0.2, front), "StoneLight")
				ctx:Ball("Roof", v(0.86, 1.3, 0.86), at(side * 1.5, top + 0.85, front), roof)
			end
		end
		local wide = if cave then 1.7 else 2
		local drum = plan.DrumHigh or 1.2
		ctx:Cylinder("Drum", v(wide, drum, wide), at(0, top + drum / 2, z), "Marble")
		Trim.Moss(ctx, 1.1, 1.5, 0.3, at(-1.1, 1.5, front - 0.02, 0, 0, 24))
		local crown = top + drum
		if plan.Crown then
			ctx:Cylinder("Band", v(wide + 0.2, 0.18, wide + 0.2), at(0, crown, z), "Gold")
			wide = 1.5
			ctx:Cylinder("Drum", v(wide, 1.2, wide), at(0, crown + 0.6, z), "Marble")
			crown += 1.2
			for _, side in { -1, 1 } do
				ctx:Block("Banner", v(0.5, 1.7, 0.06), at(side * 0.95, top - 1.15, front - 0.05), "Red")
			end
		end
		ctx:In(at(0, crown, z), function()
			ctx:Ball("Brim", v(wide * 1.36, 0.5, wide * 1.36), at(0, 0, 0), if plan.Crown then "Gold" else dark)
			ctx:Ball("Roof", v(wide * 1.12, 3.3, wide * 1.12), at(0, 0, 0), roof)
			ctx:Ball("Star", if plan.Crown then v(0.56, 0.56, 0.56) else v(0.42, 0.42, 0.42), at(0, 1.75, 0), "Glow")
		end)
		Trim.Porthole(ctx, 1, at(0, 2.75, front - 0.04), "Gold")
	else
		-- A timbered storey hangs over the stone, under a steep roof
		ctx:Block("Storey", v(core.Wide + 0.36, 0.95, deep + 0.3), at(0, top + 0.4, z), "Plaster")
		ctx:Block("Beam", v(core.Wide + 0.42, 0.16, deep + 0.36), at(0, top - 0.02, z), "Beam")
		ctx:Gable(core.Wide + 0.36, deep + 0.3, 1.5, at(0, top + 0.87, z), roof, "Plaster", 0.25)
		for _, x in { -0.85, 0, 0.85 } do
			ctx:Window(v(0.4, 0.5, 0.1), at(x, top + 0.42, front - 0.16))
		end
		if level == 1 then
			ctx:Window(v(0.24, 0.6, 0.1), at(0.8, 2.2, front - 0.02))
			ctx:Block("Steps", v(1.3, 0.2, 0.5), at(0, 0.36, front - 0.25), "StoneLight")
			ctx:Block("Shield", v(0.5, 0.6, 0.1), at(0, 2.35, front - 0.04), "Red")
			ctx:Ball("Boss", v(0.26, 0.26, 0.14), at(0, 2.38, front - 0.08), "Yellow")
			ctx:Block("Shed", v(1.2, 1, 1.2), at(1.75, 0.8, z + 0.1), "Wood")
			ctx:Wedge("Roof", v(1.4, 0.7, 1.4), at(1.8, 1.6, z + 0.1, 0, -90), dark)
			Trim.Barrel(ctx, 0.7, at(-1.65, 0.3, front + 0.2))
			Trim.Flag(ctx, 1.05, 0.8, at(0, top + 2.4, z + 0.3), "Yellow")
			Trim.Moss(ctx, 1.2, 0.5, 0.7, at(-1.2, 0.4, front + 0.1))
			Trim.Moss(ctx, 0.4, 1.2, 0.8, at(-1.33, 2.2, front + 0.5))
			Trim.Lamp(ctx, at(-0.75, 1.5, front))
		end
	end

	if plan.Hall then
		local hallZ = if cave then 0.4 else 0.75
		local hallDeep = if cave then 1.4 else 2.2
		ctx:Block("Hall", v(1.9, 1.7, hallDeep), at(-2.2, 1.15, hallZ), "StoneLight")
		ctx:Gable(1.9, hallDeep, 1, at(-2.2, 2, hallZ), roof, "Plaster", 0.18)
		Trim.Porthole(ctx, 0.5, at(-2.2, 1.95, hallZ - hallDeep / 2 - 0.04))
		if level == 2 then
			ctx:Window(v(0.9, 0.5, 0.1), at(-2.2, 1.1, hallZ - hallDeep / 2 - 0.03))
			Trim.Moss(ctx, 1.4, 0.5, 0.7, at(-1.6, 0.4, if cave then -0.7 else -1.4))
			Trim.Lamp(ctx, at(-0.8, 1.6, front))
		end
	end

	for i, tower in plan.Towers do
		local towerZ = if cave then flat(tower.Z) else tower.Z
		local wide = if cave then tower.Wide * 0.94 else tower.Wide
		ctx:In(at(tower.X, 0.3, towerZ), function()
			ctx:Cylinder("Tower", v(wide, tower.High, wide), at(0, tower.High / 2, 0), "StoneLight")
			if tower.Z > 1 and level >= 4 then
				ctx:Ball("Brim", v(wide * 1.4, wide * 0.36, wide * 1.4), at(0, tower.High, 0), dark)
				ctx:Ball("Roof", v(wide * 1.12, wide * 1.8, wide * 1.12), at(0, tower.High, 0), roof)
			else
				Trim.Cap(ctx, wide, at(0, tower.High, 0), roof)
			end
			if tower.Z < 1 and i <= 2 then
				ctx:Window(v(0.26, 0.5, 0.1), at(0, tower.High * 0.68, -wide / 2))
			end
			if tower.Flag then
				Trim.Flag(ctx, 1, 0.7, at(0, tower.High + wide * 0.78, 0), tower.Flag)
			end
		end)
	end

	if plan.Gate then
		-- The front wall between the two near towers, with the way in
		local wall = if cave then -0.75 else -2.1
		ctx:Block("Gate", v(3.4, 1.3, 0.5), at(0, 0.95, wall), "Stone")
		for _, x in { -1.2, 0, 1.2 } do
			ctx:Block("Merlon", v(0.6, 0.3, 0.56), at(x, 1.72, wall), "StoneLight")
		end
		Trim.Door(ctx, 0.9, 1.1, at(0, 0.3, wall - 0.26), "Beam")
		if level >= 4 then
			for _, side in { -1, 1 } do
				ctx:Block("Banner", v(0.44, 0.95, 0.06), at(side * 1.05, 1, wall - 0.28), "Red")
			end
		end
	end
end

-- Wonders ---------------------------------------------------------------------------------------------------------

-- A stepped temple under a sun whose rays turn
function Kingdom.SunTemple(ctx)
	local sun = at(0, 4.5, 0)
	if ctx.Rank == 1 then
		ctx:Block("Temple", v(3.6, 2.9, 3.2), at(0, 1.45, 0.1), "Sand")
		ctx:Cylinder("Sun", v(2.4, 0.4, 2.4), sun * at(0, -0.1, 0, 90), "Gold")
		return
	end
	ctx:Block("Steps", v(4.8, 0.4, 4.8), at(0, 0.2, 0), "Sand")
	ctx:Block("Temple", v(2.6, 2, 2.2), at(0, 1.7, 0.4), "Plaster")
	ctx:Block("Roof", v(3.8, 0.4, 3.3), at(0, 2.8, 0.1), "RoofOrange")
	ctx:Cylinder("Sun", v(1.9, 0.34, 1.9), sun * at(0, 0, 0, 90), "Gold")
	-- All rays hang on the first one
	local lead = ctx:Block("Ray", v(2.8, 0.34, 0.14), sun * at(0, 0, 0.06, 0, 0, 22), "RoofOrange")
	ctx:Spin(lead, Vector3.zAxis * 0.4, sun)
	if ctx.Rank == 2 then
		return
	end
	ctx:On(lead, function()
		for i = 1, 3 do
			ctx:Block(
				"Ray",
				v(2.8, 0.34, 0.14),
				sun * at(0, 0, 0.06, 0, 0, 22 + i * 45),
				if i % 2 == 0 then "RoofOrange" else "Red"
			)
		end
	end)
	ctx:Cylinder("Face", v(1.5, 0.42, 1.5), sun * at(0, 0, 0, 90), "Yellow")
	for _, side in { -1, 1 } do
		ctx:Ball("Eye", v(0.16, 0.24, 0.1), sun * at(side * 0.3, 0.16, -0.22), "Dark")
		ctx:Ball("Cheek", v(0.26, 0.16, 0.08), sun * at(side * 0.5, -0.12, -0.2), "RoofOrange")
		ctx:Block("Smile", v(0.32, 0.09, 0.08), sun * at(side * 0.13, -0.27, -0.22, 0, 0, side * 24), "Dark")
	end
	ctx:Block("Steps", v(4, 0.4, 4), at(0, 0.55, 0.1), "Path")
	ctx:Wedge("Stair", v(1.3, 0.75, 1), at(0, 0.38, -1.95), "Marble")
	ctx:Block("Roof", v(3, 0.36, 2.6), at(0, 3.14, 0.15), "Marble")
	ctx:Cylinder("Neck", v(0.6, 0.5, 0.6), at(0, 3.45, 0), "Red")
	for _, x in { -1.45, -0.65, 0.65, 1.45 } do
		ctx:Cylinder("Column", v(0.34, 1.9, 0.34), at(x, 1.68, -1.2), "Marble")
	end
	ctx:Block("Dark", v(0.9, 1.5, 0.1), at(0, 1.48, -0.7), "Glow")
	for _, side in { -1, 1 } do
		ctx:Cylinder("Bowl", v(0.66, 0.42, 0.66), at(side * 1.75, 0.94, -1.55), "Red")
		ctx:Ball("Fire", v(0.46, 0.66, 0.46), at(side * 1.75, 1.3, -1.55), "GlowHot")
		ctx:Ball("Sheaf", v(0.5, 1, 0.5), at(side * 2.05, 0.7, 1.6, 0, 0, side * -8), "Straw")
	end
end

-- Pipes that catch a shower and sing, under a cloud of their own
function Kingdom.RainOrgan(ctx)
	if ctx.Rank == 1 then
		ctx:Block("Organ", v(3.2, 3.8, 1.6), at(0, 1.9, 0.4), "RoofBlue")
		ctx:Ball("Cloud", v(3.6, 1.5, 2.2), at(0, 5, 0.2), "White")
		return
	end
	ctx:Cylinder("Foot", v(4.8, 0.4, 4.8), at(0, 0.2, 0), "Stone")
	ctx:Block("Organ", v(4, 1.4, 1.5), at(0, 1.1, 0.8), "Wood")
	if ctx.Rank == 2 then
		ctx:Block("Pipes", v(3, 2.2, 0.7), at(0, 2.8, 0.7), "RoofBlue")
		ctx:Block("Pipes", v(1.2, 3, 0.8), at(0, 3, 0.66), "Gold")
	else
		for i, height in { 1.1, 1.8, 2.5, 3, 2.5, 1.8, 1.1 } do
			local x = (i - 4) * 0.56
			local z = 0.6 + math.abs(i - 4) * 0.1
			local even = i % 2 == 0
			ctx:Cylinder("Pipe", v(0.5, height, 0.5), at(x, 1.8 + height / 2, z), if even then "Gold" else "RoofBlue")
			ctx:Block("Mouth", v(0.26, 0.24, 0.1), at(x, 2.1, z - 0.24), "Dark")
			if even then
				ctx:Cylinder("Lip", v(0.7, 0.2, 0.7), at(x, 1.8 + height, z), "Copper")
			end
		end
		ctx:Block("Shelf", v(4.3, 0.22, 1.8), at(0, 1.85, 0.8), "WoodLight")
		ctx:Block("Desk", v(2.8, 0.24, 0.8), at(0, 1, -0.3), "WoodLight")
		ctx:Block("Keys", v(2.5, 0.1, 0.56), at(0, 1.16, -0.34), "White")
		ctx:Block("Keys", v(2.2, 0.12, 0.26), at(0, 1.2, -0.2), "Dark")
		ctx:Cylinder("Stool", v(0.66, 0.6, 0.66), at(0.2, 0.68, -1.2), "Red")
		-- The last note runs into a basin
		ctx:Cylinder("Basin", v(1.4, 0.4, 1.4), at(-1.45, 0.58, -1.2), "StoneDark")
		ctx:Cylinder("Water", v(1.16, 0.06, 1.16), at(-1.45, 0.78, -1.2), "Water")
		ctx:Block("Fall", v(0.24, 1.2, 0.12), at(-1.65, 1.25, -0.32, -24), "Water")
		Trim.Moss(ctx, 1.4, 0.4, 0.9, at(1.6, 0.42, -1.1))
		ctx:Ball("Snail", v(0.44, 0.44, 0.3), at(1.6, 0.76, -1.2), "Coral")
	end
	local cloud = ctx:Ball("Cloud", v(3.4, 0.9, 1.9), at(0, 5.3, 0.3), "Foam")
	ctx:Sway(cloud, Vector3.zAxis, 4)
	if ctx.Rank == 3 then
		ctx:On(cloud, function()
			ctx:Ball("Cloud", v(1.7, 1.1, 1.5), at(0.5, 5.42, 0.3), "White")
			ctx:Ball("Cloud", v(1.2, 0.84, 1.2), at(-0.7, 5.5, 0.25), "White")
			for i, x in { -1.2, -0.6, 0.7, 1.25 } do
				ctx:Ball("Drop", v(0.15, 0.4, 0.15), at(x, 4.6 - i % 2 * 0.3, -0.35), "Water")
			end
		end)
	end
end

-- Onion towers behind a scallop shell as big as a house, a pearl inside
function Kingdom.CoralPalace(ctx)
	local cave = ctx.Cave
	local z = if cave then 0.35 else 0.7
	if ctx.Rank == 1 then
		ctx:Block("Palace", v(4, 2, if cave then 2.4 else 3.6), at(0, 1, 0.1), "Coral")
		ctx:Ball("Tower", v(1.9, 5.6, 1.9), at(0, 3, z), "RoofTeal")
		return
	end
	if cave then
		ctx:Block("Shore", v(4.9, 0.24, 2.9), at(0, 0.12, 0), "Sand")
	else
		ctx:Cylinder("Shore", v(4.9, 0.24, 4.9), at(0, 0.12, 0), "Sand")
	end
	local wide = if cave then 2.1 else 2.8
	ctx:Cylinder("Palace", v(wide, 2.3, wide), at(0, 1.2, z), "PlasterRose")
	local towers: { { any } } = {
		{ 0, z + 0.1, 1.15, 4, "RoofTeal" },
		{ -1.6, z + 0.1, 0.9, 2.9, "Coral" },
		{ 1.65, z, 0.86, 2.3, "Coral" },
	}
	if ctx.Rank == 2 then
		ctx:Ball("Tower", v(1.7, 5.4, 1.7), at(0, 3.1, z + 0.1), "RoofTeal")
		ctx:Ball("Tower", v(1.2, 3.7, 1.2), at(-1.6, 2, z + 0.1), "Coral")
		ctx:Ball("Tower", v(1.2, 3, 1.2), at(1.65, 1.6, z), "Coral")
		return
	end
	if not cave then
		ctx:Cylinder("Water", v(4.3, 0.1, 4.3), at(0, 0.22, 0), "Water")
	else
		ctx:Block("Water", v(4.4, 0.1, 1.2), at(0, 0.22, -0.7), "Water")
	end
	for _, tower in towers do
		local x: number, tz: number, thick: number, high: number = tower[1], tower[2], tower[3], tower[4]
		ctx:In(at(x, high, tz), function()
			ctx:Cylinder("Tower", v(thick, high, thick), at(0, -high / 2, 0), "Marble")
			ctx:Cylinder("Ring", v(thick * 1.2, 0.16, thick * 1.2), at(0, 0, 0), "Gold")
			ctx:Ball("Roof", v(thick * 1.45, thick * 1.35, thick * 1.45), at(0, thick * 0.52, 0), tower[5])
			ctx:Ball("Spike", v(thick * 0.4, thick * 1, thick * 0.4), at(0, thick * 1.15, 0), tower[5])
			ctx:Ball("Pearl", Vector3.one * 0.26, at(0, thick * 1.62, 0), "White")
			local glass = ctx:Block("Window", v(0.3, 0.6, 0.1), at(0, -0.55, -thick / 2), "Window")
			glass:SetAttribute("Window", true)
		end)
	end
	-- The shell fans out over the door
	local shell = at(0, 0.45, z - wide / 2 - 0.22, 6)
	for i, turn in { -66, -33, 0, 33, 66 } do
		ctx:Ball(
			"Shell",
			v(0.86, 2, 0.3),
			shell * at(0, 0, i % 2 * -0.05, 0, 0, turn) * at(0, 0.9, 0),
			if i % 2 == 0 then "White" else "Coral"
		)
	end
	ctx:Ball("Lip", v(1.5, 0.4, 0.7), shell * at(0, -0.08, -0.12), "Pink")
	ctx:Ball("Pearl", Vector3.one * 0.6, shell * at(0, 0.28, -0.2), "Glow")
	-- Coral grows by the shore
	for _, side in { -1, 1 } do
		local color = if side < 0 then "RoofOrange" else "Purple"
		ctx:In(at(side * 1.95, 0.2, if cave then -0.95 else -0.95, 0, side * 20), function()
			ctx:Cylinder("Coral", v(0.24, 1.3, 0.24), at(0, 0.6, 0, 0, 0, side * -8), color)
			ctx:Cylinder("Coral", v(0.2, 0.8, 0.2), at(side * 0.12, 0.7, 0, 0, 0, side * -44), color)
			ctx:Cylinder("Coral", v(0.18, 0.7, 0.18), at(side * -0.2, 0.76, 0, 0, 0, side * 40), color)
		end)
	end
	ctx:Ball("Crab", v(0.36, 0.2, 0.26), at(1.1, 0.32, -1.15), "Red")
end

-- An observatory that wears the night sky; planets circle the star on its top
function Kingdom.StarDome(ctx)
	if ctx.Rank == 1 then
		ctx:Cylinder("Wall", v(4, 2.3, 4), at(0, 1.15, 0), "Marble")
		ctx:Ball("Dome", v(3.8, 3.8, 3.8), at(0, 2.3, 0), "RoofBlueDark")
		return
	end
	ctx:Cylinder("Wall", v(3.8, 2.1, 3.8), at(0, 1.25, 0.2), "Marble")
	ctx:Ball("Dome", v(3.7, 3.7, 3.7), at(0, 2.35, 0.2), "RoofBlueDark")
	local scope = at(0, 3, 0.1, -48)
	ctx:Cylinder("Telescope", v(0.84, 1.7, 0.84), scope * at(0, 1.3, 0), "Gold")
	local star = at(0, 5.25, 0.2)
	ctx:Ball("Star", Vector3.one * 0.66, star, "Glow")
	if ctx.Rank == 2 then
		ctx:Cylinder("Ring", v(4, 0.24, 4), at(0, 2.35, 0.2), "Gold")
		return
	end
	ctx:Cylinder("Foot", v(4.7, 0.36, 4.7), at(0, 0.18, 0), "StoneDark")
	ctx:Cylinder("Ring", v(4, 0.24, 4), at(0, 2.32, 0.2), "Gold")
	ctx:Cylinder("Telescope", v(1.04, 0.5, 1.04), scope * at(0, 2.05, 0), "Red")
	ctx:Cylinder("Lens", v(0.8, 0.06, 0.8), scope * at(0, 2.31, 0), "Crystal")
	ctx:Block("Slot", v(1.1, 1.8, 0.5), scope * at(0, 1.05, 0.1), "Dark")
	ctx:Ball("Snow", v(2.2, 0.5, 2.2), at(0.12, 4.08, 0.42, 9, 0, 4), "White")
	-- Stars on the dome, joined up like in a chart of the sky
	for _, spot in
		{ { 62, 18 }, { 40, 42 }, { 84, 48 }, { -55, 22 }, { -38, 50 }, { -80, 40 }, { 130, 30 }, { -130, 34 } }
	do
		ctx:Ball(
			"Star",
			Vector3.one * 0.26,
			at(0, 2.35, 0.2) * at(0, 0, 0, 0, spot[1]) * at(0, 0, 0, spot[2]) * at(0, 0, -1.84),
			"Yellow"
		)
	end
	ctx:Cylinder("Mast", v(0.16, 1, 0.16), at(0, 4.6, 0.2), "Gold")
	local ring = ctx:Block("Orbit", v(3.4, 0.08, 0.08), star, "Copper")
	ctx:Spin(ring, Vector3.yAxis * 0.6, star)
	ctx:On(ring, function()
		ctx:Ball("Planet", Vector3.one * 0.56, star * at(1.7, 0, 0), "Coral")
		ctx:Ball("Planet", Vector3.one * 0.42, star * at(-1.7, 0, 0), "Crystal")
		ctx:Block("Orbit", v(0.08, 0.08, 2.4), star * at(0, -0.12, 0), "Copper")
		ctx:Ball("Planet", Vector3.one * 0.36, star * at(0, -0.12, -1.2), "LeafLight")
		ctx:Ball("Ring", v(0.9, 0.06, 0.9), star * at(1.7, 0, 0, 0, 0, 20), "Yellow")
	end)
	Trim.Door(ctx, 1, 1.5, at(0, 0.3, -1.72), "RoofBlueDark")
	for _, turn in { 40, -40, 90, -90 } do
		Trim.Porthole(ctx, 0.66, at(0, 1.4, 0.2, 0, turn) * at(0, 0, -1.9))
	end
	ctx:Block("Bench", v(1, 0.3, 0.4), at(1.5, 0.52, -1.7, 0, -36), "Wood")
end

-- A timber tower on four legs that lets out a flock of kites
function Kingdom.KiteTower(ctx)
	if ctx.Rank == 1 then
		ctx:Block("Tower", v(1.7, 3.6, 1.7), at(0, 1.8, 0.2), "Wood")
		ctx:Peak(2, 1.68, at(0, 3.5, 0.2), "RoofGreen")
		return
	end
	if ctx.Rank == 2 then
		ctx:Block("Legs", v(1.6, 2.4, 1.6), at(0, 1.2, 0.2), "Beam")
		ctx:Block("Cabin", v(2, 1.1, 1.9), at(0, 2.9, 0.2), "Plaster")
		ctx:Peak(2.1, 1.88, at(0, 3.45, 0.2), "RoofGreen")
		ctx:Block("Kite", v(1, 1, 0.08), at(1.6, 5, -0.4, 0, 20, 45), "Red")
		ctx:Block("Kite", v(0.8, 0.8, 0.08), at(-1.7, 4.4, -0.6, 0, -20, 45), "Yellow")
		return
	end
	ctx:Cylinder("Green", v(4.7, 0.24, 4.7), at(0, 0.12, 0), "GrassLight")
	for i = 0, 3 do
		local sx, sz = if i % 2 == 0 then -1 else 1, if i < 2 then -1 else 1
		ctx:Block("Leg", v(0.28, 2.5, 0.28), at(sx * 1.12, 1.3, 0.2 + sz * 1.05, sz * -9, 0, sx * 9), "Beam")
	end
	for _, side in { -1, 1 } do
		ctx:Block("Brace", v(2.6, 0.16, 0.14), at(0, 1.2, -0.92, 9, 0, side * 38), "Wood")
	end
	ctx:Block("Ladder", v(0.4, 2.4, 0.1), at(0.1, 1.25, -1.2, 10), "WoodLight")
	ctx:Block("Floor", v(2.7, 0.2, 2.6), at(0, 2.5, 0.2), "WoodLight")
	ctx:Block("Rail", v(2.7, 0.1, 0.1), at(0, 2.95, -1.05), "Wood")
	ctx:Block("Cabin", v(1.7, 1.1, 1.5), at(0, 3.1, 0.35), "Plaster")
	ctx:Gable(1.7, 1.5, 1, at(0, 3.62, 0.35), "RoofGreen", "Plaster", 0.3)
	Trim.Porthole(ctx, 0.6, at(0, 3.25, -0.44), "Beam")
	ctx:Cylinder("Mast", v(0.14, 1.3, 0.14), at(0, 5.1, 0.35), "WoodLight")
	local mast = v(0, 5.6, 0.35)
	local kites: { { any } } = {
		{ v(1.65, 5.15, -0.7), 0.86, 24, "Red", "Yellow" },
		{ v(-1.6, 5.2, -0.8), 0.76, -24, "Yellow", "Red" },
		{ v(1.95, 3.9, -1.3), 0.62, 30, "Blue", "White" },
		{ v(-2, 4.05, 0.7), 0.66, -40, "Purple", "Yellow" },
	}
	for i, kite in kites do
		local place: Vector3, size: number = kite[1], kite[2]
		local face = CFrame.new(place) * at(0, 0, 0, 10, kite[3], 0)
		local cloth = ctx:Block("Kite", v(size, size, 0.07), face * at(0, 0, 0, 0, 0, 45), kite[4])
		ctx:Sway(cloth, v(1, 0.3, 0).Unit, 3 + i, CFrame.new(mast))
		ctx:On(cloth, function()
			ctx:Block("Cross", v(size * 1.36, 0.09, 0.1), face, kite[5])
			ctx:Block("Tail", v(0.12, size * 0.9, 0.05), face * at(0.06, -size * 1.05, 0, 0, 0, 12), kite[5])
			local line = place - mast
			ctx:Block("Line", v(0.04, 0.04, line.Magnitude), CFrame.lookAt(mast + line / 2, place), "White")
		end)
	end
	ctx:Block("Box", v(0.6, 0.5, 0.5), at(1.6, 0.45, -1.2, 0, 20), "Red")
	ctx:Cylinder("Reel", v(0.5, 0.3, 0.5), at(-1.5, 0.4, -1.3, 0, 0, 0), "Yellow")
	Trim.Moss(ctx, 1, 0.4, 0.7, at(-1.6, 0.24, 1.2))
end

-- A blossom tree that caught the moon, and somebody asleep below
function Kingdom.DreamGarden(ctx)
	local cave = ctx.Cave
	local thin = if cave then 0.6 else 1
	if ctx.Rank == 1 then
		ctx:Cylinder("Trunk", v(0.8, 3, 0.8), at(0.3, 1.5, 0.3), "Bark")
		ctx:Ball("Crown", v(4.4, 3, 4 * thin), at(0, 3.9, 0.1), "RoofPlum")
		return
	end
	if cave then
		ctx:Block("Green", v(4.9, 0.24, 2.9), at(0, 0.12, 0), "Moss")
	else
		ctx:Cylinder("Green", v(4.9, 0.24, 4.9), at(0, 0.12, 0), "Moss")
	end
	ctx:Cylinder("Trunk", v(0.8, 3.2, 0.8), at(0.8, 1.7, 0.6 * thin, 0, 0, 8), "Bark")
	ctx:Ball("Crown", v(3.4, 1.9, 3 * thin), at(0.5, 3.8, 0.4 * thin), "RoofPlum")
	ctx:Ball("Crown", v(2.2, 1.4, 2.2 * thin), at(-1.1, 3.4, 0.1), "Pink")
	if ctx.Rank == 2 then
		ctx:Ball("Moon", Vector3.one * 1, at(-0.7, 5.2, -0.2), "Glow")
		return
	end
	ctx:Ball("Crown", v(2.4, 1.6, 2.2 * thin), at(0.9, 4.7, 0.3 * thin), "Purple")
	ctx:Ball("Crown", v(1.5, 1.1, 1.4 * thin), at(1.6, 3.5, -0.9 * thin), "Pink")
	ctx:Cylinder("Branch", v(0.36, 1.9, 0.36), at(-0.2, 2.8, 0.45 * thin, 0, 0, 52), "Bark")
	ctx:Ball("Roots", v(1.7, 0.6, 1.5 * thin), at(1, 0.24, 0.6 * thin), "Bark")
	-- Blossom hangs down in strings
	for i, x in { -1.7, -0.9, 0.2, 1.9 } do
		ctx:Ball(
			"Blossom",
			v(0.26, 1.1, 0.26),
			at(x, 2.75 - i % 2 * 0.2, (if i % 2 == 0 then -0.8 else -0.2) * thin),
			if i % 2 == 0 then "Pink" else "Purple"
		)
	end
	-- A crescent of five pieces hangs beside the crown
	local moon = at(-1.25, 4.98, -0.25 * thin, 0, 0, 25)
	local middle = ctx:Ball("Moon", v(0.66, 0.42, 0.34), moon * at(0, 0, 0, 0, 0, 90) * at(0, 0.6, 0), "Glow")
	ctx:Sway(middle, Vector3.zAxis, 6, at(-1.1, 5.8, -0.25 * thin))
	ctx:On(middle, function()
		for _, i in { -2, -1, 1, 2 } do
			local ends = math.abs(i)
			ctx:Ball(
				"Moon",
				v(0.62, 0.42 - ends * 0.1, 0.34 - ends * 0.05),
				moon * at(0, 0, 0, 0, 0, 90 + i * 43) * at(0, 0.6, 0),
				"Glow"
			)
		end
	end)
	-- The hammock
	ctx:Cylinder("Post", v(0.22, 1.5, 0.22), at(-2.1, 0.9, -0.35, 0, 0, 8), "Wood")
	local hammock = ctx:Ball("Hammock", v(2.6, 0.5, 0.86), at(-0.7, 1.05, -0.4, 0, -8, -3), "Yellow")
	ctx:Sway(hammock, Vector3.xAxis, 8, at(-0.7, 1.9, -0.4))
	ctx:On(hammock, function()
		ctx:Ball("Blanket", v(1.3, 0.5, 0.7), at(-0.5, 1.25, -0.4), "Blue")
		ctx:Ball("Sleeper", Vector3.one * 0.42, at(-1.4, 1.34, -0.42), "Skin")
		ctx:Ball("Cap", v(0.44, 0.3, 0.42), at(-1.56, 1.45, -0.42, 0, 0, 40), "Red")
	end)
	-- Mushroom lamps, lavender and a small mirror of water
	ctx:Ball("Water", v(1.8, 0.16, 1), at(0.9, 0.24, if cave then -0.85 else -1.4), "Water")
	Trim.GlowCap(ctx, 0.7, at(2, 0.2, if cave then -0.7 else -0.7))
	Trim.GlowCap(ctx, 0.46, at(-0.4, 0.2, -1.1))
	for i, place in { v(-2, 0.5, 0.7), v(-1.5, 0.5, 1), v(-1.9, 0.44, -1.1) } do
		ctx:Ball("Lavender", v(0.36, 0.9, 0.36), CFrame.new(place * v(1, 1, thin)), if i == 2 then "Pink" else "Purple")
	end
	ctx:Ball("Stone", v(0.7, 0.4, 0.6), at(1.9, 0.26, 0.9 * thin), "Stone")
end

return Kingdom
