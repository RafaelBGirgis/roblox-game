--!strict
-- SceneryController: the world around the play area, built locally on each client (no server cost,
-- no replication). A sea of clouds below, distant islands with waterfalls, floating rock spires,
-- circling bird flocks, drifting pollen / night fireflies, time-of-day colour grading, and a rainbow
-- after rain. Everything is cosmetic and built from Parts.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)

local SceneryController = {}

local StateController: any

local H = GameConfig.WorldHeight
local CLOUD_Y = H - 130
local folder: Folder
local rng = Random.new(20261126) -- same scenery for everyone

type Bird = { Body: Part, LeftWing: Part, RightWing: Part, Phase: number }
type Flock = { Center: Vector3, Radius: number, Height: number, Speed: number, Angle: number, Birds: { Bird } }
local flocks: { Flock } = {}
local optional: { Instance } = {} -- everything except the cloud sea; hidden on Low scenery
local sceneryHigh = true

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		(p :: any)[key] = value
	end
	if p.Parent == nil then
		p.Parent = folder
	end
	return p
end

local function ball(
	diameter: number,
	position: Vector3,
	color: Color3,
	material: Enum.Material?,
	parent: Instance?
): Part
	return part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * diameter,
		CFrame = CFrame.new(position),
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
		Parent = parent or folder,
	})
end

local function disc(
	diameter: number,
	height: number,
	center: Vector3,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): Part
	return part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = material,
		Parent = parent,
	})
end

-- A flat sea of puffy clouds far below the islands, so the sky has a floor.
local function buildCloudSea()
	local sea = Instance.new("Model")
	sea.Name = "CloudSea"
	for ring = 0, 6 do
		local radius = ring * 150
		local count = math.max(1, ring * 9)
		for i = 1, count do
			local angle = (i + rng:NextNumber() * 0.5) / count * math.pi * 2
			local r = radius + rng:NextNumber() * 90
			local size = 90 + rng:NextNumber() * 90
			local position =
				Vector3.new(math.cos(angle) * r, CLOUD_Y - size * 0.25 + rng:NextNumber() * 14, math.sin(angle) * r)
			local cloud = ball(
				size,
				position,
				Color3.new(1, 1, 1):Lerp(Color3.fromRGB(228, 236, 248), rng:NextNumber() * 0.6),
				Enum.Material.SmoothPlastic,
				sea
			)
			cloud.Transparency = 0.22
			-- Smaller puffs on top break up the round silhouettes so it reads as fluffy cloud.
			for _ = 1, 2 do
				local puffSize = size * (0.35 + rng:NextNumber() * 0.25)
				local offset = Vector3.new(rng:NextNumber() - 0.5, 0, rng:NextNumber() - 0.5) * size * 0.7
				local puff = ball(
					puffSize,
					position + offset + Vector3.new(0, size * 0.22, 0),
					Color3.new(1, 1, 1),
					Enum.Material.SmoothPlastic,
					sea
				)
				puff.Transparency = 0.3
			end
		end
	end
	sea.Parent = folder
end

