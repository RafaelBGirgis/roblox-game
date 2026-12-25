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
}
export type Set = { [string]: Drawn }

local Links = {}

local LOOK = LandStyle.Links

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
	local sag = 0
	if LinkConfig.Links[link].Look == "Bridge" then
		sag = LinkShapes.Sag(long, level)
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
	return { Handle = handle, Level = level, Detail = detail, Part = part, Far = far, To = to, Aimed = to }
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
			drawn.Aimed = drawn.To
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

-- The head turns and nods: a bridge to it swings along, as one piece, from its lower end. Every frame.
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
		local foot = CFrame.new(ends.From * scale)
		Kit.Nudge(drawn.Handle, foot * turn(drawn.To - ends.From, to - ends.From) * foot:Inverse())
	end
end

return table.freeze(Links)
