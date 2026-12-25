--!strict
-- Seedfall, Elderwood's moment: glowing winged seeds spin down out of the crowns all round the golem. At first they
-- settle on the ground; as the moment goes on more and more of them turn aside, circle the golem like a slow crown
-- of lights and sink into it. Only on this screen (MomentController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

type Seed = {
	Part: Part,
	Wing: BasePart?,
	Glow: PointLight?,
	Big: number, -- its size in studs
	Angle: number,
	Far: number, -- studs from the middle of the fall
	Long: number, -- seconds from the crowns to the ground and away
	Phase: number,
	Turn: number, -- which way round, and how fast
	Rank: number, -- 0..1: low ones are the first to gather
}

local SMALL, GREAT = 40, 7
local FROM = 165 -- studs above the ground they come from
local COLORS = {
	Color3.fromRGB(255, 224, 130),
	Color3.fromRGB(170, 240, 150),
	Color3.fromRGB(110, 230, 210),
	Color3.fromRGB(255, 176, 196),
}

local seeds: { Seed } = {}
local middle: Vector3? = nil -- of the fall; it follows the golem slowly
local motes: Part? = nil
local ring: Part? = nil
local before = 0
local chimeAt = 0
local sound: ((key: string, at: Vector3) -> ())? = nil

local function piece(folder: Folder, name: string, size: Vector3, color: Color3, shape: Enum.PartType): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.CFrame = CFrame.new(0, -500, 0)
	part.Parent = folder
	return part
end

local function emitter(part: Part, face: Enum.NormalId, color: Color3, size: number, life: number, speed: number)
	local made = Instance.new("ParticleEmitter")
	made.EmissionDirection = face
	made.Color = ColorSequence.new(color, COLORS[2])
	made.LightEmission = 1
	made.LightInfluence = 0
	made.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, size),
		NumberSequenceKeypoint.new(1, 0),
	})
	made.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.1),
		NumberSequenceKeypoint.new(0.8, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	made.Lifetime = NumberRange.new(life * 0.7, life)
	made.Speed = NumberRange.new(speed * 0.6, speed)
	made.SpreadAngle = Vector2.new(18, 18)
	made.Rotation = NumberRange.new(0, 360)
	made.RotSpeed = NumberRange.new(-90, 90)
	made.Rate = 0
	made.Parent = part
	return made
end

local function smooth(from: number, to: number, value: number): number
	local share = math.clamp((value - from) / (to - from), 0, 1)
	return share * share * (3 - 2 * share)
end

-- Always the same numbers for the same seed, without dice: 0..1.
local function spread(index: number, salt: number): number
	return (math.sin(index * 12.9898 + salt * 78.233) * 43758.5453) % 1
end

local function clear(folder: Folder)
	table.clear(seeds)
	middle, motes, ring, sound = nil, nil, nil, nil
	folder:ClearAllChildren()
end

local function start(folder: Folder, play: (key: string, at: Vector3) -> ())
	clear(folder)
	sound = play
	for index = 1, SMALL + GREAT do
		local great = index > SMALL
		local big = if great then 4.6 + spread(index, 1) * 2 else 1.9 + spread(index, 1) * 1.5
		local color = COLORS[1 + index % #COLORS]
		local seed: Seed = {
			Part = piece(folder, "Seed", Vector3.one * big, color, Enum.PartType.Ball),
			Big = big,
			Angle = spread(index, 2) * math.pi * 2,
			-- A few near, most in a wide ring, so that the whole wood seems to snow
			Far = 26 + spread(index, 3) ^ 0.7 * (if great then 80 else 125),
			Long = 15 + spread(index, 4) * 9,
			Phase = spread(index, 5) * 40,
			Turn = (if index % 2 == 0 then 1 else -1) * (0.6 + spread(index, 6) * 0.8),
			Rank = spread(index, 7),
		}
		if great then
			-- The wing of the seed, pale and long; it turns as it falls
			local wing = Models.Place(
				folder,
				"WorldElderwoodFolk",
				"WingBlade",
				CFrame.new(0, -500, 0),
				big * 2.6,
				{ Name = "Wing" }
			)
			seed.Wing = wing
			local glow = Instance.new("PointLight")
			glow.Color = color
			glow.Range = 34
			glow.Brightness = 0
			glow.Shadows = false
			glow.Parent = seed.Part
			seed.Glow = glow
		end
		table.insert(seeds, seed)
	end
	-- Dust of light out of the crowns, and sparks that rise round the golem where the seeds gather
	local high = piece(folder, "Motes", Vector3.new(260, 1, 260), COLORS[1], Enum.PartType.Block)
	high.Transparency = 1
	emitter(high, Enum.NormalId.Bottom, COLORS[1], 1.5, 13, 11)
	emitter(high, Enum.NormalId.Bottom, COLORS[3], 0.9, 11, 15)
	motes = high
	local low = piece(folder, "Ring", Vector3.new(30, 1, 30), COLORS[1], Enum.PartType.Block)
	low.Transparency = 1
	emitter(low, Enum.NormalId.Top, COLORS[4], 1.2, 4, 9)
	ring = low
	before, chimeAt = 0, 0
end

local function step(_folder: Folder, share: number, clock: number, golem: Vector3)
	if #seeds == 0 or golem.X ~= golem.X then
		return
	end
	local ground = Land.HeightAt(golem.X, golem.Z)
	-- How tall the golem is, as far as can be told from where its middle is
	local tall = math.clamp((golem.Y - ground) * 2, 21, 75)
	local feet = Vector3.new(golem.X, ground, golem.Z)
	local dt = math.clamp(clock - before, 0, 0.2)
	before = clock
	local was = middle
	local now = if was and (was - feet).Magnitude < 400 then was:Lerp(feet, 1 - math.exp(-dt * 0.5)) else feet
	middle = now

	local fade = math.clamp(math.min(share / 0.05, (1 - share) / 0.07), 0, 1)
	local gathering = smooth(0.08, 0.55, share) * 1.25 -- seeds with a Rank under this turn to the golem
	local landed = false

	for index, seed in seeds do
		local way = ((clock + seed.Phase) / seed.Long) % 1
		local held = math.clamp((gathering - seed.Rank) / 0.15, 0, 1)
		-- Falling: a wide slow spiral, down by 0.8 of the way, then lying on the ground and glowing
		local sunk = smooth(0, 0.8, way)
		local angle = seed.Angle + seed.Turn * way * 5
		local far = seed.Far * (1 + 0.12 * math.sin(clock * 0.6 + seed.Phase))
		local sway = math.sin(clock * 1.4 + index) * 5 * (1 - sunk)
		local fall = now
			+ Vector3.new(math.cos(angle) * far + sway, seed.Big * 0.4 + FROM * (1 - sunk) ^ 1.3, math.sin(angle) * far)
		-- Gathered: round the golem, between knee and head, closing in at the end
		local round = seed.Angle + clock * seed.Turn * 0.9
		local close = smooth(0.86, 1, way)
		local reach = (tall * 0.42 + 7 + seed.Rank * 9) * (1 - close * 0.9)
		local up = tall * (0.3 + 0.62 * ((seed.Rank * 7.3) % 1)) + math.sin(clock * 1.2 + seed.Phase) * 2
		local circle = feet + Vector3.new(math.cos(round) * reach, up + close * tall * 0.1, math.sin(round) * reach)
		local at = fall:Lerp(circle, held * smooth(0.42, 0.7, way))

		local size = seed.Big * fade * math.clamp(math.min(way / 0.04, (1 - way) / 0.05), 0, 1)
		-- Those on the ground breathe a little
		size *= 1 + 0.18 * math.sin(clock * 2.3 + index) * smooth(0.78, 0.84, way)
		seed.Part.Size = Vector3.one * math.max(0.05, size)
		seed.Part.CFrame = CFrame.new(at)
		if held > 0.5 and way > 0.985 then
			landed = true
		end
		local wing, glow = seed.Wing, seed.Glow
		if wing then
			local grown = math.max(0.05, size / seed.Big)
			wing.Size = Models.Data("WorldElderwoodFolk", "WingBlade").Size * seed.Big * 2.6 * grown
			-- Spins fast in the air, lies still on the ground
			local spin = clock * 7 * seed.Turn * (1 - smooth(0.74, 0.8, way) * (1 - held))
			wing.CFrame = CFrame.new(at)
				* CFrame.Angles(0, spin + seed.Phase, math.rad(16))
				* CFrame.new(seed.Big * 1.5 * grown, seed.Big * 0.3 * grown, 0)
		end
		if glow then
			glow.Brightness = 1.6 * size / seed.Big
		end
	end

	local high, low = motes, ring
	if high then
		high.CFrame = CFrame.new(now + Vector3.new(0, FROM * 0.8, 0))
		for _, made in high:GetChildren() do
			if made:IsA("ParticleEmitter") then
				made.Rate = 16 * fade
			end
		end
	end
	if low then
		low.Size = Vector3.new(tall * 0.9, 1, tall * 0.9)
		low.CFrame = CFrame.new(feet + Vector3.new(0, 1, 0))
		for _, made in low:GetChildren() do
			if made:IsA("ParticleEmitter") then
				made.Rate = 9 * fade * math.min(1, gathering)
			end
		end
	end
	-- A small chime when a seed sinks into the golem, and now and then from the falling ones
	local play = sound
	if play and fade > 0.4 and clock >= chimeAt and (landed or clock >= chimeAt + 5) then
		chimeAt = clock + 1.6 + spread(math.floor(clock), 8) * 1.4
		play(if landed then "LifeChime" else "LifeBell", golem)
	end
end

return { Start = start, Step = step, Stop = clear }
