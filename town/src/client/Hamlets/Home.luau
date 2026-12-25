--!strict
-- Little Yawn, the village of the Waking Meadow, in the shelter of Old Moss: cottages under red roofs round a small
-- green with a well. Two of them and a fire are there from the start; with the deeds come neighbours, kitchen gardens
-- and at last a hall with a bell. What stands once stays where it is, so that one sees the village grow.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HamletKit = require(script.Parent.Parent.HamletKit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

-- The cottages and the well are those of the whole meadow; the hall, walls, gardens and hats are art/world/homefolk.py
local SET, HOME, NATURE, MARKS = "WorldHomeFolk", "WorldHome", "WorldNature", "WorldMarks"
local HEIGHT = 2.5 -- of a villager

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local WOOD = rgb(150, 112, 74)
local BOARD = rgb(240, 222, 182)
local PATH = rgb(208, 184, 126)
local GLOW = rgb(255, 217, 138)
local YELLOW = rgb(255, 226, 120)
local WALLS = { WHITE, rgb(255, 246, 230), rgb(250, 240, 222) }
local CLOTHES = {
	rgb(158, 92, 68), -- russet
	rgb(188, 148, 84), -- ochre
	rgb(120, 130, 84), -- moss
	rgb(142, 112, 84), -- brown wool
	rgb(116, 128, 138), -- grey blue
	rgb(206, 186, 150), -- linen
}
local HATS = { rgb(232, 202, 132), rgb(140, 104, 76), rgb(232, 202, 132), rgb(112, 118, 84) }
local SKINS = { rgb(246, 206, 166), rgb(214, 162, 122), rgb(152, 106, 78), rgb(238, 212, 182) }

-- All places are { x, z } from the middle of the village; the front (-Z) looks to the road and the waking ring.
local GREEN = { 0, 2 } -- the middle of the green
local ROUND, LANE = 9.5, 4 -- of the lane round it: how far out, how wide

type Home = {
	Stage: number, -- it stands from this stage on
	Kind: string,
	Tall: number, -- studs from its foot to the top of its chimney
	At: { number },
	Door: { number }, -- what the door looks at
	Wood: boolean?, -- firewood at its wall
}
local HOMES: { Home } = {
	{ Stage = 0, Kind = "Cottage", Tall = 11.5, At = { -19, -4 }, Door = GREEN, Wood = true },
	{ Stage = 0, Kind = "CottageLong", Tall = 10.5, At = { 19, 0 }, Door = GREEN },
	{ Stage = 1, Kind = "CottageTall", Tall = 14, At = { -17, 14 }, Door = GREEN },
	{ Stage = 1, Kind = "CottageRound", Tall = 13.5, At = { 17, 17 }, Door = GREEN },
	{ Stage = 2, Kind = "Cottage", Tall = 11, At = { -12, -21 }, Door = { 0, -20 }, Wood = true },
	{ Stage = 2, Kind = "CottageTall", Tall = 13.5, At = { 13, -23 }, Door = { 0, -21 } },
	{ Stage = 2, Kind = "CottageLong", Tall = 10, At = { -33, 11 }, Door = { -20, 4 } },
	{ Stage = 3, Kind = "Cottage", Tall = 11.5, At = { 32, -16 }, Door = { 26, -40 }, Wood = true },
	{ Stage = 3, Kind = "CottageRound", Tall = 13, At = { -31, -14 }, Door = { -24, -40 } },
	{ Stage = 3, Kind = "Cottage", Tall = 12, At = { 32, 16 }, Door = { 20, 8 } },
}

-- { from stage, x, z, x, z, width }
local PATHS: { { number } } = {
	{ 0, 1, -39, 0, -7, 5 },
	{ 0, 0, 13, 0, 19, 4 },
	{ 1, -10, 4.5, -18, 4.5, 3 },
	{ 1, 10, 8.5, 15, 9, 3 },
	{ 2, -18, 4.5, -27, 6.5, 3 },
	{ 3, 15, 9, 27, 11, 3 },
	{ 3, 30, -22, 28, -39, 3 },
	{ 3, -29, -19, -27, -27, 3 },
}
-- Low walls of field stones, { from stage, x, z, x, z }
local FIELD_WALLS: { { number } } = {
	{ 0, -34, -9.5, -34, 1 },
	{ 0, 34.5, -6, 34.5, 6 },
	{ 1, -5, -30.5, -21, -27.5 },
	{ 1, 6, -31, 22, -31.5 },
	{ 2, -23, 30, -10, 32 },
	{ 3, 11, 33, 25, 31 },
}
-- { from stage, x, z, degrees }
local GARDENS: { { number } } = {
	{ 0, -29, -4, 90 },
	{ 0, 29.5, 0, 90 },
	{ 2, -17, 25, 0 },
	{ 3, 18, 27, 0 },
}
-- { from stage, model of WorldNature, x, z, scale }
local GREENERY: { { any } } = {
	{ 0, "Apple", -28, 24, 0.85 },
	{ 0, "Birch", 28, 27, 0.8 },
	{ 0, "Bush", -25, -10.5, 1 },
	{ 0, "Bush", 23.5, 9, 0.9 },
	{ 0, "Daisy", 4.5, 6, 1.3 },
	{ 0, "Tuft", -4.5, 5.5, 1 },
	{ 1, "Daisy", -11, 20, 1.3 },
	{ 1, "Bush", 23, 21, 0.9 },
	{ 2, "Daisy", 6, -27.5, 1.3 },
	{ 2, "Bush", -18.5, -23, 0.9 },
	{ 2, "Daisy", -5.5, -26, 1.2 },
	{ 3, "Bush", 8, 21, 0.9 },
	{ 3, "Bush", -8, 21, 0.9 },
	{ 3, "Daisy", 26, -20, 1.3 },
}
local LAMPS: { { number } } = { { 1, -4.5, -11.5 }, { 2, 4.5, -29 }, { 2, 11.5, 11 }, { 3, -5, 16.5 } }
-- { from stage, x, z, x and z of what they look at }: at the well, at the fire, in the gardens, on the lane
local PEOPLE: { { number } } = {
	{ 0, 2.6, 0.2, 0, 2 },
	{ 0, -4.6, -3.2, -3, -6 },
	{ 0, -29, -7.5, -29, -4 },
	{ 0, 3, -17, 0, -40 },
	{ 1, -1.4, -4, -3, -6 },
	{ 1, 12, 10, 0, 2 },
	{ 1, 25, 1, 29, 0 },
	{ 2, 5.6, -3.4, 7, -6 },
	{ 2, -2, -24, 3, -17 },
	{ 2, -15, 21.5, -17, 25 },
	{ 3, -2.2, 16.6, 0, -10 },
	{ 3, 2.4, 16, -2, 16.6 },
	{ 3, 27.5, -28, 0, -40 },
}

-- On the ground at (x, z), turned like the village and then by yaw.
local function spot(base: CFrame, x: number, z: number, yaw: number?): CFrame
	local at = base * Vector3.new(x, 0, z)
	return CFrame.new(at.X, Land.StandAt(at.X, at.Z), at.Z) * base.Rotation * CFrame.Angles(0, yaw or 0, 0)
end

-- The turn with which a front at (x, z) looks at (toX, toZ)
local function toward(x: number, z: number, toX: number, toZ: number): number
	return math.atan2(x - toX, z - toZ)
end

-- Panes that shine by night only: HamletController lights what is named "Light"
local function dimmed(house: BasePart)
	local panes = house:FindFirstChild("Glow")
	if panes and panes:IsA("BasePart") then
		panes.Name = "Light"
		panes.Material = Enum.Material.SmoothPlastic
	end
end

local function cottage(folder: Folder, base: CFrame, home: Home, tint: Color3)
	local x, z = home.At[1], home.At[2]
	local scale = home.Tall / Models.Data(HOME, home.Kind).Size.Y
	local frame = spot(base, x, z, toward(x, z, home.Door[1], home.Door[2])) * CFrame.new(0, -0.2, 0)
	dimmed(Models.Place(folder, HOME, home.Kind, frame, scale, { Name = "House", Shadow = true, Tint = tint }))
	if home.Wood then
		-- At the side wall without a window, which is 3.3 from the middle of a Cottage
		local side = frame * CFrame.new(-3.7 * scale, 0.2, 0.4 * scale) * CFrame.Angles(0, math.pi / 2, 0)
		Models.Place(folder, SET, "Firewood", side, 0.95, { Name = "Firewood" })
	end
end

-- A strip of trodden earth between two places
local function path(folder: Folder, base: CFrame, x: number, z: number, toX: number, toZ: number, wide: number)
	local from, to = spot(base, x, z).Position, spot(base, toX, toZ).Position
	local long = (to - from).Magnitude
	local frame = CFrame.lookAt(from:Lerp(to, 0.5), to) * CFrame.new(0, 0.02, 0)
	HamletKit.Box(folder, frame, Vector3.new(wide, 0.3, long + 0.6), PATH, { Name = "Path" })
end

local function round(folder: Folder, base: CFrame)
	local count = 14
	local each = 2 * (ROUND + LANE / 2) * math.tan(math.pi / count)
	for index = 1, count do
		local angle = index / count * math.pi * 2
		local x, z = GREEN[1] + math.sin(angle) * ROUND, GREEN[2] + math.cos(angle) * ROUND
		HamletKit.Box(folder, spot(base, x, z, angle), Vector3.new(each, 0.3, LANE), PATH, { Name = "Path" })
	end
end

local function wall(folder: Folder, base: CFrame, x: number, z: number, toX: number, toZ: number)
	local long = math.sqrt((toX - x) ^ 2 + (toZ - z) ^ 2)
	local count = math.max(1, math.floor(long / 8 + 0.5))
	local yaw = math.atan2(z - toZ, toX - x)
	for index = 1, count do
		local share = (index - 0.5) / count
		-- Every second piece the other way round, so that no two neighbours are alike
		local frame = spot(base, x + (toX - x) * share, z + (toZ - z) * share, yaw + (index % 2) * math.pi)
		Models.Place(folder, SET, "StoneWall", frame, Vector3.new(long / count / 8, 1, 1), { Name = "Wall" })
	end
end

local function villager(folder: Folder, frame: CFrame, index: number)
	local who = HamletKit.Folk(folder, frame, CLOTHES[1 + index % #CLOTHES], {
		Height = HEIGHT,
		Skin = SKINS[1 + index * 3 % #SKINS],
	})
	if index % 3 ~= 0 then
		local scale = HEIGHT / 1.6
		local head = frame * CFrame.new(0, 1.25 * scale, 0)
		Models.Place(who, SET, "FolkHat", head, scale, { Tint = HATS[1 + index % #HATS], Name = "Hat" })
	end
end

-- The runes on Old Moss's arms wake with the village: one from stage 1 on, both from stage 2. They stand beside the
-- village's folder, because he is no part of the village, and go when it goes.
local function wake(stage: number, folder: Folder)
	local moss = if typeof(workspace) == "Instance"
		then workspace:FindFirstChild(WorldConfig.OldMoss.Name, true)
		else nil
	if moss == nil or stage < 1 then
		return
	end
	local awake = Instance.new("Folder")
	awake.Name = "MossRunes"
	for _, dark in moss:GetChildren() do
		local index = string.match(tostring(dark:GetAttribute("Model")), "MossRune(%d)$")
		if index and dark:IsA("BasePart") and (tonumber(index) :: number) <= stage then
			local scale = WorldConfig.OldMoss.Scale
			local foot = dark.CFrame * CFrame.new(-Models.Data(MARKS, `MossRune{index}`).At * scale)
			Models.Place(awake, MARKS, `MossLit{index}_glow`, foot, scale, { Name = "Rune" })
		end
	end
	awake.Parent = workspace
	folder.Destroying:Once(function()
		awake:Destroy()
	end)
end

local function build(stage: number, folder: Folder, base: CFrame, dice: HamletKit.Dice): ()
	wake(stage, folder)
	round(folder, base)
	for _, way in PATHS do
		if way[1] <= stage then
			path(folder, base, way[2], way[3], way[4], way[5], way[6])
		end
	end
	for index, home in HOMES do
		if home.Stage <= stage then
			cottage(folder, base, home, WALLS[1 + index % #WALLS])
		end
	end
	Models.Place(folder, HOME, "Well", spot(base, GREEN[1], GREEN[2], 0.35), 1, { Shadow = true })
	Models.Place(folder, SET, "Fire", spot(base, -3, -6), 0.75)
	Models.Place(folder, SET, "Bench", spot(base, -6.4, -5.4, toward(-6.4, -5.4, -3, -6)), 0.8)
	HamletKit.Sign(folder, spot(base, 7, -34.5, -0.1), "Little Yawn", BOARD, nil, 6.5)

	for _, line in FIELD_WALLS do
		if line[1] <= stage then
			wall(folder, base, line[2], line[3], line[4], line[5])
		end
	end
	for _, bed in GARDENS do
		if bed[1] <= stage then
			Models.Place(folder, SET, "KitchenGarden", spot(base, bed[2], bed[3], math.rad(bed[4])), 1)
		end
	end
	for index, green in GREENERY do
		if green[1] <= stage then
			local name: string = green[2]
			Models.Place(folder, NATURE, name, spot(base, green[3], green[4], index * 1.7), green[5], {
				Shadow = name == "Apple" or name == "Birch",
				Tint = if name == "Daisy" and index % 2 == 0 then YELLOW else nil,
			})
		end
	end
	for _, lamp in LAMPS do
		if lamp[1] <= stage then
			HamletKit.Lamp(folder, spot(base, lamp[2], lamp[3]), 4.4, GLOW, WOOD)
		end
	end
	for index, who in PEOPLE do
		if who[1] <= stage then
			local yaw = toward(who[2], who[3], who[4], who[5]) + dice.Range(-0.25, 0.25)
			villager(folder, spot(base, who[2], who[3], yaw), index)
		end
	end
	if stage >= 2 then
		Models.Place(folder, SET, "Stall", spot(base, 7.4, -6.6, toward(7.4, -6.6, 0, 2)), 0.85)
	end
	if stage >= 3 then
		dimmed(Models.Place(folder, SET, "YawnHall", spot(base, 0, 27.5), 1, { Name = "Hall", Shadow = true }))
	end
end

local Lines: { [number]: { string } } = {}
Lines[0] = {
	"You got up! Old Moss only sat down, long ago, and he sits there still.",
	"We live in his shelter. The wind goes round him, and so round us.",
	"Our spring has silted up. Look in the footprint, south-east.",
	"The wind flattens the young wheat. Could you sit down beside it?",
}
Lines[1] = {
	"New neighbours! They heard that a giant is awake again.",
	"The mill behind the wheat stands still. Run round it and it turns.",
	"My grandmother said the giants lay down one by one. You got up.",
	"Every land has its sleeper. Ours is the one with the moss.",
}
Lines[2] = {
	"The miners need a beam for their hoist. The woodcutters have it ready.",
	"There are old stones in the south. They listen. Stand still there.",
	"Bread on the stall, water in the well. That is your doing.",
	"On some mornings Old Moss hums, and then the larks come.",
}
Lines[3] = {
	"The bell is hung. We ring it softly, he is still asleep.",
	"Ten houses and a hall. When I was small there were two.",
	"Perhaps the others will get up too, now that they hear your steps.",
	"The runes in the south glow for you. They never did for us.",
	"The wheat, the mill, the spring: they always need a giant again.",
}

return {
	Build = build,
	Lines = Lines,
}