-- A distant island: grass top, rocky underside, a few trees, optionally a waterfall into the clouds.
local function buildDistantIsland(position: Vector3, diameter: number, waterfall: boolean)
	local model = Instance.new("Model")
	model.Name = "DistantIsland"
	disc(diameter, 3, position + Vector3.new(0, -1.5, 0), Color3.fromRGB(112, 190, 96), Enum.Material.Grass, model)
	disc(
		diameter * 0.96,
		4,
		position + Vector3.new(0, -4.5, 0),
		Color3.fromRGB(128, 92, 64),
		Enum.Material.Ground,
		model
	)
	local depth = diameter * 0.55
	for i = 1, 4 do
		local t = i / 4
		ball(
			diameter * (0.9 - t * 0.6),
			position + Vector3.new(rng:NextNumber() * 4 - 2, -6 - depth * t, rng:NextNumber() * 4 - 2),
			Color3.fromRGB(118, 108, 100):Lerp(Color3.fromRGB(70, 64, 62), t),
			Enum.Material.Rock,
			model
		)
	end
	for _ = 1, math.floor(diameter / 18) + 1 do
		local angle = rng:NextNumber() * math.pi * 2
		local r = rng:NextNumber() * diameter * 0.35
		local base = position + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
		local height = 6 + rng:NextNumber() * 6
		disc(1.6, height, base + Vector3.new(0, height / 2, 0), Color3.fromRGB(120, 85, 60), Enum.Material.Wood, model)
		ball(
			6 + rng:NextNumber() * 3,
			base + Vector3.new(0, height + 1.5, 0),
			Color3.fromRGB(90, 170, 90),
			Enum.Material.Grass,
			model
		)
	end
	if waterfall then
		local angle = rng:NextNumber() * math.pi * 2
		local edge = position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * diameter * 0.47
		local fallHeight = edge.Y - CLOUD_Y
		local fall = part({
			Size = Vector3.new(9, fallHeight, 1.5),
			CFrame = CFrame.lookAt(edge, edge + Vector3.new(math.cos(angle), 0, math.sin(angle)))
				* CFrame.new(0, -fallHeight / 2, -0.8),
			Color = Color3.fromRGB(150, 210, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.35,
			Parent = model,
		})
		local mist = Instance.new("ParticleEmitter")
		mist.Rate = 6
		mist.Lifetime = NumberRange.new(2, 3)
		mist.Speed = NumberRange.new(2, 4)
		mist.SpreadAngle = Vector2.new(60, 60)
		mist.Size = NumberSequence.new(4, 10)
		mist.Transparency = NumberSequence.new(0.5, 1)
		mist.Color = ColorSequence.new(Color3.new(1, 1, 1))
		mist.EmissionDirection = Enum.NormalId.Bottom
		mist.Parent = fall
		-- A little pool where it leaves the island
		disc(
			5,
			0.4,
			edge + Vector3.new(0, 0.1, 0) - Vector3.new(math.cos(angle), 0, math.sin(angle)) * 2.5,
			Color3.fromRGB(120, 190, 255),
			Enum.Material.Glass,
			model
		)
	end
	model.Parent = folder
end

-- Tall floating rock spire with a snowy cap.
local function buildSpire(position: Vector3, height: number)
	local model = Instance.new("Model")
	model.Name = "Spire"
	local segments = 6
	for i = 0, segments - 1 do
		local t = i / segments
		local width = 30 * (1 - t * 0.75)
		disc(
			width,
			height / segments + 2,
			position + Vector3.new(0, t * height, 0),
			Color3.fromRGB(130, 120, 112):Lerp(Color3.fromRGB(160, 150, 142), t),
			Enum.Material.Rock,
			model
		)
	end
	ball(10, position + Vector3.new(0, height + 1, 0), Color3.fromRGB(245, 248, 255), Enum.Material.Snow, model)
	ball(22, position + Vector3.new(0, -8, 0), Color3.fromRGB(90, 82, 78), Enum.Material.Rock, model)
	model.Parent = folder
end

local function buildFlock(center: Vector3, radius: number, height: number, count: number): Flock
	local flock: Flock = {
		Center = center,
		Radius = radius,
		Height = height,
		Speed = 0.05 + rng:NextNumber() * 0.04,
		Angle = rng:NextNumber() * math.pi * 2,
		Birds = {},
	}
	for i = 1, count do
		local color = Color3.fromRGB(60, 60, 75)
		local body = part({ Size = Vector3.new(0.7, 0.5, 1.6), Color = color, Parent = folder })
		local left = part({ Size = Vector3.new(2.2, 0.15, 0.9), Color = color, Parent = folder })
		local right = part({ Size = Vector3.new(2.2, 0.15, 0.9), Color = color, Parent = folder })
		table.insert(flock.Birds, { Body = body, LeftWing = left, RightWing = right, Phase = i * 0.7 })
	end
	table.insert(flocks, flock)
	return flock
end

local function updateFlocks(dt: number, t: number)
	for _, flock in flocks do
		flock.Angle += flock.Speed * dt
		for i, bird in flock.Birds do
			-- V formation trailing behind the leader along the circle.
			local row = math.ceil((i - 1) / 2)
			local side = if i % 2 == 0 then 1 else -1
			local angle = flock.Angle - row * 0.012
			local onCircle = flock.Center
				+ Vector3.new(math.cos(angle), 0, math.sin(angle)) * (flock.Radius + side * row * 3)
				+ Vector3.new(0, flock.Height + math.sin(t + bird.Phase) * 1.5, 0)
			local forward = Vector3.new(-math.sin(angle), 0, math.cos(angle))
			local cf = CFrame.lookAt(onCircle, onCircle + forward)
			local flap = math.sin(t * 9 + bird.Phase) * 0.6
			bird.Body.CFrame = cf
			bird.LeftWing.CFrame = cf * CFrame.new(-1.1, 0, 0) * CFrame.Angles(0, 0, flap) * CFrame.new(-0.0, 0, 0)
			bird.RightWing.CFrame = cf * CFrame.new(1.1, 0, 0) * CFrame.Angles(0, 0, -flap)
		end
	end
end

-- Pollen by day, fireflies by night, drifting around the camera.
local function buildMotes(): (ParticleEmitter, ParticleEmitter, Part)
	local holder = part({ Size = Vector3.new(90, 30, 90), Transparency = 1, Parent = workspace.CurrentCamera })
	local pollen = Instance.new("ParticleEmitter")
	pollen.Name = "Pollen"
	pollen.Rate = 8
	pollen.Lifetime = NumberRange.new(6, 9)
	pollen.Speed = NumberRange.new(0.5, 1.5)
	pollen.SpreadAngle = Vector2.new(180, 180)
	pollen.Size = NumberSequence.new(0.18)
	pollen.Color = ColorSequence.new(Color3.fromRGB(255, 250, 220))
	pollen.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	pollen.LightEmission = 0.5
	pollen.Parent = holder
	local fireflies = Instance.new("ParticleEmitter")
	fireflies.Name = "Fireflies"
	fireflies.Rate = 10
	fireflies.Lifetime = NumberRange.new(4, 7)
	fireflies.Speed = NumberRange.new(0.6, 2)
	fireflies.SpreadAngle = Vector2.new(180, 180)
	fireflies.RotSpeed = NumberRange.new(-30, 30)
	fireflies.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0.3),
		NumberSequenceKeypoint.new(1, 0),
	})
	fireflies.Color = ColorSequence.new(Color3.fromRGB(220, 255, 140))
	fireflies.LightEmission = 1
	fireflies.Enabled = false
	fireflies.Parent = holder
	return pollen, fireflies, holder
