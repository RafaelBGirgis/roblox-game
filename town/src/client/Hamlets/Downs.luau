--!strict
-- Breathlee, the village of the Windy Downs, in the lee below the hand of the Breathing One: thatched longhouses on both
-- sides of the lane, dry stone walls, and three old stones whose signs wake one after the other as the village grows.
-- Two farms and a cottage are there from the start; what stands once stays where it is. At last it has a mill of its own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HamletKit = require(script.Parent.Parent.HamletKit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

local SET, FOLK, NATURE = "WorldDowns", "WorldDownsFolk", "WorldNature" -- art/world/downs.py, downsfolk.py, nature.py
local NAME = "Breathlee"

local rgb = Color3.fromRGB
local WOOD = rgb(132, 98, 66)
local BOARD = rgb(214, 188, 140)
local LAMP = rgb(255, 217, 138)
local PATH = rgb(176, 150, 108)
local DRY = rgb(255, 240, 180)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- ships with Roblox
local BREATH = Vector3.new(-0.27, 0, 0.963)
local WALL_LONG = 11.6

-- All places are { x, z } from the middle of the village, x to the east and z to the south, whichever way the frame of
-- the hamlet is turned: the lane runs through from east to west and the sleeper lies in the north.
type Home = { Stage: number, Kind: string, Long: number, At: { number }, Door: { number } }
local HOMES: { Home } = {
	{ Stage = 0, Kind = "Farm", Long = 24, At = { -21, -17 }, Door = { -19, 4 } },
	{ Stage = 0, Kind = "LongHouse", Long = 20, At = { 20, -15 }, Door = { 17, 4 } },
	{ Stage = 0, Kind = "Cottage", Long = 14, At = { -2, 27 }, Door = { 0, 6 } },
	{ Stage = 1, Kind = "LongHouse", Long = 20, At = { 25, 25 }, Door = { 18, 6 } },
	{ Stage = 1, Kind = "Cottage", Long = 14, At = { -29, 25 }, Door = { -24, 4 } },
	{ Stage = 2, Kind = "Cottage", Long = 14, At = { 43, -13 }, Door = { 38, 6 } },
	{ Stage = 2, Kind = "Cottage", Long = 14, At = { -46, -14 }, Door = { -43, 4 } },
	{ Stage = 3, Kind = "LongHouse", Long = 20, At = { 0, -39 }, Door = { 1, -10 } },
}
local MILL = { -40, -35 } -- the pride of stage 3

-- { from stage that it stands, stage at which its sign wakes, x, z, size }
local STONES: { { number } } = {
	{ 0, 1, 1, -12, 0.55 },
	{ 0, 2, 40, 17, 0.62 },
	{ 0, 3, -45, 15, 0.62 },
}

-- Walls, { from stage, x, z, x, z }
local WALLS: { { number } } = {
	{ 0, -14, 38, 9, 38 },
	{ 0, 12, 15, 35, 15 },
	{ 1, 14, 37, 37, 36 },
	{ 1, -42, 36, -19, 38 },
	{ 1, -52, -26, -29, -29 },
	{ 2, 30, -27, 53, -24 },
	{ 3, -16, -51, 16, -52 },
}

-- Trodden earth from the lane to a door, { from stage, x, z, x, z, width }
local PATHS: { { number } } = {
	{ 0, -19, 2, -20, -11, 4 },
	{ 0, 17, 2, 19, -10, 4 },
	{ 0, -1, 10, -2, 22, 3.4 },
	{ 1, 18, 10, 23, 20, 3.4 },
	{ 1, -25, 8, -28, 20, 3.4 },
	{ 3, 1, 0, 0, -34, 3.4 },
}

-- { from stage, set, model, x, z, scale, degrees }
local THINGS: { { any } } = {
	{ 0, SET, "Cart", 6, 17.5, 0.95, 100 },
	{ 0, SET, "Stook", -13, 33, 1, 0 },
	{ 0, SET, "Stook", -18, 34, 1.1, 40 },
	{ 0, SET, "Stook", 5, 34, 1, 80 },
	{ 0, NATURE, "Bush", 7, -20, 1, 30 },
	{ 0, NATURE, "Bush", -36, -10, 1.1, 80 },
	{ 1, SET, "WoolSack", 32, -6, 0.42, 0 },
	{ 1, SET, "WoolSack", 34.6, -7, 0.36, 60 },
	{ 1, NATURE, "Bush", 38, 28, 1.1, 0 },
	{ 1, SET, "Stook", 12, 33, 1, 10 },
	{ 2, SET, "Cart", -12, -5.5, 0.95, 260 },
	{ 2, SET, "WoolSack", -33, -6, 0.42, 20 },
	{ 2, NATURE, "Bush", -38, 24, 1, 0 },
	{ 3, SET, "Heap", -31, -30, 0.5, 0 },
	{ 3, SET, "WoolSack", -30, -33, 0.4, 0 },
	{ 3, SET, "WoolSack", -28, -31, 0.36, 70 },
}

-- { from stage, who, x, z, x and z of what they look at }
local PEOPLE: { { any } } = {
	{ 0, "Weaver", 3, -8, 1, -12 },
	{ 0, "Reaper", 9, 9, 40, 4 },
	{ 0, "Miller", 11.5, 11, 9, 9 },
	{ 0, "Shepherd", -12, 8, -30, 4 },
	{ 1, "Weaver", 30, -4, 34, -7 },
	{ 1, "Miller", 20, 14, 18, 4 },
	{ 1, "Reaper", -24, 12, -10, 8 },
	{ 2, "Weaver", 36, 2, 30, -4 },
	{ 2, "Shepherd", -38, 3, -20, 4 },
	{ 2, "Miller", -8, -8, -12, -5 },
	{ 3, "Miller", -31, -26, -31, -30 },
	{ 3, "Weaver", 4, -28, 0, -34 },
	{ 3, "Reaper", 5.5, -30, 4, -28 },
}
-- { from stage, model, x, z, degrees }
local BEASTS: { { any } } = {
	{ 0, "SheepDog", -14, 10.5, 100 },
	{ 0, "SheepGrazing", -9, 19, 20 },
	{ 1, "SheepGrazing", -16, 20, 200 },
	{ 1, "Sheep", -13, 25, 120 },
	{ 2, "SheepGrazing", 48, 0, 250 },
	{ 2, "Sheep", 52, 3, 300 },
}
local LAMPS: { { number } } = { { 1, 10, -3 }, { 1, -31, -4 }, { 2, 32, 13 }, { 3, -10, 15 } }

type Spot = (x: number, z: number, yaw: number?) -> CFrame

-- The turn with which a front (-Z) at (x, z) looks at (toX, toZ)
local function toward(x: number, z: number, toX: number, toZ: number): number
	return math.atan2(x - toX, z - toZ)
end

-- Thin smoke out of a chimney that his breath carries off
local function smoke(folder: Folder, at: Vector3)
	local mouth = HamletKit.Box(folder, CFrame.new(at), Vector3.new(0.8, 0.2, 0.8), WOOD, {
		Name = "Smoke",
		Transparency = 1,
	})
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SMOKE
	emitter.Rate = 3
	emitter.Lifetime = NumberRange.new(5, 7)
	emitter.Speed = NumberRange.new(2.4, 3.2)
	emitter.SpreadAngle = Vector2.new(6, 6)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Acceleration = BREATH * 1.1
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-12, 12)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 5.5),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.3, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Color = ColorSequence.new(rgb(236, 230, 218))
	emitter.LightInfluence = 0.9
	emitter.Parent = mouth
