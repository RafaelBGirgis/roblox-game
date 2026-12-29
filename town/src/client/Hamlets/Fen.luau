--!strict
-- Reedwake, the village of the Weeping Fen: houses on stilts under roofs of reed, half on the shore and half over the pool, with
-- the Weeping One across the water. Three stand there from the start, by a walk of planks; each stage brings neighbours
-- further out, and at last the rain house, which catches the sweet water. With the village his runes wake: one on each
-- listening stone here, and a row of them on him. What stands once stays where it is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HamletKit = require(script.Parent.Parent.HamletKit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

-- Houses are art/world/fenfolk.py, walks, boats and stones art/world/fen.py
local SET, FEN, HOME, NATURE = "WorldFenFolk", "WorldFen", "WorldHomeFolk", "WorldNature"
local NAME = "Reedwake"
local HEIGHT = 2.5 -- of a villager
local SURFACE = WorldConfig.WaterLevel
local DECK = SURFACE + 3.4 -- of a walk over the water
local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- ships with Roblox

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local RUNE, DARK = rgb(127, 230, 242), rgb(105, 98, 82) -- a rune that is awake, one that sleeps
local WOOD = rgb(96, 74, 54)
local BOARD = rgb(214, 192, 150)
local GLOW = rgb(255, 196, 112)
local CLOTHES = { rgb(122, 79, 56), rgb(93, 107, 72), rgb(86, 104, 122), rgb(140, 112, 72), rgb(104, 92, 84) }
local SKINS = { rgb(232, 190, 150), rgb(206, 154, 116), rgb(150, 106, 78) }
local REEDS = { WHITE, rgb(244, 238, 226), rgb(232, 230, 216) }

-- All places are studs east and south of the middle of the village, whichever way it is turned
type Home = { Stage: number, Kind: string, Size: number, At: { number }, Door: { number }, Smoke: Vector3 }
local HOMES: { Home } = {
	{ Stage = 0, Kind = "Hut", Size = 1.2, At = { -31, -14 }, Door = { -29, 0 }, Smoke = Vector3.new(2.7, 13.4, 1.4) },
	{
		Stage = 0,
		Kind = "HutSmall",
		Size = 1.2,
		At = { -14, 17 },
		Door = { -13, -2 },
		Smoke = Vector3.new(2, 11.6, 1.2),
	},
	{ Stage = 0, Kind = "Hut", Size = 1.2, At = { 3, -25 }, Door = { 10, -14 }, Smoke = Vector3.new(2.7, 13.4, 1.4) },
	{
		Stage = 1,
		Kind = "HutLong",
		Size = 1.15,
		At = { -31, -41 },
		Door = { -15, -42 },
		Smoke = Vector3.new(3.7, 13.8, 1.5),
	},
	{
		Stage = 1,
		Kind = "HutSmall",
		Size = 1.25,
		At = { 33, -26 },
		Door = { 18, -26 },
		Smoke = Vector3.new(2, 11.6, 1.2),
	},
	{ Stage = 2, Kind = "Hut", Size = 1.15, At = { 14, 26 }, Door = { 15, 8 }, Smoke = Vector3.new(2.7, 13.4, 1.4) },
	{
		Stage = 2,
		Kind = "HutLong",
		Size = 1.1,
		At = { 7, -47 },
		Door = { -14, -43 },
		Smoke = Vector3.new(3.7, 13.8, 1.5),
	},
	{ Stage = 3, Kind = "HutSmall", Size = 1.2, At = { 40, 28 }, Door = { 35, 12 }, Smoke = Vector3.new(2, 11.6, 1.2) },
}

-- Walks of planks: from which stage, and the points they lead through
local WALKS: { { Stage: number, Points: { { number } } } } = {
	{ Stage = 0, Points = { { -43, 1 }, { -29, 0 }, { -14, -2 }, { -1, -7 }, { 10, -14 }, { 17, -24 } } },
	{ Stage = 1, Points = { { -14, -2 }, { -16, -22 }, { -14, -46 } } }, -- north along the shore
	{ Stage = 1, Points = { { 17, -24 }, { 24, -39 } } },
	{ Stage = 2, Points = { { -1, -7 }, { 13, 7 }, { 36, 12 } } }, -- and south-east over the pool
	{ Stage = 3, Points = { { 36, 12 }, { 41, 6.5 } } },
}
-- { from stage, x, z }
local LAMPS: { { number } } = {
	{ 0, -27, 2.6 },
	{ 0, 2, -5 },
	{ 1, 14, -14 },
	{ 1, 25, -36 },
	{ 2, 12, 9.4 },
	{ 3, -18.4, -24 },
	{ 3, 27, 12.6 },
}
-- { from stage, x, z, x and z of what they look at }
local PEOPLE: { { number } } = {
	{ 0, -26, -1, -40, 0 },
	{ 0, -12, 0, -14, 10 },
	{ 0, 6, -11, 60, -60 }, -- looks over to the Weeping One
	{ 1, 20, -30, 28, -27 },
	{ 1, -15, -36, -26, -40 },
	{ 1, 23, -37, 60, -120 },
	{ 2, 8, 2, 0, -6 },
	{ 2, -15, -15, -14, 0 },
	{ 2, -36, -4, -30, -8 },
	{ 3, 24, 9.4, 34, 12 },
	{ 3, 34, 11.4, 45, 2 },
	{ 3, -19, 0, -30, 0 },
}
-- Three stones that listen at the lane's end: each wakes with a stage
local STONES: { { number } } = { { -41, -7, 0.55 }, { -41, 9, 0.6 }, { -45, 14, 0.5 } }

local function offset(base: CFrame, x: number, z: number): Vector3
	return base.Position + Vector3.new(x, 0, z)
end

local function groundAt(at: Vector3): number
	return Land.StandAt(at.X, at.Z)
end

-- How high the planks lie here: a little over the ground, or well over the water
local function deckAt(at: Vector3): number
	return math.max(groundAt(at) + 0.7, DECK)
end

local function looking(at: Vector3, to: Vector3): CFrame
	return CFrame.lookAt(at, Vector3.new(to.X, at.Y, to.Z))
end

local function onGround(base: CFrame, x: number, z: number, toX: number, toZ: number): CFrame
	local at = offset(base, x, z)
	return looking(Vector3.new(at.X, math.max(groundAt(at), SURFACE - 0.5), at.Z), offset(base, toX, toZ))
end

local function smoke(house: BasePart, at: Vector3)
	local chimney = Instance.new("Part")
	chimney.Name = "Chimney"
	chimney.Size = Vector3.new(0.6, 0.6, 0.6)
	chimney.Transparency = 1
	chimney.Anchored = true
	chimney.CanCollide, chimney.CanQuery, chimney.CanTouch, chimney.CastShadow = false, false, false, false
	chimney.CFrame = CFrame.new(at)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SMOKE
	emitter.Color = ColorSequence.new(rgb(204, 208, 202))
	emitter.LightInfluence = 1
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Speed = NumberRange.new(2.4, 4)
	emitter.Acceleration = Vector3.new(0.45, 0, 0.25)
	emitter.Lifetime = NumberRange.new(5, 8)
	emitter.Rate = 1.2
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Size = NumberSequence.new(1.2, 6)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.75),
		NumberSequenceKeypoint.new(0.4, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = chimney
	chimney.Parent = house.Parent
end

local function home(folder: Folder, base: CFrame, one: Home, index: number)
	local at, door = offset(base, one.At[1], one.At[2]), offset(base, one.Door[1], one.Door[2])
	local up = math.max(groundAt(at) + 2.4, deckAt(door) + 0.3)
	local frame = looking(Vector3.new(at.X, up, at.Z), door)
	local house = Models.Place(folder, SET, one.Kind, frame, one.Size, {
		Name = "House",
		Shadow = true,
		Tint = REEDS[1 + index % #REEDS],
	})
	if index % 2 == 1 or one.Stage == 0 then
		smoke(house, frame * (one.Smoke * one.Size))
	end
	-- A few planks from the walk to its door
	local step = frame * Vector3.new(0, 0, -6.4 * one.Size)
	local far = Vector3.new(door.X - step.X, 0, door.Z - step.Z)
	if far.Magnitude > 3 then
		local from = Vector3.new(door.X, deckAt(door) - 0.05, door.Z)
		Models.Place(folder, FEN, "Walk", CFrame.lookAt(from, step), Vector3.new(0.8, 1, far.Magnitude / 12), {
			Name = "Walk",
		})
	end
end

local function walk(folder: Folder, base: CFrame, points: { { number } })
	for index = 1, #points - 1 do
		local a, b =
			offset(base, points[index][1], points[index][2]), offset(base, points[index + 1][1], points[index + 1][2])
		local from, to = Vector3.new(a.X, deckAt(a), a.Z), Vector3.new(b.X, deckAt(b), b.Z)
		local long = (to - from).Magnitude
		Models.Place(
			folder,
			FEN,
			"Walk",
			CFrame.lookAt(from, to),
			Vector3.new(1, 1, (long + 0.5) / 12),
			{ Name = "Walk" }
		)
	end
end

local function villager(folder: Folder, frame: CFrame, index: number)
	local cloth = CLOTHES[1 + index % #CLOTHES]
	local who = HamletKit.Folk(folder, frame, cloth, { Height = HEIGHT, Skin = SKINS[1 + index % #SKINS] })
	local scale = HEIGHT / 1.6
	if index % 3 ~= 0 then
		local head = frame * CFrame.new(0, 1.25 * scale, 0)
		Models.Place(who, SET, "Hood", head, scale, { Tint = cloth:Lerp(WHITE, 0.12), Name = "Hood" })
	end
end

-- The runes on the Weeping One himself stand in the world, dark. On this player's screen one more row wakes with each stage.
local awake = 0
local watched: Instance? = nil

local function wake(rune: Instance)
	local index = tonumber(string.match(rune.Name, "^Rune(%d)$"))
	if index and rune:IsA("BasePart") then
		rune.Color = if index <= awake then RUNE else DARK
		rune.Material = if index <= awake then Enum.Material.Neon else Enum.Material.Plaster
	end
end

local function wakeSleeper(stage: number)
	awake = stage
	if typeof(workspace) ~= "Instance" then
		return -- a test
	end
	local island = workspace:FindFirstChild("Island")
	local fen = if island then island:FindFirstChild("Fen") else nil
	local giant = if fen then fen:FindFirstChild("The Weeping One") else nil
	if giant == nil then
		return
	end
	for _, rune in giant:GetChildren() do
		wake(rune)
	end
	if watched ~= giant then
		watched = giant
		giant.ChildAdded:Connect(wake) -- its meshes may come later than the village
	end
end

local function build(stage: number, folder: Folder, base: CFrame, dice: HamletKit.Dice): ()
	for _, way in WALKS do
		if way.Stage <= stage then
			walk(folder, base, way.Points)
		end
	end
	for index, one in HOMES do
		if one.Stage <= stage then
			home(folder, base, one, index)
		end
	end
	for index, stone in STONES do
		local frame = onGround(base, stone[1], stone[2], -60, stone[2]) * CFrame.new(0, -0.3, 0)
		Models.Place(folder, FEN, "Listener", frame, stone[3], { Shadow = true })
		local rune = Models.Place(folder, FEN, "ListenerRune_glow", frame, stone[3], {
			Name = "Rune",
			Tint = if index <= stage then RUNE else DARK,
		})
		rune.Material = if index <= stage then Enum.Material.Neon else Enum.Material.Plaster
	end
	HamletKit.Sign(folder, onGround(base, -39, 5.5, -60, 3), NAME, BOARD, nil, 6)
	for _, lamp in LAMPS do
		if lamp[1] <= stage then
			local at = offset(base, lamp[2], lamp[3])
			HamletKit.Lamp(folder, CFrame.new(at.X, deckAt(at) - 0.3, at.Z), 4.6, GLOW, WOOD)
		end
	end
	for index, who in PEOPLE do
		if who[1] <= stage then
			local at = offset(base, who[2], who[3])
			local frame = looking(Vector3.new(at.X, deckAt(at), at.Z), offset(base, who[4], who[5]))
			villager(folder, frame * CFrame.Angles(0, dice.Range(-0.25, 0.25), 0), index)
		end
	end
	-- What they live on: boats, nets, herbs; a garden on the dry side
	for _, thing in
		{
			{ 0, FEN, "Punt", 17, -7, 26, -12, 1.1, true },
			{ 0, SET, "Nets", 7, -4, 8, 6, 1.1, true },
			{ 0, FEN, "HerbRack", -25, 8, -24, -2, 0.75, false },
			{ 1, FEN, "Punt", 32, -40, 38, -52, 1.1, true },
			{ 1, HOME, "KitchenGarden", -33, 17, -33, 40, 0.95, false },
			{ 2, SET, "Nets", 24, -9, 20, 4, 1.1, true },
			{ 2, FEN, "Punt", 28, 4, 42, 6, 1.1, true },
			{ 2, FEN, "HerbRack", -40, -27, -30, -30, 0.75, false },
			{ 3, HOME, "KitchenGarden", -30, 31, -30, 50, 0.9, false },
			{ 3, HOME, "Stall", -21, -4.4, -20, 2, 0.85, false },
		} :: { { any } }
	do
		if thing[1] <= stage then
			local frame = onGround(base, thing[4], thing[5], thing[6], thing[7])
			if thing[9] then
				frame = frame.Rotation + Vector3.new(frame.X, SURFACE, frame.Z)
			end
			Models.Place(folder, thing[2], thing[3], frame, thing[8], { Shadow = true })
		end
	end
	for index, green in { { 0, -40, -14, 0.9 }, { 0, -14, 34, 0.8 }, { 1, -46, 22, 0.75 }, { 2, -47, -30, 0.85 } } do
		if green[1] <= stage then
			local frame = onGround(base, green[2], green[3], index * 9, 30) * CFrame.new(0, -0.3, 0)
			Models.Place(folder, FEN, "WillowYoung", frame, green[4], { Shadow = true })
		end
	end
	Models.Place(folder, NATURE, "Fern", onGround(base, -37, -9, 0, 0), 1.3)
	if stage >= 3 then
		local at = offset(base, 46, 1)
		local frame = looking(Vector3.new(at.X, DECK + 0.2, at.Z), offset(base, 36, 11))
		Models.Place(folder, SET, "RainHouse", frame, 1.12, { Name = "RainHouse", Shadow = true })
	end
	wakeSleeper(stage)
end

local Lines: { [number]: { string } } = {}
Lines[0] = {
	"He has wept as long as anyone remembers. We never learned for whom.",
	"His tears are salt. What we drink has to fall from the sky.",
	"The brickmakers need a heavy foot. Look at the old clay pit.",
	"Go softly past the pool. He is not awake, but he hears.",
}
Lines[1] = {
	"A stone at the lane has begun to glow. My mother never saw that.",
	"Two new hearths! The bricks came over by boat this morning.",
	"Four old stones stand at the river, in the west. They listen.",
	"When the mist lies low you can see only his face.",
}
Lines[2] = {
	"The pickers cannot cross the river. A giant who sits is a good bridge.",
	"Reed for the roof, clay for the hearth, willow for everything else.",
	"There was a village before ours, in the south. They built in stone.",
	"The herons rise when he dreams. Then the water rises too.",
}
Lines[3] = {
	"The rain house is full. Nobody in Reedwake drinks salt any more.",
	"His hands are shining. I think he knows that you are here.",
	"Eight roofs and a bell. We ring it when the fog comes down.",
	"Some say he weeps for the ones who still sleep. You could tell him.",
}

return {
	Build = build,
	Lines = Lines,
}
