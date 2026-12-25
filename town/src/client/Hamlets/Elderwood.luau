--!strict
-- Rootfold, the foresters' village between the feet of the Rooted One: dark timber on low stone walls, steep shingle
-- roofs gone green, smoke. Three houses stand there from the start; deeds bring more, and at last the moot hall. With
-- each stage one more of the giant's own runes wakes, and one more of the stones beside the road.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HamletKit = require(script.Parent.Parent.HamletKit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

local SET, HOME, NATURE, MARKS = "WorldElderwoodFolk", "WorldHomeFolk", "WorldNature", "WorldMarks"
local HEIGHT = 2.5 -- of a villager

local rgb = Color3.fromRGB
local WOOD = rgb(94, 70, 50)
local BOARD = rgb(206, 170, 120)
local INK = rgb(52, 36, 24)
local GLOW = rgb(255, 204, 122)
local RUNE, DARK = rgb(127, 230, 242), rgb(70, 82, 66)
local CLOTHES = {
	rgb(96, 112, 68), -- moss
	rgb(142, 96, 62), -- bark brown
	rgb(176, 134, 72), -- ochre
	rgb(112, 84, 64), -- dark wool
	rgb(178, 164, 132), -- linen
}
local HATS = { rgb(86, 98, 62), rgb(122, 92, 66), rgb(204, 176, 116) }
local SKINS = { rgb(238, 200, 162), rgb(206, 156, 116), rgb(150, 106, 78) }

-- All places are { x, z } from the middle of the village, x to the east (to the giant), z to the south. The road comes
-- over the bridge at (-40, 9), goes through the middle and on to his shins; the one to the saw pit leaves it at x = -28.
type Home = {
	Stage: number, -- it stands from this stage on
	Kind: string,
	Name: string?,
	At: { number },
	Door: { number }, -- what the door looks at
	Smoke: Vector3, -- the top of its chimney
	Scale: number?,
}
local CABIN, LONG, HALL = Vector3.new(-2, 14.6, 2.6), Vector3.new(2.8, 13.8, -1.6), Vector3.new(-3.9, 16.8, 4.8)
local HOMES: { Home } = {
	{ Stage = 0, Kind = "Cabin", At = { -15, -15 }, Door = { -4, 0 }, Smoke = CABIN },
	{ Stage = 0, Kind = "Longhouse", At = { 6, -15 }, Door = { 3, 0 }, Smoke = LONG },
	{ Stage = 0, Kind = "Cabin", At = { 11, 14 }, Door = { 5, 0 }, Smoke = CABIN, Scale = 1.06 },
	{ Stage = 1, Kind = "Cabin", At = { 26, -16 }, Door = { 18, 0 }, Smoke = CABIN },
	{ Stage = 1, Kind = "Longhouse", At = { -10, 17 }, Door = { -8, 2 }, Smoke = LONG },
	{ Stage = 2, Kind = "Longhouse", At = { -32, -11 }, Door = { -24, 6 }, Smoke = LONG, Scale = 0.95 },
	{ Stage = 2, Kind = "Cabin", At = { -9, -32 }, Door = { -4, -22 }, Smoke = CABIN, Scale = 0.96 },
	{ Stage = 3, Kind = "Moothall", Name = "Hall", At = { 13, -34 }, Door = { 15, -8 }, Smoke = HALL },
	{ Stage = 3, Kind = "Cabin", At = { 27, 13 }, Door = { 24, 0 }, Smoke = CABIN, Scale = 0.95 },
}
-- { from stage, set, model, x, z, x and z of what it looks at, scale }
local THINGS: { { any } } = {
	{ 0, HOME, "Fire", -3, -6, 0, 0, 0.8 },
	{ 0, HOME, "Bench", -6.6, -7.4, -3, -6, 0.85 },
	{ 0, HOME, "Bench", 0.4, -7.6, -3, -6, 0.85 },
	{ 0, HOME, "KitchenGarden", -25, -24, -25, 0, 0.9 },
	{ 0, HOME, "Firewood", 18.4, 14, 30, 14.6, 0.9 },
	{ 0, NATURE, "Fern", -21.5, -9.5, 0, 0, 1 },
	{ 0, NATURE, "Fern", 16.5, -20, 0, 0, 1.2 },
	{ 1, HOME, "Firewood", 34, -14, 44, -12, 0.9 },
	{ 1, HOME, "ChopStump", -19.6, 11, -14, 9, 0.9 },
	{ 1, NATURE, "Fern", -19, 22, 0, 0, 1.2 },
	{ 2, HOME, "KitchenGarden", 2, 24, 0, 0, 0.8 },
	{ 2, HOME, "Bench", 17.6, -6.4, 17, 0, 0.85 },
	{ 2, NATURE, "Fern", -16.5, -28, 0, 0, 1.2 },
	{ 3, HOME, "Bench", 4, -23.4, 12, -20, 0.85 },
}
-- The stones that wake: { x, z, which of the three, stage }
local STONES: { { number } } = { { -36, 16, 1, 1 }, { -22, -3.5, 2, 2 }, { 37, -7, 3, 3 } }
local LAMPS: { { number } } = { { 0, -11.5, -4 }, { 1, 19, 5 }, { 2, -23, 9.5 }, { 3, 6.6, -23.5 } }
-- { from stage, x, z, x and z of what they look at }
local PEOPLE: { { number } } = {
	{ 0, -5.6, -4, -3, -6 },
	{ 0, 0.2, -4.6, -3, -6 },
	{ 0, 4, 6, 40, 0 },
	{ 0, -24.6, -20, -25, -24 },
	{ 1, -17.4, 9.6, -19.6, 11 },
	{ 1, 18.4, -4, 40, 0 },
	{ 1, -4, 8.6, -40, 9 },
	{ 2, -30, 3, -40, 9 },
	{ 2, 2, 20, 2, 24 },
	{ 2, 20, -7.6, 18, -6.4 },
	{ 3, 9, -20.6, 13, -24 },
	{ 3, 14, -19.4, 9, -20.6 },
	{ 3, 33, 5, 60, 0 },
}

