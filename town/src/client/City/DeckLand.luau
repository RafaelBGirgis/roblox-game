--!strict
-- The open land on shoulders, back and crown: meadow with soft edges over crumbling earth, roads that join up, water
-- with banks that spills over the rim, bridges where a road crosses it, and kingdom walls with towers.
--
-- Body units around the grid's Center, Y = 0 is the ground. Every shape has a key that belongs to its spot, so that
-- painting a cell changes a handful of parts (Kit.Redraw). Levels of detail: 0 far away .. 4 everything.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Grid = require(Shared.Grid)
local CityPeopleConfig = require(Shared.Config.CityPeopleConfig)
local GridConfig = require(Shared.Config.GridConfig)
local LandStyle = require(Shared.Config.LandStyle)
local StyleConfig = require(Shared.Config.StyleConfig)

local Kit = require(script.Parent.Parent.Town.Kit)
local Hills = require(script.Parent.Hills)
local Land = require(script.Parent.Land)

type View = Land.View

local DeckLand = {}

local at, hash, between = Kit.At, Kit.Hash, Land.Between
local CELL = GridConfig.Cell
local LAND = StyleConfig.Land
local COLORS = LandStyle.Colors
local WALL = LandStyle.Wall
local BASE_TOP, WATER_TOP = LandStyle.BaseTop, LandStyle.WaterTop
local LEDGE = 0.04 -- how far the land goes on past its outermost cells
local ON: Kit.Options = table.freeze({ Level = 1 }) :: any
local MOUNTAIN = LandStyle.Mountain
local SHINE: Kit.Options = table.freeze({ Level = 1, Tag = "Water" }) :: any
local WHITE = Color3.new(1, 1, 1)

-- One level piece of ground: a whole deck, or one shelf of the back
type Field = {
	View: View,
	Level: number,
	First: number, -- rows before it
	Rows: number,
	Columns: number,
	Y: number,
	Z: number, -- of its middle
	Round: boolean,
	Drop: number, -- how far water falls over its back edge
	Below: boolean, -- another shelf lies there
	Walled: { [number]: boolean }, -- sides (see Land) where the body stands and no water runs off
	Char: (column: number, row: number) -> number?, -- nil beyond the edge
	Water: Land.Has, -- bridges stand in the water too
	Rise: (column: number, row: number) -> number, -- of the hill there
	Bridge: { [number]: string }, -- by cell of the field: the way a bridge leads there
	Peak: Hills.Peak?, -- the terraced mountain on it
	Lift: number, -- how much higher than WaterTop its water lies
	Key: string,
	Memo: Land.Memo?,
}

local ROAD, WATER, STONE, NONE = string.byte("r"), string.byte("w"), string.byte("#"), string.byte("x")

local function px(field: Field, column: number): number
	return (column - (field.Columns + 1) / 2) * CELL
end
local function pz(field: Field, row: number): number
	return field.Z + (row - (field.Rows + 1) / 2) * CELL
end
local function on(field: Field, column: number, row: number): Vector3
	return Vector3.new(px(field, column), field.Y, pz(field, row))
end
-- Whether a hill, or the foot of one, would show in a river bed there
local function hilly(field: Field, column: number, row: number): boolean
	return column >= 1
		and column <= field.Columns
		and row >= 1
		and row <= field.Rows
		and Grid.OnHill(field.View.Id, (field.First + row - 1) * field.Columns + column)
end
-- Any hill between two cells
local function rough(field: Field, c1: number, r1: number, c2: number, r2: number): boolean
	for row = r1, r2 do
		for column = c1, c2 do
			if hilly(field, column, row) then
				return true
			end
		end
	end
	return false
end
-- One long thing along a line of the ground; each piece gets a frame with Z along it
local function drape(field: Field, stroke: Hills.Stroke, each: (frame: CFrame, long: number) -> ())
	-- All the cells it can touch; a place half way between two cells touches both
	local level = not rough(
		field,
		math.floor(math.min(stroke.C1, stroke.C2) + 0.5),
		math.floor(math.min(stroke.R1, stroke.R2) + 0.5),
		math.ceil(math.max(stroke.C1, stroke.C2) - 0.5),
		math.ceil(math.max(stroke.R1, stroke.R2) - 0.5)
	)
	Hills.Drape(stroke, function(column, row)
		return on(field, column, row)
	end, field.Rise, each, level)
end
-- The same piece standing straight: it still climbs along the slope, but does not lean with the ground beside it
local function upright(piece: CFrame): CFrame
	local ahead = -piece.LookVector
	local right = Vector3.yAxis:Cross(ahead).Unit
	return CFrame.fromMatrix(piece.Position, right, ahead:Cross(right), ahead)
end
local function cellOf(field: Field, column: number, row: number): number
	return (field.First + row - 1) * field.Columns + column
end

-- How high the level ground of a cell lies on a mountain; 0 on any other deck, where a hill is followed along its slope
local function terrace(field: Field, column: number, row: number): number
	return if field.Peak then field.Rise(column, row) else 0
end
-- The terraces (from 0) that `has` names cells on, lowest first; one layer that holds everything where there is no mountain
local function layers(field: Field, has: Land.Has): { { Tier: number, Up: number, Has: Land.Has } }
	local peak = field.Peak
	if peak == nil then
		return { { Tier = 0, Up = 0, Has = has } }
	end
	local found: { [number]: boolean } = {}
	for row = 1, field.Rows do
		for column = 1, field.Columns do
			if has(column, row) then
				found[peak.Tier[(row - 1) * field.Columns + column]] = true
			end
		end
	end
	local result = {}
	for tier = 0, peak.Tiers do
		if found[tier] then
			table.insert(result, {
				Tier = tier,
				Up = peak.Up[tier],
				Has = function(column: number, row: number): boolean
					return has(column, row) and peak.Tier[(row - 1) * field.Columns + column] == tier
				end,
			})
		end
	end
	return result
end
-- Reading ------------------------------------------------------------------------------------------------------------

-- "X" or "Z": the way a bridge leads over the water on this road cell; nil for a road on land. A road may be four wide.
local function bridgeAt(char: (number, number) -> number?, rows: number, column: number, row: number): string?
	if char(column, row) ~= ROAD then
		return nil
	end
	local function crossing(dx: number, dz: number): boolean
		-- Water on both sides, and the road goes on ahead or behind
		local low, high = 0, 0
		while low < 4 and char(column - dx * (low + 1), row - dz * (low + 1)) == ROAD do
			low += 1
		end
		while high < 4 and char(column + dx * (high + 1), row + dz * (high + 1)) == ROAD do
			high += 1
		end
		return low + high < 4
			and char(column - dx * (low + 1), row - dz * (low + 1)) == WATER
			and char(column + dx * (high + 1), row + dz * (high + 1)) == WATER
	end
	-- On the brink of a shelf or of the back: the river goes on under it and falls
	local function brink(dz: number): boolean
		local beyond = row + dz
		if (beyond >= 1 and beyond <= rows) or char(column, row - dz) ~= WATER then
			return false
		end
		local wide = 1
		for _, by in { -1, 1 } do
			local c = column + by
			while wide < 6 and char(c, row) == ROAD and char(c, row - dz) == WATER do
				c += by
				wide += 1
			end
		end
		return wide < 6 and (char(column - 1, row) == ROAD or char(column + 1, row) == ROAD)
	end
	if crossing(1, 0) then
		return "Z"
	elseif brink(1) or brink(-1) then
		return "X"
	elseif crossing(0, 1) then
		return "X"
	end
	return nil
end

local function fieldsOf(view: View, level: number, memo: Land.Memo?): { Field }
	local grid = GridConfig.Grids[view.Id]
	local columns = grid.Columns
	local shelf = grid.Shelf
	local most = if shelf then shelf.Rows else grid.Rows
	local codes = { string.byte(view.Cells, 1, -1) }
	local fields: { Field } = {}
	local peak = Hills.Peak(view.Id, memo)
	for index = 1, math.ceil(grid.Rows / most) do
		local first = (index - 1) * most
		local rows = math.min(most, grid.Rows - first) -- the last shelf may be a short one
		local function char(column: number, row: number): number?
			if column < 1 or column > columns or row < 1 or row > rows then
				return nil
			end
			local found = codes[(first + row - 1) * columns + column]
			return if found == NONE then nil else found
		end
		local wet: { [number]: boolean } = {}
		local bridge: { [number]: string } = {}
		for row = 1, rows do
			for column = 1, columns do
				local code = codes[(first + row - 1) * columns + column]
				if code == WATER then
					wet[(row - 1) * columns + column] = true
				elseif code == ROAD then
					local along = bridgeAt(char, rows, column, row)
					if along then
						wet[(row - 1) * columns + column] = true
						bridge[(row - 1) * columns + column] = along
					end
				end
			end
		end
		Land.Breathe(memo, 60)
		local middle = Land.Spot(view.Id, 1, first + 1)
		local walled: { [number]: boolean } = {}
		if shelf then
			walled[1] = true
		elseif grid.BodyPart ~= "Head" then
			walled[if grid.Center.X < 0 then 2 else 4] = true -- the neck
		end
		table.insert(fields, {
			View = view,
			Level = level,
			First = first,
			Rows = rows,
			Columns = columns,
			Y = middle.Y,
			Z = middle.Z + (rows - 1) / 2 * CELL,
			Round = grid.Round == true,
			Drop = if shelf and first + rows < grid.Rows then shelf.Drop else LandStyle.FallLength,
			Below = shelf ~= nil and first + rows < grid.Rows,
			Walled = walled,
			Char = char,
			Water = function(column: number, row: number): boolean
				return column >= 1 and column <= columns and wet[(row - 1) * columns + column] == true
			end,
			Rise = function(column: number, row: number): number
				return Grid.Rise(view.Id, column, first + row)
			end,
			Bridge = bridge,
			Peak = peak,
			Lift = if peak then MOUNTAIN.WaterLift else 0,
			Key = if shelf then `{index}` else "",
			Memo = memo,
		})
	end
	return fields
end

-- Starts a group of shapes; true when it looks as it did last time (Land.Again)
local function again(b: Kit.Sketch, field: Field, key: string, sign: string): boolean
	return Land.Again(b, field.Memo, key, sign)
end

-- Ground and water ---------------------------------------------------------------------------------------------------

local function plain(field: Field, column: number, row: number): boolean
	return field.Char(column, row) ~= nil
end

