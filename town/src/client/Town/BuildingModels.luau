--!strict
-- What each building looks like, drawn from simple shapes in body units.
--
-- The origin is the middle of the plot at ground level; the front door looks towards -Z. Everything fits a 0.42 plot.
-- Buildings go up wall by wall behind a scaffold, crack and lean when damaged, and fall into ruins when broken.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildingConfig = require(Shared.Config.BuildingConfig)
local GolemConfig = require(Shared.Config.GolemConfig)
local StyleConfig = require(Shared.Config.StyleConfig)
local Types = require(Shared.Types)

local Decor = require(script.Parent.Decor)
local Kit = require(script.Parent.Kit)
local Rooms = require(script.Parent.Rooms)
local Wonders = require(script.Parent.Wonders)

local at = Kit.At

export type Condition = "Good" | "Damaged" | "Broken"

export type Look = {
	Culture: Types.CultureId?,
	Variant: number?, -- the building's id: picks its roof colour and small differences
	Progress: number?, -- 0..1, 1 = finished
	Condition: Condition?,
	Level: number?, -- Kit.Level: 4 = everything .. 1 = blocks
	Inside: boolean?, -- in a cave: nothing is higher than its Fit
	Golem: string?, -- whose town it is: a key of GolemConfig.Kinds
}

type Paint = Wonders.Paint

local BuildingModels = {}

local CELL = 0.155 -- height of a cell in a cave

local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local STONE, STONE_DARK = StyleConfig.Stone, StyleConfig.StoneDark
local GLASS = StyleConfig.WindowDay
local LAND = StyleConfig.Land

local WINDOW: Kit.Options = { Tag = "Window" }
local MEDIUM_WINDOW: Kit.Options = { Tag = "Window", Level = 3 }
local BIG_WINDOW: Kit.Options = { Tag = "Window", Level = 2 }

local function dark(color: Color3, amount: number): Color3
	return color:Lerp(BLACK, amount)
end

local function light(color: Color3, amount: number): Color3
	return color:Lerp(WHITE, amount)
end

-- A pitched roof whose gable looks to the front: 2 gable infills, 2 thick slabs with eaves, 1 ridge beam. From
-- further away it is 2 solid wedges. `base` is the middle of the wall tops; everything leans with it.
local function gable(
	b: Kit.Sketch,
	base: CFrame,
	width: number,
	depth: number,
	rise: number,
	eaves: number,
	paint: Paint
)
	local half = width / 2
	for _, side in { -1, 1 } do
		b:Wedge(
			depth * 0.96,
			rise,
			half,
			base * at(side * half / 2, rise / 2, 0, 0, side * -90, 0),
			paint.Wall,
			{ Level = 3, Tag = "Roof" }
		)
		local slope = math.sqrt(half * half + rise * rise)
		local angle = math.deg(math.atan2(rise, half))
		local long = slope + eaves
		local color = if side == 1 then paint.Roof else dark(paint.Roof, 0.07)
		-- The slab's lower face lies on the slope; it hangs over the wall by the eaves
		local along = CFrame.new(0, rise, 0) * CFrame.Angles(0, 0, math.rad(-side * angle))
		b:Block(
			long,
			0.035,
			depth + eaves * 1.4,
			base * along * CFrame.new(side * long / 2, 0.0165, 0),
			color,
			{ Level = 3, Tag = "Roof" }
		)
		-- The same slope as one solid piece, down to the eaves
		local reach = half + eaves * 0.8
		local tall = rise * reach / half + 0.03
		b:Wedge(
			depth + eaves,
			tall,
			reach,
			base * at(side * reach / 2, rise + 0.03 - tall / 2, 0, 0, side * -90, 0),
			color,
			{ Level = 1, Until = 2, Tag = "Roof" }
		)
	end
	b:Block(0.04, 0.03, depth + eaves * 1.7, base * at(0, rise + 0.03, 0), paint.RoofDark, { Tag = "Roof" })
end

local function door(b: Kit.Sketch, place: CFrame, width: number, height: number, paint: Paint)
	b:Block(width + 0.03, height + 0.018, 0.02, place * at(0, height / 2 + 0.009, 0.002), light(paint.Trim, 0.25))
	b:Block(width, height, 0.02, place * at(0, height / 2, -0.008), dark(paint.Trim, 0.25), { Level = 3 })
end

local draw: { [string]: (b: Kit.Sketch, paint: Paint) -> () } = {}

-- A crooked little cottage with a chimney
function draw.Hut(b, paint)
	b:Block(0.35, 0.05, 0.33, at(0, 0.005, 0.01), STONE)
	b:Block(0.3, 0.16, 0.27, at(0, 0.1, 0.01), paint.Wall, { Level = 1, Tag = "Wall" })
	gable(b, at(0, 0.18, 0.01, 0, 0, 3), 0.3, 0.27, 0.15, 0.055, paint)
	door(b, at(-0.045, 0.025, -0.127), 0.075, 0.12, paint)
	b:Block(0.06, 0.06, 0.02, at(0.075, 0.12, -0.13), GLASS, BIG_WINDOW)
	b:Block(0.02, 0.065, 0.07, at(0.151, 0.12, 0.03), GLASS, WINDOW)
	b:Block(0.02, 0.065, 0.07, at(-0.151, 0.12, 0.03), GLASS, WINDOW)
	b:Block(0.055, 0.17, 0.055, at(0.085, 0.31, 0.075, 0, 0, -4), STONE_DARK, { Tag = "Roof", Level = 3 })