end

local function house(folder: Folder, spot: Spot, home: Home)
	local x, z = home.At[1], home.At[2]
	local frame = spot(x, z, toward(x, z, home.Door[1], home.Door[2])) * CFrame.new(0, -0.4, 0)
	Models.Place(folder, SET, home.Kind, frame, 1, { Name = "House", Shadow = true })
	smoke(folder, frame * Vector3.new(home.Long * 0.24, 13.4, 1.2))
end

local function wall(folder: Folder, spot: Spot, line: { number })
	local x, z, toX, toZ = line[2], line[3], line[4], line[5]
	local count = math.max(1, math.round(math.sqrt((toX - x) ^ 2 + (toZ - z) ^ 2) / WALL_LONG))
	for index = 1, count do
		local a = spot(x + (toX - x) * (index - 1) / count, z + (toZ - z) * (index - 1) / count).Position
		local b = spot(x + (toX - x) * index / count, z + (toZ - z) * index / count).Position
		local frame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, (index % 2 - 0.5) * math.pi, 0)
		Models.Place(folder, SET, "DryStone", frame, Vector3.new((b - a).Magnitude / WALL_LONG, 0.9, 1), {
			Name = "Wall",
		})
	end
end

-- A stone whose sign is dark until the village has come so far
local function stone(folder: Folder, spot: Spot, row: { number }, awake: boolean)
	local x, z = row[3], row[4]
	local made = Models.Place(folder, SET, "WindStone", spot(x, z, toward(x, z, 0, 6)), row[5], {
		Name = "Stone",
		Shadow = true,
	})
	local glow = made:FindFirstChild("Glow")
	if glow and not awake then
		glow:Destroy()
	end
end

