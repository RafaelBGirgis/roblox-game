--!strict
-- Fossil bed: old bones lying flat in the wall or in the face of the rock, light on a darker bed. One of three by the
-- place's seed: a long fish, a spiral shell, a bird with teeth. Every piece belongs to one column of cells and lies on
-- what one sees there, so a bed that is only partly dug shows its bones partly in the rock and partly on the wall.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InnerStyle = require(ReplicatedStorage:WaitForChild("Shared").Config.InnerStyle)
local InnerTypes = require(script.Parent.InnerTypes)
local Kit = require(script.Parent.Parent.Parent.Town.Kit)

local at, hash = Kit.At, Kit.Hash
local BONE, BONE_DARK = InnerStyle.Colors.Bone, InnerStyle.Colors.BoneDark
local BED = Color3.fromRGB(82, 68, 64)
local HOLE = Color3.fromRGB(48, 40, 40)
local MOST = { 1, 4, 8, 12 }
local THICK = 0.008
local SMALL = 0.52 -- where only one of the two rows can be drawn on
local ALL: Kit.Options = { Level = 1 }

-- What can be drawn on in one column: the middle of it, how large, and a number for "looks the same as its neighbour"
type Column = { Base: CFrame, Scale: number, Key: number }
type Run = { From: number, To: number, Scale: number, Long: number }

