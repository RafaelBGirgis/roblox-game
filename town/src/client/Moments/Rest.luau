--!strict
-- The Hum of Giants' Rest: the sleepers hum, one after the other across the valley. Cracks on their bodies glow in a
-- slow pulse, a ring of sound rolls out over the grass from each, and dust and petals lift off the ground around the
-- golem, as if everything had become a little lighter.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

local rgb = Color3.fromRGB
local v3 = Vector3.new

local SET = "WorldRestFolk"
local PULSE = 7 -- seconds from one hum to the next
local CRACKS = 5 -- parts of one sleeper's crack
local PETALS = 16
local GOLD = rgb(255, 214, 140)
local LILAC = rgb(206, 170, 255)
local BLOOMS = { rgb(250, 190, 204), rgb(255, 240, 220), rgb(255, 224, 130), rgb(214, 190, 255) }

-- Where sleepers lie (World/Regions/Rest), and how far around to look for their stone
local SLEEPERS: { { X: number, Z: number, Reach: number } } = {
	{ X = 400, Z = 1490, Reach = 60 },
	{ X = 150, Z = 950, Reach = 80 },
	{ X = -244, Z = 1180, Reach = 110 },
	{ X = 500, Z = 1230, Reach = 90 },
	{ X = 118, Z = 1000, Reach = 40 },
	{ X = 22, Z = 1590, Reach = 100 },
}

type Sleeper = {
	At: Vector3,
	Cracks: { BasePart },
	Ring: BasePart,
	Light: PointLight,
	Dust: ParticleEmitter?,
	Late: number,
}
type Petal = { Part: BasePart, From: Vector3, Round: number }
type State = {
	Sleepers: { Sleeper },
	Petals: { Petal },
	Cloud: Part,
	Lift: { ParticleEmitter },
	Play: (key: string, at: Vector3) -> (),
	Hums: number,
}

local states: { [Folder]: State } = setmetatable({} :: any, { __mode = "k" }) :: any