end

-- A fat barrel on legs under a leaf that catches the rain
function draw.RainBarrel(b, paint)
	local plank = light(paint.Trim, 0.22)
	b:Drum(0.36, 0.03, at(0, 0.005, 0), STONE)
	for _, side in { -1, 1 } do
		b:Block(0.05, 0.08, 0.24, at(side * 0.08, 0.05, 0), paint.Trim, { Level = 3 })
	end
	b:Drum(0.25, 0.26, at(0, 0.21, 0), plank, { Level = 1, Tag = "Wall" })
	b:Drum(0.275, 0.11, at(0, 0.21, 0), light(plank, 0.08), { Level = 3 })
	b:Drum(0.284, 0.022, at(0, 0.265, 0), StyleConfig.Iron, { Level = 3 })
	b:Drum(0.284, 0.022, at(0, 0.155, 0), StyleConfig.Iron)
	b:Drum(0.265, 0.03, at(0, 0.335, 0), paint.Roof, { Level = 2, Tag = "Roof" })
	b:Drum(0.215, 0.01, at(0, 0.348, 0), LAND.Water, { Level = 1 })
	-- Tap and bucket
	b:Drum(0.03, 0.08, at(0, 0.13, -0.15, 90), StyleConfig.Iron)
	b:Drum(0.075, 0.06, at(0, 0.05, -0.17), paint.Accent, { Level = 3 })
	b:Drum(0.055, 0.01, at(0, 0.078, -0.17), LAND.Water)
	-- The leaf
	b:Block(0.02, 0.5, 0.02, at(0.12, 0.255, 0.09, -2, 0, 4), LAND.MossDark, { Level = 3 })
	b:Blob(0.26, 0.035, 0.17, at(0.02, 0.49, 0.03, 12, 24, 14), LAND.LeafLight, { Level = 3, Tag = "Roof" })
end

-- Furrows of wheat and greens, pumpkins and a scarecrow
function draw.Farm(b, paint)
	b:Block(0.4, 0.04, 0.4, at(0, 0.005, 0), LAND.EarthDark, { Level = 1 })
	local crops = { StyleConfig.Straw, LAND.LeafLight, light(StyleConfig.Straw, 0.12) }
	for row, color in crops do
		local x = -0.13 + (row - 1) * 0.105
		b:Block(0.075, 0.03, 0.36, at(x, 0.033, 0), LAND.Earth)
		if row == 2 then
			for i = 0, 2 do
				b:Ball(0.078, at(x, 0.07, -0.12 + i * 0.12), color, { Level = if i == 1 then 2 else 3 })
			end
		else
			b:Block(0.055, 0.1, 0.33, at(x, 0.09, 0, 0, 0, if row == 1 then 5 else -5), color, { Level = 1 })
			b:Block(0.07, 0.025, 0.34, at(x + (if row == 1 then -0.006 else 0.006), 0.145, 0), light(color, 0.25))
		end
	end
	local pumpkin = Color3.fromRGB(255, 146, 54)
	b:Blob(0.085, 0.07, 0.085, at(0.155, 0.055, -0.13), pumpkin, { Level = 2 })
	b:Blob(0.065, 0.055, 0.065, at(0.16, 0.05, -0.035), light(pumpkin, 0.1))
	-- The scarecrow watches from the corner
	local crow = CFrame.new(0.145, 0, 0.11) * CFrame.Angles(0, math.rad(-20), math.rad(5))
	b:Block(0.02, 0.24, 0.02, crow * at(0, 0.12, 0), paint.Trim, { Level = 3 })
	b:Block(0.15, 0.022, 0.02, crow * at(0, 0.175, 0), paint.Trim)
	b:Block(0.065, 0.085, 0.045, crow * at(0, 0.155, 0), paint.Roof, { Level = 3 })
	b:Ball(0.065, crow * at(0, 0.235, 0), StyleConfig.Straw, { Level = 3 })
	b:Drum(0.09, 0.015, crow * at(0, 0.262, 0, 8), paint.RoofDark)
end

-- A barn with a barrel roof, big doors and goods piled outside
function draw.Storehouse(b, paint)
	b:Block(0.38, 0.05, 0.34, at(0, 0.005, 0.02), STONE)
	b:Block(0.34, 0.17, 0.29, at(0, 0.11, 0.03), light(paint.Roof, 0.12), { Level = 1, Tag = "Wall" })
	-- Lower roof slabs are steep, the upper pair shallow: a barn's silhouette
	for _, side in { -1, 1 } do
		b:Block(
			0.13,
			0.032,
			0.35,
			at(side * 0.158, 0.235, 0.03, 0, 0, side * -62),
			paint.RoofDark,
			{ Level = 2, Tag = "Roof" }
		)
		b:Block(
			0.155,
			0.032,
			0.35,
			at(side * 0.067, 0.317, 0.03, 0, 0, side * -22),
			dark(paint.RoofDark, 0.1),
			{ Level = 1, Tag = "Roof" }
		)
	end
	b:Block(0.265, 0.12, 0.29, at(0, 0.235, 0.03), light(paint.Roof, 0.12), { Level = 2, Tag = "Roof" })
	b:Block(0.17, 0.15, 0.02, at(0, 0.1, -0.12), light(paint.Wall, 0.2), { Level = 3 })
	b:Block(0.145, 0.13, 0.02, at(0, 0.093, -0.127), paint.Trim, { Level = 3 })
	b:Block(0.185, 0.02, 0.01, at(0, 0.093, -0.137, 0, 0, 42), light(paint.Wall, 0.2))
	b:Block(0.185, 0.02, 0.01, at(0, 0.093, -0.137, 0, 0, -42), light(paint.Wall, 0.2))
	b:Drum(0.075, 0.02, at(0, 0.238, -0.117, 90), GLASS, BIG_WINDOW)
	-- Crates and a sack
	b:Block(0.08, 0.08, 0.08, at(0.145, 0.05, -0.165, 0, 14, 0), LAND.WoodLight, { Level = 3 })
	b:Block(0.06, 0.06, 0.06, at(0.14, 0.12, -0.165, 0, 38, 0), LAND.Wood)
	b:Drum(0.075, 0.09, at(-0.15, 0.05, -0.165), LAND.Wood)
	b:Drum(0.08, 0.016, at(-0.15, 0.06, -0.165), StyleConfig.Iron)
	b:Blob(0.075, 0.085, 0.065, at(-0.08, 0.05, -0.185), StyleConfig.Straw)
