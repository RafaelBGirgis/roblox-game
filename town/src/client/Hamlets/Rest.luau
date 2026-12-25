--!strict
-- Wakestone, the village of the rune keepers in Giants' Rest, under the shoulder of the Eldest: low houses of field stone
-- under turf and slate on both sides of the lane from the avenue. Three of them smoke from the start; with the deeds
-- come neighbours, new stones and at last the keepers' hall with its bell. And with the village the runes wake: in the
-- circle, on the avenue, on the brow of the Eldest (the parts of World/Places/RestSleepers that carry a stage).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HamletKit = require(script.Parent.Parent.HamletKit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local Sleepers = require(ReplicatedStorage.Shared.Config.Areas.RestSleepers)

local SET, HOME, STONES, NATURE = "WorldRestFolk", "WorldHomeFolk", "WorldRest", "WorldNature"
local HEIGHT = 2.5 -- of a villager

local rgb = Color3.fromRGB
local v3 = Vector3.new
local WOOD = rgb(128, 98, 74)
local BOARD = rgb(196, 181, 149)
local CHALK = rgb(214, 203, 178)
local GLOW = rgb(255, 196, 112)
local CLOAKS = { rgb(122, 106, 88), rgb(139, 79, 61), rgb(93, 106, 112), rgb(112, 116, 84), rgb(150, 128, 98) }
local SKINS = { rgb(246, 206, 166), rgb(214, 162, 122), rgb(152, 106, 78), rgb(238, 212, 182) }

-- All places are { x, z } from the middle of the village, east and south. The lane comes from the avenue in the north-east
-- at (26, -42), goes through (14, -10) and (6, 24) and leaves in the south-west at (-36, 44); it is 14 wide.
type Home = { Stage: number, Kind: string, At: { number }, Door: { number } }
local HOMES: { Home } = {
	{ Stage = 0, Kind = "HouseSlate", At = { -7, -22 }, Door = { 14, -14 } },
	{ Stage = 0, Kind = "HouseTurf", At = { 28, -1 }, Door = { 12, -4 } },
	{ Stage = 0, Kind = "HouseTurf", At = { -13, 5 }, Door = { 4, -4 } },
	{ Stage = 1, Kind = "HouseTurf", At = { -31, -10 }, Door = { -18, -8 } },
	{ Stage = 1, Kind = "HouseSlate", At = { 38, -22 }, Door = { 22, -26 } },
	{ Stage = 2, Kind = "HouseSlate", At = { -34, 13 }, Door = { -20, 18 } },
	{ Stage = 2, Kind = "HouseTurf", At = { 15, 38 }, Door = { 4, 25 } },
	{ Stage = 3, Kind = "HouseTurf", At = { -20, -36 }, Door = { -8, -44 } },
}
local HALL = { 38, 24 } -- its bell looks north to the circle
local SMOKES = 4 -- chimneys that smoke at most

-- { from stage, x, z, x, z, width }
local PATHS: { { number } } = {
	{ 0, 9, -6, -20, -8, 4 },
	{ 1, -20, -8, -25, -9, 3.5 },
	{ 2, 1, 22, -24, 18, 3.5 },
	{ 3, 13, 5, 34, 9, 4 },
}
-- Field walls, { from stage, x, z, x, z }
local WALLS: { { number } } = {
	{ 0, 1, -34, 14, -32 },
	{ 0, 36, 5, 37, -9 },
	{ 1, -40, -20, -41, 0 },
	{ 2, -2, 40, -16, 46 },
	{ 3, 24, 34, 26, 44 },
}
-- { from stage, x, z, degrees }
local GARDENS: { { number } } = { { 0, -24, 2, 80 }, { 1, 30, -34, 10 }, { 2, -30, 27, 20 } }
-- { from stage, model, x, z, scale }
local GREENERY: { { any } } = {
	{ 0, "Bush", 20, 8, 0.9 },
	{ 0, "Daisy", 2, -14, 1.3 },
	{ 0, "Grass", -3, -11, 1.4 },
	{ 0, "Daisy", 20, -12, 1.3 },
	{ 1, "Bush", -23, -18, 1 },
	{ 1, "Daisy", -24, -3, 1.3 },
	{ 2, "Daisy", 1, 15, 1.3 },
	{ 2, "Bush", 24, 30, 0.9 },
	{ 3, "Daisy", 31, 8, 1.3 },
}
local LAMPS: { { number } } = { { 0, 5, -16 }, { 1, 20, -28 }, { 2, 15, 14 }, { 3, -8, 33 } }
-- { from stage, x, z, x and z of what they look at }: at the fire, at the new stone, on the lane, in the gardens
local PEOPLE: { { number } } = {
	{ 0, 0.5, -7.5, 3, -9.5 },
	{ 0, 5.8, -7.8, 3, -9.5 },
	{ 0, 17, -26, 26, -42 },
	{ 0, -24, -3.5, -24, 2 },
	{ 1, -13.5, -13.5, -17, -13 },
	{ 1, -20.5, -14, -17, -13 },
	{ 1, 11, 6, 14, -10 },
	{ 2, 13.5, 7.5, 11, 6 },
	{ 2, -26, 26, -30, 27 },
	{ 2, -10, 27, 6, 24 },
	{ 3, 37, 9, 36, -20 },
	{ 3, 40, 8.5, 36, -20 },
	{ 3, 18, -38, 26, -42 },
}

local function spot(base: CFrame, x: number, z: number): Vector3
	local at = base.Position + v3(x, 0, z)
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
	local mouth = HamletKit.Box(folder, CFrame.new(at), v3(1, 0.4, 1), CHALK, { Name = "Smoke", Transparency = 1 })
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 1.3
	emitter.Lifetime = NumberRange.new(7, 10)
	emitter.Speed = NumberRange.new(2.2, 3)
	emitter.SpreadAngle = Vector2.new(6, 6)
	emitter.Acceleration = v3(0.12, 0, -0.08)
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 6) })
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.4, 0.75),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Color = ColorSequence.new(rgb(236, 230, 224), rgb(236, 230, 224))
	emitter.LightEmission = 0.1
	emitter.Parent = mouth
