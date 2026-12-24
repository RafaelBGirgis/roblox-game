--!strict
-- The kingdom's wall and the bridges over its moat. There are many of these, so they are made of very few parts.
local Ctx = require(script.Parent.Ctx)

type C = Ctx.Ctx
local at, v = Ctx.At, Vector3.new

local HEIGHT, THICK = 1.4, 0.6

local Walls = {}

function Walls.Run(ctx: C, length: number)
	if ctx.Rank == 1 then
		ctx:Block("Wall", v(length, HEIGHT + 0.2, THICK), at(0, HEIGHT / 2 + 0.1, 0), "Stone")
		return
	end
	ctx:Block("Wall", v(length, HEIGHT, THICK), at(0, HEIGHT / 2, 0), "Stone")
	if ctx.Rank == 2 then
		ctx:Block("Coping", v(length, 0.2, THICK + 0.16), at(0, HEIGHT + 0.1, 0), "StoneLight")
		return
	end
	ctx:Block("Foot", v(length, 0.24, THICK + 0.18), at(0, 0.12, 0), "StoneDark")
	ctx:Block("Coping", v(length, 0.14, THICK + 0.16), at(0, HEIGHT, 0), "StoneLight")
	for i = 1, length do
		ctx:Block("Merlon", v(0.52, 0.3, THICK + 0.1), at(i - length / 2 - 0.5, HEIGHT + 0.2, 0), "StoneLight")
	end
end

function Walls.Cell(ctx: C, mask: number)
	local back, right, front, left =
		bit32.btest(mask, 1), bit32.btest(mask, 2), bit32.btest(mask, 4), bit32.btest(mask, 8)
	local along, across = left and right, back and front
	if along ~= across and not (along and (back or front)) and not (across and (left or right)) then
		ctx:In(at(0, 0, 0, 0, if along then 0 else 90), function()
			Walls.Run(ctx, 1)
		end)
		return
	end
	-- Corners, ends and crossings get a round turret; short arms join it to its neighbours
	if ctx.Rank == 1 then
		ctx:Block("Turret", v(0.8, HEIGHT + 0.5, 0.8), at(0, HEIGHT / 2 + 0.25, 0), "Stone")
	else
		ctx:Cylinder("Turret", v(0.94, HEIGHT + 0.4, 0.94), at(0, HEIGHT / 2 + 0.2, 0), "Stone")
	end
	-- A pair that lies in one line is one part
	if along or left or right then
		local from, to = if left then -0.5 else 0, if right then 0.5 else 0
		ctx:Block("Arm", v(to - from, HEIGHT + 0.06, THICK), at((from + to) / 2, HEIGHT / 2 + 0.03, 0), "Stone")
	end
	if ctx.Rank == 1 then
		return
	end
	if across or back or front then
		local from, to = if front then -0.5 else 0, if back then 0.5 else 0
		ctx:Block("Arm", v(THICK, HEIGHT + 0.06, to - from), at(0, HEIGHT / 2 + 0.03, (from + to) / 2), "Stone")
	end
	if ctx.Rank == 3 then
		ctx:Cylinder("Rim", v(0.99, 0.16, 0.99), at(0, HEIGHT + 0.38, 0), "StoneDark")
		ctx:Ball("Cap", v(0.92, 0.9, 0.92), at(0, HEIGHT + 0.42, 0), "RoofRed")
	end
end

function Walls.Bridge(ctx: C)
	ctx:Block("Deck", v(0.96, 0.16, 1), at(0, 0.04, 0), if ctx.Rank == 3 then "WoodLight" else "Wood")
	if ctx.Rank == 1 then
		return
	end
	for _, side in { -1, 1 } do
		ctx:Block("Rail", v(0.14, 0.3, 1), at(side * 0.43, 0.2, 0), "Stone")
		if ctx.Rank == 3 then
			ctx:Ball("Post", v(0.26, 0.5, 0.26), at(side * 0.43, 0.32, 0), "StoneLight")
		end
	end
	if ctx.Rank == 3 then
		ctx:Block("Plank", v(0.72, 0.03, 0.2), at(0, 0.13, -0.25), "Wood")
		ctx:Block("Plank", v(0.72, 0.03, 0.2), at(0, 0.13, 0.25), "Wood")
	end
end

return table.freeze(Walls)
