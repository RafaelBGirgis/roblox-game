--!strict
-- The cave of the level this player is on, or the camp: walls, lifts, veins and what grows there. The server only has
-- the floor and the map; everything here is this screen's own. Walls follow the rim of the open cells in straight
-- pieces, so there are far fewer of them than cells. They stand up at once, the rest follows over some frames.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)
local Rooms = require(Shared.Config.Deep.Rooms)
local DeepMap = require(Shared.Sim.DeepMap)
local DeepPlace = require(Shared.DeepPlace)
local MeshKit = require(Shared.MeshKit)
local Meshes = require(Shared.Meshes)
local DeepSim = require(Shared.Sim.DeepSim)

local DeepAreas = require(script.Parent.DeepAreas)
local DeepModels = require(script.Parent.DeepModels)

local RULES = DeepConfig.Rules
local CELL = RULES.Cell
local CAMP = DeepConfig.Camp
local TOP = 84 -- of the walls; the camera stays under it
local THICK = 16
local LAMP = Color3.fromRGB(255, 206, 120)
local PER_FRAME = 24 -- parts, while the decoration goes up
local NEAR = 190 -- what is further from the camera than this does not move

type Quality = DeepModels.Quality
type Piece = DeepModels.Piece
type Point = { X: number, Z: number }
type Side = { Mid: Vector3, NX: number, NZ: number, Length: number } -- N: into the open

type Vein = {
	Index: number,
	Kind: string,
	Base: CFrame,
	Middle: Vector3,
	Parts: { BasePart },
	Offsets: { CFrame },
	Cracks: { BasePart },
	Stage: number,
	Left: number,
	ShakeUntil: number,
	RiseUntil: number,
}
type Site = {
	Index: number, -- 0 is the cracked wall
	Kind: string,
	Base: CFrame,
	Middle: Vector3,
	Usable: boolean,
	Left: number,
	Parts: { BasePart },
	Offsets: { CFrame },
	ShakeUntil: number,
}
type Living = { Part: BasePart, Frame: CFrame, Size: Vector3, Role: string, Phase: number }

local LOOK: { [Quality]: { Boulders: number, Vault: boolean, Growth: number, Lights: number, Patches: number, Lamps: number } } =
	{
		High = { Boulders = 56, Vault = true, Growth = 18, Lights = 10, Patches = 18, Lamps = 8 },
		Medium = { Boulders = 130, Vault = false, Growth = 11, Lights = 6, Patches = 8, Lamps = 4 },
		Low = { Boulders = math.huge, Vault = false, Growth = 3, Lights = 3, Patches = 0, Lamps = 2 },
	}

local DeepWorld = {}

local shownMap: DeepMap.Map? = nil

local folder: Folder? = nil
local visit = 0 -- counts Enter and Clear, so that a build that is still going on knows when to stop
local quality: Quality = "High"
local rock = Color3.new(0.5, 0.5, 0.5)
local veins: { [number]: Vein } = {}
local sites: { [number]: Site } = {}
local plates: { BasePart } = {}
local shownLevel = 0
local shaftOpen = true
local stashAt: Vector3? = nil
local redrawn: (() -> ())? = nil
local lampsLeft = 0
local living: { Living } = {}
local stash: Model? = nil
local clock = 0
local sinceIdle = 0

-- Rims ------------------------------------------------------------------------------------------------------------

-- Every closed line between open cells and rock, with the open ground always on the same side.
local function rims(map: DeepMap.Map): { { Point } }
	local size = map.Size
	local function open(column: number, row: number): boolean
		return column >= 0
			and row >= 0
			and column < size
			and row < size
			and string.byte(map.Open, row * size + column + 1) == 49
	end
	-- Points are halfway between the middles of neighbouring cells, named in half cells
	local nextOf: { [number]: number } = {}
	local WIDE = size * 2 + 8
	local function name(x: number, z: number): number
		return (z + 4) * WIDE + x + 4
	end
	for row = -1, size - 1 do
		for column = -1, size - 1 do
			local a, b = open(column, row), open(column + 1, row)
			local c, d = open(column + 1, row + 1), open(column, row + 1)
			local count = (if a then 1 else 0) + (if b then 1 else 0) + (if c then 1 else 0) + (if d then 1 else 0)
			if count == 0 or count == 4 then
				continue
			end
			local x, z = column * 2 + 2, row * 2 + 2
			local top, right, bottom, left = name(x, z - 1), name(x + 1, z), name(x, z + 1), name(x - 1, z)
			-- Each open corner cuts itself off; where two of them share a side their cuts join
			local cuts = { { a, top, left }, { d, left, bottom }, { c, bottom, right }, { b, right, top } } :: { any }
			local from: { [number]: number } = {}
			for _, cut in cuts do
				if cut[1] then
					from[cut[2]] = cut[3]
				end
			end
			for start, goal in table.clone(from) do
				local comes = false
				for _, other in from do
					comes = comes or other == start
				end
				if not comes then
					while from[goal] do
						goal = from[goal]
					end
					nextOf[start] = goal
				end
			end
		end
	end
	local loops: { { Point } } = {}
	local names: { number } = {}
	for start in nextOf do
		table.insert(names, start)
	end
	table.sort(names)
	for _, start in names do
		local loop: { Point } = {}
		local at: number? = start
		while at and nextOf[at] do
			table.insert(loop, { X = (at % WIDE - 4) * CELL / 2, Z = (math.floor(at / WIDE) - 4) * CELL / 2 })
			local next = nextOf[at]
			nextOf[at] = nil
			at = next
		end
		if #loop > 2 then
			table.insert(loops, loop)
		end
	end
	return loops
