--!strict
-- Rimehollow, the village of the Frostcrown, under the hand of the Snowed-in One: stone below, timber above, steep roofs full
-- of snow round one fire. Three houses are there from the start; with the deeds come neighbours, a woodpile that is never
-- empty, and at last the miners' hall with a lantern on its ridge. With each stage runes wake on the sleeper himself
-- (server/World/Places/FrostSleeper): on his brow, on his arm, and in the end all of them shine.
-- All places are { x, z } in the world, because they fit in between his fingers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HamletKit = require(script.Parent.Parent.HamletKit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

local LAND, SET, HOME = "WorldFrostcrown", "WorldFrostcrownFolk", "WorldHomeFolk"
local rgb = Color3.fromRGB
local RUNE, DULL = rgb(127, 230, 242), rgb(92, 82, 70)
local BOARD = rgb(186, 160, 124)
local TRODDEN = rgb(186, 174, 160)
local WOOD = rgb(107, 74, 51)
local FIRE = { 729, 132 } -- the middle of the village
local WAKES: { [string]: number } = { Rune1 = 1, Rune2 = 2 } -- from which stage each rune on the sleeper shines

type Home = { Stage: number, Kind: string, At: { number }, Door: { number } }
local HOMES: { Home } = {
	{ Stage = 0, Kind = "HouseTall", At = { 714, 119 }, Door = FIRE },
	{ Stage = 0, Kind = "HouseLong", At = { 718, 152 }, Door = { 730, 136 } },
	{ Stage = 0, Kind = "HouseSmall", At = { 735, 159 }, Door = { 732, 140 } },
	{ Stage = 1, Kind = "HouseSmall", At = { 723, 97 }, Door = { 734, 112 } },
	{ Stage = 1, Kind = "HouseLong", At = { 749, 96 }, Door = { 736, 112 } },
	{ Stage = 2, Kind = "HouseSmall", At = { 715, 82 }, Door = { 704, 98 } },
	{ Stage = 2, Kind = "HouseTall", At = { 765, 119 }, Door = { 740, 130 } },
	{ Stage = 2, Kind = "HouseSmall", At = { 777, 100 }, Door = { 760, 106 } },
}
-- Two more stand under his hand for everybody (server/World/Regions/Frostcrown)
local CHIMNEYS: { [string]: Vector3 } = {
	HouseSmall = Vector3.new(-1.85, 13.4, 1.9),
	HouseLong = Vector3.new(-2.1, 14.6, 2.8),
	HouseTall = Vector3.new(-2, 17, 2.1),
}

-- Trodden snow: { from stage, x, z, x, z, width }
local PATHS: { { number } } = {
	{ 0, 698, 136, 724, 133, 5 },
	{ 0, 731, 137, 733, 152, 4 },
	{ 0, 727, 136, 723, 144, 4 },
	{ 1, 732, 127, 736, 111, 4 },
	{ 2, 702, 100, 710, 89, 3 },
	{ 2, 736, 130, 758, 122, 3 },
}
-- { from stage, x, z, degrees }
local WOODPILES: { { number } } = { { 0, 722, 126, 60 }, { 0, 711, 146, 0 }, { 1, 739, 104, 80 }, { 3, 725, 164, 20 } }
local FENCES: { { number } } = {
	{ 0, 706, 108, 90 },
	{ 0, 706, 101, 88 },
	{ 1, 733, 88, 0 },
	{ 1, 739.4, 88, 0 },
	{ 2, 706.5, 158, 90 },
}
local LAMPS: { { number } } = { { 0, 706, 141 }, { 1, 737, 118 }, { 2, 728, 147 }, { 3, 721, 139 } }
-- { from stage, x, z, what they look at }: round the fire, at the wood, on the way to the mine, at the doors
local PEOPLE: { { any } } = {
	{ 0, "Woman", 725.4, 130.6, 729, 132 },
	{ 0, "Porter", 708, 135, 730, 133 },
	{ 0, "Miner", 700.5, 118, 700, 90 },
	{ 1, "Miner", 731.6, 135.6, 729, 132 },
	{ 1, "Woman", 736, 107, 739, 104 },
	{ 1, "Porter", 701, 96, 704, 60 },
	{ 2, "Miner", 727, 135.6, 729, 132 },
	{ 2, "Woman", 744, 129, 730, 132 },
	{ 2, "Porter", 706.5, 94, 715, 82 },
	{ 3, "Woman", 733, 141, 746, 146 },
	{ 3, "Miner", 737.5, 136.5, 733, 141 },
	{ 3, "Porter", 698.5, 150, 700, 120 },
}

local function spot(x: number, z: number, toX: number, toZ: number): CFrame
	local at = Vector3.new(x, Land.StandAt(x, z), z)
	return CFrame.lookAt(at, Vector3.new(toX, at.Y, toZ))
end

local function turned(x: number, z: number, degrees: number): CFrame
	return CFrame.new(x, Land.StandAt(x, z), z) * CFrame.Angles(0, math.rad(degrees), 0)
end

-- Smoke stands straight up in the cold air
local function smoke(folder: Folder, at: Vector3)
	local part = HamletKit.Box(folder, CFrame.new(at), Vector3.one, WOOD, { Name = "Chimney", Transparency = 1 })
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 1.6
	emitter.Lifetime = NumberRange.new(9, 12)
	emitter.Speed = NumberRange.new(3, 4)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(3, 3)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2),
		NumberSequenceKeypoint.new(1, 5.5),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Color = ColorSequence.new(rgb(214, 220, 230), rgb(236, 240, 246))
	emitter.Parent = part
