--!strict
-- Cinderstep, the hamlet of the Red Steps: beehive homes like little kilns, each on its own stone step, around a tamed
-- steam vent with a lid. It grows from a charcoal camp to a town that builds the land a fifth step, with a fire on top.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HamletKit = require(script.Parent.Parent.HamletKit)
local Land = require(ReplicatedStorage.Shared.World.Land)

type Dice = HamletKit.Dice

local rgb = Color3.fromRGB
local ROCK, ROCK_LIGHT, ROCK_DARK = rgb(206, 116, 76), rgb(240, 178, 126), rgb(176, 88, 62)
local ADOBE, CREAM, HOLLOW = rgb(232, 150, 100), rgb(255, 236, 208), rgb(70, 38, 42)
local COAL, IRON, WOOD = rgb(58, 54, 64), rgb(92, 74, 82), rgb(140, 92, 60)
local EMBER, WARM, STEAM, STRAW = rgb(255, 112, 48), rgb(255, 190, 92), rgb(255, 250, 244), rgb(244, 214, 130)
local CLOTH = { rgb(66, 168, 170), rgb(248, 196, 84), rgb(236, 92, 84), rgb(250, 238, 216) }
local BANDS = { ROCK_DARK, ROCK_LIGHT, ROCK, ROCK_LIGHT, ROCK_DARK }

local STONE: HamletKit.Props = { Material = Enum.Material.Sandstone }
local NEON: HamletKit.Props = { Name = "Light", Material = Enum.Material.Neon }

-- Upright on the ground, `x` to the right and `z` behind the hamlet's middle, turned by `turn`.
local function on(base: CFrame, x: number, z: number, turn: number?): CFrame
	local at = base * Vector3.new(x, 0, z)
	local flat = (base - base.Position) * CFrame.Angles(0, turn or 0, 0)
	return CFrame.new(at.X, Land.HeightAt(at.X, at.Z), at.Z) * flat
end

-- Turned so that its front looks at the middle of the square.
local function facing(base: CFrame, x: number, z: number, square: number): CFrame
	return on(base, x, z, math.atan2(x, z - square))
end

-- A beehive home on its step: 6 or 7 parts, 9 with a second floor.
local function home(folder: Folder, frame: CFrame, wide: number, floors: number, cloth: Color3, dice: Dice)
	local high = wide * 0.55
	HamletKit.Drum(folder, frame * CFrame.new(0, 0.1, 0), 1.2, wide + 3, ROCK_LIGHT, STONE)
	local floor = frame * CFrame.new(0, 0.7, 0)
	HamletKit.House(folder, floor, Vector3.new(wide, high, wide), ADOBE, dice.Pick({ ROCK, ROCK_DARK }), {
		Round = true,
		Roof = "Dome",
		RoofHeight = wide * 0.36,
		Overhang = 0.25,
		Door = HOLLOW,
		Window = WARM,
		Material = Enum.Material.Sandstone,
	})
	-- An awning over the door, and a chimney that glows
	HamletKit.Box(
		folder,
		floor * CFrame.new(0, high * 0.9, -wide / 2 - 0.8) * CFrame.Angles(-0.5, 0, 0),
		Vector3.new(wide * 0.6, 0.2, 2),
		cloth
	)
	local top = floor * CFrame.new(0, high + wide * 0.36, 0)
	if floors > 1 then
		HamletKit.House(
			folder,
			top * CFrame.new(0, -0.5, 0),
			Vector3.new(wide * 0.6, high * 0.8, wide * 0.6),
			CREAM,
			ROCK_DARK,
			{
				Round = true,
				Roof = "Dome",
				RoofHeight = wide * 0.24,
				Overhang = 0.2,
				Window = WARM,
			}
		)
		top *= CFrame.new(0, high * 0.8 + wide * 0.24 - 0.5, 0)
	end
	HamletKit.Ball(folder, top * CFrame.new(0, 0.2, 0), 1.3, EMBER, NEON)
