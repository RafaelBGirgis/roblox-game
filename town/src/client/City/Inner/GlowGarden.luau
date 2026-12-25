--!strict
-- Glow garden: glowing mushrooms of different heights on moss, on the floor of the cells that are free; smaller ones on
-- the wall behind them and out of the face of the rock where it is not dug yet. Teal and blue.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InnerStyle = require(ReplicatedStorage:WaitForChild("Shared").Config.InnerStyle)
local InnerTypes = require(script.Parent.InnerTypes)
local Kit = require(script.Parent.Parent.Parent.Town.Kit)

local at, hash = Kit.At, Kit.Hash
local COLORS = InnerStyle.Colors
local MOST = { 1, 4, 8, 12 }
local LIT: Kit.Options = { Level = 1, Tag = "Lit" }
local PLAIN: Kit.Options = { Level = 1 }

type Cell = { Column: number, Row: number, Seed: number, Order: number }

local function draw(b: Kit.Sketch, room: InnerTypes.Room)
	local cell = room.Cell
	local free: { Cell }, rock: { Cell } = {}, {}
	for row = 1, room.High do
		for column = 1, room.Wide do
			local seed = room.Seed + row * 16 + column
			local one: Cell = { Column = column, Row = row, Seed = seed, Order = hash(seed) }
			if room.Free(column, row) then
				table.insert(free, one)
			elseif not room.Dug(column, row) then
				table.insert(rock, one)
			end
		end
	end
	local function earlier(p: Cell, q: Cell): boolean
		return p.Order < q.Order
	end
	table.sort(free, earlier)
	table.sort(rock, earlier)

	local left = MOST[room.Level]
	local function cap(seed: number): Color3
		local color = if hash(seed + 0.3) < 0.55 then COLORS.Cap else COLORS.CapBlue
		return color:Lerp(Color3.new(1, 1, 1), hash(seed + 0.6) * 0.15)
	end

	if room.Level == 1 then
		local one = free[1]
		if one then
			b:Blob(
				cell * 0.95,
				cell * 0.6,
				cell * 0.95,
				room.Floor(one.Column, one.Row, 0.3) * at(0, cell * 0.4, 0),
				COLORS.Cap,
				LIT
			)
		elseif rock[1] then
			b:Ball(cell * 0.9, room.Spot(rock[1].Column, rock[1].Row), COLORS.Cap, LIT)
		end
		return
	end

	-- On the floor: a stem and a cap, as long as there are two parts left; else a cap sitting low
	local function mushroom(one: Cell, size: number)
		local seed = one.Seed
		local wide = (0.45 + hash(seed + 1) * 0.35) * size
		local high = (0.28 + hash(seed + 2) * 0.36) * size
		if left < 2 then
			high = 0.12
		end
		local floor = room.Floor(one.Column, one.Row, 0.1 + hash(seed + 3) * 0.4)
			* at((hash(seed + 4) - 0.5) * (1 - wide) * cell, 0, 0, 0, 0, (hash(seed + 5) - 0.5) * 16)
		if left >= 2 then
			left -= 1
			b:Drum(wide * 0.3 * cell, high * cell, floor * at(0, high * cell / 2, 0), COLORS.Stem, PLAIN)
		end
		left -= 1
		b:Blob(wide * cell, wide * 0.55 * cell, wide * cell, floor * at(0, high * cell, 0), cap(seed), LIT)
	end
	-- Out of the rock, or on the wall of a dug cell: a cap that looks out of the stone, tipped upwards
	local function knob(one: Cell, size: number, lift: number)
		local seed = one.Seed
		local wide = (0.34 + hash(seed + 6) * 0.26) * size * cell
		local place =
			room.Spot(one.Column + (hash(seed + 7) - 0.5) * 0.5, one.Row + lift + (hash(seed + 8) - 0.5) * 0.4)
		left -= 1
		b:Blob(
			wide,
			wide * 0.75,
			wide,
			place * at(0, 0, -wide * 0.12, -30, 0, (hash(seed + 9) - 0.5) * 30),
			cap(seed + 2),
			LIT
		)
	end
	local function moss(one: Cell)
		left -= 1
		b:Blob(
			cell * (0.85 + hash(one.Seed + 10) * 0.2),
			0.007,
			0.05 + hash(one.Seed + 11) * 0.04,
			room.Floor(one.Column, one.Row, 0.32) * at(0, 0.0005, 0),
			COLORS.Moss:Lerp(COLORS.Cap, hash(one.Seed + 12) * 0.15),
			PLAIN
		)
	end

	for index = 1, 12 do
		local ground, stone = free[index], rock[index]
		if ground == nil and stone == nil then
			break
		end
		if ground and left > 0 then
			mushroom(ground, if index == 1 then 1.15 else 1)
		end
		if stone and left > 0 then
			knob(stone, 1, 0)
		end
		if ground and left > 0 then
			moss(ground)
		end
		if ground and index > 1 and left > 0 then
			knob(ground, 0.8, 0.12)
		end
	end
	-- Still some to spare: a second, smaller mushroom where the first ones stand
	for index = 1, #free do
		if left < 2 then
			break
		end
		local one = free[index]
		mushroom({ Column = one.Column, Row = one.Row, Seed = one.Seed + 40, Order = 0 }, 0.7)
	end
	for index = 1, #rock do
		if left < 1 or #free > 0 then
			break
		end
		local one = rock[index]
		knob({ Column = one.Column, Row = one.Row, Seed = one.Seed + 40, Order = 0 }, 0.7, 0)
	end
end

return table.freeze({ Draw = draw }) :: InnerTypes.Place
