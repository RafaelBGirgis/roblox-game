--!strict
-- Cinderstep, the hamlet of the Red Steps: beehive homes like little kilns, each on its own stone step, around a tamed
-- steam vent with a lid. It grows from a charcoal camp to a town that builds the land a fifth step, with a fire on top.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HamletKit = require(script.Parent.Parent.HamletKit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

type Dice = HamletKit.Dice

local OWN, SHARED, REGION = "WorldRedStepsFolk", "WorldHomeFolk", "WorldRedSteps"

local rgb = Color3.fromRGB
local CREAM, WARM = rgb(255, 236, 208), rgb(255, 214, 130)
local STEAM = rgb(255, 250, 244)
local CLOTH = { rgb(66, 190, 188), rgb(255, 204, 84), rgb(244, 100, 88), rgb(255, 244, 222) }
local WALLS = { rgb(255, 255, 255), rgb(255, 238, 214), rgb(255, 224, 214) } -- tints of the clay
local SKINS = { rgb(240, 190, 146), rgb(206, 148, 108), rgb(160, 108, 78) }

local function model(
	folder: Folder,
	set: string,
	name: string,
	frame: CFrame,
	scale: (number | Vector3)?,
	tint: Color3?,
	as: string?
): BasePart
	return Models.Place(folder, set, name, frame, scale, { Tint = tint, Name = as or name, Shadow = false })
end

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

-- A clay home on its step, its chimney glowing: the house, its painted door with the awning, a window lit at night
local function home(folder: Folder, frame: CFrame, wide: number, floors: number, cloth: Color3, dice: Dice)
	local scale = wide / 6.6
	model(folder, OWN, if floors > 1 then "ClayTall" else "ClayHouse", frame, scale, dice.Pick(WALLS), "House")
	model(folder, OWN, "ClayTrim", frame, scale, cloth, "Door")
	local side = CFrame.Angles(0, dice.Pick({ -1, 1 }) * 0.95, 0)
	model(folder, SHARED, "YawnWindow", frame * side * CFrame.new(0, 2.6 * scale, -3.3 * scale), scale, WARM, "Light")
end

local function folk(folder: Folder, base: CFrame, x: number, z: number, square: number, dice: Dice, hop: boolean?)
	local height = dice.Range(1.5, 1.9)
	local frame = facing(base, x, z, square)
	local who = HamletKit.Folk(folder, frame, dice.Pick(CLOTH), {
		Height = height,
		Skin = dice.Pick(SKINS),
		Name = if hop then "Bob" else nil,
	})
	-- Out of the sun: a straw hat for most, a scarf for the others
	local scale = height / 1.6
	local straw = dice.Range(0, 1) < 0.65
	Models.Place(who, OWN, if straw then "SunHat" else "HeadScarf", frame * CFrame.new(0, 1.25 * scale, 0), scale, {
		Tint = if straw then nil else dice.Pick(CLOTH),
		Name = "Hat",
	})
end

local function coalHeap(folder: Folder, frame: CFrame, size: number)
	model(folder, REGION, "Charcoal", frame, size / 5, nil, "Coal")
end

local function puff(folder: Folder, frame: CFrame, size: number, clear: number)
	Models.Place(folder, REGION, "Puff", frame, size / 4, { Tint = STEAM, Name = "Bob", Transparency = clear })
end

-- A camp fire or the pit of a charcoal clamp: stones, a glow and a puff that bobs.
local function fire(folder: Folder, frame: CFrame, size: number)
	model(folder, SHARED, "Fire", frame, size / 1.8)
	puff(folder, frame * CFrame.new(0, size + 2.8, 0), size, 0.3)
end

local function tent(folder: Folder, frame: CFrame, cloth: Color3)
	model(folder, SHARED, "Tent", frame, 1.3, cloth)
end

-- The vent in the middle of the square, with the lid the smith made for it: it rattles, and lets a puff go.
local function vent(folder: Folder, frame: CFrame)
	model(folder, REGION, "Vent", frame, 0.62)
	model(folder, REGION, "Lid", frame * CFrame.new(0, 1.9, 0), 0.25, nil, "Bob")
	puff(folder, frame * CFrame.new(0.4, 6, 0), 2.8, 0.3)
	puff(folder, frame * CFrame.new(-0.6, 9.5, 0.4), 3.8, 0.45)
end

local function stall(folder: Folder, frame: CFrame)
	model(folder, SHARED, "Stall", frame, 1)
end

local function camp(folder: Folder, base: CFrame, dice: Dice)
	-- The trodden floor of the camp, pale in the red land
	model(folder, OWN, "Square", on(base, 0, 2), Vector3.new(1.1, 1, 1.1))
	fire(folder, on(base, 0, 0), 2.2)
	coalHeap(folder, on(base, -15, 9), 1.6)
	HamletKit.Lamp(folder, on(base, 6, -16), 5, WARM)
	HamletKit.Lamp(folder, on(base, -6, -16), 5, WARM)
	tent(folder, on(base, -11, 5, 0.5), CLOTH[3])
	tent(folder, on(base, 10, 7, -0.6), CLOTH[1])
	tent(folder, on(base, 0, 15, 0), CLOTH[2])
	coalHeap(folder, on(base, 12, -5), 2.2)
	-- A hand cart full of stones
	model(folder, SHARED, "OreCart", on(base, -12, -6, 0.4) * CFrame.Angles(0.1, 0, 0), 0.8, nil, "Cart")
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
		tent(folder, on(base, 0, 17, 0), CLOTH[2])
		HamletKit.Lamp(folder, on(base, 6, -22), 5, WARM)
		HamletKit.Lamp(folder, on(base, -6, -22), 5, WARM)
		HamletKit.Flag(folder, on(base, 3, -12), 10, CLOTH[3])
		people(folder, base, 6, square, 11, dice)
		return
	end
	-- The square with a sun laid into it, the vent with its lid in the middle
	local middle = on(base, 0, square)
	model(folder, OWN, "Square", middle, 1)
	vent(folder, middle)
	stall(folder, facing(base, -10, square - 9, square))
	stall(folder, facing(base, 10.5, square - 8, square))
	for lamp = 1, 4 do
		local angle = lamp * math.pi / 2 + 0.5
		HamletKit.Lamp(folder, on(base, math.sin(angle) * 15.5, square + math.cos(angle) * 15.5), 5.5, WARM)
	end
	coalHeap(folder, on(base, 17, -27), 2.4)

	local back = on(base, 0, if stage >= 3 then 22 else 23)
	if stage == 2 then
		-- The first turn of the Fifth Step, with a scaffold, a crane and the next stone on its rope
		model(folder, OWN, "StepBegun", back, 1, nil, "Tower")
		model(
			folder,
			"WorldNature",
			"Rock",
			back * CFrame.new(-9.5, 17.6, 3),
			2.6 / Models.Data("WorldNature", "Rock").Size.X,
			rgb(255, 206, 160),
			"Bob"
		)
		HamletKit.Flag(folder, back * CFrame.new(-3, 12.6, 3), 9, CLOTH[3])
		model(folder, REGION, "Pots", on(base, -15, -27, 0.6), 0.5)
		people(folder, base, 9, square, 12, dice)
		return
	end

	-- The Fifth Step, done: one clay tower with a path that winds up it, fire in a bowl on top, a wind wheel
	Models.Place(folder, OWN, "FifthStep", back, 1, { Name = "Tower", Shadow = true })
	local flame = model(folder, REGION, "Embers", back * CFrame.new(0.8, 55.6, 0), 1.6, nil, "Bob")
	local beacon = Instance.new("PointLight")
	beacon.Color, beacon.Range, beacon.Brightness, beacon.Shadows = WARM, 60, 1.6, false
	beacon.Parent = flame
	-- The wheel turns about its X, which points to the front
	local hub = back * CFrame.new(1.4, 33, -9.4) * CFrame.Angles(0, math.pi / 2, 0)
	model(folder, SHARED, "PinHead", hub, 1.3, nil, "Spin")
	model(folder, REGION, "Pots", on(base, -15, -29, 0.6), 0.5)
	model(folder, REGION, "Cactus", on(base, 33, -20, 0.4), 0.35)
	model(folder, REGION, "Cactus", on(base, -34, -24, -0.5), 0.28)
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
