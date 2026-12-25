--!strict
-- A storey (STOREYS.md): a timber floor over part of a cavern, with a beam and a railing where its edge is open, posts that stand
-- on the floors below, and winding stairs that lead up to it. What stands where says Shared/StoreyShape; the hero feels the
-- same (Shared/Inside). Roads and lamps are the cavern's.
--
--     StoreyLand.Draw(b, view, level, memo)      its land; `view.Below` are the floors under it, `view.Rock` its cavern's nooks
--     StoreyLand.Stub(b, id, level)              the foot of its stairs, for the floor below while the storey is not shown
--     StoreyLand.Marks(b, id, marks, most)       pale planks where a floor is to be laid
--     StoreyLand.Laying(b, id, cell, step)       the cell that is being laid
--     StoreyLand.Shade(b, id)                    one dark pane right under it: all that is lower is dimmed, from above
--
-- Body units around the middle of the grid, Y = 0 is the storey's own floor. Every shape has a key that belongs to its spot
-- (Land.Again), and few cells are ever drawn alone. Levels of detail: 0 far away .. 4 everything.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local StoreyShape = require(Shared.StoreyShape)
local StoreyStyle = require(Shared.Config.StoreyStyle)

local CavernLand = require(script.Parent.CavernLand)
local Kit = require(script.Parent.Parent.Town.Kit)
local Land = require(script.Parent.Land)

type GridId = GridConfig.GridId

local StoreyLand = {}

StoreyLand.Is = StoreyShape.Is
StoreyLand.Tag = "Storey" -- the name of its parts, for client/Inside/NearWall

local CELL = GridConfig.Cell
local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
local COLORS = StoreyStyle.Colors
local hash = Kit.Hash
local BOARDS: Kit.Options = { Level = 1, Tag = StoreyLand.Tag, Material = Enum.Material.WoodPlanks }
local TIMBER: Kit.Options = { Level = 1, Tag = StoreyLand.Tag, Material = Enum.Material.Wood }

local function tint(color: Color3, dice: number): Color3
	local by = (hash(dice) - 0.5) * 2 * StoreyStyle.Tint
	return if by < 0 then color:Lerp(BLACK, -by) else color:Lerp(WHITE, by * 0.6)
end

-- From places of StoreyShape, in cells from the grid's corner, to those of the picture
type Frame = { X: number, Z: number }
local function frameOf(id: GridId): Frame
	local grid = GridConfig.Grids[id]
	return { X = -grid.Columns / 2, Z = -grid.Rows / 2 }
end

-- A block from one corner to the other, in cells
local function box(
	b: Kit.Sketch,
	frame: Frame,
	x1: number,
	x2: number,
	y1: number,
	y2: number,
	z1: number,
	z2: number,
	color: Color3,
	look: Kit.Options
)
	b:Block(
		math.abs(x2 - x1) * CELL,
		math.abs(y2 - y1) * CELL,
		math.abs(z2 - z1) * CELL,
		CFrame.new(((x1 + x2) / 2 + frame.X) * CELL, (y1 + y2) / 2 * CELL, ((z1 + z2) / 2 + frame.Z) * CELL),
		color,
		look
	)
end