end

-- A tapered tower with four turning sails
function draw.Windmill(b, paint)
	b:Drum(0.34, 0.05, at(0, 0.005, 0.02), STONE)
	b:Drum(0.24, 0.44, at(0, 0.24, 0.02), paint.Wall, { Level = 1, Until = 2, Tag = "Wall" })
	b:Drum(0.27, 0.17, at(0, 0.11, 0.02), paint.Wall, { Level = 3, Tag = "Wall" })
	b:Drum(0.282, 0.02, at(0, 0.195, 0.02), paint.Trim)
	b:Drum(0.232, 0.15, at(0, 0.27, 0.02), dark(paint.Wall, 0.03), { Level = 3, Tag = "Wall" })
	b:Drum(0.195, 0.13, at(0, 0.4, 0.02), paint.Wall, { Level = 3, Tag = "Wall" })
	b:Drum(0.25, 0.025, at(0, 0.465, 0.02), paint.RoofDark, { Tag = "Roof" })
	b:Blob(0.235, 0.2, 0.26, at(0, 0.475, 0.02), paint.Roof, { Level = 1, Tag = "Roof" })
	door(b, at(0, 0.025, -0.11), 0.08, 0.12, paint)
	b:Block(0.055, 0.065, 0.03, at(0, 0.285, -0.092), GLASS, BIG_WINDOW)
	b:Block(0.03, 0.06, 0.055, at(0.112, 0.27, 0.02), GLASS, WINDOW)
	-- Sails turn around the hub
	local hub = at(0, 0.455, -0.125, 6)
	b.Pivots.Sails = hub
	b:Drum(0.055, 0.075, hub * at(0, 0, 0.02, 90), paint.Trim, { Joint = "Sails" })
	for i = 0, 1 do
		b:Block(
			0.5,
			0.018,
			0.014,
			hub * at(0, 0, -0.008, 0, 0, 45 + i * 90),
			paint.Trim,
			{ Joint = "Sails", Level = 3 }
		)
		-- Two broad blades stand in for the four sails
		b:Block(
			0.5,
			0.07,
			0.014,
			hub * at(0, 0, -0.008 - i * 0.004, 0, 0, 45 + i * 90),
			if i == 0 then paint.Accent else light(paint.Wall, 0.4),
			{ Joint = "Sails", Level = 1, Until = 2 }
		)
	end
	for i = 0, 3 do
		b:Block(
			0.17,
			0.075,
			0.008,
			hub * at(0, 0, -0.004, 0, 0, 45 + i * 90) * at(0.155, 0.036, 0),
			if i % 2 == 0 then paint.Accent else light(paint.Wall, 0.4),
			{ Joint = "Sails", Level = 3 }
		)
	end
end

-- Cushioned posts on fat coils
function draw.Springs(b, paint)
	b:Drum(0.4, 0.045, at(0, 0.005, 0), STONE, { Level = 1 })
	local function post(x: number, z: number, size: number, rings: number, joint: string, level: number)
		local height = rings * 0.045 * size
		b:Drum(0.13 * size, height, at(x, height / 2 + 0.02, z), paint.Accent, { Level = level, Until = 2 })
		b:Drum(0.06 * size, height + 0.05, at(x, height / 2 + 0.02, z), StyleConfig.Iron, { Level = 3 })
		for i = 1, rings do
			b:Drum(
				(if i % 2 == 1 then 0.17 else 0.145) * size,
				0.026 * size,
				at(x, 0.02 + (i - 0.4) * 0.045 * size, z, 7, i * 40, 0),
				if i % 2 == 1 then paint.Accent else light(StyleConfig.Iron, 0.4),
				{ Level = if i % 2 == 1 then 3 else 4 }
			)
		end
		b.Pivots[joint] = at(x, height, z)
		b:Drum(0.21 * size, 0.05 * size, at(x, height + 0.05, z), paint.RoofDark, { Joint = joint, Tag = "Roof" })
		b:Blob(
			0.2 * size,
			0.1 * size,
			0.2 * size,
			at(x, height + 0.05 + 0.025 * size, z),
			paint.Roof,
			{ Joint = joint, Level = level, Tag = "Roof" }
		)
	end
	post(-0.06, 0.06, 1, 5, "BobA", 1)
	post(0.115, -0.03, 0.72, 3, "BobB", 1)
	post(-0.075, -0.13, 0.55, 2, "BobC", 3)
end

