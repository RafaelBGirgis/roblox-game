--!strict
-- What stands at the deeds of the Frostcrown, for everybody: cold fire bowls, snow heaps over gems, a fire pit and a hut
-- in ice, and the sculptors' stand. What changes while a deed goes on has a name, and client/Deeds/Frostcrown moves it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Config.Deeds.Types)
local Models = require(Shared.Models)
local Field = require(script.Parent.Parent.Field)
local Kit = require(script.Parent.Parent.Kit)

local rgb = Color3.fromRGB
local FIRE = rgb(255, 150, 60)
local SET = "WorldFrostcrown"
local WEST = CFrame.Angles(0, math.pi / 2, 0) -- the front looks to -X, where the golem stands
local GEMS = { rgb(120, 226, 255), rgb(206, 160, 255) }

local function put(folder: Instance, name: string, frame: CFrame, scale: number | Vector3, options: Models.Options)
	return Models.Place(folder, SET, name, frame, scale, options)
end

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

-- A flame that is not burning yet: there, but not to be seen. `foot` is where it touches the wood.
local function flame(folder: Instance, name: string, foot: Vector3, tall: number)
	local outer = put(folder, "Flame_glow", CFrame.new(foot), tall / 14, { Name = name, Transparency = 1 })
	put(folder, "Heart_glow", CFrame.new(foot + Vector3.new(0, 1, -tall * 0.14)), tall / 14, {
		Name = name .. "Core",
		Transparency = 1,
	})
	local light = Instance.new("PointLight")
	light.Color = FIRE
	light.Range = 50
	light.Brightness = 0
	light.Parent = outer
end

-- A tall fire bowl on a stone foot, seen from far down the slope.
local function bowl(folder: Instance, number: number, x: number, z: number, tall: number)
	local foot = footAt(x, z, 9)
	put(folder, "Bowl", CFrame.new(foot), Vector3.new(1, (tall + 8) / 28, 1), { Shadow = true })
	local rim = foot + Vector3.new(0, tall + 7, 0)
	put(folder, "Embers", CFrame.new(rim), 1, { Name = `Ash{number}`, Tint = rgb(70, 62, 66) })
	flame(folder, `Flame{number}`, rim + Vector3.new(0, 1.5, 0), 17)
end

-- A round heap of snow with gems under it; the tallest glitters out of the snow.
local function heap(folder: Instance, number: number, x: number, z: number)
	local foot = footAt(x + 44, z, 12) -- beside the middle, so the golem stomps next to it and not inside
	put(folder, "Boulder", CFrame.new(foot - Vector3.new(0, 1, 0)), Vector3.new(1.3, 0.25, 1.5), {})
	put(folder, "Gem", CFrame.new(foot), 1, { Name = `Gem{number}`, Tint = GEMS[number] or GEMS[1] })
	put(folder, "Heap", CFrame.new(foot - Vector3.new(0, 1, 0)), 1.05, { Name = `Snow{number}` })
end

local builders: { [string]: (folder: Folder, deed: Types.Deed, dice: Kit.Dice) -> () } = {}

function builders.FrostcrownBeacons(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	for number, step in deed.Steps do
		-- beside the way, uphill of each circle; each one taller than the last
		bowl(folder, number, step.X + 30, step.Z + 8, 14 + number * 3)
	end
end

function builders.FrostcrownShake(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	for number, step in deed.Steps do
		heap(folder, number, step.X, step.Z)
	end
end

function builders.FrostcrownEmber(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	-- The fire pit: a ring of stones round a heap that always glows, a kettle on three poles, and smoke that is seen from
	-- down the valley.
	local pit = deed.Steps[1]
	local foot = footAt(pit.X - 14, pit.Z + 34, 10) -- on the grass, clear of the pond east of here
	put(folder, "FirePit", CFrame.new(foot), 1, { Shadow = true })
	put(folder, "Heart_glow", CFrame.new(foot + Vector3.new(0, 3, -2)), 0.8, { Name = "PitEmber" })
	put(folder, "Puff", CFrame.new(foot + Vector3.new(2, 38, 1)), 1.7, { Transparency = 0.3 })
	put(folder, "Puff", CFrame.new(foot + Vector3.new(6, 49, 3)) * CFrame.Angles(0, 2, 0), 2.3, { Transparency = 0.45 })

	-- The hut in its block of ice. Its windows are parts of their own, since they go warm.
	local hut = deed.Steps[2]
	local base = footAt(hut.X + 38, hut.Z - 6, 13)
	local house = put(folder, "Hut", CFrame.new(base + Vector3.new(0, 1, 0)) * WEST, 2.1, { Shadow = true })
	local window = house:FindFirstChild("Glow")
	if window and window:IsA("BasePart") then
		window.Name = "Window"
		window.Color = rgb(112, 118, 140)
		window.Parent = folder
	end
	local chimney = base + Vector3.new(2.5, 30, -4.4)
	put(folder, "Puff", CFrame.new(chimney), 1, { Name = "Smoke", Transparency = 1 })
	put(folder, "Puff", CFrame.new(chimney + Vector3.new(2, 6.5, 1)), 1.4, { Name = "Smoke", Transparency = 1 })
	put(folder, "IceBlock", CFrame.new(base), 1, { Name = "Ice", Transparency = 0.35 })
	local glow = Instance.new("PointLight")
	glow.Name = "Warm"
	glow.Color = FIRE
	glow.Range = 44
	glow.Brightness = 0
	glow.Parent = house
end

function builders.FrostcrownSnowman(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	-- The sculptors' stand with a ladder and a flag, and the snow golem that is not there yet.
	local step = deed.Steps[1]
	local foot = footAt(step.X + 42, step.Z + 4, 12)
	put(folder, "Stand", CFrame.new(foot) * WEST, 1, { Shadow = true })
	local function hidden(model: string, order: number, high: number)
		put(folder, model, CFrame.new(foot + Vector3.new(0, high, 0)) * WEST, 1, {
			Name = `Snowman{order}{model}`,
			Transparency = 1,
		})
	end
	hidden("SnowLegs", 1, 1.5)
	hidden("SnowBelly", 2, 25)
	hidden("SnowHead", 3, 38)
	hidden("SnowDress", 4, 32.5)
end

return builders
