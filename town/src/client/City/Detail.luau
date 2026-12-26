--!strict
-- Who gets how many parts. A golem has a fixed number of them (Config/LandStyle); this shares them out between land and
-- buildings: something for everything first, then more for the grid the camera works on, then for the rest. It also knows
-- which grids can be seen at all. No instances in here, so all of it can be tested.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GridConfig = require(Shared.Config.GridConfig)
local LandStyle = require(Shared.Config.LandStyle)

type GridId = GridConfig.GridId
export type QualityName = LandStyle.QualityName
-- Speck: the biggest part of a Block and nothing else. None: left out.
export type Name = "Full" | "Simple" | "Block" | "Speck" | "None"

export type LandAsk = { Id: GridId, Focus: boolean, Cost: { [number]: number } } -- parts by level 0..4
export type BuildingAsk = {
	Id: number,
	Focus: boolean,
	Size: number, -- cells of its box: the big ones are drawn better, and last to go
	Cost: { [string]: number }, -- parts by Name
}
export type Plan = {
	Lands: { [GridId]: number }, -- left out: not drawn at all
	Buildings: { [number]: Name },
	Parts: number, -- what it comes to
}

local Detail = {}

-- Can a grid be seen from `eye` (seen from the BodyPart, in body units)? `before`: it is seen now, so that a border does
-- not flicker. Shoulders and crown always can.
function Detail.Faces(id: GridId, eye: Vector3, before: boolean): boolean
	local grid = GridConfig.Grids[id]
	local slack = if before then LandStyle.Slack else 0
	if grid.Kind == "Cave" then
		local high = grid.Rows * GridConfig.Cell / 2
		local out = if grid.Faces == "Back" then 1 else -1
		local to = eye - (grid.Center + Vector3.new(0, high, out * grid.Depth / 2))
		if to.Magnitude < 0.001 then
			return true
		end
		return math.deg(math.acos(math.clamp(to.Unit.Z * out, -1, 1))) < LandStyle.CaveWide + slack
	elseif id == "Back" then
		local turn = math.deg(math.atan2(math.abs(eye.X), eye.Z)) -- 0 straight behind
		local rise = math.deg(math.atan2(math.abs(eye.Y), math.sqrt(eye.X * eye.X + eye.Z * eye.Z)))
		return turn < LandStyle.BackWide + slack or rise > 62 - slack
	elseif grid.Pack then
		-- Round the limb the shelf runs on, whose middle its mountain knows
		local axis = GridConfig.Mountains[id]
		local out = -Vector3.new(axis.Column - (grid.Columns + 1) / 2, 0, axis.Row - (grid.Rows + 1) / 2).Unit
		local to = eye - grid.Center
		local flat = Vector3.new(to.X, 0, to.Z)
		if flat.Magnitude < math.abs(to.Y) * 0.4 then
			return true -- from high above
		end
		return math.deg(math.acos(math.clamp(flat.Unit:Dot(out), -1, 1))) < LandStyle.ShelfWide + slack
	end
	return true
end

-- Is a ball somewhere in the picture? `half` are the tangents of half the angles of view.
function Detail.InPicture(camera: CFrame, half: Vector2, center: Vector3, radius: number): boolean
	local at = camera:PointToObjectSpace(center)
	local depth = -at.Z
	if depth < -radius then
		return false
	end
	local wide, high = half.X * (1 + LandStyle.FrameSlack), half.Y * (1 + LandStyle.FrameSlack)
	-- How far outside the side planes of the view the centre is
	return math.abs(at.X) - math.max(depth, 0) * wide < radius * math.sqrt(1 + wide * wide)
		and math.abs(at.Y) - math.max(depth, 0) * high < radius * math.sqrt(1 + high * high)
end

