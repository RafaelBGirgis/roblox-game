--!strict
-- The models that were made in Blender (art/city), put together from their meshes. Models asks here first and draws with
-- parts when the answer is nil: while the meshes are on their way, if Roblox never makes them, for a kind nobody has
-- modelled yet, and far away (Block), where two parts are cheaper than any mesh.
--
-- What comes back is the same kind of model as Ctx makes: the pivot is the middle of the footprint on the ground, the
-- front looks to -Z, the parts are not anchored and hang on the PrimaryPart by a Weld of their own, sizes are in cells
-- times `cell`. Window panes are named "Window" and have the attribute "Window"; a piece that moves has "Spin" or
-- "Sway" and its Weld sits in its pivot; smoke leaves at the attachments "Smoke" of the PrimaryPart. Lamps and fires are
-- pieces named after their colour (Glow, GlowHot, GlowTeal): Neon by day and night, so the renderer gives them a real light.
--
--   Meshed.Build(kind, level, detail, seed, cell, place)   a building of CityConfig
--   Meshed.Wall(mask, detail, cell), .WallRun(length, detail, cell), .Bridge(cell, detail)
--   Meshed.Prop(key, cell)       any asset by its key, `<Kind>_<level>_<variant>`, in the colours it was made for
--   Meshed.Figure(key, cell)     somebody from People or Hero: every piece hangs on the body by a Motor6D that is a child
--                                of the body (the PrimaryPart), has the piece's name and sits in the piece's joint
--   Meshed.Pieces(key)           the pieces of somebody or of a prop with their meshes, for who puts them together
--   Meshed.Stamp(kind, detail)   1 once the kind's meshes are there: part of what a building looks like
--   Meshed.Arrived(callback)     called whenever a set of meshes has arrived: what was drawn with parts can be drawn again
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared.Config.CityConfig)
local CityStyle = require(Shared.Config.CityStyle)
local Types = require(Shared.Config.CityMeshes.Types)
local Meshes = require(Shared.Meshes)
local Ctx = require(script.Parent.Ctx)
local Shade = require(script.Parent.Shade)

type Asset = Types.Asset
type Piece = Types.Piece
type Entry = {
	Key: string,
	Group: string,
	Set: string,
	Asset: Asset,
	Deep: number, -- how far it reaches to the front or the back of its middle, in cells
	High: number,
}
-- The assets of one kind: by level, and there by variant in rising order
type Kind = { Set: string, Levels: { [number]: { Entry } } }
type Look = { Wall: Color3, Roof: Color3 }
-- An asset whose meshes are all there. Templates go by the number of the piece; a piece without one is left out.
type Plan = { Entry: Entry, Templates: { [number]: BasePart }, First: number }
type Work = {
	Model: Model,
	Cell: number,
	Root: BasePart?,
	Parts: { BasePart },
	Figure: boolean,
	Tags: boolean,
	Squeeze: Vector3,
}

local WHITE = Color3.new(1, 1, 1)
local SHADOWS: { [string]: number } = CityStyle.Shadows :: any
local COLORS: { [string]: Color3 } = CityStyle.Colors
local MATERIALS: { [string]: Enum.Material } = CityStyle.Materials
local TRANSPARENCY: { [string]: number } = CityStyle.Transparency
-- Roofs and plaster of these groups are mixed by the seed. Every other kind keeps the colours it was made for, as it has
-- one look today (a bakery is known by its roof).
local MIXED: { [string]: boolean } = { Homes = true }
-- In a cave a model may be this much deeper and higher than the room it has (eaves, a chimney pot), in cells
local CAVE_SLACK = 0.15
-- The wall's shapes and the neighbours each one joins as it was modelled: 1 = behind (+Z), 2 = +X, 4 = in front (-Z),
-- 8 = -X, as Models.Wall counts them. In Blender (art/city/kit.py turns x, y, z into -x, z, y): the straight wall runs
-- along X, the corner joins +X and +Y, the tee joins -X, +X and +Y, the end joins +X.
local WALLS: { { Kind: string, Mask: number } } = {
	{ Kind = "WallPost", Mask = 0 },
	{ Kind = "WallEnd", Mask = 8 },
	{ Kind = "WallStraight", Mask = 10 },
	{ Kind = "WallCorner", Mask = 9 },
	{ Kind = "WallTee", Mask = 11 },
	{ Kind = "WallCross", Mask = 15 },
}
local QUARTER = math.pi / 2
-- Somebody's pieces that have no pivot of their own turn in these marks, and what is held hangs on the arm that holds it
local JOINTS: { [string]: string } = { Head = "Neck", Tool = "HandR" }
local HOLDS: { [string]: string } = { Tool = "ArmR" }

