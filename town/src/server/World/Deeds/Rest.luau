--!strict
-- What stands at the deeds of Giants' Rest: a rune stone at each, and the waymarks, the sealed shaft, the open hand and
-- the dry garden. Parts with a name are changed by client/Deeds/Rest on the screen of whoever does the deed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Config.Deeds.Types)

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Palette = require(World.Palette)

-- Not solid: two of the stones stand beside a road, and nothing narrow may block a golem there
local STONE: Kit.Props = { Material = Enum.Material.Slate, Shadow = true }
local LOOSE: Kit.Props = { Material = Enum.Material.Slate }
local FUZZ: Kit.Props = { Material = Enum.Material.Grass }
local WOOD: Kit.Props = { Material = Enum.Material.Wood }

local GREY = Color3.fromRGB(160, 156, 146)
local WARM = Color3.fromRGB(178, 166, 146)
local DULL = Color3.fromRGB(96, 94, 90) -- a rune that sleeps
local DARK = Color3.fromRGB(38, 34, 44)
local SOIL = Color3.fromRGB(150, 122, 86)
local v3 = Vector3.new

local function named(name: string, more: Kit.Props?): Kit.Props
	local props: Kit.Props = if more then table.clone(more) else {}
	props.Name = name
	return props
end

-- A broad standing stone with a sleeping rune on the side that looks along `angle`: "Rune" and "RuneGlow".
local function runeStone(folder: Folder, x: number, z: number, angle: number, dice: Kit.Dice)
	local frame = Field.Frame(x, z, angle - math.pi / 2, 0) * CFrame.Angles(dice.Range(-0.05, 0.05), 0, 0)
	Kit.Drum(folder, Field.At(x, z) - v3(0, 1, 0), 9, 2.4, Kit.Shade(GREY, -0.08), LOOSE)
	Kit.Box(folder, frame * CFrame.new(0, 9, 0), v3(5, 20, 11), GREY, STONE)
	Kit.Box(folder, frame * CFrame.new(0, 19.6, 0), v3(5.6, 1.4, 11.6), Palette.Moss, FUZZ)
	Kit.Disc(folder, frame * CFrame.new(2.5, 11, 0) * CFrame.Angles(0, 0, -math.pi / 2), 3.6, 0.5, DULL, named("Rune"))
	Kit.Box(folder, frame * CFrame.new(3.1, 11, 0), v3(0.5, 5, 1.2), DULL, named("RuneGlow"))
end