local function piece(
	folder: Folder,
	name: string,
	shape: Enum.PartType,
	size: Vector3,
	frame: CFrame,
	color: Color3
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Transparency = 1
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = folder
	return part
end

-- A model of art/world/restfolk.py stretched to `size`, its middle at `frame`, unseen at first
local function mesh(folder: Folder, name: string, model: string, size: Vector3, frame: CFrame, color: Color3): BasePart
	local data = Models.Data(SET, model)
	local scale = size / data.Size
	return Models.Place(
		folder,
		SET,
		model,
		frame * CFrame.new(-data.At * scale),
		scale,
		{ Tint = color, Name = name, Transparency = 1 }
	)
end

-- Numbers between 0 and 1 that are always the same for the same two whole numbers
local function chance(a: number, b: number): number
	return (math.sin(a * 127.1 + b * 311.7) * 43758.5453) % 1
end

local function ground(x: number, z: number): Vector3
	return v3(x, math.max(Land.HeightAt(x, z), -6), z)
end

-- The biggest stones of a sleeper near (x, z), if the land there is loaded: the plain unseen parts that make its chest,
-- hips, head, arms and legs solid
local function stonesNear(x: number, z: number, reach: number): { Part }
	local found: { Part } = {}
	pcall(function()
		local island = workspace:FindFirstChild("Island")
		local rest = island and island:FindFirstChild("Rest")
		if not rest then
			return
		end
		for _, item in rest:GetDescendants() do
			if item:IsA("Part") and item.Name == "Giant" and item:GetAttribute("Model") == nil then
				local at, size = item.CFrame.Position, item.Size
				if size.X * size.Y * size.Z > 900 and math.abs(at.X - x) < reach and math.abs(at.Z - z) < reach then
					table.insert(found, item)
				end
			end
		end
	end)
	table.sort(found, function(one: Part, other: Part): boolean
		local a, b = one.Size, other.Size
		return a.X * a.Y * a.Z > b.X * b.Y * b.Z
	end)
	return found
end

-- A crack right through a stone: a thin jagged round across its longest side, of which only the rim looks out, a little
-- askew.
local function seam(folder: Folder, stone: Part, index: number, step: number): BasePart
	local size = stone.Size
	local long = math.max(size.X, size.Y, size.Z)
	local thick = math.clamp(long * 0.12, 2, 5)
	local wider = size * 1.36 -- the stones one sees are bigger than the solid parts in them
	local along = (chance(index, step) - 0.5) * 0.5 * long
	local askew = (chance(step, index + 3) - 0.5) * 0.3
	-- The model lies across X
	local frame, round
	if long == size.X then
		frame = CFrame.new(along, 0, 0) * CFrame.Angles(0, askew, askew)
		round = v3(thick, wider.Y, wider.Z)
	elseif long == size.Y then
		frame = CFrame.new(0, along, 0) * CFrame.Angles(askew, 0, askew + math.pi / 2)
		round = v3(thick, wider.X, wider.Z)
	else
		frame = CFrame.new(0, 0, along) * CFrame.Angles(askew, askew + math.pi / 2, 0)
		round = v3(thick, wider.Y, wider.X)
	end
	return mesh(folder, "Crack", "Vein_glow", round, stone.CFrame * frame, GOLD)
end

-- The cracks of one sleeper: through its biggest stones, or in zigzag over the ground when it is too far away to be loaded
local function crack(
	folder: Folder,
	index: number,
	spot: { X: number, Z: number, Reach: number }
): ({ BasePart }, Vector3)
	local stones = stonesNear(spot.X, spot.Z, spot.Reach)
	local parts = {}
	if #stones > 0 then
		-- Not two in the same heap of stone: each at least 18 studs from the others
		local taken: { Vector3 } = {}
		for _, stone in stones do
			local at, free = stone.CFrame.Position, true
			for _, other in taken do
				free = free and (other - at).Magnitude > 18
			end
			if free and #parts < CRACKS then
				table.insert(taken, at)
				table.insert(parts, seam(folder, stone, index, #parts + 1))
			end
		end
		return parts, stones[1].CFrame.Position
	end
	local turn = index * 1.9
	local middle = ground(spot.X, spot.Z) + v3(0, 0.4, 0)
	local along, across = v3(math.cos(turn), 0, math.sin(turn)), v3(-math.sin(turn), 0, math.cos(turn))
	local points = {}
	for step = 0, CRACKS do
		local side = (if step % 2 == 0 then -1 else 1) * (0.1 + 0.16 * chance(index, step))
		table.insert(points, middle + along * 46 * (step / CRACKS - 0.5) + across * 16 * side)
	end
	for step = 1, CRACKS do
		local from, to = points[step], points[step + 1]
		-- The jagged round stands upright in the ground, and its upper rim is the crack
		local size = v3(1.6 + chance(step, index), 3, (to - from).Magnitude + 1)
		table.insert(
			parts,
			mesh(
				folder,
				"Crack",
				"Vein_glow",
				size,
				CFrame.lookAt((from + to) / 2 - v3(0, 1, 0), to - v3(0, 1, 0)),
				GOLD
			)
		)
	end
	return parts, middle
end

local function emitter(
	parent: Instance,
	name: string,
	color: Color3,
	size: number,
	life: number,
	rise: number
): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Name = name
	made.Color = ColorSequence.new(color, color)
	made.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, size),
		NumberSequenceKeypoint.new(1, size * 0.4),
	})
	made.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	made.Lifetime = NumberRange.new(life * 0.7, life)
	made.Speed = NumberRange.new(rise * 0.5, rise)
	made.EmissionDirection = Enum.NormalId.Top
	made.SpreadAngle = Vector2.new(24, 24)
	made.Acceleration = v3(0, rise * 0.25, 0)
	made.Drag = 0.4
	made.Rotation = NumberRange.new(0, 360)
	made.RotSpeed = NumberRange.new(-60, 60)
	made.LightEmission = 0.6
	made.LightInfluence = 0.3
	made.Rate = 0
	made.Parent = parent
	return made
end

