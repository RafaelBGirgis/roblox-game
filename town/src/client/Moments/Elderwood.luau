--!strict
-- The Green Breath, Elderwood's moment: the Rooted One breathes out, slowly, five times. With each breath the runes on
-- him swell and fade, a wind goes out from his mouth over the village and the lake, and amber leaves come with it; dust
-- of light climbs out of the moss round him. Only on this screen (MomentController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

type Fall = {
	Part: BasePart,
	Size: Vector3,
	Angle: number,
	Far: number,
	High: number,
	Long: number, -- seconds from his mouth to the ground
	Phase: number,
}

local SET, HIS = "WorldElderwoodFolk", "WorldElderwood"
local MOUTH = Vector3.new(1530, 106, 1687)
local HIPS = CFrame.lookAt(Vector3.new(1564, 1.2, 1692), Vector3.new(1564 - 99, 1.2, 1692 - 13.9)) -- Places/ElderSleeper
local WAY = Vector3.new(-0.99, 0, -0.139)
local LEAVES = 46
local BREATHS = 5
local RUNE = Color3.fromRGB(127, 230, 242)
local MOTE = Color3.fromRGB(255, 226, 150)
local NOWHERE = CFrame.new(0, -500, 0)

local leaves: { Fall } = {}
local runes: { BasePart } = {}
local wind: ParticleEmitter? = nil
local motes: ParticleEmitter? = nil
local breath = -1
local sound: ((key: string, at: Vector3) -> ())? = nil

-- Always the same numbers for the same seed, without dice: 0..1.
local function spread(index: number, salt: number): number
	return (math.sin(index * 12.9898 + salt * 78.233) * 43758.5453) % 1
end

local function unseen(folder: Folder, name: string, frame: CFrame, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	part.CFrame = frame
	part.Parent = folder
	return part
end

local function emitter(
	parent: Part,
	texture: string,
	color: Color3,
	size: NumberSequence,
	clear: number
): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Texture = texture
	made.Color = ColorSequence.new(color, color)
	made.Size = size
	made.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, clear),
		NumberSequenceKeypoint.new(0.7, clear),
		NumberSequenceKeypoint.new(1, 1),
	})
	made.Rate = 0
	made.Parent = parent
	return made
end

local function clear(folder: Folder)
	table.clear(leaves)
	table.clear(runes)
	wind, motes, sound = nil, nil, nil
	breath = -1
	folder:ClearAllChildren()
end

local function start(folder: Folder, play: (key: string, at: Vector3) -> ())
	clear(folder)
	sound = play
	for index = 1, LEAVES do
		local scale = 2.2 + spread(index, 1) * 1.8
		local part = Models.Place(folder, SET, "Leaf", NOWHERE, scale, { Name = "Leaf" })
		table.insert(leaves, {
			Part = part,
			Size = part.Size,
			Angle = (spread(index, 2) - 0.5) * 1.9,
			Far = 60 + spread(index, 3) * 190,
			High = 40 + spread(index, 4) * 90,
			Long = 14 + spread(index, 5) * 10,
			Phase = spread(index, 6) * 40,
		})
	end
	-- His runes once more, just over the dark ones
	for index, name in { "RuneShin", "RuneGrow", "RuneSleep", "RuneBrow" } do
		local rune = Models.Place(
			folder,
			HIS,
			`{name}_glow`,
			HIPS * CFrame.new(0, 0, -0.25),
			1,
			{ Name = `Rune{index}`, Tint = RUNE, Transparency = 1 }
		)
		table.insert(runes, rune)
	end
	local mouth =
		unseen(folder, "Breath", CFrame.lookAt(MOUTH, MOUTH + WAY - Vector3.new(0, 0.35, 0)), Vector3.new(12, 6, 2))
	local blown = emitter(
		mouth,
		"rbxasset://textures/particles/smoke_main.dds", -- ships with Roblox
		Color3.fromRGB(226, 236, 206),
		NumberSequence.new(8, 46),
		0.86
	)
	blown.EmissionDirection = Enum.NormalId.Front
	blown.Lifetime = NumberRange.new(6, 9)
	blown.Speed = NumberRange.new(20, 32)
	blown.SpreadAngle = Vector2.new(14, 9)
	blown.Drag = 0.25
	wind = blown
	local moss = unseen(folder, "Motes", HIPS * CFrame.new(0, 8, -60), Vector3.new(170, 4, 150))
	local dust = emitter(
		moss,
		"rbxasset://textures/particles/sparkles_main.dds", -- ships with Roblox
		MOTE,
		NumberSequence.new(0.9, 0.5),
		0.25
	)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.Lifetime = NumberRange.new(9, 14)
	dust.Speed = NumberRange.new(4, 8)
	dust.SpreadAngle = Vector2.new(12, 12)
	dust.LightEmission = 0.8
	motes = dust
end

local function step(_folder: Folder, share: number, clock: number, golem: Vector3)
	if #leaves == 0 or golem.X ~= golem.X then
		return
	end
	local fade = math.clamp(math.min(share / 0.05, (1 - share) / 0.07), 0, 1)
	-- In for two fifths of a breath, out for the rest
	local number = math.floor(share * BREATHS)
	local part = share * BREATHS % 1
	local out = if part < 0.4 then 0 else math.sin((part - 0.4) / 0.6 * math.pi)
	local drawn = if part < 0.4 then math.sin(part / 0.4 * math.pi / 2) else math.cos((part - 0.4) / 0.6 * math.pi / 2)

	for index, rune in runes do
		rune.Transparency = 1 - fade * math.clamp(drawn - (index - 1) * 0.06, 0, 1) * 0.95
	end
	if wind then
		wind.Rate = 7 * out * fade
	end
	if motes then
		motes.Rate = (5 + 12 * drawn) * fade
	end
	for index, leaf in leaves do
		local way = ((clock + leaf.Phase) / leaf.Long) % 1
		local angle = leaf.Angle + math.sin(clock * 0.4 + index) * 0.12
		local ahead = CFrame.Angles(0, angle, 0):VectorToWorldSpace(WAY)
		local flat = MOUTH + ahead * (leaf.Far * way ^ 0.8 + 14 * out)
		local ground = math.max(Land.StandAt(flat.X, flat.Z), 0)
		local sway = math.sin(clock * 1.7 + index * 2) * 4 * (1 - way)
		local high = ground
			+ 0.4
			+ (leaf.High * math.sin(math.min(way * 1.6 + 0.35, 1) * math.pi / 2) + 40) * (1 - way) ^ 1.4
		local size = math.clamp(math.min(way / 0.06, (1 - way) / 0.06), 0, 1) * fade
		local spin = clock * (0.8 + leaf.Phase * 0.03)
		leaf.Part.Size = leaf.Size * math.max(0.02, size)
		leaf.Part.CFrame = CFrame.new(flat.X, high, flat.Z + sway)
			* CFrame.Angles(math.sin(spin) * 0.9, spin, math.cos(spin * 0.7) * 0.9)
	end

	local play = sound
	local now = number * 2 + (if part >= 0.4 then 1 else 0)
	if play and fade > 0.3 and now ~= breath then
		breath = now
		play(if now % 2 == 1 then "LifeGust" else "LifeBell", MOUTH)
	end
end

return { Start = start, Step = step, Stop = clear }
