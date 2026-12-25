--!strict
-- Dust along the ground and sparks, out of a few emitters that are used in turn.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CONFIG = require(ReplicatedStorage:WaitForChild("Shared").Config.JuiceConfig).Puffs

-- Both ship with Roblox
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

type Puff = { Part: Part, Dust: ParticleEmitter, Sparks: ParticleEmitter }

local Puffs = {}

local pool: { Puff } = {}
local turn = 0
local home: Folder? = nil

local function emitter(texture: string, seconds: { number }, parent: Instance): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Texture = texture
	made.Enabled = false
	made.Lifetime = NumberRange.new(seconds[1], seconds[2])
	made.Rotation = NumberRange.new(0, 360)
	made.Parent = parent
	return made
end

local function make(): Puff
	local folder = home
	if folder == nil then
		folder = Instance.new("Folder");
		(folder :: Folder).Name = "Juice";
		(folder :: Folder).Parent = workspace
		home = folder
	end
	local part = Instance.new("Part")
	part.Name = "Puff"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = folder

	local dust = emitter(SMOKE, CONFIG.DustSeconds, part)
	dust.Shape = Enum.ParticleEmitterShape.Disc
	dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	dust.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	dust.EmissionDirection = Enum.NormalId.Top
	dust.Drag = 4
	dust.RotSpeed = NumberRange.new(-40, 40)
	dust.LightInfluence = 1
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, CONFIG.DustClear[1]),
		NumberSequenceKeypoint.new(0.4, CONFIG.DustClear[2]),
		NumberSequenceKeypoint.new(1, 1),
	})

	local sparks = emitter(SPARK, CONFIG.SparkSeconds, part)
	sparks.SpreadAngle = Vector2.new(CONFIG.SparkSpread, CONFIG.SparkSpread)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Drag = 2.5
	sparks.LightEmission = CONFIG.SparkGlow
	sparks.LightInfluence = 0
	sparks.RotSpeed = NumberRange.new(-180, 180)
	sparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.6, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	return { Part = part, Dust = dust, Sparks = sparks }
end

local function nextPuff(): Puff
	turn = turn % CONFIG.Pool + 1
	local puff = pool[turn]
	if puff == nil or puff.Part.Parent == nil then
		puff = make()
		pool[turn] = puff
	end
	return puff
end

-- `place`: the ground it happens on, its UpVector away from it. `size` in studs: how wide the thing is.
function Puffs.Burst(place: CFrame, size: number, dust: number, sparks: number, dustColor: Color3?, sparkColor: Color3?)
	if dust < 1 and sparks < 1 then
		return
	end
	local puff = nextPuff()
	puff.Part.Size = Vector3.new(size, math.max(0.05, size * 0.1), size)
	puff.Part.CFrame = place
	if dust >= 1 then
		local speed = size * CONFIG.DustSpeed
		puff.Dust.Color = ColorSequence.new(dustColor or CONFIG.Color)
		puff.Dust.Speed = NumberRange.new(speed * 0.5, speed)
		puff.Dust.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, size * CONFIG.DustSize * 0.35),
			NumberSequenceKeypoint.new(1, size * CONFIG.DustSize),
		})
		puff.Dust.ZOffset = size * CONFIG.DustFront
		puff.Dust:Emit(math.floor(dust))
	end
	if sparks >= 1 then
		local speed = size * CONFIG.SparkSpeed
		puff.Sparks.Color = ColorSequence.new(sparkColor or Color3.new(1, 1, 1))
		puff.Sparks.Speed = NumberRange.new(speed * 0.4, speed)
		puff.Sparks.Acceleration = Vector3.new(0, -speed * CONFIG.SparkFall, 0)
		puff.Sparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, size * CONFIG.SparkSize),
			NumberSequenceKeypoint.new(1, size * CONFIG.SparkSize * 0.2),
		})
		puff.Sparks.ZOffset = size * CONFIG.SparkFront
		puff.Sparks:Emit(math.floor(sparks))
	end
end

return table.freeze(Puffs)
