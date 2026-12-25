--!strict
-- Farmland of the Windy Downs: grain that waves, with hedges round it, windbreaks of poplars, drifts of flowers.
-- Everything here is low and soft: nothing collides.
local World = script.Parent.Parent
local DownsThings = require(World.Places.DownsThings)
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(game:GetService("ReplicatedStorage").Shared.Models)

local rgb = Color3.fromRGB

-- Tints of one golden model
local CROPS = {
	{ rgb(255, 255, 255), rgb(255, 246, 226) }, -- wheat
	{ rgb(238, 255, 190), rgb(246, 255, 206) }, -- barley, still a little green
	{ rgb(255, 220, 176), rgb(255, 230, 190) }, -- ripe oats
}
local HEDGE = { rgb(255, 255, 255), rgb(236, 255, 224), rgb(255, 250, 216) }
local LAVENDER = { rgb(178, 134, 246), rgb(196, 156, 255), rgb(160, 122, 236) }
local PETALS = { rgb(255, 78, 66), rgb(255, 78, 66), rgb(255, 112, 78), rgb(104, 156, 255), rgb(255, 255, 250) }

local PIECE_LONG, PIECE_WIDE = 23.8, 11.8 -- of the model GrainField, where the next one begins
local HEDGE_LONG = 6

export type Patch = { X: number, Z: number, Turn: number, Rows: number, Long: number, Crop: number, Poplars: boolean? }

local SHIFTS: { { number } } = { { 0, 0 } }
for ring = 1, 4 do
	for step = 0, 7 do
		local angle = step * math.pi / 4
		table.insert(SHIFTS, { math.cos(angle) * ring * 22, math.sin(angle) * ring * 22 })
	end
end

-- Where grain and hedges stand already, so that fields don't grow into each other
export type Taken = { Grain: { Vector2 }, Hedges: { Vector2 } }

local function clear(list: { Vector2 }, x: number, z: number, reach: number): boolean
	for _, at in list do
		if (at - Vector2.new(x, z)).Magnitude < reach then
			return false
		end
	end
	return true
end

local DownsFields = {}

-- Laid along the ground from one place to another: a model that is `long` along its X at size 1.
local function lay(
	parent: Instance,
	set: string,
	name: string,
	from: Vector2,
	to: Vector2,
	long: number,
	wide: number,
	high: number,
	options: Models.Options
)
	local a, b = Field.At(from.X, from.Y), Field.At(to.X, to.Y)
	local middle = (from + to) / 2
	local up = Field.Frame(middle.X, middle.Y, 0).UpVector
	local frame = CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.pi / 2, 0)
	Models.Place(parent, set, name, frame, Vector3.new((b - a).Magnitude / long, high, wide), options)
end