local function draw(b: Kit.Sketch, room: InnerTypes.Room)
	local cell, wide, seed = room.Cell, room.Wide, room.Seed
	local top = room.High

	local function usable(column: number, row: number): boolean
		return room.Free(column, row) or not room.Dug(column, row)
	end
	local columns: { [number]: Column } = {}
	for column = 1, wide do
		local low, high = usable(column, 1), usable(column, top)
		local row: number? = nil
		local scale = SMALL
		if low and high and room.Dug(column, 1) == room.Dug(column, top) then
			row, scale = (1 + top) / 2, 1
		elseif low and high then
			row = if room.Dug(column, 1) then top else 1 -- the bones stay in the rock
		elseif low then
			row = 1
		elseif high then
			row = top
		end
		if row then
			local dug = room.Dug(column, math.round(row))
			columns[column] = { Base = room.Spot(column, row), Scale = scale, Key = row * 4 + (if dug then 1 else 0) }
		end
	end
	-- Columns side by side that look the same
	local runs: { Run } = {}
	local longest: Run? = nil
	local column = 1
	while column <= wide do
		local first = columns[column]
		local last = column
		if first then
			while last < wide and columns[last + 1] and columns[last + 1].Key == first.Key do
				last += 1
			end
			local run: Run = { From = column, To = last, Scale = first.Scale, Long = last - column + 1 }
			table.insert(runs, run)
			if longest == nil or run.Long * run.Scale > longest.Long * longest.Scale then
				longest = run
			end
		end
		column = last + 1
	end
	if longest == nil then
		return
	end

	local left = MOST[room.Level]
	local function take(): boolean
		left -= 1
		return left >= 0
	end
	local flip = hash(seed + 5) < 0.5
	-- A place `p` columns along and `dy` cells above the middle, turned by `rz`; and how large things are there
	local function spot(p: number, dy: number, rz: number, z: number): (CFrame?, number)
		local real = if flip then wide + 1 - p else p
		local c = math.clamp(math.floor(real + 0.5), 1, wide)
		local found = columns[c]
		if found == nil then
			return nil, 0
		end
		return found.Base * at((real - c) * cell, dy * cell * found.Scale, z, 0, 0, if flip then -rz else rz),
			found.Scale
	end
	local function middle(run: Run, z: number): CFrame
		return columns[run.From].Base * at((run.Long - 1) / 2 * cell, 0, z)
	end
	local function bar(p: number, dy: number, rz: number, long: number, high: number, color: Color3, z: number?)
		local place, scale = spot(p, dy, rz, z or -0.004)
		if place and take() then
			b:Block(long * cell * math.max(scale, 0.7), high * cell * scale, THICK, place, color, ALL)
		end
	end
	local function oval(p: number, dy: number, rz: number, long: number, high: number, color: Color3, z: number?)
		local place, scale = spot(p, dy, rz, z or -0.004)
		if place and take() then
			b:Blob(long * cell * math.max(scale, 0.7), high * cell * scale, THICK * 1.4, place, color, ALL)
		end
	end
	local function disc(place: CFrame, wideness: number, color: Color3)
		if take() then
			b:Drum(wideness, THICK, place * at(0, 0, 0, 90, 0, 0), color, ALL)
		end
	end
	local function beds(most: number)
		for index, run in runs do
			if index <= most and take() then
				b:Blob(
					(run.Long + 0.3) * cell,
					top * 1.04 * run.Scale * cell,
					THICK,
					middle(run, 0.002) * at(0, 0, 0, 0, 0, (hash(seed + run.From) - 0.5) * 6),
					BED:Lerp(room.Kind.Stone, 0.2),
					ALL
				)
			end
		end
	end

	local kind = math.floor(hash(seed) * 3)
	if kind == 1 then
		-- A spiral shell: rounds of light and dark, each lying against the rim of the one before
		local size = (if longest.Long == 1 then 0.56 else 1) * longest.Scale * cell
		local turn = if flip then -1 else 1
		local centre = middle(longest, -0.003) * at((hash(seed + 1) - 0.5) * math.max(longest.Long - 2, 0) * cell, 0, 0)
		local rounds = if room.Level >= 3 then 5 else 3
		local width = 1.84
		local x, y = 0, 0
		for round = 1, rounds do
			disc(
				centre * at(x * size * turn, y * size, -0.0016 * round),
				width * size,
				if round % 2 == 1 then BONE else BONE_DARK
			)
			if room.Level == 1 then
				return
			end
			local next = width * 0.7
			local angle = math.rad(-40 + round * 95)
			x += math.cos(angle) * (width - next) * 0.46
			y += math.sin(angle) * (width - next) * 0.46
			width = next
		end
		beds(1)
		-- The mouth of the shell flares out below
		if take() then
			b:Blob(
				1.0 * size,
				0.5 * size,
				THICK,
				centre * at(0.62 * size * turn, -0.6 * size, -0.001, 0, 0, 28 * turn),
				BONE,
				ALL
			)
		end
		-- Its young lie about
		for index, p in { 1.1, 4.9, 2.2, 3.8 } do
			local place, scale = spot(p, (hash(seed + index * 7) - 0.5) * 0.9, 0, -0.003)
			local away = math.abs((if flip then wide + 1 - p else p) - (longest.From + longest.To) / 2) * cell
			if place and (away > size * 1.25 or p < longest.From or p > longest.To) and left >= 2 then
				local small = (0.5 + hash(seed + index) * 0.25) * scale * cell
				disc(place, small, BONE)
				disc(place * at(small * 0.14, small * 0.1, -0.0016), small * 0.6, BONE_DARK)
			end
		end
		beds(#runs)
		return
	end

	if room.Level == 1 then
		b:Blob((longest.Long - 0.2) * cell, 0.55 * longest.Scale * cell, THICK, middle(longest, -0.004), BONE, ALL)
		return
	end

	if kind == 0 then
		-- A long fish: spine, skull with an eye hole, ribs and a forked tail
		for _, run in runs do
			if take() then
				local from = if run.From == 1 then 0.35 else 0
				local to = if run.To == wide then 0.35 else 0
				b:Block(
					(run.Long - from - to) * cell,
					0.17 * cell,
					THICK,
					middle(run, -0.004) * at((from - to) / 2 * cell, 0, 0),
					BONE,
					ALL
				)
			end
		end
		oval(1.05, 0, 0, 1.15, 1.05, BONE, -0.005)
		bar(4.95, 0.3, 38, 0.8, 0.17, BONE)
		beds(#runs)
		local eye, size = spot(0.95, 0.14, 0, -0.008)
		if eye and take() then
			b:Drum(0.34 * size * cell, THICK, eye * at(0, 0, 0, 90, 0, 0), HOLE, ALL)
		end
		for index, p in { 2.0, 2.9, 3.8, 0, 2.45, 3.35, 4.25, 1.7 } do
			if p == 0 then
				bar(4.95, -0.3, -38, 0.8, 0.17, BONE)
			else
				local high = 1.7 - (p - 1.7) * 0.38 + hash(seed + index) * 0.12
				bar(
					p,
					0,
					9 + hash(seed + index * 3) * 8,
					0.11 / 0.7,
					high,
					if index > 4 then BONE_DARK:Lerp(BONE, 0.6) else BONE
				)
			end
		end
		return
	end

	-- A bird with teeth: skull and long toothed beak, neck, back, wing, leg and tail
	oval(1.45, 0.42, 0, 0.72, 0.62, BONE, -0.005)
	bar(0.9, 0.34, 6, 0.95, 0.2, BONE)
	oval(3.0, -0.08, -6, 1.5, 0.42, BONE)
	bar(3.7, 0.5, 38, 1.05, 0.15, BONE)
	beds(#runs)
	bar(0.98, 0.2, 51, 0.2, 0.2, BONE, -0.003)
	bar(2.05, 0.18, -30, 1.0, 0.15, BONE)
	bar(4.6, -0.12, -12, 1.1, 0.13, BONE)
	bar(0.68, 0.17, 51, 0.18, 0.18, BONE, -0.003)
	local eye, size = spot(1.5, 0.48, 0, -0.008)
	if eye and take() then
		b:Drum(0.24 * size * cell, THICK, eye * at(0, 0, 0, 90, 0, 0), HOLE, ALL)
	end
	bar(4.35, 0.52, -30, 0.9, 0.13, BONE)
	bar(3.55, -0.55, -62, 0.8, 0.14, BONE)
	bar(2.9, -0.42, 20, 0.1 / 0.7, 0.6, BONE)
end

return table.freeze({ Draw = draw }) :: InnerTypes.Place
