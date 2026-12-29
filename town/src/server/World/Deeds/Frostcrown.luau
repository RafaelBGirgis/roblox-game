--!strict
-- What stands at the deeds of the Frostcrown, for everybody: four watch fires on the ridge, two old shafts behind slid snow, the
-- herders' fire and the road house in the ice, and the masons' cairn at the pass. What changes while a deed goes on has a
-- name, and client/Deeds/Frostcrown moves it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Config.Deeds.Types)
local Kit = require(script.Parent.Parent.Kit)
local FrostThings = require(script.Parent.Parent.Places.FrostThings)

local rgb = Color3.fromRGB
local FIRE = rgb(255, 150, 60)
local COLD_WINDOW = rgb(112, 118, 140)
local DULL_RUNE = rgb(108, 104, 96)
local ASH = rgb(70, 62, 66)
local put, facing = FrostThings.Put, FrostThings.Facing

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

local builders: { [string]: (folder: Folder, deed: Types.Deed, dice: Kit.Dice) -> () } = {}

-- Beside each circle a stone bowl, seen from far down the slope
function builders.FrostcrownBeacons(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	for number, step in deed.Steps do
		local frame = facing(step.X + 38, step.Z + 8, step.X, step.Z, 7)
		put(folder, "Bowl", frame, 0.9)
		FrostThings.Solid(folder, frame * CFrame.new(0, 11, 0), Vector3.new(12, 24, 12))
		local rim = frame.Position + Vector3.new(0, 23.4, 0)
		put(folder, "Embers", CFrame.new(rim), 0.9, { Name = `Ash{number}`, Tint = ASH })
		flame(folder, `Flame{number}`, rim + Vector3.new(0, 1.4, 0), 15)
	end
end

-- An old shaft whose mouth lies behind snow that came down; amethysts show when it is gone
function builders.FrostcrownShake(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	for number, step in deed.Steps do
		local frame = facing(step.X - 6, step.Z - 46, step.X, step.Z, 6)
		put(folder, "Adit", frame, 1)
		FrostThings.Solid(folder, frame * CFrame.new(0, 12, 10), Vector3.new(38, 28, 20))
		put(folder, "Gem", frame * CFrame.new(-7, 0, -9), 0.5, { Name = `Gem{number}`, Tint = rgb(190, 164, 255) })
		put(folder, "Snowslide", frame * CFrame.new(0, -1, -5), 0.9, { Name = `Snow{number}` })
	end
end

function builders.FrostcrownEmber(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	-- The herders' fire, by the river
	local pit = deed.Steps[1]
	local foot = facing(pit.X - 14, pit.Z + 36, pit.X, pit.Z, 8)
	put(folder, "FirePit", foot, 0.8)
	put(folder, "Heart_glow", foot * CFrame.new(0, 1.4, 0), 0.7, { Name = "PitEmber" })

	-- The road house in its block of ice. Its windows are a part of their own, since they go warm.
	local step = deed.Steps[2]
	local base = facing(step.X + 40, step.Z - 2, step.X, step.Z, 9)
	local house = put(folder, "HouseTall", base, 1.3, { Shadow = true })
	FrostThings.Solid(folder, base * CFrame.new(0, 8, 0), Vector3.new(12, 16, 14))
	local window = house:FindFirstChild("Glow")
	if window and window:IsA("BasePart") then
		window.Name = "Window"
		window.Color = COLD_WINDOW
		window.Parent = folder
	end
	local chimney = base * Vector3.new(-2.6, 23.5, 2.7)
	put(folder, "Puff", CFrame.new(chimney), 0.5, { Name = "Smoke", Transparency = 1 })
	put(folder, "Puff", CFrame.new(chimney + Vector3.new(1.5, 5, 1)), 0.8, { Name = "Smoke", Transparency = 1 })
	put(
		folder,
		"IceBlock",
		base * CFrame.new(0, -1, 0),
		Vector3.new(0.72, 0.62, 0.78),
		{ Name = "Ice", Transparency = 0.35 }
	)
	local glow = Instance.new("PointLight")
	glow.Name = "Warm"
	glow.Color = FIRE
	glow.Range = 44
	glow.Brightness = 0
	glow.Parent = house
end

-- Stones that lie ready, and the cairn that is not there yet: "Cairn1" to "Cairn4" in the order they are laid
function builders.FrostcrownSnowman(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	local foot = facing(step.X + 42, step.Z + 4, step.X, step.Z, 7)
	local function hidden(model: string, order: number, off: Vector3, tint: Color3?)
		put(folder, model, foot * CFrame.new(off), 1, { Name = `Cairn{order}`, Transparency = 1, Tint = tint })
	end
	hidden("CairnFoot", 1, Vector3.zero)
	hidden("CairnMiddle", 2, Vector3.new(0, 6, 0))
	hidden("CairnTop", 3, Vector3.new(0, 14, 0))
	hidden("CairnRune", 4, Vector3.new(0, 7.2, -8.9), DULL_RUNE)
	for index = 1, 4 do
		local at = (foot * CFrame.new(-17 + dice.Range(-1, 1), 0, index * 7 - 16)).Position
		FrostThings.Boulder(folder, at.X, at.Z, dice.Range(0.24, 0.34), dice)
	end
	put(folder, "Cart", facing(step.X + 50, step.Z - 14, step.X, step.Z, 3), 1.2)
end

return builders
