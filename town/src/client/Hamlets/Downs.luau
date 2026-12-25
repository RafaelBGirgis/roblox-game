--!strict
-- Hatsoff, the hamlet of the Windy Downs. The wind takes everybody's hat here, so the houses wear theirs nailed on:
-- round walls under a broad brim and a crown. Every hat that is caught again is hung up for its owner to find:
-- on a stick at the camp, on a hatstand in the square, and at last on the Great Hatstand that shows over the hills.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local WeatherConfig = require(ReplicatedStorage.Shared.Config.WeatherConfig)

type Dice = { Range: (from: number, to: number) -> number, Pick: <T>(list: { T }) -> T }

local rgb = Color3.fromRGB
local WIND = WeatherConfig.WindWay.Unit
local UP = Vector3.yAxis
local ACROSS = WIND:Cross(UP)

local WALLS = { rgb(250, 240, 214), rgb(244, 228, 196), rgb(252, 246, 230) }
local HATS = { rgb(226, 92, 80), rgb(74, 150, 206), rgb(250, 190, 66), rgb(150, 110, 200), rgb(86, 176, 122) }
local SKIN = { rgb(244, 206, 170), rgb(206, 156, 116), rgb(150, 104, 78) }
local CLOTHES = { rgb(92, 120, 190), rgb(200, 96, 110), rgb(104, 160, 110), rgb(232, 170, 80), rgb(240, 236, 224) }
local WOOD = rgb(150, 108, 72)
local DARK = rgb(96, 68, 50)
local STRAW = rgb(236, 206, 120)
local STONE = rgb(214, 208, 196)
local GLOW = rgb(255, 222, 140)

-- Houses in the order they are built: x, z from the middle (front is -Z), radius of the wall
local HOUSES: { { number } } = {
	{ -15, 4, 3.2 },
	{ 14, 7, 3.6 },
	{ -6, 19, 3 },
	{ 19, -8, 3 },
	{ -25, -8, 3.4 },
	{ 27, 10, 3 },
	{ -21, 17, 3.6 },
	{ 8, 22, 3.2 },
	{ -31, 5, 3 },
	{ 22, 24, 3.4 },
	{ 31, -4, 3.2 },
}
local HOMES = { 0, 4, 8, 11 } -- at stage 0, 1, 2, 3
local FOLK = { 5, 5, 7, 9 }

local function box(parent: Instance, frame: CFrame, size: Vector3, color: Color3, name: string?): Part
	local part = Instance.new("Part")
	part.Name = name or "Part"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Parent = parent
	return part
end

-- A cylinder with its foot at `frame` and its axis along the frame's Y.
local function disc(parent: Instance, frame: CFrame, radius: number, height: number, color: Color3, name: string?): Part
	local part = box(
		parent,
		frame * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Vector3.new(height, radius * 2, radius * 2),
		color,
		name
	)
	part.Shape = Enum.PartType.Cylinder
	return part
end

local function ball(parent: Instance, center: Vector3, radius: number, color: Color3, name: string?): Part
	local part = box(parent, CFrame.new(center), Vector3.one * radius * 2, color, name)
	part.Shape = Enum.PartType.Ball
	return part
end

local function beam(parent: Instance, from: Vector3, to: Vector3, thick: number, color: Color3): Part
	local length = (to - from).Magnitude
	return box(parent, CFrame.lookAt((from + to) / 2, to), Vector3.new(thick, thick, length), color)
end

local function glow(part: Part): Part
	part.Name = "Light"
	part.Material = Enum.Material.Neon
	return part
end

-- A frame standing at `foot`, leaning `lean` radians the way the wind blows.
local function leaning(foot: Vector3, lean: number): CFrame
	return CFrame.fromAxisAngle(ACROSS, -lean) + foot
end

-- A hat: broad brim and a crown, its brim lying on `frame`. Two parts.
local function hat(parent: Instance, frame: CFrame, radius: number, color: Color3, name: string?)
	disc(parent, frame, radius, radius * 0.16, color, name)
	disc(parent, frame * CFrame.new(0, radius * 0.16, 0), radius * 0.56, radius * 0.62, color, name)
