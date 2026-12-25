--!strict
-- Knothole, the hamlet of Elderwood: tiny people who live in and round stumps and hollow trunks. A camp in a fallen log,
-- then stump houses with toadstool roofs, a square on a slice of tree, and at last the Hollow Tower with its seed-wing
-- on top. Built anew for each stage, on this screen only (HamletController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HamletConfig = require(ReplicatedStorage.Shared.Config.HamletConfig)
local Land = require(ReplicatedStorage.Shared.World.Land)

type Dice = {
	Range: (from: number, to: number) -> number,
	Pick: <T>(list: { T }) -> T,
}

local rgb = Color3.fromRGB
local BARK = rgb(138, 92, 62)
local BARK_DARK = rgb(104, 68, 50)
local CUT = rgb(240, 208, 150)
local RING = rgb(222, 180, 122)
local DARK = rgb(58, 42, 40)
local MOSS = rgb(112, 160, 74)
local LEAF = rgb(108, 182, 78)
local GLOW = rgb(255, 214, 128)
local DOT = rgb(252, 244, 226)
local CAPS = { rgb(232, 96, 72), rgb(255, 176, 66), rgb(255, 142, 172), rgb(96, 190, 255) }
local CLOTHES = { rgb(240, 96, 84), rgb(96, 190, 255), rgb(255, 196, 76), rgb(150, 236, 140), rgb(255, 142, 172) }
local SKIN = { rgb(255, 214, 170), rgb(214, 160, 116), rgb(150, 104, 76) }
local WOOD = Enum.Material.Wood
local NEON = Enum.Material.Neon

local function box(parent: Instance, frame: CFrame, size: Vector3, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Parent = parent
	return part
end

-- An upright cylinder with its foot at `frame`.
local function drum(
	parent: Instance,
	frame: CFrame,
	radius: number,
	high: number,
	color: Color3,
	material: Enum.Material?
): Part
	local part = box(
		parent,
		frame * CFrame.new(0, high / 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Vector3.new(high, radius * 2, radius * 2),
		color,
		material
	)
	part.Shape = Enum.PartType.Cylinder
	return part
end

local function ball(parent: Instance, frame: CFrame, size: Vector3, color: Color3, material: Enum.Material?): Part
	local part = box(parent, frame, size, color, material)
	part.Shape = Enum.PartType.Ball
	return part
end

local function light(part: Part): Part
	part.Name = "Light"
	return part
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

-- One of the tiny people: coat, head, and a hat like a toadstool or an acorn cup.
local function person(parent: Instance, at: CFrame, dice: Dice)
	local coat = dice.Pick(CLOTHES)
	drum(parent, at, 0.75, 1.7, coat)
	ball(parent, at * CFrame.new(0, 2.25, 0), Vector3.one * 1.5, dice.Pick(SKIN))
	local hat = ball(parent, at * CFrame.new(0, 2.95, 0), Vector3.new(2.3, 1.1, 2.3), dice.Pick(CAPS))
	hat.Material = WOOD
end

-- A stump somebody lives in: door to the front, a lit window, a roof.
local function house(parent: Instance, at: CFrame, radius: number, high: number, roof: Color3, kind: number)
	drum(parent, at * CFrame.new(0, -1.5, 0), radius, high + 1.5, BARK, WOOD)
	box(parent, at * CFrame.new(0, 1.9, -radius + 0.1), Vector3.new(2.2, 3.8, 0.6), DARK, WOOD)
	light(
		box(parent, at * CFrame.new(radius * 0.55, high * 0.62, -radius * 0.8), Vector3.new(1.5, 1.5, 0.6), GLOW, NEON)
	)
	if kind == 1 then
		-- A toadstool cap with one pale dot
		ball(parent, at * CFrame.new(0, high + 0.4, 0), Vector3.new(radius * 3, radius * 1.5, radius * 3), roof)
		ball(
			parent,
			at * CFrame.new(radius * 0.5, high + radius * 0.66, -radius * 0.5),
			Vector3.one * radius * 0.6,
			DOT
		)
	elseif kind == 2 then
		-- Two leaves leaning together
		for _, side in { -1, 1 } do
			box(
				parent,
				at
					* CFrame.new(side * radius * 0.55, high + radius * 0.5, 0)
					* CFrame.Angles(0, 0, -side * math.rad(42)),
				Vector3.new(radius * 1.9, 0.7, radius * 2.7),
				if side == 1 then LEAF else MOSS
			)
		end
	else
		-- A cut top with its rings, and a chimney pot
		drum(parent, at * CFrame.new(0, high, 0), radius * 1.12, 0.6, CUT, WOOD)
		drum(parent, at * CFrame.new(0, high + 0.6, 0), radius * 0.6, 0.25, RING, WOOD)
		drum(parent, at * CFrame.new(-radius * 0.5, high, radius * 0.3), 0.7, 2.6, roof)
	end
end

-- A lamp on a twig.
local function lamp(parent: Instance, at: CFrame, high: number)
	box(parent, at * CFrame.new(0, high / 2, 0), Vector3.new(0.5, high, 0.5), BARK_DARK, WOOD)
	light(ball(parent, at * CFrame.new(0, high + 0.7, 0), Vector3.one * 1.7, GLOW, NEON))
end

local function sign(parent: Instance, at: CFrame)
	for _, side in { -1, 1 } do
		box(parent, at * CFrame.new(side * 3.6, 2.2, 0), Vector3.new(0.7, 4.4, 0.7), BARK_DARK, WOOD)
	end
	local board = box(parent, at * CFrame.new(0, 4.6, 0), Vector3.new(9.5, 3.2, 0.6), CUT, WOOD)
	board.Name = "Sign"
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.CanvasSize = Vector2.new(300, 100)
		gui.LightInfluence = 0.6
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Text = HamletConfig.Hamlets.Elderwood.Name
		text.TextScaled = true
		text.Font = Enum.Font.FredokaOne
		text.TextColor3 = BARK_DARK
		text.Parent = gui
		gui.Parent = board
	end
	-- A knothole in the board, of course
	local knot = ball(parent, at * CFrame.new(3.9, 5.6, 0), Vector3.new(0.9, 0.9, 0.8), DARK)
	knot.Name = "Knot"
end

local function fire(parent: Instance, at: CFrame)
	for turn = 0, 1 do
		box(
			parent,
			at * CFrame.Angles(0, turn * math.pi / 2 + 0.4, 0) * CFrame.new(0, 0.5, 0),
			Vector3.new(4, 0.9, 0.9),
			BARK_DARK,
			WOOD
		)
	end
	light(ball(parent, at * CFrame.new(0, 1.7, 0), Vector3.new(1.8, 2.6, 1.8), rgb(255, 170, 70), NEON))
end

-- The fallen hollow log they first slept in; later it is the store.
local function hollowLog(parent: Instance, at: CFrame, long: number, radius: number)
	local lying = at * CFrame.new(0, radius * 0.8, 0)
	local bark = box(parent, lying, Vector3.new(long, radius * 2, radius * 2), BARK, WOOD)
	bark.Shape = Enum.PartType.Cylinder
	local hole = box(parent, lying, Vector3.new(long + 0.4, radius * 1.5, radius * 1.5), DARK)
	hole.Shape = Enum.PartType.Cylinder
	ball(parent, lying * CFrame.new(long * 0.2, radius * 0.85, 0.6), Vector3.new(5, 2, 4), MOSS)
	light(ball(parent, lying * CFrame.new(-long / 2 - 0.2, 0, 0), Vector3.one * 1.3, GLOW, NEON))
end

local function woodpile(parent: Instance, at: CFrame)
	for index = 0, 2 do
		local lying = at * CFrame.new(0, if index == 2 then 2 else 0.8, if index == 2 then 0 else index * 1.7 - 0.85)
		local wood = box(parent, lying, Vector3.new(4.6, 1.6, 1.6), if index == 1 then BARK_DARK else BARK, WOOD)
		wood.Shape = Enum.PartType.Cylinder
	end
end

-- The square: a slice of a great tree, rings and all.
local function square(parent: Instance, at: CFrame)
	drum(parent, at * CFrame.new(0, -0.6, 0), 13, 1.1, BARK, WOOD)
	drum(parent, at * CFrame.new(0, -0.6, 0), 12, 1.25, CUT, WOOD)
	drum(parent, at * CFrame.new(0, -0.6, 0), 8, 1.35, RING, WOOD)
	drum(parent, at * CFrame.new(0, -0.6, 0), 4.4, 1.45, CUT, WOOD)
end

-- A stall under one big toadstool.
local function stall(parent: Instance, at: CFrame, color: Color3)
	drum(parent, at, 0.7, 4.6, DOT)
	ball(parent, at * CFrame.new(0, 4.9, 0), Vector3.new(7.5, 3.4, 7.5), color)
	box(parent, at * CFrame.new(0, 1.2, -2.6), Vector3.new(5, 0.5, 2), CUT, WOOD)
	for index = -1, 1 do
		ball(parent, at * CFrame.new(index * 1.5, 1.9, -2.6), Vector3.one * 1.1, CAPS[index + 2])
	end
end

-- A rope bridge from one roof to another, with lanterns that sway.
local function bridge(parent: Instance, from: Vector3, to: Vector3, lanterns: number)
	local middle = (from + to) / 2
	box(parent, CFrame.lookAt(middle, to), Vector3.new(1.6, 0.35, (to - from).Magnitude), CUT, WOOD)
	for index = 1, lanterns do
		local at = from:Lerp(to, index / (lanterns + 1)) - Vector3.new(0, 1.3, 0)
		local lantern = ball(parent, CFrame.new(at), Vector3.one * 1.3, GLOW, NEON)
		lantern.Name = "Bob"
	end
end

-- The Hollow Tower: three trunks on each other, lit windows winding up, a toadstool roof, and a seed-wing that turns.
local function tower(parent: Instance, at: CFrame)
	local levels = { { 9, 24 }, { 7.4, 20 }, { 5.8, 14 } }
	local foot = -2
	for index, level in levels do
		local radius, high = level[1], level[2]
		drum(parent, at * CFrame.new(0, foot, 0), radius, high, if index == 2 then BARK_DARK else BARK, WOOD)
		drum(parent, at * CFrame.new(0, foot + high - 0.5, 0), radius + 2.2, 0.8, CUT, WOOD) -- a walk all round
		for window = 1, 2 do
			local turn = index * 1.1 + window * 0.95 - 2.9
			local frame = at * CFrame.new(0, foot + high * (0.12 + window * 0.26), 0) * CFrame.Angles(0, turn, 0)
			light(box(parent, frame * CFrame.new(0, 0, -radius + 0.2), Vector3.new(2, 2.6, 0.8), GLOW, NEON))
		end
		foot += high
	end
	box(parent, at * CFrame.new(0, 2.6, -8.8), Vector3.new(4.4, 6, 0.8), DARK, WOOD)
	-- Roof and its dots
	ball(parent, at * CFrame.new(0, foot + 1.5, 0), Vector3.new(24, 13, 24), CAPS[1])
	for index = 1, 2 do
		local turn = index * math.pi * 0.8 + 2.2
		local frame = at * CFrame.new(0, foot + 1.5, 0) * CFrame.Angles(0, turn, 0) * CFrame.Angles(math.rad(48), 0, 0)
		ball(parent, frame * CFrame.new(0, 6.1, 0), Vector3.new(4.4, 1.6, 4.4), DOT)
	end
	light(ball(parent, at * CFrame.new(0, foot + 10, 0), Vector3.one * 4.6, GLOW, NEON))
	-- The seed-wing: a great winged seed they caught at Seedfall, turning on the front of the tower
	local hub = at * CFrame.new(0, foot - 6, -7.4) * CFrame.Angles(0, math.pi / 2, 0)
	box(parent, hub * CFrame.new(-0.9, 0, 0), Vector3.new(2.4, 1.2, 1.2), BARK_DARK, WOOD)
	for blade = 0, 1 do
		local wing = box(
			parent,
			hub * CFrame.Angles(blade * math.pi / 2, 0, 0),
			Vector3.new(0.5, 21, 3.2),
			if blade == 0 then rgb(255, 224, 130) else rgb(255, 244, 206)
		)
		wing.Name = "Spin"
	end
	ball(parent, hub, Vector3.one * 2.6, rgb(255, 176, 66)).Name = "Spin"
	-- A branch with a swing
	local branch = at * CFrame.new(11, 21, 2)
	box(parent, branch * CFrame.Angles(0, 0, math.rad(14)), Vector3.new(11, 2, 2), BARK, WOOD)
	ball(parent, branch * CFrame.new(6, 2.4, 0), Vector3.new(6.5, 4.6, 6.5), LEAF)
	ball(parent, branch * CFrame.new(4.4, -4.6, 0), Vector3.one * 1.6, GLOW, NEON).Name = "Bob"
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
		stall(folder, stand(base, 7, 5, -0.6), CAPS[2])
		-- The lantern tree in the middle of the square
		local middle = stand(base, 0, 0)
		box(folder, middle * CFrame.new(0, 4.5, 0), Vector3.new(0.9, 9, 0.9), BARK_DARK, WOOD)
		for index = 0, 2 do
			local arm = middle * CFrame.new(0, 8.4, 0) * CFrame.Angles(0, index * math.pi * 2 / 3, 0)
			light(ball(folder, arm * CFrame.new(0, 0, -2), Vector3.one * 1.9, GLOW, NEON))
		end
	else
		fire(folder, stand(base, 0, 0))
		ball(folder, stand(base, 3.6, -2.4) * CFrame.new(0, 0.4, 0), Vector3.new(2, 1.6, 2), BARK, WOOD)
	end
	hollowLog(folder, stand(base, -15, -15, 0.9), 15, 3.4)
	if stage == 0 then
		-- A leaf for a tent, a pack, a lantern on a twig
		local tent = stand(base, 11, 4, -0.5)
		for _, side in { -1, 1 } do
			box(
				folder,
				tent * CFrame.new(side * 1.5, 2, 0) * CFrame.Angles(0, 0, -side * math.rad(52)),
				Vector3.new(5.4, 0.5, 7),
				if side == 1 then LEAF else MOSS
			)
		end
		ball(folder, stand(base, -6, 3) * CFrame.new(0, 0.9, 0), Vector3.new(2.4, 2, 2), CLOTHES[3])
		lamp(folder, stand(base, 8, -9), 4)
	end
	if stage >= 1 then
		woodpile(folder, stand(base, 13, -9, 0.3))
		-- A patch of toadstools they grow for the pot
		for index = 1, 3 do
			local patch = stand(base, 9 + index * 2.6, -15 - (index % 2) * 2.4)
			ball(folder, patch * CFrame.new(0, 0.9, 0), Vector3.new(2.6, 1.8, 2.6), CAPS[index])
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
