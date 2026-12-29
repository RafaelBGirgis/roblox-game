--!strict
-- What homes, fields and workshops are made of: roofs, arched doors, framed windows, chimneys and tufts of moss, each in as few
-- parts as it can be done. Everything in cells, as in Ctx.
local Ctx = require(script.Parent.Ctx)

type Ctx = Ctx.Ctx

local Strokes = {}

local v, at = Vector3.new, Ctx.At
local FLAT = at(0, 0, 0, 90) -- lays a cylinder on its back, so that its round face looks to the front

-- A pitched roof on wall tops, gable to the front: 4 parts at Full, else 2 solid ones.
function Strokes.Roof(
	ctx: Ctx,
	width: number,
	depth: number,
	rise: number,
	place: CFrame,
	roof: string,
	wall: string,
	eaves: number?,
	thick: number?
)
	local half, over, slab = width / 2, eaves or 0.25, thick or 0.24
	for _, side in { -1, 1 } do
		if ctx.Rank >= 3 then
			ctx:Wedge(
				"Gable",
				v(depth * 0.94, rise, half),
				place * at(side * half / 2, rise / 2, 0, 0, side * -90),
				wall
			)
			local slope = math.sqrt(half * half + rise * rise)
			local along = CFrame.new(0, rise, 0) * CFrame.Angles(0, 0, -side * math.atan2(rise, half))
			ctx:Block(
				"Roof",
				v(slope + over + 0.06, slab, depth + over * 1.3),
				place * along * CFrame.new(side * (slope + over - 0.06) / 2, slab / 2 - 0.02, 0),
				roof
			)
		else
			local reach = half + over * 0.8
			local tall = rise * reach / half + slab
			ctx:Wedge(
				"Roof",
				v(depth + over, tall, reach),
				place * at(side * reach / 2, rise + slab - tall / 2, 0, 0, side * -90),
				roof
			)
		end
	end
end

-- A roof as one part, for far away: a box standing on its edge. Its ridge is width / 2 above `place`; keep it
-- shallower than the walls, or its lower corner shows.
function Strokes.Tent(ctx: Ctx, width: number, depth: number, place: CFrame, roof: string)
	local side = width / math.sqrt(2)
	ctx:Block("Roof", v(side, side, depth), place * at(0, 0, 0, 0, 0, 45), roof)
end

-- A plain house for the lower levels of detail: walls and a roof in 2 parts as a block, 4 with a window when simple. `place` is the
-- middle of its ground, `turn` looks the ridge along the street.
function Strokes.Far(ctx: Ctx, size: Vector3, place: CFrame, wall: string, roof: string, rise: number, turn: boolean?)
	local width, depth = if turn then size.Z else size.X, if turn then size.X else size.Z
	if ctx.Rank == 1 then -- a tent is steeper than a roof: the walls make room for it
		size = v(size.X, math.min(size.Y, ctx.Fit.H - width * 0.55), size.Z)
	end
	ctx:Block("Wall", size, place * at(0, size.Y / 2, 0), wall)
	local top = place * at(0, size.Y, 0, 0, if turn then 90 else 0)
	if ctx.Rank == 1 then
		Strokes.Tent(ctx, width * 1.08, depth - 0.04, top, roof)
	else
		Strokes.Roof(ctx, width, depth, rise, top, roof, wall, 0.24)
		ctx:Window(v(size.X * 0.3, size.Y * 0.4, 0.1), place * at(0, size.Y * 0.55, -size.Z / 2 - 0.03))
	end
end

-- A sloping roof that hangs over a front (1 part): `place` is the middle of its upper edge, against the wall
function Strokes.Awning(ctx: Ctx, width: number, out: number, drop: number, place: CFrame, color: string): BasePart
	local long = math.sqrt(out * out + drop * drop)
	local angle = math.deg(math.atan2(drop, out))
	return ctx:Block("Awning", v(width, 0.18, long), place * at(0, 0, 0, -angle) * CFrame.new(0, 0, -long / 2), color)
end

-- A flat round thing that looks to the front: wheel, shield, round window
function Strokes.Disc(ctx: Ctx, name: string, across: number, thick: number, place: CFrame, color: string): BasePart
	return ctx:Cylinder(name, v(across, thick, across), place * FLAT, color)
end

function Strokes.RoundWindow(ctx: Ctx, across: number, place: CFrame, frame: string)
	Strokes.Disc(ctx, "Frame", across + 0.2, 0.12, place, frame)
	Strokes.Disc(ctx, "Window", across, 0.2, place, "Window"):SetAttribute("Window", true)
end

-- A door with a round top (2 parts); `place` is the middle of its sill on the wall
function Strokes.Door(ctx: Ctx, width: number, height: number, place: CFrame, color: string)
	ctx:Block("Door", v(width, height - width / 2, 0.16), place * at(0, (height - width / 2) / 2, 0), color)
	Strokes.Disc(ctx, "Door", width, 0.16, place * at(0, height - width / 2, 0), color)
end

-- Glass in a frame (2 parts)
function Strokes.Window(ctx: Ctx, width: number, height: number, place: CFrame, frame: string)
	ctx:Block("Frame", v(width + 0.18, height + 0.18, 0.12), place, frame)
	ctx:Window(v(width, height, 0.2), place)
end

-- A soft green clump
function Strokes.Moss(ctx: Ctx, wide: number, tall: number, place: CFrame, color: string?)
	ctx:Ball("Moss", v(wide, tall, wide * 0.8), place, color or "Moss")
end

-- A roof like an acorn or a bell on a round tower (1 or 2 parts); `place` is the middle of the tower's top
function Strokes.Acorn(ctx: Ctx, across: number, tall: number, place: CFrame, roof: string, knob: string?)
	ctx:Ball("Roof", v(across, tall * 2, across), place, roof)
	if knob then
		ctx:Ball("Knob", v(0.22, 0.3, 0.22), place * at(0, tall - 0.02, 0), knob)
	end
end

-- Discs that get smaller, like a thatcher lays them
function Strokes.Tiers(ctx: Ctx, place: CFrame, across: { number }, thick: number, colors: { string })
	for i, width in across do
		ctx:Cylinder("Roof", v(width, thick, width), place * at(0, thick * (i - 0.5), 0), colors[(i - 1) % #colors + 1])
	end
end

return table.freeze(Strokes)
