--!strict
-- The Ember, who sleeps sitting on the red steps with a fire still in his chest, and what his kind left near him: a hearth
-- and a gate (Discoveries). Models: art/world/redsteps.py. He is one landmark that every player always has; his fire
-- breathes and his runes wake on each player's own screen (client/Hamlets/RedSteps finds "Heart" and "Runes" by name).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local Ember = require(ReplicatedStorage.Shared.Config.Areas.RedEmber)

local rgb = Color3.fromRGB
local SET = "WorldRedSteps"
local WHITE = Color3.new(1, 1, 1)
local FIRE = rgb(255, 122, 44)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- ships with Roblox

local RedEmber = {}

local SIZE = Ember.Size

-- What stops a golem, in studs of the model: middle, size. Both arms and legs are the same.
local MIDDLE = { { 0, 68, 12, 98, 148, 54 }, { 0, 152, -14, 52, 58, 50 } }
local SIDES = {
	{ 74, 96, -4, 42, 74, 52 },
	{ 65, 70, -46, 34, 28, 60 },
	{ 34, 46, -34, 36, 34, 70 },
	{ 43, 22, -68, 34, 46, 46 },
}

local function solid(folder: Instance, frame: CFrame, size: Vector3)
	Kit.Box(folder, frame, size, WHITE, { Name = "Solid", Collide = true, Transparency = 1 })
end

-- Thin grey smoke that drifts off over the point `at`. `wide` is how thick it is where it begins.
function RedEmber.Smoke(folder: Instance, at: Vector3, wide: number, long: number)
	local holder = Kit.Box(folder, CFrame.new(at), Vector3.one, WHITE, { Name = "Smoke", Transparency = 1 })
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = SMOKE
	smoke.Rate = 2.4
	smoke.Lifetime = NumberRange.new(long * 0.8, long)
	smoke.Speed = NumberRange.new(wide * 1.6, wide * 2.2)
	smoke.SpreadAngle = Vector2.new(7, 7)
	smoke.Acceleration = Vector3.new(wide * 0.16, 0, -wide * 0.08)
	smoke.RotSpeed = NumberRange.new(-12, 12)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.Color = ColorSequence.new(rgb(214, 190, 176), rgb(232, 218, 206))
	smoke.Size = NumberSequence.new(wide, wide * 4)
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.75),
		NumberSequenceKeypoint.new(0.25, 0.62),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Parent = holder
end

function RedEmber.Build(folder: Folder)
	local ember = Field.Landmark(folder, "Ember")
	local base = Ember.Frame
	for _, piece in { "EmberBody", "EmberArms", "EmberHead" } do
		Models.Place(ember, SET, piece, base, SIZE, { Shadow = true })
	end
	local heart = Models.Place(ember, SET, "EmberHeart_glow", base, SIZE, { Name = "Heart" })
	local glow = Instance.new("PointLight")
	glow.Name = "HeartLight"
	glow.Color = FIRE
	glow.Range = 56
	glow.Brightness = 1.6
	glow.Parent = heart
	local runes = Models.Place(ember, SET, "EmberRunes_glow", base, SIZE, { Name = "Runes", Tint = Ember.Asleep })
	runes.Material = Enum.Material.Plaster
	local function box(x: number, row: { number })
		solid(
			ember,
			base * CFrame.new(x * SIZE, row[2] * SIZE, row[3] * SIZE),
			Vector3.new(row[4], row[5], row[6]) * SIZE
		)
	end
	for _, row in MIDDLE do
		box(row[1], row)
	end
	for _, row in SIDES do
		box(row[1], row)
		box(-row[1], row)
	end
	-- From behind his collar bones
	RedEmber.Smoke(ember, (base * CFrame.new(-40 * SIZE, 134 * SIZE, 4)).Position, 5, 9)
	RedEmber.Smoke(ember, (base * CFrame.new(36 * SIZE, 134 * SIZE, 8)).Position, 6, 11)
end

-- A giants' fireplace. The ash is cold, but the stones are warm at night.
function RedEmber.Hearth(folder: Folder, base: CFrame, _dice: Kit.Dice)
	Models.Place(folder, SET, "Hearth", base, 1.25, { Shadow = true })
	for stone = 1, 10 do
		if stone % 2 == 0 then
			local angle = stone * math.pi / 5
			local at = base * CFrame.new(math.cos(angle) * 32, 3, math.sin(angle) * 32)
			solid(folder, at, Vector3.new(13, 12, 13))
		end
	end
	for _, side in { -1, 1 } do
		solid(folder, base * CFrame.new(side * 34, 20, 7), Vector3.new(13, 48, 12))
	end
end

-- Two piers and the stone over them, wide enough for the largest golem. Its front is the road that goes through.
function RedEmber.Gate(folder: Folder, base: CFrame, _dice: Kit.Dice)
	local frame = CFrame.lookAt(base.Position, base.Position + Vector3.new(0.1, 0, -1))
	Models.Place(folder, SET, "GiantGate", frame, 1.12, { Shadow = true })
	for _, side in { -1, 1 } do
		solid(folder, frame * CFrame.new(side * 38, 36, 0), Vector3.new(23, 78, 21))
	end
	solid(folder, frame * CFrame.new(0, 88.5, 0), Vector3.new(106, 20, 22))
end

return table.freeze(RedEmber)
