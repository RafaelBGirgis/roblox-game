--!strict
-- SeasonController: gentle falling particles (leaves, snow, petals, sun motes) around the camera while a
-- seasonal event runs (workspace attribute "SeasonEvent", see SeasonConfig). Cosmetic, client-only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SeasonConfig = require(Shared.Config.SeasonConfig)

local SeasonController = {}

local StateController: any
local emitterPart: Part
local emitter: ParticleEmitter

local BASE_RATE = 28

local function apply()
	local event = SeasonConfig.ById[workspace:GetAttribute("SeasonEvent") :: any]
	if event == nil then
		emitter.Enabled = false
		return
	end
	local keypoints = {}
	local count = #event.ParticleColors
	for i, color in event.ParticleColors do
		table.insert(keypoints, ColorSequenceKeypoint.new(if count == 1 then 0 else (i - 1) / (count - 1), color))
	end
	if count == 1 then
		table.insert(keypoints, ColorSequenceKeypoint.new(1, event.ParticleColors[1]))
	end
	emitter.Color = ColorSequence.new(keypoints)
	emitter.Size = NumberSequence.new(event.ParticleSize)
	emitter.Speed = NumberRange.new(event.FallSpeed * 0.8, event.FallSpeed * 1.2)
	emitter.RotSpeed = if event.Spin then NumberRange.new(-120, 120) else NumberRange.new(0)
	emitter.Lifetime = NumberRange.new(30 / event.FallSpeed, 45 / event.FallSpeed)
	local state = StateController.State
	local reduce = state ~= nil and state.Settings.ReduceMotion == true
	emitter.Rate = if reduce then BASE_RATE / 3 else BASE_RATE
	emitter.Enabled = true
end

function SeasonController.Init(_self: any, controllers: any)
	StateController = controllers.StateController
end

function SeasonController.Start(_self: any)
	emitterPart = Instance.new("Part")
	emitterPart.Name = "SeasonEmitter"
	emitterPart.Size = Vector3.new(140, 1, 140)
	emitterPart.Transparency = 1
	emitterPart.Anchored = true
	emitterPart.CanCollide = false
	emitterPart.CanQuery = false
	emitterPart.CanTouch = false
	emitterPart.Parent = workspace.CurrentCamera

	emitter = Instance.new("ParticleEmitter")
	emitter.Name = "SeasonParticles"
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.SpreadAngle = Vector2.new(25, 25)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.1, 0.1),
		NumberSequenceKeypoint.new(0.9, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.LightEmission = 0.2
	emitter.Enabled = false
	emitter.Parent = emitterPart

	workspace:GetAttributeChangedSignal("SeasonEvent"):Connect(apply)
	StateController.Changed:Connect(apply)
	apply()

	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if camera then
			emitterPart.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 30, 0))
		end
	end)
end

return SeasonController
