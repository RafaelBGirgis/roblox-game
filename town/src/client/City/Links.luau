--!strict
-- The bridges and stairs that stand on a golem (LinkConfig, KINGDOM.md "Links"): draws them, keeps the bridges to the
-- crown between their two ends while the head moves, and tells where somebody walks who crosses one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local LandStyle = require(Shared.Config.LandStyle)
local LinkConfig = require(Shared.Config.LinkConfig)

local Kit = require(script.Parent.Parent.Town.Kit)
local LinkShapes = require(script.Parent.LinkShapes)

type GridId = GridConfig.GridId
type Ends = { From: Vector3, To: Vector3, A: GridId, B: GridId }
type Drawn = {
	Handle: Kit.Handle,
	Level: number,
	Detail: number,
	Part: BasePart, -- that carries it
	Far: BasePart, -- that carries its other end
	To: Vector3, -- where that end was when it was drawn, seen from Part
	Aimed: Vector3, -- and where it is now
	Long: number, -- how much longer than drawn it is now
	Lift: number, -- and how much higher its middle
}
export type Set = { [string]: Drawn }

local Links = {}

local LOOK = LandStyle.Links
local NOWHERE = Vector3.one * 1e6 -- for a bridge that has yet to find where the head looks

-- Both ends, each on its own body part
local ENDS: { [string]: Ends } = {}
for link in LinkConfig.Links do
	local a, b = Grid.LinkEnds(link)
	ENDS[link] = { From = Grid.Place(a.Grid, a.Cell), To = Grid.Place(b.Grid, b.Cell), A = a.Grid, B = b.Grid }
end

-- Where the other end is, seen from the first one's body part, in body units
local function farEnd(ends: Ends, part: BasePart, far: BasePart, scale: number): Vector3
	if part == far then
		return ends.To
	end
	return part.CFrame:PointToObjectSpace(far.CFrame:PointToWorldSpace(ends.To * scale)) / scale
end

-- How far the middle of a bridge is pulled up while the head is turned aside, in body units. `part` and `far` carry the ends.
local function liftOf(link: string, level: number, part: BasePart, far: BasePart): number
	if part == far or LinkConfig.Links[link].Look ~= "Bridge" then
		return 0
	end
	local ends = ENDS[link]
	local look = part.CFrame:VectorToObjectSpace(far.CFrame.LookVector)
	local aside = math.abs(math.atan2(look.X, -look.Z))
	local share = math.min(1, aside / math.rad(LOOK.Aside))
	return LinkShapes.Sag((ends.To - ends.From).Magnitude, level) * LOOK.Lift * share
end

-- Where the feet of somebody are who has crossed `share` of a link, starting on `from`: seen from the body part of `from`
-- (`near`), and how long the way is, in body units. `far` carries the other end.
function Links.Walk(
	link: string,
	level: number,
	from: GridId,
	share: number,
	near: BasePart,
	far: BasePart,
	scale: number
): (Vector3, number)
	local ends = ENDS[link]
	local start, goal = ends.From, ends.To
	if from ~= ends.A then
		start, goal = goal, start
	end
	if near ~= far then
		goal = near.CFrame:PointToObjectSpace(far.CFrame:PointToWorldSpace(goal * scale)) / scale
	end
	local long = (goal - start).Magnitude
	if LinkConfig.Links[link].Look == "Gate" then
		-- Through the rock: in at the one door, along the middle of the limb and out at the other
		local place = start:Lerp(goal, share)
		local deep = math.clamp(math.min(share, 1 - share) * LOOK.GateIn, 0, 1)
		return place:Lerp(Vector3.new(0, place.Y - LOOK.GateDown, 0), deep * 0.7) + Vector3.new(0, LOOK.Top, 0), long
	end
	local sag = 0
	if LinkConfig.Links[link].Look == "Bridge" then
		sag = LinkShapes.Sag(long, level)
		if near ~= far then
			sag -= if from == ends.A then liftOf(link, level, near, far) else liftOf(link, level, far, near)
		end
	end
	return LinkShapes.Along(start, goal, share, sag) + Vector3.new(0, LOOK.Top, 0), long
end

function Links.Count(set: Set): number
	local count = 0
	for _, drawn in set do
		count += #drawn.Handle.Items
	end
	return count
end

function Links.Clear(set: Set)
	for link, drawn in set do
		Kit.Destroy(drawn.Handle)
		set[link] = nil
	end
end

local function draw(link: string, level: number, detail: number, part: BasePart, far: BasePart, scale: number): Drawn
	local ends = ENDS[link]
	local to = farEnd(ends, part, far, scale)
	local b = Kit.Sketch()
	b.Detail = math.max(1, detail)
	if detail == 0 then
		LinkShapes.Plain(b, ends.From, to, LinkConfig.Links[link].Look, level)
	elseif LinkConfig.Links[link].Look == "Bridge" then
		LinkShapes.Bridge(b, ends.From, to, level)
	else
		LinkShapes.Stairs(b, { ends.From, to }, level)
	end
	Kit.Reduce(b, b.Detail)
	local handle = Kit.Build(b, link, scale, CFrame.identity, part)
	return {
		Handle = handle,
		Level = level,
		Detail = detail,
		Part = part,
		Far = far,
		To = to,
		Aimed = NOWHERE, -- the head may look aside already, so Follow has yet to lift it
		Long = 1,
		Lift = 0,
	}
end

-- The shortest turn from one direction to another
local function turn(from: Vector3, to: Vector3): CFrame
	local axis = from:Cross(to)
	local size = axis.Magnitude
	if size < 1e-6 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis / size, math.atan2(size, from:Dot(to)))