-- The planks: slabs of a few rows, each with a tint of its own
local function planks(b: Kit.Sketch, id: GridId, floor: { [number]: boolean }, level: number, memo: Land.Memo?)
	local frame, shape = frameOf(id), Grid.Shape(id)
	local style = StoreyStyle.Planks
	local rows, long = style.Rows[math.max(level, 1)], style.Long[math.max(level, 1)]
	local wide = math.ceil(shape.Columns / long)
	local kinds: { [number]: number } = {}
	for cell in floor do
		local column, row = Grid.At(id, cell)
		kinds[cell] = (row - 1) // rows * wide + (column - 1) // long + 1
	end
	for _, rect in Land.Rects(shape.Columns, shape.Rows, nil, kinds) do
		if Land.Again(b, memo, `s{rect.C1}.{rect.R1}`, `{rect.C2}.{rect.R2}`) then
			continue
		end
		box(
			b,
			frame,
			rect.C1 - 1,
			rect.C2,
			-StoreyStyle.Thick,
			0,
			rect.R1 - 1,
			rect.R2,
			tint(COLORS.Plank, rect.Kind * 3.7 + (rect.R1 - 1) // rows),
			BOARDS
		)
	end
end

-- Beams from post to post, seen from below
local function girders(b: Kit.Sketch, id: GridId, floor: { [number]: boolean }, memo: Land.Memo?)
	local frame, shape, style = frameOf(id), Grid.Shape(id), StoreyStyle.Girder
	local first = StoreyStyle.Post.Inner // 2
	for column = first, shape.Columns, StoreyStyle.Post.Inner do
		local from: number? = nil
		for row = 1, shape.Rows + 1 do
			local on = row <= shape.Rows and floor[Grid.Cell(id, column, row)] == true
			if on and from == nil then
				from = row
			elseif not on and from then
				local start = from :: number
				from = nil
				if row - start >= 2 and not Land.Again(b, memo, `g{column}.{start}`, `{row}`) then
					local under = -StoreyStyle.Thick
					local x = column - 0.5
					box(
						b,
						frame,
						x - style.Wide / 2,
						x + style.Wide / 2,
						under - style.High,
						under,
						start - 1,
						row - 1,
						COLORS.Dark,
						TIMBER
					)
				end
			end
		end
	end
end

-- Along an open edge: the beam under it, and the railing. `corners`: where a post of the railing stands already
local function brink(
	b: Kit.Sketch,
	id: GridId,
	edge: StoreyShape.Edge,
	level: number,
	corners: { [string]: boolean },
	memo: Land.Memo?
)
	local key = `e{edge.Side}.{edge.Line}.{edge.From}`
	-- Two railings that meet share the post at the corner
	local function claim(i: number): boolean
		local corner = if edge.Side % 2 == 1 then `{i}.{edge.Line}` else `{edge.Line}.{i}`
		local first = not corners[corner]
		corners[corner] = true
		return first
	end
	local first, last = claim(edge.From), claim(edge.To)
	if Land.Again(b, memo, key, `{edge.To}.{edge.Kind}.{edge.Before}.{edge.After}.{first}.{last}`) then
		return
	end
	local frame, beam, rail = frameOf(id), StoreyStyle.Beam, StoreyStyle.Rail
	local alongX = edge.Side % 2 == 1
	local inward = if edge.Side == 2 or edge.Side == 3 then -1 else 1
	local function bar(from: number, to: number, y1: number, y2: number, near: number, far: number, color: Color3)
		local a, c = edge.Line + near * inward, edge.Line + far * inward
		if alongX then
			box(b, frame, from, to, y1, y2, a, c, color, TIMBER)
		else
			box(b, frame, a, c, y1, y2, from, to, color, TIMBER)
		end
	end
	local from, to = edge.From, edge.To
	bar(from, to, -StoreyStyle.Thick - beam.High, -0.02, -0.04, beam.Wide, COLORS.Dark)
	if edge.Kind == "Stairs" then
		-- One steps off in the middle of the stairs; beside that there is a railing
		local stairs = StoreyShape.Stairs(id)
		local open = StoreyStyle.Stairs.Open
		if stairs.Way > 0 then
			to -= open
		else
			from += open
		end
		first, last = true, true
	end
	local near, far = rail.In, rail.In + rail.Thick
	from -= if edge.Before then far else 0
	to += if edge.After then far else 0
	bar(from, to, rail.High - rail.Thick, rail.High, near, far, COLORS.Dark)
	if level >= rail.Middle then
		bar(from, to, rail.High * 0.45, rail.High * 0.45 + rail.Thick * 0.7, near, far, COLORS.Dark)
	end
	local every = rail.Every[math.max(level, 1)]
	if every > 0 then
		local count = math.max(1, math.ceil((to - from) / every))
		for step = if first then 0 else 1, if last then count else count - 1 do
			local along = from + rail.Thick / 2 + (to - from - rail.Thick) * step / count
			bar(along - rail.Thick / 2, along + rail.Thick / 2, 0, rail.High - rail.Thick, near, far, COLORS.Dark)
		end
	end
end

-- The stairs up to a storey, `turns` times around from below
local function stairs(b: Kit.Sketch, id: GridId, level: number, turns: number)
	local frame, style, winding = frameOf(id), StoreyStyle.Stairs, StoreyShape.Stairs(id)
	local x, z = (winding.X + frame.X) * CELL, (winding.Z + frame.Z) * CELL
	local count = style.Steps[math.max(level, 1)]
	local first, last = StoreyShape.First, StoreyShape.Last
	local turn = (last - first) / count
	local rise = winding.Rise / count
	local bottom = -winding.Rise
	local shown = math.floor(count * turns / style.Turns + 0.5)
	local function slab(angle: number, top: number, wide: number, dice: number)
		local outX, outZ = StoreyShape.Around(winding, angle)
		local long = StoreyShape.Reach(angle)
		local place =
			Vector3.new(x + outX * long / 2 * CELL, (top - style.Thick / 2) * CELL, z + outZ * long / 2 * CELL)
		b:Block(
			math.min(2 * math.tan(wide / 2) * long, 1.2) * CELL,
			style.Thick * CELL,
			long * CELL,
			CFrame.lookAt(place, place + Vector3.new(outX, 0, outZ)),
			tint(COLORS.Stair, dice * 1.7),
			TIMBER
		)
	end
	for step = 1, shown do
		slab(first + (step - 0.5) * turn, bottom + rise * step, turn, step)
	end
	if turns == style.Turns then
		local flat = (turns * 2 * math.pi - last) / style.Ends
		for step = 1, style.Ends do
			slab(last + (step - 0.5) * flat, 0, flat, step)
		end
	end
	local top = if turns < style.Turns then bottom + rise * shown + style.RailHigh else style.RailHigh
	local high = top - bottom
	local function pole(px: number, pz: number, wide: number)
		b:Block(
			wide * CELL,
			high * CELL,
			wide * CELL,
			CFrame.new(x + px * CELL, (bottom + high / 2) * CELL, z + pz * CELL),
			COLORS.Dark,
			TIMBER
		)
	end
	pole(0, 0, style.Post)
	if level < style.RailFrom then
		return
	end
	-- The railing climbs from corner to corner
	local corner = 1 - style.Corner / 2
	for sideX = -1, 1, 2 do
		for sideZ = -1, 1, 2 do
			pole(sideX * corner, sideZ * corner, style.Corner)
		end
	end
	local lift = winding.Rise / (last - first)
	for quarter = 0, turns * 4 - 2 do
		local from, to = math.pi / 4 + quarter * math.pi / 2, math.pi / 4 + (quarter + 1) * math.pi / 2
		local function place(angle: number): Vector3
			local outX, outZ = StoreyShape.Around(winding, angle)
			local far = StoreyShape.Reach(angle) * corner
			return Vector3.new(
				x + outX * far * CELL,
				(bottom + lift * (angle - first) + style.RailHigh) * CELL,
				z + outZ * far * CELL
			)
		end
		local one, other = place(from), place(to)
		b:Block(
			StoreyStyle.Rail.Thick * CELL,
			StoreyStyle.Rail.Thick * CELL,
			(other - one).Magnitude,
			CFrame.lookAt((one + other) / 2, other),
			COLORS.Dark,
			TIMBER
		)
	end
end

-- Nothing to see, and always the same: what holds the others, as Kit.Redraw wants its first shape
local function peg(b: Kit.Sketch)
	b.Key = "ground"
	b:Block(0.001, 0.001, 0.001, CFrame.identity, BLACK, { Level = 1, Transparency = 1 })
end

function StoreyLand.Draw(b: Kit.Sketch, view: Land.View, level: number, memo: Land.Memo?)
	local id = view.Id
	peg(b)
	local shape = StoreyShape.Of({
		Id = id,
		Cells = view.Cells,
		Rock = view.Rock or "",
		Below = (view.Below or {}) :: { StoreyShape.Below },
	})
	Land.Breathe(memo, 80)
	planks(b, id, shape.Floor, level, memo)
	Land.Breathe(memo, 60)
	if level < 1 then
		return
	end
	if level >= StoreyStyle.Girder.From then
		girders(b, id, shape.Floor, memo)
	end
	local corners: { [string]: boolean } = {}
	for _, edge in shape.Edges do
		if edge.Kind ~= "Rock" then
			brink(b, id, edge, level, corners, memo)
		end
	end
	local frame, half = frameOf(id), StoreyStyle.Post.Wide / 2
	for _, post in shape.Posts do
		if not Land.Again(b, memo, `p{post.X}.{post.Z}`, `{post.Foot}`) then
			box(
				b,
				frame,
				post.X - half,
				post.X + half,
				post.Foot,
				-StoreyStyle.Thick,
				post.Z - half,
				post.Z + half,
				COLORS.Dark,
				TIMBER
			)
		end
	end
	if not Land.Again(b, memo, "stairs", `{level}`) then
		stairs(b, id, level, StoreyStyle.Stairs.Turns)
	end
	Land.Breathe(memo, 60)
	-- The way's own cell is a road to the rules, but there the stairs come up
	local paved = table.clone(view)
	paved.Cells = (
		string.gsub(
			view.Cells,
			"()[r%.]",
			function(cell: any): string?
				return if Grid.IsWell(id, cell) then "x" else nil
			end :: any
		)
	)
	CavernLand.Roads(b, paved, level, memo, StoreyStyle.RoadDeep * CELL)
	CavernLand.Lamps(b, paved, level, memo)
end

-- The foot of the stairs up to `id`, for whoever looks at the floor they start from while the storey itself is not shown.
-- Y = 0 is the storey's floor as in Draw.
function StoreyLand.Stub(b: Kit.Sketch, id: GridId, level: number)
	peg(b)
	b.Key = "stairs"
	stairs(b, id, level, StoreyStyle.Stairs.Stub)
end

-- Where a floor is to be laid: pale planks that are seen through. `most`: parts
function StoreyLand.Marks(b: Kit.Sketch, id: GridId, marks: { [number]: boolean }, most: number)
	peg(b)
	local frame, shape, style = frameOf(id), Grid.Shape(id), StoreyStyle.Marked
	local kinds: { [number]: number } = {}
	for cell in marks do
		kinds[cell] = 1
	end
	local rects = Land.Rects(shape.Columns, shape.Rows, nil, kinds)
	table.sort(rects, function(one: Land.Rect, other: Land.Rect)
		local first = (one.C2 - one.C1 + 1) * (one.R2 - one.R1 + 1)
		local second = (other.C2 - other.C1 + 1) * (other.R2 - other.R1 + 1)
		return if first ~= second
			then first > second
			elseif one.R1 ~= other.R1 then one.R1 < other.R1
			else one.C1 < other.C1
	end)
	local look: Kit.Options =
		{ Level = 1, Tag = "Mark", Material = Enum.Material.WoodPlanks, Transparency = style.Clear }
	for index = 1, math.min(#rects, most - 1) do
		local rect = rects[index]
		b.Key = `m{rect.C1}.{rect.R1}`
		local gap = style.Gap
		box(
			b,
			frame,
			rect.C1 - 1 + gap,
			rect.C2 - gap,
			-style.Thick,
			0,
			rect.R1 - 1 + gap,
			rect.R2 - gap,
			style.Color,
			look
		)
	end
end

-- The cell they lay right now: `step` from 0 to 3, plank by plank
function StoreyLand.Laying(b: Kit.Sketch, id: GridId, cell: number, step: number)
	peg(b)
	local frame = frameOf(id)
	local column, row = Grid.At(id, cell)
	for plank = 0, math.clamp(step, 0, 3) do
		b.Key = `plank{plank}`
		local from = row - 1 + plank / 4
		box(
			b,
			frame,
			column - 1,
			column,
			-StoreyStyle.Thick,
			0,
			from,
			from + 0.22,
			tint(COLORS.Plank, plank * 2.3),
			BOARDS
		)
	end
end

function StoreyLand.Shade(b: Kit.Sketch, id: GridId)
	local style, grid = StoreyStyle.Shade, GridConfig.Grids[id]
	b.Key = "shade"
	b:Block(
		(grid.Columns + style.Around * 2) * CELL,
		style.Thick * CELL,
		(grid.Rows + style.Around * 2) * CELL,
		CFrame.new(0, -style.Under * CELL, 0),
		style.Color,
		{ Level = 1, Transparency = style.Clear, Tag = "Shade" }
	)
end

return table.freeze(StoreyLand)