-- The village's own mill. The framework turns "Spin" about the X axis of its PrimaryPart, so a hidden axle carries it.
local function mill(folder: Folder, spot: Spot)
	local x, z = MILL[1], MILL[2]
	local frame = spot(x, z, toward(x, z, 0, 0)) * CFrame.new(0, -0.3, 0)
	Models.Place(folder, SET, "PostMill", frame, 1, { Name = "Mill", Shadow = true })
	local sails = Instance.new("Model")
	sails.Name = "Spin"
	local hub = frame * CFrame.new(0, 17.4, -6.3)
	sails.PrimaryPart = HamletKit.Box(sails, hub * CFrame.Angles(0, math.pi / 2, 0), Vector3.one, WOOD, {
		Name = "Axle",
		Transparency = 1,
	})
	Models.Place(sails, SET, "MillSails", hub, 1, { Name = "Sails", Shadow = true })
	sails.Parent = folder
end

local function build(stage: number, folder: Folder, base: CFrame, dice: HamletKit.Dice): ()
	local function spot(x: number, z: number, yaw: number?): CFrame
		local px, pz = base.X + x, base.Z + z
		return CFrame.new(px, Land.StandAt(px, pz), pz) * CFrame.Angles(0, yaw or 0, 0)
	end
	for _, home in HOMES do
		if home.Stage <= stage then
			house(folder, spot, home)
		end
	end
	for _, way in PATHS do
		if way[1] <= stage then
			local from, to = spot(way[2], way[3]).Position, spot(way[4], way[5]).Position
			local count = math.max(1, math.round((to - from).Magnitude / 9))
			for index = 1, count do
				local a = spot(
					way[2] + (way[4] - way[2]) * (index - 1) / count,
					way[3] + (way[5] - way[3]) * (index - 1) / count
				)
				local b = spot(way[2] + (way[4] - way[2]) * index / count, way[3] + (way[5] - way[3]) * index / count)
				local long = (b.Position - a.Position).Magnitude
				HamletKit.Box(
					folder,
					CFrame.lookAt((a.Position + b.Position) / 2, b.Position),
					Vector3.new(way[6], 0.3, long + 0.6),
					PATH,
					{ Name = "Path", Material = Enum.Material.Ground }
				)
			end
		end
	end
	for _, line in WALLS do
		if line[1] <= stage then
			wall(folder, spot, line)
		end
	end
	for _, row in STONES do
		stone(folder, spot, row, stage >= row[2])
	end
	for _, thing in THINGS do
		if thing[1] <= stage then
			local tint = if thing[3] == "Bush" then DRY else nil
			local frame = spot(thing[4], thing[5], math.rad(thing[7]))
			Models.Place(folder, thing[2], thing[3], frame, thing[6], { Tint = tint, Shadow = thing[3] == "Cart" })
		end
	end
	for _, who in PEOPLE do
		if who[1] <= stage then
			local yaw = toward(who[3], who[4], who[5], who[6]) + dice.Range(-0.25, 0.25)
			Models.Place(folder, FOLK, who[2], spot(who[3], who[4], yaw), dice.Range(0.95, 1.04), { Name = "Folk" })
		end
	end
	for _, beast in BEASTS do
		if beast[1] <= stage then
			Models.Place(folder, FOLK, beast[2], spot(beast[3], beast[4], math.rad(beast[5])), 1)
		end
	end
	for _, lamp in LAMPS do
		if lamp[1] <= stage then
			HamletKit.Lamp(folder, spot(lamp[2], lamp[3]), 4.2, LAMP, WOOD)
		end
	end
	HamletKit.Sign(folder, spot(36, -5, -math.pi / 2 - 0.5), NAME, BOARD, nil, 6)
	if stage >= 3 then
		mill(folder, spot)
	end
end

local Lines: { [number]: { string } } = {}
Lines[0] = {
	"Feel that? He breathes out, and the wheat bows. That is our wind.",
	"Three houses in his lee. My grandfather built the first of them.",
	"His breath blew the stooks over again, west of the village.",
	"The threshing floor is south of us. One step of yours is a day's work.",
}
Lines[1] = {
	"One of the old stones woke last night. The dog would not go near it.",
	"The flock is on the low pasture, by the road to Giants' Rest.",
	"New thatch, new neighbours. The wind brings good news too.",
	"In winter we sleep with an ear to the wall, and hear his heart.",
}
Lines[2] = {
	"Seven houses! And at night two of the stones light the lane.",
	"The mill at his feet has bare arms. The weavers have the cloth ready.",
	"Sit down before his face for a while. He knows when somebody is there.",
	"Good wool this year. The knights of Larkmoor buy all we can shear.",
}
Lines[3] = {
	"A mill of our own. And he turns it for us, asleep as he is.",
	"All three stones are awake. I was a child when the last one went dark.",
	"Do not run past his ear, please. We want him to wake up gently.",
	"There is a thorn in the south-east with a thread for every lamb.",
	"If he ever gets up, he will find his people here, and bread.",
}

return {
	Build = build,
	Lines = Lines,
}
