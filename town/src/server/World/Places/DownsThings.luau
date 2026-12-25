--!strict
-- What stands on the Windy Downs, one thing at a time: grass and trees bent by the wind, windmills, sheep, kites.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local WeatherConfig = require(ReplicatedStorage.Shared.Config.WeatherConfig)

local rgb = Color3.fromRGB

local DownsThings = {}

-- Where the wind blows to, always
DownsThings.Wind = WeatherConfig.WindWay.Unit

-- Sails are a Model named "Sails" whose PrimaryPart looks along the axle: client/Life/Downs turns them round its Z,
-- each player's own copy. On the server they stand still.
local function sails(parent: Instance, hub: Part): Model
	local model = Instance.new("Model")
	model.Name = "Sails"
	hub.Name = "Hub"
	hub.Parent = model
	model.PrimaryPart = hub
	model.Parent = parent
	return model
end

local COLORS = {
	Grass = { rgb(232, 200, 92), rgb(220, 184, 78), rgb(240, 214, 118), rgb(206, 178, 84) },
	Bark = rgb(120, 92, 74),
	OldBark = rgb(134, 116, 112),
	Leaves = { rgb(150, 176, 74), rgb(172, 186, 78), rgb(128, 162, 78) },
	Wool = {
		rgb(250, 246, 234),
		rgb(240, 232, 216),
		rgb(255, 250, 240),
		rgb(246, 240, 226),
		rgb(252, 246, 234),
		rgb(112, 98, 96),
	},
	Face = rgb(74, 62, 66),
	Plaster = rgb(250, 240, 218),
	Stone = { rgb(178, 170, 156), rgb(194, 186, 168), rgb(162, 156, 148) },
	Wood = rgb(142, 98, 66),
	Cloth = rgb(255, 250, 236),
	Roofs = { rgb(206, 94, 74), rgb(86, 132, 158), rgb(196, 132, 62) },
	Glow = rgb(255, 214, 128),
	Kites = {
		rgb(236, 88, 82),
		rgb(72, 158, 214),
		rgb(255, 196, 64),
		rgb(122, 192, 96),
		rgb(168, 118, 214),
		rgb(255, 142, 172),
		rgb(255, 250, 240),
	},
	Hay = rgb(236, 196, 96),
	HayEnd = rgb(212, 164, 74),
}
DownsThings.Colors = COLORS

local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local SOLID_WOOD: Kit.Props = { Material = Enum.Material.Wood, Collide = true, Shadow = true }
local LEAF: Kit.Props = { Name = "Leaves", Material = Enum.Material.Grass, Shadow = true }
local FUZZ: Kit.Props = { Material = Enum.Material.Grass }
local BLADE: Kit.Props = { Name = "Grass", Material = Enum.Material.Grass, Shape = Enum.PartType.Wedge }
local LIT: Kit.Props = { Name = "Window", Material = Enum.Material.Neon }
local CLOTH: Kit.Props = { Material = Enum.Material.Fabric }

