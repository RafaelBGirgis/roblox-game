--!strict
-- Where a piece of the golem's heart lay. The people carried it home: what stays is its glowing hollow, shaped like the
-- shard, with cracks of light running into the rock around and a few splinters.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InnerStyle = require(ReplicatedStorage:WaitForChild("Shared").Config.InnerStyle)
local InnerTypes = require(script.Parent.InnerTypes)
local Kit = require(script.Parent.Parent.Parent.Town.Kit)

local SHARD = InnerStyle.Colors.Shard
local HOT = InnerStyle.Colors.ShardHot
local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)

local function draw(b: Kit.Sketch, room: InnerTypes.Room)
	local cell, seed = room.Cell, room.Seed
	local function hash(n: number): number
		return Kit.Hash(seed + n)
	end
	local glow = room.Kind.Glow:Lerp(SHARD, 0.45)
	local hot = room.Kind.Glow:Lerp(HOT, 0.6):Lerp(WHITE, 0.2)

	-- The hollow is in the rock that still stands; if none does, in the wall behind the free cells
	local rock: { Vector2 }, free: { Vector2 } = {}, {}
	for row = 1, room.High do
		for column = 1, room.Wide do
			if not room.Dug(column, row) then
				table.insert(rock, Vector2.new(column, row))
			elseif room.Free(column, row) then
				table.insert(free, Vector2.new(column, row))
			end
		end
	end
	local inRock = #rock > 0
	-- Dug all through: it lay in a stump of rock that was left standing on the lowest floor
	local stand: { Vector2 } = {}
	if not inRock then
		for _, one in free do
			local floored = one.Y == 1 or not room.Dug(one.X, one.Y - 1)
			if floored and (#stand == 0 or one.Y == stand[1].Y) then
				table.insert(stand, one)
			end
		end
	end
	local onFloor = #stand > 0
	local cells = if inRock then rock elseif onFloor then stand else free
	local whole = #cells == room.Wide * room.High
	if #cells == 0 then
		-- All built over: the glow stays in the wall behind the houses
		local back = room.Spot((room.Wide + 1) / 2, (room.High + 1) / 2)
		b:Block(cell * 0.6, cell * 1.2, 0.004, back * Kit.At(0, 0, 0, 0, 0, 12), glow, { Level = 1, Tag = "Lit" })
		return
	end
	local function has(column: number, row: number): boolean
		for _, one in cells do
			if one.X == math.round(column) and one.Y == math.round(row) then
				return true
			end
		end
		return false
	end
	local sum = Vector2.zero
	for _, one in cells do
		sum += one
	end
	local middle = sum / #cells
	if not has(middle.X, middle.Y) then
		middle = cells[1]
	end
	local size = if whole then 1 elseif has(middle.X, middle.Y + 0.6) and has(middle.X, middle.Y - 0.6) then 0.8 else 0.6
	if onFloor and room.Free(math.round(middle.X), middle.Y + 1) then
		size = if #stand > 1 then 1 else 0.8
	end
	local wide, high = cell * 0.7 * size, cell * 1.45 * size
	local foot = if onFloor then room.Floor(middle.X, middle.Y, 0.4) else room.Spot(middle.X, middle.Y)
	local home = if onFloor then foot * Kit.At(0, high * 0.52, 0) else foot
	local tilt = 10 + hash(1) * 12

	-- The hollow, shaped like the shard that lay in it
	b:Block(wide, high, 0.008, home * Kit.At(0, 0, -0.001, 0, 0, tilt), glow, { Level = 1, Tag = "Lit" })
	if room.Level < 2 then
		return
	end
	-- Its dark rim
	b:Blob(
		wide * 2,
		high * (if onFloor then 1.2 else 1.35),
		if onFloor then 0.03 else 0.012,
		home * Kit.At(0, if onFloor then high * 0.07 else 0, if onFloor then 0.014 else 0.003, 0, 0, tilt),
		room.Kind.Stone:Lerp(BLACK, 0.62),
		{ Level = 1, Material = room.Kind.Material }
	)

	-- Cracks of light, each towards another cell
	local ends: { Vector3 } = {}
	local function crack(from: Vector3, to: Vector3, thick: number, color: Color3)
		local long = (to - from).Magnitude
		if long < 0.002 then
			return
		end
		b:Block(thick, thick, long, CFrame.lookAt((from + to) / 2, to), color, { Level = 1, Tag = "Lit" })
	end
	local cracks = if room.Level >= 3 then 4 else 2
	local start = math.floor(hash(2) * #cells)
	for i = 1, cracks do
		local one = cells[(start + i - 1) % #cells + 1]
		local angle = hash(i * 5) * math.pi * 2
		local away = Vector2.new(one.X - middle.X, one.Y - middle.Y)
		if away.Magnitude < 0.1 then
			angle = (i + hash(3)) / cracks * math.pi * 2
		end
		local reach = if whole then 0.34 else 0.4
		local target = away * (if whole then 1.25 else 1) + Vector2.new(math.cos(angle), math.sin(angle)) * reach
		local x = math.clamp(middle.X + target.X, one.X - 0.46, one.X + 0.46)
		local y = math.clamp(middle.Y + target.Y, one.Y - 0.46, one.Y + 0.46)
		local to: Vector3, bend: Vector3
		if onFloor then
			-- Over the floor, most of them towards the opening
			to =
				room.Floor(x, one.Y, math.clamp(0.3 - math.abs(math.sin(angle)) * 0.3 + (i % 2) * 0.45, 0.04, 0.92)).Position
			bend = Vector3.new((hash(i * 5 + 1) - 0.5) * cell * 0.3, 0.001, 0)
		else
			to = room.Spot(x, y).Position + Vector3.new(0, 0, -0.001)
			bend = Vector3.new((hash(i * 5 + 1) - 0.5) * cell * 0.3, (hash(i * 5 + 2) - 0.5) * cell * 0.3, -0.002)
		end
		local from = if onFloor
			then foot.Position + Vector3.new(0, 0.001, 0)
			else foot.Position + Vector3.new(0, 0, -0.002)
		local knee = from:Lerp(to, 0.55) + bend
		ends[i] = to
		crack(from, knee, 0.009, glow:Lerp(hot, 0.35))
		-- The far half, thinner
		if room.Level >= 4 and i <= 2 then
			crack(knee, to, 0.006, glow)
		end
	end

	-- Splinters that broke off: beside the hollow in the rock, or fallen to the floor
	if room.Level >= 3 then
		local splinters = if room.Level >= 4 then 4 else 2
		for i = 1, splinters do
			local n = 40 + i * 9
			local long = cell * (0.3 + hash(n) * 0.2)
			local thick = cell * (0.13 + hash(n + 1) * 0.06)
			local place: CFrame
			if not onFloor then
				local side = if i % 2 == 0 then 1 else -1
				local x = middle.X + side * (0.3 + hash(n + 2) * 0.12) * (if whole then 1.5 else 1)
				local y = middle.Y + (hash(n + 3) - 0.5) * (if whole then 1.3 else 0.6)
				if not has(x, y) then
					x = middle.X + side * 0.3
					y = middle.Y + (hash(n + 3) - 0.5) * 0.4
				end
				place = room.Spot(x, y) * Kit.At(0, 0, 0, -55 - hash(n + 4) * 25, 0, (hash(n + 5) - 0.5) * 90)
			else
				local one = cells[(i - 1) % #cells + 1]
				place = room.Floor(one.X + (hash(n + 2) - 0.5) * 0.6, one.Y, 0.15 + hash(n + 3) * 0.5)
					* Kit.At(0, 0, 0, -12, 0, (hash(n + 5) - 0.5) * 50)
			end
			b:Block(
				thick,
				long,
				thick,
				place * Kit.At(0, long * 0.32, 0, 0, 45, 0),
				if i % 2 == 0 then hot else glow:Lerp(hot, 0.4),
				{ Level = 1, Tag = "Lit" }
			)
		end
	end
end

return table.freeze({ Draw = draw }) :: InnerTypes.Place
