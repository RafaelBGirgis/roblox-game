--!strict
-- What flies when rock is dug or put back: chips, a puff of dust, a flash for buried treasure, and now and then a drop
-- of water from a ceiling. Short-lived parts out of the shared pool, moved here in the world; lengths are studs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StyleConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.StyleConfig)

local Kit = require(script.Parent.Kit)
local PartPool = require(script.Parent.Parent.Battle.PartPool)

local FX = StyleConfig.Cave.Crumble

type Bit = {
	Part: BasePart,
	At: Vector3,
	Speed: Vector3,
	Fall: number,
	Turn: CFrame,
	Spin: CFrame, -- per step of 1/60 s
	Size: Vector3,
	Grow: number, -- how many times its size at the end
	Age: number,
	Life: number,
	Clear: number, -- transparency at the start; it ends at 1 for dust, at the start's for chips
	Fades: boolean,
}

local Crumble = {}

local bits: { Bit } = {}
local dice = 0

local function roll(low: number, high: number): number
	dice = (dice + 1) % 9973
	return low + Kit.Hash(dice) * (high - low)
end

type Throw = {
	Shape: PartPool.Shape,
	At: Vector3,
	Speed: Vector3,
	Size: Vector3,
	Color: Color3,
	Life: number,
	Grow: number,
	Fall: number?,
	Clear: number?,
	Fades: boolean?,
	Glows: boolean?,
}

local function throw(what: Throw)
	if #bits >= FX.Most then
		return
	end
	local part = PartPool.Take(what.Shape, what.Size, what.Color, what.Clear or 0, FX.PoolMost)
	if part == nil then
		return
	end
	if what.Glows then
		part.Material = Enum.Material.Neon
	end
	table.insert(bits, {
		Part = part,
		At = what.At,
		Speed = what.Speed,
		Fall = what.Fall or 0,
		Turn = CFrame.Angles(roll(0, 6), roll(0, 6), roll(0, 6)),
		Spin = CFrame.Angles(roll(-0.2, 0.2), roll(-0.2, 0.2), roll(-0.2, 0.2)),
		Size = what.Size,
		Grow = what.Grow,
		Age = 0,
		Life = what.Life,
		Clear = what.Clear or 0,
		Fades = what.Fades == true,
	})
end

-- One cell of rock breaks out of the wall, or closes. `place` is the middle of its face, looking out of the rock (the
-- LookVector); `cell` its width.
function Crumble.Cell(place: CFrame, cell: number, color: Color3, chips: number, fill: boolean)
	local out, right, up = place.LookVector, place.RightVector, place.UpVector
	for _ = 1, chips do
		local x, y = roll(-0.45, 0.45), roll(-0.45, 0.45)
		local size = cell * roll(0.14, 0.34)
		local aside = right * x + up * y
		local life = roll(FX.Seconds * 0.7, FX.Seconds)
		local tint = color:Lerp(if x > 0 then Color3.new(1, 1, 1) else Color3.new(), roll(0, 0.2))
		if fill then
			-- They come back and find their place
			local from = aside * 3 + out * roll(0.8, 1.6)
			life *= 0.45
			throw({
				Shape = "Block",
				At = place.Position + from * cell,
				Speed = (aside - from) * cell / life,
				Size = Vector3.new(size * 1.3, size, size * 1.1),
				Color = tint,
				Life = life,
				Grow = 1.2,
			})
		else
			throw({
				Shape = "Block",
				At = place.Position + aside * cell,
				Speed = (aside * roll(3, 7) + out * roll(1.5, 5) + up * roll(1, 4)) * cell,
				Fall = cell * FX.Fall,
				Size = Vector3.new(size * 1.3, size, size * 1.1),
				Color = tint,
				Life = life,
				Grow = 0.2,
			})
		end
	end
	throw({
		Shape = "Ellipsoid",
		At = place.Position + out * cell * 0.3,
		Speed = (out * 0.9 + up * 0.5) * cell,
		Size = Vector3.one * cell * 0.8,
		Color = color:Lerp(StyleConfig.Cave.Dust, 0.6),
		Life = FX.Seconds * 0.9,
		Grow = 2.2,
		Clear = 0.45,
		Fades = true,
	})
end

-- Treasure! A flash and sparks in its colour.
function Crumble.Flash(place: CFrame, cell: number, color: Color3)
	local out = place.LookVector
	throw({
		Shape = "Ellipsoid",
		At = place.Position + out * cell * 0.2,
		Speed = Vector3.zero,
		Size = Vector3.one * cell * 0.7,
		Color = color:Lerp(Color3.new(1, 1, 1), 0.5),
		Life = 0.35,
		Grow = 3.2,
		Clear = 0.25,
		Fades = true,
		Glows = true,
	})
	for i = 1, 6 do
		local turn = math.rad(i * 60 + roll(-15, 15))
		local way = place.RightVector * math.cos(turn) + place.UpVector * math.sin(turn)
		throw({
			Shape = "Block",
			At = place.Position + way * cell * 0.3,
			Speed = (way * 5 + out * 2 + place.UpVector * 3) * cell,
			Fall = cell * FX.Fall * 0.6,
			Size = Vector3.one * cell * 0.17,
			Color = color,
			Life = 0.8,
			Grow = 0,
			Glows = true,
		})
	end
end

-- A drop lets go of the ceiling at `from` and falls `far`.
function Crumble.Drip(from: Vector3, far: number, size: number, color: Color3)
	local fall = size * 120
	throw({
		Shape = "Ellipsoid",
		At = from,
		Speed = Vector3.zero,
		Fall = fall,
		Size = Vector3.one * size,
		Color = color,
		Life = math.sqrt(2 * far / fall),
		Grow = 1,
		Clear = 0.15,
	})
end

function Crumble.Step(dt: number)
	if #bits == 0 then
		return
	end
	local steps = math.min(dt, 0.1)
	for i = #bits, 1, -1 do
		local bit = bits[i]
		bit.Age += steps
		local t = bit.Age / bit.Life
		if t >= 1 then
			PartPool.Give(bit.Part)
			bits[i] = bits[#bits]
			bits[#bits] = nil
			continue
		end
		bit.Speed += Vector3.new(0, -bit.Fall * steps, 0)
		bit.At += bit.Speed * steps
		bit.Turn *= bit.Spin
		bit.Part.Size = bit.Size * (1 + (bit.Grow - 1) * (if bit.Fades then math.sqrt(t) else t * t))
		if bit.Fades then
			bit.Part.Transparency = bit.Clear + (1 - bit.Clear) * t
		end
		PartPool.Move(bit.Part, bit.Turn + bit.At)
	end
	PartPool.Flush()
end

function Crumble.Count(): number
	return #bits
end

return table.freeze(Crumble)
