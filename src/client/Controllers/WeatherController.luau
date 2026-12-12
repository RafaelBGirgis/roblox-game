--!strict
-- WeatherController: local weather visuals that follow the camera (rain, snow, golden motes) and a
-- colour tint per weather. Reads the workspace Weather attribute set by the server.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local WeatherController = {}

local emitterPart: Part
local emitters: { [string]: ParticleEmitter } = {}
local tint: ColorCorrectionEffect

local TINTS: { [string]: { TintColor: Color3, Saturation: number, Brightness: number } } = {
	Clear = { TintColor = Color3.new(1, 1, 1), Saturation = 0.1, Brightness = 0 },
	Rain = { TintColor = Color3.fromRGB(200, 215, 240), Saturation = -0.15, Brightness = -0.05 },
	Snow = { TintColor = Color3.fromRGB(225, 240, 255), Saturation = -0.1, Brightness = 0.03 },
	Gold = { TintColor = Color3.fromRGB(255, 235, 190), Saturation = 0.25, Brightness = 0.03 },
}

local function makeEmitter(name: string, props: { [string]: any }): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Enabled = false
	emitter.EmissionDirection = Enum.NormalId.Bottom
	for key, value in props do
		(emitter :: any)[key] = value
	end
	emitter.Parent = emitterPart
	return emitter
end

local function apply()
	local weather = workspace:GetAttribute("Weather")
	local id = if typeof(weather) == "string" then weather else "Clear"
	for name, emitter in emitters do
		emitter.Enabled = name == id
	end
	local target = TINTS[id] or TINTS.Clear
	TweenService:Create(tint, TweenInfo.new(3), target):Play()
end

function WeatherController.Start(_self: any)
	emitterPart = Instance.new("Part")
	emitterPart.Name = "WeatherEmitter"
	emitterPart.Size = Vector3.new(120, 1, 120)
	emitterPart.Transparency = 1
	emitterPart.Anchored = true
	emitterPart.CanCollide = false
	emitterPart.CanQuery = false
	emitterPart.CanTouch = false
	emitterPart.Parent = workspace.CurrentCamera

	emitters.Rain = makeEmitter("Rain", {
		Rate = 500,
		Lifetime = NumberRange.new(0.9, 1.1),
		Speed = NumberRange.new(70, 80),
		Size = NumberSequence.new(0.12),
		Squash = NumberSequence.new(-3),
		Color = ColorSequence.new(Color3.fromRGB(180, 210, 255)),
		Transparency = NumberSequence.new(0.35),
		LightEmission = 0.2,
		Orientation = Enum.ParticleOrientation.FacingCameraWorldUp,
	})
	emitters.Snow = makeEmitter("Snow", {
		Rate = 160,
		Lifetime = NumberRange.new(5, 7),
		Speed = NumberRange.new(6, 9),
		SpreadAngle = Vector2.new(15, 15),
		Size = NumberSequence.new(0.35),
		Color = ColorSequence.new(Color3.new(1, 1, 1)),
		Transparency = NumberSequence.new(0.1),
		RotSpeed = NumberRange.new(-40, 40),
	})
	emitters.Gold = makeEmitter("Gold", {
		Rate = 80,
		Lifetime = NumberRange.new(4, 6),
		Speed = NumberRange.new(3, 6),
		SpreadAngle = Vector2.new(40, 40),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(0.5, 0.35),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Color = ColorSequence.new(Color3.fromRGB(255, 215, 90)),
		LightEmission = 1,
	})

	tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "WeatherTint"
	tint.Parent = Lighting

	workspace:GetAttributeChangedSignal("Weather"):Connect(apply)
	apply()

	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if camera then
			emitterPart.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 35, 0))
		end
	end)
end

return WeatherController