end

local function path(folder: Folder, base: CFrame, x: number, z: number, toX: number, toZ: number, wide: number)
	local from, to = spot(base, x, z), spot(base, toX, toZ)
	local frame = CFrame.lookAt(from:Lerp(to, 0.5), to) * CFrame.new(0, 0.02, 0)
	HamletKit.Box(folder, frame, v3(wide, 0.3, (to - from).Magnitude + 0.6), CHALK, { Name = "Path" })
end

local function wall(folder: Folder, base: CFrame, x: number, z: number, toX: number, toZ: number)
	local long = math.sqrt((toX - x) ^ 2 + (toZ - z) ^ 2)
	local count = math.max(1, math.floor(long / 10 + 0.5))
	for index = 1, count do
		local share = (index - 0.5) / count
		local px, pz = x + (toX - x) * share, z + (toZ - z) * share
		-- Every second piece the other way round, so that no two neighbours are alike
		local side = if index % 2 == 0 then 1 else -1
		local frame = facing(base, px, pz, px - (toZ - z) * side, pz + (toX - x) * side, 0.3)
		Models.Place(folder, SET, "FieldWall", frame, v3(long / count / 10, 1, 1), { Name = "Wall" })
	end
end

local function keeper(folder: Folder, frame: CFrame, index: number)
	local cloak = CLOAKS[1 + index % #CLOAKS]
	local who = HamletKit.Folk(folder, frame, cloak, { Height = HEIGHT, Skin = SKINS[1 + index * 3 % #SKINS] })
	if index % 4 ~= 0 then
		local scale = HEIGHT / 1.6
		local head = frame * CFrame.new(0, 1.25 * scale, 0)
		Models.Place(who, SET, "Hood", head, scale, { Tint = cloak, Name = "Hood" })
	end
end

-- The runes of the valley wake with the village. Only on this player's screen, and only what is loaded.
local function wake(folder: Folder, stage: number)
	pcall(function()
		local around = folder.Parent
		local rest = around and around:FindFirstChild("Rest")
		if not rest then
			local island = workspace:FindFirstChild("Island")
			rest = island and island:FindFirstChild("Rest")
		end
		if not rest then
			return
		end
		for _, item in rest:GetDescendants() do
			local from = item:GetAttribute(Sleepers.Wakes)
			if type(from) == "number" and item:IsA("BasePart") then
				local awake = stage >= from
				item.Color = if awake then Sleepers.Runes else Sleepers.Asleep
				item.Material = if awake then Enum.Material.Neon else Enum.Material.SmoothPlastic
				if item:GetAttribute("Tint") then
					item:SetAttribute("Tint", item.Color)
				end
			end
		end
	end)
end

local function build(stage: number, folder: Folder, base: CFrame, dice: HamletKit.Dice): ()
	for _, way in PATHS do
		if way[1] <= stage then
			path(folder, base, way[2], way[3], way[4], way[5], way[6])
		end
	end
	local smokes = 0
	for _, home in HOMES do
		if home.Stage <= stage then
			local frame = facing(base, home.At[1], home.At[2], home.Door[1], home.Door[2], 0.2)
			dimmed(Models.Place(folder, SET, home.Kind, frame, 1, { Name = "House", Shadow = true }))
			if smokes < SMOKES then
				smokes += 1
				local slate = home.Kind == "HouseSlate"
				smoke(
					folder,
					(frame * CFrame.new(if slate then 5.2 else 4.2, if slate then 14.6 else 13, 1.4)).Position
				)
			end
		end
	end
	if stage >= 3 then
		-- The bell gable is at the model's right end
		local x, z = HALL[1], HALL[2]
		dimmed(Models.Place(folder, SET, "KeepersHall", facing(base, x, z, x - 1, z, 0.2), 1, {
			Name = "Hall",
			Shadow = true,
		}))
	end

	Models.Place(folder, HOME, "Fire", facing(base, 3, -9.5, 0, 0), 0.8)
	Models.Place(folder, HOME, "Firewood", facing(base, -2.5, -13.5, 3, -9.5), 0.8)
	Models.Place(folder, STONES, "Basin", facing(base, 20, 1.5, 12, -4), v3(0.16, 0.34, 0.16), { Name = "Trough" })
	HamletKit.Sign(folder, facing(base, 15, -38, 40, -46), "Wakestone", BOARD, nil, 6)
	-- The stone they are hewing, with its chips round it
	if stage >= 1 then
		local block = facing(base, -17, -13, -7, -10) * CFrame.new(0, 1.3, 0)
		Models.Place(folder, STONES, "Block", block, 0.7, { Name = "NewStone", Shadow = true })
		Models.Place(folder, NATURE, "Pebbles", facing(base, -14, -10.5, 0, 0), 0.8)
	end
	-- The village's own stone: its runes have woken since a golem helped
	if stage >= 2 then
		local stone = Models.Place(folder, STONES, "Menhir2", facing(base, -5, 14, 8, -4, 0.6), 0.42, {
			Name = "Stone",
			Shadow = true,
		})
		local runes = stone:FindFirstChild("Glow")
		if runes and runes:IsA("BasePart") then
			runes.Color = Sleepers.Runes
			runes:SetAttribute("Tint", Sleepers.Runes)
		end
	end

	for _, line in WALLS do
		if line[1] <= stage then
			wall(folder, base, line[2], line[3], line[4], line[5])
		end
	end
	for _, bed in GARDENS do
		if bed[1] <= stage then
			local turned = CFrame.new(spot(base, bed[2], bed[3])) * CFrame.Angles(0, math.rad(bed[4]), 0)
			Models.Place(folder, HOME, "KitchenGarden", turned, 0.9)
		end
	end
	for index, green in GREENERY do
		if green[1] <= stage then
			local turned = CFrame.new(spot(base, green[3], green[4])) * CFrame.Angles(0, index * 1.7, 0)
			Models.Place(folder, NATURE, green[2], turned, green[5])
		end
	end
	for _, lamp in LAMPS do
		if lamp[1] <= stage then
			HamletKit.Lamp(folder, CFrame.new(spot(base, lamp[2], lamp[3])), 4.4, GLOW, WOOD)
		end
	end
	for index, who in PEOPLE do
		if who[1] <= stage then
			local turned = facing(base, who[2], who[3], who[4], who[5]) * CFrame.Angles(0, dice.Range(-0.25, 0.25), 0)
			keeper(folder, turned, index)
		end
	end
	wake(folder, stage)
end

local Lines: { [number]: { string } } = {}
Lines[0] = {
	"Walk softly here. Four of your kind are asleep.",
	"We keep the runes. Nobody living has seen them all alight.",
	"Three new stones lie in the yard. Our sledge cannot move them.",
	"The Eldest was a gatherer. All this valley was his garden.",
}
Lines[1] = {
	"The rune on his arm woke in the night. That was you.",
	"The Runner lies in the river meadow. His round is still marked.",
	"At dawn the mist comes out of the ground, and he breathes slower.",
	"We hew one stone each winter. It must be ready before the thaw.",
}
Lines[2] = {
	"The Rain Caller's bowl is dry. It takes a giant to fill it.",
	"My father carved the ring. He never saw it shine.",
	"The Digger lies up on the height. Listen at his shaft.",
	"Herbs grow best along his side, where the stone keeps warm.",
}
Lines[3] = {
	"The bell is for the sleepers: one stroke at dawn, one at dusk.",
	"All the runes are awake. The children dance in the circle at dusk.",
	"Four stones, four gifts. They were always meant for one like you.",
	"Will you lie down here too, one day? Not soon, please.",
}

return {
	Build = build,
	Lines = Lines,
}
