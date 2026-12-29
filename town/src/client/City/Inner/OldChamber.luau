--!strict
-- A room somebody left long ago: a cold fireplace in the wall, drawings on the wall (one is the golem), pillars in the
-- corners and a few coins. All of it keeps to the wall and the corners, the room is for building in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InnerStyle = require(ReplicatedStorage:WaitForChild("Shared").Config.InnerStyle)
local InnerTypes = require(script.Parent.InnerTypes)
local Kit = require(script.Parent.Parent.Parent.Town.Kit)

local at, hash = Kit.At, Kit.Hash
local COLORS = InnerStyle.Colors
local SOOT = Color3.fromRGB(34, 28, 32)
local CHALK = Color3.fromRGB(244, 226, 190) -- the drawings: the red paint does not show on a warm wall
local ONE: Kit.Options = table.freeze({ Level = 1 }) :: any
local LIT: Kit.Options = table.freeze({ Level = 1, Tag = "Lit" }) :: any

local function draw(b: Kit.Sketch, room: InnerTypes.Room)
	local level, cell, seed = room.Level, room.Cell, room.Seed
	local free = room.Free
	local drawn = 0

	-- The fireplace stands between two columns of the bottom rows; the first place of three where nobody has built
	local first = 2 + (hash(seed) * 3) // 1
	local hearth: number? = nil
	for try = 0, 2 do
		local c = 2 + (first - 2 + try) % 3
		if free(c, 1) and free(c + 1, 1) and free(c, 2) and free(c + 1, 2) then
			hearth = c
			break
		end
	end
	if hearth then
		local wide, high = cell * (1.6 + hash(seed + 1) * 0.2), cell * 1.4
		local spot = room.Spot(hearth + 0.5, 1) * at((hash(seed + 2) - 0.5) * cell * 0.3, high / 2 - cell / 2, 0)
		b:Block(wide, high, 0.034, spot * at(0, 0, -0.012), COLORS.OldStone, ONE)
		drawn += 1
		if level >= 2 then
			b:Block(wide * 0.56, high * 0.62, 0.03, spot * at(0, -high * 0.19, -0.017), SOOT, ONE)
			b:Block(wide * 1.22, cell * 0.2, 0.046, spot * at(0, high / 2, -0.016), COLORS.Hearth, ONE)
		end
	end

	-- The drawings are on the side with more wall
	local right = (hearth or first) <= 3
	local c1 = if right then 5 else 1
	if level >= 2 and free(c1, 2) and free(c1 + 1, 2) and free(c1, 3) and free(c1 + 1, 3) then
		-- The golem: a body, broad shoulders, a small head and its light
		local spot = room.Spot(c1 + 0.5 + (hash(seed + 3) - 0.5) * 0.2, 2.1)
			* at(0, 0, -0.002, 0, 0, (hash(seed + 4) - 0.5) * 12)
		local paint = CHALK
		local unit = cell * 1.35
		b:Block(unit * 0.56, unit * 0.72, 0.004, spot * at(0, -unit * 0.14, 0), paint, ONE)
		drawn += 1
		if level >= 3 then
			b:Block(unit * 1.16, unit * 0.3, 0.004, spot * at(0, unit * 0.2, 0), paint, ONE)
			b:Block(unit * 0.3, unit * 0.26, 0.004, spot * at(0, unit * 0.46, 0), paint, ONE)
		end
		if level >= 4 then
			b:Block(unit * 0.2, unit * 0.2, 0.004, spot * at(0, unit * 0.02, -0.002, 0, 0, 45), room.Kind.Glow, LIT)
		end
	end

	-- Pillars in the corners, as high as the room is free there
	if level >= 3 then
		for side = 0, 1 do
			local c = if side == 0 then 1 else room.Wide
			local rows = 0
			while rows < room.High and free(c, rows + 1) do
				rows += 1
			end
			if rows >= 2 then
				local x = c + (if side == 0 then -0.26 else 0.26)
				b:Drum(
					cell * (0.42 + hash(seed + 5 + side) * 0.1),
					rows * cell,
					room.Spot(x, (rows + 1) / 2) * at(0, 0, -0.006),
					COLORS.OldStone,
					ONE
				)
				drawn += 1
			end
		end
	end

	if level >= 4 then
		-- A sun on the other side of the fire
		local c2 = if right then 1.5 + hash(seed + 7) * 0.4 else 5.5 - hash(seed + 7) * 0.4
		local r2 = 2.4 + hash(seed + 8) * 0.3
		if free(math.round(c2), 2) and free(math.round(c2), 3) then
			b:Drum(cell * 0.5, 0.004, room.Spot(c2, r2) * at(0, 0, -0.002, 90, 0, 0), CHALK:Lerp(COLORS.Coin, 0.5), ONE)
			drawn += 1
		end
		-- Coins in the corner by the drawing
		local c3 = if right then 5.9 - hash(seed + 9) * 0.5 else 1.1 + hash(seed + 9) * 0.5
		if free(math.round(c3), 1) then
			local floor = room.Floor(c3, 1, 0.74)
			b:Drum(cell * 0.3, cell * 0.24, floor * at(0, cell * 0.12, 0), COLORS.Coin, ONE)
			b:Drum(
				cell * 0.3,
				cell * 0.07,
				floor
					* at(
						if right then -cell * 0.3 else cell * 0.3,
						cell * 0.06,
						-cell * 0.14,
						0,
						0,
						if right then 24 else -24
					),
				COLORS.Coin,
				ONE
			)
			drawn += 2
		end
	end

	if drawn == 0 and level >= 2 then
		-- Built over or filled in nearly everywhere: one worked stone where there still is room
		for row = 1, room.High do
			for column = 1, room.Wide do
				if free(column, row) or not room.Dug(column, row) then
					b:Block(
						cell * 0.8,
						cell * 0.5,
						0.02,
						room.Spot(column, row) * at(0, 0, -0.004),
						COLORS.OldStone,
						ONE
					)
					return
				end
			end
		end
	end
end

return table.freeze({ Draw = draw }) :: InnerTypes.Place
