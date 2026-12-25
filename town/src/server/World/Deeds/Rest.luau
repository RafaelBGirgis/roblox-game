--!strict
-- What stands at the deeds of Giants' Rest: beside each sleeper his rune stone, and the marks of the Runner's round, the
-- Digger's shaft, the keepers' stone yard and the Rain Caller's bowl. Parts with a name are changed by client/Deeds/Rest
-- on the screen of whoever does the deed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Config.Deeds.Types)
local Models = require(ReplicatedStorage.Shared.Models)
local Sleepers = require(ReplicatedStorage.Shared.Config.Areas.RestSleepers)

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)

local SET, NATURE = "WorldRest", "WorldNature"
local WARM = Color3.fromRGB(255, 244, 224)
local ASLEEP = Sleepers.Asleep
local DARK = Color3.fromRGB(30, 28, 32)
local SOIL = Color3.fromRGB(196, 176, 140)
local v3, turn = Vector3.new, CFrame.Angles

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

-- The stone of a sleeper, looking along `way`, and in its field his rune, which sleeps: "RuneGlow"
local function runeStone(folder: Folder, x: number, z: number, way: Vector3, which: number)
	local at = Field.At(x, z) - v3(0, 0.2, 0)
	local frame = CFrame.lookAt(at, at + way)
	put(folder, "RuneStone", frame, 1)
	put(folder, `Rune{which}`, frame * CFrame.new(0, 10.6, -2.65), 1, ASLEEP, "RuneGlow")
	Kit.Box(folder, frame * CFrame.new(0, 9, 0), v3(12, 20, 5.4), WARM, { Collide = true, Transparency = 1 })
end

local function runner(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	runeStone(folder, -44, 1196, v3(0.7, 0, 0.7), 1)
	-- Three marks: a leaning stone each, whose runes only the runner sees burning
	for index = 1, 3 do
		local step = deed.Steps[index + 1]
		local at = Field.At(step.X, step.Z)
		local frame = CFrame.lookAt(at - v3(0, 1, 0), v3(-26, at.Y - 1, 1250)) * turn(0, 0, dice.Range(-0.09, 0.09))
		local stone = put(folder, "Menhir3", frame, v3(0.62, 0.7, 0.7), nil, `Mark{index}`)
		local glow = stone:FindFirstChild("Glow")
		if glow and glow:IsA("BasePart") then
			glow.Color, glow.Material = ASLEEP, Enum.Material.Plaster
			glow:SetAttribute("Tint", ASLEEP)
		end
		put(folder, "Slab", CFrame.new(at + v3(0, 0.1, 0)) * turn(0, index, 0), v3(0.8, 0.6, 0.8))
	end
end

local function digger(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	runeStone(folder, 410, 1556, v3(0, 0, -1), 2)
	local first = deed.Steps[1]
	local middle = Field.At(first.X, first.Z)
	-- The shaft is there all the time, under its lid
	Kit.Drum(folder, middle - v3(0, 0.6, 0), 13, 1, DARK, { Name = "Shaft" })
	Kit.Drum(folder, middle - v3(0, 0.4, 0), 9, 1, Sleepers.Runes, { Name = "Deep", Transparency = 1 })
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
end

-- The yard: a new stone hangs in its frame over the sledge, two more lie ready. "Lost" 1 to 3 are the stones in the yard,
-- "Held" 1 to 3 the same ones where the giant sets them up, unseen until then.
local function gatherer(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	runeStone(folder, 412, 1278, v3(-0.25, 0, -1), 3)
	-- Beside the lane; its front looks away from it
	local yard = Field.At(320, 1150)
	local sledge = CFrame.lookAt(yard, yard + v3(-0.6, 0, -0.8))
	put(folder, "Sledge", sledge, 1)
	local lying = turn(0, math.pi / 2, 0)
	put(folder, "Block", sledge * CFrame.new(0, 3.6, 0) * lying, 1, nil, "Lost1")
	for index = 2, 3 do
		local spot = sledge * CFrame.new(-4 + index * 1.5, 0, index * 7 - 4)
		local at = Field.At(spot.Position.X, spot.Position.Z)
		put(folder, "Block", sledge.Rotation * lying + at + v3(0, 1.4, 0), 1, nil, `Lost{index}`)
	end
	-- What fell off while they hewed
	for index = 1, 4 do
		local spot = sledge * v3(-14 + index * 6, 0, -9 + index % 2 * 3)
		Models.Place(folder, NATURE, "Pebbles", CFrame.new(Field.At(spot.X, spot.Z)) * turn(0, index * 2, 0), 1.3)
	end
	for index = 1, 3 do
		local step = deed.Steps[index * 2]
		local at = Field.At(step.X, step.Z)
		-- A bed of flat stones waits for each
		put(folder, "Slab", CFrame.new(at - v3(0, 0.4, 0)) * turn(0, index, 0), v3(1.3, 0.9, 1.3))
		Models.Place(folder, SET, `Menhir{index}`, CFrame.lookAt(at - v3(0, 0.6, 0), v3(397, at.Y - 0.6, 1194)), 0.72, {
			Name = `Held{index}`,
			Transparency = 1,
			Shadow = true,
		})
	end
end

-- A bowl hewn out of one stone, dry as dust, and round it a bed of herbs that hang their heads.
local function rain(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	runeStone(folder, 146, 1628, v3(-0.35, 0, -0.94), 4)
	local first = deed.Steps[1]
	local middle = Field.At(first.X, first.Z)
	put(folder, "Basin", CFrame.new(middle), 1, nil, "Bed")
	Kit.Drum(
		folder,
		middle + v3(0, 1.8, 0),
		10.6,
		1.6,
		Color3.fromRGB(104, 170, 190),
		{ Name = "Water", Transparency = 1 }
	)
	local blooms = { Color3.fromRGB(255, 226, 130), Color3.fromRGB(196, 170, 236), Color3.fromRGB(255, 255, 250) }
	for index = 1, 7 do
		local angle = index * math.pi * 2 / 7
		local spot = middle + v3(math.cos(angle) * 16.5, 0, math.sin(angle) * 16.5)
		local at = Field.At(spot.X, spot.Z) + v3(0, 0.1, 0)
		-- Withered stalks; the client makes them stand up and bloom
		local stalk = Models.Place(
			folder,
			NATURE,
			"Tuft",
			CFrame.new(at) * turn(0, index, 0),
			v3(0.9, 0.47, 0.9),
			{ Name = `Stalk{index}`, Tint = SOIL }
		)
		stalk:SetAttribute("Home", stalk.CFrame)
		Models.Place(
			folder,
			NATURE,
			"Flowers",
			CFrame.new(at + v3(0, 0.6, 0)),
			1.4,
			{ Name = `Bloom{index}`, Tint = blooms[index % 3 + 1], Transparency = 1 }
		)
	end
end

return {
	RestRunner = runner,
	RestDigger = digger,
	RestGatherer = gatherer,
	RestRain = rain,
}
