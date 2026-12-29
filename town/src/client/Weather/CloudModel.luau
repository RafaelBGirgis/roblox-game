--!strict
-- The rain cloud: a flat bank of soft grey smoke over the area it rains on, in one invisible part that WeatherController moves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

export type CloudPart = { Part: Part, Offset: CFrame }

local CloudModel = {}

local WIDE = 130 / 90 -- of the radius it rains in
local LIFT = 8 -- over the middle that Shared/World/Weather gives

function CloudModel.Build(parent: Instance): { CloudPart }
	local across = WorldConfig.RainValley.CloudRadius * WIDE
	local puff = across / 130 -- the sizes below are for a cloud that wide
	local part = Instance.new("Part")
	part.Name = "Cloud"
	part.Size = Vector3.new(across, 14 * puff, across)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Parent = parent

	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds" -- ships with Roblox
	smoke.LockedToPart = true
	smoke.Shape = Enum.ParticleEmitterShape.Disc
	smoke.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 57 * puff),
		NumberSequenceKeypoint.new(1, 73 * puff),
	})
	smoke.Speed = NumberRange.new(0.3)
	smoke.Lifetime = NumberRange.new(14, 18)
	smoke.Rate = 2.5
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-2, 2)
	smoke.LightInfluence, smoke.LightEmission = 1, 0
	smoke.Color = ColorSequence.new(Color3.fromRGB(176, 178, 182))
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.72),
		NumberSequenceKeypoint.new(0.8, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Parent = part
	smoke:Emit(35) -- there at once
	return { { Part = part, Offset = CFrame.new(0, LIFT, 0) } }
end

return table.freeze(CloudModel)
