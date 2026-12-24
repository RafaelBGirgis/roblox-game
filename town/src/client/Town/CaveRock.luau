--!strict
-- The rock inside the golem with the caves the player dug in it, see Shared/Cave.
-- Body units around the cave district's deck, like Deck. Rock fills the room from front to back; corners are rounded, so
-- that nobody sees the cells.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cave = require(Shared.Cave)
local DistrictConfig = require(Shared.Config.DistrictConfig)
local Types = require(Shared.Types)

local Kit = require(script.Parent.Kit)

type DistrictId = Types.DistrictId
export type Look = { Stone: Color3, Dark: Color3, Accent: Color3, Glow: Color3, TownId: number }

local CaveRock = {}

local at, hash = Kit.At, Kit.Hash
local FRONT, BACK = -0.62, 0.62
local MIDDLE, DEEP = (FRONT + BACK) / 2, BACK - FRONT

local function between(seed: number, low: number, high: number): number
	return low + hash(seed) * (high - low)
end

function CaveRock.Draw(b: Kit.Sketch, district: DistrictId, dug: string, look: Look)
	local shape = Cave.Shape(district) :: Cave.Shape
	local cell = shape.Cell
	local columns, rows = shape.Columns, shape.Rows
	local function open(column: number, row: number): boolean
		return Cave.IsOpen(shape, dug, column, row)
	end
	local function x(column: number): number
		return (column - (columns + 1) / 2) * cell.X
	end
	local function y(row: number): number
		return (row - 0.5) * cell.Y
	end
	local wide, high = columns * cell.X, rows * cell.Y
	local night = look.Dark:Lerp(Color3.fromRGB(46, 30, 40), 0.62)
	-- Deeper rock is warmer and darker
	local function stone(row: number, seed: number): Color3
		local depth = 1 - row / rows
		local color = look.Stone:Lerp(Color3.fromRGB(126, 92, 76), 0.18 + depth * 0.4)
		return color:Lerp(if hash(seed) > 0.5 then look.Dark else Color3.new(1, 1, 1), hash(seed + 1) * 0.12)
	end

	-- The back of the caves, and bulges in it
	b:Block(wide, high, 0.03, at(0, high / 2, BACK), night, { Level = 1 })
	for i = 1, 16 do
		local size = between(i * 7, 0.22, 0.44)
		b:Blob(
			size * 1.3,
			size,
			0.22,
			at(between(i * 7 + 1, -0.8, 0.8), between(i * 7 + 2, 0.1, 1.75), BACK),
			night:Lerp(look.Stone, 0.1 + hash(i) * 0.12),
			{ Level = 3 }
		)
	end

	-- Solid rock: every run of cells as one block, joined with the same run above
	local round = {}
	local taken = {}
	for row = 1, rows do
		for column = 1, columns do
			local index = Cave.Cell(shape, column, row)
			if not open(column, row) then
				local left, right = open(column - 1, row), open(column + 1, row)
				local below, above = open(column, row - 1), open(column, row + 1)
				if (left or right) and (below or above) then
					round[index] = true
				end
			end
		end
	end
	for row = 1, rows do
		local column = 1
		while column <= columns do
			local index = Cave.Cell(shape, column, row)
			if open(column, row) or round[index] or taken[index] then
				column += 1
				continue
			end
			local last = column
			while
				last < columns
				and last - column < 4
				and not open(last + 1, row)
				and not round[index + last + 1 - column]
				and not taken[index + last + 1 - column]
			do
				last += 1
			end
			local top = row
			local function clear(r: number): boolean
				for c = column, last do
					local i = Cave.Cell(shape, c, r)
					if open(c, r) or round[i] or taken[i] then
						return false
					end
				end
				return true
			end
			while top < rows and top - row < 2 and clear(top + 1) do
				top += 1
			end
			for r = row, top do
				for c = column, last do
					taken[Cave.Cell(shape, c, r)] = true
				end
			end
			local proud = between(index, 0, 0.05)
			b:Block(
				(last - column + 1) * cell.X + 0.004,
				(top - row + 1) * cell.Y + 0.004,
				DEEP + proud,
				at((x(column) + x(last)) / 2, (y(row) + y(top)) / 2, MIDDLE - proud / 2),
				stone(row, index),
				{ Level = 1 }
			)
			column = last + 1
		end
	end

	for row = 1, rows do
		for column = 1, columns do
			local index = Cave.Cell(shape, column, row)
			local seed = index * 13
			if not open(column, row) then
				if round[index] then
					-- A corner that sticks out into a cave
					b:Drum(
						cell.X * 1.24,
						DEEP + 0.02,
						at(x(column), y(row), MIDDLE, 90, 0, 0),
						stone(row, index),
						{ Level = 1 }
					)
				elseif hash(seed) > 0.55 then
					-- Stones in the face of the rock
					local size = between(seed + 1, 0.8, 1.7) * cell.X
					b:Block(
						size * 1.15,
						size * 0.85,
						0.12,
						at(
							x(column),
							y(row),
							FRONT + 0.015,
							between(seed + 2, -12, 12),
							between(seed + 3, -14, 14),
							between(seed + 4, -25, 25)
						),
						stone(row, seed),
						{ Level = 3 }
					)
				end
				local touches = open(column - 1, row) or open(column + 1, row) or open(column, row - 1) or open(column, row + 1)
				local secret = if touches then Cave.Secret(look.TownId, district, index) else nil
				if secret then
					local color = if secret == "Ore"
						then Color3.fromRGB(255, 196, 84)
						elseif secret == "Spring" then Color3.fromRGB(96, 196, 255)
						elseif secret == "Timber" then Color3.fromRGB(176, 116, 70)
						elseif secret == "Fossil" then Color3.fromRGB(250, 240, 214)
						else Color3.fromRGB(200, 130, 255)
					for i = 0, 2 do
						b:Block(
							0.034,
							0.034,
							0.05,
							at(x(column) - 0.04 + i * 0.04, y(row) + between(seed + i, -0.04, 0.04), FRONT - 0.045, 0, 0, 45),
							color,
							{ Level = 2, Tag = "Lit" }
						)
					end
				end
				continue
			end
			-- Corners of a hollow are filled with a slanting stone
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					if not open(column + sx, row) and not open(column, row + sy) then
						b:Block(
							cell.X * 0.62,
							cell.X * 0.62,
							DEEP,
							at(x(column) + sx * cell.X * 0.5, y(row) + sy * cell.Y * 0.5, MIDDLE, 0, 0, 45),
							stone(row, seed + sx + sy * 3),
							{ Level = 2 }
						)
					end
				end
			end
			if not open(column, row - 1) then
				-- Trodden ground with moss, and things growing at its edge
				b:Blob(
					cell.X * 1.35,
					0.05,
					DEEP,
					at(x(column), y(row) - cell.Y / 2, MIDDLE + 0.02),
					look.Accent:Lerp(Color3.fromRGB(96, 76, 58), between(seed + 5, 0.25, 0.7)),
					{ Level = 2 }
				)
				if hash(seed + 6) > 0.72 then
					local tall = between(seed + 7, 0.05, 0.09)
					local place = at(x(column) + between(seed + 8, -0.04, 0.04), y(row) - cell.Y / 2, FRONT + 0.12)
					b:Drum(0.018, tall, place * at(0, tall / 2, 0), Color3.fromRGB(236, 226, 204), { Level = 3 })
					b:Blob(0.075, 0.045, 0.075, place * at(0, tall, 0), Color3.fromRGB(92, 232, 206), { Level = 3, Tag = "Lit" })
				end
			end
			if not open(column, row + 1) and hash(seed + 9) > 0.45 then
				-- Stalactites and roots
				local long = between(seed + 10, 0.05, 0.12)
				local z = between(seed + 11, -0.35, 0.4)
				local top = y(row) + cell.Y / 2
				b:Block(0.05, long, 0.05, at(x(column), top - long / 2 + 0.01, z, 0, 40, 0), stone(row, seed + 12), { Level = 3 })
				b:Block(0.026, long * 0.8, 0.026, at(x(column), top - long * 1.1, z, 0, 40, 0), stone(row, seed + 12), { Level = 3 })
			end
		end
	end
end

return table.freeze(CaveRock)