local Meshed = {}

-- What there is -------------------------------------------------------------------------------------------------------

local keys: { [string]: { [string]: Entry } } = {} -- by group
local buildings: { [string]: Kind } = {}
local walls: { [string]: Kind } = {}
local sets: { [string]: boolean } = {}
local ready: { [string]: Folder } = {}
local listeners: { () -> () } = {}

local function read(group: string, kinds: { [string]: Kind }?)
	-- Whichever groups have been modelled: a module that is not there is no error
	local module = Shared.Config.CityMeshes:FindFirstChild(group)
	if module == nil then
		return
	end
	local set = Types.SetPrefix .. group
	local manifest: Types.Manifest = (require :: any)(module)
	local found: { [string]: Entry } = {}
	keys[group] = found
	sets[set] = true
	for key, asset in manifest do
		local deep, high = 0, 0
		for _, piece in asset.Pieces do
			deep = math.max(deep, math.abs(piece.At.Z) + piece.Size.Z / 2)
			high = math.max(high, piece.At.Y + piece.Size.Y / 2)
		end
		local entry: Entry = { Key = key, Group = group, Set = set, Asset = asset, Deep = deep, High = high }
		found[key] = entry
		-- A kind belongs to the group that names it first
		if kinds and (kinds[asset.Kind] == nil or kinds[asset.Kind].Set == set) then
			local kind: Kind = kinds[asset.Kind] or { Set = set, Levels = {} }
			kinds[asset.Kind] = kind
			local variants = kind.Levels[asset.Level] or {}
			kind.Levels[asset.Level] = variants
			table.insert(variants, entry)
		end
	end
	if kinds then
		for _, kind in kinds do
			if kind.Set == set then
				for _, variants in kind.Levels do
					table.sort(variants, function(a: Entry, b: Entry): boolean
						return if a.Asset.Variant == b.Asset.Variant
							then a.Key < b.Key
							else a.Asset.Variant < b.Asset.Variant
					end)
				end
			end
		end
	end
end

for _, group in Types.Buildings do
	read(group, buildings)
end
for _, group in Types.Others do
	read(group, if group == "Walls" then walls else nil)
end

-- Every shape of the wall or none: half a wall in stone blocks beside half a wall from Blender would not join
local wallsWhole = true
for _, shape in WALLS do
	local kind = walls[shape.Kind]
	wallsWhole = wallsWhole and kind ~= nil and kind.Levels[1] ~= nil
end

-- Picking -------------------------------------------------------------------------------------------------------------

-- The same numbers for the same seed everywhere, as Ctx.Random gives them
local function dice(seed: number): () -> number
	local state = math.floor(math.abs(seed) * 7919 + 104729) % 2147483647
	state = (state * 16807 + 11) % 2147483647
	return function(): number
		state = (state * 16807 + 11) % 2147483647
		return state / 2147483647
	end
end

