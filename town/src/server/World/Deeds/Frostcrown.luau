--!strict
-- What stands at the deeds of the Frostcrown, for everybody: cold fire bowls, snow heaps over gems, a fire pit and a hut
-- in ice, and the sculptors' stand. What changes while a deed goes on has a name, and client/Deeds/Frostcrown moves it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Config.Deeds.Types)
local Field = require(script.Parent.Parent.Field)
local Kit = require(script.Parent.Parent.Kit)
local Palette = require(script.Parent.Parent.Palette)

local rgb = Color3.fromRGB
local STONE = rgb(150, 156, 176)
local STONE_DARK = rgb(112, 118, 140)
local WOOD = rgb(146, 98, 64)
local FIRE = rgb(255, 150, 60)
local FIRE_CORE = rgb(255, 226, 120)
local RED = rgb(226, 84, 70)
local ICE = rgb(170, 228, 250)
local SNOW_HEAP = rgb(214, 232, 252) -- a little blue, so that it shows on the snow
local NEON: Kit.Props = { Material = Enum.Material.Neon }

-- The foot of a thing that stands level on a slope: the lowest ground under it, so nothing hangs in the air.
local function footAt(x: number, z: number, radius: number): Vector3
	local at = Field.At(x, z)
	local low = at.Y
	for turn = 0, 7 do
		local angle = turn * math.pi / 4
		low = math.min(low, Field.At(x + math.cos(angle) * radius, z + math.sin(angle) * radius).Y)
	end
	return Vector3.new(x, low, z)
end

-- A flame that is not burning yet: there, but not to be seen.
local function flame(folder: Instance, name: string, center: Vector3, radius: number)
	local outer =
		Kit.Ball(folder, center, radius, FIRE, { Name = name, Material = Enum.Material.Neon, Transparency = 1 })
	Kit.Ball(folder, center + Vector3.new(0, radius * 0.5, 0), radius * 0.6, FIRE_CORE, {
		Name = name .. "Core",
		Material = Enum.Material.Neon,
		Transparency = 1,
	})
	local light = Instance.new("PointLight")
	light.Color = FIRE
	light.Range = 50
	light.Brightness = 0
	light.Parent = outer
end

-- A tall fire bowl on a stone foot, seen from far down the slope. 7 parts.
local function bowl(folder: Instance, number: number, x: number, z: number, tall: number)
	local foot = footAt(x, z, 9)
	Kit.Drum(folder, foot - Vector3.new(0, 2, 0), 9, 6, STONE_DARK)
	Kit.Drum(folder, foot + Vector3.new(0, 4, 0), 5, tall, STONE)
	Kit.Drum(folder, foot + Vector3.new(0, tall + 4, 0), 10, 4, RED)
	Kit.Drum(folder, foot + Vector3.new(0, tall + 7.5, 0), 8.5, 1.2, rgb(70, 62, 66), { Name = `Ash{number}` })
	local top = foot + Vector3.new(0, tall + 9, 0)
	Kit.Beam(folder, top + Vector3.new(-6, 0, -2), top + Vector3.new(6, 1.5, 2), 2.6, WOOD)
	flame(folder, `Flame{number}`, top + Vector3.new(0, 7, 0), 8)
end

-- A round heap of snow with gems under it. 8 parts.
local function heap(folder: Instance, number: number, x: number, z: number, dice: Kit.Dice)
	local foot = footAt(x + 44, z, 12) -- beside the middle, so the golem stomps next to it and not inside
	Kit.Drum(folder, foot - Vector3.new(0, 3, 0), 15, 5, STONE_DARK)
	for index = 1, 5 do
		local angle = index * 1.26 + dice.Range(-0.2, 0.2)
		local out = if index == 5 then 0 else 7
		local high = if index == 5 then 27 else dice.Range(7, 11) -- the tall one glitters out of the snow
		local color = Palette.Crystals[1 + index % 2]
		local gem = Kit.Box(
			folder,
			CFrame.new(foot + Vector3.new(math.cos(angle) * out, high / 2, math.sin(angle) * out))
				* CFrame.Angles(dice.Range(-0.25, 0.25), angle, dice.Range(-0.25, 0.25)),
			Vector3.new(4.5, high, 4.5),
			color,
			{ Name = `Gem{number}`, Material = Enum.Material.Glass, Transparency = 0.15 }
		)
		gem:SetAttribute("Order", index)
	end
	Kit.Ball(folder, foot + Vector3.new(0, 6, 0), 17, SNOW_HEAP, { Name = `Snow{number}` })
	Kit.Ball(folder, foot + Vector3.new(9, 3, 8), 9, Kit.Shade(SNOW_HEAP, -0.05), { Name = `Snow{number}` })
end

local builders: { [string]: (folder: Folder, deed: Types.Deed, dice: Kit.Dice) -> () } = {}