end

-- Rainbow arc made of coloured bands; fades in, stays a minute, fades out.
local RAINBOW = {
	Color3.fromRGB(255, 90, 90),
	Color3.fromRGB(255, 160, 70),
	Color3.fromRGB(255, 230, 90),
	Color3.fromRGB(110, 220, 110),
	Color3.fromRGB(90, 170, 255),
	Color3.fromRGB(150, 110, 255),
}
local function showRainbow()
	local model = Instance.new("Model")
	model.Name = "Rainbow"
	local angle = rng:NextNumber() * math.pi * 2
	local center = Vector3.new(math.cos(angle) * 520, CLOUD_Y + 10, math.sin(angle) * 520)
	local facing = CFrame.lookAt(center, Vector3.new(0, center.Y, 0))
	local bands: { Part } = {}
	for b, color in RAINBOW do
		local radius = 260 - (b - 1) * 9
		local segments = 36
		for s = 0, segments - 1 do
			local a0 = s / segments * math.pi
			local a1 = (s + 1) / segments * math.pi
			local p0 = facing * Vector3.new(math.cos(a0) * radius, math.sin(a0) * radius, 0)
			local p1 = facing * Vector3.new(math.cos(a1) * radius, math.sin(a1) * radius, 0)
			local mid = (p0 + p1) / 2
			local seg = part({
				Size = Vector3.new(9, 1, (p1 - p0).Magnitude + 1),
				CFrame = CFrame.lookAt(mid, p1, facing.LookVector),
				Color = color,
				Material = Enum.Material.Neon,
				Transparency = 1,
				Parent = model,
			})
			table.insert(bands, seg)
		end
	end
	model.Parent = folder
	local fadeIn = TweenInfo.new(6)
	for _, seg in bands do
		TweenService:Create(seg, fadeIn, { Transparency = 0.55 }):Play()
	end
	task.delay(60, function()
		for _, seg in bands do
			TweenService:Create(seg, TweenInfo.new(8), { Transparency = 1 }):Play()
		end
		task.wait(8.5)
		model:Destroy()
	end)
