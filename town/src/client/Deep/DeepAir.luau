--!strict
-- What one breathes and hears on a level: specks in the air around the camera, and sounds from somewhere in the dark.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)

local DeepAreas = require(script.Parent.DeepAreas)

local WIDE, HIGH = 120, 50 -- of the cloud of specks
local SHARE: { [string]: number } = { High = 1, Medium = 0.6, Low = 0.25 }

local DeepAir = {}

local holder: Part? = nil
local level = 0
local clock = 0
local nextAt: { number } = {}
local random = Random.new()

function DeepAir.Clear()
	if holder then
		holder:Destroy()
		holder = nil
	end
	level = 0
end

function DeepAir.Enter(number: number, quality: "High" | "Medium" | "Low")
	DeepAir.Clear()
	level = number
	clock = 0
	table.clear(nextAt)
	local area = DeepAreas.Of(number)
	for index, murmur in if area and area.Murmurs then area.Murmurs else {} do
		nextAt[index] = random:NextNumber(2, murmur.Every[2])
	end
	local config = DeepConfig.Levels[number]
	local air = if config then config.Air else nil
	if air == nil then
		return
	end
	local part = Instance.new("Part")
	part.Name = "DeepAir"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(WIDE, HIGH, WIDE)
	local specks = Instance.new("ParticleEmitter")
	specks.Color = ColorSequence.new(air.Color)
	specks.Size = NumberSequence.new(air.Size)
	specks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.25),
		NumberSequenceKeypoint.new(0.75, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	specks.LightEmission = air.Glow
	specks.LightInfluence = 1 - air.Glow
	specks.Lifetime = NumberRange.new(4, 7)
	specks.Rate = air.Rate * SHARE[quality]
	specks.Speed = NumberRange.new(math.abs(air.Rise) * 0.6, math.abs(air.Rise))
	specks.EmissionDirection = if air.Rise < 0 then Enum.NormalId.Bottom else Enum.NormalId.Top
	specks.SpreadAngle = Vector2.new(35, 35)
	specks.Shape = Enum.ParticleEmitterShape.Box
	specks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	specks.Parent = part
	part.Parent = workspace
	holder = part
end

-- `play` as SoundController.Play.
function DeepAir.Step(dt: number, play: (name: string, loudness: number?) -> ())
	clock += dt
	local camera = workspace.CurrentCamera
	if holder and camera then
		holder.CFrame = CFrame.new(camera.CFrame.Position + camera.CFrame.LookVector * WIDE * 0.35)
	end
	local area = DeepAreas.Of(level)
	for index, murmur in if area and area.Murmurs then area.Murmurs else {} do
		if clock >= (nextAt[index] or 0) then
			nextAt[index] = clock + random:NextNumber(murmur.Every[1], murmur.Every[2])
			play(murmur.Sound, murmur.Loud * random:NextNumber(0.6, 1))
		end
	end
end

return table.freeze(DeepAir)