end

local function folk(folder: Folder, base: CFrame, x: number, z: number, square: number, dice: Dice, hop: boolean?)
	HamletKit.Folk(folder, facing(base, x, z, square), dice.Pick(CLOTH), {
		Height = dice.Range(1.5, 1.9),
		Hat = if dice.Range(0, 1) < 0.35 then STRAW else nil,
		Name = if hop then "Bob" else nil,
	})
end

local function coalHeap(folder: Folder, frame: CFrame, size: number)
	HamletKit.Ball(folder, frame * CFrame.new(0, size * 0.2, 0), size * 2, COAL)
	HamletKit.Ball(folder, frame * CFrame.new(size * 0.9, size * 0.1, size * 0.5), size * 1.3, rgb(92, 88, 104))
end

-- A camp fire or the pit of a charcoal clamp: stones, a glow and a puff that bobs.
local function fire(folder: Folder, frame: CFrame, size: number)
	HamletKit.Drum(folder, frame * CFrame.new(0, 0.2, 0), 0.6, size * 2, ROCK_DARK, STONE)
	HamletKit.Ball(folder, frame * CFrame.new(0, 0.7, 0), size * 1.1, EMBER, NEON)
	HamletKit.Ball(folder, frame * CFrame.new(0, size + 2.2, 0), size, STEAM, { Name = "Bob", Transparency = 0.3 })
end

-- A ridge tent of two leaning cloths and a pole.
local function tent(folder: Folder, frame: CFrame, cloth: Color3, other: Color3)
	for side, color in { [-1] = cloth, [1] = other } do
		HamletKit.Box(
			folder,
			frame * CFrame.new(side * 1.9, 2.35, 0) * CFrame.Angles(0, 0, side * 0.68),
			Vector3.new(0.3, 6.3, 7.5),
			color
		)
	end
	HamletKit.Box(folder, frame * CFrame.new(0, 2.7, -3.9), Vector3.new(0.4, 5.4, 0.4), WOOD)
end

-- The vent in the middle of the square, with the lid the smith made for it: it rattles, and lets a puff go.
local function vent(folder: Folder, frame: CFrame, lidded: boolean)
	HamletKit.Drum(folder, frame * CFrame.new(0, 0.5, 0), 1.6, 6, ROCK_LIGHT, STONE)
	HamletKit.Drum(folder, frame * CFrame.new(0, 0.7, 0), 1.4, 4, HOLLOW)
	if lidded then
		HamletKit.Drum(
			folder,
			frame * CFrame.new(0, 1.9, 0),
			0.5,
			4.6,
			IRON,
			{ Name = "Bob", Material = Enum.Material.Metal }
		)
		HamletKit.Ball(folder, frame * CFrame.new(0, 2.5, 0), 1, WARM, { Name = "Bob", Material = Enum.Material.Metal })
	end
	HamletKit.Ball(folder, frame * CFrame.new(0.4, 6, 0), 2.8, STEAM, { Name = "Bob", Transparency = 0.3 })
	HamletKit.Ball(folder, frame * CFrame.new(-0.6, 9.5, 0.4), 3.8, STEAM, { Name = "Bob", Transparency = 0.45 })
end

-- A market stall: counter, two posts' worth of awning, something to sell.
local function stall(folder: Folder, frame: CFrame, cloth: Color3)
	HamletKit.Box(
		folder,
		frame * CFrame.new(0, 0.7, 0),
		Vector3.new(4, 1.4, 1.8),
		WOOD,
		{ Material = Enum.Material.Wood }
	)
	HamletKit.Box(
		folder,
		frame * CFrame.new(0, 3.4, -0.3) * CFrame.Angles(-0.3, 0, 0),
		Vector3.new(4.8, 0.25, 3),
		cloth
	)
	HamletKit.Ball(folder, frame * CFrame.new(-0.9, 1.8, 0), 1, COAL)
	HamletKit.Ball(folder, frame * CFrame.new(0.9, 1.8, 0), 1, WARM)
