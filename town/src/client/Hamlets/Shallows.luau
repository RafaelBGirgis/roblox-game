--!strict
-- Waderslee, the fishing village in the lee of the Wader: low houses of field stone under grey boards, their doors to the
-- harbour. Three of them smoke from the start; with the deeds come neighbours, boats and nets, and at last the long hall
-- on the slope behind. And with the village the Wader's runes wake (World/Places/ShallowsWader), one with each stage.
-- The harbour itself always stands: World/Places/ShallowsHarbour.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HamletKit = require(script.Parent.Parent.HamletKit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local FOLK, SHORE, HOME = "WorldShallowsFolk", "WorldShallows", "WorldHomeFolk"
local HEIGHT = 2.5 -- of a villager
local LEVEL = WorldConfig.WaterLevel
local QUAY = 3.5 -- the top of the harbour wall

local rgb = Color3.fromRGB
local v3 = Vector3.new
local RUNE, DULL_RUNE = rgb(127, 230, 242), rgb(96, 84, 64)
local BOARD = rgb(196, 181, 149)
local WOOD = rgb(128, 98, 74)
local GLOW = rgb(255, 196, 112)
local SMOKE = rgb(236, 230, 224)
local CLOTHES = { rgb(93, 106, 112), rgb(139, 79, 61), rgb(122, 106, 88), rgb(88, 112, 118), rgb(150, 128, 98) }
local SKINS = { rgb(246, 206, 166), rgb(214, 162, 122), rgb(152, 106, 78), rgb(238, 212, 182) }

-- All places are { x, z } from the middle of the village, east and south. The road comes in from the north at (-2, -54),
-- runs along the quay (26, -14) to (29, 34) and leaves in the south at (13, 76); it is 14 wide. The quay reaches from 41 to 53.
type Home = { Stage: number, Kind: string, At: { number }, Door: { number }, Size: number? }
local HOMES: { Home } = {
	{ Stage = 0, Kind = "LongHouse", At = { 9, 36 }, Door = { 25, 35 } },
	{ Stage = 0, Kind = "House", At = { 10, 12 }, Door = { 26, 11 } },
	{ Stage = 0, Kind = "House", At = { 6, -12 }, Door = { 24, -15 } },
	{ Stage = 1, Kind = "House", At = { -13, 23 }, Door = { 4, 25 } },
	{ Stage = 1, Kind = "House", At = { -14, 1 }, Door = { 4, 1 } },
	{ Stage = 2, Kind = "House", At = { -16, -24 }, Door = { 2, -30 } },
	{ Stage = 2, Kind = "House", At = { 26, -44 }, Door = { 8, -36 } },
	{ Stage = 3, Kind = "LongHouse", At = { -36, 10 }, Door = { -18, 11 }, Size = 1.25 }, -- the hall
}
local SMOKES = 4 -- chimneys that smoke at most

-- Boats in the harbour: { from stage, x, z, degrees }
local BOATS: { { number } } = {
	{ 0, 56, -4.5, 4 },
	{ 0, 56.5, 11, 186 },
	{ 2, 56, -20, 176 },
}
-- On the quay and between the houses: { from stage, model, x, z, x and z of what it looks at, size }
type Thing = { any }
local THINGS: { Thing } = {
	{ 0, "Creels", 49.5, -24, 60, -24, 0.9 },
	{ 0, "Creels", 1, 24, 20, 24, 0.8 },
	{ 0, "FishRack", -2, 47, 14, 50, 1 },
	{ 1, "Creels", 49.5, 21, 60, 21, 0.9 },
	{ 2, "FishRack", -30, -10, -14, -12, 1 },
	{ 3, "Creels", -27, 24, -18, 20, 0.9 },
}
local LAMPS: { { number } } = { { 0, 17.5, 22 }, { 0, 43, 4 }, { 1, -4, 12 }, { 2, 6, -40 }, { 3, -24, -1 } }
-- { from stage, x, z, x and z of what they look at }
local PEOPLE: { { number } } = {
	{ 0, 49, -9, 56, -5 },
	{ 0, 50, 9, 56, 10 },
	{ 0, 49, 12, 56, 10 },
	{ 0, 3, 52, -2, 47 },
	{ 0, 17, 5, 30, 0 },
	{ 1, 0, 17, -4, 5 },
	{ 1, -1.5, 14.5, 4, 17 },
	{ 1, 46.5, 20, 49.5, 21 },
	{ 2, 5, -28, 8, -40 },
	{ 2, 14, -37, 8, -40 },
	{ 2, -25, -14, -30, -10 },
	{ 3, -20, 14, -14, 12 },
	{ 3, -20, 7, -14, 9 },
	{ 3, 47, -20, 56, -20 },
}
-- Gulls that sit: { from stage, x, y over the ground, z }
local GULLS: { { number } } = { { 0, 52, 0, 17 }, { 0, 51, 0, -28 }, { 1, 46, 0, 35 }, { 3, 51, 0, 27 } }

local function spot(base: CFrame, x: number, z: number): Vector3
	local at = base.Position + v3(x, 0, z)
	if x > 41 and x < 53 and math.abs(z) < 58 then
		return v3(at.X, QUAY, at.Z)
	end
	return v3(at.X, Land.StandAt(at.X, at.Z), at.Z)
end

-- On the ground at (x, z), the front to (toX, toZ)
local function facing(base: CFrame, x: number, z: number, toX: number, toZ: number, sink: number?): CFrame
	local at = spot(base, x, z) - v3(0, sink or 0, 0)
	return CFrame.lookAt(at, at + v3(toX - x, 0, toZ - z))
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
	local mouth = HamletKit.Box(folder, CFrame.new(at), v3(1, 0.4, 1), SMOKE, { Name = "Smoke", Transparency = 1 })
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 1.3
	emitter.Lifetime = NumberRange.new(6, 9)
	emitter.Speed = NumberRange.new(2, 2.8)
	emitter.SpreadAngle = Vector2.new(7, 7)
	emitter.Acceleration = v3(-0.35, 0, -0.2) -- from the sea to the land
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 5.5) })
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.4, 0.75),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Color = ColorSequence.new(SMOKE)
	emitter.LightEmission = 0.1
	emitter.Parent = mouth