local function pick<T>(roll: () -> number, list: { T }): T
	return list[math.min(#list, 1 + math.floor(roll() * #list))]
end

-- The asset for a level: of the nearest level below that has one, the variant by the dice
local function choose(kind: Kind, level: number, roll: () -> number): Entry?
	local best: number? = nil
	for has in kind.Levels do
		if has <= level and (best == nil or has > best) then
			best = has
		end
	end
	local at = roll() -- thrown in any case, so that the colours of a building stay when it is raised
	if best == nil then
		return nil
	end
	local variants = kind.Levels[best]
	return variants[math.min(#variants, 1 + math.floor(at * #variants))]
end

local function colorOf(name: string?): Color3?
	return if name then COLORS[name] else nil
end

local function lookOf(entry: Entry, roll: (() -> number)?): Look
	local tints = entry.Asset.Tints
	local wall, roof = colorOf(tints.Wall), colorOf(tints.Roof)
	if roll then
		local roofs: { string } = pick(roll, CityStyle.Roofs)
		local plaster: string = pick(roll, CityStyle.Walls)
		if MIXED[entry.Group] or roof == nil then
			roof = colorOf(roofs[1])
		end
		if MIXED[entry.Group] or wall == nil then
			wall = colorOf(plaster)
		end
	end
	return { Wall = wall or WHITE, Roof = roof or WHITE }
end

-- Nil unless every mesh the asset needs is there. Nothing has been made by then.
local function planOf(entry: Entry, glass: boolean, prefer: string): Plan?
	local folder = ready[entry.Set]
	if folder == nil then
		return nil
	end
	local templates: { [number]: BasePart } = {}
	local first: number? = nil
	local most = -1
	for index, piece in entry.Asset.Pieces do
		if piece.Glass and not glass then
			continue
		end
		local template = folder:FindFirstChild(piece.Mesh)
		if template == nil or not template:IsA("BasePart") then
			return nil
		end
		templates[index] = template
		-- What carries the others: never a piece that moves; the body or the walls if there are any, else the biggest
		if piece.Spin == nil and piece.Sway == nil then
			local volume = piece.Size.X * piece.Size.Y * piece.Size.Z
			local weight = if piece.Name == prefer
				then math.huge
				elseif piece.Glass or piece.Glow then volume * 1e-6
				else volume
			if weight > most then
				first, most = index, weight
			end
		end
	end
	if first == nil then
		return nil
	end
	return { Entry = entry, Templates = templates, First = first }
end

-- Putting together ----------------------------------------------------------------------------------------------------

local function scaled(at: CFrame, cell: number): CFrame
	return at.Rotation + at.Position * cell
end

local function start(name: string, cell: number, figure: boolean, tags: boolean): Work
	local model = Instance.new("Model")
	model.Name = name
	return { Model = model, Cell = cell, Root = nil, Parts = {}, Figure = figure, Tags = tags, Squeeze = Vector3.one }
end

local function join(work: Work, piece: Piece, part: BasePart, base: BasePart, pivot: CFrame)
	local joint: JointInstance = if work.Figure then Instance.new("Motor6D") else Instance.new("Weld")
	joint.Name = if work.Figure then piece.Name else "Weld"
	joint.C0 = base.CFrame:ToObjectSpace(pivot)
	joint.C1 = part.CFrame:ToObjectSpace(pivot)
	joint.Part0 = base
	joint.Part1 = part
	-- Ctx keeps a weld in the part it holds, and the renderer looks for it there
	joint.Parent = if work.Figure then base else part
end

-- One piece, `offset` (in cells) from the model's middle. `moves`: what turns or rocks says so.
local function one(work: Work, plan: Plan, index: number, offset: CFrame, look: Look, moves: boolean)
	local template = plan.Templates[index]
	if template == nil then
		return
	end
	local asset = plan.Entry.Asset
	local piece = asset.Pieces[index]
	local cell = work.Cell
	local squeeze = work.Squeeze
	local at = scaled(offset * CFrame.new(piece.At * squeeze), cell)
	local part = template:Clone()
	part.Name = if piece.Glass then "Window" else piece.Name
	part.Size = piece.Size * squeeze * cell
	part.CFrame = at
	if piece.Glass then
		part.Color = COLORS.Window
		part.Material = MATERIALS.Window or Enum.Material.SmoothPlastic
		part.Transparency = TRANSPARENCY.Window or 0
		part:SetAttribute("Window", true)
	elseif piece.Glow then
		part.Color = COLORS[piece.Name]
		part.Material = Enum.Material.Neon
		part.Transparency = 0
	else
		part.Color = if piece.Tint == "Wall" then look.Wall elseif piece.Tint == "Roof" then look.Roof else WHITE
		part.Material = Enum.Material.SmoothPlastic
		part.Transparency = 0
	end
	if work.Tags and piece.Tint then
		part:SetAttribute("Tint", piece.Tint)
	end
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.RootPriority = -127 -- never becomes the root of the body it rides on
	part.Parent = work.Model
	table.insert(work.Parts, part)
	local root = work.Root
	if root == nil then
		work.Root = part
		-- The model's pivot is then the middle of the footprint, wherever its first part is
		part.PivotOffset = at:Inverse()
		work.Model.PrimaryPart = part
		return
	end
	local axis = piece.Spin or piece.Sway
	local joint = piece.Pivot
	if joint == nil and work.Figure then
		joint = asset.Marks[piece.Name] or asset.Marks[JOINTS[piece.Name]]
	end
	join(work, piece, part, root, if joint then scaled(offset * CFrame.new(joint * squeeze), cell) else at)
	if moves and axis and axis.Magnitude > 0 then
		if piece.Spin then
			part:SetAttribute("Spin", axis.Unit * (piece.Amount or 1))
		else
			part:SetAttribute("Sway", axis.Unit * (piece.Amount or 6))
		end
	end
end

local function put(work: Work, plan: Plan, offset: CFrame, look: Look, moves: boolean)
	local first = 0
	if work.Root == nil then
		first = plan.First
		one(work, plan, first, offset, look, moves)
	end
	for index in plan.Entry.Asset.Pieces do
		if index ~= first then
			one(work, plan, index, offset, look, moves)
		end
	end
	local root = work.Root :: BasePart
	for _, at in plan.Entry.Asset.Smoke do
		local point = Instance.new("Attachment")
		point.Name = "Smoke"
		point.CFrame = root.CFrame:ToObjectSpace(scaled(offset * CFrame.new(at * work.Squeeze), work.Cell))
		point.Parent = root
	end
	if work.Tags then
		for name, at in plan.Entry.Asset.Marks do
			local point = Instance.new("Attachment")
			point.Name = name
			point.CFrame = root.CFrame:ToObjectSpace(scaled(offset * CFrame.new(at * work.Squeeze), work.Cell))
			point.Parent = root
		end
	end
end

-- Only the biggest parts cast a shadow, as with Ctx
local function finish(work: Work, shadows: number): Model
	local parts: { { Part: BasePart, Volume: number } } = {}
	for _, part in work.Parts do
		if part.Transparency == 0 then
			table.insert(parts, { Part = part, Volume = part.Size.X * part.Size.Y * part.Size.Z })
		end
	end
	table.sort(parts, function(a: { Part: BasePart, Volume: number }, b: { Part: BasePart, Volume: number }): boolean
		return a.Volume > b.Volume
	end)
	for index = 1, math.min(#parts, shadows) do
		Shade.Cast(parts[index].Part, work.Cell)
	end
	return work.Model
end

local function fine(detail: string): boolean
	return detail == "Full" or detail == "Simple"
end

-- Buildings -----------------------------------------------------------------------------------------------------------

-- A room in the rock is CaveDepth deep and Fit.H high. What was modelled bigger is pressed into it: as high and as deep as
-- there is room, and a little narrower, so that it does not look flat.
local function squeezeFor(kind: string, entry: Entry): Vector3
	local config = CityConfig[kind]
	local high = if config then math.min(1, (config.Fit.H + CAVE_SLACK) / entry.High) else 1
	local deep = math.min(1, (CityStyle.CaveDepth / 2 + CAVE_SLACK) / entry.Deep)
	return Vector3.new(math.sqrt(math.min(high, deep)), high, deep)
end

function Meshed.Build(
	kind: string,
	level: number,
	detail: Ctx.Detail,
	seed: number,
	cell: number,
	place: Ctx.Place
): Model?
	local found = buildings[kind]
	if found == nil or not fine(detail) or ready[found.Set] == nil then
		return nil
	end
	local roll = dice(seed)
	local entry = choose(found, level, roll)
	if entry == nil then
		return nil
	end
	local full = detail == "Full"
	-- Simple: no panes, and what would move stands still (a mill without its sails would be no mill)
	local plan = planOf(entry, full, "Wall")
	if plan == nil then
		return nil
	end
	local work = start(kind, cell, false, false)
	if place == "Cave" then
		work.Squeeze = squeezeFor(kind, entry)
	end
	put(work, plan, CFrame.identity, lookOf(entry, roll), full)
	return finish(work, SHADOWS[detail] or 1)
end

function Meshed.Stamp(kind: string, detail: string): number
	local found = buildings[kind]
	return if found ~= nil and fine(detail) and ready[found.Set] ~= nil then 1 else 0
end

function Meshed.Arrived(callback: () -> ())
	table.insert(listeners, callback)
end

-- Walls and bridges ---------------------------------------------------------------------------------------------------

-- A shape turned by quarters to the left, seen from above: what was behind is then at +X
local function turned(mask: number, quarters: number): number
	local wide = bit32.lshift(mask, quarters)
	return bit32.band(bit32.bor(wide, bit32.rshift(wide, 4)), 15)
end

local function wallPiece(work: Work, kind: string, roll: () -> number, offset: CFrame, full: boolean): boolean
	local found = walls[kind]
	local entry = if found then choose(found, 1, roll) else nil
	local plan = if entry then planOf(entry, full, "Wall") else nil
	if entry == nil or plan == nil then
		return false
	end
	put(work, plan, offset, lookOf(entry, roll), full)
	return true
end

function Meshed.Wall(mask: number, detail: Ctx.Detail, cell: number): Model?
	if not wallsWhole or not fine(detail) then
		return nil
	end
	local joins = bit32.band(mask, 15)
	for _, shape in WALLS do
		for quarters = 0, 3 do
			if turned(shape.Mask, quarters) == joins then
				local work = start("Wall", cell, false, false)
				if
					wallPiece(work, shape.Kind, dice(mask), CFrame.Angles(0, quarters * QUARTER, 0), detail == "Full")
				then
					return finish(work, SHADOWS[detail] or 1)
				end
				work.Model:Destroy()
				return nil
			end
		end
	end
	return nil
end

function Meshed.WallRun(length: number, detail: Ctx.Detail, cell: number): Model?
	if not wallsWhole or not fine(detail) or length < 1 then
		return nil
	end
	local work = start("Wall", cell, false, false)
	local roll = dice(length)
	for index = 1, length do
		if not wallPiece(work, "WallStraight", roll, CFrame.new(index - length / 2 - 0.5, 0, 0), detail == "Full") then
			work.Model:Destroy()
			return nil
		end
	end
	return finish(work, SHADOWS[detail] or 1)
end

function Meshed.Bridge(cell: number, detail: Ctx.Detail?): Model?
	local rank: Ctx.Detail = detail or "Full"
	if not fine(rank) then
		return nil
	end
	local work = start("Bridge", cell, false, false)
	if wallPiece(work, "Bridge", dice(1), CFrame.identity, rank == "Full") then
		return finish(work, SHADOWS[rank] or 1)
	end
	work.Model:Destroy()
	return nil
end

-- Things and people ---------------------------------------------------------------------------------------------------

local function whole(
	groups: { string },
	key: string,
	cell: number,
	figure: boolean,
	prefer: string,
	shadows: number
): Model?
	for _, group in groups do
		local found = keys[group]
		local entry = if found then found[key] else nil
		if entry then
			local plan = planOf(entry, true, prefer)
			if plan == nil then
				return nil
			end
			local work = start(entry.Asset.Kind, cell, figure, true)
			put(work, plan, CFrame.identity, lookOf(entry, nil), true)
			local root = work.Root
			if figure and root then
				for held, holder in HOLDS do
					local joint, hand = root:FindFirstChild(held), work.Model:FindFirstChild(holder)
					if joint and joint:IsA("Motor6D") and hand and hand:IsA("BasePart") and hand ~= root then
						joint.C0 = hand.CFrame:ToObjectSpace(root.CFrame * joint.C0)
						joint.Part0 = hand
					end
				end
			end
			return finish(work, shadows)
		end
	end
	return nil
end

local PROPS: { string } = { "Props" }
for _, group in Types.Buildings do
	table.insert(PROPS, group)
end
table.insert(PROPS, "Walls")

-- Anything by its key, in the colours it was made for. Tinted pieces have the attribute "Tint" ("Wall" or "Roof") for
-- whoever wants another colour, and every mark of the asset is an attachment of the PrimaryPart with the mark's name.
function Meshed.Prop(key: string, cell: number): Model?
	return whole(PROPS, key, cell, false, "Wall", 1)
end

-- Somebody from People or Hero. The body is the piece named "Body" (else the biggest that does not move); every other
-- piece hangs on it by a Motor6D in the body that has the piece's name. The joint sits where the piece was given a
-- pivot (kit.sway or kit.spin), else at the mark with the piece's name (the Head at "Neck", the Tool at "HandR"), else
-- in the piece's middle: turn the piece by multiplying the Motor6D's C0, as the renderer does with what spins. "Sway"
-- and "Spin" are kept as attributes too (axis times degrees or pace). The Tool hangs on ArmR, so it swings along.
function Meshed.Figure(key: string, cell: number): Model?
	local hero = keys.Hero ~= nil and keys.Hero[key] ~= nil and (keys.People == nil or keys.People[key] == nil)
	return whole({ "People", "Hero" }, key, cell, true, "Body", if hero then 1 else 0)
end

-- The pieces and the meshes to copy; nil while one is missing. The first is what carries the others.
function Meshed.Pieces(key: string): { { Piece: Piece, Mesh: BasePart } }?
	for _, group in { "People", "Props" } do
		local found = keys[group]
		local entry = if found then found[key] else nil
		if entry then
			local plan = planOf(entry, true, "Body")
			if plan == nil then
				return nil
			end
			local pieces = { { Piece = entry.Asset.Pieces[plan.First], Mesh = plan.Templates[plan.First] } }
			for index, piece in entry.Asset.Pieces do
				if index ~= plan.First then
					table.insert(pieces, { Piece = piece, Mesh = plan.Templates[index] })
				end
			end
			return pieces
		end
	end
	return nil
end

-- Arriving ------------------------------------------------------------------------------------------------------------

for set in sets do
	Meshes.When(set, function(folder: Folder)
		ready[set] = folder
		for _, callback in listeners do
			callback()
		end
	end)
end

return table.freeze(Meshed)