function builders.FrostcrownBeacons(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	for number, step in deed.Steps do
		-- beside the way, uphill of each circle; each one taller than the last
		bowl(folder, number, step.X + 30, step.Z + 8, 14 + number * 3)
	end
end

function builders.FrostcrownShake(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	for number, step in deed.Steps do
		heap(folder, number, step.X, step.Z, dice)
	end
end

function builders.FrostcrownEmber(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	-- The fire pit: a ring of stones around a heap that always glows. 9 parts.
	local pit = deed.Steps[1]
	local foot = footAt(pit.X - 14, pit.Z + 34, 10) -- on the grass, clear of the pond east of here
	for index = 1, 6 do
		local angle = index * math.pi / 3
		Kit.Ball(folder, foot + Vector3.new(math.cos(angle) * 9, 1, math.sin(angle) * 9), 3.6, STONE)
	end
	Kit.Drum(folder, foot - Vector3.new(0, 3, 0), 8, 4.5, rgb(70, 62, 66))
	Kit.Ball(folder, foot + Vector3.new(0, 2, 0), 5, FIRE, NEON)
	Kit.Ball(
		folder,
		foot + Vector3.new(0, 5.5, 0),
		2.8,
		FIRE_CORE,
		{ Name = "PitEmber", Material = Enum.Material.Neon }
	)

	-- A tripod with a kettle over it and two puffs of smoke, so that the pit is seen from down the valley. 6 parts.
	local peak = foot + Vector3.new(0, 30, 0)
	for index = 1, 3 do
		local angle = index * math.pi * 2 / 3 + 0.5
		Kit.Beam(folder, foot + Vector3.new(math.cos(angle) * 13, 0, math.sin(angle) * 13), peak, 1.4, WOOD)
	end
	Kit.Ball(folder, foot + Vector3.new(0, 15, 0), 4.5, RED)
	Kit.Ball(folder, peak + Vector3.new(2, 8, 1), 5, Palette.Cloud, { Transparency = 0.3 })
	Kit.Ball(folder, peak + Vector3.new(6, 19, 3), 7, Palette.Cloud, { Transparency = 0.45 })

	-- The hut in its block of ice. 11 parts.
	local hut = deed.Steps[2]
	local base = footAt(hut.X + 38, hut.Z - 6, 13)
	Kit.Drum(folder, base - Vector3.new(0, 3, 0), 14, 5, STONE_DARK)
	Kit.Drum(folder, base + Vector3.new(0, 2, 0), 10, 12, rgb(236, 208, 160))
	local roof = Kit.Ball(folder, base + Vector3.new(0, 15, 0), 11.5, RED)
	roof.Size = Vector3.new(25, 16, 25)
	Kit.Drum(folder, base + Vector3.new(5, 20, 0), 1.8, 7, STONE)
	Kit.Box(folder, CFrame.new(base + Vector3.new(-9.6, 6, 0)), Vector3.new(1.2, 7, 5), WOOD)
	for side = -1, 1, 2 do
		Kit.Box(
			folder,
			CFrame.new(base + Vector3.new(-7, 9, side * 7)) * CFrame.Angles(0, side * 0.78, 0),
			Vector3.new(1, 4, 4),
			STONE_DARK,
			{
				Name = "Window",
				Material = Enum.Material.Neon,
			}
		)
	end
	Kit.Ball(folder, base + Vector3.new(5, 31, 0), 3, Palette.Cloud, { Name = "Smoke", Transparency = 1 })
	Kit.Ball(folder, base + Vector3.new(7, 37, 1), 4, Palette.Cloud, { Name = "Smoke", Transparency = 1 })
	local ice = Kit.Ball(folder, base + Vector3.new(0, 10, 0), 17, ICE, {
		Name = "Ice",
		Material = Enum.Material.Glass,
		Transparency = 0.35,
	})
	ice.Size = Vector3.new(34, 40, 34)
	local glow = Instance.new("PointLight")
	glow.Name = "Warm"
	glow.Color = FIRE
	glow.Range = 44
	glow.Brightness = 0
	glow.Parent = roof
end

function builders.FrostcrownSnowman(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	-- The sculptors' stand: a round base with a ladder and a flag, and the snow golem that is not there yet. 13 parts.
	local step = deed.Steps[1]
	local foot = footAt(step.X + 42, step.Z + 4, 12)
	Kit.Drum(folder, foot - Vector3.new(0, 3, 0), 14, 5, STONE)
	Kit.Beam(folder, foot + Vector3.new(-13, 0, 6), foot + Vector3.new(-9, 24, 4), 1.2, WOOD)
	Kit.Beam(folder, foot + Vector3.new(-13, 0, 10), foot + Vector3.new(-9, 24, 8), 1.2, WOOD)
	Kit.Beam(folder, foot + Vector3.new(14, 0, -8), foot + Vector3.new(14, 30, -8), 1.2, WOOD)
	Kit.Box(folder, CFrame.new(foot + Vector3.new(14, 27, -4.5)), Vector3.new(0.6, 5, 7), RED)

	local hidden = function(name: string, order: number): Kit.Props
		return { Name = `Snowman{order}{name}`, Transparency = 1 }
	end
	local snow = Palette.Snow
	Kit.Ball(folder, foot + Vector3.new(0, 10, 0), 11, snow, hidden("Legs", 1))
	Kit.Ball(folder, foot + Vector3.new(0, 25, 0), 8.5, Kit.Shade(snow, -0.03), hidden("Belly", 2))
	Kit.Ball(folder, foot + Vector3.new(0, 37, 0), 6.5, snow, hidden("Head", 3))
	Kit.Beam(folder, foot + Vector3.new(-8, 26, 0), foot + Vector3.new(-17, 31, 2), 1.6, WOOD, hidden("Arm", 2))
	Kit.Beam(folder, foot + Vector3.new(8, 26, 0), foot + Vector3.new(17, 32, -2), 1.6, WOOD, hidden("Arm", 2))
	Kit.Drum(folder, foot + Vector3.new(0, 30.5, 0), 6.6, 2.4, RED, hidden("Scarf", 4))
	-- the nose is a stone, as the model's is
	Kit.Ball(folder, foot + Vector3.new(-6.6, 37, 0), 2.2, STONE_DARK, hidden("Nose", 4))
	Kit.Drum(folder, foot + Vector3.new(0, 42.5, 0), 5, 5, rgb(62, 58, 70), hidden("Hat", 4))
end

return builders