end

-- A boat afloat: the controller lets everything named "Bob" go up and down
local function boat(folder: Folder, base: CFrame, x: number, z: number, turn: number, scale: number)
	local frame = CFrame.new(base.X + x, LEVEL - 0.9 * scale, base.Z + z) * CFrame.Angles(0, turn, 0)
	local made = Instance.new("Model")
	made.Name = "Bob"
	made.PrimaryPart = Models.Place(made, FOLK, "Boat", frame, scale, { Shadow = true })
	Models.Place(made, FOLK, "Mast", frame, scale, { Shadow = true })
	made.Parent = folder
end

-- One rune of the Wader wakes with each stage. Only on this player's screen, and only when he is loaded.
local function wake(folder: Folder, stage: number)
	pcall(function()
		local around = folder.Parent
		local region = around and around:FindFirstChild("Shallows")
		if not region then
			local island = workspace:FindFirstChild("Island")
			region = island and island:FindFirstChild("Shallows")
		end
		local him = region and region:FindFirstChild("The Wader")
		if not him then
			return
		end
		for index = 1, 3 do
			local rune = him:FindFirstChild(`Rune{index}`)
			if rune and rune:IsA("BasePart") then
				local awake = stage >= index
				rune.Color = if awake then RUNE else DULL_RUNE
				rune.Material = if awake then Enum.Material.Neon else Enum.Material.SmoothPlastic
				if rune:GetAttribute("Tint") then
					rune:SetAttribute("Tint", rune.Color)
				end
			end
		end
	end)
end

