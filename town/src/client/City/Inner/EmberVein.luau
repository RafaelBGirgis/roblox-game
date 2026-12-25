--!strict
-- The ember vein: a crooked crack of glowing lava in dark crust, through every cell of the place, brightest in the middle.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InnerStyle = require(ReplicatedStorage:WaitForChild("Shared").Config.InnerStyle)
local InnerTypes = require(script.Parent.InnerTypes)
local Kit = require(script.Parent.Parent.Parent.Town.Kit)

local at, hash = Kit.At, Kit.Hash
local COLORS = InnerStyle.Colors
local L1: Kit.Options = { Level = 1 }
local LIT: Kit.Options = { Level = 1, Tag = "Lit" }

local function draw(b: Kit.Sketch, room: InnerTypes.Room)
	local cell, seed, level = room.Cell, room.Seed, room.Level
	local wide = room.Wide
	-- Rock, or a hollow without a building
	local function can(column: number, row: number): boolean
		return room.Free(column, row) or not room.Dug(column, row)
	end
	local function heat(column: number): number
		return math.clamp(1 - math.abs(column - (wide + 1) / 2) / (wide / 2), 0, 1)
	end

	-- Far away: one glowing bar over the longest run of cells that look alike
	if level == 1 then
		local best, bestRow, bestFrom = 0, 1, 1
		for row = 1, room.High do
			local from = 1
			for column = 1, wide + 1 do
				local same = column <= wide
					and can(column, row)
					and can(from, row)
					and room.Dug(column, row) == room.Dug(from, row)
				if not same then
					local long = if can(from, row) then column - from else 0
					if long > best then
						best, bestRow, bestFrom = long, row, from
					end
					from = column
				end
			end
		end
		if best > 0 then
			local spot = room.Spot(bestFrom + (best - 1) / 2, bestRow)
			local turn = if best > 1 then (hash(seed) - 0.5) * 16 else 40
			b:Block(best * cell * 0.92, cell * 0.36, 0.01, spot * at(0, 0, -0.004, 0, 0, turn), COLORS.Lava, LIT)
		end
		return
	end

	-- The vein goes up and down between the edges of the columns; heights are in rows
	local up = hash(seed) < 0.5
	local heights: { number } = {}
	for i = 0, wide do
		local high = if (i % 2 == 0) == up then 2.28 else 0.72
		heights[i] = high + (hash(seed + i * 3) - 0.5) * 0.36
	end
	-- One stretch of it in column `column`, between the heights `from` and `to`, on what one sees in `row`
	local function stretch(column: number, row: number, from: number, to: number)
		local y1, y2 = heights[column - 1], heights[column]
		local low, top = math.min(y1, y2), math.max(y1, y2)
		from, to = math.max(from, low), math.min(to, top)
		local x1 = (from - y1) / (y2 - y1) - 0.5
		local x2 = (to - y1) / (y2 - y1) - 0.5
		local dx, dy = (x2 - x1) * cell, (to - from) * cell
		local hot = heat(column)
		local spot = room.Spot(column, row) * at((x1 + x2) / 2 * cell, ((from + to) / 2 - row - 0.5 + 1) * cell, -0.006)
		b:Block(
			math.sqrt(dx * dx + dy * dy) + 0.008,
			0.012 + hot * 0.008,
			0.009,
			spot * at(0, 0, 0, 0, 0, math.deg(math.atan2(dy, dx))),
			COLORS.Lava:Lerp(COLORS.LavaHot, hot * 0.85),
			LIT
		)
	end
	for column = 1, wide do
		local low, top = can(column, 1), can(column, 2)
		if level < 4 and low and top and room.Dug(column, 1) == room.Dug(column, 2) then
			stretch(column, 1, 0, 3)
		elseif level < 4 then
			-- One of the two: the rock's face first, it is nearer
			local row = if low and (not room.Dug(column, 1) or not top) then 1 elseif top then 2 else 0
			if row > 0 then
				stretch(column, row, row - 0.5, row + 0.5)
			end
		else
			if low then
				stretch(column, 1, 0, 1.5)
			end
			if top then
				stretch(column, 2, 1.5, 3)
			end
		end
	end
	if level < 3 then
		return
	end

	-- The crust behind it, one patch for each half
	local half = wide // 2
	for side = 0, 1 do
		local first = side * half + 1
		local last = if side == 0 then half else wide
		-- On what most of its cells show; the rock's face is nearer
		local hollows, rocks = 0, 0
		for column = first, last do
			for row = 1, room.High do
				if room.Free(column, row) then
					hollows += 1
				elseif not room.Dug(column, row) then
					rocks += 1
				end
			end
		end
		local hollow = hollows > rocks
		local c1, c2, r1, r2 = 99, 0, 99, 0
		for column = first, last do
			for row = 1, room.High do
				if can(column, row) and room.Dug(column, row) == hollow then
					c1, c2 = math.min(c1, column), math.max(c2, column)
					r1, r2 = math.min(r1, row), math.max(r2, row)
				end
			end
		end
		if c2 > 0 then
			local spot = room.Spot((c1 + c2) / 2, r1) * at(0, (r2 - r1) / 2 * cell, -0.001)
			b:Blob(
				(c2 - c1 + 1) * cell * 1.12,
				(r2 - r1 + 1) * cell * 1.05,
				0.008,
				spot * at(0, 0, 0, 0, 0, (hash(seed + side) - 0.5) * 8),
				COLORS.Crust,
				L1
			)
		end
	end

	-- Glowing lumps: fallen onto the floor, or stuck in the rock where the vein bends
	local lumps = 0
	for i = 0, wide - 1 do
		local column = (i + (hash(seed + 9) * wide) // 1) % wide + 1
		if lumps < 2 and room.Free(column, 1) then
			lumps += 1
			local size = 0.014 + hash(seed + column) * 0.006
			local spot = room.Floor(column, 1, 0.25 + hash(seed + column * 5) * 0.5)
			b:Ball(size, spot * at((hash(seed + column * 7) - 0.5) * cell * 0.5, size * 0.3, 0), COLORS.LavaHot, LIT)
		end
	end
	for i = 1, wide - 1 do
		local row = if heights[i] > 1.5 then 2 else 1
		if lumps < 2 and can(i, row) and can(i + 1, row) and room.Dug(i, row) == room.Dug(i + 1, row) then
			lumps += 1
			local spot = room.Spot(i + 0.5, row) * at(0, (heights[i] - row - 0.5 + 1) * cell, -0.006)
			b:Ball(0.02, spot, COLORS.LavaHot, LIT)
		end
	end
end

return table.freeze({ Draw = draw }) :: InnerTypes.Place
