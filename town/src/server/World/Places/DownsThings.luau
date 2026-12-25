--!strict
-- What stands on the Windy Downs, one thing at a time: grass and trees bent by the wind, windmills, sheep, kites.
-- All of it is modelled in art/world/downs.py; whatever leans or streams there does so along the frame's -Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local WeatherConfig = require(ReplicatedStorage.Shared.Config.WeatherConfig)

local rgb = Color3.fromRGB
local SET = "WorldDowns"

local DownsThings = {}

-- Where the wind blows to, always
DownsThings.Wind = WeatherConfig.WindWay.Unit
local WIND_ANGLE = math.atan2(DownsThings.Wind.Z, DownsThings.Wind.X)

local COLORS = {
	Wood = rgb(142, 98, 66),
	DarkWool = rgb(168, 150, 146),
	Kites = {
		rgb(255, 92, 84),
		rgb(84, 178, 240),
		rgb(255, 208, 72),
		rgb(136, 212, 100),
		rgb(188, 136, 240),
		rgb(255, 156, 186),
		rgb(255, 255, 255),
	},
}
DownsThings.Colors = COLORS

-- Tints that keep copies of one model from looking the same
local LEAVES = { rgb(255, 255, 255), rgb(255, 250, 214), rgb(228, 250, 226) }
local GRASS = { rgb(255, 255, 255), rgb(255, 240, 200), rgb(240, 255, 210) }
local COTTAGES = { "Cottage", "CottageLong", "CottageRound", "CottageTall" }

local SOLID: Kit.Props = { Name = "Solid", Collide = true, Transparency = 1 }

-- A frame that stands upright, with -Z where the wind blows to.
function DownsThings.Downwind(at: Vector3): CFrame
	return CFrame.lookAt(at, at + DownsThings.Wind)
end
local downwind = DownsThings.Downwind