local function build(stage: number, folder: Folder, base: CFrame, dice: HamletKit.Dice): ()
	local smokes = 0
	for _, home in HOMES do
		if home.Stage <= stage then
			local size = home.Size or 1
			local frame = facing(base, home.At[1], home.At[2], home.Door[1], home.Door[2], 0.25)
			dimmed(Models.Place(folder, FOLK, home.Kind, frame, size, { Name = "House", Shadow = true }))
			if smokes < SMOKES then
				smokes += 1
				local mouth = if home.Kind == "House" then v3(3.4, 13.4, 0.4) else v3(4.2, 14.1, 0.4)
				smoke(folder, frame * (mouth * size))
			end
		end
	end

	-- The village's stone, set up by whoever came first; its runes answer since a golem helped
	local stone = facing(base, 17, 51, 26, 40, 0.4)
	Models.Place(folder, SHORE, "TideStone", stone, 0.6, { Name = "Stone", Shadow = true })
	local runes = Models.Place(folder, SHORE, "TideRune", stone, 0.6, {
		Name = "StoneRune",
		Tint = if stage >= 1 then RUNE else DULL_RUNE,
	})
	if stage >= 1 then
		runes.Material = Enum.Material.Neon
	end
	HamletKit.Sign(folder, facing(base, -8, -39, -20, -62), "Waderslee", BOARD, nil, 6)

	for index, row in BOATS do
		if row[1] <= stage then
			boat(folder, base, row[2], row[3], math.rad(row[4]), if index % 2 == 0 then 0.82 else 0.9)
		end
	end
	for _, thing in THINGS do
		if thing[1] <= stage then
			local frame = facing(base, thing[3], thing[4], thing[5], thing[6], 0.1)
			Models.Place(folder, FOLK, thing[2], frame, thing[7], { Shadow = true })
		end
	end
	if stage >= 2 then
		local rack = facing(base, -14, 44, -4, 60)
		Models.Place(folder, FOLK, "NetRack", rack, 0.8, { Shadow = true })
		for _, side in { -5.2, 5.2 } do
			Models.Place(folder, SHORE, "Net", rack * CFrame.new(side, 7.4, 0), v3(0.77, 0.76, 1))
		end
	end
	for _, lamp in LAMPS do
		if lamp[1] <= stage then
			HamletKit.Lamp(folder, CFrame.new(spot(base, lamp[2], lamp[3])), 4.4, GLOW, WOOD)
		end
	end
	for index, who in PEOPLE do
		if who[1] <= stage then
			local frame = facing(base, who[2], who[3], who[4], who[5]) * CFrame.Angles(0, dice.Range(-0.3, 0.3), 0)
			local coat = CLOTHES[1 + index % #CLOTHES]
			local one = HamletKit.Folk(folder, frame, coat, { Height = HEIGHT, Skin = SKINS[1 + index * 3 % #SKINS] })
			if index % 3 ~= 0 then
				local scale = HEIGHT / 1.6
				local head = frame * CFrame.new(0, 1.25 * scale, 0)
				Models.Place(one, HOME, "FolkHat", head, scale, { Name = "Hat" })
			end
		end
	end
	for index, gull in GULLS do
		if gull[1] <= stage then
			local at = v3(base.X + gull[2], QUAY + gull[3], base.Z + gull[4])
			local frame = CFrame.new(at) * CFrame.Angles(0, -math.pi / 2 + (index - 2) * 0.6, 0)
			Models.Place(folder, FOLK, "GullSits", frame, 0.6, { Name = "Gull" })
		end
	end
	wake(folder, stage)
end

local Lines: { [number]: { string } } = {}
Lines[0] = {
	"He walked in one morning, they say, and has not moved since.",
	"No storm comes past his back. That is why we live here.",
	"A boat lies high on the southern sand. We cannot move her.",
	"The herring stand out in the deep. Our nets do not reach them.",
}
Lines[1] = {
	"A rune woke on him in the night. The whole harbour stood and looked.",
	"Four old stones lead down to his back. The sand has them now.",
	"My brother came over from Saltmere. He says he will stay.",
	"Go softly on the mole. It is older than the village.",
}
Lines[2] = {
	"His seat is in the west, on the other shore. Nobody sits on it.",
	"In still weather you can hear him: one breath, from tide to tide.",
	"The keeper on the last sand is alone with his fire. Look in on him.",
	"The nets hold. My girl knotted every one of them.",
}
Lines[3] = {
	"We built the hall so that its door looks at him.",
	"All his runes are awake. The boats come home by their light.",
	"What was he walking to? You are the first we could ask.",
	"There is always a place for you in the lee of his arm.",
}

return {
	Build = build,
	Lines = Lines,
}