-- Grain in pieces side by side, a hedge on three sides and maybe poplars on the fourth.
function DownsFields.Grain(folder: Instance, field: Patch, taken: Taken, dice: Kit.Dice)
	local cos, sin = math.cos(field.Turn), math.sin(field.Turn)
	local wide = field.Rows * 11
	-- Moves aside until no road or special place cuts it in two
	local middleX, middleZ = field.X, field.Z
	for _, shift in SHIFTS do
		local free = true
		for along = -2, 2 do
			for across = -1, 1 do
				local a, c = along * field.Long * 0.25, across * wide * 0.5
				local x, z = field.X + shift[1] + a * cos - c * sin, field.Z + shift[2] + a * sin + c * cos
				free = free
					and Field.IsFree(x, z, 12)
					and clear(taken.Grain, x, z, 26)
					and clear(taken.Hedges, x, z, 18)
			end
		end
		if free then
			middleX, middleZ = field.X + shift[1], field.Z + shift[2]
			break
		end
	end
	local function place(along: number, across: number): (number, number)
		return middleX + along * cos - across * sin, middleZ + along * sin + across * cos
	end

	-- The model's ears lean along the frame's -Z: turned so that this is downwind, as far as the rows allow
	local wind = DownsThings.Wind
	local look = if -sin * wind.X + cos * wind.Z >= 0 then field.Turn + math.pi / 2 else field.Turn - math.pi / 2
	local rows = math.max(2, math.floor(wide / 14 + 0.5))
	local band = wide / rows
	local colors = CROPS[field.Crop]
	local others = table.clone(taken.Grain)
	for row = 1, rows do
		local across = (row - (rows + 1) / 2) * band
		-- Ends are ragged and the outer rows shorter, so the field has no corners
		local short = if row == 1 or row == rows then 0.84 else 1
		local long = field.Long * short + dice.Range(-5, 5)
		local slip = dice.Range(-4, 4)
		local pieces = math.max(2, math.floor(long / 28 + 0.5))
		local size = Vector3.new(long / pieces / PIECE_LONG, dice.Range(1.2, 1.4), band / PIECE_WIDE)
		for piece = 1, pieces do
			local x, z = place(((piece - 0.5) / pieces - 0.5) * long + slip, across)
			if Field.IsFree(x, z, 9) and clear(taken.Hedges, x, z, 13) and clear(others, x, z, 20) then
				table.insert(taken.Grain, Vector2.new(x, z))
				Models.Place(
					folder,
					"WorldDowns",
					"GrainField",
					Field.Frame(x, z, look),
					size,
					{ Name = "Crop", Tint = colors[row % 2 + 1] }
				)
			end
		end
	end

	-- The hedge: both short ends and the downwind side, with a gap for the cart
	local halfLong, halfWide = field.Long / 2 + 9, wide / 2 + 8
	local corners = {
		{ -halfLong, -halfWide },
		{ -halfLong, halfWide },
		{ halfLong, halfWide },
		{ halfLong, -halfWide },
	}
	local hedges = table.clone(taken.Hedges)
	local gate = math.floor(dice.Range(2, 7))
	local count = 0
	for side = 1, 3 do
		local a, b = corners[side], corners[side + 1]
		local length = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		local parts = math.max(2, math.floor(length / 21 + 0.5))
		for piece = 0, parts - 1 do
			count += 1
			local from, to = piece / parts, (piece + 1) / parts
			local ax, az = place(a[1] + (b[1] - a[1]) * from, a[2] + (b[2] - a[2]) * from)
			local bx, bz = place(a[1] + (b[1] - a[1]) * to, a[2] + (b[2] - a[2]) * to)
			local mx, mz = (ax + bx) / 2, (az + bz) / 2
			if
				count ~= gate
				and Field.IsFree(mx, mz, 8)
				and clear(others, mx, mz, 17)
				and clear(hedges, mx, mz, 12)
			then
				table.insert(taken.Hedges, Vector2.new(mx, mz))
				lay(
					folder,
					"WorldNature",
					"Hedge",
					Vector2.new(ax, az),
					Vector2.new(bx, bz),
					HEDGE_LONG * 0.96,
					dice.Range(2.6, 3.2),
					dice.Range(1.9, 2.4),
					{ Tint = dice.Pick(HEDGE) }
				)
			end
		end
		-- A round bush where the hedge turns
		local x, z = place(b[1], b[2])
		if side < 3 and Field.IsFree(x, z, 7) and clear(others, x, z, 16) then
			local frame = CFrame.new(Field.At(x, z)) * CFrame.Angles(0, dice.Range(0, 6), 0)
			Models.Place(folder, "WorldNature", "Bush", frame, dice.Range(2.2, 2.8), { Name = "Hedge" })
		end
	end

	if field.Poplars then
		local trees = math.floor(field.Long / 21)
		for index = 1, trees do
			local along = ((index - 0.5) / trees - 0.5) * (field.Long + 10) + dice.Range(-2, 2)
			local x, z = place(along, -halfWide - 3)
			if Field.IsFree(x, z, 7) and clear(taken.Grain, x, z, 14) then
				DownsThings.Poplar(folder, Field.At(x, z), dice.Range(30, 42), dice)
			end
		end
	end

	-- Bales and a stack in the open corner
	for index = 1, 3 do
		local x, z = place(-halfLong + 4 + index * 10 + dice.Range(-2, 2), -halfWide - 12 - dice.Range(0, 5))
		if not field.Poplars and Field.IsFree(x, z, 4) then
			if index == 1 then
				DownsThings.HayStack(folder, x, z, dice.Range(1, 1.3), dice.Range(0, 3))
			else
				DownsThings.Bale(folder, x, z, dice.Range(2.8, 3.8), dice.Range(0, 3))
			end
		end
	end