end

-- The runes on the sleeper, as this player sees them. They are the server's parts, so this only paints them.
local stageNow = 0
local watched: Instance? = nil

local function paint(him: Instance)
	for name, from in WAKES do
		local rune = him:FindFirstChild(name)
		if rune and rune:IsA("BasePart") then
			local awake = stageNow >= from
			rune.Color = if awake then RUNE else DULL
			rune.Material = if awake then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
end

local function wake(stage: number)
	stageNow = stage
	local found, him = pcall(function(): Instance?
		local island = workspace:FindFirstChild("Island")
		return island and island:FindFirstChild("SnowedInOne", true)
	end)
	if not found or him == nil then
		return
	end
	paint(him)
	if watched ~= him then
		watched = him
		-- The server exchanges the parts once when its meshes are made
		him.ChildAdded:Connect(function()
			task.defer(paint, him)
		end)
	end
end

local function build(stage: number, folder: Folder, _base: CFrame, dice: HamletKit.Dice): ()
	for _, way in PATHS do
		if way[1] <= stage then
			local from, to = spot(way[2], way[3], way[4], way[5]), spot(way[4], way[5], way[2], way[3])
			local size = Vector3.new(way[6] / 4, 1, ((to.Position - from.Position).Magnitude + 3) / 8)
			local frame = CFrame.lookAt(from.Position:Lerp(to.Position, 0.5), to.Position)
			Models.Place(folder, HOME, "TrodPath", frame, size, { Name = "Path", Tint = TRODDEN })
		end
	end
	for _, home in HOMES do
		if home.Stage <= stage then
			local frame = spot(home.At[1], home.At[2], home.Door[1], home.Door[2]) * CFrame.new(0, -0.3, 0)
			Models.Place(folder, LAND, home.Kind, frame, 1, { Name = "House", Shadow = true })
			smoke(folder, frame * CHIMNEYS[home.Kind])
		end
	end
	Models.Place(folder, HOME, "Fire", turned(FIRE[1], FIRE[2], 0), 0.9)
	HamletKit.Sign(folder, spot(706.5, 166, 694, 174), "Rimehollow", BOARD, nil, 6.5)
	for _, row in WOODPILES do
		if row[1] <= stage then
			Models.Place(folder, SET, "Woodpile", turned(row[2], row[3], row[4]), 1)
		end
	end
	for _, row in FENCES do
		if row[1] <= stage then
			Models.Place(folder, SET, "Fence", turned(row[2], row[3], row[4]), 1.05)
		end
	end
	for _, row in LAMPS do
		if row[1] <= stage then
			HamletKit.Lamp(folder, turned(row[2], row[3], 0), 4.6, nil, WOOD)
		end
	end
	for _, row in PEOPLE do
		if (row[1] :: number) <= stage then
			local turn = CFrame.Angles(0, dice.Range(-0.2, 0.2), 0)
			Models.Place(folder, SET, row[2], spot(row[3], row[4], row[5], row[6]) * turn, 1, { Name = "Folk" })
		end
	end
	if stage >= 1 then
		Models.Place(folder, LAND, "Cart", turned(729, 81, 70), 1, { Name = "Cart" })
	end
	if stage >= 3 then
		Models.Place(folder, SET, "Hall", spot(747, 144, FIRE[1], FIRE[2]) * CFrame.new(0, -0.3, 0), 1, {
			Name = "Hall",
			Shadow = true,
		})
	end
	wake(stage)
end

local Lines: { [number]: { string } } = {}
Lines[0] = {
	"Come in out of the wind. His hand has room for you too.",
	"He lay down before the first snow fell. The ridge is his back.",
	"The ice took the road house in one night. A warm ember would free it.",
	"The watch fires on his shoulder are cold. We dare not go up at dusk.",
}
Lines[1] = {
	"Did you see it? A sign on his brow, bright as ice in the sun.",
	"Two old shafts lie under the snow, north of the mine. Stamp hard.",
	"My father's father carved our door from a fir he had planted.",
	"There are gems in the rock at his wrist. He does not seem to mind.",
}
Lines[2] = {
	"Now his arm shines as well. The children count the signs at night.",
	"The masons build a cairn at the pass. They need shelter from the wind.",
	"Bread, wood, a dry roof. We ask no more of a winter.",
	"On still evenings his breath comes down the slope like warm fog.",
}
Lines[3] = {
	"The lantern on the hall can be seen from the meadow, they say.",
	"Eleven chimneys! He sleeps better with the smoke, I think.",
	"On the summit is a seat. He sat there, before he lay down here.",
	"On the cold side of the mountain is a gate. The ice keeps it shut.",
}

return {
	Build = build,
	Lines = Lines,
}
