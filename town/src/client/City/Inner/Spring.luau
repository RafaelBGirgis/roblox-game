--!strict
-- The hidden spring: water runs out of a cleft over wet stone into a pool with a stone rim. Where the rock still stands
-- the water trickles down its face.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InnerStyle = require(ReplicatedStorage:WaitForChild("Shared").Config.InnerStyle)
local InnerTypes = require(script.Parent.InnerTypes)
local Kit = require(script.Parent.Parent.Parent.Town.Kit)

local at, hash = Kit.At, Kit.Hash
local COLORS = InnerStyle.Colors
local CLEFT = Color3.fromRGB(30, 36, 50)
local RIM = Color3.fromRGB(128, 132, 140)
local MOST = { 1, 4, 8, 12 }
local L1: Kit.Options = { Level = 1 }

local function draw(b: Kit.Sketch, room: InnerTypes.Room)
	local cell, seed = room.Cell, room.Seed
	-- Rock, or a hollow without a building
	local function can(column: number, row: number): boolean
		return column >= 1
			and column <= room.Wide
			and row >= 1
			and row <= room.High
			and (room.Free(column, row) or not room.Dug(column, row))
	end
	local function free(column: number): boolean
		return column >= 1 and column <= room.Wide and room.Free(column, 1)
	end

	-- The column the water comes down in
	-- mostly the middle: the sides of a hollow hide its corners
	local first = if hash(seed) < 0.7 then (room.Wide + 1) // 2 else 1 + (hash(seed + 6) * room.Wide) // 1
	local c: number? = nil
	for need = 2, 1, -1 do
		for i = 0, room.Wide - 1 do
			local column = (first + i - 1) % room.Wide + 1
			local count = (if can(column, 1) then 1 else 0) + (if can(column, 2) then 1 else 0)
			if c == nil and count >= need then
				c = column
			end
		end
	end

	-- The pools: runs of free cells in the bottom row, the one under the water first
	local runs: { { number } } = {}
	local column = 1
	while column <= room.Wide do
		if free(column) then
			local last = column
			while free(last + 1) do
				last += 1
			end
			if c and column <= c and c <= last then
				table.insert(runs, 1, { column, last })
			else
				table.insert(runs, { column, last })
			end
			column = last + 1
		else
			column += 1
		end
	end

	local todo: { () -> () } = {}
	local function pool(index: number)
		local run = runs[index]
		if run == nil then
			return
		end
		local middle = (run[1] + run[2]) / 2
		local long = (run[2] - run[1] + 1) * cell
		local deep = math.abs(room.Floor(middle, 1, 1).Z - room.Floor(middle, 1, 0).Z)
		local turn = (hash(seed + index * 7) - 0.5) * 16
		local spot = room.Floor(middle, 1, 0.5)
		table.insert(todo, if index == 1 then 1 else #todo + 1, function()
			b:Blob(long * 0.8, 0.012, deep * 0.8, spot * at(0, 0.003, 0, 0, turn, 0), COLORS.Water, L1)
		end)
		table.insert(todo, function()
			b:Blob(long * 0.98, 0.008, deep * 0.96, spot * at(0, 0.001, 0, 0, turn, 0), RIM, L1)
		end)
	end

	if c then
		local dx = (hash(seed + 1) - 0.5) * 0.36 * cell
		local up, down = can(c, 2), can(c, 1)
		-- Out of standing rock above a hollow the water falls in front of it
		local curtain = up and down and room.Free(c, 1) and not room.Dug(c, 2)
		local high = if up then room.Spot(c, 2) * at(dx, 0, 0) else room.Spot(c, 1) * at(dx, 0, 0)
		local low = if curtain then high * at(0, -cell, 0) else room.Spot(c, 1) * at(dx, 0, 0)
		local lean = (hash(seed + 2) - 0.5) * 10
		if up then
			table.insert(todo, function()
				b:Block(
					0.02,
					cell * 0.86,
					0.007,
					high * at(0, -0.09 * cell, -0.006, 0, 0, lean * 0.3),
					COLORS.Water,
					L1
				)
			end)
			table.insert(todo, function()
				b:Blob(cell * 1.05, cell * 1.1, 0.008, high * at(0, -0.02 * cell, -0.001, 0, 0, lean), COLORS.Wet, L1)
			end)
		end
		pool(1)
		local foot: CFrame
		if down then
			local long = if up then cell else cell * 0.8
			table.insert(todo, if up then #todo + 1 else 1, function()
				b:Block(0.02, long, 0.007, low * at(0, (long - cell) / 2, -0.006), COLORS.Water, L1)
			end)
			if room.Free(c, 1) then
				foot = room.Floor(c, 1, if curtain then 0.04 else 0.95) * at(dx, 0.007, 0)
				table.insert(todo, function()
					b:Blob(0.036, 0.014, 0.032, foot, COLORS.Foam, L1)
				end)
			else
				foot = low * at(0, -0.4 * cell, -0.008)
				table.insert(todo, function()
					b:Blob(0.03, 0.014, 0.012, foot, COLORS.Foam, L1)
				end)
			end
		end
		table.insert(todo, function()
			local y = if up then 0.34 else 0.3
			b:Blob(0.03, 0.017, 0.012, high * at(0, y * cell, -0.004, 0, 0, lean * 2), CLEFT, L1)
		end)
		pool(2)
		if down and not curtain then
			table.insert(todo, function()
				b:Blob(cell * 1.1, cell * 0.95, 0.008, low * at(0, 0, -0.001, 0, 0, -lean), COLORS.Wet, L1)
			end)
		end
	else
		pool(1)
		pool(2)
	end
	-- Foam on the pool and a stone of its rim
	local run = runs[1]
	if run then
		local middle = (run[1] + run[2]) / 2
		local long = (run[2] - run[1] + 1) * cell
		table.insert(todo, function()
			local spot = room.Floor(middle, 1, 0.3 + hash(seed + 3) * 0.3)
			b:Blob(
				0.022,
				0.006,
				0.03,
				spot * at((hash(seed + 4) - 0.5) * long * 0.4, 0.008, 0, 0, 30, 0),
				COLORS.Foam,
				L1
			)
		end)
		table.insert(todo, function()
			local spot = room.Floor(middle, 1, 0.07)
			b:Ball(0.017, spot * at((hash(seed + 5) - 0.5) * long * 0.6, 0.004, 0), RIM:Lerp(room.Kind.Stone, 0.3), L1)
		end)
	end

	for i = 1, math.min(#todo, MOST[room.Level]) do
		todo[i]()
	end
end

return table.freeze({ Draw = draw }) :: InnerTypes.Place
