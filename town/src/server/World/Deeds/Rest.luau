--!strict
-- What stands at the deeds of Giants' Rest: a rune stone at each, and the waymarks, the sealed shaft, the open hand and
-- the dry garden. Parts with a name are changed by client/Deeds/Rest on the screen of whoever does the deed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Config.Deeds.Types)
local Models = require(ReplicatedStorage.Shared.Models)

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)

-- Nothing here is solid: two of the stones stand beside a road, and nothing narrow may block a golem there
local SET, NATURE = "WorldRest", "WorldNature"
local WARM = Color3.fromRGB(255, 244, 224)
local DULL = Color3.fromRGB(96, 94, 90) -- a rune that sleeps
local DARK = Color3.fromRGB(38, 34, 44)
local SOIL = Color3.fromRGB(150, 122, 86)
local v3, turn = Vector3.new, CFrame.Angles
local RIGHT = turn(0, -math.pi / 2, 0) -- from a frame's right to a model's front

local function put(
	folder: Folder,
	name: string,
	frame: CFrame,
	scale: number | Vector3,
	tint: Color3?,
	called: string?
): BasePart
	return Models.Place(folder, SET, name, frame, scale, { Name = called or name, Tint = tint, Shadow = true })
end

-- A broad standing stone with a sleeping rune on the side that looks along `angle`: "Rune" and "RuneGlow".
local function runeStone(folder: Folder, x: number, z: number, angle: number, dice: Kit.Dice)
	local frame = Field.Frame(x, z, angle - math.pi / 2, 0) * turn(dice.Range(-0.05, 0.05), 0, 0) * RIGHT
	put(folder, "RuneStone", frame, 1)
	local face = frame * CFrame.new(0, 11, -3.1)
	put(folder, "RuneRing", face, 1, DULL, "Rune")
	put(folder, "RuneSign", face, 1, DULL, "RuneGlow")
end