local function spot(base: CFrame, x: number, z: number, toX: number, toZ: number): CFrame
	local atX, atZ = base.X + x, base.Z + z
	return CFrame.new(atX, Land.StandAt(atX, atZ), atZ) * CFrame.Angles(0, math.atan2(x - toX, z - toZ), 0)
end

local function smoke(house: BasePart, at: Vector3)
	local top = Instance.new("Attachment")
	top.Name = "Smoke"
	top.WorldPosition = at
	local plume = Instance.new("ParticleEmitter")
	plume.Texture = "rbxasset://textures/particles/smoke_main.dds" -- ships with Roblox
	plume.Color = ColorSequence.new(rgb(208, 212, 202), rgb(222, 224, 214))
	plume.Rate = 1.6
	plume.Lifetime = NumberRange.new(5, 8)
	plume.Speed = NumberRange.new(2, 3)
	plume.EmissionDirection = Enum.NormalId.Top
	plume.SpreadAngle = Vector2.new(6, 6)
	plume.Size = NumberSequence.new(0.7, 4)
	plume.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.4, 0.75),
		NumberSequenceKeypoint.new(1, 1),
	})
	plume.Parent = top
	top.Parent = house
end

local function home(folder: Folder, base: CFrame, row: Home)
	local scale = row.Scale or 1
	local frame = spot(base, row.At[1], row.At[2], row.Door[1], row.Door[2])
	local house = Models.Place(folder, SET, row.Kind, frame, scale, { Name = row.Name or "House", Shadow = true })
	-- Panes shine by night only: HamletController lights what is named "Light"
	local panes = house:FindFirstChild("Glow")
	if panes and panes:IsA("BasePart") then
		panes.Name = "Light"
		panes.Material = Enum.Material.SmoothPlastic
	end
	smoke(house, frame * (row.Smoke * scale))
end

