--!strict
-- Sky Ribbons: four wide bands of light wave round the summit of the Frostcrown, green below and violet above, high
-- enough to be seen from every side of the mountain and from the valleys. Each band is a chain of flat glowing pieces
-- that sway, breathe and slowly wander round the peak; glittering dust sinks down on the golem who came to look.
local RegionConfig = require(game:GetService("ReplicatedStorage").Shared.Config.RegionConfig)

local rgb = Color3.fromRGB
local SUMMIT = Vector3.new(1290, 440, 90) -- the Summit Chair
local PIECES = 7 -- in one band; two parts each: a bright hem and a faint curtain over it
local FADE = 0.07 -- share of the moment for coming and going

type Band = {
	Radius: number, -- studs from the summit
	Height: number, -- of the hem over the summit
	Tall: number,
	Span: number, -- radians of the round it covers
	Turn: number, -- where it starts
	Drift: number, -- radians a second round the peak
	Low: Color3,
	High: Color3,
}

local BANDS: { Band } = {
	{
		Radius = 300,
		Height = 110,
		Tall = 150,
		Span = 2.6,
		Turn = 0.2,
		Drift = 0.02,
		Low = rgb(110, 255, 170),
		High = rgb(90, 200, 255),
	},
	{
		Radius = 470,
		Height = 60,
		Tall = 170,
		Span = 2.2,
		Turn = 2.4,
		Drift = -0.015,
		Low = rgb(120, 255, 210),
		High = rgb(170, 130, 255),
	},
	{
		Radius = 620,
		Height = 20,
		Tall = 190,
		Span = 2.0,
		Turn = 4.3,
		Drift = 0.012,
		Low = rgb(150, 255, 150),
		High = rgb(255, 130, 210),
	},
	{
		Radius = 400,
		Height = 190,
		Tall = 130,
		Span = 1.8,
		Turn = 5.4,
		Drift = -0.025,
		Low = rgb(190, 150, 255),
		High = rgb(255, 150, 200),
	},
}

local function piece(folder: Folder, name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Transparency = 1
	part.Size = Vector3.one
	part.Parent = folder
	return part
end

-- A point of a band: it sways in and out and up and down, slower than breath.
local function point(band: Band, number: number, along: number, clock: number): Vector3
	local angle = band.Turn + clock * band.Drift + along * band.Span
	local sway = math.sin(along * 4.5 + clock * 0.35 + number * 1.7) * 44 + math.sin(along * 9 - clock * 0.5) * 9
	local lift = math.sin(along * 3.5 - clock * 0.28 + number) * 24
	local radius = band.Radius + sway
	return SUMMIT + Vector3.new(math.cos(angle) * radius, band.Height + lift, math.sin(angle) * radius)
end

local function start(folder: Folder, play: (key: string, at: Vector3) -> ())
	for number in BANDS do
		for index = 1, PIECES do
			piece(folder, `Hem{number}_{index}`)
			piece(folder, `Veil{number}_{index}`)
		end
	end
	-- a soft glow on the summit itself, so that the peak is lit from above
	local crown = piece(folder, "Crown")
	crown.Shape = Enum.PartType.Ball
	crown.Size = Vector3.one * 150
	crown.Color = rgb(150, 255, 200)
	crown.CFrame = CFrame.new(SUMMIT + Vector3.new(0, 40, 0))

	-- dust of light that sinks down round the one who looks
	local dust = piece(folder, "Dust")
	dust.Size = Vector3.new(220, 1, 220)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Glitter"
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(5, 8)
	emitter.Speed = NumberRange.new(5, 9)
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.SpreadAngle = Vector2.new(12, 12)
	emitter.Acceleration = Vector3.new(1.5, 0, 0.5)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, 1.3),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Color = ColorSequence.new(rgb(140, 255, 190), rgb(200, 150, 255))
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Parent = dust

	play("Secret", SUMMIT)
end

local function step(folder: Folder, share: number, clock: number, golem: Vector3)
	local shown = math.clamp(math.min(share, 1 - share) / FADE, 0, 1)
	shown = shown * shown * (3 - 2 * shown)
	for number, band in BANDS do
		local before = point(band, number, 0, clock)
		for index = 1, PIECES do
			local along = index / PIECES
			local now = point(band, number, along, clock)
			local hem = folder:FindFirstChild(`Hem{number}_{index}`)
			local veil = folder:FindFirstChild(`Veil{number}_{index}`)
			local middle = (before + now) / 2
			local long = (now - before).Magnitude + 6 -- a little over the joint, so no gap shows
			-- the light runs along the band in waves, and the ends are thin
			local ends = math.sin((along - 0.5 / PIECES) * math.pi)
			local wave = 0.72 + 0.28 * math.sin(along * 9 - clock * 0.9 + number * 2)
			local much = shown * ends * wave
			local tall = band.Tall * (0.75 + 0.25 * math.sin(along * 6 + clock * 0.4 + number))
			local tint = 0.5 + 0.5 * math.sin(clock * 0.12 + along * 2.2 + number)
			if hem and hem:IsA("BasePart") then
				hem.Size = Vector3.new(4, tall * 0.34, long)
				hem.CFrame =
					CFrame.lookAt(middle + Vector3.new(0, tall * 0.17, 0), now + Vector3.new(0, tall * 0.17, 0))
				hem.Color = band.Low:Lerp(band.High, tint * 0.35)
				hem.Transparency = 1 - much * 0.7
			end
			if veil and veil:IsA("BasePart") then
				veil.Size = Vector3.new(2, tall * 0.7, long)
				veil.CFrame =
					CFrame.lookAt(middle + Vector3.new(0, tall * 0.68, 0), now + Vector3.new(0, tall * 0.68, 0))
				veil.Color = band.Low:Lerp(band.High, 0.55 + tint * 0.45)
				veil.Transparency = 1 - much * 0.4
			end
			before = now
		end
	end

	local crown = folder:FindFirstChild("Crown")
	if crown and crown:IsA("BasePart") then
		crown.Transparency = 1 - shown * (0.16 + 0.05 * math.sin(clock * 0.7))
		crown.Color = rgb(150, 255, 200):Lerp(rgb(200, 160, 255), 0.5 + 0.5 * math.sin(clock * 0.12))
	end
	local dust = folder:FindFirstChild("Dust")
	if dust and dust:IsA("BasePart") then
		dust.CFrame = CFrame.new(golem + Vector3.new(0, 90, 0))
		local emitter = dust:FindFirstChildWhichIsA("ParticleEmitter")
		if emitter then
			-- more of it the nearer the golem is to the summit: a reason to climb while it lasts
			local far = (Vector3.new(golem.X, 0, golem.Z) - Vector3.new(SUMMIT.X, 0, SUMMIT.Z)).Magnitude
			local near = 1 - math.clamp(far / RegionConfig.Regions.Frostcrown.Radius, 0, 1)
			emitter.Rate = shown * (8 + 40 * near)
		end
	end
end

local function stop(folder: Folder)
	folder:ClearAllChildren()
end

return {
	Start = start,
	Step = step,
	Stop = stop,
}