-- A pier over a pond, a fisher's shelter and a boat that bobs
function draw.Dock(b, paint)
	b:Drum(0.42, 0.04, at(0, 0, 0), STONE, { Level = 3 })
	b:Drum(0.38, 0.012, at(0, 0.02, 0), LAND.Water, { Level = 1, Tag = "Water" })
	b:Block(0.36, 0.03, 0.14, at(0, 0.06, 0.12), LAND.WoodLight, { Level = 1 })
	b:Block(0.1, 0.03, 0.22, at(0.115, 0.061, -0.05), light(LAND.WoodLight, 0.12), { Level = 2 })
	for _, place in { Vector3.new(0.17, 0, -0.15), Vector3.new(0.06, 0, -0.15) } do
		b:Drum(0.03, 0.14, at(place.X, 0.055, place.Z), paint.Trim, { Level = 3 })
	end
	-- Shelter
	b:Block(0.17, 0.13, 0.11, at(-0.075, 0.135, 0.135), paint.Wall, { Level = 2, Tag = "Wall" })
	b:Block(0.23, 0.03, 0.19, at(-0.075, 0.218, 0.12, -16, 0, 2), paint.Roof, { Level = 1, Tag = "Roof" })
	b:Block(0.06, 0.055, 0.02, at(-0.1, 0.145, 0.078), GLASS, BIG_WINDOW)
	-- Fish drying on a line
	b:Block(0.018, 0.17, 0.018, at(0.155, 0.15, 0.14), paint.Trim)
	b:Block(0.15, 0.012, 0.012, at(0.085, 0.215, 0.14), paint.Trim)
	b:Blob(0.03, 0.07, 0.015, at(0.075, 0.178, 0.14), Color3.fromRGB(255, 160, 120))
	b:Blob(0.03, 0.07, 0.015, at(0.12, 0.178, 0.14), StyleConfig.Ice)
	-- Boat
	local boat = at(-0.07, 0.035, -0.08, 0, 22, 0)
	b.Pivots.Boat = boat
	b:Blob(0.085, 0.06, 0.19, boat, paint.Accent, { Joint = "Boat", Level = 2 })
	b:Block(0.05, 0.012, 0.11, boat * at(0, 0.027, 0), LAND.Wood, { Joint = "Boat" })
	b:Block(0.012, 0.2, 0.012, boat * at(0, 0.12, 0), paint.Trim, { Joint = "Boat", Level = 3 })
	b:Wedge(0.008, 0.14, 0.075, boat * at(0, 0.135, 0.045, 0, 180, 0), WHITE, { Joint = "Boat", Level = 3 })
end

-- A round plaza with a fountain, a flag pole on each side and a string of flags between them
function draw.Square(b, paint)
	b:Drum(0.42, 0.05, at(0, 0.004, 0), LAND.Path, { Level = 1 })
	b:Drum(0.31, 0.052, at(0, 0.006, 0), light(paint.Roof, 0.35), { Level = 2 })
	b:Drum(0.23, 0.054, at(0, 0.008, 0), light(LAND.Path, 0.25))
	b:Drum(0.15, 0.06, at(0, 0.055, 0), STONE, { Level = 2 })
	b:Drum(0.12, 0.01, at(0, 0.084, 0), LAND.Water, { Tag = "Water" })
	b:Drum(0.04, 0.12, at(0, 0.12, 0), STONE, { Level = 2 })
	b:Drum(0.08, 0.018, at(0, 0.17, 0), STONE_DARK)
	b:Ball(0.06, at(0, 0.2, 0), LAND.Foam, { Level = 2 })
	for _, side in { -1, 1 } do
		b:Drum(0.022, 0.34, at(side * 0.175, 0.18, 0.09, 0, 0, side * -3), paint.Trim, { Level = 3 })
		b:Ball(0.055, at(side * 0.168, 0.365, 0.09), StyleConfig.Straw, { Tag = "Glow", Level = 3 })
	end
	local flags = { paint.Accent, paint.Roof, light(LAND.Leaf, 0.2), paint.Roof, paint.Accent }
	for i, color in flags do
		local x = (i - 3) * 0.062
		local sag = 0.32 - 0.035 * (1 - (x / 0.17) ^ 2)
		b:Block(0.05, 0.05, 0.008, at(x, sag, 0.09, 0, 0, 45), color, { Level = if i % 2 == 1 then 3 else 4 })
	end
	b:Block(0.33, 0.008, 0.008, at(0, 0.312, 0.09), LAND.Foam)
	b:Block(0.1, 0.045, 0.045, at(0, 0.045, -0.165), LAND.Wood)
end