local function villager(folder: Folder, frame: CFrame, index: number)
	local who = HamletKit.Folk(folder, frame, CLOTHES[1 + index % #CLOTHES], {
		Height = HEIGHT,
		Skin = SKINS[1 + index * 2 % #SKINS],
	})
	if index % 4 ~= 0 then
		local scale = HEIGHT / 1.6
		local head = frame * CFrame.new(0, 1.25 * scale, 0)
		Models.Place(who, HOME, "FolkHat", head, scale, { Tint = HATS[1 + index % #HATS], Name = "Hat" })
	end
end

-- The giant is the server's and the same for all; which of his runes shine is this player's own
local function wake(folder: Folder, stage: number)
	local root: Instance? = folder.Parent -- in the pictures of tests/preview; in the game it has none yet
	if root == nil and typeof(workspace) == "Instance" then
		root = workspace:FindFirstChild("Island")
	end
	local region = root and root:FindFirstChild("Elderwood")
	local him = region and region:FindFirstChild("RootedOne", true)
	if not him then
		return
	end
	for index = 1, 4 do
		local rune = him:FindFirstChild(`Rune{index}`)
		if rune and rune:IsA("BasePart") then
			-- The last deed wakes two: the one over his heart and the one on his brow
			local awake = index <= stage or stage >= 3
			rune.Color = if awake then RUNE else DARK
			rune.Material = if awake then Enum.Material.Neon else Enum.Material.SmoothPlastic
			rune:SetAttribute("Tint", rune.Color) -- for the mesh that comes in its place
		end
	end
end

local function build(stage: number, folder: Folder, base: CFrame, dice: HamletKit.Dice): ()
	for _, row in HOMES do
		if row.Stage <= stage then
			home(folder, base, row)
		end
	end
	for _, row in THINGS do
		if row[1] <= stage then
			local set: string, name: string = row[2], row[3]
			Models.Place(folder, set, name, spot(base, row[4], row[5], row[6], row[7]), row[8])
		end
	end
	for _, row in STONES do
		local frame = spot(base, row[1], row[2], row[1] - 10, row[2] + 6) * CFrame.new(0, -0.3, 0)
		Models.Place(folder, MARKS, `ListenStone{row[3]}`, frame, 0.6)
		local lit = row[4] <= stage
		local rune = Models.Place(
			folder,
			MARKS,
			`ListenRune{row[3]}`,
			frame,
			0.6,
			{ Tint = if lit then RUNE else DARK, Name = "Rune" }
		)
		if lit then
			rune.Material = Enum.Material.Neon
		end
	end
	for _, row in LAMPS do
		if row[1] <= stage then
			HamletKit.Lamp(folder, spot(base, row[2], row[3], 0, 0), 4.4, GLOW, WOOD)
		end
	end
	if stage >= 2 then
		Models.Place(folder, HOME, "Stall", spot(base, 7, 6.6, 6, 0), 0.8)
	end
	for index, who in PEOPLE do
		if who[1] <= stage then
			local frame = spot(base, who[2], who[3], who[4], who[5]) * CFrame.Angles(0, dice.Range(-0.25, 0.25), 0)
			villager(folder, frame, index)
		end
	end
	HamletKit.Sign(folder, spot(base, -31, 14.6, -50, 12), "Rootfold", BOARD, INK, 5.5)
	wake(folder, stage)
end

local Lines: { [number]: { string } } = {}
Lines[0] = {
	"He sat down here to rest. The trees came later, one by one.",
	"We are foresters. For each tree we fell, we plant another.",
	"The storm brought a trunk down by the brook. We cannot move it.",
	"There is a stump north of the lake. It was the first tree of all.",
}
Lines[1] = {
	"The rune on his shin shines! My mother never saw it lit.",
	"The seed cones hang on the ridge, higher than any ladder.",
	"In the shade under the old trees the mushrooms grow by the basket.",
	"After dark the deer come down to drink, north of the lake.",
}
Lines[2] = {
	"His arms glow at night now. We sleep well in that light.",
	"A root of his runs under the brook valley, past three old stones.",
	"He holds a small wood in his hand. We never cut there.",
	"Our first foresters lie in the south-west, in a ring of white caps.",
}
Lines[3] = {
	"The moot hall stands! Its posts are whole trunks, as they should be.",
	"Even the rune on his brow is awake. Do you think he dreams of us?",
	"Sometimes he breathes out, and all the forest moves with it.",
	"Nine houses between his feet. He keeps the wind from every one.",
}

return { Build = build, Lines = Lines }