local function grass(b: Kit.Sketch, field: Field)
	local thick = LandStyle.GrassThick
	local function dry(column: number, row: number): boolean
		return plain(field, column, row)
			and (field.Level < 1 or field.Peak ~= nil or not field.Water(column, row) or hilly(field, column, row))
	end
	-- Under a mountain on a round deck one disc does: the steps hide nearly all of it
	local disc = field.Peak ~= nil and field.Round
	if disc and not again(b, field, "g0", "") then
		b:Drum(field.Columns * CELL + 0.016, thick, at(0, field.Y - thick / 2, field.Z), LAND.Grass, ON)
	end
	for _, rect in if disc then {} else Land.Rects(field.Columns, field.Rows, dry) do
		-- A little over the outermost cells, so that nothing stands right on the brink
		local left = if dry(rect.C1 - 1, rect.R1) or field.Water(rect.C1 - 1, rect.R1) then 0 else 0.016
		local right = if dry(rect.C2 + 1, rect.R1) or field.Water(rect.C2 + 1, rect.R1) then 0 else 0.016
		local front = if dry(rect.C1, rect.R1 - 1) or field.Water(rect.C1, rect.R1 - 1) then 0 else 0.016
		local rear = if dry(rect.C1, rect.R2 + 1) or field.Water(rect.C1, rect.R2 + 1) then 0 else 0.016
		if again(b, field, `g{cellOf(field, rect.C1, rect.R1)}`, `{rect.C2}.{rect.R2}.{left}{right}{front}{rear}`) then
			continue
		end
		b:Block(
			(rect.C2 - rect.C1 + 1) * CELL + left + right,
			thick,
			(rect.R2 - rect.R1 + 1) * CELL + front + rear,
			at(
				(px(field, rect.C1) + px(field, rect.C2) + right - left) / 2,
				field.Y - thick / 2,
				(pz(field, rect.R1) + pz(field, rect.R2) + rear - front) / 2
			),
			LAND.Grass,
			ON
		)
	end
	if field.Level < 2 or disc then
		return
	end
	-- Where the edge of a round deck goes in steps, meadow fills the corners
	local function air(column: number, row: number): boolean
		return column >= 1
			and column <= field.Columns
			and row >= 1
			and row <= field.Rows
			and not plain(field, column, row)
	end
	local grid = GridConfig.Grids[field.View.Id]
	if grid.Round then
		Land.Breathe(field.Memo, 100)
		local _, cuts = Land.Edge(field.Columns, field.Rows, air, dry, 1)
		Land.Breathe(field.Memo, 160)
		for _, cut in cuts do
			local leg = cut.Size * CELL
			if again(b, field, `x{cellOf(field, cut.C, cut.R)}.{cut.X}.{cut.Z}`, `{leg}`) then
				continue
			end
			b:Block(
				leg * math.sqrt(2),
				thick,
				leg / math.sqrt(2),
				at(
					px(field, cut.C) + cut.X * CELL / 2,
					field.Y - thick / 2 - 0.001,
					pz(field, cut.R) + cut.Z * CELL / 2,
					0,
					45 * cut.X * cut.Z,
					0
				) * CFrame.new(0, 0, -cut.Z * leg / math.sqrt(2) / 2),
				LAND.Grass,
				ON
			)
		end
	end
end

local function fall(b: Kit.Sketch, field: Field, side: number, line: number, first: number, last: number)
	-- Water runs out over the ledge and down
	local ox, oz = Land.OutX[side], Land.OutZ[side]
	local alongX = side % 2 == 1
	local wide = (last - first + 1) * CELL - 0.012
	local x = if alongX then (px(field, first) + px(field, last)) / 2 else px(field, line) + ox * CELL / 2
	local z = if alongX then pz(field, line) + oz * CELL / 2 else (pz(field, first) + pz(field, last)) / 2
	-- Beyond the edge: Z points outwards
	local high = terrace(field, if alongX then first else line, if alongX then line else first) + field.Lift
	local out = CFrame.new(x, field.Y + high, z) * CFrame.Angles(0, math.atan2(ox, oz), 0)
	local down = (if side == 3 then field.Drop else LandStyle.FallLength) + high
	local reach = LEDGE + 0.03
	if
		again(
			b,
			field,
			`f{side}.{cellOf(field, if alongX then first else line, if alongX then line else first)}`,
			`{last}`
		)
	then
		return
	end
	b:Block(wide, 0.02, reach + 0.01, out * at(0, WATER_TOP - 0.01, reach / 2 - 0.005), COLORS.Water, SHINE)
	b:Block(wide, down, 0.022, out * at(0, WATER_TOP - down / 2, reach + 0.006), COLORS.Water, SHINE)
	if field.Level < 2 then
		return
	end
	b:Block(wide * 0.94, 0.02, 0.034, out * at(0, WATER_TOP - 0.004, reach + 0.004), COLORS.Foam, ON)
	local foot = out * CFrame.new(0, WATER_TOP - down, reach + 0.01)
	b:Blob(wide * 1.25, 0.07, 0.1, foot, COLORS.Foam, ON)
	if field.Level < 3 then
		return
	end
	local strands = math.min(last - first + 1, 3)
	for i = 1, strands do
		local u = ((i - 0.5) / strands - 0.5) * wide + between(line * 7 + i, -0.012, 0.012)
		local long = down * between(line * 3 + i, 0.55, 0.85)
		b:Block(0.018, long, 0.026, out * at(u, WATER_TOP - long / 2, reach + 0.007), COLORS.Shallow, ON)
	end
end

-- A stream that falls over two steps or more, in the lines `Line` to `Last` along X or Z: From is its last cell on top, To
-- the one it falls into, By the way from one to the other; Flats begin at the first brim.
type Chute = {
	Along: string,
	Line: number,
	Last: number,
	From: number,
	To: number,
	By: number,
	Steps: number,
	Flats: { Hills.Flat },
	Sign: string,
}

-- The chutes of a deck, and which cells lie under them (all but their first and last ones)
local function chutesOf(field: Field): ({ Chute }, { [number]: boolean })
	local found: { Chute } = {}
	local under: { [number]: boolean } = {}
	if field.Peak == nil then
		return found, under
	end
	for _, along in { "X", "Z" } do
		local alongX = along == "X"
		local most = if alongX then field.Columns else field.Rows
		for line = 1, if alongX then field.Rows else field.Columns do
			local function wet(i: number): boolean
				return field.Water(if alongX then i else line, if alongX then line else i)
			end
			local function high(i: number): number
				return field.Rise(if alongX then i else line, if alongX then line else i)
			end
			for _, by in { 1, -1 } do
				-- `from` is the last cell of a level where it begins to fall
				local from = if by == 1 then 1 else most
				while from >= 1 and from <= most do
					local to = from + by
					if not (wet(from) and wet(to) and high(to) < high(from)) then
						from = to
						continue
					end
					local flats: { Hills.Flat } = { { T0 = 0, T1 = 0, H = high(from) } }
					local start = to
					while true do
						-- The level that begins at `start`, and whether it falls again soon
						local stop = start
						while wet(stop + by) and high(stop + by) == high(start) do
							stop += by
						end
						local wide = math.abs(stop - start) + 1
						local clear = wide <= MOUNTAIN.ChuteFlat and wet(stop + by) and high(stop + by) < high(start)
						for i = start, stop, by do
							clear = clear
								and field.Bridge[if alongX
										then (line - 1) * field.Columns + i
										else (i - 1) * field.Columns + line]
									== nil
						end
						local at = math.abs(start - from) - 1
						if not clear then
							table.insert(flats, { T0 = at, T1 = at + MOUNTAIN.FallRun, H = high(start) })
							break
						end
						table.insert(flats, { T0 = at, T1 = at + wide, H = high(start) })
						start = stop + by
					end
					if #flats > 2 then
						local sign = `{from}.{start}`
						for _, flat in flats do
							sign ..= `.{flat.H}`
						end
						table.insert(found, {
							Along = along,
							Line = line,
							Last = line,
							From = from,
							To = start,
							By = by,
							Steps = #flats - 1,
							Flats = flats,
							Sign = sign,
						})
					end
					from = start
				end
			end
		end
	end
	-- The longest first; where two cross, the other one falls step by step
	table.sort(found, function(a: Chute, c: Chute): boolean
		if a.Steps ~= c.Steps then
			return a.Steps > c.Steps
		elseif a.Along ~= c.Along then
			return a.Along < c.Along
		elseif a.Line ~= c.Line then
			return a.Line < c.Line
		end
		return a.From < c.From
	end)
	local kept: { Chute } = {}
	for _, chute in found do
		local cells: { number } = {}
		local clear = true
		for i = chute.From + chute.By, chute.To - chute.By, chute.By do
			local cell = if chute.Along == "X"
				then (chute.Line - 1) * field.Columns + i
				else (i - 1) * field.Columns + chute.Line
			clear = clear and not under[cell]
			table.insert(cells, cell)
		end
		if not clear then
			continue
		end
		for _, cell in cells do
			under[cell] = true
		end
		-- Side by side with one that falls just the same they are one broad stream
		local joined = false
		for _, other in kept do
			if other.Along == chute.Along and other.Last == chute.Line - 1 and other.Sign == chute.Sign then
				other.Last = chute.Line
				joined = true
				break
			end
		end
		if not joined then
			table.insert(kept, chute)
		end
	end
	return kept, under
end