end

-- Links of a town that are not drawn just now (CityRenderer), by town: nobody is seen on them either (CityPeople)
local concealed: { [number]: { [string]: boolean } } = {}
function Links.Conceal(townId: number, links: { [string]: boolean }?)
	concealed[townId] = links :: any
end

function Links.IsConcealed(townId: number, link: string): boolean
	local links = concealed[townId]
	return links ~= nil and links[link] == true
end

-- `detail`: 0 = a few plain pieces, else as for Kit.
-- Brings what is drawn in line with `built` (state.Links): at most one is built per call. `carrier` finds a district's body
-- part. True when something has changed.
function Links.Update(
	set: Set,
	built: { [string]: number }?,
	detail: number,
	scale: number,
	folder: Instance,
	carrier: (GridId) -> BasePart?
): boolean
	local changed = false
	for link, drawn in set do
		if built == nil or built[link] == nil then
			Kit.Destroy(drawn.Handle)
			set[link] = nil
			changed = true
		end
	end
	for link, level in built or {} do
		if LinkConfig.Links[link] == nil or LinkConfig.Links[link].Look == "Gate" then
			continue -- its doors belong to the land (DeckLand)
		end
		local ends = ENDS[link]
		local part, far = if ends then carrier(ends.A) else nil, if ends then carrier(ends.B) else nil
		local drawn = set[link]
		if part == nil or far == nil then
			if drawn then
				Kit.Destroy(drawn.Handle)
				set[link] = nil
				changed = true
			end
			continue
		end
		if drawn and drawn.Handle.Scale ~= scale then
			Kit.SetScale(drawn.Handle, scale)
			drawn.Aimed, drawn.Long, drawn.Lift = NOWHERE, 1, 0
		end
		local weld = if drawn then drawn.Handle.Root.Weld else nil
		if
			drawn == nil
			or drawn.Level ~= level
			or drawn.Detail ~= detail
			or drawn.Far ~= far
			or weld == nil
			or weld.Part0 ~= part
		then
			if drawn then
				Kit.Destroy(drawn.Handle)
			end
			local new = draw(link, level, detail, part, far, scale)
			new.Handle.Model.Parent = folder
			set[link] = new
			return true
		end
	end
	return changed
end

local function scaled(at: CFrame, scale: number): CFrame
	return at.Rotation + at.Position * scale
end

-- Where a piece is when all of a link is drawn out `long` times along `way`, away from its foot, and its middle is pulled up
-- by `lift`; and how much longer the piece is then. It leans as the curve does there, or there would be steps. The towers
-- at the ends stay upright.
local function drawnOut(spec: Kit.Spec, foot: Vector3, way: Vector3, long: number, lift: number): (CFrame, number)
	local along, whole = way.Unit, way.Magnitude
	local far = (spec.At.Position - foot):Dot(along)
	local out = spec.At + along * (far * (long - 1))
	if spec.Key and string.find(spec.Key, LinkShapes.Portal, 1, true) then
		return out, 1
	end
	local share = math.clamp(far / whole, 0, 1)
	local up = lift * 4
	local now = along * long + Vector3.new(0, up * (1 - 2 * share) / whole, 0)
	local place = out.Position + Vector3.new(0, up * share * (1 - share), 0)
	return CFrame.new(place) * turn(along, now) * spec.At.Rotation, now.Magnitude
end

-- Draws a link out or together, every piece by its share: only the parts under its root, which Follow moves itself
local function stretch(handle: Kit.Handle, foot: Vector3, way: Vector3, long: number, lift: number)
	local rootNow = drawnOut(handle.Root.Spec, foot, way, long, lift)
	local along = way.Unit
	for _, item in handle.Items do
		local spec, weld = item.Spec, item.Weld
		local now, longer = drawnOut(spec, foot, way, long, lift)
		local own = spec.At:VectorToObjectSpace(along):Abs()
		item.Part.Size = spec.Size * (Vector3.one + own * (longer - 1)) * handle.Scale
		if item ~= handle.Root and weld then
			weld.C0 = scaled(rootNow:ToObjectSpace(now), handle.Scale)
		end
	end
end

-- The head turns and nods: a bridge to it swings along from its lower end, and grows as long as the way is then, so that
-- both ends stay where they stand. Every frame.
function Links.Follow(set: Set, scale: number)
	for link, drawn in set do
		if drawn.Part == drawn.Far or drawn.Handle.Scale ~= scale then
			continue
		end
		local ends = ENDS[link]
		local to = farEnd(ends, drawn.Part, drawn.Far, scale)
		if (to - drawn.Aimed).Magnitude < LOOK.Slack then
			continue
		end
		drawn.Aimed = to
		local before = drawn.To - ends.From
		local long = math.clamp((to - ends.From).Magnitude / before.Magnitude, LOOK.LongLeast, LOOK.LongMost)
		local lift = liftOf(link, drawn.Level, drawn.Part, drawn.Far)
		if math.abs(long - drawn.Long) * before.Magnitude > LOOK.Slack or math.abs(lift - drawn.Lift) > LOOK.Slack then
			drawn.Long, drawn.Lift = long, lift
			stretch(drawn.Handle, ends.From, before, long, lift)
		end
		local foot = CFrame.new(ends.From * scale)
		local root = drawn.Handle.Root.Spec
		local moved = drawnOut(root, ends.From, before, drawn.Long, drawn.Lift) * root.At:Inverse()
		Kit.Nudge(drawn.Handle, foot * turn(before, to - ends.From) * foot:Inverse() * scaled(moved, scale))
	end
end

return table.freeze(Links)
