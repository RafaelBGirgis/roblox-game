--!strict
-- Little Yawn, the hamlet of the Waking Meadow. Everybody here has only just got up: the houses are round and cream
-- and wear nightcaps with a pompom, and the people keep theirs on all day. From a camp with a hammock it grows to a
-- small town whose tower wears the biggest nightcap of all and flies a kite from its tip.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)

type Dice = { Range: (from: number, to: number) -> number, Pick: <T>(list: { T }) -> T }

local rgb = Color3.fromRGB
local CREAM = rgb(250, 240, 214)
local WOOD = rgb(150, 106, 72)
local STONE = rgb(200, 196, 188)
local WHITE = rgb(255, 255, 250)
local GLOW = rgb(255, 222, 140)
local PATH = rgb(236, 214, 170)
local CAPS = { rgb(238, 96, 96), rgb(90, 150, 232), rgb(255, 196, 72), rgb(120, 196, 130), rgb(190, 130, 226) }
local SKINS = { rgb(255, 214, 170), rgb(214, 160, 120), rgb(150, 104, 76), rgb(250, 226, 196) }
local UP = CFrame.Angles(0, 0, math.pi / 2) -- stands a cylinder on its end

local function piece(
	folder: Folder,
	name: string,
	frame: CFrame,
	size: Vector3,
	color: Color3,
	shape: Enum.PartType?,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = size.Magnitude > 6
	part.Material = material or Enum.Material.SmoothPlastic
	part.Shape = shape or Enum.PartType.Block
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Parent = folder
	return part
end

local function ball(folder: Folder, name: string, frame: CFrame, wide: number, color: Color3): Part
	return piece(folder, name, frame, Vector3.one * wide, color, Enum.PartType.Ball)
end

-- A cylinder on its end, its middle at frame
local function drum(folder: Folder, name: string, frame: CFrame, tall: number, wide: number, color: Color3): Part
	return piece(folder, name, frame * UP, Vector3.new(tall, wide, wide), color, Enum.PartType.Cylinder)
end

local function post(folder: Folder, name: string, foot: CFrame, tall: number, thick: number, color: Color3): Part
	return drum(folder, name, foot * CFrame.new(0, tall / 2, 0), tall, thick, color)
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

-- A nightcap: a round crown, a tip that hangs to one side and a white pompom. 3 parts.
local function nightcap(folder: Folder, top: CFrame, wide: number, color: Color3, side: number)
	ball(folder, "Cap", top, wide, color)
	ball(folder, "Cap", top * CFrame.new(side * wide * 0.36, wide * 0.42, 0), wide * 0.58, color)
	ball(folder, "Pompom", top * CFrame.new(side * wide * 0.72, wide * 0.36, 0), wide * 0.34, WHITE)
end

-- A round house in a nightcap, its door to -Z. 5 parts, 6 with a lit window.
local function house(folder: Folder, foot: CFrame, scale: number, cap: Color3, dice: Dice, window: boolean)
	local tall, wide = 4.2 * scale, 5 * scale
	drum(folder, "House", foot * CFrame.new(0, tall / 2, 0), tall, wide, CREAM)
	nightcap(folder, foot * CFrame.new(0, tall, 0), wide * 1.12, cap, if dice.Range(0, 1) < 0.5 then -1 else 1)
	piece(
		folder,
		"Door",
		foot * CFrame.new(0, 1.2 * scale, -wide / 2),
		Vector3.new(1.3 * scale, 2.4 * scale, 0.4),
		WOOD,
		nil,
		Enum.Material.Wood
	)
	if window then
		local turn = CFrame.Angles(0, dice.Pick({ -0.8, 0.8 }), 0)
		piece(
			folder,
			"Light",
			foot * turn * CFrame.new(0, 2.5 * scale, -wide / 2),
			Vector3.new(1.1 * scale, 1.1 * scale, 0.4),
			GLOW
		)
	end
end

-- One of the tiny people, always in a nightcap. 3 parts; hops when cheering.
local function person(folder: Folder, foot: CFrame, dice: Dice, cheering: boolean?)
	local name = if cheering then "Bob" else "Person"
	local cap = dice.Pick(CAPS)
	drum(folder, name, foot * CFrame.new(0, 0.6, 0), 1.2, 0.9, dice.Pick(CAPS):Lerp(WHITE, 0.45))
	ball(folder, name, foot * CFrame.new(0, 1.55, 0), 0.85, dice.Pick(SKINS))
	ball(folder, name, foot * CFrame.new(0.2, 2.05, 0), 0.62, cap)
end

local function people(folder: Folder, base: CFrame, dice: Dice, places: { { number } })
	for index, place in places do
		person(folder, spot(base, place[1], place[2], dice.Range(-3, 3)), dice, index % 3 == 0)
	end
end

local function lamp(folder: Folder, foot: CFrame)
	post(folder, "Post", foot, 4.6, 0.45, WOOD)
	ball(folder, "Light", foot * CFrame.new(0, 5, 0), 1.5, GLOW)
end

-- The name on a board: two posts and a plank that faces -Z.
local function sign(folder: Folder, foot: CFrame, wide: number, text: string)
	post(folder, "Post", foot * CFrame.new(-wide / 2, 0, 0), 5.4, 0.6, WOOD)
	post(folder, "Post", foot * CFrame.new(wide / 2, 0, 0), 5.4, 0.6, WOOD)
	local board = piece(folder, "Sign", foot * CFrame.new(0, 4.4, 0), Vector3.new(wide + 1.6, 2.6, 0.5), CREAM)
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

-- A fire of two logs with a flame that glows at night. 3 parts.
local function fire(folder: Folder, foot: CFrame)
	for turn = 0, 1 do
		piece(
			folder,
			"Log",
			foot * CFrame.Angles(0, turn * 1.6 + 0.4, 0) * CFrame.new(0, 0.35, 0),
			Vector3.new(2.6, 0.7, 0.7),
			WOOD,
			Enum.PartType.Cylinder,
			Enum.Material.Wood
		)
	end
	ball(folder, "Light", foot * CFrame.new(0, 1.3, 0), 1.5, rgb(255, 170, 70))
end

-- Somebody still asleep in a hammock between two posts. 5 parts.
local function hammock(folder: Folder, foot: CFrame, dice: Dice)
	post(folder, "Post", foot * CFrame.new(-3, 0, 0), 3.6, 0.5, WOOD)
	post(folder, "Post", foot * CFrame.new(3, 0, 0), 3.6, 0.5, WOOD)
	piece(folder, "Hammock", foot * CFrame.new(0, 1.9, 0), Vector3.new(5.6, 0.5, 1.8), dice.Pick(CAPS):Lerp(WHITE, 0.3))
	ball(folder, "Bob", foot * CFrame.new(1.9, 2.5, 0), 0.9, dice.Pick(SKINS))
	ball(folder, "Bob", foot * CFrame.new(2.4, 2.9, 0), 0.66, dice.Pick(CAPS))
end

-- A tent of two wedges. 2 parts.
local function tent(folder: Folder, foot: CFrame, color: Color3)
	for side = 0, 1 do
		local wedge = Instance.new("WedgePart")
		wedge.Name = "Tent"
		wedge.Anchored = true
		wedge.CanCollide = false
		wedge.CanQuery = false
		wedge.CanTouch = false
		wedge.Material = Enum.Material.SmoothPlastic
		wedge.Size = Vector3.new(5, 3.6, 2.6)
		wedge.CFrame = foot * CFrame.Angles(0, side * math.pi, 0) * CFrame.new(0, 1.8, 1.3)
		wedge.Color = color
		wedge.Parent = folder
	end
end

-- A small kite on a stick that bobs in the wind. 4 parts.
local function kite(folder: Folder, foot: CFrame, tall: number, wide: number, color: Color3)
	local top = foot * CFrame.new(0, tall, 0)
	local lean = top * CFrame.Angles(0.5, 0, 0)
	piece(
		folder,
		"Bob",
		foot * CFrame.new(0, tall / 2, 0),
		Vector3.new(wide * 0.05, tall - wide * 0.4, wide * 0.05),
		WHITE
	)
	piece(folder, "Bob", lean * CFrame.Angles(0, 0, math.pi / 4), Vector3.new(wide, wide, wide * 0.06), color)
	piece(
		folder,
		"Bob",
		lean * CFrame.new(0, 0, -wide * 0.05) * CFrame.Angles(0, 0, math.pi / 4),
		Vector3.new(wide * 0.5, wide * 0.5, wide * 0.06),
		WHITE
	)
	piece(
		folder,
		"Bob",
		lean * CFrame.new(wide * 0.2, -wide * 0.95, 0) * CFrame.Angles(0, 0, 0.5),
		Vector3.new(wide * 0.36, wide * 0.16, wide * 0.05),
		GLOW
	)
end

-- A pinwheel on a pole: two blades that turn about the axle. 3 parts.
local function pinwheel(folder: Folder, foot: CFrame, tall: number, color: Color3)
	post(folder, "Post", foot, tall, 0.6, WHITE)
	local hub = foot * CFrame.new(0, tall, -0.6) * CFrame.Angles(0, math.pi / 2, 0)
	piece(folder, "Spin", hub, Vector3.new(0.4, tall * 0.9, 1.3), color)
	piece(folder, "Spin", hub * CFrame.Angles(math.pi / 2, 0, 0), Vector3.new(0.4, tall * 0.9, 1.3), GLOW)
end

-- A line of little flags between two posts. 2 + count parts.
local function bunting(folder: Folder, from: CFrame, to: CFrame, count: number, dice: Dice)
	post(folder, "Post", from, 6.4, 0.45, WOOD)
	post(folder, "Post", to, 6.4, 0.45, WOOD)
	local a, b = from.Position + Vector3.new(0, 6.2, 0), to.Position + Vector3.new(0, 6.2, 0)
	for index = 1, count do
		local share = index / (count + 1)
		local sag = 1.6 * math.sin(share * math.pi)
		local at = a:Lerp(b, share) - Vector3.new(0, sag + 0.6, 0)
		piece(
			folder,
			"Flag",
			CFrame.lookAt(at, at + (b - a).Unit:Cross(Vector3.yAxis)),
			Vector3.new(1.1, 1.3, 0.2),
			dice.Pick(CAPS)
		)
	end
end

-- The well in the middle: a stone ring, water and a little roof in a nightcap. 6 parts.
local function well(folder: Folder, foot: CFrame)
	drum(folder, "Well", foot * CFrame.new(0, 0.9, 0), 1.8, 4.4, STONE)
	drum(folder, "Water", foot * CFrame.new(0, 1.82, 0), 0.1, 3.4, rgb(110, 190, 232))
	post(folder, "Post", foot * CFrame.new(0, 1.8, 1.9), 3, 0.4, WOOD)
	nightcap(folder, foot * CFrame.new(0, 5, 1.9), 2.6, CAPS[2], 1)
end

-- The pride of Little Yawn: a tower in the biggest nightcap anywhere, a clock that glows, and a kite from the tip.
local function tower(folder: Folder, foot: CFrame)
	drum(folder, "Tower", foot * CFrame.new(0, 3, 0), 6, 14, STONE)
	drum(folder, "Tower", foot * CFrame.new(0, 23, 0), 34, 10, CREAM)
	for _, high in { 13, 22 } do
		drum(folder, "Band", foot * CFrame.new(0, high, 0), 1.6, 10.5, CAPS[2])
	end
	drum(folder, "Tower", foot * CFrame.new(0, 40, 0), 1.2, 14, WOOD)
	piece(
		folder,
		"Light",
		foot * CFrame.new(0, 32, -5) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new(0.6, 7, 7),
		GLOW,
		Enum.PartType.Cylinder
	)
	piece(folder, "Hand", foot * CFrame.new(0, 33.2, -5.4), Vector3.new(0.5, 2.8, 0.2), WOOD)
	piece(folder, "Hand", foot * CFrame.new(0.9, 32, -5.4), Vector3.new(2, 0.5, 0.2), WOOD)
	piece(folder, "Door", foot * CFrame.new(0, 2.2, -7), Vector3.new(2.6, 4.4, 0.5), WOOD, nil, Enum.Material.Wood)
	for _, turn in { -1.2, 1.2 } do
		piece(
			folder,
			"Light",
			foot * CFrame.Angles(0, turn, 0) * CFrame.new(0, 17.5, -5),
			Vector3.new(1.8, 2.6, 0.5),
			GLOW
		)
	end
	-- The cap: red, so it shows from afar against grass and sky
	local top = foot * CFrame.new(0, 41, 0)
	ball(folder, "Cap", top, 13.5, CAPS[1])
	ball(folder, "Cap", top * CFrame.new(3.2, 6, 0), 9, CAPS[1])
	ball(folder, "Cap", top * CFrame.new(7.6, 9.4, 0), 5.8, CAPS[1])
	drum(folder, "Cap", top * CFrame.new(0, -1.6, 0), 2.4, 14.4, WHITE)
	ball(folder, "Pompom", top * CFrame.new(11.4, 7.4, 0), 4.6, WHITE)
	-- The kite, tied to the pompom
	local from = (top * CFrame.new(11.4, 9, 0)).Position
	local sail = top * CFrame.new(-7, 22, 5)
	piece(
		folder,
		"Bob",
		CFrame.lookAt(from:Lerp(sail.Position, 0.5), sail.Position),
		Vector3.new(0.3, 0.3, (sail.Position - from).Magnitude),
		WHITE
	)
	local lean = sail * CFrame.Angles(0.45, 0, 0)
	piece(folder, "Bob", lean * CFrame.Angles(0, 0, math.pi / 4), Vector3.new(8, 8, 0.5), CAPS[3])
	piece(
		folder,
		"Bob",
		lean * CFrame.new(0, 0, -0.3) * CFrame.Angles(0, 0, math.pi / 4),
		Vector3.new(4, 4, 0.5),
		CAPS[2]
	)
	for index = 1, 3 do
		piece(
			folder,
			"Bob",
			lean * CFrame.new(index % 2 * 1.6 - 0.8, -5.4 - index * 2.6, 0) * CFrame.Angles(0, 0, index * 0.9),
			Vector3.new(2.6, 1, 0.4),
			CAPS[1 + index % 3]
		)
	end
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
	drum(folder, "Square", spot(base, 0, 6) * CFrame.new(0, 0.12, 0), 0.3, wide, PATH)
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
		hammock(folder, spot(base, 13, 14, 0.5), dice)
		kite(folder, spot(base, -14, -8), 13, 4.4, CAPS[1])
		people(folder, base, dice, { { -3, 0 }, { 3, 4 }, { -15, -5 } })
		piece(folder, "Log", spot(base, -4, 6, 0.4) * CFrame.new(0, 0.5, 0), Vector3.new(4, 1, 1), WOOD)
		return
	end
	homes(folder, base, dice, stage)
	if stage == 1 then
		piece(folder, "Path", spot(base, 0, -12) * CFrame.new(0, 0.1, 0), Vector3.new(4, 0.3, 30), PATH)
		well(folder, spot(base, 0, 7))
		fire(folder, spot(base, -5, -4))
		hammock(folder, spot(base, 21, 14, 1.2), dice)
		kite(folder, spot(base, -19, -12), 15, 5, CAPS[3])
		lamp(folder, spot(base, -5, -24))
		lamp(folder, spot(base, 5, -24))
		people(folder, base, dice, { { -3, -2 }, { 4, 3 }, { -17, -9 }, { 10, 10 }, { -9, 12 } })
	elseif stage == 2 then
		square(folder, base, 26)
		well(folder, spot(base, 0, 6))
		bunting(folder, spot(base, -12, -8), spot(base, 12, -8), 7, dice)
		pinwheel(folder, spot(base, -27, -4), 12, CAPS[1])
		kite(folder, spot(base, 27, -6), 18, 5.6, CAPS[3])
		hammock(folder, spot(base, 0, 20, 0.2), dice)
		for _, place in { { -6, -24 }, { 6, -24 }, { -13, 8 }, { 13, 8 } } do
			lamp(folder, spot(base, place[1], place[2]))
		end
		-- A market stall with a striped roof
		local stall = spot(base, -8, 14, 2.4)
		piece(folder, "Stall", stall * CFrame.new(0, 1, 0), Vector3.new(4.4, 2, 2), WOOD, nil, Enum.Material.Wood)
		piece(
			folder,
			"Stall",
			stall * CFrame.new(0, 3.6, 0) * CFrame.Angles(0.25, 0, 0),
			Vector3.new(5, 0.4, 3),
			CAPS[1]
		)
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
		bunting(folder, spot(base, -13, -10), spot(base, 13, -10), 7, dice)
		pinwheel(folder, spot(base, -24, -18), 13, CAPS[1])
		hammock(folder, spot(base, 10, 16, -0.5), dice)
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