-- Shares out `parts`; a little is left over for what the next strokes of the brush add. What land shows already it may keep
-- out of that rest (`before`), so that painting never makes it change its level. `mine` golems never go below level 1 with their land unless it is needed to keep within them.
function Detail.Share(
	quality: QualityName,
	parts: number,
	mine: boolean,
	lands: { LandAsk },
	buildings: { BuildingAsk },
	before: Plan?
): Plan
	local plan: Plan = { Lands = {}, Buildings = {}, Parts = 0 }
	local spent = 0
	local rest = math.floor(parts * LandStyle.Rest)
	local landSpent = 0

	local earlier: { [GridId]: number } = if before then before.Lands else {}
	local function raiseLand(ask: LandAsk, level: number, most: number)
		local now = plan.Lands[ask.Id]
		while now and now < level do
			local more = ask.Cost[now + 1] - ask.Cost[now]
			local kept = (earlier[ask.Id] or -1) > now
			if spent + more > (if kept then parts else parts - rest) or (more > 0 and landSpent + more > most) then
				return
			end
			now += 1
			plan.Lands[ask.Id] = now
			spent += more
			landSpent += more
		end
	end
	local function raise(ask: BuildingAsk, to: Name)
		local more = ask.Cost[to] - ask.Cost[plan.Buildings[ask.Id]]
		if spent + more <= parts - rest then
			plan.Buildings[ask.Id] = to
			spent += more
		end
	end

	-- Open ground before caves, and the shelves in packed rock last, if there is not enough for all
	for turn = 1, 3 do
		for _, ask in lands do
			local grid = GridConfig.Grids[ask.Id]
			local own = if grid.Pack then 3 elseif grid.Kind == "Deck" then 1 else 2
			if own == turn and (mine or spent + ask.Cost[0] <= parts * 0.75) then
				plan.Lands[ask.Id] = 0
				spent += ask.Cost[0]
				landSpent += ask.Cost[0]
			end
		end
	end
	table.sort(buildings, function(a: BuildingAsk, b: BuildingAsk): boolean
		if a.Focus ~= b.Focus then
			return a.Focus
		end
		return if a.Size ~= b.Size then a.Size > b.Size else a.Id < b.Id
	end)
	for _, ask in buildings do
		plan.Buildings[ask.Id] = "None"
	end
	for _, ask in buildings do
		raise(ask, "Speck")
	end
	local share = if #buildings == 0
		then parts
		else parts * (if mine then LandStyle.LandShare else LandStyle.OtherLandShare)
	-- Roads are drawn from level 1 on, so where the camera works that comes first, whatever the others take
	for _, ask in lands do
		if ask.Focus then
			raiseLand(ask, 1, parts)
		end
	end
	for _, ask in lands do
		raiseLand(ask, 1, share)
	end
	-- Where the camera works, a house that looks like one comes before finer land and before the boxes elsewhere
	for _, ask in buildings do
		if ask.Focus and plan.Buildings[ask.Id] == "Speck" then
			raise(ask, "Simple")
		end
	end
	for _, ask in buildings do
		if plan.Buildings[ask.Id] == "Speck" then
			raise(ask, "Block")
		end
	end
	for _, ask in lands do
		if ask.Focus then
			raiseLand(ask, math.min(3, LandStyle.LandFocus[quality]), parts)
		end
	end
	for _, to in { "Simple", "Full" } :: { Name } do
		for _, ask in buildings do
			if ask.Focus and plan.Buildings[ask.Id] ~= "None" then
				raise(ask, to)
			end
		end
		for _, ask in lands do
			if ask.Focus then
				raiseLand(ask, LandStyle.LandFocus[quality], parts)
			end
		end
	end
	-- And everywhere else
	if mine or quality ~= "Low" then
		for _, ask in lands do
			raiseLand(ask, math.min(2, LandStyle.LandRest[quality]), share)
		end
		for _, ask in buildings do
			if not ask.Focus and plan.Buildings[ask.Id] == "Block" then
				raise(ask, "Simple")
			end
		end
	end
	if mine then
		for _, ask in lands do
			raiseLand(ask, LandStyle.LandRest[quality], share)
		end
	end
	plan.Parts = spent
	return plan
end

return table.freeze(Detail)