end

-- The Fifth Step: banded tiers like the buttes around, `tiers` of five built so far. Returns its top.
local function fifthStep(folder: Folder, frame: CFrame, tiers: number): CFrame
	local top = frame * CFrame.new(0, -2, 0)
	for tier = 1, tiers do
		local wide, high = 32 - tier * 4.6, if tier == 1 then 13 else 11
		HamletKit.Drum(folder, top * CFrame.new(0, high / 2, 0), high, wide, BANDS[tier], STONE)
		HamletKit.Drum(folder, top * CFrame.new(0, high - 0.5, 0), 1.2, wide + 1.6, CREAM, STONE)
		-- A lit doorway in each tier, turned a little more every floor, with a ladder up to it
		local door = top * CFrame.Angles(0, (tier - 1) * 0.5, 0) * CFrame.new(0, high * 0.45, -wide / 2)
		HamletKit.Box(folder, door, Vector3.new(2, 3.6, 0.5), WARM, NEON)
		top *= CFrame.new(0, high, 0)
	end
	return top
end

local function camp(folder: Folder, base: CFrame, dice: Dice)
	-- The trodden floor of the camp, pale in the red land
	HamletKit.Drum(folder, on(base, 0, 2) * CFrame.new(0, 0.05, 0), 0.4, 38, ROCK_LIGHT, STONE)
	fire(folder, on(base, 0, 0), 2.2)
	coalHeap(folder, on(base, -15, 9), 1.6)
	HamletKit.Lamp(folder, on(base, 6, -16), 5, WARM)
	HamletKit.Lamp(folder, on(base, -6, -16), 5, WARM)
	tent(folder, on(base, -11, 5, 0.5), CLOTH[3], CLOTH[4])
	tent(folder, on(base, 10, 7, -0.6), CLOTH[1], CLOTH[4])
	tent(folder, on(base, 0, 15, 0), CLOTH[2], CLOTH[4])
	coalHeap(folder, on(base, 12, -5), 2.2)
	-- A hand cart, tipped on its nose
	local cart = on(base, -12, -6, 0.4)
	HamletKit.Box(folder, cart * CFrame.new(0, 1.1, 0) * CFrame.Angles(0.25, 0, 0), Vector3.new(2.6, 1.2, 4), WOOD)
	HamletKit.Drum(folder, cart * CFrame.new(1.5, 0.8, 0.6) * CFrame.Angles(0, 0, math.pi / 2), 0.4, 1.6, CREAM)
	HamletKit.Drum(folder, cart * CFrame.new(-1.5, 0.8, 0.6) * CFrame.Angles(0, 0, math.pi / 2), 0.4, 1.6, CREAM)
	HamletKit.Flag(folder, on(base, 5, -12), 9, CLOTH[3])
	for _, spot in { { -3, -3.5 }, { 3.2, -2.6 }, { 0.5, 4 }, { 10, -8 }, { 11.5, -7 }, { -9, -5 } } do
		folk(folder, base, spot[1], spot[2], 0, dice)
	end
end

-- Homes on a ring about the square: { angle from the back in degrees, studs out, width, floors }
local RINGS: { { { number } } } = {
	{ { 62, 19, 6.5, 1 }, { -62, 19, 6, 1 }, { 128, 20, 6, 1 }, { -125, 21, 6.5, 1 } },
	{
		{ 52, 26, 7, 1 },
		{ -52, 26, 6.5, 2 },
		{ 96, 25, 6.5, 1 },
		{ -96, 26, 7, 1 },
		{ 140, 25, 6, 1 },
		{ -138, 25, 6.5, 2 },
	},
	{
		{ 58, 29, 7, 2 },
		{ -58, 29, 7, 1 },
		{ 92, 27, 6.5, 1 },
		{ -92, 28, 7.5, 2 },
		{ 124, 27, 7, 1 },
		{ -124, 27, 6.5, 1 },
		{ 153, 29, 6, 1 },
		{ -153, 29, 6.5, 2 },
	},
}

