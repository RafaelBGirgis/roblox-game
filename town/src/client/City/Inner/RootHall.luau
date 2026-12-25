--!strict
-- Roots thick as towers that run from top to bottom through rock and hollow and hold the hall up, with a few leaves.
-- Where the rock still stands they lie in its face; in a hollow they stand free; behind a building there is none.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InnerStyle = require(ReplicatedStorage:WaitForChild("Shared").Config.InnerStyle)
local InnerTypes = require(script.Parent.InnerTypes)
local Kit = require(script.Parent.Parent.Parent.Town.Kit)

local at, hash = Kit.At, Kit.Hash
local COLORS = InnerStyle.Colors
local ONE: Kit.Options = table.freeze({ Level = 1 }) :: any

-- Roots and leaves at most, by level
local ROOTS = { 1, 3, 6, 8 }
local LEAVES = { 0, 1, 2, 4 }

-- A stretch of one root over rows in which it is all in the rock or all in the hollow
type Run = { Root: number, From: number, To: number, Rock: boolean }

local function draw(b: Kit.Sketch, room: InnerTypes.Room)
	local level, cell, seed = room.Level, room.Cell, room.Seed
	local wide, high = room.Wide, room.High

	-- Three thick roots and two thin ones that cross them. `x` is the column in the middle row, `lean` columns per row.
	local roots: { { X: number, Lean: number, Thick: number } } = {}
	for i = 1, 5 do
		local thick = i <= 3
		local x = if thick
			then 0.9 + (i - 1) * (wide - 0.8) / 3 + hash(seed + i) * 0.7
			else 1.6 + (i - 4) * 1.5 + hash(seed + i) * 0.8
		local lean = if thick
			then (hash(seed + i * 7) - 0.5) * 0.5
			else (if i == 4 then 0.7 else -0.7) + (hash(seed + i * 7) - 0.5) * 0.3
		table.insert(roots, {
			X = x,
			Lean = lean,
			Thick = cell * (if thick then 0.62 + hash(seed + i * 3) * 0.24 else 0.3),
		})
	end
	local middle = (high + 1) / 2
	local function column(root: number, row: number): number
		return math.clamp(roots[root].X + roots[root].Lean * (row - middle), 0.75, wide + 0.25)
	end

	local runs: { Run } = {}
	for root = 1, 5 do
		local from, state = 0, 0 -- 0 nothing, 1 rock, 2 hollow
		for row = 1, high + 1 do
			local c = math.round(column(root, row))
			local now = if row > high then 0 elseif not room.Dug(c, row) then 1 elseif room.Free(c, row) then 2 else 0
			if now ~= state then
				if state ~= 0 then
					table.insert(runs, { Root = root, From = from, To = row - 1, Rock = state == 1 })
				end
				from, state = row, now
			end
		end
	end
	-- The longest first, thick before thin, the middle one before the others
	local function worth(run: Run): number
		return (run.To - run.From) * 100
			+ (if run.Root <= 3 then 50 else 0)
			+ (if run.Root == 2 then 5 else 0)
			- run.Root
	end
	table.sort(runs, function(p: Run, q: Run): boolean
		local a, c = worth(p), worth(q)
		return if a ~= c then a > c else p.From < q.From
	end)

	local leaves = LEAVES[level]
	for index, run in runs do
		if index > ROOTS[level] then
			break
		end
		local root = roots[run.Root]
		local rows = run.To - run.From + 1
		local row = (run.From + run.To) / 2
		-- Clamped at the sides, so the lean is taken from where the ends really are
		local low, top = column(run.Root, run.From - 0.5), column(run.Root, run.To + 0.5)
		local turn = -math.deg(math.atan2((top - low) * cell, rows * cell))
		local spot = room.Spot((low + top) / 2, row)
		local z: number
		if run.Rock then
			-- Half in the face of the rock
			local a = room.Spot(math.round(column(run.Root, run.From)), run.From).Z
			local c = room.Spot(math.round(column(run.Root, run.To)), run.To).Z
			z = (a + c) / 2 + root.Thick * 0.12
		else
			local depth = 0.45 + hash(seed + run.Root * 11) * 0.35
			z = room.Floor(math.round(column(run.Root, run.From)), run.From, depth).Z
		end
		local place = CFrame.new(spot.X, spot.Y, z) * at(0, 0, 0, 0, 0, turn)
		local long = math.sqrt(rows * rows + (top - low) * (top - low)) * cell + 0.006
		local color = COLORS.Root:Lerp(COLORS.RootDark, if run.Root > 3 then 0.9 else hash(seed + run.Root * 5) * 0.6)
		b:Drum(root.Thick, long, place, color, ONE)
		if leaves > 0 and (run.Root <= 3 or level >= 4) then
			leaves -= 1
			local n = seed + index * 13
			local side = if hash(n) < 0.5 then -1 else 1
			b:Blob(
				cell * 0.5,
				cell * 0.24,
				cell * 0.36,
				place
					* at(
						side * (root.Thick * 0.5 + cell * 0.14),
						(hash(n + 1) - 0.5) * (long - cell) * 0.7,
						-root.Thick * 0.3,
						0,
						0,
						side * (20 + hash(n + 2) * 40)
					),
				COLORS.Leaf,
				ONE
			)
		end
	end
end

return table.freeze({ Draw = draw }) :: InnerTypes.Place