local function start(folder: Folder, play: (key: string, at: Vector3) -> ())
	folder:ClearAllChildren()
	local state: State = {
		Sleepers = {},
		Petals = {},
		Cloud = piece(folder, "Cloud", Enum.PartType.Block, v3(150, 0.4, 150), CFrame.new(0, -50, 0), GOLD),
		Lift = {},
		Play = play,
		Hums = -1,
	}
	for index, spot in SLEEPERS do
		local parts, middle = crack(folder, index, spot)
		local base = ground(spot.X, spot.Z) + v3(0, 2.5, 0)
		local ring = mesh(folder, "Ring", "Wave_glow", v3(20, 0.3, 20), CFrame.new(base), LILAC)
		local light = Instance.new("PointLight")
		light.Color = GOLD
		light.Range = 60
		light.Brightness = 0
		light.Shadows = false
		light.Parent = parts[1]
		-- The hum starts at the sleeper in the west and wanders east
		local sleeper: Sleeper =
			{ At = middle, Cracks = parts, Ring = ring, Light = light, Late = (spot.X + 250) / 750 * 2.4 }
		if index <= 2 then
			sleeper.Dust = emitter(parts[1], "Dust", GOLD, 1.6, 7, 5)
		end
		table.insert(state.Sleepers, sleeper)
	end
	-- What lifts around the golem: fine dust and small petals out of a flat cloud at its feet, and petals one can count
	state.Lift = {
		emitter(state.Cloud, "Dust", rgb(255, 244, 214), 0.9, 9, 4),
		emitter(state.Cloud, "Petals", rgb(255, 206, 220), 1.5, 10, 6),
	}
	for index = 1, PETALS do
		local size = v3(1.6, 0.5, 2.4) * (0.7 + 0.8 * chance(index, 3))
		local part = mesh(folder, "Petal", "Petal", size, CFrame.new(0, -50, 0), BLOOMS[index % #BLOOMS + 1])
		table.insert(state.Petals, { Part = part, From = Vector3.zero, Round = -1 })
	end
	states[folder] = state
	play("Quake", ground(SLEEPERS[3].X, SLEEPERS[3].Z))
end

local function step(folder: Folder, share: number, clock: number, golem: Vector3)
	local state = states[folder]
	if not state then
		return
	end
	local fade = math.clamp(share / 0.06, 0, 1) * math.clamp((1 - share) / 0.08, 0, 1)
	-- A low sound for each hum, from the sleeper nearest to the golem
	local hums = math.floor(clock / PULSE)
	if hums ~= state.Hums and fade > 0.3 then
		state.Hums = hums
		local nearest = state.Sleepers[1]
		for _, sleeper in state.Sleepers do
			if (sleeper.At - golem).Magnitude < (nearest.At - golem).Magnitude then
				nearest = sleeper
			end
		end
		state.Play("Sit", nearest.At)
	end
	for _, sleeper in state.Sleepers do
		local beat = ((clock - sleeper.Late) / PULSE) % 1
		-- Swells for a third of the beat, dies away slowly
		local swell = if beat < 0.3 then math.sin(beat / 0.3 * math.pi / 2) else (1 - (beat - 0.3) / 0.7) ^ 1.6
		local glow = fade * (0.12 + 0.88 * swell)
		local color = LILAC:Lerp(GOLD, swell)
		for _, part in sleeper.Cracks do
			part.Transparency = 1 - glow * 0.95
			part.Color = color
		end
		sleeper.Light.Brightness = glow * 2.2
		sleeper.Light.Color = color
		if sleeper.Dust then
			sleeper.Dust.Rate = glow * 14
		end
		local across = 24 + beat * 260
		sleeper.Ring.Size = v3(across, 0.3, across)
		sleeper.Ring.Transparency = 1 - fade * 0.14 * (1 - beat) ^ 2
	end

	local feet = ground(golem.X, golem.Z)
	state.Cloud.CFrame = CFrame.new(feet + v3(0, 0.5, 0))
	state.Lift[1].Rate = fade * 26
	state.Lift[2].Rate = fade * 12
	for index, petal in state.Petals do
		local long = 9 + 5 * chance(index, 1)
		local time = clock / long + chance(index, 2)
		local round, way = math.floor(time), time % 1
		if round ~= petal.Round then
			-- Starts anew from the grass near where the golem is now
			petal.Round = round
			local angle, far = chance(index, round) * math.pi * 2, 22 + 90 * chance(round, index + 7)
			petal.From = ground(golem.X + math.cos(angle) * far, golem.Z + math.sin(angle) * far)
		end
		local turn = clock * (0.5 + chance(index, 5)) + index
		local sway = v3(math.cos(turn) * 5 * way, way ^ 0.8 * (46 + 30 * chance(index, 9)), math.sin(turn) * 5 * way)
		petal.Part.CFrame = CFrame.new(petal.From + sway) * CFrame.Angles(turn * 0.7, turn, math.sin(turn) * 0.8)
		petal.Part.Transparency = 1 - fade * math.clamp(way / 0.12, 0, 1) * math.clamp((1 - way) / 0.3, 0, 1)
	end
end

local function stop(folder: Folder)
	states[folder] = nil
	folder:ClearAllChildren()
end

return { Start = start, Step = step, Stop = stop }
