--!strict
-- Emberfoot, the village at the Ember's feet: clay houses on three terraces between the shore of the gorge and the ledge he
-- sits on. Three of them are lived in from the start; with the deeds the terraces fill up from below, and at last the store
-- house stands on the highest. What stands once stays where it is. Three rune stones by the road wake one after the other,
-- and with them the runes on the Ember himself, whose fire breathes here (the server's part: World/Places/RedEmber).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local HamletKit = require(script.Parent.Parent.HamletKit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local Ember = require(ReplicatedStorage.Shared.Config.Areas.RedEmber)

local OWN, SHARED, REGION, MARKS = "WorldRedStepsFolk", "WorldHomeFolk", "WorldRedSteps", "WorldMarks"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- ships with Roblox
local HEIGHT = 2.5 -- of a villager
local SIZE = 1.1 -- of the houses

local rgb = Color3.fromRGB
local BOARD, POST, GLOW = rgb(224, 190, 140), rgb(134, 92, 62), rgb(255, 208, 128)
local RUNE, ASLEEP = rgb(127, 230, 242), rgb(110, 101, 84)
local CLOTHES = {
	rgb(172, 92, 66), -- rust
	rgb(198, 154, 82), -- ochre
	rgb(98, 122, 136), -- faded blue
	rgb(206, 182, 146), -- linen
	rgb(136, 104, 80), -- brown
}
local CLOTHS = { rgb(236, 217, 180), rgb(140, 72, 56), rgb(232, 220, 196), rgb(112, 124, 122) }
local SKINS = { rgb(214, 162, 122), rgb(152, 106, 78), rgb(182, 124, 86), rgb(122, 82, 62) }

-- All places are x, z of the world: the terraces are cut into the land where they are (Config/Areas/RedSteps).
local DOWNHILL, ASIDE = Vector3.new(0.5, 0, 0.866), Vector3.new(-0.866, 0, 0.5)
local ROWS = { Vector3.new(-896, 0, 2525), Vector3.new(-908, 0, 2504), Vector3.new(-921, 0, 2482) } -- from the shore up

type Home = {
	Stage: number, -- it stands from this stage on
	Kind: string,
	Row: number,
	Aside: number, -- from the middle of its terrace
	Turn: number, -- degrees from straight downhill
	Smoke: boolean?,
}
local HOMES: { Home } = {
	{ Stage = 0, Kind = "ClayTwo", Row = 1, Aside = 0, Turn = 3, Smoke = true },
	{ Stage = 0, Kind = "ClayDome", Row = 2, Aside = 17, Turn = -5, Smoke = true },
	{ Stage = 0, Kind = "ClayLow", Row = 1, Aside = 17, Turn = -4, Smoke = true },
	{ Stage = 1, Kind = "ClayTwo", Row = 2, Aside = 0, Turn = 4, Smoke = true },
	{ Stage = 1, Kind = "ClayLow", Row = 1, Aside = -17, Turn = 6 },
	{ Stage = 2, Kind = "ClayDome", Row = 3, Aside = 0, Turn = -3, Smoke = true },
	{ Stage = 2, Kind = "ClayTwo", Row = 2, Aside = -17, Turn = -4 },
	{ Stage = 3, Kind = "ClayTower", Row = 3, Aside = 17.5, Turn = 3, Smoke = true },
	{ Stage = 3, Kind = "ClayLow", Row = 3, Aside = -17, Turn = 5 },
}
-- From one terrace to the next: { from stage, lower terrace, aside }
local STAIRS: { { number } } = { { 0, 1, 8.6 }, { 1, 1, -8.6 }, { 1, 2, 8.6 }, { 3, 2, -8.6 } }
-- { model, rune, x, z }: each wakes with a stage
local STONES: { { any } } = {
	{ "ListenStone1", "ListenRune1", -937, 2467 },
	{ "ListenStone3", "ListenRune3", -915, 2458 },
	{ "ListenStone2", "ListenRune2", -890, 2460 },
}
-- { from stage, x, z, x and z of what they look at }
local PEOPLE: { { number } } = {
	{ 0, -932, 2539, -900, 2550 },
	{ 0, -929.5, 2537, -932, 2539 },
	{ 0, -886, 2533, -890, 2560 },
	{ 1, -903, 2536, -890, 2560 },
	{ 1, -934, 2517, -925, 2540 },
	{ 1, -928, 2459, -940, 2420 },
	{ 2, -882, 2527, -870, 2550 },
	{ 2, -899, 2513, -890, 2530 },
	{ 2, -940, 2463, -960, 2430 },
	{ 3, -912, 2464, -900, 2440 },
	{ 3, -909.5, 2466, -912, 2464 },
	{ 3, -927, 2491, -915, 2515 },
}
-- People on the flat roofs: { from stage, which of HOMES, across, up and back from the middle of its foot at scale 1 }
local ON_ROOFS: { { number } } =
	{ { 0, 1, 3.6, 8.4, -2 }, { 1, 5, 0, 8.7, 0 }, { 1, 4, 3.4, 8.4, -1.5 }, { 3, 9, -1, 8.7, 1 } }
local LAMPS: { { number } } = { { 0, -924, 2536 }, { 1, -873, 2524 }, { 2, -942, 2505 }, { 3, -930, 2470 } }
local POTS: { { number } } =
	{ { 0, -918, 2526, 0.62 }, { 1, -915, 2512, 0.5 }, { 2, -884, 2504, 0.55 }, { 3, -928, 2476, 0.5 } }

-- On the ground at x, z, looking at toX, toZ
local function spot(x: number, z: number, toX: number, toZ: number): CFrame
	local at = Vector3.new(x, Land.StandAt(x, z), z)
	return CFrame.lookAt(at, Vector3.new(toX, at.Y, toZ))
end

local function onTerrace(row: number, aside: number, turn: number): CFrame
	local at = ROWS[row] + ASIDE * aside
	local ahead = at + DOWNHILL * 10
	return spot(at.X, at.Z, ahead.X, ahead.Z) * CFrame.Angles(0, math.rad(turn), 0)
end

-- Panes that shine by night only: HamletController lights what is named "Light"
local function dimmed(house: BasePart)
	local panes = house:FindFirstChild("Glow")
	if panes and panes:IsA("BasePart") then
		panes.Name = "Light"
		panes.Material = Enum.Material.SmoothPlastic
	end
end

local function smoke(folder: Folder, at: Vector3)
	local holder =
		HamletKit.Box(folder, CFrame.new(at), Vector3.new(0.4, 0.4, 0.4), BOARD, { Name = "Smoke", Transparency = 1 })
	local rising = Instance.new("ParticleEmitter")
	rising.Texture = SMOKE
	rising.Rate = 1.6
	rising.Lifetime = NumberRange.new(4, 6)
	rising.Speed = NumberRange.new(2, 3)
	rising.SpreadAngle = Vector2.new(6, 6)
	rising.Acceleration = Vector3.new(0.4, 0, -0.2)
	rising.Color = ColorSequence.new(rgb(224, 206, 194))
	rising.Size = NumberSequence.new(0.8, 3.6)
	rising.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(0.3, 0.68),
		NumberSequenceKeypoint.new(1, 1),
	})
	rising.Parent = holder
