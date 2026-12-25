--!strict
-- What stands on the Windy Downs, one thing at a time. The models are art/world/downs.py and downsfolk.py; what leans in
-- the wind there leans along the frame's -Z, and that is always the way the sleeper breathes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)

local SET, FOLK, HOME, NATURE = "WorldDowns", "WorldDownsFolk", "WorldHome", "WorldNature"
local WALL_LONG = 11.6 -- of the model DryStone, a little less than it is, so that two pieces run into each other
local RIPE = {
	Color3.fromRGB(236, 238, 236),
	Color3.fromRGB(226, 226, 216),
	Color3.fromRGB(244, 244, 236),
}
local DRY = { Color3.fromRGB(255, 236, 168), Color3.fromRGB(255, 246, 196) }
local STONES = { Color3.fromRGB(255, 252, 244), Color3.fromRGB(244, 238, 224) }

local DownsThings = {}

DownsThings.Set, DownsThings.Folk = SET, FOLK
-- Where his breath goes to: from his mouth down over the village
DownsThings.Breath = Vector3.new(-0.27, 0, 0.963).Unit
-- One piece of wheat: across the wind and along it
DownsThings.Wheat = Vector2.new(24.2, 12.3)

-- A frame at (x, z) on the ground that looks along `way`; upright, `sink` studs lower
function DownsThings.Facing(x: number, z: number, way: Vector3, sink: number?): CFrame
	local at = Field.At(x, z) - Vector3.new(0, sink or 0, 0)
	return CFrame.lookAt(at, at + Vector3.new(way.X, 0, way.Z))
end

-- The same for something that looks at a place
function DownsThings.Toward(x: number, z: number, toX: number, toZ: number, sink: number?): CFrame
	return DownsThings.Facing(x, z, Vector3.new(toX - x, 0, toZ - z), sink)
end

-- A frame that lies on the ground, as wide as a piece of wheat, and looks along `way`
local function lying(x: number, z: number, way: Vector3, long: number, wide: number): CFrame
	local side = Vector3.new(-way.Z, 0, way.X)
	local function at(along: number, across: number): Vector3
		local p = Vector3.new(x, 0, z) + way * along + side * across
		return Field.At(p.X, p.Z)
	end
	local ahead = (at(long / 2, 0) - at(-long / 2, 0)).Unit
	local right = (at(0, wide / 2) - at(0, -wide / 2)).Unit
	local up = right:Cross(ahead).Unit
	-- Halfway between its middle and the mean of its four edges: neither floats nor drowns on a round hill
	local mean = (at(long / 2, 0) + at(-long / 2, 0) + at(0, wide / 2) + at(0, -wide / 2)) / 4
	local middle = at(0, 0)
	return CFrame.lookAt(
		Vector3.new(x, (middle.Y + mean.Y) / 2, z),
		Vector3.new(x, (middle.Y + mean.Y) / 2, z) + ahead,
		up
	)
end

