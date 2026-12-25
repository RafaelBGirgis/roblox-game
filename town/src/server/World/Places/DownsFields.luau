--!strict
-- Farmland of the Windy Downs: grain in broad soft waves with hedges round it, windbreaks of poplars, drifts of flowers.
-- Everything here is low and soft: nothing collides.
local World = script.Parent.Parent
local DownsThings = require(World.Places.DownsThings)
local Field = require(World.Field)
local Kit = require(World.Kit)

local rgb = Color3.fromRGB

local CROPS = {
	{ rgb(236, 196, 84), rgb(244, 212, 110) }, -- wheat
	{ rgb(150, 184, 84), rgb(172, 200, 98) }, -- young barley
	{ rgb(226, 166, 72), rgb(238, 186, 88) }, -- ripe oats
}
local HEDGE = { rgb(112, 158, 80), rgb(126, 170, 84), rgb(100, 146, 82) }
local POPLAR = { rgb(104, 152, 78), rgb(122, 164, 80), rgb(92, 140, 84) }
local BARK = rgb(134, 110, 92)
local LAVENDER = { rgb(156, 122, 214), rgb(176, 142, 226), rgb(136, 108, 196) }
local PETALS = { rgb(238, 70, 62), rgb(238, 70, 62), rgb(244, 96, 70), rgb(96, 142, 232), rgb(255, 250, 240) }

local GRAIN: Kit.Props = { Name = "Crop", Material = Enum.Material.Grass }
local BUSH: Kit.Props = { Name = "Hedge", Material = Enum.Material.Grass }
local LEAF: Kit.Props = { Name = "Leaves", Material = Enum.Material.Grass, Shadow = true }
local BLOOM: Kit.Props = { Name = "Flowers", Material = Enum.Material.Grass }

export type Patch = { X: number, Z: number, Turn: number, Rows: number, Long: number, Crop: number, Poplars: boolean? }

local SHIFTS: { { number } } = { { 0, 0 } }
for ring = 1, 4 do
	for step = 0, 7 do
		local angle = step * math.pi / 4
		table.insert(SHIFTS, { math.cos(angle) * ring * 22, math.sin(angle) * ring * 22 })
	end
end

local DownsFields = {}

-- A long round back lying in the ground from one place to another: `wide` across and `high` at its top.
local function swell(
	parent: Instance,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	wide: number,
	high: number,
	color: Color3,
	props: Kit.Props
)
	local a, b = Field.At(ax, az), Field.At(bx, bz)
	local up = Field.Frame((ax + bx) / 2, (az + bz) / 2, 0).UpVector
	local middle = (a + b) / 2
	local radius = (wide * wide / 4 + high * high) / (2 * high)
	local part = Kit.Box(
		parent,
		CFrame.lookAt(middle, b, up) * CFrame.new(0, high - radius, 0) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new((b - a).Magnitude + wide * 0.5, radius * 2, radius * 2),
		color,
		props
	)
	part.Shape = Enum.PartType.Cylinder
end
DownsFields.Swell = swell

-- A poplar that the wind has pushed over a little: a thin stem and a tall narrow crown.
function DownsFields.Poplar(parent: Instance, at: Vector3, height: number, dice: Kit.Dice)
	local frame = DownsThings.Downwind(at - Vector3.new(0, 1, 0)) * CFrame.Angles(-dice.Range(0.14, 0.24), 0, 0)
	local color = dice.Pick(POPLAR)
	local thick = height * 0.1
	Kit.Disc(parent, frame, thick * 0.3, height * 0.3, BARK, { Material = Enum.Material.Wood })
	Kit.Disc(parent, frame * CFrame.new(0, height * 0.3, 0), thick * 1.2, height * 0.34, color, LEAF)
	Kit.Ball(parent, (frame * CFrame.new(0, height * 0.3, 0)).Position, thick * 1.2, Kit.Shade(color, -0.05), LEAF)
	Kit.Disc(parent, frame * CFrame.new(0, height * 0.6, 0), thick * 0.85, height * 0.3, Kit.Shade(color, 0.06), LEAF)
	Kit.Ball(parent, (frame * CFrame.new(0, height * 0.9, 0)).Position, thick * 0.85, Kit.Shade(color, 0.1), LEAF)
end

