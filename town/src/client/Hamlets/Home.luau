--!strict
-- Little Yawn, the hamlet of the Waking Meadow. Everybody here has only just got up: the houses are round and cream
-- and wear nightcaps with a pompom, and the people keep theirs on all day. From a camp with a hammock it grows to a
-- small town whose tower wears the biggest nightcap of all and flies a kite from its tip.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HamletKit = require(script.Parent.Parent.HamletKit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

local SET = "WorldHomeFolk"

type Dice = { Range: (from: number, to: number) -> number, Pick: <T>(list: { T }) -> T }

local rgb = Color3.fromRGB
local CREAM = rgb(250, 240, 214)
local WOOD = rgb(150, 106, 72)
local WHITE = rgb(255, 255, 250)
local GLOW = rgb(255, 222, 140)
local PATH = rgb(236, 214, 170)
local CAPS = { rgb(238, 96, 96), rgb(90, 150, 232), rgb(255, 196, 72), rgb(120, 196, 130), rgb(190, 130, 226) }
local SKINS = { rgb(255, 214, 170), rgb(214, 160, 120), rgb(150, 104, 76), rgb(250, 226, 196) }

-- A flat plain part: the square and the paths
local function piece(
	folder: Folder,
	name: string,
	frame: CFrame,
	size: Vector3,
	color: Color3,
	shape: Enum.PartType?
): Part
	return HamletKit.Box(folder, frame, size, color, { Name = name, Shape = shape })
end

local function model(
	folder: Folder,
	name: string,
	frame: CFrame,
	scale: (number | Vector3)?,
	tint: Color3?,
	as: string?
): BasePart
	return Models.Place(folder, SET, name, frame, scale, { Tint = tint, Name = as or name, Shadow = false })
end

-- A place of the hamlet on the ground, turned like the hamlet and then by yaw.
local function spot(base: CFrame, x: number, z: number, yaw: number?): CFrame
	local at = base * Vector3.new(x, 0, z)
	return CFrame.new(at.X, Land.HeightAt(at.X, at.Z), at.Z) * base.Rotation * CFrame.Angles(0, yaw or 0, 0)
end

-- Turns a thing at (x, z) so that its front looks at the square in the middle.
local function inward(x: number, z: number): number
	return math.atan2(x, z)
end

-- A round house in a nightcap, its door to -Z: the house with fur and pompom, its cap in a colour, and a window
-- that is lit at night. 2 or 3 parts.
local function house(folder: Folder, foot: CFrame, scale: number, cap: Color3, dice: Dice, window: boolean)
	-- The cap hangs to one side or the other: half of the houses are stretched a little instead of mirrored
	local wide = if dice.Range(0, 1) < 0.5 then 1 else 1.08
	local size = Vector3.new(scale * wide, scale, scale)
	model(folder, "YawnHouse", foot, size, nil, "House")
	model(folder, "YawnCap", foot, size, cap, "Cap")
	if window then
		local turn = CFrame.Angles(0, dice.Pick({ -0.8, 0.8 }), 0)
		model(folder, "YawnWindow", foot * turn * CFrame.new(0, 2.5 * scale, -2.48 * scale), scale, GLOW, "Light")
	end
end

-- One of the tiny people, always in a nightcap; hops when cheering.
local function person(folder: Folder, foot: CFrame, dice: Dice, cheering: boolean?)
	local cap = dice.Pick(CAPS)
	HamletKit.Folk(folder, foot, dice.Pick(CAPS):Lerp(WHITE, 0.45), {
		Height = 2.5,
		Skin = dice.Pick(SKINS),
		Hat = cap,
		Name = if cheering then "Bob" else "Folk",
	})
end

local function people(folder: Folder, base: CFrame, dice: Dice, places: { { number } })
	for index, place in places do
		person(folder, spot(base, place[1], place[2], dice.Range(-3, 3)), dice, index % 3 == 0)
	end
end

local function lamp(folder: Folder, foot: CFrame)
	HamletKit.Lamp(folder, foot, 4.6, GLOW, WOOD)
end

-- The name on a board between two posts, one of them in a nightcap; the letters are on a thin clear part before it.
local function sign(folder: Folder, foot: CFrame, wide: number, text: string)
	model(folder, "YawnSign", foot, Vector3.new(wide / 12, 1, 1), nil, "Post")
	local board = piece(folder, "Sign", foot * CFrame.new(0, 4.4, 0), Vector3.new(wide + 1.2, 2.3, 0.6), CREAM)
	board.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = rgb(96, 70, 52)
	label.Parent = gui
end

-- A fire in a ring of stones; the flame glows.
local function fire(folder: Folder, foot: CFrame)
	model(folder, "Fire", foot, 1.1)
end

-- Somebody still asleep in a hammock between two posts.
local function hammock(folder: Folder, foot: CFrame)
	model(folder, "Hammock", foot, 1)
end

local function tent(folder: Folder, foot: CFrame, color: Color3)
	model(folder, "Tent", foot, 1, color)
end

-- A small kite on a stick that bobs in the wind.
local function kite(folder: Folder, foot: CFrame, tall: number, color: Color3)
	model(folder, "Kite", foot, tall / 13, color, "Bob")
end

-- A pinwheel on a pole; its head turns about the axle.
local function pinwheel(folder: Folder, foot: CFrame, tall: number)
	model(folder, "PinPole", foot, tall / 12, nil, "Post")
	model(
		folder,
		"PinHead",
		foot * CFrame.new(0, tall, -0.9) * CFrame.Angles(0, math.pi / 2, 0),
		tall / 12,
		nil,
		"Spin"
	)
end

-- A line of little flags between two posts.
local function bunting(folder: Folder, from: CFrame, to: CFrame)
	local a, b = from.Position, to.Position
	local along = CFrame.lookAt(a:Lerp(b, 0.5), b) * CFrame.Angles(0, math.pi / 2, 0)
	model(folder, "Bunting", along, Vector3.new((b - a).Magnitude / 24, 1, 1))
end

-- The well in the middle: a stone ring, a bucket and a little roof in a nightcap.
local function well(folder: Folder, foot: CFrame)
	model(folder, "Well", foot, 1)
end

-- The pride of Little Yawn: a tower in the biggest nightcap anywhere, a clock that glows, and a kite from the tip.
local function tower(folder: Folder, foot: CFrame)
	Models.Place(folder, SET, "YawnTower", foot, 1, { Name = "Tower", Shadow = true })
	model(folder, "TowerKite", foot * CFrame.new(13.1, 50.6, 0), 1, nil, "Bob")
end

-- Where the houses stand at each stage, { x, z, scale }: a horseshoe that is open to the front (-Z), growing outward.
local HOMES: { { { number } } } = {
	{ { -15, 4, 1 }, { 15, 2, 1.1 }, { -7, 18, 0.9 }, { 9, 17, 1 } },
	{
		{ -17, 2, 1.1 },
		{ 17, 0, 1.2 },
		{ -22, 16, 1 },
		{ 22, 15, 1 },
		{ -10, 25, 1.2 },
		{ 10, 26, 1.1 },
		{ 0, 31, 0.9 },
	},
	{
		{ -17, 0, 1.2 },
		{ 17, -2, 1.3 },
		{ -26, 12, 1.1 },
		{ 26, 11, 1.2 },
		{ -30, -6, 0.9 },
		{ 30, -8, 1 },
		{ -18, 26, 1.2 },
		{ 18, 27, 1.1 },
		{ -31, 25, 0.9 },
		{ 31, 24, 1 },
	},
}

local function homes(folder: Folder, base: CFrame, dice: Dice, stage: number)
	for index, home in HOMES[stage] do
		local x, z = home[1], home[2]
		house(
			folder,
			spot(base, x, z, inward(x, z) + dice.Range(-0.25, 0.25)),
			home[3],
			CAPS[1 + (index + stage) % #CAPS],
			dice,
			stage > 1 or index % 2 == 0
		)
	end
end

local function square(folder: Folder, base: CFrame, wide: number)
	HamletKit.Drum(folder, spot(base, 0, 6) * CFrame.new(0, 0.12, 0), 0.3, wide, PATH, { Name = "Square" })
	piece(folder, "Path", spot(base, 0, -16) * CFrame.new(0, 0.1, 0), Vector3.new(5, 0.3, 24), PATH)
end

local function build(stage: number, folder: Folder, base: CFrame, dice: Dice): ()
	sign(folder, spot(base, if stage == 0 then -9 else 0, -31), if stage < 2 then 9 else 12, "Little Yawn")
	if stage <= 0 then
		-- A camp: three tents round a fire, one camper still in the hammock, the first kite on a stick
		tent(folder, spot(base, -9, 4, 0.6), CAPS[1])
		tent(folder, spot(base, 9, 2, -0.7), CAPS[2])
		tent(folder, spot(base, 1, 13, 0.1), CAPS[3])
		fire(folder, spot(base, 0, 2))
		hammock(folder, spot(base, 13, 14, 0.5))
		kite(folder, spot(base, -14, -8), 13, CAPS[1])
		people(folder, base, dice, { { -3, 0 }, { 3, 4 }, { -15, -5 } })
		Models.Place(folder, "WorldNature", "Log", spot(base, -4, 6, 0.4), 0.6, { Name = "Log" })
		return
	end
	homes(folder, base, dice, stage)
	if stage == 1 then
		piece(folder, "Path", spot(base, 0, -12) * CFrame.new(0, 0.1, 0), Vector3.new(4, 0.3, 30), PATH)
		well(folder, spot(base, 0, 7))
		fire(folder, spot(base, -5, -4))
		hammock(folder, spot(base, 21, 14, 1.2))
		kite(folder, spot(base, -19, -12), 15, CAPS[3])
		lamp(folder, spot(base, -5, -24))
		lamp(folder, spot(base, 5, -24))
		people(folder, base, dice, { { -3, -2 }, { 4, 3 }, { -17, -9 }, { 10, 10 }, { -9, 12 } })
	elseif stage == 2 then
		square(folder, base, 26)
		well(folder, spot(base, 0, 6))
		bunting(folder, spot(base, -12, -8), spot(base, 12, -8))
		pinwheel(folder, spot(base, -27, -4), 12)
		kite(folder, spot(base, 27, -6), 18, CAPS[3])
		hammock(folder, spot(base, 0, 20, 0.2))
		for _, place in { { -6, -24 }, { 6, -24 }, { -13, 8 }, { 13, 8 } } do
			lamp(folder, spot(base, place[1], place[2]))
		end
		model(folder, "Stall", spot(base, -8, 14, 2.4), 1)
		people(
			folder,
			base,
			dice,
			{ { -4, 2 }, { 5, 4 }, { -6, 12 }, { 3, 12 }, { -25, -8 }, { 25, -10 }, { 8, -3 }, { -2, -20 } }
		)
	else
		square(folder, base, 30)
		tower(folder, spot(base, 0, 27))
		well(folder, spot(base, 0, 2))
		bunting(folder, spot(base, -13, -10), spot(base, 13, -10))
		pinwheel(folder, spot(base, -24, -18), 13)
		hammock(folder, spot(base, 10, 16, -0.5))
		for _, place in { { -6, -25 }, { 6, -25 }, { -14, 6 }, { 14, 6 } } do
			lamp(folder, spot(base, place[1], place[2]))
		end
		people(folder, base, dice, {
			{ -4, -2 },
			{ 5, 0 },
			{ -7, 8 },
			{ 6, 9 },
			{ -3, 17 },
			{ 3, 18 },
			{ -22, -14 },
			{ 22, -15 },
			{ 0, -19 },
			{ -1, 10 },
		})
	end
end

local Lines: { [number]: { string } } = {}
Lines[0] = {
	"Shh. Half of us are still asleep. The other half is in the hammock.",
	"You woke up too? Welcome to Little Yawn. Mind the tents.",
	"There is a drum up north, as big as a pond. Please jump on it.",
	"We would build houses, but first: five more minutes.",
}
Lines[1] = {
	"Houses! With nightcaps on, so they sleep well.",
	"The washing blows away by the eastern line. Could you sit there?",
	"Is that your foot? It is a very nice foot. Please keep it there.",
	"No wind for the pinwheels up north. Run a ring round them!",
}
Lines[2] = {
	"We have a square now. It is round. Nobody was awake to check.",
	"The miners' bell wants a beam. Logs lie just south of here.",
	"Market day! Today we sell yawns, two for one.",
	"Stand in the stone ring out east and be our clock, would you?",
	"When the kites go up, everything you do here counts double.",
}
Lines[3] = {
	"See the tower? Biggest nightcap in the world. We measured. Twice.",
	"The clock says half past golem. That is you. You are on time.",
	"Good morning! It is always morning in Little Yawn.",
	"The kite on the tower never comes down. Nobody dares to ask it.",
	"You did all this, you know. We only did the napping.",
}

return {
	Build = build,
	Lines = Lines,
}