end

-- Warm sunrise/sunset and cool night tint on top of the server's base grade.
local function timeTint(clock: number): Color3
	local white = Color3.new(1, 1, 1)
	local warm = Color3.fromRGB(255, 214, 180)
	local night = Color3.fromRGB(196, 206, 255)
	local function near(target: number, width: number): number
		return math.clamp(1 - math.abs(clock - target) / width, 0, 1)
	end
	local sunset = math.max(near(6.3, 1.4), near(17.7, 1.4))
	local isNight = if clock < 5.5 or clock > 18.6 then 1 else 0
	return white:Lerp(warm, sunset):Lerp(night, isNight * 0.85)
end

function SceneryController.Init(_self: any, controllers: any)
	StateController = controllers.StateController
end

function SceneryController.Start(_self: any)
	folder = Instance.new("Folder")
	folder.Name = "Scenery"
	folder.Parent = workspace.CurrentCamera

	buildCloudSea()
	for i = 1, 11 do
		local angle = i / 11 * math.pi * 2 + rng:NextNumber() * 0.3
		local distance = 430 + rng:NextNumber() * 320
		local height = H - 30 + rng:NextNumber() * 140
		buildDistantIsland(
			Vector3.new(math.cos(angle) * distance, height, math.sin(angle) * distance),
			40 + rng:NextNumber() * 70,
			i % 3 ~= 0
		)
	end
	for i = 1, 4 do
		local angle = i / 4 * math.pi * 2 + 0.6
		buildSpire(
			Vector3.new(math.cos(angle) * 820, CLOUD_Y + 30, math.sin(angle) * 820),
			160 + rng:NextNumber() * 120
		)
	end
	for i = 1, 3 do
		local angle = i / 3 * math.pi * 2
		buildFlock(
			Vector3.new(math.cos(angle) * 300, 0, math.sin(angle) * 300),
			120 + rng:NextNumber() * 80,
			H + 40 + rng:NextNumber() * 40,
			5
		)
	end

	for _, child in folder:GetChildren() do
		if child.Name ~= "CloudSea" then
			table.insert(optional, child)
		end
	end
	local function applyQuality()
		local state = StateController and StateController.State
		local high = not (state and state.Settings.Scenery == "Low")
		if high == sceneryHigh then
			return
		end
		sceneryHigh = high
		for _, child in optional do
			child.Parent = if high then folder else nil
		end
	end

	local pollen, fireflies, moteHolder = buildMotes()
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "TimeOfDayTint"
	tint.Parent = Lighting

	local lastWeather = workspace:GetAttribute("Weather")
	workspace:GetAttributeChangedSignal("Weather"):Connect(function()
		local weather = workspace:GetAttribute("Weather")
		if lastWeather == "Rain" and weather == "Clear" then
			showRainbow()
		end
		lastWeather = weather
	end)

	local accumulator = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local t = os.clock()
		if sceneryHigh then
			updateFlocks(dt, t)
		end
		local camera = workspace.CurrentCamera
		if camera then
			moteHolder.CFrame = CFrame.new(camera.CFrame.Position)
		end
		accumulator += dt
		if accumulator >= 0.5 then
			accumulator = 0
			local night = workspace:GetAttribute("IsNight") == true
			applyQuality()
			pollen.Enabled = sceneryHigh and not night
			fireflies.Enabled = sceneryHigh and night
			tint.TintColor = timeTint(Lighting.ClockTime)
		end
	end)
end

return SceneryController