local function runner(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	runeStone(folder, 108, 1340, 0, dice)
	-- Three waymarks: a leaning pole of stone with a lamp on it that only the runner sees burning
	for index = 1, 3 do
		local step = deed.Steps[index + 1]
		local frame = Field.Frame(step.X, step.Z, index * 1.3, 0) * turn(0, 0, dice.Range(-0.08, 0.08))
		put(folder, "Slab", CFrame.new(Field.At(step.X, step.Z)) * turn(0, index, 0), v3(1, 1.6, 1), WARM)
		put(folder, "Menhir", frame, v3(0.6, 1.26, 0.8), WARM)
		put(folder, "Gem", frame * CFrame.new(1.3, 25.5, 0), 3, DULL, `Mark{index}`)
	end
end

local function digger(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	runeStone(folder, 300, 1474, -math.pi / 2, dice)
	local middle = Field.At(300, 1450)
	-- The shaft is there all the time, under its lid
	Kit.Drum(folder, middle - v3(0, 0.6, 0), 13, 1, DARK, { Name = "Shaft" })
	Kit.Drum(folder, middle - v3(0, 0.4, 0), 9, 1, Color3.fromRGB(196, 150, 255), { Name = "Deep", Transparency = 1 })
	put(folder, "Kerb", CFrame.new(middle), 1)
	for index, side in { -1, 1 } do
		local half = put(
			folder,
			"Slab",
			CFrame.new(middle + v3(side * 6.6, 1, 0)),
			v3(1.36, 1.2, 2.5),
			if side == 1 then WARM else nil,
			`Lid{index}`
		)
		half:SetAttribute("Home", half.CFrame)
		half:SetAttribute("Side", side)
	end
	-- Two wedges hold the lid: flat stones that sink when they are jumped on
	for index = 1, 2 do
		local step = deed.Steps[index + 1]
		local at = Field.At(step.X, step.Z)
		local wedge = put(folder, "Slab", CFrame.new(at + v3(0, 1.1, 0)), v3(1.6, 1.4, 1.6), WARM, `Wedge{index}`)
		wedge:SetAttribute("Home", wedge.CFrame)
		put(folder, "Slab", CFrame.new(at - v3(0, 0.3, 0)) * turn(0, 1, 0), v3(2.2, 0.8, 2.2))
	end
	-- The tiny people's hoist, ankle high, waiting at the rim
	Models.Place(
		folder,
		"WorldHome",
		"Well",
		Field.Frame(300, 1431, 0, 0) * CFrame.new(0, -0.2, 0),
		0.75,
		{ Name = "Hoist" }
	)
end

-- The hand of a sleeper who is under the hill by now: palm up, fingers a little curled.
local function gatherer(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	runeStone(folder, 180, 1584, -math.pi / 2, dice)
	local palm = Field.Frame(180, 1560, 0.5, 0)
	put(folder, "Palm", palm * CFrame.new(0, 0.4, 0) * RIGHT, 1, WARM)
	for finger = 1, 4 do
		local side = (finger - 2.5) * 5.2
		local long = if finger == 1 or finger == 4 then 9 else 11
		local root = palm * CFrame.new(11 + long / 2 - 1, 2, side) * turn(0, 0, 0.3)
		local tip = root * CFrame.new(long / 2, 0, 0) * turn(0, 0, 0.7) * CFrame.new(3.2, 0, 0)
		local part = put(folder, "Finger", tip * RIGHT, 1, WARM, `Finger{finger}`)
		part:SetAttribute("Home", part.CFrame)
		part:SetAttribute("Knuckle", root * CFrame.new(long / 2, 0, 0))
	end
	-- The three stones: where they lie, and where they belong (unseen until they are brought)
	local tones = { Color3.fromRGB(255, 168, 104), Color3.fromRGB(128, 200, 255), Color3.fromRGB(255, 226, 110) }
	local found = { 2, 4, 6 }
	for index = 1, 3 do
		local step = deed.Steps[found[index]]
		local at = Field.At(step.X, step.Z)
		put(folder, "Gem", CFrame.new(at + v3(0, 2.6, 0)), 3.6, tones[index], `Lost{index}`)
		put(folder, "Soil", CFrame.new(at), 0.46, SOIL)
		Models.Place(
			folder,
			NATURE,
			"Pebbles",
			CFrame.new(at + v3(6.5, 0, 0)) * turn(0, dice.Range(0, 6.28), 0),
			dice.Range(1.2, 1.7)
		)
		local home = palm * CFrame.new((index - 2) * 6.2 + 1, 5.6, (index % 2) * 4 - 2)
		Models.Place(
			folder,
			SET,
			"Gem",
			CFrame.new(home.Position),
			3.3,
			{ Name = `Held{index}`, Tint = tones[index], Transparency = 1 }
		)
	end
end

-- A walled bed the size of a golem's foot, dry as dust, with a tiny people's sundial where a well should be.
local function rain(folder: Folder, _deed: Types.Deed, dice: Kit.Dice)
	runeStone(folder, 76, 1450, 0, dice)
	local middle = Field.At(100, 1450)
	put(folder, "Soil", CFrame.new(middle - v3(0, 0.2, 0)), v3(1.04, 0.7, 1.04), SOIL, "Bed")
	Kit.Drum(
		folder,
		middle - v3(0, 0.4, 0),
		12.5,
		1.4,
		Color3.fromRGB(110, 200, 255),
		{ Name = "Water", Transparency = 1 }
	)
	put(folder, "Kerb", CFrame.new(middle), 1)
	local blooms = { Color3.fromRGB(255, 222, 92), Color3.fromRGB(255, 140, 170), Color3.fromRGB(255, 255, 255) }
	for index = 1, 7 do
		local angle, far = index * 0.9, 3.5 + (index % 3) * 3
		local at = middle + v3(math.cos(angle) * far, 0.4, math.sin(angle) * far)
		-- Withered stalks; the client makes them stand up and bloom
		local stalk = Models.Place(
			folder,
			NATURE,
			"Tuft",
			CFrame.new(at) * turn(0, index, 0),
			v3(0.9, 0.47, 0.9),
			{ Name = `Stalk{index}`, Tint = Color3.fromRGB(255, 214, 150) }
		)
		stalk:SetAttribute("Home", stalk.CFrame)
		Models.Place(
			folder,
			NATURE,
			"Flowers",
			CFrame.new(at + v3(0, 2.6, 0)),
			1.2,
			{ Name = `Bloom{index}`, Tint = blooms[index % 3 + 1], Transparency = 1 }
		)
	end
	local dial = Field.Frame(118, 1462, 0.4, 0)
	put(folder, "Slab", dial * CFrame.new(0, 0.3, 0), v3(0.36, 0.6, 0.36), WARM)
	put(folder, "Menhir", dial * CFrame.new(0, 0.4, 0) * turn(0, 0, 0.5), 0.12)
end

return {
	RestRunner = runner,
	RestDigger = digger,
	RestGatherer = gatherer,
	RestRain = rain,
}