local function runner(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	runeStone(folder, 108, 1340, 0, dice)
	-- Three waymarks: a leaning pole of stone with a lamp on it that only the runner sees burning
	for index = 1, 3 do
		local step = deed.Steps[index + 1]
		local frame = Field.Frame(step.X, step.Z, index * 1.3, 0) * CFrame.Angles(0, 0, dice.Range(-0.08, 0.08))
		Kit.Drum(folder, Field.At(step.X, step.Z) - v3(0, 1, 0), 5, 2.2, WARM, LOOSE)
		Kit.Box(folder, frame * CFrame.new(0, 11, 0), v3(3, 24, 3), WARM, LOOSE)
		Kit.Ball(folder, (frame * CFrame.new(0, 25.5, 0)).Position, 3, DULL, named(`Mark{index}`))
	end
end

local function digger(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	runeStone(folder, 300, 1474, -math.pi / 2, dice)
	local middle = Field.At(300, 1450)
	-- The shaft is there all the time, under its lid
	Kit.Drum(folder, middle - v3(0, 0.6, 0), 13, 1, DARK, named("Shaft"))
	Kit.Drum(folder, middle - v3(0, 0.4, 0), 9, 1, Color3.fromRGB(196, 150, 255), named("Deep", { Transparency = 1 }))
	for index = 1, 8 do
		local angle = index * math.pi / 4 + dice.Range(-0.1, 0.1)
		local at = Field.Frame(300 + math.cos(angle) * 15.5, 1450 + math.sin(angle) * 15.5, angle, 0)
		Kit.Box(
			folder,
			at * CFrame.new(0, 0.8, 0),
			v3(4, dice.Range(2.6, 4), 6.5),
			Kit.Shade(GREY, dice.Range(-0.08, 0.06)),
			LOOSE
		)
	end
	for index, side in { -1, 1 } do
		local half = Kit.Box(
			folder,
			CFrame.new(middle + v3(side * 6.6, 1, 0)),
			v3(13, 2.6, 25),
			Kit.Shade(WARM, side * 0.04),
			named(`Lid{index}`, LOOSE)
		)
		half:SetAttribute("Home", half.CFrame)
		half:SetAttribute("Side", side)
	end
	-- Two wedges hold the lid: flat stones that sink when they are jumped on
	for index = 1, 2 do
		local step = deed.Steps[index + 1]
		local at = Field.At(step.X, step.Z)
		local wedge = Kit.Drum(folder, at - v3(0, 0.4, 0), 8, 3, WARM, named(`Wedge{index}`, LOOSE))
		wedge:SetAttribute("Home", wedge.CFrame)
		Kit.Drum(folder, at - v3(0, 0.8, 0), 10.5, 1.2, Kit.Shade(GREY, -0.1), LOOSE)
	end
	-- The tiny people's hoist, ankle high, waiting at the rim
	local hoist = Field.Frame(300, 1432, 0, 0)
	Kit.Beam(
		folder,
		(hoist * CFrame.new(-1.6, 0, 0)).Position,
		(hoist * CFrame.new(0, 4, 0)).Position,
		0.4,
		Palette.Moss,
		WOOD
	)
	Kit.Beam(
		folder,
		(hoist * CFrame.new(1.6, 0, 0)).Position,
		(hoist * CFrame.new(0, 4, 0)).Position,
		0.4,
		Palette.Moss,
		WOOD
	)
	Kit.Ball(folder, (hoist * CFrame.new(0, 2.2, 0)).Position, 0.7, WARM, LOOSE)
end

-- The hand of a sleeper who is under the hill by now: palm up, fingers a little curled.
local function gatherer(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	runeStone(folder, 180, 1584, -math.pi / 2, dice)
	local palm = Field.Frame(180, 1560, 0.5, 0)
	Kit.Box(folder, palm * CFrame.new(0, 1.2, 0), v3(22, 4, 20), WARM, LOOSE)
	Kit.Box(
		folder,
		palm * CFrame.new(-15, 0.4, 0) * CFrame.Angles(0, 0, -0.16),
		v3(12, 4.4, 14),
		Kit.Shade(WARM, -0.05),
		LOOSE
	)
	for finger = 1, 4 do
		local side = (finger - 2.5) * 5.2
		local long = if finger == 1 or finger == 4 then 9 else 11
		local root = palm * CFrame.new(11 + long / 2 - 1, 2, side) * CFrame.Angles(0, 0, 0.3)
		Kit.Box(folder, root, v3(long, 3.6, 4.2), WARM, LOOSE)
		local tip = root * CFrame.new(long / 2, 0, 0) * CFrame.Angles(0, 0, 0.7) * CFrame.new(3.2, 0, 0)
		local part = Kit.Box(folder, tip, v3(7.5, 3.2, 3.9), Kit.Shade(WARM, 0.04), named(`Finger{finger}`, LOOSE))
		part:SetAttribute("Home", part.CFrame)
		part:SetAttribute("Knuckle", root * CFrame.new(long / 2, 0, 0))
	end
	local thumb = palm * CFrame.new(-2, 2.4, -13) * CFrame.Angles(0.5, 0.5, 0)
	Kit.Box(folder, thumb, v3(11, 3.8, 4.6), WARM, LOOSE)
	Kit.Ball(folder, (palm * CFrame.new(-4, 3.6, 4)).Position, 2.4, Palette.Moss, FUZZ)
	-- The three stones: where they lie, and where they belong (unseen until they are brought)
	local tones = { Color3.fromRGB(226, 150, 96), Color3.fromRGB(132, 176, 204), Color3.fromRGB(228, 208, 120) }
	local found = { 2, 4, 6 }
	for index = 1, 3 do
		local step = deed.Steps[found[index]]
		local at = Field.At(step.X, step.Z)
		Kit.Ball(folder, at + v3(0, 2.6, 0), 3.6, tones[index], named(`Lost{index}`, LOOSE))
		Kit.Drum(folder, at - v3(0, 0.7, 0), 6.5, 1.1, SOIL, LOOSE)
		for _ = 1, 2 do
			local angle = dice.Range(0, 6.28)
			Kit.Ball(
				folder,
				at + v3(math.cos(angle) * 6.5, 0.6, math.sin(angle) * 6.5),
				dice.Range(1.2, 1.9),
				GREY,
				LOOSE
			)
		end
		local home = palm * CFrame.new((index - 2) * 6.2 + 1, 5.6, (index % 2) * 4 - 2)
		Kit.Ball(
			folder,
			home.Position,
			3.3,
			tones[index],
			named(`Held{index}`, { Material = Enum.Material.Slate, Transparency = 1 })
		)
	end
end

-- A walled bed the size of a golem's foot, dry as dust, with a tiny people's sundial where a well should be.
local function rain(folder: Folder, _deed: Types.Deed, dice: Kit.Dice)
	runeStone(folder, 76, 1450, 0, dice)
	local middle = Field.At(100, 1450)
	Kit.Drum(folder, middle - v3(0, 0.6, 0), 14, 1.4, SOIL, named("Bed"))
	Kit.Drum(
		folder,
		middle - v3(0, 0.4, 0),
		12.5,
		1.4,
		Color3.fromRGB(110, 200, 255),
		named("Water", { Transparency = 1 })
	)
	for index = 1, 10 do
		local angle = index * math.pi / 5 + dice.Range(-0.08, 0.08)
		local at = Field.Frame(100 + math.cos(angle) * 15.5, 1450 + math.sin(angle) * 15.5, angle, 0)
		Kit.Box(
			folder,
			at * CFrame.new(0, 0.9, 0),
			v3(3.4, dice.Range(2.4, 3.6), 8.4),
			Kit.Shade(GREY, dice.Range(-0.06, 0.08)),
			LOOSE
		)
	end
	local blooms = { Color3.fromRGB(255, 214, 92), Color3.fromRGB(240, 130, 150), Color3.fromRGB(250, 246, 236) }
	for index = 1, 7 do
		local angle, far = index * 0.9, 3.5 + (index % 3) * 3
		local at = middle + v3(math.cos(angle) * far, 0, math.sin(angle) * far)
		-- Withered stalks; the client makes them stand up and bloom
		local stalk =
			Kit.Box(folder, CFrame.new(at + v3(0, 0.9, 0)), v3(0.5, 1.4, 0.5), SOIL, named(`Stalk{index}`, FUZZ))
		stalk:SetAttribute("Home", stalk.CFrame)
		Kit.Ball(folder, at + v3(0, 4.6, 0), 1.3, blooms[index % 3 + 1], named(`Bloom{index}`, { Transparency = 1 }))
	end
	local dial = Field.Frame(118, 1462, 0.4, 0)
	Kit.Drum(folder, dial.Position, 1.6, 0.8, WARM, LOOSE)
	Kit.Box(folder, dial * CFrame.new(0, 1.4, 0) * CFrame.Angles(0, 0, 0.6), v3(0.3, 1.8, 0.3), DARK, LOOSE)
end

return {
	RestRunner = runner,
	RestDigger = digger,
	RestGatherer = gatherer,
	RestRain = rain,
}