end

local function villager(folder: Folder, frame: CFrame, index: number)
	local scale = HEIGHT / 1.6
	local who = HamletKit.Folk(folder, frame, CLOTHES[1 + index % #CLOTHES], {
		Height = HEIGHT,
		Skin = SKINS[1 + index * 3 % #SKINS],
	})
	Models.Place(who, OWN, "HeadScarf", frame * CFrame.new(0, 1.25 * scale, 0), scale, {
		Tint = CLOTHS[1 + index % #CLOTHS],
		Name = "Scarf",
	})
end

-- The Ember himself, on this player's screen: his fire swells and sinks with a slow breath, and his runes are as awake as
-- the village is large. Ends with the folder.
local function breathe(folder: Folder, stage: number)
	if RunService.IsClient == nil or not RunService:IsClient() then
		return -- a test
	end
	local share = stage / 3
	task.delay(0.2, function()
		while folder.Parent do
			local island = workspace:FindFirstChild("Island")
			local land = island and island:FindFirstChild("RedSteps")
			local ember = land and land:FindFirstChild("Ember")
			local breath = (0.5 - 0.5 * math.cos(os.clock() * math.pi * 2 / 7)) ^ 1.4
			if ember then
				local heart, runes = ember:FindFirstChild("Heart"), ember:FindFirstChild("Runes")
				if heart and heart:IsA("BasePart") then
					local heat = 0.5 + 0.5 * breath
					heart.Color = Color3.new(heat, heat, heat)
					local light = heart:FindFirstChildWhichIsA("PointLight")
					if light then
						light.Brightness = 0.7 + 1.5 * breath
					end
				end
				if runes and runes:IsA("BasePart") then
					runes.Color = if stage > 0 then Color3.new():Lerp(RUNE, 0.35 + 0.65 * share) else Ember.Asleep
					runes.Material = if stage > 0 then Enum.Material.Neon else Enum.Material.Plaster
				end
			end
			task.wait(0.1)
		end
	end)
end

local function build(stage: number, folder: Folder, _base: CFrame, dice: HamletKit.Dice): ()
	local frames: { CFrame } = {}
	for index, home in HOMES do
		local frame = onTerrace(home.Row, home.Aside, home.Turn)
		frames[index] = frame
		if home.Stage <= stage then
			dimmed(Models.Place(folder, OWN, home.Kind, frame, SIZE, { Name = "House", Shadow = true }))
			if home.Smoke then
				local top = Models.Data(OWN, home.Kind)
				local high = (top.At.Y + top.Size.Y / 2) * SIZE
				smoke(folder, (frame * CFrame.new(1.6, high - 0.8, 2.4)).Position)
			end
		end
	end
	for _, flight in STAIRS do
		if flight[1] <= stage then
			-- The foot at the back of the lower terrace; it climbs uphill
			local lower, upper = ROWS[flight[2]], ROWS[flight[2] + 1]
			local at = lower:Lerp(upper, 0.5) + ASIDE * flight[3] + DOWNHILL * 7.6
			local foot = Vector3.new(at.X, Land.StandAt(lower.X, lower.Z), at.Z)
			local rise = Land.StandAt(upper.X, upper.Z) - foot.Y
			Models.Place(folder, OWN, "Stairs", CFrame.lookAt(foot, foot - DOWNHILL), Vector3.new(1, rise / 16, 1), {
				Name = "Stairs",
				Shadow = true,
			})
		end
	end
	for index, stone in STONES do
		local x, z = stone[3], stone[4]
		local frame = spot(x, z, x - 6, z - 40)
		Models.Place(folder, MARKS, stone[1], frame, 0.8, { Name = "RuneStone", Shadow = true })
		local awake = index <= stage
		local rune =
			Models.Place(folder, MARKS, stone[2], frame, 0.8, { Name = "Rune", Tint = if awake then RUNE else ASLEEP })
		rune.Material = if awake then Enum.Material.Neon else Enum.Material.Plaster
	end
	HamletKit.Sign(folder, spot(-921, 2540, -880, 2566), "Emberfoot", BOARD, nil, 6.5)
	Models.Place(folder, SHARED, "Bench", spot(-934, 2536, -920, 2552), 0.85, { Name = "Bench" })
	for _, lamp in LAMPS do
		if lamp[1] <= stage then
			HamletKit.Lamp(folder, spot(lamp[2], lamp[3], -880, 2566), 4.4, GLOW, POST)
		end
	end
	for _, pots in POTS do
		if pots[1] <= stage then
			Models.Place(folder, REGION, "Pots", spot(pots[2], pots[3], -880, 2566), pots[4], { Name = "Pots" })
		end
	end
	for index, who in PEOPLE do
		if who[1] <= stage then
			local frame = spot(who[2], who[3], who[4], who[5]) * CFrame.Angles(0, dice.Range(-0.25, 0.25), 0)
			villager(folder, frame, index)
		end
	end
	for index, who in ON_ROOFS do
		if who[1] <= stage then
			local at = CFrame.new(who[3] * SIZE, who[4] * SIZE, who[5] * SIZE)
				* CFrame.Angles(0, dice.Range(-0.6, 0.6), 0)
			villager(folder, frames[who[2]] * at, index + 20)
		end
	end
	breathe(folder, stage)
end

local Lines: { [number]: { string } } = {}
Lines[0] = {
	"He sat down here with a fire in his chest. It has never gone out.",
	"In winter we lean on his feet. They are as warm as an oven.",
	"The smelter is cold. One block of coal is too heavy for us all.",
	"Stones fell on his smoke holes. Up behind him, on the high step.",
}
Lines[1] = {
	"A second terrace! We cut it where he once dragged his heel.",
	"One rune by the road is awake. My mother never saw that.",
	"Our bricks crack in the sun, over the bridge. We need some shade.",
	"The coal at the shore is warm in the hand. That is his doing.",
}
Lines[2] = {
	"The kilns burn day and night, and he does not seem to mind.",
	"Rustgate buys all our iron. They pay in cloth and salt.",
	"Three bowls stand up the road. When they burn, Rustgate answers.",
	"His gate still stands over the gorge. He must have come that way.",
}
Lines[3] = {
	"All three runes are awake, and those on his arm. He knows.",
	"The store house is full. This winter nobody will go hungry.",
	"Some nights the fire in him flares, and we sit outside and watch.",
	"The hearth in the west is his too. He cooked there, for friends.",
	"The bricks, the bowls, the bellows: there is always work here.",
}

return {
	Build = build,
	Lines = Lines,
}