-- Three crooked floors, each leaning a little further out than the one below
function draw.Cottage(b, paint)
	local timber = paint.Trim
	b:Block(0.31, 0.16, 0.29, at(0, 0.07, 0.02), STONE, { Level = 1, Tag = "Wall" })
	b:Block(0.35, 0.025, 0.33, at(0, 0.155, 0.015), timber, { Level = 3 })
	b:Block(0.32, 0.17, 0.3, at(0.004, 0.245, 0.015, 0, 0, -1.5), paint.Wall, { Level = 1, Tag = "Wall" })
	b:Block(0.36, 0.025, 0.34, at(0.007, 0.338, 0.01, 0, 0, 1.5), timber, { Level = 3 })
	local top = at(0.008, 0.345, 0.01, 0, 0, 2)
	b:Block(0.31, 0.11, 0.29, top * at(0, 0.055, 0), paint.Wall, { Level = 2, Tag = "Wall" })
	gable(b, top * at(0, 0.11, 0), 0.31, 0.29, 0.24, 0.05, paint)
	door(b, at(0.06, 0, -0.127), 0.085, 0.13, paint)
	b:Block(0.07, 0.06, 0.02, at(-0.07, 0.085, -0.13), GLASS, WINDOW)
	b:Block(0.07, 0.085, 0.02, at(-0.07, 0.25, -0.138), GLASS, BIG_WINDOW)
	b:Block(0.07, 0.085, 0.02, at(0.075, 0.25, -0.138), GLASS, MEDIUM_WINDOW)
	b:Block(0.02, 0.085, 0.09, at(0.168, 0.25, 0.02), GLASS, WINDOW)
	b:Block(0.02, 0.085, 0.09, at(-0.158, 0.25, 0.02), GLASS, WINDOW)
	b:Block(0.09, 0.1, 0.02, top * at(0, 0.115, -0.146), GLASS, MEDIUM_WINDOW)
	b:Block(0.22, 0.03, 0.03, at(0, 0.19, -0.152), LAND.Blossom)
	b:Block(0.06, 0.26, 0.06, at(-0.115, 0.6, 0.08, 0, 0, 4), STONE_DARK, { Tag = "Roof", Level = 3 })
end

-- A snowy rock with a timbered tunnel, ice crystals and a cart of ore
function draw.IceMine(b, paint)
	b:Drum(0.4, 0.05, at(0, 0, 0), STONE_DARK)
	b:Block(0.32, 0.27, 0.24, at(0.01, 0.1, 0.07, 4, 18, 7), LAND.Rock, { Level = 1, Tag = "Wall" })
	b:Block(0.21, 0.24, 0.2, at(-0.08, 0.2, 0.09, 12, 40, -10), light(LAND.Rock, 0.08), { Level = 2, Tag = "Wall" })
	b:Block(0.16, 0.18, 0.2, at(0.12, 0.09, 0.0, -8, -20, 14), LAND.RockDark)
	b:Blob(0.27, 0.12, 0.25, at(-0.075, 0.325, 0.09, 0, 0, 8), StyleConfig.Snow, { Level = 1, Tag = "Roof" })
	b:Blob(0.2, 0.08, 0.18, at(0.1, 0.235, 0.05, 0, 0, -14), StyleConfig.Snow, { Level = 2, Tag = "Roof" })
	-- Tunnel
	b:Block(0.12, 0.14, 0.06, at(-0.03, 0.09, -0.09), StyleConfig.Dark, { Level = 2 })
	for _, side in { -1, 1 } do
		b:Block(0.025, 0.16, 0.03, at(-0.03 + side * 0.068, 0.1, -0.12, 0, 0, side * 4), paint.Trim, { Level = 3 })
	end
	b:Block(0.19, 0.03, 0.04, at(-0.03, 0.185, -0.12, 0, 0, -3), light(paint.Trim, 0.12), { Level = 3 })
	b:Ball(0.04, at(-0.03, 0.155, -0.135), StyleConfig.Straw, { Tag = "Glow" })
	-- Crystals
	local ice: Kit.Options = { Tag = "Crystal", Level = 2 }
	b:Block(0.055, 0.22, 0.055, at(0.15, 0.15, -0.09, -12, 30, -14), StyleConfig.Ice, ice)
	b:Block(0.045, 0.14, 0.045, at(0.095, 0.1, -0.125, -18, 10, 6), light(StyleConfig.Ice, 0.25), { Tag = "Crystal" })
	b:Block(0.05, 0.17, 0.05, at(0.04, 0.4, 0.13, 10, 25, -12), StyleConfig.Ice, { Tag = "Crystal", Level = 3 })
	-- Cart
	b:Block(0.08, 0.012, 0.13, at(-0.075, 0.03, -0.15), StyleConfig.Iron)
	b:Block(0.08, 0.06, 0.085, at(-0.08, 0.07, -0.15), paint.Roof, { Level = 3 })
	b:Ball(0.06, at(-0.085, 0.105, -0.155), StyleConfig.Ice, { Tag = "Crystal", Level = 3 })
	b:Ball(0.05, at(-0.065, 0.1, -0.13), STONE)
end

-- A lighthouse for tiny people
function draw.Lantern(b, paint)
	b:Drum(0.34, 0.06, at(0, 0.01, 0), STONE_DARK)
	b:Drum(0.27, 0.09, at(0, 0.07, 0), STONE, { Level = 3, Tag = "Wall" })
	b:Drum(0.21, 0.26, at(0, 0.15, 0), paint.Wall, { Level = 1, Tag = "Wall" })
	b:Drum(0.186, 0.1, at(0, 0.32, 0), paint.Roof, { Level = 2, Tag = "Wall" })
	b:Drum(0.165, 0.13, at(0, 0.43, 0), paint.Wall, { Level = 2, Tag = "Wall" })
	b:Drum(0.26, 0.025, at(0, 0.505, 0), paint.Trim, { Level = 2 })
	b:Drum(0.135, 0.13, at(0, 0.58, 0), StyleConfig.Straw, { Level = 1, Tag = "Glow" })
	for i = 0, 3 do
		local corner = CFrame.Angles(0, math.rad(45 + i * 90), 0)
		b:Block(0.016, 0.14, 0.016, corner * at(0, 0.585, 0.082), paint.Trim)
	end
	b:Drum(0.235, 0.035, at(0, 0.665, 0), paint.RoofDark, { Level = 3, Tag = "Roof" })
	b:Drum(0.17, 0.04, at(0, 0.7, 0), paint.Roof, { Level = 1, Tag = "Roof" })
	b:Drum(0.1, 0.045, at(0, 0.74, 0), light(paint.Roof, 0.1), { Tag = "Roof" })
	b:Ball(0.05, at(0, 0.78, 0), StyleConfig.Straw, { Tag = "Roof" })
	door(b, at(0, 0.03, -0.128), 0.075, 0.12, paint)
	b:Block(0.045, 0.06, 0.03, at(0, 0.24, -0.098), GLASS, WINDOW)
