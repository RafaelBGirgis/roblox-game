--!strict
-- A geode: crystals of several sizes that grow inwards from the edges, out of the rock where it still stands, from the
-- floor and the ceiling where it is dug. Some of them shine.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InnerStyle = require(ReplicatedStorage:WaitForChild("Shared").Config.InnerStyle)
local InnerTypes = require(script.Parent.InnerTypes)
local Kit = require(script.Parent.Parent.Parent.Town.Kit)

local COLORS = { InnerStyle.Colors.Violet, InnerStyle.Colors.Pink, InnerStyle.Colors.Ice }
local WHITE = Color3.new(1, 1, 1)
local MOST = { 1, 4, 8, 12 }
-- Length and thickness in cells: the great one, three large, four middle, four small
local LONG = { 1.5, 1.1, 0.8, 0.5 }
local THICK = { 0.46, 0.34, 0.26, 0.18 }

type Grows = { C: number, R: number, Order: number }

local function draw(b: Kit.Sketch, room: InnerTypes.Room)
	local cell, seed = room.Cell, room.Seed
	local midC, midR = (room.Wide + 1) / 2, (room.High + 1) / 2
	local function hash(n: number): number
		return Kit.Hash(seed + n)
	end
	-- Where a crystal may grow: everywhere but behind a building. The middle first, then in an order of the place's own.
	local cells: { Grows } = {}
	for row = 1, room.High do
		for column = 1, room.Wide do
			if room.Free(column, row) or not room.Dug(column, row) then
				local middle = column == math.round(midC) and row == math.round(midR)
				table.insert(cells, { C = column, R = row, Order = if middle then -1 else hash(row * 7 + column) })
			end
		end
	end
	table.sort(cells, function(one: Grows, two: Grows): boolean
		return one.Order < two.Order
	end)
	local count = #cells
	if count == 0 then
		-- All built over: one small crystal looks out of the rock above
		b:Block(
			cell * 0.3,
			cell * 0.7,
			cell * 0.3,
			room.Spot(midC, room.High + 0.3) * Kit.At(0, 0, 0, -60, 0, 20),
			COLORS[1],
			{ Level = 1, Tag = "Lit" }
		)
		return
	end
	for i = 1, MOST[math.clamp(room.Level, 1, 4)] do
		local size = if i == 1 then 1 elseif i <= 4 then 2 elseif i <= 8 then 3 else 4
		local at = cells[(i - 1) % count + 1]
		local again = (i - 1) // count -- how many crystals share the cell already
		local n = i * 13
		local long = LONG[size] * (0.85 + hash(n) * 0.3)
		local thick = THICK[size] * (0.85 + hash(n + 1) * 0.3)
		-- Out towards the edge of the place, so that they grow inwards
		local outC, outR = at.C - midC, at.R - midR
		local jx = outC * 0.22 + (hash(n + 2) - 0.5) * (if again > 0 then 0.7 else 0.4)
		local jy = outR * 0.22 + (hash(n + 3) - 0.5) * (if again > 0 then 0.7 else 0.4)
		local place: CFrame
		local stands = room.Dug(at.C, at.R) and (at.R == 1 or not room.Dug(at.C, at.R - 1))
		local hangs = room.Dug(at.C, at.R) and not stands and (at.R == room.High or not room.Dug(at.C, at.R + 1))
		if stands or hangs then
			-- From the floor, or from the ceiling; leaning to the middle. Tall only where there is room for it.
			local beyond = if stands then at.R + 1 else at.R - 1
			if not room.Free(at.C, beyond) then
				long = math.min(long, 0.8)
			end
			local depth = if i == 1 then 0.3 else 0.18 + hash(n + 4) * 0.55
			local lean = outC * 22 + (hash(n + 5) - 0.5) * 30
			if hangs then
				place = room.Floor(at.C + jx, at.R + 1, depth) * Kit.At(0, -0.004, 0, 10, 0, 180 - lean)
			else
				place = room.Floor(at.C + jx, at.R, depth) * Kit.At(0, 0, 0, -10, 0, lean)
			end
		else
			-- Out of the rock or of the wall behind, towards the middle and the viewer
			local toC, toR = midC - at.C - jx, midR - at.R - jy
			local turn = if math.abs(toC) + math.abs(toR) < 0.15
				then (hash(n + 6) - 0.5) * 120
				else math.deg(math.atan2(-toC, toR)) + (hash(n + 6) - 0.5) * 30
			place = room.Spot(at.C + jx, at.R + jy)
				* Kit.At(0, 0, 0, 0, 0, turn)
				* Kit.At(0, 0, 0, -42 - hash(n + 7) * 22)
		end
		local shines = i == 1 or hash(n + 8) > 0.45
		local color = COLORS[(math.floor(hash(n + 9) * 3) + i) % 3 + 1]
		b:Block(
			thick * cell,
			long * cell,
			thick * cell,
			place * Kit.At(0, long * cell * 0.36, 0, 0, 45, 0),
			if shines then color:Lerp(WHITE, 0.12) else color:Lerp(room.Kind.Stone, 0.18),
			if shines then { Level = 1, Tag = "Lit" } else { Level = 1, Material = Enum.Material.Glass }
		)
	end
end

return table.freeze({ Draw = draw }) :: InnerTypes.Place
