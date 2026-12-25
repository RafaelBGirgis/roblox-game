--!strict
-- Hatsoff, the hamlet of the Windy Downs. The wind takes everybody's hat here, so the houses wear theirs nailed on:
-- round walls, and here and there a small mill, under a broad brim and a crown of thatch. Every hat that is caught again is hung up for its owner to find:
-- on a stick at the camp, on a hatstand in the square, and at last on the Great Hatstand that shows over the hills.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HamletKit = require(script.Parent.Parent.HamletKit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local WeatherConfig = require(ReplicatedStorage.Shared.Config.WeatherConfig)

type Dice = { Range: (from: number, to: number) -> number, Pick: <T>(list: { T }) -> T }

local SET = "WorldDownsFolk" -- art/world/downsfolk.py
local HOME = "WorldHomeFolk"

local rgb = Color3.fromRGB
local WIND = WeatherConfig.WindWay.Unit
local UP = Vector3.yAxis
local ACROSS = WIND:Cross(UP)

local WALLS = { rgb(255, 250, 236), rgb(255, 238, 214), rgb(255, 255, 250) }
local HATS = { rgb(238, 96, 84), rgb(84, 162, 222), rgb(255, 200, 76), rgb(170, 128, 224), rgb(104, 196, 136) }
local SKIN = { rgb(255, 214, 178), rgb(214, 164, 122), rgb(160, 112, 84) }
local CLOTHES = { rgb(112, 146, 226), rgb(230, 116, 128), rgb(124, 190, 130), rgb(250, 190, 96), rgb(250, 246, 234) }
local WOOD = rgb(176, 126, 80)
local BOARD = rgb(255, 246, 222)
local GLOW = rgb(255, 222, 140)

-- Houses in the order they are built: x, z from the middle (front is -Z), radius of the wall, 1 for a mill
local HOUSES: { { number } } = {
	{ -15, 4, 3.2 },
	{ 14, 7, 3.6 },
	{ -6, 19, 3, 1 },
	{ 19, -8, 3 },
	{ -25, -8, 3.4 },
	{ 27, 10, 3, 1 },
	{ -21, 17, 3.6 },
	{ 8, 22, 3.2 },
	{ -31, 5, 3, 1 },
	{ 22, 24, 3.4 },
	{ 31, -4, 3.2 },
}
local HOMES = { 0, 4, 8, 11 } -- at stage 0, 1, 2, 3
local FOLK = { 5, 5, 7, 9 }

local function model(
	parent: Instance,
	name: string,
	frame: CFrame,
	scale: (number | Vector3)?,
	tint: Color3?,
	as: string?
): BasePart
	return Models.Place(parent, SET, name, frame, scale, { Tint = tint, Name = as or name })
end

-- A frame standing at `foot`, leaning `lean` radians the way the wind blows.
local function leaning(foot: Vector3, lean: number): CFrame
	return CFrame.fromAxisAngle(ACROSS, -lean) + foot
end

-- Stands at `foot` and looks at `to`, upright.
local function facing(foot: Vector3, to: Vector3): CFrame
	return CFrame.lookAt(foot, Vector3.new(to.X, foot.Y, to.Z))
end

-- A caught hat, its brim lying on `frame`.
local function hat(parent: Instance, frame: CFrame, radius: number, color: Color3, name: string?)
	model(parent, "FeltHat", frame, radius, color, name)
end

-- One of the tiny people, leaning with the wind; a hat that is still on is of straw.
local function person(parent: Instance, foot: Vector3, dice: Dice, hatted: boolean)
	local frame = leaning(foot, 0.15) * CFrame.Angles(0, dice.Range(-3, 3), 0)
	local who = HamletKit.Folk(parent, frame, dice.Pick(CLOTHES), { Height = 2.5, Skin = dice.Pick(SKIN) })
	if hatted then
		local scale = 2.5 / 1.6
		model(who, "StrawHat", frame * CFrame.new(0, 1.25 * scale, 0), scale, nil, "Hat")
	end
end

-- A house or a mill with its thatched hat nailed on, a coloured ribbon round it. 3 parts, 1 more with a lit window or sails.
local function house(
	parent: Instance,
	foot: Vector3,
	radius: number,
	mill: boolean,
	dice: Dice,
	door: Vector3,
	lit: boolean
)
	local scale = radius / 3.2
	local frame = facing(foot, door)
	local high = if mill then scale else scale * 1.2
	model(
		parent,
		if mill then "MillHouse" else "HatHouse",
		frame,
		Vector3.new(scale, high, scale),
		dice.Pick(WALLS),
		"House"
	)
	-- The brim is cocked into the wind, as one holds a hat on
	local tall = (if mill then 8.6 else 4.8) * high
	local brim = leaning(foot + UP * tall, if mill then -0.05 else -0.12) * CFrame.Angles(0, dice.Range(-3, 3), 0)
	local wide = if mill then scale * 0.74 else scale
	model(parent, "HatRoof", brim, wide, nil, "Roof")
	model(parent, "HatBand", brim, wide, dice.Pick(HATS), "Band")
	if mill then
		-- The sails turn about their X, which looks out of the front
		local axle = frame * CFrame.new(0, 7 * scale, -4.6 * scale) * CFrame.Angles(0, math.pi / 2, 0)
		model(parent, "HatSails", axle, scale, nil, "Spin")
	elseif lit then
		local side = frame * CFrame.Angles(0, dice.Pick({ -0.8, 0.8 }), 0)
		Models.Place(
			parent,
			HOME,
			"YawnWindow",
			side * CFrame.new(0, 3 * high, -3.05 * scale),
			scale,
			{ Tint = GLOW, Name = "Light" }
		)
	end
end

-- A kite on its string, flown from `foot`: a string, and the sail with its tail, which bob.
local function kite(parent: Instance, foot: Vector3, high: number, color: Color3)
	local hand = foot + UP * 1.2
	local rise = high - 1.2
	model(parent, "KiteLine", CFrame.lookAt(hand, hand + WIND), Vector3.new(1, rise / 10, high * 0.07), nil, "String")
	local scale = 0.55 + high * 0.012
	local at = foot + WIND * high * 0.7 + UP * high
	local frame = CFrame.lookAt(at, at - WIND + UP * 0.6) * CFrame.Angles(0, 0, 0.15)
	local flying = Instance.new("Model")
	flying.Name = "Bob"
	flying.PrimaryPart = model(flying, "KiteSail", frame, scale, color, "Sail")
	model(flying, "KiteTail", frame * CFrame.new(0, -5.5 * scale, 0) * CFrame.Angles(0.4, 0, 0), scale, color, "Tail")
	flying.Parent = parent
end

-- The name on a board, a caught hat on its corner.
local function sign(parent: Instance, frame: CFrame, dice: Dice)
	HamletKit.Sign(parent, frame, "Hatsoff", BOARD, rgb(96, 68, 50), 8)
	hat(parent, leaning((frame * CFrame.new(3.4, 4.9, 0)).Position, 0.4), 1.4, dice.Pick(HATS))
end

-- The hatstand, `tall` studs high, with a caught hat on every arm of its lowest `levels` rings.
local function hatstand(parent: Instance, frame: CFrame, tall: number, levels: number, dice: Dice)
	local scale = tall / 56
	Models.Place(parent, SET, "GreatStand", frame, scale, { Name = "Hatstand", Shadow = true })
	for level = 1, levels do
		-- Where the arms end: as in tips() of art/world/downsfolk.py
		local high = tall * (0.3 + 0.62 * level / 3.6)
		local reach = tall * (0.3 - 0.045 * level)
		for peg = 1, 3 do
			local turn = (peg + level * 0.5) * math.pi * 2 / 3
			local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
			local tip = frame * (out * reach + UP * (high + reach * 0.35))
			hat(parent, leaning(tip, dice.Range(0.1, 0.45)), tall * 0.088, dice.Pick(HATS))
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
		-- The camp: three tents with a hat on the ridge, a fire, and the first hat they caught back
		for index, spot in { { -9, 6 }, { 8, 8 }, { 0, 15 } } do
			local foot = at(spot[1], spot[2])
			Models.Place(folder, HOME, "Tent", facing(foot, middle), 1.1, { Tint = HATS[index], Name = "Tent" })
			hat(folder, leaning(foot + UP * 3.9, 0.15), 1.1, HATS[index + 1])
		end
		Models.Place(folder, HOME, "Fire", CFrame.new(middle), 1.1, { Name = "Fire" })
		local stick = at(7, -4)
		Models.Place(folder, HOME, "Pole", leaning(stick, 0.15), Vector3.new(1.6, 0.54, 1.6), { Tint = WOOD })
		hat(folder, leaning(stick + UP * 4.2 + WIND * 0.6, 0.5), 1.3, HATS[1])
		hat(folder, CFrame.new(at(-16, -6) + UP * 3) * CFrame.Angles(0.5, 0, 0.6), 1.1, HATS[2], "Bob")
		person(folder, at(-14, -4), dice, false)
	else
		-- The square, and what the caught hats hang on
		local paved = if stage >= 2 then 12 else 5.5
		Models.Place(
			folder,
			"WorldDowns",
			"ThreshFloor",
			CFrame.new(middle),
			Vector3.new(paved / 23.2, 0.75, paved / 23.2),
			{ Name = "Square" }
		)
		if stage == 1 then
			Models.Place(folder, HOME, "Pole", leaning(middle, 0.12), Vector3.new(2, 0.75, 2), { Tint = WOOD })
			hat(folder, leaning(middle + UP * 5.8 + WIND * 0.7, 0.45), 1.6, HATS[1])
			hat(folder, leaning(middle + UP * 3.6, 0.6) * CFrame.new(0.9, 0, 0), 1.2, HATS[3])
		elseif stage == 2 then
			hatstand(folder, base.Rotation + middle, 15, 1, dice)
		else
			-- The Great Hatstand: 62 studs of caught hats, a pinwheel on top and a light for hats that come home late
			hatstand(folder, base.Rotation + middle, 56, 3, dice)
			local hub = middle + UP * 58
			model(folder, "HatSails", CFrame.fromMatrix(hub - WIND * 2.4, -WIND, UP), 1.8, nil, "Spin")
			Models.Place(folder, HOME, "LampHead", CFrame.new(hub), 4.4, { Tint = GLOW, Name = "Light" })
			hat(folder, leaning(hub + UP * 1.7, 0.3), 3.8, HATS[2])
		end
	end

	for index = 1, HOMES[math.clamp(stage, 0, 3) + 1] do
		local spot = HOUSES[index]
		house(folder, at(spot[1], spot[2]), spot[3], spot[4] == 1, dice, middle, stage >= 2 and index % 2 == 0)
	end

	if stage >= 1 then
		-- Wicker windbreaks on the side the wind comes from, straw piled up behind them
		local from = base:VectorToObjectSpace(-WIND)
		local turn = math.atan2(from.Z, from.X)
		for index = 1, if stage >= 2 then 3 else 2 do
			local angle = turn + (index - (if stage >= 2 then 2 else 1.5)) * 0.42
			local foot = at(math.cos(angle) * 37, math.sin(angle) * 37)
			model(folder, "Windbreak", facing(foot, foot * 2 - middle), 1)
		end
		kite(folder, at(-26, 24), 15, HATS[2])
	end
	if stage >= 2 then
		for _, spot in { { -9, -8 }, { 9, -8 }, { -11, 11 }, { 11, 12 } } do
			HamletKit.Lamp(folder, CFrame.new(at(spot[1], spot[2])), 4, GLOW, WOOD)
		end
		-- A market stall that sells, of course, hats
		local stall = facing(at(7, 9), middle)
		Models.Place(folder, HOME, "Stall", stall, 1, { Name = "Stall" })
		hat(folder, stall * CFrame.new(-1.2, 4.1, 0.2) * CFrame.Angles(-0.2, 0, 0), 1, HATS[4])
		kite(folder, at(30, 22), 22, HATS[1])
		hat(folder, CFrame.new(at(-12, -16) + UP * 5) * CFrame.Angles(0.6, 0, 0.5), 1.2, HATS[5], "Bob")
	end
	if stage >= 3 then
		-- The town hall wears the biggest hat of all
		local hall = facing(at(-1, 31), middle)
		model(folder, "HatHouse", hall, Vector3.new(1.75, 1.5, 1.75), WALLS[1], "Hall")
		model(folder, "MayorHat", leaning(hall.Position + UP * 7, -0.1), 0.95, nil, "Roof")
		Models.Place(folder, HOME, "YawnWindow", hall * CFrame.new(0, 5.8, -5.5), 1.2, { Tint = GLOW, Name = "Light" })
		kite(folder, at(-32, -12), 30, HATS[3])
	end

	-- The people: some have lost their hat and look after it; one runs after his
	local folk = FOLK[math.clamp(stage, 0, 3) + 1]
	for index = 1, folk do
		local angle = index / folk * math.pi * 2 + dice.Range(-0.3, 0.3)
		local far = if stage >= 3
			then dice.Range(7.5, 10.5) -- clear of the foot of the Great Hatstand
			elseif stage == 2 then dice.Range(5, 9.5)
			else dice.Range(4, 8)
		if index % 3 == 0 then
			far += 9
		end
		person(folder, at(math.cos(angle) * far, 2 + math.sin(angle) * far), dice, index % 3 ~= 0)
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