-- One piece of ripe wheat with its middle at (x, z). client/Life/Downs lets everything named "Wheat" wave.
function DownsThings.WheatAt(parent: Instance, x: number, z: number, index: number)
	local way = DownsThings.Breath
	Models.Place(
		parent,
		HOME,
		"WheatField",
		lying(x, z, way, DownsThings.Wheat.Y, DownsThings.Wheat.X),
		Vector3.new(1, 1.12, 1),
		{ Name = "Wheat", Tint = RIPE[1 + index % #RIPE] }
	)
end

-- A field: `across` times `along` pieces round (x, z), without those that `free` does not want
function DownsThings.Field(
	parent: Instance,
	x: number,
	z: number,
	across: number,
	along: number,
	free: (x: number, z: number) -> boolean
)
	local way = DownsThings.Breath
	local side = Vector3.new(-way.Z, 0, way.X)
	for i = 1, across do
		for k = 1, along do
			local at = Vector3.new(x, 0, z)
				+ side * (i - (across + 1) / 2) * DownsThings.Wheat.X
				+ way * (k - (along + 1) / 2) * DownsThings.Wheat.Y
			if free(at.X, at.Z) then
				DownsThings.WheatAt(parent, at.X, at.Z, i + k * 2)
			end
		end
	end
end

-- A dry stone wall along the ground, from bend to bend; `gap` says where none may stand
function DownsThings.Wall(parent: Instance, line: { { number } }, open: ((x: number, z: number) -> boolean)?)
	local index = 0
	for bend = 1, #line - 1 do
		local a, b = line[bend], line[bend + 1]
		local long = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		local pieces = math.max(1, math.round(long / WALL_LONG))
		for piece = 0, pieces - 1 do
			index += 1
			local from, to = piece / pieces, (piece + 1) / pieces
			local p = Field.At(a[1] + (b[1] - a[1]) * from, a[2] + (b[2] - a[2]) * from)
			local q = Field.At(a[1] + (b[1] - a[1]) * to, a[2] + (b[2] - a[2]) * to)
			local middle = (p + q) / 2
			if open and open(middle.X, middle.Z) then
				continue
			end
			middle = Vector3.new(middle.X, (middle.Y + Field.At(middle.X, middle.Z).Y) / 2, middle.Z)
			-- The model runs along X; every second one stands the other way round
			local frame = CFrame.lookAt(middle, middle + (q - p))
				* CFrame.Angles(0, if index % 2 == 0 then math.pi / 2 else -math.pi / 2, 0)
			Models.Place(
				parent,
				SET,
				"DryStone",
				frame,
				Vector3.new((q - p).Magnitude / WALL_LONG, 1, 1),
				{ Name = "Wall", Tint = STONES[1 + index % #STONES] }
			)
		end
	end
end

-- A poplar; it leans with the breath
function DownsThings.Poplar(parent: Instance, x: number, z: number, size: number, dice: Kit.Dice)
	local frame = DownsThings.Facing(x, z, DownsThings.Breath, 0.4) * CFrame.Angles(0, dice.Range(-0.4, 0.4), 0)
	local wide = size * dice.Range(1, 1.25)
	Models.Place(parent, SET, "Poplar", frame, Vector3.new(wide, size, wide), { Shadow = true })
end

function DownsThings.Bush(parent: Instance, x: number, z: number, size: number, dice: Kit.Dice)
	local frame = CFrame.new(Field.At(x, z) - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, dice.Range(0, 6), 0)
	Models.Place(parent, NATURE, "Bush", frame, size)
end

-- A clump of long dry grass
function DownsThings.Grass(parent: Instance, x: number, z: number, size: number, dice: Kit.Dice)
	local frame = lying(x, z, DownsThings.Breath, 6, 6) * CFrame.Angles(0, dice.Range(0, 6), 0)
	Models.Place(parent, NATURE, "Grass", frame, size, { Tint = DRY[1 + math.floor(math.abs(x)) % #DRY] })
end

-- A stone that broke off him long ago
function DownsThings.Boulder(parent: Instance, x: number, z: number, size: number, dice: Kit.Dice)
	local frame = CFrame.new(Field.At(x, z) - Vector3.new(0, 1.5 * size, 0)) * CFrame.Angles(0, dice.Range(0, 6), 0)
	Models.Place(parent, NATURE, "Boulder", frame, size, { Shadow = true, Tint = STONES[1] })
end

-- One of the people: "Shepherd", "Reaper", "Weaver" or "Miller", 2.5 tall; or "SheepDog", "Sheep", "SheepGrazing"
function DownsThings.Stand(parent: Instance, name: string, x: number, z: number, angle: number, size: number?)
	Models.Place(parent, FOLK, name, CFrame.new(Field.At(x, z)) * CFrame.Angles(0, angle, 0), size or 1)
end

-- A few sheep that graze together
function DownsThings.Flock(parent: Instance, x: number, z: number, count: number, dice: Kit.Dice)
	local way = dice.Range(0, 6)
	for index = 1, count do
		local angle, out = index * 2.4, 5.2 * math.sqrt(index) * dice.Range(0.9, 1.25)
		DownsThings.Stand(
			parent,
			if index % 3 == 0 then "Sheep" else "SheepGrazing",
			x + math.cos(angle) * out * 1.4,
			z + math.sin(angle) * out,
			way + dice.Range(-0.9, 0.9),
			dice.Range(0.92, 1.1)
		)
	end
end

function DownsThings.House(parent: Instance, kind: string, x: number, z: number, toX: number, toZ: number)
	Models.Place(parent, SET, kind, DownsThings.Toward(x, z, toX, toZ, 0.4), 1, { Name = "House", Shadow = true })
end

-- A post mill whose sails look along `way`. client/Life/Downs turns what is named "Sails".
function DownsThings.Mill(parent: Instance, foot: Vector3, way: Vector3, arms: string?): BasePart
	local frame = CFrame.lookAt(foot, foot + Vector3.new(way.X, 0, way.Z))
	Models.Place(parent, SET, "PostMill", frame, 1, { Shadow = true })
	return Models.Place(
		parent,
		SET,
		arms or "MillSails",
		frame * CFrame.new(0, 17.4, -6.3) * CFrame.Angles(0, 0, foot.X % 1.5),
		1,
		{ Name = "Sails", Shadow = true }
	)
end

return table.freeze(DownsThings)