end

-- A windbreak: poplars in a line from one place to another.
function DownsFields.Windbreak(folder: Instance, ax: number, az: number, bx: number, bz: number, dice: Kit.Dice)
	local trees = math.max(2, math.floor(math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2) / 20 + 0.5))
	for index = 0, trees do
		local share = index / trees
		local x, z = ax + (bx - ax) * share + dice.Range(-2, 2), az + (bz - az) * share + dice.Range(-2, 2)
		if Field.IsFree(x, z, 7) then
			DownsThings.Poplar(folder, Field.At(x, z), dice.Range(32, 46), dice)
		end
	end
end

-- A big blot of poppies or cornflowers with smaller ones blown off it downwind.
function DownsFields.Drift(parent: Instance, at: Vector3, dice: Kit.Dice)
	local color = dice.Pick(PETALS)
	local red = color == PETALS[1]
	local wide = dice.Range(13, 19)
	local wind = DownsThings.Wind
	local out = 0
	for index = 1, 4 do
		local radius = wide * (1.15 - index * 0.2)
		local x, z = at.X + wind.X * out + dice.Range(-4, 4), at.Z + wind.Z * out + dice.Range(-4, 4)
		if Field.IsFree(x, z, radius * 0.6) then
			Models.Place(
				parent,
				"WorldNature",
				"Carpet",
				Field.Frame(x, z, dice.Range(0, 6)),
				Vector3.new(radius / 6, 1.9, radius / 6),
				{ Name = "Flowers", Tint = color }
			)
		end
		out += radius * 1.5
	end
	for index = 1, 4 do
		local angle = index * 1.7 + dice.Range(-0.5, 0.5)
		local reach = wide * dice.Range(0.3, 0.8)
		local x, z = at.X + math.cos(angle) * reach, at.Z + math.sin(angle) * reach
		Models.Place(
			parent,
			"WorldNature",
			if red then "Poppy" else "Flowers",
			Field.Frame(x, z, angle),
			dice.Range(2.4, 3.4),
			{ Tint = if red then nil else color }
		)
	end
end

-- Lavender in long purple rows across the wind.
function DownsFields.Lavender(parent: Instance, at: Vector3, dice: Kit.Dice)
	local wind = DownsThings.Wind
	local rows = math.floor(dice.Range(4, 6.99))
	local long = dice.Range(44, 66)
	for row = 1, rows do
		local out = (row - (rows + 1) / 2) * 8.5
		local half = long * dice.Range(0.4, 0.5) * (if row == 1 or row == rows then 0.75 else 1)
		local cx, cz = at.X + wind.X * out, at.Z + wind.Z * out
		local ax, az = cx - wind.Z * half, cz + wind.X * half
		local bx, bz = cx + wind.Z * half, cz - wind.X * half
		if Field.IsFree(cx, cz, 7) and Field.IsFree(ax, az, 4) and Field.IsFree(bx, bz, 4) then
			lay(
				parent,
				"WorldNature",
				"Carpet",
				Vector2.new(ax, az),
				Vector2.new(bx, bz),
				11.6,
				0.5,
				3,
				{ Name = "Flowers", Tint = LAVENDER[row % 3 + 1] }
			)
			for clump = 0, 3 do
				local share = (clump + 0.5 + dice.Range(-0.2, 0.2)) / 4
				local x, z = ax + (bx - ax) * share, az + (bz - az) * share
				Models.Place(
					parent,
					"WorldNature",
					"Lavender",
					Field.Frame(x, z, dice.Range(0, 6)),
					Vector3.new(3, 2, 1.8)
				)
			end
		end
	end
end

return table.freeze(DownsFields)