-- Something unseen that golems bump into: a round beam from one point to another.
function DownsThings.SolidLimb(parent: Instance, from: Vector3, to: Vector3, radius: number)
	local up = if math.abs((to - from).Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local part = Kit.Box(
		parent,
		CFrame.lookAt((from + to) / 2, to, up) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new((to - from).Magnitude + radius * 0.5, radius * 2, radius * 2),
		COLORS.Wood,
		SOLID
	)
	part.Shape = Enum.PartType.Cylinder
end

-- A wave of long grass that follows the ground, `wide` across the wind.
function DownsThings.Swathe(parent: Instance, x: number, z: number, wide: number, height: number, dice: Kit.Dice)
	Models.Place(
		parent,
		SET,
		"LongGrass",
		Field.Frame(x, z, WIND_ANGLE + dice.Range(-0.12, 0.12)),
		Vector3.new(wide / 24, height / 10, height / 10),
		{ Name = "Grass", Tint = dice.Pick(GRASS) }
	)
end

-- A tree that has given in to the wind: the trunk leans, the crown streams away from it.
function DownsThings.BentTree(parent: Instance, at: Vector3, height: number, dice: Kit.Dice)
	Models.Place(
		parent,
		SET,
		"BentTree",
		downwind(at) * CFrame.Angles(0, dice.Range(-0.25, 0.25), 0),
		height / 36,
		{ Shadow = true, Tint = dice.Pick(LEAVES) }
	)
end

-- A poplar that the wind has pushed over a little.
function DownsThings.Poplar(parent: Instance, at: Vector3, height: number, dice: Kit.Dice)
	local size = height / 36
	Models.Place(
		parent,
		SET,
		"Poplar",
		downwind(at) * CFrame.Angles(0, dice.Range(-0.5, 0.5), 0),
		Vector3.new(size * dice.Range(0.95, 1.25), size, size * dice.Range(0.95, 1.25)),
		{ Shadow = true, Tint = dice.Pick(LEAVES) }
	)
end

function DownsThings.Bale(parent: Instance, x: number, z: number, radius: number, angle: number)
	Models.Place(parent, SET, "Bale", Field.Frame(x, z, angle), radius, { Name = "Hay", Shadow = true })
end

function DownsThings.HayStack(parent: Instance, x: number, z: number, size: number, angle: number)
	local frame = CFrame.new(Field.At(x, z)) * CFrame.Angles(0, angle, 0)
	Models.Place(parent, SET, "HayStack", frame, size, { Name = "Hay", Shadow = true })
end

-- About 4 studs long at size 1. Looks along the frame's -Z.
function DownsThings.Sheep(parent: Instance, frame: CFrame, size: number, dice: Kit.Dice)
	local tint = if dice.Range(0, 1) < 0.14 then COLORS.DarkWool else nil
	Models.Place(parent, SET, "Sheep", frame, size, { Tint = tint })
end

-- One of the tiny people, about 2.4 studs tall, feet at `at`.
function DownsThings.Folk(parent: Instance, at: Vector3, dice: Kit.Dice)
	local who = if dice.Range(0, 1) < 0.5 then "Shepherd" else "Shepherdess"
	Models.Place(
		parent,
		SET,
		who,
		CFrame.new(at) * CFrame.Angles(0, dice.Range(0, 6.28), 0),
		dice.Range(0.38, 0.46),
		{ Name = "Folk" }
	)
end

-- Sails are a Model named "Sails" whose PrimaryPart sits on the axle and looks along it: client/Life/Downs turns them
-- round its Z, each player's own copy. On the server they stand still. The mesh's middle is not on the axle, so the
-- PrimaryPart is an unseen part of its own.
local function sails(parent: Instance, axle: CFrame, size: number, turn: number, shadow: boolean)
	local model = Instance.new("Model")
	model.Name = "Sails"
	local hub = Kit.Box(model, axle, Vector3.one, COLORS.Wood, { Name = "Hub", Transparency = 1 })
	model.PrimaryPart = hub
	Models.Place(model, SET, "Sails", axle * CFrame.Angles(0, 0, turn), size, { Name = "Wheel", Shadow = shadow })
	model.Parent = parent
end

-- A mill of the tiny people; `height` is where the cap ends. `turn` is how far round the sails are.
function DownsThings.SmallMill(parent: Instance, at: Vector3, height: number, turn: number, dice: Kit.Dice)
	local frame = downwind(at) * CFrame.Angles(0, math.pi + dice.Range(-0.25, 0.25), 0)
	local size = height / 20.5
	Models.Place(parent, SET, "SmallMill", frame, size, { Shadow = true })
	sails(parent, frame * CFrame.new(0, 18.2 * size, -5 * size), size * 1.08, turn, false)
end

-- The mill of a giant, about 145 studs to the tip of its sails. Every player always has it.
function DownsThings.GiantMill(model: Instance, at: Vector3)
	local frame = downwind(at) * CFrame.Angles(0, math.pi + 0.25, 0)
	Models.Place(model, SET, "GiantMill", frame, 1, { Shadow = true })
	for _, ring in { { -9, 25, 26 }, { 17, 20.5, 34 }, { 51, 16.5, 34 }, { 85, 15.5, 12 }, { 30, 23.4, 1.8 } } do
		Kit.Disc(model, frame * CFrame.new(0, ring[1], 0), ring[2], ring[3], COLORS.Wood, SOLID)
	end
	sails(model, frame * CFrame.new(0, 91, -24), 5.6, 0, true)
end

function DownsThings.House(parent: Instance, frame: CFrame, size: number, dice: Kit.Dice)
	Models.Place(parent, "WorldHome", dice.Pick(COTTAGES), frame, size * 0.16, { Name = "House", Shadow = true })
end

function DownsThings.Flag(parent: Instance, at: Vector3, height: number, dice: Kit.Dice)
	Models.Place(parent, SET, "Flag", downwind(at), height / 17, { Tint = dice.Pick(COLORS.Kites) })
end

function DownsThings.WindSock(parent: Instance, at: Vector3, height: number)
	Models.Place(parent, SET, "WindSock", downwind(at), height / 17)
end

-- `frame` is the middle of the kite, looking along -Z; its tail streams behind it.
function DownsThings.Kite(parent: Instance, frame: CFrame, size: number, pick: number)
	local colors = COLORS.Kites
	Models.Place(parent, SET, "Kite", frame, size * 0.2, { Tint = colors[pick % #colors + 1] })
end

-- The Kite Tree: bare, old, 60 studs tall, and full of what the wind brought.
function DownsThings.KiteTree(folder: Instance, base: CFrame, dice: Kit.Dice)
	local at = base.Position
	local function point(x: number, y: number, z: number): Vector3
		return at + Vector3.new(x, y, z)
	end
	Models.Place(folder, SET, "KiteTree", CFrame.new(at), 1, { Shadow = true })
	DownsThings.SolidLimb(folder, point(2, -2, -1), point(1, 17, 0), 5.2)
	DownsThings.SolidLimb(folder, point(1, 15.5, 0), point(-2.5, 30, 1.5), 4)
	for index = 1, 5 do
		local angle, out = index * 1.26 + dice.Range(-0.2, 0.2), dice.Range(14, 20)
		local x, z = at.X + math.cos(angle) * out, at.Z + math.sin(angle) * out
		local name = if index % 2 == 0 then "Poppy" else "Grass"
		Models.Place(folder, "WorldNature", name, Field.Frame(x, z, angle), dice.Range(1.6, 2.4))
	end
	-- The surprised sheep, on the lowest limb
	DownsThings.Sheep(folder, CFrame.new(point(14.4, 25.2, 11.8)) * CFrame.Angles(0, 0.6, 0), 1.3, dice)
end

return table.freeze(DownsThings)