end

-- A small house on a humped stone bridge, hung with banners
function draw.BridgeHouse(b, paint)
	b:Block(0.2, 0.012, 0.4, at(0, 0.016, 0), LAND.Water, { Tag = "Water" })
	for _, side in { -1, 1 } do
		b:Block(0.085, 0.15, 0.24, at(side * 0.155, 0.07, 0), STONE, { Level = 1, Tag = "Wall" })
		b:Block(0.13, 0.04, 0.26, at(side * 0.15, 0.148, 0, 0, 0, side * -14), light(STONE, 0.15), { Level = 3 })
	end
	b:Block(0.19, 0.045, 0.26, at(0, 0.165, 0), light(STONE, 0.15), { Level = 1 })
	b:Drum(0.23, 0.2, at(0, 0.03, 0, 90), StyleConfig.Dark, { Level = 3 })
	b:Block(0.21, 0.13, 0.19, at(0, 0.25, 0.015), paint.Wall, { Level = 2, Tag = "Wall" })
	gable(b, at(0, 0.312, 0.015, 0, 0, -2.5), 0.21, 0.19, 0.13, 0.055, paint)
	b:Block(0.065, 0.1, 0.02, at(0, 0.235, -0.085), dark(paint.Trim, 0.2))
	b:Block(0.02, 0.06, 0.065, at(0.108, 0.255, 0.015), GLASS, BIG_WINDOW)
	b:Block(0.02, 0.06, 0.065, at(-0.108, 0.255, 0.015), GLASS, WINDOW)
	for _, side in { -1, 1 } do
		b:Drum(0.018, 0.27, at(side * 0.185, 0.28, -0.09), paint.Trim)
		b:Block(0.06, 0.13, 0.008, at(side * 0.155, 0.335, -0.09), paint.Accent)
	end
end

for kind, painter in Wonders do
	draw[kind] = painter
end
for kind, painter in Rooms.Own do
	draw[kind] = painter
end
for kind, painter in Decor do
	draw[kind] = painter
end

-- Looks -----------------------------------------------------------------------------------------------------------