end

-- A tiny person of two parts, or three with a hat that is still on.
local function person(parent: Instance, foot: Vector3, dice: Dice, hatted: boolean)
	local lean = leaning(foot, 0.22)
	disc(parent, lean, 0.42, 1, dice.Pick(CLOTHES))
	ball(parent, (lean * CFrame.new(0, 1.3, 0)).Position, 0.38, dice.Pick(SKIN))
	if hatted then
		disc(parent, lean * CFrame.new(0, 1.55, 0), 0.62, 0.14, dice.Pick(HATS))
	end
end

-- A house with its hat nailed on. Four parts, five with a lit window.
local function house(parent: Instance, foot: Vector3, radius: number, dice: Dice, door: Vector3, lit: boolean)
	local tall = radius * 1.5
	local color = dice.Pick(HATS)
	disc(parent, CFrame.new(foot - UP * 0.6), radius, tall + 0.6, dice.Pick(WALLS))
	-- The brim is cocked into the wind, as one holds a hat on
	local brim = leaning(foot + UP * tall, -0.12)
	disc(parent, brim, radius * 1.7, radius * 0.22, color)
	disc(parent, brim * CFrame.new(0, radius * 0.22, 0), radius * 0.92, radius * 0.9, color)
	local way = Vector3.new(door.X - foot.X, 0, door.Z - foot.Z).Unit
	box(
		parent,
		CFrame.lookAt(foot + way * (radius - 0.05) + UP * 0.9, foot + way * 20 + UP * 0.9),
		Vector3.new(1.1, 1.8, 0.3),
		DARK
	)
	if lit then
		local side = way:Cross(UP)
		local out = (way + side * 0.9).Unit
		glow(
			box(
				parent,
				CFrame.lookAt(foot + out * (radius - 0.1) + UP * tall * 0.62, foot + out * 20 + UP * tall * 0.62),
				Vector3.new(0.9, 0.9, 0.3),
				GLOW
			)
		)
	end
end

local function lamp(parent: Instance, foot: Vector3)
	disc(parent, CFrame.new(foot), 0.16, 2.6, DARK)
	glow(ball(parent, foot + UP * 2.9, 0.45, GLOW))
end

-- A kite on its string, flown from `foot`. Two parts; the kite bobs.
local function kite(parent: Instance, foot: Vector3, high: number, color: Color3)
	local at = foot + WIND * high * 0.7 + UP * high
	beam(parent, foot + UP * 1.2, at, 0.12, rgb(250, 250, 244))
	box(
		parent,
		CFrame.lookAt(at, at + WIND + UP * 0.6) * CFrame.Angles(0, 0, math.pi / 4),
		Vector3.new(2.6, 2.6, 0.2),
		color,
		"Bob"
	)
end

-- The name on two posts, a caught hat on one of them.
local function sign(parent: Instance, frame: CFrame, dice: Dice)
	local board = box(parent, frame * CFrame.new(0, 3.4, 0), Vector3.new(9, 2.6, 0.4), rgb(250, 240, 214))
	box(parent, frame * CFrame.new(-3.6, 1.2, 0.1), Vector3.new(0.5, 2.4, 0.5), WOOD)
	box(parent, frame * CFrame.new(3.6, 1.2, 0.1), Vector3.new(0.5, 2.4, 0.5), WOOD)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(360, 104)
	gui.LightInfluence = 1
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "Hatsoff"
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = DARK
	label.Parent = gui
	gui.Parent = board
	hat(parent, leaning((frame * CFrame.new(3.6, 4.7, 0)).Position, 0.5), 1.3, dice.Pick(HATS))
end

