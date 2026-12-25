--!strict
-- Knothole, the hamlet of Elderwood: tiny people who live in and round stumps and hollow trunks. A camp in a fallen log,
-- then stump houses with toadstool roofs, a square on a slice of tree, and at last the Hollow Tower with its seed-wing
-- on top. Built anew for each stage, on this screen only (HamletController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HamletConfig = require(ReplicatedStorage.Shared.Config.HamletConfig)
local HamletKit = require(script.Parent.Parent.HamletKit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

local SET, HOME, NATURE = "WorldElderwoodFolk", "WorldHomeFolk", "WorldNature"

type Dice = {
	Range: (from: number, to: number) -> number,
	Pick: <T>(list: { T }) -> T,
}

local rgb = Color3.fromRGB
local INK = rgb(104, 68, 50)
local GLOW = rgb(255, 222, 140)
local TWIG = rgb(196, 146, 98)
local CAPS = { rgb(238, 98, 72), rgb(255, 180, 70), rgb(255, 146, 176), rgb(96, 190, 255) }
local CLOTHES = { rgb(240, 96, 84), rgb(96, 190, 255), rgb(255, 196, 76), rgb(150, 236, 140), rgb(255, 142, 172) }
local SKIN = { rgb(255, 214, 170), rgb(214, 160, 116), rgb(150, 104, 76) }
local HATS = { rgb(255, 255, 255), rgb(255, 236, 150), rgb(255, 206, 130), rgb(214, 255, 214) }
local HOUSES = { "MushHouse", "LeafHouse", "AcornHouse" }

local function model(
	parent: Instance,
	name: string,
	frame: CFrame,
	scale: (number | Vector3)?,
	tint: Color3?,
	as: string?,
	set: string?
): BasePart
	return Models.Place(parent, set or SET, name, frame, scale, { Tint = tint, Name = as or name })
end

-- A place of the hamlet, on the ground: x to the right, z to the back, turned about the upright.
local function stand(base: CFrame, x: number, z: number, turn: number?): CFrame
	local at = base * Vector3.new(x, 0, z)
	return CFrame.new(at.X, Land.HeightAt(at.X, at.Z), at.Z) * base.Rotation * CFrame.Angles(0, turn or 0, 0)
end

-- Turned so that its front (-Z) looks at the middle of the hamlet.
local function facing(base: CFrame, x: number, z: number): CFrame
	return stand(base, x, z, math.atan2(x, z))
end

-- One of the tiny people, in a hat folded from one leaf.
local function person(parent: Instance, at: CFrame, dice: Dice)
	local tall = 3
	local folk = HamletKit.Folk(parent, at, dice.Pick(CLOTHES), { Height = tall, Skin = dice.Pick(SKIN) })
	local scale = tall / 1.6
	model(folk, "LeafHat", at * CFrame.new(0, 1.25 * scale, 0), scale, dice.Pick(HATS), "Hat")
end

-- 1 a toadstool, 2 a stump under big leaves, 3 an acorn on its point: door to the front, a window that is lit at night.
local function house(parent: Instance, at: CFrame, radius: number, high: number, roof: Color3, kind: number)
	local scale = Vector3.new(radius / 4.5, high / 7, radius / 4.5)
	model(parent, HOUSES[kind], at, scale, nil, "House")
	if kind == 1 then
		model(parent, "MushCap", at, scale, roof, "Cap")
	end
	local out = if kind == 1 then 3.75 elseif kind == 2 then 4.15 else 4.55
	local up = if kind == 3 then 4.6 else 4.3
	local pane = at * CFrame.Angles(0, -0.72, 0) * CFrame.new(0, up * scale.Y, -out * scale.X)
	model(parent, "YawnWindow", pane, 1.15, GLOW, "Light", HOME)
end

-- A lamp on a twig.
local function lamp(parent: Instance, at: CFrame, high: number)
	HamletKit.Lamp(parent, at, high, GLOW, TWIG)
end

local function sign(parent: Instance, at: CFrame)
	model(parent, "KnotSign", at, 1, nil, "Post")
	-- The letters are on a thin unseen part before the wood, on both sides
	local board = HamletKit.Box(
		parent,
		at * CFrame.new(0, 4.6, 0),
		Vector3.new(9.5, 3, 0.9),
		INK,
		{ Name = "Sign", Transparency = 1 }
	)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.CanvasSize = Vector2.new(300, 95)
		gui.LightInfluence = 0.6
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Text = HamletConfig.Hamlets.Elderwood.Name
		text.TextScaled = true
		text.Font = Enum.Font.FredokaOne
		text.TextColor3 = INK
		text.Parent = gui
		gui.Parent = board
	end
end

local function fire(parent: Instance, at: CFrame)
	model(parent, "Fire", at, 1.1, nil, nil, HOME)
end

-- The fallen hollow log they first slept in; later it is the store.
local function hollowLog(parent: Instance, at: CFrame)
	model(parent, "HollowLog", at, 1)
end

local function woodpile(parent: Instance, at: CFrame)
	model(parent, "LogPile", at, 0.5, nil, nil, HOME)
end

-- The square: a slice of a great tree, rings and all.
local function square(parent: Instance, at: CFrame)
	model(parent, "Slice", at, 1, nil, "Square")
end

-- A stall under one big toadstool.
local function stall(parent: Instance, at: CFrame)
	model(parent, "ToadStall", at, 1, nil, "Stall")
end

-- A rope bridge from one roof to another, with lanterns that sway.
local function bridge(parent: Instance, from: Vector3, to: Vector3, lanterns: number)
	local along = CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0)
	model(parent, "TwigBridge", along, Vector3.new((to - from).Magnitude / 20, 1, 1), nil, "Bridge")
	for index = 1, lanterns do
		local share = index / (lanterns + 1)
		local sag = 1.4 * (1 - (share * 2 - 1) ^ 2)
		local at = from:Lerp(to, share) - Vector3.new(0, sag + 1.1, 0)
		model(parent, "LampHead", CFrame.new(at), 1.6, GLOW, "Bob", HOME)
	end
end

-- The Hollow Tower: lit windows winding up, a toadstool roof, a living arm with a swing, and a seed-wing that turns.
local function tower(parent: Instance, at: CFrame)
	Models.Place(parent, SET, "HollowTower", at, 1, { Name = "Tower", Shadow = true })
	-- The seed-wing: great winged seeds they caught at Seedfall, turning on the front of the tower
	model(parent, "SeedWheel", at * CFrame.new(0, 50, -9.6) * CFrame.Angles(0, math.pi / 2, 0), 1, nil, "Spin")
	model(parent, "LampHead", at * CFrame.new(16, 28.6, 1.5), 2, GLOW, "Bob", HOME)
end

-- Where the stump houses stand: x, z, radius, height, kind of roof. Earlier ones are built first.
local HOMES = {
	{ -17, 3, 4.6, 7, 1 },
	{ 16, 6, 4.2, 8.5, 2 },
	{ -6, 19, 5, 6, 3 },
	{ 23, -9, 3.8, 6.5, 1 },
	{ -25, -10, 4.4, 9.5, 3 },
	{ 26, 20, 4.8, 11, 1 },
	{ -29, 16, 4, 7.5, 2 },
	{ -14, 29, 4.4, 8, 1 },
	{ 19, 31, 3.8, 6, 2 },
}
local HOMES_AT = { 0, 3, 6, 9 } -- for stage 0, 1, 2, 3
-- Where people stand, and which way they look (0 looks to the front)
local PEOPLE = {
	{ 4, -5, 2.6 },
	{ -3, -2, -2 },
	{ -10, -4, 0.4 },
	{ 9, -1, 1.2 },
	{ -2, -18, 0.2 },
	{ 6, 8, 2.9 },
	{ -8, 7, -2.5 },
	{ 17, -14, 0.9 },
	{ -9, -9, -0.6 },
	{ 2, -12, 0 },
	{ -5, 10, 3 },
	{ 11, 15, 1.8 },
}
local PEOPLE_AT = { 2, 4, 8, 11 }

local function build(stage: number, folder: Folder, base: CFrame, dice: Dice)
	stage = math.clamp(math.floor(stage), 0, 3)
	sign(folder, stand(base, 0, -30))
	if stage >= 2 then
		square(folder, stand(base, 0, 0))
		stall(folder, stand(base, 7, 5, -0.6))
		-- The lantern tree in the middle of the square
		local middle = stand(base, 0, 0)
		model(folder, "LampPost", middle, Vector3.new(2.2, 2.2, 2.2), TWIG, "Post", HOME)
		for index = 0, 2 do
			local arm = middle * CFrame.new(0, 8.2, 0) * CFrame.Angles(0, index * math.pi * 2 / 3, 0)
			model(folder, "LampHead", arm * CFrame.new(0, 0, -1), 2.2, GLOW, "Light", HOME)
		end
	else
		fire(folder, stand(base, 0, 0))
		model(folder, "Stump", stand(base, 3.9, -2.8), 0.5, nil, nil, NATURE)
	end
	hollowLog(folder, stand(base, -15, -15, 0.9))
	if stage == 0 then
		-- A leaf for a tent, a pack, a lantern on a twig
		model(folder, "LeafTent", stand(base, 11, 4, -0.5), 1)
		model(folder, "Hoard", stand(base, -6, 3), 0.16, nil, "Pack", "WorldElderwood")
		lamp(folder, stand(base, 8, -9), 4)
	end
	if stage >= 1 then
		woodpile(folder, stand(base, 13, -9, 0.3))
		-- A patch of toadstools they grow for the pot
		for index = 1, 3 do
			local patch = stand(base, 9 + index * 2.6, -15 - (index % 2) * 2.4)
			model(folder, "Mushrooms", patch, 1.1, CAPS[index]:Lerp(GLOW, 0.4), nil, NATURE)
		end
		lamp(folder, stand(base, -8, -24), 5)
		lamp(folder, stand(base, 8, -24), 5)
	end
	for index = 1, HOMES_AT[stage + 1] do
		local home = HOMES[index]
		house(folder, facing(base, home[1], home[2]), home[3], home[4], CAPS[1 + index % #CAPS], home[5])
	end
	if stage >= 2 then
		-- Rope bridges from the tallest stump
		local high = stand(base, -25, -10) * CFrame.new(0, 9.9, 0)
		bridge(folder, high.Position, (stand(base, -17, 3) * CFrame.new(0, 9, 0)).Position, 2)
		lamp(folder, stand(base, 14, -17), 5)
		lamp(folder, stand(base, -20, -22), 5)
	end
	if stage >= 3 then
		tower(folder, stand(base, 3, 21))
		local roof = stand(base, 26, 20) * CFrame.new(0, 13.5, 0)
		bridge(folder, roof.Position, (stand(base, 3, 21) * CFrame.new(8, 21.6, 0)).Position, 3)
		bridge(folder, roof.Position, (stand(base, 16, 6) * CFrame.new(0, 11, 0)).Position, 1)
	end
	for index = 1, PEOPLE_AT[stage + 1] do
		local place = PEOPLE[index]
		person(folder, stand(base, place[1] + dice.Range(-1, 1), place[2] + dice.Range(-1, 1), place[3]), dice)
	end
end

local Lines: { [number]: { string } } = {}
Lines[0] = {
	"Mind the log! That is our whole house.",
	"We came for the wood. Then we saw the size of the wood.",
	"Are you a hill? You are standing very like a hill.",
	"A log lies at the west edge. We pushed. It did not care.",
}
Lines[1] = {
	"Stumps make good houses. The door is the hard part.",
	"The tall pine up north has cones. We have no ladder that long.",
	"Tread softly! No, that is as soft as you get. Fine.",
	"Somebody lives in the east hollow. They only come out after dark.",
}
Lines[2] = {
	"Welcome to the square! It used to be one slice of tree.",
	"Blue caps glow on the high ground, south-east. Be quick there!",
	"When the seeds fall, stand still. They like you.",
	"Fresh toadstools! One feeds a family. You would need the forest.",
}
Lines[3] = {
	"See the Hollow Tower? Nine floors! Well, nine ladders.",
	"We caught the seed-wing at Seedfall. It never stopped turning.",
	"From the top we can see your knees.",
	"The sawyer asks after you. So do the Shy Ones, quietly.",
	"Knothole: finest town in any tree. Tell the other hills!",
}

return { Build = build, Lines = Lines }