local function paintFor(kind: string, look: Look): Paint
	-- A wonder keeps the colours of the culture that raised it
	local building = BuildingConfig[kind]
	local culture = if building and building.Culture then building.Culture else look.Culture
	local palette = if culture then StyleConfig.Cultures[culture] else StyleConfig.Young
	local variant = look.Variant or 1
	local roof = palette.Roofs[(variant - 1) % #palette.Roofs + 1]
	return {
		Roof = roof,
		RoofDark = dark(roof, 0.2),
		Wall = palette.Wall:Lerp(palette.Roofs[1], 0.05 * Kit.Hash(variant)),
		Trim = palette.Trim,
		Accent = palette.Accent,
		Variant = variant,
		Golem = GolemConfig.Kinds[look.Golem or GolemConfig.Default] or GolemConfig.Kinds[GolemConfig.Default],
	}
end

-- Half the height of a shape as it stands, and its middle
local function extent(spec: Kit.Spec): (number, number)
	local cf, size = spec.At, spec.Size
	local half = (
		math.abs(cf.RightVector.Y) * size.X
		+ math.abs(cf.UpVector.Y) * size.Y
		+ math.abs(cf.LookVector.Y) * size.Z
	) / 2
	return cf.Position.Y, half
end

local function heightOf(specs: { Kit.Spec }): number
	local top = 0
	for _, spec in specs do
		local middle, half = extent(spec)
		top = math.max(top, middle + half)
	end
	return top
end

-- Keeps what lies under the cut; upright walls crossing it are cut short.
local function cutAt(specs: { Kit.Spec }, height: number): { Kit.Spec }
	local kept: { Kit.Spec } = {}
	for _, spec in specs do
		local middle, half = extent(spec)
		if middle + half <= height then
			table.insert(kept, spec)
		elseif spec.Tag == "Wall" and middle - half < height - 0.02 then
			local tall = height - (middle - half)
			local short = table.clone(spec)
			short.At = CFrame.new(0, (tall - half * 2) / 2, 0) * spec.At
			if spec.Shape == "Cylinder" then
				short.Size = Vector3.new(tall, spec.Size.Y, spec.Size.Z)
			else
				short.Size = Vector3.new(spec.Size.X, tall, spec.Size.Z)
			end
			table.insert(kept, short)
		end
	end
	return kept
end

-- Poles, planks and a ladder around a building going up
local function scaffold(b: Kit.Sketch, height: number, cut: number, level: number)
	local tall = math.clamp(cut + 0.14, 0.2, math.max(0.2, height + 0.04))
	local pole, plank = LAND.WoodLight, LAND.Path
	b:Block(0.4, 0.02, 0.4, at(0, 0, 0), LAND.Earth, { Level = 1 })
	for i = 0, 3 do
		local sx = if i % 2 == 0 then -1 else 1
		local sz = if i < 2 then -1 else 1
		b:Block(0.022, tall, 0.022, at(sx * 0.195, tall / 2, sz * 0.195, sz * 2, 0, sx * 2), pole, { Level = 2 })
	end
	if level < 4 then
		return
	end
	local walk = math.max(0.08, cut)
	b:Block(0.42, 0.016, 0.06, at(0, walk, -0.195, 0, 0, 2), plank)
	b:Block(0.06, 0.016, 0.42, at(0.195, walk + 0.03, 0, -2), plank)
	b:Block(0.4, 0.014, 0.014, at(0, tall * 0.55, -0.21, 0, 0, 24), pole)
	b:Block(0.04, tall * 0.85, 0.012, at(-0.15, tall * 0.4, -0.235, -9), dark(pole, 0.12))
	-- Building material waiting
	b:Block(0.08, 0.05, 0.06, at(0.1, 0.03, -0.17, 0, 20, 0), Color3.fromRGB(222, 118, 88))
end

local function ageColors(specs: { Kit.Spec }, amount: number)
	for _, spec in specs do
		if spec.Tag ~= "Water" then
			spec.Color = spec.Color:Lerp(StyleConfig.Char, amount)
		end
		if spec.Tag == "Window" or spec.Tag == "Glow" then
			spec.Color = StyleConfig.WindowBroken
			spec.Tag = nil
		end
	end
end

-- Leans, darkened, one window out and two pale planks nailed across the front: seen at a glance from another giant
local function damage(b: Kit.Sketch, height: number, variant: number, level: number)
	local side = if variant % 2 == 0 then 1 else -1
	local lean = CFrame.Angles(math.rad(2), 0, math.rad(side * 7))
	local lost = false
	local low, high = math.min(height * 0.42, 0.24), -math.huge
	local front, width = -0.1, 0.2
	for _, spec in b.Specs do
		-- The wall the planks go on
		local middle, half = extent(spec)
		if spec.Tag == "Wall" and math.abs(middle - low) < half and half > high then
			local drum = spec.Shape == "Cylinder"
			high = half
			front = spec.At.Position.Z - (if drum then spec.Size.Y else spec.Size.Z) / 2
			width = if drum then spec.Size.Y else spec.Size.X
		end
		spec.At = lean * spec.At
		if spec.Tag == "Window" and not lost then
			lost = true
			spec.Tag = nil
			spec.Color = StyleConfig.WindowBroken
		end
		if spec.Tag == "Roof" or spec.Tag == "Wall" then
			spec.Color = spec.Color:Lerp(StyleConfig.Char, 0.38)
		end
	end
	for name, pivot in b.Pivots do
		b.Pivots[name] = lean * pivot
	end
	local long = math.clamp(width * 1.2, 0.2, 0.34)
	for i, turn in { 38, -38 } do
		b:Block(
			long,
			0.045,
			0.02,
			lean * at(0, low, front - 0.02 - i * 0.008, 0, 0, turn),
			StyleConfig.Plank,
			{ Level = 1 }
		)
	end
	if level < 4 then
		return
	end
	-- A prop holds it up
	b:Block(0.03, height * 0.7, 0.03, at(side * -0.2, height * 0.28, -0.1, 0, 0, side * 16), LAND.WoodLight)
	b:Block(0.07, 0.04, 0.05, at(0.1, 0.03, -0.18, 0, 30, 10), STONE_DARK)
end

-- Stumps of the walls, the roof lying on them, and a dark pillar of dust that shows from afar
local function ruin(b: Kit.Sketch, height: number, variant: number, level: number, inside: boolean)
	local stump = math.min(height * 0.32, 0.16)
	local standing = {}
	local fallen = 0
	local roofMiddle, roofs = Vector3.zero, 0
	for _, spec in b.Specs do
		if spec.Tag == "Roof" then
			roofMiddle += spec.At.Position
			roofs += 1
		end
	end
	if roofs > 0 then
		roofMiddle /= roofs
	end
	local drop = CFrame.new(0.05, stump + 0.05, -0.03)
		* CFrame.Angles(math.rad(16), math.rad(variant * 37 % 40 - 20), math.rad(-24))
		* CFrame.new(-roofMiddle)
	for _, spec in b.Specs do
		if spec.Joint then
			-- Sails and boats end up flat on the ground
			fallen += 1
			if fallen <= 3 then
				spec.Joint = nil
				local flat = CFrame.new(-0.1 + fallen * 0.05, 0.03 + fallen * 0.012, -0.17)
				spec.At = flat * CFrame.Angles(math.rad(84), 0, math.rad(fallen * 50)) * spec.At.Rotation
				spec.Size = Vector3.new(math.min(spec.Size.X, 0.24), spec.Size.Y, math.min(spec.Size.Z, 0.24))
				table.insert(standing, spec)
			end
		elseif spec.Tag == "Roof" then
			spec.At = drop * spec.At
			table.insert(standing, spec)
		else
			for _, cut in cutAt({ spec }, stump) do
				table.insert(standing, cut)
			end
		end
	end
	b.Specs = standing
	b.Pivots = {}
	ageColors(b.Specs, 0.55)
	local drift = if variant % 2 == 0 then 1 else -1
	for i, size in { 0.17, 0.21, 0.15 } do
		b:Blob(
			size * 1.25,
			size * 0.85,
			size,
			at(drift * ({ -0.03, 0.05, 0.0 })[i], stump + 0.05 + i * (if inside then 0.07 else 0.12), 0.02),
			StyleConfig.Smoke:Lerp(WHITE, i * 0.1),
			{ Level = if i == 3 then 3 else i }
		)
	end
	if level < 3 then
		return
	end
	-- They give up, politely
	b:Block(0.018, 0.3, 0.018, at(-0.13, 0.17, -0.11, 0, 0, 7), LAND.WoodLight)
	b:Block(0.12, 0.08, 0.01, at(-0.09, 0.285, -0.112, 0, 0, 7), WHITE)
	for i = 1, level - 1 do
		local r = Kit.Hash(variant * 7 + i)
		local angle = i * (360 / (level - 1)) + r * 40
		local size = 0.05 + r * 0.045
		b:Block(
			size * 1.3,
			size,
			size,
			CFrame.Angles(0, math.rad(angle), 0) * at(0, 0.025, 0.17, r * 50, r * 90, 20),
			if i % 2 == 0 then STONE_DARK else LAND.RockDark
		)
	end
	if level < 4 then
		return
	end
	b:Block(0.028, 0.28, 0.028, at(-0.09, 0.13, 0.06, 18, 0, 22), StyleConfig.Char)
	b:Block(0.028, 0.22, 0.028, at(0.12, 0.1, 0.1, -20, 0, -14), StyleConfig.Char)
end

-- As blocks: the walls reach up to the roof, so that nothing floats where the floors between are left out
local function closeGaps(specs: { Kit.Spec })
	local tallest: Kit.Spec? = nil
	local top, eaves = -math.huge, math.huge
	for _, spec in specs do
		local middle, half = extent(spec)
		if spec.Tag == "Wall" and middle + half > top then
			tallest, top = spec, middle + half
		elseif spec.Joint == nil and (spec.Tag == "Roof" or spec.Tag == "Glow") then
			-- A solid roof already reaches down to its walls
			eaves = math.min(eaves, if spec.Shape == "Wedge" then middle - half * 0.7 else middle)
		end
	end
	if tallest and eaves < math.huge and eaves > top then
		local more = eaves - top
		tallest.At = CFrame.new(0, more / 2, 0) * tallest.At
		local size = tallest.Size
		tallest.Size = if tallest.Shape == "Cylinder"
			then Vector3.new(size.X + more, size.Y, size.Z)
			else Vector3.new(size.X, size.Y + more, size.Z)
	end
end

function BuildingModels.Sketch(kind: string, look: Look): Kit.Sketch
	local inside = look.Inside == true
	local painter = (if inside then Rooms.Low[kind] else nil) or draw[kind] or draw.Hut
	local level = look.Level or 4
	local condition = look.Condition or "Good"
	local variant = look.Variant or 1
	local b = Kit.Sketch()
	painter(b, paintFor(kind, look))
	local height = heightOf(b.Specs)
	local building = BuildingConfig[kind]
	local fit = if building then building.Fit else nil
	local room = (if fit then fit.H else 3) * CELL - 0.02
	if inside and height > room and not (building and building.Hangs) then
		-- A little smaller than outside, then
		local share = room / height
		for _, spec in b.Specs do
			spec.At = spec.At.Rotation + spec.At.Position * share
			spec.Size *= share
		end
		for name, pivot in b.Pivots do
			b.Pivots[name] = pivot.Rotation + pivot.Position * share
		end
		height = room
	end
	local night: Kit.Spec? = nil
	for _, spec in b.Specs do
		if spec.Tag == "Window" and spec.Level == 2 then
			night = night or spec
		end
	end
	Kit.Reduce(b, level)
	if level == 1 then
		closeGaps(b.Specs)
		if night then
			table.insert(b.Specs, night) -- one light still shows from afar
		end
	end
	local progress = look.Progress or 1
	if building and building.Decor then
		if progress < 1 then
			-- Carved out of raw wood first; paint and light come last
			for _, spec in b.Specs do
				if spec.Tag ~= "Lit" then
					spec.Color = spec.Color:Lerp(StyleConfig.Plank, 0.75)
				elseif spec.Transparency == nil then
					spec.Color, spec.Tag = StyleConfig.Dark, nil
				end
			end
		end
	elseif progress < 1 then
		local cut = height * math.clamp(progress, 0, 1)
		local rising = cutAt(b.Specs, cut)
		-- Nothing turns, bobs or glows before the opening day
		for _, spec in rising do
			spec.Joint = nil
			if spec.Tag == "Window" or spec.Tag == "Glow" then
				spec.Tag = nil
				spec.Color = StyleConfig.Dark
			end
		end
		b.Pivots = {}
		b.Specs = {}
		scaffold(b, if inside then height - 0.04 else height, cut, level)
		table.move(rising, 1, #rising, #b.Specs + 1, b.Specs)
	elseif condition == "Broken" then
		ruin(b, height, variant, level, inside)
	elseif condition == "Damaged" then
		damage(b, height, variant, level)
	end
	return b
end

-- `origin` is in body units from the middle of `bodyPart`; without a body part the model stands anchored at it.
function BuildingModels.Build(kind: string, look: Look, scale: number, origin: CFrame, bodyPart: BasePart?): Kit.Handle
	return Kit.Build(BuildingModels.Sketch(kind, look), kind, scale, origin, bodyPart)
end

-- Height in body units of the finished building, for signs and ghosts
function BuildingModels.Height(kind: string, look: Look?): number
	return heightOf(BuildingModels.Sketch(kind, look or {}).Specs)
end

-- A kind without a model of its own is drawn as a hut; tests/preview/smoke.luau makes sure there is none.
function BuildingModels.Has(kind: string): boolean
	return draw[kind] ~= nil
end

return table.freeze(BuildingModels)