-- The sheets of a chute, and its banks. `foam` says whether it ends in still water.
local function chuteOf(b: Kit.Sketch, field: Field, chute: Chute, foam: boolean)
	local alongX = chute.Along == "X"
	local lines = chute.Last - chute.Line + 1
	local across = (chute.Line + chute.Last) / 2
	-- From the first brim; Z points down the stream
	local brim = chute.From + chute.By / 2
	local start = CFrame.new(
		if alongX then px(field, brim) else px(field, across),
		field.Y + field.Lift + WATER_TOP,
		if alongX then pz(field, across) else pz(field, brim)
	) * CFrame.Angles(0, if alongX then chute.By * math.pi / 2 elseif chute.By > 0 then 0 else math.pi, 0)
	local wide = lines * CELL
	local broader = if field.Level < 2 then 0.003 else -0.003
	local count = math.abs(chute.To - chute.From) - 1 -- of the cells under it
	-- Dry stretches on either side: from and to, in cells from the brim
	local shores: { { X: number, A: number, Z: number } } = {}
	if field.Level >= 2 then
		for _, line in { chute.Line - 1, chute.Last + 1 } do
			local first: number? = nil
			for i = 1, count + 1 do
				local cell = chute.From + chute.By * i
				local c, r = if alongX then cell else line, if alongX then line else cell
				if i <= count and plain(field, c, r) and not field.Water(c, r) then
					first = first or i
				elseif first then
					local place = Vector3.new(px(field, c), 0, pz(field, r))
					table.insert(shores, { X = math.sign(start:PointToObjectSpace(place).X), A = first - 1, Z = i - 1 })
					first = nil
				end
			end
		end
	end
	Hills.Lay(
		chute.Flats,
		MOUNTAIN.ChuteOver,
		MOUNTAIN.ChutePoke,
		MOUNTAIN.FallRun,
		MOUNTAIN.FallRun,
		function(t0, h0, t1, h1)
			local lift = if t1 - t0 > 1 then MOUNTAIN.ChutePoke / 2 else 0
			local from, to = Vector3.new(0, h0 + lift, t0 * CELL), Vector3.new(0, h1 + lift, t1 * CELL)
			local long = (to - from).Magnitude
			local frame = start
				* CFrame.new((from + to) / 2)
				* CFrame.Angles(math.atan2(h0 - h1, (t1 - t0) * CELL), 0, 0)
			local thick, tall = MOUNTAIN.ChuteThick, MOUNTAIN.BankTall
			-- Never as wide as the cells: its side would lie in the plane of a riser and flicker
			b:Block(wide + broader, thick, long + 0.004, frame * at(0, -thick / 2, 0), COLORS.Water, SHINE)
			for _, shore in shores do
				local a, z = math.max(shore.A, t0), math.min(shore.Z, t1)
				if z - a > 0.05 then
					local bank = LandStyle.BankNarrow
					b:Block(
						bank + MOUNTAIN.BankOut,
						tall,
						(z - a) / (t1 - t0) * long + 0.004,
						frame
							* at(
								shore.X * (wide / 2 + MOUNTAIN.BankOut / 2 - bank / 2),
								LandStyle.BankTop - WATER_TOP - tall / 2,
								((a + z) / 2 - (t0 + t1) / 2) / (t1 - t0) * long
							),
						COLORS.Sand,
						ON
					)
				end
			end
			if field.Level >= 4 then
				-- A lighter streak down it
				local seed = brim * 31 + across * 7 + t0
				b:Block(
					0.007,
					0.01,
					long * 0.7,
					frame * at(between(seed, -0.3, 0.3) * wide, -0.004, 0),
					COLORS.Shallow,
					ON
				)
			end
		end
	)
	if foam and field.Level >= 3 then
		local last = chute.Flats[#chute.Flats]
		b:Blob(wide * 0.94, 0.024, CELL * 0.5, start * at(0, last.H + 0.002, last.T1 * CELL), COLORS.Foam, ON)
	end
end

-- From far away every straight stretch of `has` is one long thing, or a few where the mountain bends under it
local function afar(
	field: Field,
	has: Land.Has,
	each: (key: string, sign: string, frame: CFrame, wide: number, long: number) -> ()
)
	for _, rect in Land.Rects(field.Columns, field.Rows, has) do
		local w, d = rect.C2 - rect.C1 + 1, rect.R2 - rect.R1 + 1
		if w * d < MOUNTAIN.AfarCells then
			continue
		end
		local alongX = w > d
		local c, r = (rect.C1 + rect.C2) / 2, (rect.R1 + rect.R2) / 2
		local stroke: Hills.Stroke = if alongX
			then { C1 = rect.C1, R1 = r, C2 = rect.C2, R2 = r }
			else { C1 = c, R1 = rect.R1, C2 = c, R2 = rect.R2 }
		local start = CFrame.new(on(field, stroke.C1, stroke.R1))
			* CFrame.Angles(0, if alongX then math.pi / 2 else 0, 0)
		Hills.Lay(Hills.Flats(stroke, field.Rise, 0.5), math.huge, MOUNTAIN.AfarPoke, 0.4, 0.4, function(t0, h0, t1, h1)
			local deep = (t1 - t0) * CELL
			each(
				`{cellOf(field, rect.C1, rect.R1)}.{t0}`,
				`{rect.C2}.{rect.R2}.{t1}`,
				start
					* CFrame.new(0, (h0 + h1) / 2 + MOUNTAIN.AfarPoke / 2, (t0 + t1) / 2 * CELL)
					* CFrame.Angles(math.atan2(h0 - h1, deep), 0, 0),
				(if alongX then d else w) * CELL,
				math.sqrt(deep * deep + (h1 - h0) ^ 2) + 0.01
			)
		end)
	end
end

local function water(b: Kit.Sketch, field: Field)
	local wet = field.Water
	if field.Peak and field.Level < 1 then
		afar(field, wet, function(key, sign, frame, wide, long)
			if again(b, field, `w{key}`, sign) then
				return
			end
			b:Block(wide, 0.05, long, frame * at(0, 0.004 - 0.025, 0), COLORS.Water, SHINE)
		end)
		return
	end
	local chutes, under = chutesOf(field)
	local function covered(column: number, row: number): boolean
		return under[(row - 1) * field.Columns + column] == true
	end
	-- On a mountain only as thick as it stands over the terrace, so that nothing of it lies in the plane of a riser
	-- From afar as deep as a step, and a little wider: its side is the fall down to the next one
	local thick = if field.Peak == nil
		then 0.03
		elseif field.Level >= 2 then WATER_TOP + field.Lift - 0.0004
		else MOUNTAIN.ChuteThick
	local more = if field.Peak and field.Level < 2 then 0.003 else 0
	local function level(column: number, row: number): boolean
		return wet(column, row) and not hilly(field, column, row)
	end
	-- Down a hill it runs in slanting sheets
	for row = 1, field.Rows do
		local first: number? = nil
		for column = 1, field.Columns + 1 do
			if wet(column, row) and hilly(field, column, row) then
				first = first or column
			elseif first then
				if not again(b, field, `wh{cellOf(field, first, row)}`, `{column}`) then
					drape(field, { C1 = first - 0.5, R1 = row, C2 = column - 0.5, R2 = row }, function(frame, long)
						b:Block(CELL * 1.08, 0.03, long + 0.006, frame * at(0, -0.009, 0), COLORS.Water, SHINE)
					end)
				end
				first = nil
			end
		end
	end
	local kinds: { [number]: number } = {}
	for row = 1, field.Rows do
		for column = 1, field.Columns do
			if level(column, row) and not covered(column, row) then
				kinds[(row - 1) * field.Columns + column] = 1 + terrace(field, column, row)
			end
		end
	end
	Land.Breathe(field.Memo, 120)
	local sheets = Land.Rects(field.Columns, field.Rows, nil, kinds)
	Land.Breathe(field.Memo, 210)
	for _, rect in sheets do
		if again(b, field, `w{cellOf(field, rect.C1, rect.R1)}`, `{rect.C2}.{rect.R2}`) then
			continue
		end
		b:Block(
			(rect.C2 - rect.C1 + 1) * CELL + more,
			thick,
			(rect.R2 - rect.R1 + 1) * CELL + more,
			at(
				(px(field, rect.C1) + px(field, rect.C2)) / 2,
				field.Y + rect.Kind - 1 + (if field.Level < 1 then 0.004 else WATER_TOP + field.Lift) - thick / 2,
				(pz(field, rect.R1) + pz(field, rect.R2)) / 2
			),
			COLORS.Water,
			SHINE
		)
	end
	-- Where the sheets of a chute hang over, nothing falls from step to step
	local slid: { [number]: boolean } = {}
	local fallsOn: { [number]: boolean } = {} -- cells where a chute begins
	for _, chute in chutes do
		for line = chute.Line, chute.Last do
			for i = chute.From, chute.To - chute.By, chute.By do
				local c, r = if chute.Along == "X" then i else line, if chute.Along == "X" then line else i
				local side = if chute.Along == "X"
					then (if chute.By > 0 then 2 else 4)
					else (if chute.By > 0 then 3 else 1)
				slid[((r - 1) * field.Columns + c) * 4 + side] = true
				if i == chute.From then
					fallsOn[(r - 1) * field.Columns + c] = true
				end
			end
		end
	end
	for _, chute in chutes do
		local alongX = chute.Along == "X"
		local still = not fallsOn[if alongX
			then (chute.Line - 1) * field.Columns + chute.To
			else (chute.To - 1) * field.Columns + chute.Line]
		-- Beside it the shore may change
		local shore = ""
		for _, line in { chute.Line - 1, chute.Last + 1 } do
			for i = chute.From, chute.To, chute.By do
				shore ..= if wet(if alongX then i else line, if alongX then line else i) then "w" else "."
			end
		end
		if
			not again(
				b,
				field,
				`C{chute.Along}{chute.Line}.{chute.From}.{chute.By}`,
				`{chute.Last}.{chute.Sign}{still}{shore}`
			)
		then
			chuteOf(b, field, chute, still)
		end
	end
	if field.Level < 1 then
		return
	end
	Land.Breathe(field.Memo, 100)
	-- Where a river reaches the rim it falls; a moat along the rim has a bank there. Never over the golem's eyes.
	local spills: { [number]: boolean } = {} -- cells beyond the rim, by side
	local function beyond(side: number, c: number, r: number): number
		return ((r + 1) * (field.Columns + 4) + c + 1) * 4 + side
	end
	for side = 1, 4 do
		if field.Walled[side] or (side == 1 and field.First > 0) then
			continue
		end
		local alongX = side % 2 == 1
		for line = 1, if alongX then field.Rows else field.Columns do
			local first: number? = nil
			for i = 1, (if alongX then field.Columns else field.Rows) + 1 do
				local c, r = if alongX then i else line, if alongX then line else i
				local ox, oz = Land.OutX[side], Land.OutZ[side]
				if
					wet(c, r)
					and not plain(field, c + ox, r + oz)
					and (wet(c - ox, r - oz) or field.Char(c, r) == ROAD)
					and not (field.Round and pz(field, r) < 0.2 and math.abs(px(field, c)) < 0.66)
				then
					first = first or i
				elseif first then
					if
						i - first <= 6
						and not wet(c, r)
						and not wet(if alongX then first - 1 else c, if alongX then r else first - 1)
					then
						fall(b, field, side, line, first, i - 1)
						for k = first, i - 1 do
							spills[beyond(side, if alongX then k else line, if alongX then line else k)] = true
						end
					end
					first = nil
				end
			end
		end
	end
	-- From terrace to terrace it falls, down the riser: a slanting sheet
	local function step(side: number, line: number, first: number, last: number, high: number, low: number)
		local ox, oz = Land.OutX[side], Land.OutZ[side]
		local alongX = side % 2 == 1
		local cell = cellOf(field, if alongX then first else line, if alongX then line else first)
		-- Only where a stream stops falling is there foam
		local still = true
		for i = first, last do
			for next = 1, 4 do
				local c = (if alongX then i else line) + ox + Land.OutX[next]
				local r = (if alongX then line else i) + oz + Land.OutZ[next]
				still = still and not (wet(c, r) and terrace(field, c, r) < low)
			end
		end
		if again(b, field, `F{cell}.{side}`, `{last}.{high}.{low}.{still}`) then
			return
		end
		local middle = (first + last) / 2
		-- At the edge, Z points out over the lower water
		local out = CFrame.new(
			px(field, if alongX then middle else line) + ox * CELL / 2,
			field.Y + field.Lift + WATER_TOP,
			pz(field, if alongX then line else middle) + oz * CELL / 2
		) * CFrame.Angles(0, math.atan2(ox, oz), 0)
		local wide, down = (last - first + MOUNTAIN.Fall) * CELL, high - low
		local run = CELL * MOUNTAIN.FallRun
		b:Wedge(
			wide,
			down + 0.004,
			run,
			out * at(0, low + down / 2 - 0.002, run / 2 - 0.002, 0, 180, 0),
			COLORS.Water,
			SHINE
		)
		if still and field.Level >= 4 then
			b:Blob(wide * 1.02, 0.024, CELL * 0.45, out * at(0, low + 0.002, run), COLORS.Foam, ON)
		end
		if field.Level >= 4 then
			-- Here and there a lighter streak down it
			for i = first, last do
				local seed = (cell + i - first) * 4 + side
				if hash(seed * 1.7) > 0.5 then
					b:Wedge(
						CELL * 0.19,
						down + 0.004,
						run,
						out
							* at(
								(i - middle + between(seed, -0.25, 0.25)) * CELL * (if alongX then -oz else ox),
								low + down / 2 + 0.001,
								run / 2 - 0.002,
								0,
								180,
								0
							),
						COLORS.Shallow,
						ON
					)
				end
			end
		end
	end
	if field.Peak and field.Level >= 2 then
		Land.Breathe(field.Memo, 210)
		for side = 1, 4 do
			local ox, oz = Land.OutX[side], Land.OutZ[side]
			local alongX = side % 2 == 1
			for line = 1, if alongX then field.Rows else field.Columns do
				-- As far as it falls equally deep side by side, it is one fall
				local first, high, low = 0, 0, 0
				for i = 1, (if alongX then field.Columns else field.Rows) + 1 do
					local c, r = if alongX then i else line, if alongX then line else i
					local falls = wet(c, r)
						and wet(c + ox, r + oz)
						and not slid[((r - 1) * field.Columns + c) * 4 + side]
						and not (covered(c, r) and covered(c + ox, r + oz))
					local top = if falls then terrace(field, c, r) else 0
					local foot = if falls then terrace(field, c + ox, r + oz) else 0
					falls = falls and foot < top
					if first > 0 and not (falls and top == high and foot == low) then
						step(side, line, first, i - 1, high, low)
						first = 0
					end
					if falls and first == 0 then
						first, high, low = i, top, foot
					end
				end
			end
		end
	end
	if field.Level < 2 then
		return
	end

	local function shore(column: number, row: number): boolean
		if plain(field, column, row) then
			return true
		end
		for side = 1, 4 do
			if spills[beyond(side, column - Land.OutX[side], row - Land.OutZ[side])] then
				return false
			end
		end
		return true
	end
	Land.Breathe(field.Memo, 60)
	-- A corner is cut off as far as the water is wide there: a stream one cell wide keeps flowing round its bends
	local broad = if field.Level >= 3 then LandStyle.BankWide else LandStyle.BankWideFar
	-- On a mountain a bank is a thin lip that hangs a little over the riser: in its plane the two would flicker
	local tall = if field.Peak then MOUNTAIN.BankTall else LandStyle.GrassThick
	local out = if field.Peak then MOUNTAIN.BankOut else 0
	-- A strip of sand `bank` wide along the water and, close up, shallow water beside it
	local function strip(frame: CFrame, long: number, seed: number, bank: number, bare: boolean?)
		b:Block(long, tall, bank + out, frame * at(0, LandStyle.BankTop - tall / 2, (out - bank) / 2), COLORS.Sand, ON)
		if field.Level >= 4 and not bare then
			local wide = if bank < broad
				then LandStyle.ShallowsNarrow
				else between(seed, LandStyle.Shallows[1], LandStyle.Shallows[2])
			b:Block(long, 0.01, wide, frame * at(0, WATER_TOP - 0.003, -bank - wide / 2), COLORS.Shallow, ON)
		end
	end
	local function open(column: number, row: number): boolean
		return wet(column, row) and not covered(column, row)
	end
	for _, layer in layers(field, open) do
		local meadow = if field.Peak and layer.Tier > 0 then Hills.Meadow(field.Peak, layer.Tier) else LAND.Grass
		Land.Breathe(field.Memo, 210)
		local edges, cuts = Land.Edge(
			field.Columns,
			field.Rows,
			layer.Has,
			function(column, row)
				return shore(column, row) and not (field.Peak ~= nil and wet(column, row))
			end,
			LandStyle.CornerCut,
			function(column, row, x, z)
				-- Not across a step: the meadow over the corner would stick out into the air
				if
					field.Peak
					and (
						terrace(field, column + x, row) ~= layer.Up
						or terrace(field, column, row + z) ~= layer.Up
						or terrace(field, column + x, row + z) ~= layer.Up
					)
				then
					return 0.001
				end
				return if layer.Has(column - x, row - z) then LandStyle.CornerCut else 1
			end
		)
		Land.Breathe(field.Memo, 160)
		for _, edge in edges do
			local alongX = edge.Side % 2 == 1
			local ox, oz = Land.OutX[edge.Side], Land.OutZ[edge.Side]
			-- Slim beside water that is one cell wide anywhere along it: most of the cell stays water
			local bank = broad
			for i = edge.A, edge.B do
				if not wet((if alongX then i else edge.Line) - ox, (if alongX then edge.Line else i) - oz) then
					bank = LandStyle.BankNarrow
					break
				end
			end
			-- Where the bank turns outwards it goes round the corner
			local a = if edge.TrimA > 0 then edge.TrimA * CELL else -bank
			local z = if edge.TrimB > 0 then edge.TrimB * CELL else -bank
			local long = (edge.B - edge.A + 1) * CELL - a - z
			if long < 0.012 then
				continue
			end
			local middle = if alongX
				then (px(field, edge.A) + px(field, edge.B) + a - z) / 2
				else (pz(field, edge.A) + pz(field, edge.B) + a - z) / 2
			local line = if alongX then pz(field, edge.Line) + oz * CELL / 2 else px(field, edge.Line) + ox * CELL / 2
			local frame = CFrame.new(
				if alongX then middle else line,
				field.Y + layer.Up + field.Lift,
				if alongX then line else middle
			) * CFrame.Angles(0, math.atan2(ox, oz), 0)
			local cell = cellOf(field, if alongX then edge.A else edge.Line, if alongX then edge.Line else edge.A)
			if again(b, field, `b{edge.Side}.{cell}`, `{edge.B}.{a}.{z}.{bank}`) then
				continue
			end
			local c1, r1 = if alongX then edge.A else edge.Line, if alongX then edge.Line else edge.A
			local c2, r2 = if alongX then edge.B else edge.Line, if alongX then edge.Line else edge.B
			if rough(field, c1, r1, c2, r2) then
				local side = Vector3.new(ox, 0, oz)
				drape(field, {
					C1 = if alongX then c1 - 0.5 + a / CELL else c1 + ox / 2,
					R1 = if alongX then r1 + oz / 2 else r1 - 0.5 + a / CELL,
					C2 = if alongX then c2 + 0.5 - z / CELL else c2 + ox / 2,
					R2 = if alongX then r2 + oz / 2 else r2 + 0.5 - z / CELL,
				}, function(piece, along)
					local turn = if piece.RightVector:Dot(side) > 0 then 90 else -90
					b:Block(
						along + 0.008,
						tall,
						bank,
						piece * at(0, 0, 0, 0, turn, 0) * at(0, 0.01 - tall / 2, -bank / 2),
						COLORS.Sand,
						ON
					)
				end)
			else
				strip(frame, long, cell + edge.Side, bank)
			end
		end
		for _, cut in cuts do
			if cut.Size < 0.01 then
				continue
			end
			-- Meadow over the corner, with the bank along its slope
			local leg = cut.Size * CELL
			local long, deep = leg * math.sqrt(2), leg / math.sqrt(2)
			local lift = field.Rise(cut.C, cut.R) + field.Lift + (if hilly(field, cut.C, cut.R) then 0.012 else 0)
			local corner = CFrame.new(
				px(field, cut.C) + cut.X * CELL / 2,
				field.Y + lift,
				pz(field, cut.R) + cut.Z * CELL / 2
			) * CFrame.Angles(0, math.atan2(cut.X, cut.Z), 0) -- Z points into the corner
			local inland = plain(field, cut.C + cut.X, cut.R) and plain(field, cut.C, cut.R + cut.Z)
			local bank = if wet(cut.C - cut.X, cut.R - cut.Z) then broad else LandStyle.BankNarrow
			if again(b, field, `c{cellOf(field, cut.C, cut.R)}.{cut.X}.{cut.Z}`, `{cut.Size}{inland}{bank}`) then
				continue
			end
			if inland then -- and not over the brink
				b:Block(long, tall, deep, corner * at(0, -tall / 2 - 0.001, -deep / 2), meadow, ON)
			end
			-- No shallows across the bend of a narrow stream: they would lie right over it
			strip(corner * CFrame.new(0, 0, -deep), long + bank * 0.8, cut.C * 31 + cut.R, bank, bank < broad)
		end
	end
	if field.Level < 3 then
		return
	end
	-- Ripples, and water lilies here and there
	for row = 1, field.Rows do
		for column = 1, field.Columns do
			if field.Char(column, row) ~= WATER or covered(column, row) then
				continue
			end
			local cell = cellOf(field, column, row)
			local dice = hash(cell * 1.93)
			if dice > (if field.Level >= 4 then 0.88 else 0.94) then
				local wide = wet(column - 1, row) and wet(column + 1, row)
				if not again(b, field, `r{cell}`, `{wide}`) then
					b:Block(
						if wide then 0.055 else 0.01,
						0.008,
						if wide then 0.008 else 0.05,
						at(
							px(field, column),
							field.Y + terrace(field, column, row) + field.Lift + WATER_TOP + 0.001,
							pz(field, row)
						),
						COLORS.Shallow:Lerp(COLORS.Foam, 0.5),
						ON
					)
				end
			elseif dice < 0.05 and field.Level >= 4 and not again(b, field, `r{cell}`, "") then
				local x, z = px(field, column), pz(field, row)
				local y = field.Y + terrace(field, column, row) + field.Lift + WATER_TOP
				b:Drum(0.034, 0.01, at(x, y + 0.004, z), LAND.MossDark, ON)
				b:Ball(0.016, at(x + 0.008, y + 0.012, z), LAND.Flowers[1 + cell % #LAND.Flowers], ON)
			end
		end
	end
end

-- Roads --------------------------------------------------------------------------------------------------------------

type Run = { Along: string, Line: number, A: number, B: number }

-- Straight lines of cells, both ways. A cell without neighbours is a line of one along X.
local function runsOf(field: Field, has: Land.Has): { Run }
	local runs: { Run } = {}
	for _, along in { "X", "Z" } do
		local alongX = along == "X"
		for line = 1, if alongX then field.Rows else field.Columns do
			local first: number? = nil
			for i = 1, (if alongX then field.Columns else field.Rows) + 1 do
				local c, r = if alongX then i else line, if alongX then line else i
				if has(c, r) then
					first = first or i
				elseif first then
					local alone = first == i - 1
					if not alone or (alongX and not has(first, line - 1) and not has(first, line + 1)) then
						table.insert(runs, { Along = along, Line = line, A = first, B = i - 1 })
					end
					first = nil
				end
			end
		end
	end
	return runs
end

local function roads(b: Kit.Sketch, field: Field)
	local view, level = field.View, field.Level
	local char = field.Char
	local function road(column: number, row: number): boolean
		return char(column, row) == ROAD
	end
	local deep = if field.Peak and level < 2 then 0.07 else 0.03 -- a slant from afar is as thick as it stands over the ground
	local top = if view.Paved then COLORS.Paved else COLORS.Road
	local edge = if view.Paved then COLORS.PavedEdge else COLORS.RoadEdge
	local wide = CELL * 0.88
	local kerbs = level >= 4

	-- Squares first: places where several roads run side by side
	local inside: { [number]: boolean } = {} -- cells within such a place
	local paved: { [number]: number } = {}
	for row = 1, field.Rows do
		for column = 1, field.Columns do
			if road(column, row) then
				paved[(row - 1) * field.Columns + column] = 1 + terrace(field, column, row)
			end
		end
	end
	Land.Breathe(field.Memo, 120)
	local squares = Land.Rects(field.Columns, field.Rows, nil, paved)
	Land.Breathe(field.Memo, 210)
	for _, rect in squares do
		if rect.C2 > rect.C1 and rect.R2 > rect.R1 then
			for r = rect.R1, rect.R2 do
				for c = rect.C1, rect.C2 do
					inside[cellOf(field, c, r)] = true
				end
			end
			if again(b, field, `q{cellOf(field, rect.C1, rect.R1)}`, `{rect.C2}.{rect.R2}`) then
				continue
			end
			if rough(field, rect.C1, rect.R1, rect.C2, rect.R2) then
				for r = rect.R1, rect.R2 do
					drape(field, { C1 = rect.C1 - 0.4, R1 = r, C2 = rect.C2 + 0.4, R2 = r }, function(frame, long)
						b:Block(CELL * 1.02, 0.03, long + 0.006, frame * at(0, LandStyle.RoadTop - 0.015, 0), top, ON)
					end)
				end
				continue
			end
			local x, z = (px(field, rect.C1) + px(field, rect.C2)) / 2, (pz(field, rect.R1) + pz(field, rect.R2)) / 2
			local w, d = (rect.C2 - rect.C1) * CELL + wide, (rect.R2 - rect.R1) * CELL + wide
			local y = field.Y + rect.Kind - 1
			b:Block(w, 0.03, d, at(x, y + LandStyle.RoadTop - 0.015, z), top, ON)
			if kerbs then
				b:Block(w + 0.01, 0.03, d + 0.01, at(x, y + LandStyle.RoadTop - 0.02, z), edge, ON)
			end
		end
	end
	local function square(column: number, row: number): boolean
		return inside[cellOf(field, column, row)] == true
	end
	local slopes: { [number]: boolean } = {} -- where a lane climbs, by the upper cell and the side
	Land.Breathe(field.Memo, 210)
	for _, stroke in Hills.Strokes(field.Columns, field.Rows, road, square) do
		local slants = stroke.C1 ~= stroke.C2 and stroke.R1 ~= stroke.R2
		local bends = slants or stroke.C1 % 1 + stroke.C2 % 1 + stroke.R1 % 1 + stroke.R2 % 1 > 0
		local past = wide * (if bends then 0.42 else 1)
		local flats: { Hills.Flat }? = nil
		if field.Peak then
			flats = Hills.Flats(stroke, field.Rise, past / 2 / CELL, function(c1, r1, c2, r2)
				local up = field.Rise(c1, r1) > field.Rise(c2, r2)
				local c, r = if up then c1 else c2, if up then r1 else r2
				local dc, dr = (if up then c2 else c1) - c, (if up then r2 else r1) - r
				local side = if dr < 0 then 1 elseif dc > 0 then 2 elseif dr > 0 then 3 else 4
				slopes[cellOf(field, c, r) * 4 + side] = true
			end)
		end
		-- Rows of the whole grid in the key: the terraces of the back have roads in the same places
		local key = `p{stroke.C1}.{field.First + stroke.R1}.{stroke.C2}.{field.First + stroke.R2}`
		if again(b, field, key, "") then
			continue
		end
		-- A little further than it is long, so that the pieces join up at a bend and on a slope
		local lift = LandStyle.RoadTop - (if slants then 0.0006 else 0)
		local function piece(frame: CFrame, long: number)
			b:Block(wide, deep, long, frame * at(0, lift - deep / 2, 0), top, ON)
			if kerbs then
				b:Block(wide + 0.01, 0.03, long + 0.01, frame * at(0, lift - 0.02, 0), edge, ON)
			end
		end
		if flats == nil then
			drape(field, stroke, function(frame, long)
				piece(frame, long + past)
			end)
			continue
		end
		local dc, dr = stroke.C2 - stroke.C1, stroke.R2 - stroke.R1
		local cells = math.sqrt(dc * dc + dr * dr)
		-- From its beginning, Z along it
		local start = CFrame.new(on(field, stroke.C1, stroke.R1))
			* CFrame.Angles(0, if cells > 0 then math.atan2(dc, dr) else math.pi / 2, 0)
		Hills.Lay(
			flats,
			MOUNTAIN.RoadOver[math.max(level, 1)],
			if level < 2 then MOUNTAIN.RoadPoke else 0.001,
			MOUNTAIN.RoadRun,
			CityPeopleConfig.StairRun,
			function(t0, h0, t1, h1)
				local far, tall = (t1 - t0) * CELL, math.abs(h1 - h0)
				if tall < 1e-4 then
					piece(start * CFrame.new(0, h0, (t0 + t1) / 2 * CELL), far + 0.004)
				elseif t1 - t0 <= MOUNTAIN.RoadRun + 0.01 then
					-- One step: solid down to the ground
					local frame = start
						* CFrame.new(0, math.min(h0, h1) + lift, (t0 + t1) / 2 * CELL)
						* CFrame.Angles(0, if h1 > h0 then 0 else math.pi, 0)
					b:Wedge(wide, tall, far, frame * at(0, tall / 2, 0), top, ON)
					if kerbs then
						b:Wedge(wide + 0.01, tall, far, frame * at(0, tall / 2 - 0.005, 0), edge, ON)
					end
				else
					piece(
						start
							* CFrame.new(
								0,
								(h0 + h1) / 2 + (if level < 2 then MOUNTAIN.RoadPoke / 2 else 0),
								(t0 + t1) / 2 * CELL
							)
							* CFrame.Angles(math.atan2(h0 - h1, far), 0, 0),
						math.sqrt(far * far + tall * tall) + 0.004
					)
				end
			end
		)
	end
	-- Where a square lies across a step: a slope for each of its cells. They stand in the lower ones
	if field.Peak and level >= 2 then
		Land.Breathe(field.Memo, 210)
		local run = CELL * MOUNTAIN.RoadRun
		for row = 1, field.Rows do
			for column = 1, field.Columns do
				if not road(column, row) then
					continue
				end
				local high = terrace(field, column, row)
				for side = 1, 4 do
					local ox, oz = Land.OutX[side], Land.OutZ[side]
					if not road(column + ox, row + oz) or slopes[cellOf(field, column, row) * 4 + side] then
						continue
					end
					local low = terrace(field, column + ox, row + oz)
					if low >= high or again(b, field, `S{cellOf(field, column, row)}.{side}`, `{low}`) then
						continue
					end
					local out = CFrame.new(
						px(field, column) + ox * CELL / 2,
						field.Y + low,
						pz(field, row) + oz * CELL / 2
					) * CFrame.Angles(0, math.atan2(ox, oz), 0)
					local tall = high - low
					b:Wedge(wide, tall, run, out * at(0, LandStyle.RoadTop + tall / 2, run / 2, 0, 180, 0), top, ON)
				end
			end
		end
	end
	if level >= 4 then
		-- Stones and ruts, so that a long road is no ribbon
		for row = 1, field.Rows do
			for column = 1, field.Columns do
				local cell = cellOf(field, column, row)
				if
					road(column, row)
					and not field.Water(column, row)
					and hash(cell * 2.7) > 0.88
					and not again(b, field, `k{cell}`, "")
				then
					b:Drum(
						between(cell, 0.014, 0.022),
						0.03,
						at(
							px(field, column) + between(cell + 1, -0.01, 0.01),
							field.Y + field.Rise(column, row) + LandStyle.RoadTop - 0.012,
							pz(field, row) + between(cell + 2, -0.01, 0.01)
						),
						top:Lerp(edge, 0.45),
						ON
					)
				end
			end
		end
	end

	-- Bridges
	local function bridge(column: number, row: number): string?
		return if column <= field.Columns then field.Bridge[(row - 1) * field.Columns + column] else nil
	end
	local done: { [number]: boolean } = {}
	for row = 1, field.Rows do
		for column = 1, field.Columns do
			local along = bridge(column, row)
			if along == nil or done[cellOf(field, column, row)] then
				continue
			end
			local alongX = along == "X"
			local c2, r2 = column, row
			while bridge(if alongX then c2 + 1 else c2, if alongX then r2 else r2 + 1) == along do
				c2, r2 = if alongX then c2 + 1 else c2, if alongX then r2 else r2 + 1
			end
			-- And across, for a broad road
			local across = 1
			while across < 4 and bridge(if alongX then c2 else c2 + 1, if alongX then r2 + 1 else r2) == along do
				c2, r2 = if alongX then c2 else c2 + 1, if alongX then r2 + 1 else r2
				across += 1
			end
			for r = row, r2 do
				for c = column, c2 do
					done[cellOf(field, c, r)] = true
				end
			end
			local span = (if alongX then c2 - column else r2 - row) + 1
			local long = span * CELL + 0.04
			local broad = across * CELL + 0.006
			local frame = CFrame.new(
				(px(field, column) + px(field, c2)) / 2,
				field.Y + math.max(field.Rise(column, row), field.Rise(c2, r2)),
				(pz(field, row) + pz(field, r2)) / 2
			) * CFrame.Angles(0, if alongX then math.rad(90) else 0, 0) -- Z along the bridge
			local wood = if view.Paved then COLORS.Wall else LAND.WoodLight
			local dark = if view.Paved then COLORS.WallDark else LAND.Wood
			if again(b, field, `d{cellOf(field, column, row)}`, `{c2}.{r2}`) then
				continue
			end
			b:Block(broad, 0.026, long, frame * at(0, LandStyle.BridgeTop - 0.013, 0), wood, ON)
			if level < 2 then
				continue
			end
			for _, side in { -1, 1 } do
				local x = side * (broad / 2 - 0.006)
				if level < 4 or span < 3 then
					b:Block(0.01, 0.026, long, frame * at(x, 0.024, 0), dark, ON)
					continue
				end
				-- The rail rises over the middle
				local ramp = long * 0.34
				local rise = math.min(0.024, long * 0.08)
				local lean = math.deg(math.atan2(rise, ramp))
				local slope = math.sqrt(ramp * ramp + rise * rise) + 0.008
				b:Block(0.012, 0.014, long - ramp * 2 + 0.006, frame * at(x, 0.034 + rise, 0), dark, ON)
				for _, fore in { -1, 1 } do
					b:Block(
						0.011,
						0.013,
						slope,
						frame * at(x, 0.034 + rise / 2, fore * (long / 2 - ramp / 2), fore * lean, 0, 0),
						dark,
						ON
					)
					b:Block(0.016, 0.05, 0.016, frame * at(x, 0.02, fore * (long / 2 - 0.012)), dark, ON)
				end
			end
			if level >= 4 then
				for i = 1, span do
					b:Block(
						broad - 0.02,
						0.008,
						0.006,
						frame * at(0, LandStyle.BridgeTop, ((i - 0.5) / span - 0.5) * long),
						dark,
						ON
					)
				end
			end
		end
	end

	-- Down to the next shelf
	if field.Below then
		local grid = GridConfig.Grids[view.Id]
		for column = 1, field.Columns do
			if
				road(column, field.Rows)
				and string.byte(view.Cells, (field.First + field.Rows) * grid.Columns + column) == ROAD
			then
				local topAt =
					Vector3.new(px(field, column), field.Y + 0.05, pz(field, field.Rows) + LandStyle.LadderOut)
				local foot = Vector3.new(topAt.X, field.Y - field.Drop, topAt.Z + LandStyle.LadderLean)
				local along = CFrame.lookAt(foot, topAt)
				local length = (topAt - foot).Magnitude
				if again(b, field, `h{cellOf(field, column, field.Rows)}`, "") then
					continue
				end
				if level < 3 then
					b:Block(0.06, 0.014, length, along * CFrame.new(0, 0, -length / 2), LAND.WoodLight, ON)
					continue
				end
				for _, side in { -1, 1 } do
					b:Block(0.014, 0.014, length, along * CFrame.new(side * 0.03, 0, -length / 2), LAND.WoodLight, ON)
				end
				local rungs = if level >= 4 then 7 else 4
				for i = 1, rungs do
					b:Block(0.064, 0.012, 0.016, along * CFrame.new(0, 0, -length * i / (rungs + 1)), LAND.Path, ON)
				end
			end
		end
	end
end

-- Kingdom walls ------------------------------------------------------------------------------------------------------

local function walls(b: Kit.Sketch, field: Field)
	local view, level = field.View, field.Level
	local char = field.Char
	local function gate(column: number, row: number): boolean
		return plain(field, column, row) and view.Taken[cellOf(field, column, row)] == "Gatehouse"
	end
	local function towered(column: number, row: number): boolean -- somebody built a tower there
		return plain(field, column, row) and view.Taken[cellOf(field, column, row)] == "Watchtower"
	end
	local function wall(column: number, row: number): boolean
		return char(column, row) == STONE and not gate(column, row)
	end
	local function joins(column: number, row: number): boolean
		return char(column, row) == STONE or gate(column, row) or towered(column, row)
	end
	local high, wide = WALL.Height * CELL, WALL.Width * CELL
	if field.Peak and level < 1 then
		afar(field, wall, function(key, sign, frame, broad, long)
			if again(b, field, `m{key}`, sign) then
				return
			end
			b:Block(broad * WALL.Width, high + 0.06, long, frame * at(0, high / 2 - 0.03, 0), COLORS.Wall, ON)
		end)
		return
	end
	local runs: { Run } = {}
	for _, layer in layers(field, wall) do
		for _, run in runsOf(field, layer.Has) do
			table.insert(runs, run)
		end
	end
	for _, run in runs do
		local alongX = run.Along == "X"
		local c1, r1 = if alongX then run.A else run.Line, if alongX then run.Line else run.A
		local c2, r2 = if alongX then run.B else run.Line, if alongX then run.Line else run.B
		-- Up against a gatehouse or a watchtower
		local a = if joins(if alongX then c1 - 1 else c1, if alongX then r1 else r1 - 1) then 0.5 else 0.2
		local z = if joins(if alongX then c2 + 1 else c2, if alongX then r2 else r2 + 1) then 0.5 else 0.2
		local long = ((run.B - run.A) + a + z) * CELL
		local frame = CFrame.new(
			(px(field, c1) + px(field, c2)) / 2,
			field.Y + terrace(field, c1, r1),
			(pz(field, r1) + pz(field, r2)) / 2
		) * CFrame.Angles(0, if alongX then math.rad(90) else 0, 0)
		-- After the turn Z runs along the wall, towards higher cells
		frame *= CFrame.new(0, 0, (z - a) / 2 * CELL)
		if again(b, field, `m{run.Along}{cellOf(field, c1, r1)}`, `{run.B}.{a}.{z}`) then
			continue
		end
		if rough(field, c1, r1, c2, r2) then
			drape(field, {
				C1 = if alongX then c1 - a else c1,
				R1 = if alongX then r1 else r1 - a,
				C2 = if alongX then c2 + z else c2,
				R2 = if alongX then r2 else r2 + z,
			}, function(sloping, along)
				local piece = upright(sloping)
				b:Block(wide, high + 0.03, along + 0.01, piece * at(0, high / 2 - 0.025, 0), COLORS.Wall, ON)
				if level >= 2 then
					b:Block(wide * 1.35, 0.03, along + 0.006, piece * at(0, high - 0.005, 0), COLORS.WallTop, ON)
				end
				local count = if level >= 3 then math.max(1, math.floor(along / (CELL * 1.5) + 0.5)) else 0
				for i = 1, count do
					local go = ((i - 0.5) / count - 0.5) * along
					b:Block(wide * 1.36, 0.042, CELL * 0.7, piece * at(0, high + 0.028, go), COLORS.WallTop, ON)
				end
			end)
			continue
		end
		b:Block(wide, high, long, frame * at(0, high / 2 - 0.01, 0), COLORS.Wall, ON)
		if level < 2 then
			continue
		end
		b:Block(wide * 1.35, 0.018, long, frame * at(0, high - 0.002, 0), COLORS.WallTop, ON)
		if level >= 3 then
			if level >= 4 or field.Peak == nil then
				b:Block(wide * 1.2, 0.05, long, frame * at(0, 0.01, 0), COLORS.WallDark, ON)
			end
			-- Battlements
			local step = if level >= 4 then CELL * 1.7 else CELL * 3
			local count = math.max(1, math.floor(long / step + 0.5))
			for i = 1, count do
				b:Block(
					wide * 1.36,
					0.028,
					step * 0.5,
					frame * at(0, high + 0.02, ((i - 0.5) / count - 0.5) * long),
					COLORS.WallTop,
					ON
				)
			end
		end
	end
	if level < 1 then
		return
	end
	-- A round tower wherever the wall turns, forks or ends
	local built: { [number]: boolean } = {}
	for row = 1, field.Rows do
		for column = 1, field.Columns do
			if not wall(column, row) then
				continue
			end
			local left, right = joins(column - 1, row), joins(column + 1, row)
			local front, rear = joins(column, row - 1), joins(column, row + 1)
			local through = (left and right and not front and not rear) or (front and rear and not left and not right)
			local cell = cellOf(field, column, row)
			if
				through
				or built[cell - 1]
				or built[cell - field.Columns]
				or gate(column - 1, row)
				or gate(column + 1, row)
			then
				continue
			end
			if gate(column, row - 1) or gate(column, row + 1) then
				continue
			end
			built[cell] = true
			local x, z = px(field, column), pz(field, row)
			local foot = field.Y + field.Rise(column, row)
			local size, tall = WALL.Tower * CELL, WALL.TowerHeight * CELL
			if again(b, field, `t{cell}`, "") then
				continue
			end
			b:Drum(size, tall, at(x, foot + tall / 2 - 0.01, z), COLORS.Wall:Lerp(COLORS.WallDark, 0.25), ON)
			if level < 2 then
				continue
			end
			b:Drum(size * 1.2, 0.026, at(x, foot + tall, z), COLORS.WallTop, ON)
			b:Blob(size * 1.06, size * 1.9, size * 1.06, at(x, foot + tall + 0.02, z), COLORS.TowerRoof, ON)
			if level >= 3 then
				b:Ball(0.02, at(x, foot + tall + 0.02 + size * 0.95, z), COLORS.TowerTip, ON)
				if level >= 4 or field.Peak == nil then
					b:Drum(size * 1.12, 0.05, at(x, foot + 0.015, z), COLORS.WallDark, ON)
				end
			end
			if level >= 4 then
				for i, angle in { 20, 140, 260 } do
					b:Block(
						0.012,
						0.032,
						0.008,
						at(x, foot + tall * (if i % 2 == 0 then 0.5 else 0.68), z, 0, angle, 0)
							* CFrame.new(0, 0, -size / 2),
						COLORS.Hole,
						ON
					)
				end
			end
		end
	end
end

-- Whether the ground falls so fast there that rock shows
local function steep(field: Field, column: number, row: number): boolean
	local x = field.Rise(column + 1, row) - field.Rise(column - 1, row)
	local z = field.Rise(column, row + 1) - field.Rise(column, row - 1)
	return math.sqrt(x * x + z * z) / 2 > LandStyle.Hills.Steep
end

-- What grows by itself -----------------------------------------------------------------------------------------------

local function nature(b: Kit.Sketch, field: Field)
	local view, level = field.View, field.Level
	if level < 2 then
		return
	end
	local ways: { [number]: boolean } = {}
	for _, way in GridConfig.Ways do
		if way.A == view.Id then
			ways[(way.RowA - 1) * field.Columns + way.ColumnA] = true
		elseif way.B == view.Id then
			ways[(way.RowB - 1) * field.Columns + way.ColumnB] = true
		end
	end
	local function free(column: number, row: number): boolean
		local cell = cellOf(field, column, row)
		return field.Char(column, row) == 46 and not view.Taken[cell] and not ways[cell]
	end
	-- Reeds on the banks
	if level >= 4 then
		for row = 1, field.Rows do
			for column = 1, field.Columns do
				local cell = cellOf(field, column, row)
				if
					hash(cell * 3.17 + field.Columns) > LandStyle.Reeds
					and free(column, row)
					and (field.Water(column - 1, row) or field.Water(column + 1, row))
					and not again(b, field, `v{cell}`, "")
				then
					local x, y, z = px(field, column), field.Y + field.Rise(column, row), pz(field, row)
					local tall = between(cell, 0.04, 0.06)
					b:Block(0.008, tall, 0.008, at(x, y + tall / 2, z, 0, 0, 8), LAND.Moss, ON)
					b:Blob(0.013, 0.024, 0.013, at(x - tall * 0.07, y + tall, z), LAND.EarthDark, ON)
				end
			end
		end
	end
	Land.Breathe(field.Memo, 60)
	-- Everything else grows where three by three cells are free, so that the meadow stays calm
	for row = 2, field.Rows - 1, 3 do
		for column = 2, field.Columns - 1, 3 do
			local open = true
			for r = row - 1, row + 1 do
				for c = column - 1, column + 1 do
					open = open and free(c, r)
				end
			end
			local cell = cellOf(field, column, row)
			local dice = hash(cell * 3.17 + field.Columns)
			if not open or again(b, field, `v{cell}`, "") then
				continue
			end
			if field.Peak then
				-- Trees in groups: a wood here, open meadow there
				local grove = hash((column // MOUNTAIN.Grove) * 57.3 + (row // MOUNTAIN.Grove) * 131.7 + field.Columns)
				if grove > MOUNTAIN.GroveFrom then
					dice = if dice > MOUNTAIN.GroveTree then math.max(dice, LandStyle.TreeFrom + 0.01) else dice
				elseif dice > LandStyle.TreeFrom then
					dice = LandStyle.MeadowFrom + 0.01
				end
			end
			local c, r = column + between(cell + 11, -0.4, 0.4), row + between(cell + 12, -0.4, 0.4)
			local x, y, z = px(field, c), field.Y + field.Rise(c, r), pz(field, r)
			if dice > LandStyle.TreeFrom then
				local size = between(cell + 5, 0.75, 1.1)
				local leaves = if hash(cell + 7) > 0.82
					then LAND.Blossom
					elseif hash(cell + 7) > 0.4 then LAND.Leaf
					else LAND.Moss
				b:Drum(0.024 * size, 0.09 * size, at(x, y + 0.04 * size, z), LAND.Wood, ON)
				b:Blob(0.115 * size, 0.11 * size, 0.115 * size, at(x, y + 0.125 * size, z), leaves, ON)
				if level >= 4 then
					b:Ball(0.075 * size, at(x + 0.02, y + 0.17 * size, z + 0.006), leaves:Lerp(WHITE, 0.14), ON)
				end
			elseif level >= 3 and dice > LandStyle.RockFrom and steep(field, column, row) then
				-- Rock breaks out of the slope
				local size = between(cell + 2, 0.035, 0.065)
				b:Block(
					size * 1.3,
					size,
					size,
					at(x, y + size * 0.1, z, dice * 40 - 20, cell * 77, dice * 30),
					if cell % 3 == 0 then LAND.RockDark else LAND.Rock,
					ON
				)
			elseif level >= 3 and dice > LandStyle.MeadowFrom then
				b:Blob(0.075, 0.05, 0.065, at(x, y + 0.012, z), LAND.Leaf, ON)
				if level >= 4 then
					b:Blob(0.045, 0.036, 0.045, at(x + 0.03, y + 0.008, z + 0.016), LAND.LeafLight, ON)
				end
			elseif level >= 3 and dice < 0.2 and not hilly(field, column, row) then
				-- Lighter grass
				b:Drum(between(cell, 0.1, 0.15), 0.02, at(x, y - 0.0075, z), LAND.GrassLight, ON)
			elseif level >= 4 and dice < 0.42 then
				for i = 1, 3 do
					b:Ball(
						0.015,
						at(x + between(cell + i, -0.04, 0.04), y + 0.008, z + between(cell - i, -0.04, 0.04)),
						LAND.Flowers[1 + math.floor(hash(cell + i * 9) * #LAND.Flowers) % #LAND.Flowers],
						ON
					)
				end
			end
		end
	end
	-- Crags round the sides of a rocky hill, wherever nothing is built or painted
	if level >= 3 then
		local crags = LandStyle.Hills.Crags[level - 2]
		for _, mound in Grid.Mounds(view.Id) do
			if not mound.Rocky then
				continue
			end
			local hill = GridConfig.Hills[view.Id][mound.Index]
			for slot = 1, crags do
				local seed = mound.Index * 211 + slot * 17 + crags
				local angle = (slot + between(seed, -0.3, 0.3)) / crags * math.pi * 2
				for _, far in LandStyle.Hills.CragFar do
					local c = hill.Column + math.sin(angle) * hill.Wide * far
					local r = hill.Row + math.cos(angle) * hill.Deep * far - field.First
					local column, row = math.round(c), math.round(r)
					if row < 1 or row > field.Rows or not free(column, row) then
						continue
					end
					if not again(b, field, `j{mound.Index}.{slot}`, `{cellOf(field, column, row)}`) then
						local size = between(seed + 1, LandStyle.Hills.CragSize[1], LandStyle.Hills.CragSize[2])
						-- Long along the slope and half in the ground
						b:Block(
							size * between(seed + 6, 1.3, 1.9),
							size * between(seed + 2, 0.5, 0.8),
							size,
							at(
								px(field, c),
								field.Y + field.Rise(c, r) + size * 0.04,
								pz(field, r),
								between(seed + 3, -14, 14),
								math.deg(angle) + between(seed + 4, -25, 25),
								between(seed + 5, -12, 12)
							),
							LAND.Rock:Lerp(LAND.RockDark, between(seed + 7, 0.1, 0.7)),
							ON
						)
					end
					break
				end
			end
		end
	end
	-- The ways to other districts: a ring of stones round a hole with a ladder in it
	if level >= 3 then
		for _, way in GridConfig.Ways do
			local down = if way.A == view.Id
				then (way.RowA - 1) * field.Columns + way.ColumnA
				elseif way.B == view.Id then (way.RowB - 1) * field.Columns + way.ColumnB
				else 0
			local row = (down - 1) // field.Columns + 1 - field.First
			if down == 0 or row < 1 or row > field.Rows then
				continue
			end
			local x, z = px(field, (down - 1) % field.Columns + 1), pz(field, row)
			if again(b, field, `u{down}`, "") then
				continue
			end
			local ground = field.Y + terrace(field, (down - 1) % field.Columns + 1, row)
			b:Drum(0.07, 0.03, at(x, ground + 0.004, z), LAND.Rock, ON)
			b:Drum(0.047, 0.03, at(x, ground + 0.0065, z), COLORS.Hole, ON)
			if level >= 4 then
				for _, side in { -1, 1 } do
					b:Block(
						0.007,
						0.05,
						0.007,
						at(x + side * 0.012, ground + 0.02, z + 0.014, 10, 0, 0),
						LAND.WoodLight,
						ON
					)
				end
				b:Block(0.024, 0.006, 0.006, at(x, ground + 0.032, z + 0.016), LAND.WoodLight, ON)
			end
		end
	end
end

-- The rim ------------------------------------------------------------------------------------------------------------

local EARTHS = { LAND.Earth, LAND.EarthDark, LAND.Rock, LAND.Earth, LAND.RockDark }

local function boulder(b: Kit.Sketch, place: Vector3, size: number, seed: number)
	b:Block(
		size * between(seed, 0.9, 1.35),
		size * between(seed + 1, 0.75, 1.1),
		size * between(seed + 2, 0.8, 1.1),
		CFrame.new(place)
			* CFrame.Angles(between(seed + 3, -0.3, 0.3), between(seed + 4, -1.5, 1.5), between(seed + 5, -0.3, 0.3)),
		EARTHS[seed % #EARTHS + 1],
		ON
	)
end

-- Moss that has run over the rim like icing
local function drip(b: Kit.Sketch, place: Vector3, outward: Vector3, width: number, seed: number)
	b:Blob(
		width,
		width * between(seed, 0.5, 0.95),
		0.11,
		CFrame.new(place - outward * 0.03 - Vector3.new(0, width * 0.14, 0))
			* CFrame.Angles(0, math.atan2(-outward.X, -outward.Z), 0),
		if hash(seed + 1) > 0.35 then LAND.Moss else LAND.Moss:Lerp(LAND.MossDark, 0.6),
		ON
	)
end

-- Rows of drips and rocks along a straight rim from `start`, `along` it
local function skirt(b: Kit.Sketch, start: Vector3, stop: Vector3, outward: Vector3, level: number, seed: number)
	local long = (stop - start).Magnitude
	local count = math.max(1, math.floor(long / (if level >= 4 then 0.2 else 0.34) + 0.5))
	for i = 1, count do
		local place = start:Lerp(stop, (i - 0.5 + between(seed + i, -0.16, 0.16)) / count)
		drip(b, place + Vector3.new(0, BASE_TOP - 0.02, 0), outward, between(seed + i * 3, 0.17, 0.3), seed + i * 5)
	end
	if level < 3 then
		return
	end
	local rocks = math.max(1, math.floor(long / (if level >= 4 then 0.36 else 0.62) + 0.5))
	for i = 1, rocks do
		local place = start:Lerp(stop, (i - 0.5) / rocks) - outward * 0.09
		boulder(
			b,
			place - Vector3.new(0, between(seed + i * 9, 0.17, 0.24), 0),
			between(seed + i, 0.15, 0.21),
			seed + i * 13
		)
	end
end

local function shoulder(b: Kit.Sketch, view: View, level: number, memo: Land.Memo?)
	local grid = GridConfig.Grids[view.Id]
	local side = math.sign(grid.Center.X)
	local w, d = grid.Columns * CELL + LEDGE * 2, grid.Rows * CELL + LEDGE * 2
	if Land.Again(b, memo, "root", "") then
		return
	end
	b:Block(w, 0.09, d, at(0, BASE_TOP - 0.045, 0), LAND.Moss, ON)
	if view.Sculpted then
		return -- the shell has its own rock and moss under the deck
	end
	b.Key = "earth"
	b:Block(w - 0.1, 0.17, d - 0.36, at(0, -0.2, 0), LAND.Earth, ON)
	if level < 2 then
		return
	end
	b:Block(w - 0.36, 0.17, d - 0.08, at(0, -0.2, 0), LAND.Earth, ON)
	-- Stays outside the hollow of the chest
	b:Block(1.0, 0.14, 1.18, at(side * 0.08, -0.33, 0), LAND.EarthDark, ON)
	b.Key = "moss"
	b:Blob(0.44, 0.34, 0.2, at(side * -0.18, -0.34, -0.5, 0, 0, side * 8), LAND.Moss, ON)
	b:Blob(0.62, 0.3, 0.2, at(side * -0.33, -0.33, 0.5), LAND.Moss, ON)
	b:Blob(0.12, 0.4, 0.56, at(side * 0.64, -0.38, 0), LAND.MossDark, ON)
	b.Key = "rim"
	local x, z = w / 2, d / 2
	skirt(b, Vector3.new(-x, 0, -z), Vector3.new(x, 0, -z), Vector3.new(0, 0, -1), level, 40)
	skirt(b, Vector3.new(-x, 0, z), Vector3.new(x, 0, z), Vector3.new(0, 0, 1), level, 140)
	skirt(b, Vector3.new(side * x, 0, -z), Vector3.new(side * x, 0, z), Vector3.new(side, 0, 0), level, 240)
end

local function crown(b: Kit.Sketch, view: View, level: number, memo: Land.Memo?)
	local size = GridConfig.Grids[view.Id].Columns * CELL + LEDGE * 2 + 0.03
	if Land.Again(b, memo, "root", "") then
		return
	end
	b:Drum(size, 0.09, at(0, BASE_TOP - 0.045, 0), LAND.Moss, ON)
	if view.Sculpted then
		return
	end
	b.Key = "earth"
	b:Drum(size - 0.14, 0.16, at(0, -0.2, 0), LAND.Earth, ON)
	if level < 2 then
		return
	end
	b:Drum(size - 0.3, 0.1, at(0, -0.31, 0.02), LAND.EarthDark, ON)
	-- Short over the eyes, long mossy locks down the back, with a gap for the caves in the skull
	b.Key = "hair"
	for i = 0, 10 do
		local angle = 78 + i * 20.4
		if (level < 4 and i % 2 == 1) or math.abs(angle - 180) < 32 then
			continue
		end
		local long = 0.3 + 0.3 * math.sin(math.rad(i * 18))
		b:Blob(
			if i % 2 == 0 then 0.42 else 0.34,
			long,
			0.17,
			at(0, 0, 0, 0, angle, 0) * at(0, -0.24 - long * 0.3, -0.66),
			if i % 4 == 0 then LAND.Moss else LAND.MossDark,
			ON
		)
	end
	b.Key = "rim"
	local drips = if level >= 4 then 18 elseif level == 3 then 11 else 7
	for i = 1, drips do
		local angle = math.rad((i + between(i, -0.2, 0.2)) * 360 / drips)
		local outward = Vector3.new(math.sin(angle), 0, math.cos(angle))
		drip(
			b,
			outward * (size / 2) + Vector3.new(0, BASE_TOP - 0.02, 0),
			outward,
			between(i + 140, 0.2, 0.34),
			i + 150
		)
	end
	if level >= 3 then
		local rocks = if level >= 4 then 11 else 6
		for i = 1, rocks do
			local angle = math.rad(i * 360 / rocks + 6)
			local place = Vector3.new(
				math.sin(angle) * (size / 2 - 0.1),
				between(i + 80, -0.25, -0.19),
				math.cos(angle) * (size / 2 - 0.1)
			)
			boulder(b, place, between(i + 90, 0.15, 0.21), 700 + i * 11)
		end
	end
end

local SKIN = 0.5 -- the golem's back, from the middle of the chest

local function back(b: Kit.Sketch, view: View, fields: { Field }, level: number, memo: Land.Memo?)
	if Land.Again(b, memo, "root", "") then
		return
	end
	local grid = GridConfig.Grids[view.Id]
	local body = SKIN - grid.Center.Z
	local w = grid.Columns * CELL + LEDGE * 2
	for index, field in fields do
		local rim = field.Z + field.Rows / 2 * CELL
		local inner = field.Z - field.Rows / 2 * CELL - (if index == 1 then 0.03 else 0.12)
		b.Key = if index == 1 then "root" else `root{index}`
		b:Block(
			w,
			0.09,
			rim + LEDGE - inner,
			at(0, field.Y + BASE_TOP - 0.045, (rim + LEDGE + inner) / 2),
			LAND.Moss,
			ON
		)
		if view.Sculpted then
			continue
		end
		-- The earth reaches from the skin to just behind the rim, down to the next shelf
		local down = if field.Below then field.Drop else 0.2
		local deep = rim - 0.07 - body
		b.Key = `earth{index}`
		b:Block(
			w - 0.1,
			down,
			deep,
			at(0, field.Y - 0.07 - down / 2, body + deep / 2),
			if index == 2 then LAND.Earth:Lerp(LAND.EarthDark, 0.35) else LAND.Earth,
			ON
		)
		if level < 2 then
			continue
		end
		b.Key = `rim{index}`
		skirt(
			b,
			Vector3.new(-w / 2, field.Y, rim + LEDGE),
			Vector3.new(w / 2, field.Y, rim + LEDGE),
			Vector3.zAxis,
			math.min(level, 3),
			300 + index * 50
		)
		if level >= 3 then
			for _, side in { -1, 1 } do
				drip(
					b,
					Vector3.new(side * w / 2, field.Y - 0.06, field.Z + 0.08),
					Vector3.xAxis * side,
					0.28,
					260 + index
				)
			end
			if field.Below then
				for i = 1, if level >= 4 then 4 else 2 do
					boulder(
						b,
						Vector3.new(
							(i - 2.5) * 0.42 + between(index * 9 + i, -0.1, 0.1),
							field.Y - between(index * 5 + i, 0.32, 0.48),
							rim - 0.08
						),
						between(index * 17 + i, 0.15, 0.24),
						900 + index * 50 + i * 7
					)
				end
			end
		end
	end
	if level < 2 or view.Sculpted then
		return
	end
	-- Under the lowest shelf the earth thins out until only roots hang on the back
	local last = fields[#fields]
	local rim = last.Z + last.Rows / 2 * CELL - body
	b.Key = "roots"
	b:Block(w - 0.24, 0.24, rim * 0.78, at(0, last.Y - 0.33, body + rim * 0.36, -12), LAND.EarthDark, ON)
	b:Block(w - 0.5, 0.26, rim * 0.5, at(0, last.Y - 0.46, body + rim * 0.2, -20), LAND.RockDark, ON)
	if level >= 3 then
		for i = 0, 4 do
			boulder(
				b,
				Vector3.new(
					-0.7 + i * 0.35,
					last.Y - between(i + 300, 0.36, 0.52),
					body + rim * between(i + 310, 0.3, 0.7)
				),
				between(i + 320, 0.2, 0.3),
				330 + i * 7
			)
		end
		for i = 0, 2 do
			b:Blob(
				0.72,
				between(i + 340, 0.2, 0.3),
				0.14,
				at(-0.65 + i * 0.65, 0.12, body),
				if i % 2 == 0 then LAND.Moss else LAND.MossDark,
				ON
			)
		end
	end
end

local RIM = 5 -- cells from the rim of a deck: water further in is not near it

-- The water of a deck that can be near its rim, for telling whether the meadow over the rim has to be drawn again
local function rimWater(view: View): string
	local grid = GridConfig.Grids[view.Id]
	local wet = string.gsub(view.Cells, "[^w]", ".")
	if grid.Round or grid.Shelf then
		return wet
	end
	local rows: { string } = {}
	for row = 1, grid.Rows do
		local line = string.sub(wet, (row - 1) * grid.Columns + 1, row * grid.Columns)
		if row > RIM and row <= grid.Rows - RIM then
			line = string.sub(line, 1, RIM) .. string.sub(line, grid.Columns - RIM + 1)
		end
		rows[row] = line
	end
	return table.concat(rows)
end

-- Whether no water runs out near a place on the rim
local function dryRim(field: Field): (place: Vector3) -> boolean
	local wet: { Vector3 } = {}
	for row = 1, field.Rows do
		for column = 1, field.Columns do
			-- Only water near the rim can be near a place on it
			local x, z = px(field, column), pz(field, row)
			local inner = if field.Round
				then x * x + (z - field.Z) ^ 2 < ((field.Columns / 2 - RIM) * CELL) ^ 2
				else column > RIM and column <= field.Columns - RIM and row > RIM and row <= field.Rows - RIM
			if field.Water(column, row) and not inner then
				table.insert(wet, Vector3.new(x, 0, z))
			end
		end
	end
	return function(place: Vector3): boolean
		for _, spot in wet do
			if math.abs(spot.X - place.X) < 0.17 and math.abs(spot.Z - place.Z) < 0.17 then
				return false
			end
		end
		return true
	end
end

-- Meadow hanging over the straight rims
local function lips(b: Kit.Sketch, view: View, fields: { Field }, level: number, memo: Land.Memo?)
	local grid = GridConfig.Grids[view.Id]
	if level < 2 or Land.Again(b, memo, "lip", rimWater(view)) then
		return
	end
	local x = grid.Columns * CELL / 2 + LEDGE
	if grid.Round then
		local corners, far = 12, x - 0.005
		local dry = dryRim(fields[1])
		for i = 1, corners do
			local function rim(step: number): Vector3
				local angle = math.rad(step * 360 / corners)
				return Vector3.new(math.sin(angle), 0, math.cos(angle)) * far
			end
			Hills.Edge(b, rim(i - 0.5), rim(i + 0.5), rim(i).Unit, level, 400 + i * 20, dry)
		end
		return
	end
	for index, field in fields do
		local dry = dryRim(field)
		local front, rear = field.Z - field.Rows / 2 * CELL - LEDGE, field.Z + field.Rows / 2 * CELL + LEDGE
		local function rim(x1: number, z1: number, x2: number, z2: number, outward: Vector3, seed: number)
			Hills.Edge(b, Vector3.new(x1, field.Y, z1), Vector3.new(x2, field.Y, z2), outward, level, seed, dry)
		end
		rim(-x, rear, x, rear, Vector3.zAxis, 141 + index * 50)
		if not grid.Shelf then
			local side = math.sign(grid.Center.X)
			rim(-x, front, x, front, -Vector3.zAxis, 41)
			rim(side * x, front, side * x, rear, Vector3.xAxis * side, 241)
		end
	end
end

-- The side (see Land) of a building's base where the ground is lowest and free all along, or 0
local function downhill(view: View, peak: Hills.Peak, stand: Land.Stand, least: number): number
	for side = 1, 4 do
		local alongX = side % 2 == 1
		local line = if side == 1
			then stand.R1 - 1
			elseif side == 2 then stand.C2 + 1
			elseif side == 3 then stand.R2 + 1
			else stand.C1 - 1
		local low, open = false, true
		for i = if alongX then stand.C1 else stand.R1, if alongX then stand.C2 else stand.R2 do
			local c, r = if alongX then i else line, if alongX then line else i
			if c < 1 or c > peak.Columns or r < 1 or r > peak.Rows then
				open = false
				break
			end
			local cell = Grid.Cell(view.Id, c, r)
			open = open
				and string.byte(view.Cells, cell) == 46
				and view.Taken[cell] == nil
				and not Grid.IsWay(view.Id, cell)
				and peak.Tier[cell] <= least + 1
			low = low or peak.Tier[cell] <= least
		end
		if open and low then
			return side
		end
	end
	return 0
end

-- The stone base under every building on a slope, as deep as the lowest ground at its edge. On a mountain the terrace
-- reaches out under a building that stands across a step, so that it seems to grow out of the slope.
local function stands(b: Kit.Sketch, view: View, level: number, memo: Land.Memo?)
	local peak = Hills.Peak(view.Id, memo)
	for _, stand in view.Stands or {} do
		local column, row = Grid.At(view.Id, stand.Plot)
		local high = Grid.Rise(view.Id, column, row)
		local low = high
		local tier: number, least: number = 0, math.huge
		if peak then
			for r = stand.R1, stand.R2 do
				for c = stand.C1, stand.C2 do
					local t: number = peak.Tier[Grid.Cell(view.Id, c, r)]
					tier, least = math.max(tier, t), math.min(least, t)
				end
			end
			high, low = peak.Up[tier], peak.Up[least]
		else
			for _, c in { stand.C1 - 0.5, column, stand.C2 + 0.5 } do
				for _, r in { stand.R1 - 0.5, row, stand.R2 + 0.5 } do
					low = math.min(low, Grid.Rise(view.Id, c, r))
				end
			end
		end
		if high - low > 0.008 and level >= 1 then
			local bank = if peak and level >= 3 and tier - least >= 2 then downhill(view, peak, stand, least) else 0
			if Land.Again(b, memo, `s{stand.Plot}`, `{stand.C1}.{stand.C2}.{stand.R1}.{stand.R2}.{bank}`) then
				continue
			end
			local a, z = Land.Spot(view.Id, stand.C1, stand.R1), Land.Spot(view.Id, stand.C2, stand.R2)
			local tall = high - low + 0.02
			local fit = if peak then MOUNTAIN.StandFit else 0.96
			local w, d = z.X - a.X + CELL * fit, z.Z - a.Z + CELL * fit
			local middle = CFrame.new((a.X + z.X) / 2, a.Y + high + 0.004 - tall / 2, (a.Z + z.Z) / 2)
			if peak == nil then
				b:Block(w, tall, d, middle, LandStyle.Hills.StandColor, ON)
				continue
			end
			-- Turf as on the terrace it belongs to, with a thin course of stone round its brim
			b:Block(w, tall, d, middle, Hills.Meadow(peak, tier), ON)
			if bank > 0 then
				-- Where nothing is built at its foot, the meadow runs down from it
				local ox, oz = Land.OutX[bank], Land.OutZ[bank]
				local alongX = bank % 2 == 1
				local up = (high - low) * MOUNTAIN.StandBank[1]
				local deep = CELL * MOUNTAIN.StandBank[2]
				b:Wedge(
					if alongX then w else d,
					up,
					deep,
					CFrame.new(middle.X + ox * w / 2, a.Y + low + up / 2 - 0.002, middle.Z + oz * d / 2)
						* CFrame.Angles(0, math.atan2(-ox, -oz), 0)
						* CFrame.new(0, 0, -deep / 2 + 0.001),
					Hills.Meadow(peak, tier - 1),
					ON
				)
			elseif level >= 4 or (level >= 3 and tier - least >= 2) then
				local more = CELL * (MOUNTAIN.CourseFit - MOUNTAIN.StandFit)
				b:Block(
					w + more,
					MOUNTAIN.CourseHigh,
					d + more,
					middle * CFrame.new(0, tall / 2 - MOUNTAIN.CourseUnder - MOUNTAIN.CourseHigh / 2, 0),
					MOUNTAIN.Course,
					ON
				)
			end
		end
	end
end

-- Public -------------------------------------------------------------------------------------------------------------

function DeckLand.Draw(b: Kit.Sketch, view: View, level: number, memo: Land.Memo?)
	local fields = fieldsOf(view, level, memo)
	if view.Id == "Crown" then
		crown(b, view, level, memo)
	elseif view.Id == "Back" then
		back(b, view, fields, level, memo)
	else
		shoulder(b, view, level, memo)
	end
	lips(b, view, fields, level, memo)
	if not Land.Again(b, memo, "hills", "") then
		Hills.Draw(b, view.Id, level, function(column, row)
			return Land.Spot(view.Id, column, math.round(row)) + Vector3.new(0, 0, (row - math.round(row)) * CELL)
		end)
	end
	if fields[1].Peak then
		local taken, cells = view.Taken, view.Cells
		local ways: { [number]: boolean } = {}
		for _, way in GridConfig.Ways do
			if way.A == view.Id then
				ways[Grid.Cell(view.Id, way.ColumnA, way.RowA)] = true
			elseif way.B == view.Id then
				ways[Grid.Cell(view.Id, way.ColumnB, way.RowB)] = true
			end
		end
		Hills.Mountain(b, view.Id, level, memo, function(cell: number): boolean
			return string.byte(cells, cell) == 46 and taken[cell] == nil and not ways[cell]
		end, function(cell: number): boolean
			return string.byte(cells, cell) == WATER
		end)
	end
	stands(b, view, level, memo)
	for _, field in fields do
		-- Each of these depends on some of the cells only
		local cells =
			string.sub(view.Cells, field.First * field.Columns + 1, (field.First + field.Rows) * field.Columns)
		local bridges: { any } = {}
		for cell in field.Bridge do
			table.insert(bridges, cell)
		end
		table.sort(bridges)
		for index, cell in bridges do
			bridges[index] = `{cell}{field.Bridge[cell]}` -- and which way it leads
		end
		local wet = string.gsub(cells, "[^wx]", ".") .. table.concat(bridges, ",")
		if not Land.Phase(b, memo, `grass{field.Key}`, wet) then
			grass(b, field)
			Land.Breathe(memo, 80)
		end
		if not Land.Phase(b, memo, `water{field.Key}`, wet) then
			water(b, field)
			Land.Breathe(memo, 60)
		end
		-- A ladder down needs its road on the next shelf as well
		local below = if field.Below
			then string.sub(
				view.Cells,
				(field.First + field.Rows) * field.Columns + 1,
				(field.First + field.Rows + 1) * field.Columns
			)
			else ""
		-- Water matters to a road only where it makes a bridge of it
		local paved = string.gsub(cells .. below, "[^r]", ".") .. table.concat(bridges, ",")
		if level >= 1 and not Land.Phase(b, memo, `roads{field.Key}`, paved) then
			roads(b, field)
			Land.Breathe(memo, 80)
		end
		local towers: { number } = {}
		for cell, kind in view.Taken do
			if kind == "Gatehouse" or kind == "Watchtower" then
				table.insert(towers, cell)
			end
		end
		table.sort(towers)
		if
			not Land.Phase(b, memo, `walls{field.Key}`, string.gsub(cells, "[^#]", ".") .. table.concat(towers, ","))
		then
			walls(b, field)
			Land.Breathe(memo, 40)
		end
		Land.Phase(b, memo, "", "")
		nature(b, field)
	end
end

-- The roads alone, bridges and all, for ground that is drawn elsewhere (CavernLand)
function DeckLand.Roads(b: Kit.Sketch, view: View, level: number, memo: Land.Memo?)
	for _, field in fieldsOf(view, level, memo) do
		if not Land.Phase(b, memo, `roads{field.Key}`, (string.gsub(view.Cells, "[^rw]", "."))) then
			roads(b, field)
			Land.Breathe(memo, 80)
		end
		Land.Phase(b, memo, "", "")
	end
end

-- Flood water standing on the ground: a thin sheet for each shelf, drawn level with the ground.
function DeckLand.Flood(b: Kit.Sketch, view: View)
	for index, field in fieldsOf(view, 1) do
		b.Key = `flood{index}`
		local size = Vector3.new(field.Columns * CELL, 0.012, field.Rows * CELL)
		local place = at(0, field.Y, field.Z)
		local look: Kit.Options = { Level = 1, Tag = "Water", Transparency = 0.45 }
		if GridConfig.Grids[view.Id].Round then
			b:Drum(size.X, size.Y, place, COLORS.Water, look)
		else
			b:Block(size.X, size.Y, size.Z, place, COLORS.Water, look)
		end
	end
end

return table.freeze(DeckLand)