-- Grain in swells side by side, lighter and darker by turns, a hedge on three sides and maybe poplars on the fourth.
function DownsFields.Grain(folder: Instance, field: Patch, dice: Kit.Dice)
	local cos, sin = math.cos(field.Turn), math.sin(field.Turn)
	local band = 11
	local wide = field.Rows * band
	-- Moves aside until no road or special place cuts it in two
	local middleX, middleZ = field.X, field.Z
	for _, shift in SHIFTS do
		local free = true
		for along = -2, 2 do
			for across = -1, 1 do
				local a, c = along * field.Long * 0.25, across * wide * 0.5
				local x, z = field.X + shift[1] + a * cos - c * sin, field.Z + shift[2] + a * sin + c * cos
				free = free and Field.IsFree(x, z, 12)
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
	local pieces = math.max(2, math.floor(field.Long / 34 + 0.5))
	local colors = CROPS[field.Crop]
	for row = 1, field.Rows do
		local across = (row - (field.Rows + 1) / 2) * band
		-- Ends are ragged and the outer rows shorter, so the field has no corners
		local short = if row == 1 or row == field.Rows then 0.82 else 1
		local long = field.Long * short + dice.Range(-6, 6)
		local slip = dice.Range(-4, 4)
		local color = Kit.Shade(colors[row % 2 + 1], dice.Range(-0.03, 0.03))
		for piece = 0, pieces - 1 do
			local from = (piece / pieces - 0.5) * long + slip
			local ax, az = place(from, across)
			local bx, bz = place(from + long / pieces, across)
			if Field.IsFree((ax + bx) / 2, (az + bz) / 2, 7) then
				swell(folder, ax, az, bx, bz, band * 1.12, dice.Range(2.2, 3.2), color, GRAIN)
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
	local gate = math.floor(dice.Range(2, 5))
	local count = 0
	for side = 1, 3 do
		local a, b = corners[side], corners[side + 1]
		local length = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		local parts = math.max(2, math.floor(length / 27 + 0.5))
		for piece = 0, parts - 1 do
			count += 1
			local from, to = piece / parts + 0.02, (piece + 1) / parts - 0.02
			local ax, az = place(a[1] + (b[1] - a[1]) * from, a[2] + (b[2] - a[2]) * from)
			local bx, bz = place(a[1] + (b[1] - a[1]) * to, a[2] + (b[2] - a[2]) * to)
			if count ~= gate and Field.IsFree((ax + bx) / 2, (az + bz) / 2, 7) then
				swell(folder, ax, az, bx, bz, dice.Range(8, 10), dice.Range(3.4, 4.6), dice.Pick(HEDGE), BUSH)
			end
		end
		-- A round bush where the hedge turns
		local x, z = place(b[1], b[2])
		if side < 3 and Field.IsFree(x, z, 7) then
			Kit.Ball(folder, Field.At(x, z) + Vector3.new(0, 1.6, 0), dice.Range(5, 6.2), dice.Pick(HEDGE), BUSH)
		end
	end

	if field.Poplars then
		local trees = math.floor(field.Long / 21)
		for index = 1, trees do
			local along = ((index - 0.5) / trees - 0.5) * (field.Long + 10) + dice.Range(-2, 2)
			local x, z = place(along, -halfWide - 3)
			if Field.IsFree(x, z, 7) then
				DownsFields.Poplar(folder, Field.At(x, z), dice.Range(30, 42), dice)
			end
		end
	end

	-- Bales in the open corner
	for index = 1, 3 do
		local x, z = place(-halfLong + 4 + index * 9 + dice.Range(-2, 2), -halfWide - 12 - dice.Range(0, 5))
		if not field.Poplars and Field.IsFree(x, z, 4) then
			DownsThings.Bale(folder, x, z, dice.Range(2.8, 3.8), dice.Range(0, 3))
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
			DownsFields.Poplar(folder, Field.At(x, z), dice.Range(32, 46), dice)
		end
	end
end

-- A big blot of poppies or cornflowers with smaller ones blown off it downwind.
function DownsFields.Drift(parent: Instance, at: Vector3, dice: Kit.Dice)
	local color = dice.Pick(PETALS)
	local wide = dice.Range(13, 19)
	local wind = DownsThings.Wind
	local out = 0
	for index = 1, 4 do
		local radius = wide * (1.15 - index * 0.2)
		local x, z = at.X + wind.X * out + dice.Range(-4, 4), at.Z + wind.Z * out + dice.Range(-4, 4)
		if Field.IsFree(x, z, radius * 0.6) then
			Kit.Disc(
				parent,
				Field.Frame(x, z, 0) * CFrame.new(0, -0.9, 0),
				radius,
				1.5,
				Kit.Shade(color, dice.Range(-0.08, 0.06)),
				BLOOM
			)
		end
		out += radius * 1.5
	end
	for index = 1, 2 do
		local angle = index * 2.3 + dice.Range(-0.5, 0.5)
		local foot = Field.At(at.X + math.cos(angle) * wide * 0.5, at.Z + math.sin(angle) * wide * 0.5)
		Kit.Ball(parent, foot + Vector3.new(0, 0.6, 0), dice.Range(2.6, 3.8), Kit.Shade(color, 0.12), BLOOM)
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
			swell(parent, ax, az, bx, bz, 6.4, dice.Range(2.4, 3.2), LAVENDER[row % 3 + 1], BLOOM)
		end
	end
end

return table.freeze(DownsFields)
