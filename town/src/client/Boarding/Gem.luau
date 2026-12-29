--!strict
-- The gemstone of a golem: a cut crystal over its heart with a ring that fills while somebody holds it, and the prize
-- that spins over the winner. `Gem.new` takes the parts, Move puts them somewhere, Drop gives them back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BoardingFxConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.BoardingFxConfig)
local PartStore = require(script.Parent.PartStore)

type Piece = { Shape: PartStore.Shape, Size: Vector3, At: CFrame, Shade: number, Neon: boolean }
export type Gem = {
	Parts: { { Part: BasePart, Piece: Piece } },
	Ring: { BasePart },
	Size: number, -- its parts were last made for
}

local GEM = BoardingFxConfig.Gem
local REST = BoardingFxConfig.Colors.RingRest
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

-- 1 tall: a six-sided column that ends in three facets above and below, like quartz. The ends are cubes standing on a
-- corner; seen along that corner a cube is a hexagon, and the column between them is just as wide.
local EDGE = 0.38 -- of the cubes
local APART = 1 - EDGE * math.sqrt(3) -- between their middles

-- An edge of such a cube, `turn` degrees round the upright corner
local function edge(turn: number): Vector3
	local flat = math.sqrt(2 / 3)
	return Vector3.new(math.cos(math.rad(turn)) * flat, 1 / math.sqrt(3), -math.sin(math.rad(turn)) * flat)
end
local ON_CORNER = CFrame.fromMatrix(Vector3.zero, edge(0), edge(120), edge(240))

local PIECES: { Piece } = {}
local function piece(shape: PartStore.Shape, size: Vector3, at: CFrame, shade: number, neon: boolean?)
	local new: Piece = { Shape = shape, Size = size, At = at, Shade = shade, Neon = neon == true }
	table.insert(PIECES, new)
end

piece("Block", Vector3.one * EDGE, CFrame.new(0, APART / 2, 0) * ON_CORNER, 0.4)
piece("Block", Vector3.one * EDGE, CFrame.new(0, -APART / 2, 0) * ON_CORNER, -0.12)
for index = 0, 2 do
	piece(
		"Block",
		Vector3.new(EDGE * math.sqrt(2 / 3), APART, EDGE * math.sqrt(2)),
		CFrame.Angles(0, math.rad(60 * index), 0),
		0.24 - 0.14 * index,
		index == 0 -- one pair of faces glows
	)
end

local Gem = {}

local function shaded(color: Color3, shade: number): Color3
	return if shade >= 0 then color:Lerp(WHITE, shade) else color:Lerp(BLACK, -shade)
end

function Gem.new(color: Color3, ringBits: number, limit: number): Gem
	local gem: Gem = { Parts = {}, Ring = {}, Size = 0 }
	for _, one in PIECES do
		local part = PartStore.Take(one.Shape, Vector3.one, shaded(color, one.Shade), one.Neon, limit)
		if part then
			table.insert(gem.Parts, { Part = part, Piece = one })
		end
	end
	for _ = 1, ringBits do
		local bit = PartStore.Take("Block", Vector3.one, REST, false, limit)
		if bit then
			table.insert(gem.Ring, bit)
		end
	end
	return gem
end

-- `height` in studs
function Gem.Move(gem: Gem, frame: CFrame, height: number)
	local resize = math.abs(height - gem.Size) > gem.Size * 0.015
	if resize then
		gem.Size = height
	end
	for _, one in gem.Parts do
		if resize then
			one.Part.Size = one.Piece.Size * height
		end
		local at = one.Piece.At
		PartStore.Move(one.Part, frame * (at.Rotation + at.Position * height))
	end
end

-- Filled clockwise from the top as seen from in front (the side `frame` looks to). Colours change only when bits do.
function Gem.MoveRing(gem: Gem, frame: CFrame, radius: number, share: number, color: Color3)
	local count = #gem.Ring
	for index, bit in gem.Ring do
		local angle = (index - 0.5) / count * math.pi * 2
		local full = (index - 0.5) / count <= share
		local wide = radius * 2 * math.pi / count * 0.8
		local size = Vector3.new(wide, radius * (if full then 0.24 else 0.15), radius * 0.16)
		if (bit.Size - size).Magnitude > 0.01 * radius then
			bit.Size = size
		end
		local paint = if full then color else REST
		if bit.Color ~= paint then
			bit.Color = paint
			bit.Material = if full then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
		-- Seen from the front, the golem's right (+X) is on the left
		PartStore.Move(
			bit,
			frame * CFrame.new(-math.sin(angle) * radius, math.cos(angle) * radius, 0) * CFrame.Angles(0, 0, angle)
		)
	end
end

function Gem.DropRing(gem: Gem)
	for _, bit in gem.Ring do
		PartStore.Give(bit)
	end
	table.clear(gem.Ring)
end

function Gem.Drop(gem: Gem)
	Gem.DropRing(gem)
	for _, one in gem.Parts do
		PartStore.Give(one.Part)
	end
	table.clear(gem.Parts)
end

Gem.Height = GEM.Units

return Gem