end

-- Leaves out every point that is close to the straight line without it.
local function simplify(loop: { Point }, slack: number): { Point }
	local keep: { [number]: boolean } = { [1] = true }
	local far, half = -1, 1
	for index, point in loop do
		local distance = (point.X - loop[1].X) ^ 2 + (point.Z - loop[1].Z) ^ 2
		if distance > far then
			far, half = distance, index
		end
	end
	keep[half] = true
	local function split(from: number, to: number)
		local a, b = loop[from], loop[(to - 1) % #loop + 1]
		local dx, dz = b.X - a.X, b.Z - a.Z
		local length = math.max(0.01, math.sqrt(dx * dx + dz * dz))
		local worst, at = slack, 0
		for index = from + 1, to - 1 do
			local off = math.abs((loop[index].X - a.X) * dz - (loop[index].Z - a.Z) * dx) / length
			if off > worst then
				worst, at = off, index
			end
		end
		if at > 0 then
			keep[at] = true
			split(from, at)
			split(at, to)
		end
	end
	split(1, half)
	split(half, #loop + 1)
	local result: { Point } = {}
	for index, point in loop do
		if keep[index] then
			table.insert(result, point)
		end
	end
	return result
end

local function sidesOf(level: number, loop: { Point }): { Side }
	local sides: { Side } = {}
	for index, from in loop do
		local to = loop[index % #loop + 1]
		local dx, dz = to.X - from.X, to.Z - from.Z
		local length = math.sqrt(dx * dx + dz * dz)
		if length > 0.1 then
			table.insert(sides, {
				Mid = DeepPlace.ToWorld(level, (from.X + to.X) / 2, (from.Z + to.Z) / 2),
				NX = -dz / length,
				NZ = dx / length,
				Length = length,
			})
		end
	end
	return sides
end

-- Building ----------------------------------------------------------------------------------------------------------

local function keepAlive(part: BasePart, role: string)
	table.insert(living, { Part = part, Frame = part.CFrame, Size = part.Size, Role = role, Phase = #living * 0.7 })
end

-- What moves by itself, see idle(). A piece with the role Lamp also gives light, as long as there are not too many.
local MOVES = { Fire = true, Arrow = true, Sway = true, Spin = true, Float = true, Pulse = true, Lamp = false }

local BARRED = Color3.fromRGB(255, 92, 72)
local bars: { BasePart } = {}
local arrows: { { Part: BasePart, Color: Color3 } } = {}

local function put(pieces: { Piece }, base: CFrame, parent: Instance): { BasePart }
	local parts = {}
	for _, piece in pieces do
		local part = DeepModels.Make(piece, base, parent)
		local role = piece.Role
		if role and MOVES[role] then
			keepAlive(part, role)
		elseif role == "Lamp" and lampsLeft > 0 then
			lampsLeft -= 1
			local light = Instance.new("PointLight")
			light.Color = piece.Color
			light.Range = 48
			light.Brightness = 1.4
			light.Shadows = false
			light.Parent = part
		end
		table.insert(parts, part)
	end
	return parts
end

-- All lamps, against what each asks for: the light comes from the level's own (Ambient), lamps only colour it
local LAMPS = 0.55
local function lamp(parent: Instance, at: Vector3, color: Color3, range: number, brightness: number)
	local holder = DeepModels.Make({
		Shape = "Block",
		Size = Vector3.one,
		At = CFrame.identity,
		Color = color,
		Clear = 1,
	}, CFrame.new(at), nil)
	holder.Name = "Lamp"
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness * LAMPS
	light.Shadows = false
	light.Parent = holder
	holder.Parent = parent
end

-- The sculpted rock of art/deep/cave.py, the same on every level and tinted by each
local CAVE =
	{ "CaveWall1", "CaveWall2", "CaveWall3", "CaveColumn", "CaveHeap1", "CaveHeap2", "CaveSpikes", "CaveSlabs" }
local PANEL = 48 -- how wide a wall panel was sculpted
-- Pressed flat against the wall that stops golem and camera: boulders that stood out further took the camera in
local PANEL_DEEP, PANEL_BACK = 0.5, 0.6
local COLUMN_WIDE, COLUMN_BACK = 0.72, 3
local sculpted = false -- whether this place is drawn with them
local INSIDE = 2 -- closer to a rock than this, the camera sees nothing but the rock
local rocks: { BasePart } = {}

-- The rock stands a little in front of the wall that stops the camera. A golem with its back to a wall would be hidden by it.
local function clearView(from: Vector3)
	for _, part in rocks do
		local at, half = part.CFrame:PointToObjectSpace(from), part.Size / 2
		local inside = math.abs(at.X) < half.X + INSIDE
			and math.abs(at.Y) < half.Y + INSIDE
			and math.abs(at.Z) < half.Z + INSIDE
		part.LocalTransparencyModifier = if inside then 1 else 0
	end
end

-- The walls that stop a golem, and the dark roof that stops nothing.
local function raise(home: Folder, sides: { Side }, center: Vector3, width: number, material: Enum.Material?)
	sculpted = true
	for _, name in CAVE do
		sculpted = sculpted and MeshKit.Has(name)
	end
	for index, side in sides do
		local tone = (index % 3 - 1) * 0.05 - 0.06
		local frame = DeepModels.Facing(side.Mid, side.NX, side.NZ)
		-- Behind sculpted rock the wall is only what stops a golem, and the dark in the joints
		local color = DeepModels.Shade(rock, if sculpted then -0.3 else tone)
		DeepModels.Make(
			DeepModels.Box(0, TOP / 2 - 1, THICK / 2, side.Length, TOP + 2, THICK, color, {
				Collide = true,
				Role = "Wall",
				Material = material,
			}),
			frame,
			home
		)
		if sculpted then
			local count = math.floor(side.Length / PANEL + 0.5)
			for panel = 1, count do
				local along = ((panel - 0.5) / count - 0.5) * side.Length
				local kind = CAVE[(index * 7 + panel * 3) % 3 + 1]
				local shade = DeepModels.Shade(rock, 0.45 + ((index + panel) % 4) * 0.05)
				local part = DeepModels.Make(
					DeepModels.Mesh(kind, along, 0, PANEL_BACK, shade, {
						Scale = Vector3.new(side.Length / count / PANEL, 1, PANEL_DEEP),
						Role = "Rock",
					}),
					frame,
					home
				)
				table.insert(rocks, part)
			end
			-- Piled boulders where two walls meet hide the seam, and stand alone for a wall too short for a panel
			local column = DeepModels.Make(
				DeepModels.Mesh(
					"CaveColumn",
					-side.Length / 2,
					0,
					COLUMN_BACK,
					DeepModels.Shade(rock, 0.42 + index % 3 * 0.06),
					{
						Scale = Vector3.new(COLUMN_WIDE, 1, COLUMN_WIDE),
						Turn = CFrame.Angles(0, index * 2.4, 0),
						Role = "Rock",
					}
				),
				frame,
				home
			)
			table.insert(rocks, column)
		end
	end
	DeepModels.Make(
		DeepModels.Box(0, TOP + 2, 0, width, 4, width, DeepModels.Shade(rock, -0.62), { Role = "Roof" }),
		CFrame.new(center),
		home
	)
end

type Later = { () -> () } -- each adds a handful of parts

-- Rocks at the foot of the walls, and a vault where they meet the roof.
local function roughen(home: Folder, sides: { Side }, dice: DeepMap.Dice, clear: { Point }, level: number, later: Later)
	local look = LOOK[quality]
	for _, side in sides do
		local frame = DeepModels.Facing(side.Mid, side.NX, side.NZ)
		if look.Vault and level > 0 and not sculpted then
			local count = math.max(1, math.floor(side.Length / 95 + 0.5))
			for index = 1, count do
				local along = ((index - 0.5) / count - 0.5) * side.Length
				local lean, high = dice.Range(-32, -20), dice.Range(56, 66)
				local tone = dice.Range(-0.34, -0.2)
				table.insert(later, function()
					local vault =
						DeepModels.Box(along, high, 1, side.Length / count + 10, 46, 12, DeepModels.Shade(rock, tone), {
							Turn = CFrame.Angles(math.rad(lean), 0, 0),
						})
					DeepModels.Make(vault, frame, home)
				end)
			end
		end
		local count = math.floor(side.Length / look.Boulders + 0.5)
		for index = 1, count do
			local along = ((index - 0.5) / count - 0.5) * side.Length + dice.Range(-5, 5)
			local size, tone = dice.Range(10, 20), dice.Range(-0.12, 0.16)
			local turn = CFrame.Angles(dice.Range(-0.3, 0.3), dice.Range(0, 3), dice.Range(-0.4, 0.4))
			local at = (frame * CFrame.new(along, 0, 0)).Position
			local x, z = DeepPlace.ToLocal(level, at)
			local free = true
			for _, spot in clear do
				free = free and (spot.X - x) ^ 2 + (spot.Z - z) ^ 2 > 20 ^ 2
			end
			if free and sculpted then
				local kind = if dice.Range(0, 1) < 0.5 then "CaveHeap1" else "CaveHeap2"
				table.insert(later, function()
					DeepModels.Make(
						DeepModels.Mesh(kind, along, 0, -1, DeepModels.Shade(rock, 0.45 + tone), {
							Scale = size / 13,
							Turn = CFrame.Angles(0, turn.Y - 0.5, 0),
						}),
						frame,
						home
					)
				end)
			elseif free then
				table.insert(later, function()
					DeepModels.Make(
						DeepModels.Box(
							along,
							size * 0.22,
							size * 0.14,
							size,
							size * 0.8,
							size * 0.72,
							DeepModels.Shade(rock, tone),
							{
								Turn = turn,
							}
						),
						frame,
						home
					)
				end)
			end
		end
	end
end

local function buildLift(home: Folder, level: number, spot: Point, shaft: boolean, turnTo: Point)
	local at = DeepPlace.ToWorld(level, spot.X, spot.Z)
	local dx, dz = turnTo.X - spot.X, turnTo.Z - spot.Z
	local frame = if dx * dx + dz * dz > 1 then DeepModels.Facing(at, dx, dz) else CFrame.new(at)
	local pieces = DeepModels.Lift(RULES.LiftRadius, TOP, shaft, quality)
	for index, part in put(pieces, frame, home) do
		local role = pieces[index].Role
		if role == "Bars" then
			table.insert(bars, part)
		elseif role == "Arrow" then
			table.insert(arrows, { Part = part, Color = part.Color })
		end
	end
	lamp(home, at + Vector3.new(0, 22, 0), LAMP, 60, 1.7)
	if shaft then
		lamp(home, (frame * CFrame.new(0, 12, -22)).Position, Color3.fromRGB(120, 210, 255), 32, 1.2)
	end
end

-- Veins ----------------------------------------------------------------------------------------------------------------

local function dropParts(parts: { BasePart })
	for _, part in parts do
		part:Destroy()
	end
	table.clear(parts)
end

local function showStub(vein: Vein)
	local home = folder
	if home then
		dropParts(vein.Parts)
		dropParts(vein.Cracks)
		vein.Offsets = {}
		vein.Stage = 0
		vein.Parts = put(DeepModels.Stub(vein.Kind, rock), vein.Base, home)
	end
end

local function showWhole(vein: Vein)
	local home = folder
	if home then
		dropParts(vein.Parts)
		dropParts(vein.Cracks)
		vein.Stage = 0
		vein.Offsets = {}
		vein.Parts = put(DeepAreas.Vein(shownLevel, vein.Kind, rock, vein.Index % 4, quality), vein.Base, home)
		for index, part in vein.Parts do
			vein.Offsets[index] = vein.Base:ToObjectSpace(part.CFrame)
		end
	end
end

local function crack(vein: Vein)
	local home = folder
	local stage = if vein.Left <= 0.28 then 3 elseif vein.Left <= 0.55 then 2 elseif vein.Left <= 0.85 then 1 else 0
	while home and vein.Stage < stage do
		vein.Stage += 1
		for _, part in put(DeepModels.Crack(vein.Kind, vein.Index % 4, vein.Stage), vein.Base, home) do
			table.insert(vein.Cracks, part)
		end
	end
end

local function placeVein(level: number, index: number, place: DeepMap.Vein, left: number): Vein
	local foot = DeepPlace.ToWorld(level, place.X, place.Z)
	return {
		Index = index,
		Kind = place.Kind,
		Base = DeepModels.Facing(foot, place.DX, place.DZ),
		Middle = foot + Vector3.new(0, DeepConfig.Veins[place.Kind].Size * 0.45, 0),
		Parts = {},
		Offsets = {},
		Cracks = {},
		Stage = 0,
		Left = left,
		ShakeUntil = 0,
		RiseUntil = 0,
	}
end

-- Sites ----------------------------------------------------------------------------------------------------------------

-- The plates around a trapped coffer go dark when it is open.
local function restPlates()
	for _, site in sites do
		if site.Kind == "RoomTrapped" and site.Left <= 0 then
			for _, part in plates do
				if part.Material == Enum.Material.Neon then
					part.Material = Enum.Material.Slate
					part.Color = DeepModels.Shade(rock, -0.4)
				end
			end
		end
	end
end

local function showSite(site: Site)
	local home, area = folder, DeepAreas.Of(shownLevel)
	if home == nil then
		return
	end
	for _, part in site.Parts do
		local at = 1
		while at <= #living do
			if living[at].Part == part then
				table.remove(living, at)
			else
				at += 1
			end
		end
	end
	dropParts(site.Parts)
	site.Offsets = {}
	local used = site.Usable and site.Left <= 0
	local pieces: { Piece } = {}
	if site.Index == 0 then
		local glow = DeepConfig.Levels[shownLevel].Glow
		if not used then
			pieces = if area and area.Nook then area.Nook(rock, glow) else DeepModels.Nook(rock, glow)
		end
	else
		local roll = DeepMap.Dice(shownLevel * 1000 + site.Index).Range
		pieces = DeepAreas.Site(shownLevel, site.Kind, rock, roll, used, quality)
	end
	site.Parts = put(pieces, site.Base, home)
	for index, part in site.Parts do
		site.Offsets[index] = site.Base:ToObjectSpace(part.CFrame)
	end
end

local function placeSite(level: number, index: number, place: DeepMap.Vein, usable: boolean, left: number)
	local foot = DeepPlace.ToWorld(level, place.X, place.Z)
	local site: Site = {
		Index = index,
		Kind = place.Kind,
		Base = DeepModels.Facing(foot, place.DX, place.DZ),
		Middle = foot + Vector3.new(0, 8, 0),
		Usable = usable,
		Left = left,
		Parts = {},
		Offsets = {},
		ShakeUntil = 0,
	}
	sites[index] = site
	return site
end

function DeepWorld.SiteHit(index: number, left: number)
	local site = sites[index]
	if site then
		site.Left = left
		site.ShakeUntil = clock + 0.18
	end
end

-- What a site does when it is used, nil if there is none.
function DeepWorld.SiteDoes(index: number): string?
	local site = sites[index]
	local config = if site then DeepConfig.Levels[shownLevel].Sites[site.Kind] else nil
	return if config then config.Does.Kind else nil
end

function DeepWorld.SiteUsed(index: number)
	local site = sites[index]
	if site then
		site.Left = 0
		showSite(site)
		restPlates()
	end
end

function DeepWorld.SiteBack(index: number)
	local site = sites[index]
	if site then
		site.Left = 1
		showSite(site)
	end
end

-- The wall falls, and the map has new ways.
function DeepWorld.NookOpen()
	if shownMap then
		shownMap = DeepMap.Opened(shownMap)
	end
	DeepWorld.SiteUsed(0)
end

function DeepWorld.VeinPlace(index: number): Vector3?
	local vein = veins[index]
	return if vein then vein.Middle else nil
end

-- The nearest vein or site that can still be struck.
function DeepWorld.NearestVein(from: Vector3): Vector3?
	local best: Vector3?, nearest = nil, math.huge
	for _, vein in veins do
		local way = vein.Middle - from
		local far = Vector3.new(way.X, 0, way.Z).Magnitude
		if vein.Left > 0 and far < nearest then
			best, nearest = vein.Middle, far
		end
	end
	for _, site in sites do
		local way = site.Middle - from
		local far = Vector3.new(way.X, 0, way.Z).Magnitude
		if site.Usable and site.Left > 0 and far < nearest then
			best, nearest = site.Middle, far
		end
	end
	return best
end

-- The nearest site of this kind that has not been used.
function DeepWorld.NearestSite(kind: string, from: Vector3): Vector3?
	local best: Vector3?, nearest = nil, math.huge
	for _, site in sites do
		local way = site.Middle - from
		local far = Vector3.new(way.X, 0, way.Z).Magnitude
		if site.Kind == kind and site.Left > 0 and far < nearest then
			best, nearest = site.Middle, far
		end
	end
	return best
end

-- Of the level that is shown; nil in the camp.
function DeepWorld.Map(): DeepMap.Map?
	return shownMap
end

function DeepWorld.VeinHit(index: number, left: number)
	local vein = veins[index]
	if vein then
		vein.Left = left
		vein.ShakeUntil = clock + 0.18
		crack(vein)
	end
end

function DeepWorld.VeinBroken(index: number)
	local vein = veins[index]
	if vein then
		vein.Left = 0
		showStub(vein)
	end
end

function DeepWorld.VeinBack(index: number)
	local vein = veins[index]
	if vein then
		vein.Left = 1
		showWhole(vein)
		vein.RiseUntil = clock + 0.6
	end
end

-- Coming and going --------------------------------------------------------------------------------------------------------

-- The floors are the server's and hidden there: from a mountain on the island one would see them in the sky.
local function showFloor(level: number, shown: boolean)
	local floors = workspace:FindFirstChild("DeepFloors")
	local floor = floors and floors:FindFirstChild(`Floor{level}`)
	if floor and floor:IsA("BasePart") then
		floor.Transparency = if shown then 0 else 1
	elseif floors and shown then
		-- That of a floor of the endless depths may still be on its way
		local mine = visit
		task.spawn(function()
			local late = floors:WaitForChild(`Floor{level}`, 20)
			if late and visit == mine then
				showFloor(level, true)
			end
		end)
	end
end

-- Calls back after the level was drawn again because its sculptures came: the creatures can wear theirs now too.
function DeepWorld.OnRedrawn(callback: () -> ())
	redrawn = callback
end

function DeepWorld.Clear()
	table.clear(rocks)
	visit += 1
	shaftOpen, stashAt = true, nil
	showFloor(shownLevel, false)
	shownMap = nil
	if folder then
		folder:Destroy()
		folder = nil
	end
	stash = nil
	table.clear(veins)
	table.clear(sites)
	table.clear(plates)
	table.clear(living)
	table.clear(bars)
	table.clear(arrows)
end

-- The shaft of this level: barred with a red arrow, or open with a blue one.
function DeepWorld.SetShaft(open: boolean)
	shaftOpen = open
	for _, part in bars do
		part.Transparency = if open then 1 else 0
	end
	for _, arrow in arrows do
		arrow.Part.Color = if open then arrow.Color else BARRED
	end
end

function DeepWorld.SetStash(position: Vector3?)
	stashAt = position
	if stash then
		stash:Destroy()
		stash = nil
	end
	if position and folder then
		local bag = Instance.new("Model")
		bag.Name = "Stash"
		put(DeepModels.Stash(), CFrame.new(position), bag)
		lamp(bag, position + Vector3.new(0, 8, 0), Color3.fromRGB(255, 220, 110), 26, 1.4)
		bag.Parent = folder
		stash = bag
	end
end

local CampArea = require(script.Parent.Areas.Camp)
local CampConfig = require(Shared.Config.Deep.Camp)

local function buildCamp(home: Folder, dice: DeepMap.Dice, later: Later)
	rock = CAMP.Rock
	local radius = RULES.CampRadius * CELL - 6
	local loop: { Point } = {}
	for index = 1, 22 do
		local angle = index / 22 * math.pi * 2
		local far = radius * (1 + 0.05 * math.sin(angle * 3))
		table.insert(loop, { X = math.cos(angle) * far, Z = math.sin(angle) * far })
	end
	local center = DeepPlace.Center(0)
	local sides = sidesOf(0, loop)
	raise(home, sides, center, radius * 2 + 60)

	buildLift(home, 0, CAMP.Lift, false, CAMP.Lift)
	local middle = Vector3.new(0, 0, 0)
	local function stand(pieces: { Piece }, at: Point, toward: Vector3)
		put(pieces, DeepModels.Facing(DeepPlace.ToWorld(0, at.X, at.Z), toward.X - at.X, toward.Z - at.Z), home)
	end
	stand(DeepModels.Anvil(), CAMP.Anvil, middle)
	stand(DeepModels.Chest(), CAMP.Chest, middle)
	stand(DeepModels.Stair(), CAMP.Stair, middle)
	stand(DeepModels.Board(), { X = 40, Z = -68 }, middle)
	stand(DeepModels.Fire(), { X = 0, Z = -8 }, middle)
	lamp(home, DeepPlace.ToWorld(0, 0, -8) + Vector3.new(0, 12, 0), Color3.fromRGB(255, 160, 80), 60, 1.6)
	lamp(home, DeepPlace.ToWorld(0, 60, 6) + Vector3.new(0, 14, 0), Color3.fromRGB(255, 130, 60), 48, 1.5)
	lamp(home, DeepPlace.ToWorld(0, -56, 6) + Vector3.new(0, 18, 0), Color3.fromRGB(255, 214, 130), 44, 1.2)
	lamp(home, DeepPlace.ToWorld(0, 0, 76) + Vector3.new(0, 24, 0), Color3.fromRGB(200, 232, 255), 56, 1.6)
	local clear: { Point } = { CAMP.Lift, CAMP.Anvil, CAMP.Chest, CAMP.Stair, { X = 84, Z = 10 } }
	table.insert(clear, { X = CampConfig.Shelf.X, Z = CampConfig.Shelf.Z })
	roughen(home, sides, dice, clear, 0, later)
	local cloths = { Color3.fromRGB(214, 98, 74), Color3.fromRGB(88, 146, 168), Color3.fromRGB(230, 178, 84) }
	for index, spot in
		{ { X = -84, Z = -34 }, { X = -74, Z = -52 }, { X = -64, Z = 60 }, { X = 70, Z = 58 }, { X = 84, Z = -28 } }
	do
		table.insert(later, function()
			stand(DeepModels.Tent(cloths[index % 3 + 1]), spot, middle)
		end)
	end
	for _, spot in
		{ { X = -30, Z = -78 }, { X = -84, Z = 34 }, { X = 88, Z = 40 }, { X = 34, Z = 66 }, { X = -34, Z = 66 } }
	do
		table.insert(later, function()
			stand(DeepModels.Lantern(), spot, middle)
		end)
	end
	CampArea.Build(home, put, later, quality)
end

local function buildLevel(
	home: Folder,
	level: number,
	map: DeepMap.Map,
	left: { number },
	siteLeft: { number },
	dice: DeepMap.Dice,
	later: Later
)
	local config, look = DeepConfig.Levels[level], LOOK[quality]
	local area = DeepAreas.Of(level)
	rock = config.Rock
	local sides: { Side } = {}
	for _, loop in rims(DeepMap.Opened(map)) do
		-- A little further from the true rim saves many walls on weak phones
		for _, side in sidesOf(level, simplify(loop, if quality == "High" then 4 else 5)) do
			table.insert(sides, side)
		end
	end
	raise(home, sides, DeepPlace.Center(level), map.Size * CELL + 40, config.Wall)

	-- Lifts look towards the middle of the level, so that nobody comes up facing a wall
	local middle = { X = map.Size * CELL / 2, Z = map.Size * CELL / 2 }
	buildLift(home, level, map.Entry, false, middle)
	if map.Shaft then
		buildLift(home, level, map.Shaft, true, middle)
	end

	local clear: { Point } = {}
	for index, place in map.Veins do
		local vein = placeVein(level, index, place, left[index] or 1)
		veins[index] = vein
		table.insert(clear, { X = place.X, Z = place.Z })
		table.insert(later, function()
			if #vein.Parts > 0 then
				return -- it broke or grew before its turn came
			elseif vein.Left <= 0 then
				showStub(vein)
			else
				showWhole(vein)
				crack(vein)
			end
		end)
	end

	-- The cracked wall at once: it stops a golem
	local nook = map.Nook
	if nook then
		local wall: DeepMap.Vein = { Kind = "Nook", X = nook.X, Z = nook.Z, DX = nook.DX, DZ = nook.DZ }
		showSite(placeSite(level, 0, wall, true, if nook.Shut then 1 else 0))
		table.insert(clear, { X = nook.X, Z = nook.Z })
	end
	for index, place in map.Sites do
		local plan = config.Sites[place.Kind]
		local site = placeSite(level, index, place, plan.Toughness ~= nil, siteLeft[index] or 1)
		table.insert(clear, { X = place.X, Z = place.Z })
		table.insert(later, function()
			if #site.Parts == 0 then
				showSite(site)
			end
		end)
	end
	for _, place in map.Vents do
		local hazard = config.Hazards[tonumber(place.Kind) :: number]
		local pieces = DeepAreas.Vent(level, hazard.Name, rock, dice.Range)
		if #pieces > 0 then
			local frame = DeepModels.Facing(DeepPlace.ToWorld(level, place.X, place.Z), place.DX, place.DZ)
			table.insert(later, function()
				local parts = put(pieces, frame, home)
				if hazard.Name == Rooms.Hazard then
					table.move(parts, 1, #parts, #plates + 1, plates)
					restPlates()
				end
			end)
		end
	end
	if area and area.Hall then
		for index, hall in map.Halls do
			local pieces = area.Hall(hall.Radius, index, dice.Range, quality)
			local frame = CFrame.new(DeepPlace.ToWorld(level, hall.X, hall.Z))
			table.insert(later, function()
				put(pieces, frame, home)
			end)
		end
	end

	local arena = map.Arena
	if arena and area and area.Arena then
		local at = DeepPlace.ToWorld(level, arena.X, arena.Z)
		local pieces = area.Arena((config.ArenaRadius or 8.5) * CELL, dice.Range, quality)
		table.insert(later, function()
			put(pieces, CFrame.new(at), home)
		end)
		lamp(home, at + Vector3.new(0, 26, 0), config.Glow, 60, 1.6)
	elseif arena then
		local at = DeepPlace.ToWorld(level, arena.X, arena.Z)
		local glow = config.Glow
		for ring, radius in { 34, 96 } do
			local steps = if ring == 1 then 8 else 14
			for index = 1, steps do
				local frame = CFrame.new(at) * CFrame.Angles(0, (index + ring * 0.5) / steps * math.pi * 2, 0)
				DeepModels.Make(
					DeepModels.Box(0, 0.1, -radius, radius * 4 / steps, 0.4, 1.6, glow, { Neon = true }),
					frame,
					home
				)
				if ring == 2 and index % 2 == 0 then
					local high = dice.Range(22, 46)
					local frameUp = frame * CFrame.Angles(0, 0, dice.Range(-0.08, 0.08))
					local stone = DeepModels.Shade(config.Rock, 0.12)
					DeepModels.Make(DeepModels.Box(0, high / 2, -radius - 10, 9, high, 9, stone), frameUp, home)
					DeepModels.Make(
						DeepModels.Box(0, high * 0.6, -radius - 5.2, 2, high * 0.5, 0.8, glow, { Neon = true }),
						frameUp,
						home
					)
				end
			end
		end
		lamp(home, at + Vector3.new(0, 26, 0), glow, 60, 1.6)
	end

	roughen(home, sides, dice, clear, level, later)

	-- Things that grow stand at the walls, where nobody walks
	local lights, tries, grown = 0, 0, 0
	while grown < look.Growth and tries < 400 do
		tries += 1
		local side = sides[dice.Whole(1, #sides)]
		if side.Length < 22 then
			continue
		end
		local along = dice.Range(-0.5, 0.5) * (side.Length - 20)
		local frame = DeepModels.Facing(side.Mid, side.NX, side.NZ) * CFrame.new(along, 0, -7)
		local x, z = DeepPlace.ToLocal(level, frame.Position)
		local free = DeepSim.LiftAt(map, x, z) == nil
		for _, spot in clear do
			free = free and (spot.X - x) ^ 2 + (spot.Z - z) ^ 2 > 25 ^ 2
		end
		if free then
			grown += 1
			table.insert(clear, { X = x, Z = z })
			local pieces = if area then area.Growth(dice.Range, config.Glow) else {}
			local lit = lights < look.Lights
			lights += 1
			table.insert(later, function()
				put(pieces, frame, home)
				if lit then
					lamp(home, (frame * CFrame.new(0, 12, -5)).Position, config.Glow, 46, 1.3)
				end
			end)
		end
	end
	for index = 1, look.Patches do
		local cell = dice.Whole(1, map.Size * map.Size)
		if string.byte(map.Open, cell) == 49 then
			local x, z = DeepMap.Middle(map.Size, cell)
			local wide, deep, tone = dice.Range(16, 34), dice.Range(14, 26), dice.Range(-0.12, 0.07)
			local hangs = index % 2 == 0
			table.insert(later, function()
				local at = CFrame.new(DeepPlace.ToWorld(level, x, z))
				if sculpted then
					local slabs = DeepModels.Mesh("CaveSlabs", 0, -0.3, 0, DeepModels.Shade(config.Floor, 0.3 + tone), {
						Scale = Vector3.new(wide / 34, 1, deep / 34),
						Turn = CFrame.Angles(0, wide, 0),
					})
					DeepModels.Make(slabs, at, home)
					if hangs then
						-- Stone teeth in the dark over it
						local teeth = DeepModels.Mesh("CaveSpikes", 0, TOP - 1, 0, DeepModels.Shade(rock, tone), {
							Scale = wide / 22,
							Turn = CFrame.Angles(0, deep, 0),
						})
						DeepModels.Make(teeth, at, home)
					end
				else
					DeepModels.Make(
						DeepModels.Egg(0, 0, 0, wide, 0.5, deep, DeepModels.Shade(config.Floor, tone)),
						at,
						home
					)
				end
			end)
		end
	end
end

-- Shows a level, or the camp (0, without a map). `left`: what is left of every vein, 0..1.
function DeepWorld.Enter(level: number, map: DeepMap.Map?, left: { number }?, howMuch: Quality, siteLeft: { number }?)
	DeepWorld.Clear()
	quality = howMuch
	shownLevel = level
	showFloor(level, true)
	lampsLeft = LOOK[quality].Lamps
	shownMap = map
	local home = Instance.new("Folder")
	home.Name = "Deep"
	folder = home
	local mine = visit
	local later: Later = {}
	local dice = DeepMap.Dice(level * 101 + (if map then map.Day else 0))
	if level > 0 and map then
		buildLevel(home, level, map, left or {}, siteLeft or {}, dice, later)
	else
		buildCamp(home, dice, later)
	end
	home.Parent = workspace
	task.spawn(function()
		local count = 0
		for _, build in later do
			if visit ~= mine then
				return
			end
			build()
			count += 4
			if count >= PER_FRAME then
				count = 0
				task.wait()
			end
		end
	end)

	-- Drawn plain where the sculptures had not come yet: once more as soon as they are all there
	local sets = table.clone(DeepConfig.Sets.Always)
	for _, set in DeepConfig.SetsOf(level) do
		table.insert(sets, set)
	end
	local function missing(): boolean
		for _, set in sets do
			if Meshes.Find(set) == nil then
				return true
			end
		end
		return false
	end
	if missing() then
		for _, set in sets do
			Meshes.When(set, function()
				if visit ~= mine or missing() then
					return
				end
				local leftNow, sitesNow = {}, {}
				for index, vein in veins do
					leftNow[index] = vein.Left
				end
				for index, site in sites do
					if index > 0 then
						sitesNow[index] = site.Left
					end
				end
				local open, bag = shaftOpen, stashAt
				DeepWorld.Enter(level, map, leftNow, howMuch, sitesNow)
				DeepWorld.SetShaft(open)
				DeepWorld.SetStash(bag)
				if redrawn then
					redrawn()
				end
			end)
		end
	end
end

-- Life ------------------------------------------------------------------------------------------------------------------

local function moveVeins()
	for _, vein in veins do
		local shaking, rising = clock < vein.ShakeUntil, clock < vein.RiseUntil
		if shaking or rising or vein.ShakeUntil > 0 or vein.RiseUntil > 0 then
			local base = vein.Base
			if rising then
				local share = (vein.RiseUntil - clock) / 0.6
				base *= CFrame.new(0, -DeepConfig.Veins[vein.Kind].Size * share * share, 0)
			end
			if shaking then
				local force = (vein.ShakeUntil - clock) / 0.18
				base *= CFrame.new(math.sin(clock * 90) * 0.7 * force, 0, math.cos(clock * 70) * 0.5 * force)
			end
			for index, part in vein.Parts do
				local offset = vein.Offsets[index]
				if offset then
					part.CFrame = base * offset
				end
			end
			if not shaking then
				vein.ShakeUntil = 0
			end
			if not rising then
				vein.RiseUntil = 0
			end
		end
	end
end

local function moveSites()
	for _, site in sites do
		if site.ShakeUntil > 0 then
			local force = math.max(0, site.ShakeUntil - clock) / 0.18
			local base = site.Base
				* CFrame.new(math.sin(clock * 90) * 0.6 * force, 0, math.cos(clock * 70) * 0.4 * force)
			for index, part in site.Parts do
				local offset = site.Offsets[index]
				if offset then
					part.CFrame = base * offset
				end
			end
			if force == 0 then
				site.ShakeUntil = 0
			end
		end
	end
end

local function idle()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	for _, thing in living do
		if (thing.Frame.Position - eye).Magnitude > NEAR then
			continue
		end
		local wave = math.sin(clock * 3 + thing.Phase)
		if thing.Role == "Fire" then
			local tall = 1 + 0.14 * math.sin(clock * 11 + thing.Phase) + 0.08 * wave
			thing.Part.Size = Vector3.new(thing.Size.X, thing.Size.Y * tall, thing.Size.Z)
		elseif thing.Role == "Arrow" then
			thing.Part.CFrame = thing.Frame + Vector3.new(0, math.sin(clock * 3) * 1.6, 0)
		elseif thing.Role == "Float" then
			local slow = math.sin(clock * 1.2 + thing.Phase)
			thing.Part.CFrame = (thing.Frame + Vector3.new(0, slow * 1.4, 0)) * CFrame.Angles(0, slow * 0.3, 0)
		elseif thing.Role == "Spin" then
			thing.Part.CFrame = thing.Frame * CFrame.Angles(0, clock * 0.8 + thing.Phase, 0)
		elseif thing.Role == "Sway" then
			-- Hangs from its upper end
			local up = CFrame.new(0, thing.Size.Y / 2, 0)
			local swing = CFrame.Angles(math.sin(clock * 1.1 + thing.Phase) * 0.07, 0, wave * 0.04)
			thing.Part.CFrame = thing.Frame * up * swing * up:Inverse()
		elseif thing.Role == "Pulse" then
			thing.Part.Transparency = 0.25 + 0.25 * math.sin(clock * 2 + thing.Phase)
		end
	end
end

function DeepWorld.Step(dt: number)
	clock += dt
	local camera = workspace.CurrentCamera
	if camera then
		clearView(camera.CFrame.Position)
	end
	moveVeins()
	moveSites()
	sinceIdle += dt
	if sinceIdle > 1 / 20 then
		sinceIdle = 0
		idle()
	end
end

return table.freeze(DeepWorld)