-- A stand of `levels` rings of pegs with a caught hat on each, `tall` studs high. 2 + 9 parts a level.
local function hatstand(parent: Instance, foot: Vector3, tall: number, levels: number, dice: Dice)
	local thick = tall * 0.034
	disc(parent, CFrame.new(foot), thick * 3.2, tall * 0.035, STONE)
	disc(parent, CFrame.new(foot), thick, tall, WOOD)
	for level = 1, levels do
		local high = tall * (0.3 + 0.62 * level / (levels + 0.6))
		local reach = tall * (0.3 - 0.045 * level)
		for peg = 1, 3 do
			local turn = (peg + level * 0.5) * math.pi * 2 / 3
			local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
			local tip = foot + out * reach + UP * (high + reach * 0.35)
			beam(parent, foot + UP * high, tip, thick * 0.6, WOOD)
			hat(parent, leaning(tip, dice.Range(0.2, 0.7)), tall * 0.075, dice.Pick(HATS))
		end
	end
end

local function build(stage: number, folder: Folder, base: CFrame, dice: Dice)
	local function at(x: number, z: number): Vector3
		local point = base * Vector3.new(x, 0, z)
		return Vector3.new(point.X, Land.HeightAt(point.X, point.Z), point.Z)
	end
	local middle = at(0, 2)
	local signAt = at(-10, -20)
	sign(folder, CFrame.lookAt(signAt, signAt + base.LookVector), dice)

	if stage <= 0 then
		-- The camp: three round tents weighed down with stones, a fire, and the first hat they caught back
		for index, spot in { { -9, 6 }, { 8, 8 }, { 0, 15 } } do
			local foot = at(spot[1], spot[2])
			ball(folder, foot - UP * 0.6, 3.5, WALLS[index])
			ball(folder, foot + UP * 2.9, 0.8, HATS[index])
			ball(folder, foot + ACROSS * 3.8, 0.7, STONE)
		end
		disc(folder, CFrame.new(middle), 1.5, 0.3, STONE)
		glow(ball(folder, middle + UP * 0.8, 0.7, rgb(255, 170, 70)))
		local stick = at(7, -4)
		disc(folder, leaning(stick, 0.15), 0.18, 4.4, WOOD)
		hat(folder, leaning(stick + UP * 4.3, 0.5), 1.2, HATS[1])
		hat(folder, CFrame.new(at(-16, -6) + UP * 3) * CFrame.Angles(0.5, 0, 0.6), 0.9, HATS[2], "Bob")
		person(folder, at(-14, -4), dice, false)
	else
		-- The square, and what the caught hats hang on
		local paved = if stage >= 2 then 11 else 5
		disc(folder, CFrame.new(middle - UP * 0.25), paved, 0.5, rgb(232, 222, 198))
		if stage >= 2 then
			disc(folder, CFrame.new(middle - UP * 0.3), paved + 1.2, 0.45, STONE)
		end
		if stage == 1 then
			disc(folder, leaning(middle, 0.12), 0.22, 6, WOOD)
			hat(folder, leaning(middle + UP * 5.9, 0.45), 1.5, HATS[1])
			hat(folder, leaning(middle + UP * 4, 0.6) * CFrame.new(0.9, 0, 0), 1.1, HATS[3])
		elseif stage == 2 then
			hatstand(folder, middle, 15, 1, dice)
		else
			-- The Great Hatstand: 62 studs of caught hats, a pinwheel on top and a light for hats that come home late
			hatstand(folder, middle, 56, 3, dice)
			local hub = middle + UP * 59
			local axle = CFrame.fromMatrix(hub - WIND * 2.2, -WIND, UP)
			box(folder, axle, Vector3.new(0.5, 17, 2.6), HATS[1], "Spin")
			box(folder, axle * CFrame.Angles(math.pi / 2, 0, 0), Vector3.new(0.5, 17, 2.6), HATS[3], "Spin")
			glow(ball(folder, hub, 1.9, GLOW))
			hat(folder, leaning(hub + UP * 1.5, 0.3), 3.4, HATS[2])
		end
	end

	for index = 1, HOMES[math.clamp(stage, 0, 3) + 1] do
		local spot = HOUSES[index]
		house(folder, at(spot[1], spot[2]), spot[3], dice, middle, stage >= 2 and index % 2 == 0)
	end

	if stage >= 1 then
		-- Wicker windbreaks on the side the wind comes from, straw piled up behind them
		local from = base:VectorToObjectSpace(-WIND)
		local turn = math.atan2(from.Z, from.X)
		for index = 1, if stage >= 2 then 3 else 2 do
			local angle = turn + (index - (if stage >= 2 then 2 else 1.5)) * 0.42
			local foot = at(math.cos(angle) * 37, math.sin(angle) * 37)
			box(folder, CFrame.lookAt(foot + UP * 1.1, middle + UP * 1.1), Vector3.new(13, 2.2, 0.5), STRAW)
		end
		kite(folder, at(-26, 24), 15, HATS[2])
	end
	if stage >= 2 then
		for _, spot in { { -9, -8 }, { 9, -8 }, { -11, 11 }, { 11, 12 } } do
			lamp(folder, at(spot[1], spot[2]))
		end
		-- A market stall that sells, of course, hats
		local stall = at(7, 9)
		box(folder, CFrame.lookAt(stall + UP * 1, middle + UP * 1), Vector3.new(4, 0.4, 2), WOOD)
		box(folder, leaning(stall + UP * 3, 0.2), Vector3.new(4.6, 0.3, 3), HATS[1])
		hat(folder, CFrame.new(stall + UP * 1.2), 0.7, HATS[4])
		kite(folder, at(30, 22), 22, HATS[1])
		hat(folder, CFrame.new(at(-12, -16) + UP * 5) * CFrame.Angles(0.6, 0, 0.5), 1, HATS[5], "Bob")
	end
	if stage >= 3 then
		-- The town hall wears the biggest hat of all
		local hall = at(-1, 31)
		disc(folder, CFrame.new(hall - UP * 0.6), 5.6, 7.6, WALLS[1])
		local brim = leaning(hall + UP * 7, -0.1)
		disc(folder, brim, 9.4, 1.1, HATS[4])
		disc(folder, brim * CFrame.new(0, 1.1, 0), 5.2, 5.4, HATS[4])
		disc(folder, brim * CFrame.new(0, 1.1, 0), 5.5, 1.3, HATS[3])
		glow(
			box(
				folder,
				CFrame.lookAt(hall + UP * 4.6, middle + UP * 4.6) * CFrame.new(0, 0, -5.5),
				Vector3.new(1.6, 1.6, 0.4),
				GLOW
			)
		)
		box(
			folder,
			CFrame.lookAt(hall + UP * 1.4, middle + UP * 1.4) * CFrame.new(0, 0, -5.5),
			Vector3.new(2, 2.8, 0.4),
			DARK
		)
		kite(folder, at(-32, -12), 30, HATS[3])
	end

	-- The people: most have lost their hat and look after it; one runs after his
	local folk = FOLK[math.clamp(stage, 0, 3) + 1]
	for index = 1, folk do
		local angle = index / folk * math.pi * 2 + dice.Range(-0.3, 0.3)
		local far = if stage >= 2 then dice.Range(5, 9.5) else dice.Range(4, 8)
		if index % 3 == 0 then
			far += 9
		end
		person(folder, at(math.cos(angle) * far, 2 + math.sin(angle) * far), dice, index % 4 == 1)
	end
end

local Hamlet = {
	Build = build,
	-- selene: allow(mixed_table)
	Lines = {
		[0] = {
			"Welcome to Hatsoff! Mind the wind. It never minded us.",
			"We had hats once. They all went that way.",
			"Do a good turn on these hills and more of us will settle.",
			"Hold on to your head, big one!",
		},
		{
			"Four roofs! We nailed hats on them so they stay.",
			"The haystacks keep blowing apart. You would make a fine wall.",
			"If you find a hat out on the hills, it is probably ours.",
			"A kite too big for us waits on a hilltop. Hint, hint.",
		},
		{
			"We caught three hats this week. They hang in the square.",
			"The shepherds on the west hill are much too warm.",
			"Sheep take you for a hill. Walk wide round them.",
			"Market day! Mostly hats. Some are even the right ones.",
		},
		{
			"See the Great Hatstand? Every lost hat comes home to it.",
			"You can see our hats from three hills away. So can the wind.",
			"When the Long Gust comes we all hold hands and lean.",
			"Hats off to you, big one. We mean that. Look around.",
		},
	},
}

return Hamlet