-- A round branch from one point to another.
function DownsThings.Limb(
	parent: Instance,
	from: Vector3,
	to: Vector3,
	radius: number,
	color: Color3,
	props: Kit.Props?
)
	local up = if math.abs((to - from).Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local part = Kit.Box(
		parent,
		CFrame.lookAt((from + to) / 2, to, up) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new((to - from).Magnitude + radius * 0.5, radius * 2, radius * 2),
		color,
		props
	)
	part.Shape = Enum.PartType.Cylinder
end
local limb = DownsThings.Limb

-- A frame that stands upright, with -Z where the wind blows to.
function DownsThings.Downwind(at: Vector3): CFrame
	return CFrame.lookAt(at, at + DownsThings.Wind)
end
local downwind = DownsThings.Downwind

-- A few long blades, all bent the same way.
function DownsThings.Tuft(parent: Instance, at: Vector3, height: number, blades: number, dice: Kit.Dice)
	for index = 1, blades do
		local tall = height * dice.Range(0.65, 1.1)
		local foot = downwind(at)
			* CFrame.new((index - (blades + 1) / 2) * height * 0.24, -0.5, dice.Range(-0.2, 0.2) * height)
		Kit.Box(
			parent,
			foot
				* CFrame.Angles(-dice.Range(0.3, 0.6), 0, 0)
				* CFrame.new(0, tall / 2, 0)
				* CFrame.Angles(0, math.pi + dice.Range(-0.35, 0.35), 0),
			Vector3.new(tall * 0.2, tall, tall * 0.42),
			dice.Pick(COLORS.Grass),
			BLADE
		)
	end
end

-- A row of long grass that follows the ground, `wide` across the wind.
function DownsThings.Swathe(
	parent: Instance,
	x: number,
	z: number,
	wide: number,
	height: number,
	blades: number,
	dice: Kit.Dice
)
	local wind = DownsThings.Wind
	for index = 1, blades do
		local across = ((index - 0.5) / blades - 0.5) * wide + dice.Range(-1, 1)
		-- Tallest in the middle, and bowed, as waves are
		local bow = math.cos(across / wide * 2.4)
		local along = bow * wide * 0.2 + dice.Range(-1.5, 1.5)
		local at = Field.At(x + wind.X * along - wind.Z * across, z + wind.Z * along + wind.X * across)
		local tall = height * (0.55 + 0.45 * bow) * dice.Range(0.85, 1.15)
		Kit.Box(
			parent,
			downwind(at - Vector3.new(0, 0.7, 0))
				* CFrame.Angles(-dice.Range(0.35, 0.62), 0, 0)
				* CFrame.new(0, tall / 2, 0)
				* CFrame.Angles(0, math.pi + dice.Range(-0.6, 0.6), 0),
			Vector3.new(tall * 0.13, tall, tall * 0.4),
			dice.Pick(COLORS.Grass),
			BLADE
		)
	end
end

-- A tree that has given in to the wind: the trunk leans, the crown streams away from it.
function DownsThings.BentTree(parent: Instance, at: Vector3, height: number, dice: Kit.Dice)
	local frame = downwind(at) * CFrame.Angles(0, dice.Range(-0.2, 0.2), 0)
	local function point(out: number, y: number, side: number?): Vector3
		return (frame * CFrame.new((side or 0) * height, y * height, -out * height)).Position
	end
	local thick = height * 0.055
	limb(parent, point(0, -0.05), point(0.07, 0.34), thick * 1.25, COLORS.Bark, WOOD)
	limb(parent, point(0.07, 0.33), point(0.3, 0.66), thick, COLORS.Bark, WOOD)
	limb(parent, point(0.3, 0.65), point(0.72, 0.8), thick * 0.65, COLORS.Bark, WOOD)
	limb(parent, point(0.14, 0.44), point(0.42, 0.52, 0.14), thick * 0.55, COLORS.Bark, WOOD)
	local color = dice.Pick(COLORS.Leaves)
	-- Every puff is a flat, tilted pad with a ball on it, smaller the farther the wind has pulled it
	local puffs = {
		{ 0.24, 0.78, 0.02, 0.2 },
		{ 0.5, 0.84, -0.06, 0.18 },
		{ 0.76, 0.82, 0.05, 0.13 },
		{ 0.46, 0.56, 0.17, 0.12 },
	}
	for index, puff in puffs do
		local radius = puff[4] * height * dice.Range(0.9, 1.1)
		local shade = Kit.Shade(color, (index % 2) * 0.1 - 0.04)
		Kit.Ball(parent, point(puff[1], puff[2], puff[3]), radius, shade, LEAF)
	end
	Kit.Disc(
		parent,
		frame * CFrame.new(0, height * 0.7, -height * 0.5) * CFrame.Angles(0.16, 0, 0),
		height * 0.27,
		height * 0.09,
		Kit.Shade(color, -0.12),
		LEAF
	)
end

function DownsThings.Bale(parent: Instance, x: number, z: number, radius: number, angle: number)
	local frame = Field.Frame(x, z, angle) * CFrame.new(0, radius * 0.92, 0)
	local long = radius * 1.7
	Kit.Box(parent, frame, Vector3.new(long, radius * 2, radius * 2), COLORS.Hay, {
		Name = "Hay",
		Material = Enum.Material.Grass,
		Shape = Enum.PartType.Cylinder,
	})
	Kit.Box(
		parent,
		frame,
		Vector3.new(long + 0.2, radius * 1.2, radius * 1.2),
		COLORS.HayEnd,
		{ Shape = Enum.PartType.Cylinder }
	)
end

-- About 4 studs long at size 1. Looks along the frame's -Z.
function DownsThings.Sheep(parent: Instance, frame: CFrame, size: number, dice: Kit.Dice)
	local wool = dice.Pick(COLORS.Wool)
	local eats = dice.Range(0, 1) < 0.5
	local function at(y: number, z: number): Vector3
		return (frame * CFrame.new(0, y * size, z * size)).Position
	end
	Kit.Box(parent, frame * CFrame.new(0, 0.55 * size, 0), Vector3.new(1.3, 1.3, 2.4) * size, COLORS.Face)
	Kit.Ball(parent, at(1.95, 0.75), 1.35 * size, wool, FUZZ)
	Kit.Ball(parent, at(2.05, -0.6), 1.25 * size, wool, FUZZ)
	Kit.Box(
		parent,
		frame
			* CFrame.new(0, (if eats then 1 else 2.7) * size, -2.05 * size)
			* CFrame.Angles(if eats then -0.8 else -0.25, 0, 0),
		Vector3.new(0.95, 1.05, 1.5) * size,
		COLORS.Face
	)
end

-- A mill of the tiny people; `height` is where the cap ends. `turn` is how far round the sails are.
function DownsThings.SmallMill(parent: Instance, at: Vector3, height: number, turn: number, dice: Kit.Dice)
	local frame = downwind(at - Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, math.pi, 0)
	local h = height
	Kit.Disc(parent, frame, h * 0.27, h * 0.22, COLORS.Stone[1], { Material = Enum.Material.Slate })
	Kit.Disc(parent, frame * CFrame.new(0, h * 0.22, 0), h * 0.22, h * 0.3, COLORS.Plaster)
	Kit.Disc(parent, frame * CFrame.new(0, h * 0.52, 0), h * 0.18, h * 0.28, COLORS.Plaster)
	local roof = dice.Pick(COLORS.Roofs)
	Kit.Ball(parent, (frame * CFrame.new(0, h * 0.81, 0)).Position, h * 0.19, roof)
	Kit.Box(parent, frame * CFrame.new(0, h * 0.13, -h * 0.26), Vector3.new(h * 0.12, h * 0.2, h * 0.04), COLORS.Wood)
	Kit.Box(
		parent,
		frame * CFrame.new(0, h * 0.42, -h * 0.215),
		Vector3.new(h * 0.08, h * 0.1, h * 0.03),
		COLORS.Glow,
		LIT
	)
	local hub = frame * CFrame.new(0, h * 0.8, -h * 0.25)
	local wheel = sails(
		parent,
		Kit.Box(parent, hub * CFrame.new(0, 0, h * 0.04), Vector3.new(h * 0.07, h * 0.07, h * 0.16), COLORS.Wood)
	)
	for index = 0, 3 do
		local arm = hub * CFrame.Angles(0, 0, turn + index * math.pi / 2)
		Kit.Box(wheel, arm * CFrame.new(0, h * 0.27, 0), Vector3.new(h * 0.03, h * 0.54, h * 0.03), COLORS.Wood)
		Kit.Box(wheel, arm * CFrame.new(h * 0.07, h * 0.33, 0), Vector3.new(h * 0.12, h * 0.4, h * 0.015), COLORS.Cloth)
	end
end

function DownsThings.House(parent: Instance, frame: CFrame, size: number, dice: Kit.Dice)
	local tall = size * dice.Range(0.75, 1)
	Kit.Box(parent, frame * CFrame.new(0, tall / 2 - 0.4, 0), Vector3.new(size * 1.2, tall + 0.8, size), COLORS.Plaster)
	local roof = Kit.Shade(dice.Pick(COLORS.Roofs), dice.Range(-0.1, 0.1))
	for _, side in { -1, 1 } do
		Kit.Box(
			parent,
			frame * CFrame.new(0, tall + size * 0.2, side * size * 0.3) * CFrame.Angles(side * 0.75, 0, 0),
			Vector3.new(size * 1.4, size * 0.12, size * 0.88),
			roof
		)
	end
	Kit.Box(
		parent,
		frame * CFrame.new(size * 0.2, tall * 0.42, -size * 0.51),
		Vector3.new(size * 0.28, size * 0.32, 0.12),
		COLORS.Glow,
		LIT
	)
end

function DownsThings.Flag(parent: Instance, at: Vector3, height: number, dice: Kit.Dice)
	Kit.Box(parent, CFrame.new(at + Vector3.new(0, height / 2, 0)), Vector3.new(0.5, height, 0.5), COLORS.Plaster, WOOD)
	local frame = downwind(at + Vector3.new(0, height * 0.86, 0))
	local color = dice.Pick(COLORS.Kites)
	local long = height * 0.24
	Kit.Box(
		parent,
		frame * CFrame.new(0, 0, -long * 0.5) * CFrame.Angles(0, 0.16, 0),
		Vector3.new(0.2, height * 0.26, long),
		color,
		CLOTH
	)
	Kit.Box(
		parent,
		frame * CFrame.new(0.2, 0.2, -long * 1.42) * CFrame.Angles(0.06, -0.22, 0),
		Vector3.new(0.2, height * 0.21, long * 0.95),
		Kit.Shade(color, 0.14),
		CLOTH
	)
end

function DownsThings.WindSock(parent: Instance, at: Vector3, height: number)
	Kit.Box(parent, CFrame.new(at + Vector3.new(0, height / 2, 0)), Vector3.new(0.6, height, 0.6), COLORS.Plaster, WOOD)
	local frame = downwind(at + Vector3.new(0, height * 0.97, 0))
	local long = height * 0.17
	for ring = 0, 3 do
		local part = Kit.Box(
			parent,
			frame
				* CFrame.new(0, -ring * ring * 0.12, -(ring + 0.5) * long)
				* CFrame.Angles(-ring * 0.05, math.pi / 2, 0),
			Vector3.new(long * 1.02, height * (0.17 - ring * 0.025), height * (0.17 - ring * 0.025)),
			if ring % 2 == 0 then rgb(240, 98, 72) else COLORS.Cloth,
			CLOTH
		)
		part.Shape = Enum.PartType.Cylinder
	end
end

-- `frame` is the middle of the kite, looking along -Z; ribbons stream with the wind.
function DownsThings.Kite(parent: Instance, frame: CFrame, size: number, pick: number)
	local colors = COLORS.Kites
	local color, other = colors[pick % #colors + 1], colors[(pick + 2) % #colors + 1]
	local flat = frame * CFrame.Angles(0, 0, math.pi / 4)
	Kit.Box(parent, flat, Vector3.new(size, size, 0.3), color, CLOTH)
	Kit.Box(
		parent,
		flat * CFrame.new(size * 0.25, size * 0.25, 0),
		Vector3.new(size * 0.5, size * 0.5, 0.5),
		other,
		CLOTH
	)
	Kit.Box(
		parent,
		flat * CFrame.new(-size * 0.25, -size * 0.25, 0),
		Vector3.new(size * 0.5, size * 0.5, 0.5),
		other,
		CLOTH
	)
	local from = (frame * CFrame.new(0, -size * 0.7, 0)).Position
	for bow = 1, 3 do
		local sway = if bow % 2 == 0 then 0.5 else -0.25
		local to = from + (DownsThings.Wind + Vector3.new(0, -0.35 - sway, 0)).Unit * size * 0.6
		Kit.Beam(parent, from, to, if bow == 3 then size * 0.13 else 0.4, if bow == 2 then other else color, CLOTH)
		from = to
	end
end

-- The Kite Tree: bare, old, 60 studs tall, and full of what the wind brought.
function DownsThings.KiteTree(folder: Instance, base: CFrame, dice: Kit.Dice)
	local at = base.Position
	local function point(x: number, y: number, z: number): Vector3
		return at + Vector3.new(x, y, z)
	end
	local bark = COLORS.OldBark
	Kit.Drum(folder, at - Vector3.new(0, 1.6, 0), 21, 2, rgb(186, 196, 92), FUZZ)
	-- Trunk in three bends, and roots
	limb(folder, point(2, -2, 1), point(1, 17, 0), 5.2, bark, SOLID_WOOD)
	limb(folder, point(1, 15.5, 0), point(-2.5, 30, -1.5), 4, bark, SOLID_WOOD)
	limb(folder, point(-2.5, 28.5, -1.5), point(-3, 44, -4), 2.8, bark, WOOD)
	for index = 1, 6 do
		local angle = index * 1.05 + dice.Range(-0.2, 0.2)
		local x, z = math.cos(angle), math.sin(angle)
		limb(folder, point(2 + x * 3, 5, 1 + z * 3), point(2 + x * 12, -0.6, 1 + z * 12), 1.7, bark, WOOD)
	end
	-- Limbs: from where on the trunk, elbow, end
	local limbs = {
		{ Vector3.new(-2, 24, -1), Vector3.new(-14, 32, -5), Vector3.new(-26, 41, -14) },
		{ Vector3.new(0, 22, 0), Vector3.new(12, 30, 6), Vector3.new(20, 43, 9) },
		{ Vector3.new(-2, 27, -1), Vector3.new(-5, 36, -13), Vector3.new(-13, 45, -24) },
		{ Vector3.new(-2, 28, -1), Vector3.new(-3, 38, 11), Vector3.new(-11, 50, 18) },
		{ Vector3.new(-3, 37, -3), Vector3.new(6, 46, -9), Vector3.new(11, 56, -14) },
		{ Vector3.new(-3, 42, -4), Vector3.new(-9, 51, -6), Vector3.new(-13, 61, -10) },
		{ Vector3.new(1, 16, 0), Vector3.new(9, 20, -9), Vector3.new(20, 28, -15) },
	}
	for index, way in limbs do
		local thick = if index <= 4 then 1.9 else 1.5
		limb(folder, at + way[1], at + way[2], thick, bark, WOOD)
		limb(folder, at + way[2], at + way[3], thick * 0.65, bark, WOOD)
		local side = Vector3.new(way[3].Z - way[2].Z, 5, way[2].X - way[3].X).Unit
		limb(folder, at + way[2]:Lerp(way[3], 0.3), at + way[2]:Lerp(way[3], 0.5) + side * 9, thick * 0.38, bark, WOOD)
		-- Two kites on every limb
		local turn = CFrame.Angles(dice.Range(-0.4, 0.2), index * 1.3, dice.Range(-0.5, 0.5))
		DownsThings.Kite(folder, CFrame.new(at + way[3] + Vector3.new(0, 1, 0)) * turn, dice.Range(6, 9), index)
		DownsThings.Kite(
			folder,
			CFrame.new(at + way[2]:Lerp(way[3], 0.45) + side * 9) * turn * CFrame.Angles(0, 1, 0.6),
			dice.Range(4, 6),
			index + 3
		)
	end
	-- The biggest one belonged to a giant. It still pulls.
	local top = at + Vector3.new(-3, 45, -4)
	DownsThings.Kite(folder, CFrame.lookAt(top + Vector3.new(-3, 22, -3), top + Vector3.new(90, 34, 30)), 17, 7)
	Kit.Beam(folder, top, top + Vector3.new(-3, 13, -3), 0.35, COLORS.Cloth)
	-- The surprised sheep, on the lowest limb
	DownsThings.Sheep(folder, CFrame.new(at + Vector3.new(14, 25.4, -11.6)) * CFrame.Angles(0, 2.6, 0), 1.3, dice)
	-- One that got no farther than the ground, a reel with its string, and a ladder that is far too short
	DownsThings.Kite(folder, CFrame.new(point(15, 3.4, 9)) * CFrame.Angles(-0.9, 0.6, 0.3), 7, 5)
	Kit.Disc(folder, CFrame.new(point(10, 0.2, -13)), 1.6, 0.4, COLORS.Wood)
	Kit.Disc(folder, CFrame.new(point(10, 0.6, -13)), 1, 1.4, COLORS.Kites[3])
	Kit.Disc(folder, CFrame.new(point(10, 2, -13)), 1.6, 0.4, COLORS.Wood)
	for _, side in { -0.7, 0.7 } do
		Kit.Beam(folder, point(9.4, 0, side + 1), point(6.4, 11, side + 0.6), 0.3, COLORS.Cloth)
	end
	for rung = 1, 5 do
		local share = rung / 6
		Kit.Box(folder, CFrame.new(point(9.4 - 3 * share, 11 * share, 0.9)), Vector3.new(0.3, 0.3, 1.5), COLORS.Cloth)
	end
end

-- The mill of a giant, about 140 studs to the tip of its sails. At most 60 parts: every player always has it.
function DownsThings.GiantMill(model: Instance, at: Vector3)
	local frame = downwind(at) * CFrame.Angles(0, math.pi + 0.25, 0)
	local solid: Kit.Props = { Collide = true, Shadow = true }
	local stone: Kit.Props = { Material = Enum.Material.Slate, Collide = true, Shadow = true }
	Kit.Disc(model, frame * CFrame.new(0, -9, 0), 25, 23, COLORS.Stone[1], stone)
	Kit.Disc(model, frame * CFrame.new(0, 14, 0), 23.5, 3, COLORS.Stone[2], stone)
	local radii = { 21, 18.8, 16.6, 14.6 }
	for index, radius in radii do
		Kit.Disc(
			model,
			frame * CFrame.new(0, 17 + (index - 1) * 17, 0),
			radius,
			17,
			if index % 2 == 1 then COLORS.Plaster else Kit.Shade(COLORS.Plaster, -0.05),
			solid
		)
	end
	-- Gallery with posts
	Kit.Disc(model, frame * CFrame.new(0, 33, 0), 26, 1.6, COLORS.Wood, SOLID_WOOD)
	for index = 0, 9 do
		local turn = frame * CFrame.Angles(0, index * math.pi / 5 + 0.3, 0)
		Kit.Box(model, turn * CFrame.new(0, 36.4, -25), Vector3.new(1, 5.4, 1), COLORS.Plaster)
	end
	-- Cap
	local roof = COLORS.Roofs[1]
	Kit.Disc(model, frame * CFrame.new(0, 85, 0), 17, 3, COLORS.Wood, SOLID_WOOD)
	Kit.Ball(model, (frame * CFrame.new(0, 87, 0)).Position, 15.6, roof, solid)
	Kit.Box(model, frame * CFrame.new(0, 91, -6), Vector3.new(15, 14, 20), roof, solid)
	Kit.Box(model, frame * CFrame.new(0, 98.5, -5), Vector3.new(6, 2.4, 25), Kit.Shade(roof, -0.15))
	-- Door for a golem, lit windows
	Kit.Box(model, frame * CFrame.new(0, 11, -24.4), Vector3.new(13, 24, 3), COLORS.Wood, WOOD)
	Kit.Box(model, frame * CFrame.new(0, 24, -24.2), Vector3.new(17, 3, 4), COLORS.Stone[3], stone)
	Kit.Ball(model, (frame * CFrame.new(4, 11, -26)).Position, 1, COLORS.Glow)
	for _, window in { { 0.9, 26, 21 }, { -0.8, 44, 18.8 }, { 0.5, 58, 16.6 }, { 2.4, 46, 18.8 }, { -2.3, 62, 16.6 } } do
		local turn = frame * CFrame.Angles(0, window[1], 0)
		Kit.Box(model, turn * CFrame.new(0, window[2], -window[3]), Vector3.new(5, 7, 1.2), COLORS.Glow, LIT)
	end
	-- Four sails. One has lost some of its cloth.
	local hub = frame * CFrame.new(0, 91, -21)
	Kit.Disc(model, hub * CFrame.new(0, 0, 8) * CFrame.Angles(-math.pi / 2, 0, 0), 2.6, 13, COLORS.Wood, WOOD)
	local nose = Kit.Box(model, hub * CFrame.new(0, 0, -4.5), Vector3.one * 6.8, roof, { Shape = Enum.PartType.Ball })
	model = sails(model, nose)
	for index = 0, 3 do
		local arm = hub * CFrame.Angles(0, 0, 0.42 + index * math.pi / 2)
		Kit.Box(model, arm * CFrame.new(0, 28, -2), Vector3.new(2, 56, 2), COLORS.Wood, SOLID_WOOD)
		Kit.Box(model, arm * CFrame.new(6.6, 45, -2), Vector3.new(11, 21, 0.6), COLORS.Cloth, { Shadow = true })
		if index ~= 2 then
			Kit.Box(model, arm * CFrame.new(6.6, 22, -2), Vector3.new(11, 21, 0.6), COLORS.Cloth, { Shadow = true })
		else
			Kit.Box(model, arm * CFrame.new(12, 22, -2), Vector3.new(0.8, 24, 0.8), COLORS.Wood)
		end
		for slat = 0, 2 do
			Kit.Box(model, arm * CFrame.new(6.4, 11.5 + slat * 22, -2.6), Vector3.new(13, 1, 1), COLORS.Wood)
		end
	end
end

return table.freeze(DownsThings)
