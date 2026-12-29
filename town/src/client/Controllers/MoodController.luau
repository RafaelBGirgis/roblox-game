--!strict
-- The air changes softly as this player walks from area to area (Shared/World/Mood, Config/MoodConfig). It only touches the
-- Atmosphere, which the server sets once, and a colour effect of its own: sun and time of day stay the server's, night and
-- rain clouds the WeatherController's. Nothing of it shows inside a golem, in the mine or on Battle Isle.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FieldConfig = require(Shared.Config.FieldConfig)
local Mood = require(Shared.World.Mood)
local MoodConfig = require(Shared.Config.MoodConfig)

local FieldSky = require(script.Parent.Parent:WaitForChild("War").FieldSky)
local Settings = require(script.Parent.Parent.Ui.Settings)

local player = Players.LocalPlayer

local MoodController = { Priority = 61 }

local townStore: any = nil
local air: Atmosphere? = nil
local grade: ColorCorrectionEffect
local clouds: Clouds
local source: Part
local drizzle: ParticleEmitter
local goal: MoodConfig.Mood = MoodConfig.Neutral
local now: MoodConfig.Mood = MoodConfig.Neutral
local wait = 0
local lastField: string? = nil

local function isInside(): boolean
	return townStore ~= nil and townStore.IsHero() == true
end

local function buildDrizzle()
	source = Instance.new("Part")
	source.Name = "Drizzle"
	source.Size = Vector3.new(120, 1, 120)
	source.Transparency = 1
	source.Anchored = true
	source.CanCollide, source.CanQuery, source.CanTouch, source.CastShadow = false, false, false, false
	drizzle = Instance.new("ParticleEmitter")
	drizzle.Texture = "rbxasset://textures/particles/sparkles_main.dds" -- ships with Roblox
	drizzle.EmissionDirection = Enum.NormalId.Bottom
	drizzle.Orientation = Enum.ParticleOrientation.VelocityParallel
	drizzle.Speed = NumberRange.new(46, 58)
	drizzle.Lifetime = NumberRange.new(1.1)
	drizzle.Size = NumberSequence.new(0.5)
	drizzle.Squash = NumberSequence.new(-2.4) -- below 0 stretches a drop along the way it falls
	drizzle.Rotation, drizzle.RotSpeed = NumberRange.new(0), NumberRange.new(0)
	drizzle.LightEmission, drizzle.LightInfluence = 0, 1
	drizzle.Color = ColorSequence.new(Color3.fromRGB(214, 224, 226) :: Color3)
	drizzle.Transparency = NumberSequence.new(0.55)
	drizzle.Rate = 0
	drizzle.Parent = source
	source.Parent = workspace
end

local function show(mood: MoodConfig.Mood)
	if air then
		air.Density, air.Offset, air.Haze, air.Glare = mood.Density, mood.Offset, mood.Haze, mood.Glare
		air.Color, air.Decay = mood.Color, mood.Decay
	end
	clouds.Cover, clouds.Density, clouds.Color = mood.Cover, mood.Thick, mood.Clouds
	grade.TintColor = mood.Tint
	grade.Saturation, grade.Contrast = mood.Saturation, mood.Contrast
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	FieldSky.Step(dt)
	if isInside() then
		-- The light in there is InsideLight's; outside goes on from where it was
		grade.Enabled = false
		drizzle.Rate = 0
		return
	end
	grade.Enabled = true
	wait -= dt
	if wait <= 0 then
		wait = MoodConfig.AskSeconds
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			local field = FieldSky.Region()
			if field then
				-- A battlefield has the air of the place it is about
				local own = (MoodConfig.Moods :: any)[field] or MoodConfig.Neutral
				goal = if FieldSky.IsNight() then Mood.Between(MoodConfig.NightAir, own, MoodConfig.Night) else own
				if FieldSky.IsAbove() then
					-- The camera is far away: nothing of the air between
					local clear = table.clone(goal)
					clear.Density, clear.Haze, clear.Glare, clear.Drizzle = 0, 0, 0, 0
					clear.Saturation += FieldConfig.Above.Saturation
					clear.Contrast += FieldConfig.Above.Contrast
					goal = clear
				end
			else
				goal = Mood.At(root.Position, workspace:GetAttribute("IsNight") == true)
			end
			if field ~= lastField then
				lastField, now = field, goal -- one does not walk there
			end
			if root.Position.Y > MoodConfig.Above then
				now = goal -- down in the mine at once
			end
		end
	end
	now = Mood.Between(now, goal, 1 - math.exp(-dt / MoodConfig.Seconds))
	show(now)
	if camera then
		source.CFrame = CFrame.new(camera.CFrame.Position + camera.CFrame.LookVector * 40 + Vector3.new(0, 34, 0))
	end
	drizzle.Rate = if now.Drizzle > 0.3 then MoodConfig.DrizzleRate * now.Drizzle * Settings.Particles() else 0
end

function MoodController:Init(controllers: { [string]: any })
	townStore = controllers.TownStore
	grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "AreaMood"
	grade.Parent = Lighting
	clouds = Instance.new("Clouds")
	clouds.Parent = workspace.Terrain
	buildDrizzle()
end

function MoodController:Start()
	RunService.RenderStepped:Connect(step)
	local found = Lighting:WaitForChild("Atmosphere", 60)
	if found and found:IsA("Atmosphere") then
		air = found
	end
end

return MoodController