local function homes(folder: Folder, base: CFrame, stage: number, square: number, dice: Dice)
	for index, spot in RINGS[stage] do
		local angle = math.rad(spot[1])
		local x, z = math.sin(angle) * spot[2], square + math.cos(angle) * spot[2]
		home(folder, facing(base, x, z, square), spot[3], spot[4], CLOTH[(index - 1) % 3 + 1], dice)
	end
end

local function people(folder: Folder, base: CFrame, count: number, square: number, reach: number, dice: Dice)
	-- In twos and threes, with space between: a ring of chatting groups around the square
	local group = 0
	local made = 0
	while made < count do
		local angle = group * 2.4 + dice.Range(-0.3, 0.3)
		local out = dice.Range(reach * 0.45, reach)
		local size = math.min(count - made, if group % 2 == 0 then 3 else 2)
		for member = 1, size do
			local turn = angle + member * 0.9
			local x = math.sin(angle) * out + math.sin(turn * 3) * 1.6
			local z = square + math.cos(angle) * out + math.cos(turn * 3) * 1.6
			folk(folder, base, x, z, square, dice, made % 5 == 4)
			made += 1
		end
		group += 1
	end
end

local function build(stage: number, folder: Folder, base: CFrame, dice: Dice)
	HamletKit.Sign(folder, on(base, -8, -33, 0.25), "Cinderstep", CREAM, rgb(120, 52, 40), 7 + stage)
	if stage <= 0 then
		camp(folder, base, dice)
		return
	end
	local square = if stage >= 3 then -8 else -2
	homes(folder, base, stage, square, dice)
	if stage == 1 then
		fire(folder, on(base, 0, square), 2.2)
		coalHeap(folder, on(base, 5, square + 7), 2)
		tent(folder, on(base, 0, 17, 0), CLOTH[2], CLOTH[4])
		HamletKit.Lamp(folder, on(base, 6, -22), 5, WARM)
		HamletKit.Lamp(folder, on(base, -6, -22), 5, WARM)
		HamletKit.Flag(folder, on(base, 3, -12), 10, CLOTH[3])
		people(folder, base, 6, square, 11, dice)
		return
	end
	-- The square: pale paving with a darker rim, the vent with its lid in the middle
	local middle = on(base, 0, square)
	HamletKit.Drum(folder, middle * CFrame.new(0, 0.05, 0), 0.5, 34, ROCK_DARK, STONE)
	HamletKit.Drum(folder, middle * CFrame.new(0, 0.15, 0), 0.5, 30, CREAM, STONE)
	vent(folder, middle, true)
	stall(folder, facing(base, -10, square - 9, square), CLOTH[1])
	stall(folder, facing(base, 10.5, square - 8, square), CLOTH[2])
	for lamp = 1, 4 do
		local angle = lamp * math.pi / 2 + 0.5
		HamletKit.Lamp(folder, on(base, math.sin(angle) * 15.5, square + math.cos(angle) * 15.5), 5.5, WARM)
	end
	coalHeap(folder, on(base, 17, -27), 2.4)

	local back = on(base, 0, if stage >= 3 then 22 else 23)
	if stage == 2 then
		-- The first tier of the Fifth Step, with a scaffold, a crane and the next stone on its rope
		local top = fifthStep(folder, back, 1)
		for _, side in { -1, 1 } do
			HamletKit.Box(folder, top * CFrame.new(side * 9, 5, -6), Vector3.new(0.5, 10, 0.5), WOOD)
		end
		HamletKit.Box(folder, top * CFrame.new(0, 9, -6), Vector3.new(19, 0.5, 0.5), WOOD)
		local mast = top * CFrame.new(4, 0, 4)
		HamletKit.Box(folder, mast * CFrame.new(0, 8, 0), Vector3.new(0.7, 16, 0.7), WOOD)
		HamletKit.Box(folder, mast * CFrame.new(-4, 15, 0) * CFrame.Angles(0, 0, 0.25), Vector3.new(13, 0.6, 0.6), WOOD)
		HamletKit.Box(folder, mast * CFrame.new(-9.5, 10, 0), Vector3.new(0.15, 7.5, 0.15), CREAM)
		HamletKit.Box(folder, mast * CFrame.new(-9.5, 5.2, 0), Vector3.new(3.4, 2.4, 3.4), ROCK_LIGHT, { Name = "Bob" })
		HamletKit.Flag(folder, top * CFrame.new(-8, 0, 5), 9, CLOTH[3])
		people(folder, base, 9, square, 12, dice)
		return
	end

	-- The Fifth Step, done: fire in an iron bowl on top, a wind wheel, banners down its front
	local top = fifthStep(folder, back, 5)
	HamletKit.Drum(folder, top * CFrame.new(0, 1.6, 0), 3.2, 1.6, IRON)
	HamletKit.Drum(folder, top * CFrame.new(0, 3.6, 0), 1.4, 7, IRON, { Material = Enum.Material.Metal })
	HamletKit.Ball(folder, top * CFrame.new(0, 5.2, 0), 5.4, EMBER, NEON)
	local flame =
		HamletKit.Ball(folder, top * CFrame.new(0.6, 8.2, 0), 3, WARM, { Name = "Bob", Material = Enum.Material.Neon })
	local beacon = Instance.new("PointLight")
	beacon.Color, beacon.Range, beacon.Brightness, beacon.Shadows = WARM, 60, 1.6, false
	beacon.Parent = flame
	-- The wheel on the third tier: its axle (the parts' X) points to the front
	local hub = back * CFrame.new(0, 31, -10.2) * CFrame.Angles(0, math.pi / 2, 0)
	for blade = 0, 1 do
		HamletKit.Box(
			folder,
			hub * CFrame.Angles(blade * math.pi / 2, 0, 0),
			Vector3.new(0.4, 15, 2.4),
			CLOTH[blade * 2 + 1],
			{ Name = "Spin" }
		)
	end
	HamletKit.Ball(folder, hub * CFrame.new(0.4, 0, 0), 2.4, WARM, { Material = Enum.Material.Metal })
	for side = -1, 1, 2 do
		HamletKit.Box(folder, back * CFrame.new(side * 7, 16.5, -10.6), Vector3.new(2.6, 11, 0.3), CLOTH[side + 2])
	end
	HamletKit.Flag(folder, on(base, 14, -24), 9, CLOTH[3])
	HamletKit.Flag(folder, on(base, -14, -24), 9, CLOTH[1])
	people(folder, base, 11, square, 12.5, dice)
end

local Lines: { [number]: { string } } = {
	{
		"Our homes look like kilns so the kilns feel at home.",
		"There is a lump of coal east of here we call Gerald. He is big.",
		"Nice knees! The rakers still talk about your knees.",
		"Four steps, the land has. We counted. Twice.",
	},
	{
		"See the lid on our vent? The smith got the idea from you.",
		"We are building a fifth step. Do not tell the other four.",
		"Race the flags from the beach yet? The gong is worth it.",
		"At Steam Hour the whole land plays a tune. We clap.",
		"Somebody baked a loaf out west, big as a barn. Go and look.",
	},
	{
		"Five steps now! The top one is ours. Wave at the fire.",
		"We light the bowl each night, so that you find your way home.",
		"Say something nice to the Echo Arch. It asked about you.",
		"All this from one camp fire. And one large friend.",
		"Careful, the wheel is new. So is everything. So are we.",
	},
}

Lines[0] = {
	"Mind the tents! We only just got the pegs into this rock.",
	"Hot here. Is it you? No. It is the ground.",
	"The vents out west never shut up. A heavy foot might help.",
	"Our rakers at the gorge need shade. You look like shade.",
}

return { Build = build, Lines = Lines }
