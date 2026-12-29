--!strict
-- How one tiny person lives in a dug cave: errands along the paths of CavePaths, and what happens when the rock around
-- them changes. Works out places only, in body units around the district's deck; PeopleController draws them. Knows
-- nothing about Roblox's world, so it is tested in tests/cave_paths_test. Moving allocates nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cave = require(Shared.Cave)
local CavePeopleConfig = require(Shared.Config.CavePeopleConfig)
local StyleConfig = require(Shared.Config.StyleConfig)

local CavePaths = require(script.Parent.CavePaths)

type Graph = CavePaths.Graph
export type Activity = "Live" | "Panic" | "Wave" | "Cheer" | "Dance"
export type Act = CavePeopleConfig.Act | "Idle" | "Heart" | "Pick" | "Party"
-- A Random, or what stands in for it in tests
export type Dice = {
	NextNumber: (self: any, low: number?, high: number?) -> number,
	NextInteger: (self: any, low: number, high: number) -> number,
}

export type Walker = {
	Mode: "Go" | "Enter" | "Stay" | "Leave" | "Drop" | "Escape",
	Cell: number, -- where they are, or were last
	Next: number, -- where they are going right now; the same as Cell while standing
	Share: number, -- of the way from Cell to Next
	Kind: CavePaths.Step,
	Lane: number, -- the Z they walk along
	Taste: number, -- 0..1, always the same for one person
	X: number,
	Y: number,
	Z: number,
	Climbing: boolean,

	-- What they are up to: go to Goal and do Act at the plan's place
	Goal: number,
	Act: Act,
	PlanX: number,
	PlanY: number,
	PlanZ: number,
	PlanSide: number, -- the rock a pick swings at
	PlanId: number, -- the building, or 0
	Hurry: boolean,

	-- Where they are off the path, and how far (0 on the path .. 1 there). `Doing` is the act of that place.
	SpotX: number,
	SpotY: number,
	SpotZ: number,
	SpotSide: number,
	SpotId: number,
	Doing: Act,
	Off: number,
	Until: number,

	Speed: number, -- of a fall
	FromX: number, -- of an escape
	FromY: number,
	CheerUntil: number,
	CheerX: number, -- what they look at
	CheerY: number,
	Distance: number, -- from the last change
}

local CaveWalk = {}

local PEOPLE = CavePeopleConfig
local HEIGHT = StyleConfig.People.HeightUnits
local HEART_VISITS = StyleConfig.People.HeartVisits

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function toward(from: number, to: number, most: number): number
	return if math.abs(to - from) <= most then to else from + math.sign(to - from) * most
end

-- Where the path puts them
local function place(w: Walker, graph: Graph)
	local shape = graph.Shape
	local x, y = CavePaths.Floor(shape, w.Cell)
	w.Climbing = false
	if w.Next ~= w.Cell then
		local toX, toY = CavePaths.Floor(shape, w.Next)
		local t = w.Share
		if w.Kind == "Climb" then
			w.Climbing = true
			y += (toY - y) * t
		elseif w.Kind == "Hop" then
			-- Up first and then across, so that no foot goes through the edge; the same way down
			local rising = toY > y
			local up = if rising then t else 1 - t
			local low, high = math.min(y, toY), math.max(y, toY)
			x += (toX - x) * t
			y = low + (high - low) * smooth((up - 0.06) / 0.26)
		elseif w.Kind == "Jump" then
			local columns = shape.Columns
			local top = math.min(graph.Ceiling[w.Cell], graph.Ceiling[(w.Cell + w.Next) // 2], graph.Ceiling[w.Next])
			local spare = (top - (w.Cell - 1) // columns) * shape.Cell.Y - HEIGHT
			x += (toX - x) * t
			y += math.min(PEOPLE.JumpHeight, spare) * 4 * t * (1 - t)
		else
			x += (toX - x) * t
		end
	end
	if w.Off > 0 then
		x += (w.SpotX - x) * w.Off
		y += (w.SpotY - y) * w.Off
	end
	w.X, w.Y = x, y
end

-- A place around the middle of a ground cell, different for each `index`
local function around(w: Walker, graph: Graph, cell: number, index: number)
	local x, y = CavePaths.Floor(graph.Shape, cell)
	local a, b = index * 0.618 % 1, index * 0.755 % 1
	w.PlanX = x + (a - 0.5) * graph.Shape.Cell.X * 0.45
	w.PlanY = y
	w.PlanZ = if graph.Free[cell] then w.Lane + b * (PEOPLE.DeepZ - w.Lane) else w.Lane + b * 0.12
end

local function plan(w: Walker, graph: Graph, cell: number, act: Act, id: number?)
	w.Goal = cell
	w.Act = act
	w.PlanId = id or 0
	w.PlanSide = 0
	w.Hurry = false
	if w.Mode == "Stay" or w.Mode == "Enter" then
		w.Mode = "Leave"
	end
	if w.Mode == "Leave" and w.Off <= 0 then
		w.Mode = "Go"
	end
	-- Turn round here rather than at the next cell
	if w.Next ~= w.Cell and (cell == w.Cell or CavePaths.Toward(graph, w.Next, cell) == w.Cell) then
		w.Cell, w.Next, w.Share = w.Next, w.Cell, 1 - w.Share
	end
end

-- Any of the ground they can reach
local function stroll(w: Walker, graph: Graph, dice: Dice)
	local part = graph.Part[w.Cell]
	local cell = graph.Foot[w.Cell]
	for _ = 1, 6 do
		local try = graph.Ground[dice:NextInteger(1, #graph.Ground)]
		if graph.Part[try] == part then
			cell = try
			break
		end
	end
	around(w, graph, cell, dice:NextNumber(0, 50))
	plan(w, graph, cell, "Idle")
end

local function pick(w: Walker, graph: Graph, front: CavePaths.Front)
	local cell = graph.Shape.Cell
	local x, y = CavePaths.Floor(graph.Shape, front.Cell)
	plan(w, graph, front.Cell, "Pick")
	w.PlanX = x + front.Side * (cell.X / 2 - 0.06)
	w.PlanY = y
	w.PlanZ = w.Lane
	w.PlanSide = front.Side
end

-- Something new to do. People in a cave that is cut off do what there is to do in there.
function CaveWalk.Errand(w: Walker, graph: Graph, dice: Dice)
	local part = graph.Part[w.Cell]
	if part == nil or part == 0 then
		return -- still falling
	end
	if graph.Part[graph.Heart[1]] == part and dice:NextNumber() < HEART_VISITS then
		local cell = graph.Heart[dice:NextInteger(1, math.min(6, #graph.Heart))]
		around(w, graph, cell, dice:NextNumber(0, 50))
		plan(w, graph, cell, "Heart")
		return
	end
	if #graph.Visits > 0 and dice:NextNumber() < PEOPLE.VisitShare then
		for _ = 1, 5 do
			local visit = graph.Visits[dice:NextInteger(1, #graph.Visits)]
			if graph.Part[visit.Cell] == part then
				plan(w, graph, visit.Cell, visit.Act, visit.Id)
				w.PlanX, w.PlanY, w.PlanZ = visit.X, visit.Y, visit.Z
				return
			end
		end
	end
	if #graph.Fronts > 0 and dice:NextNumber() < PEOPLE.PickShare then
		for _ = 1, 5 do
			local front = graph.Fronts[dice:NextInteger(1, #graph.Fronts)]
			if graph.Part[front.Cell] == part then
				pick(w, graph, front)
				return
			end
		end
	end
	stroll(w, graph, dice)
end

-- Off to the dance: at the square if there is one here, or around the heart. `index` tells the dancers apart.
function CaveWalk.Party(w: Walker, graph: Graph, square: number?, index: number, dice: Dice)
	local part = graph.Part[w.Cell]
	if part == nil or part == 0 then
		return
	end
	if square then
		local count = 0
		for _, visit in graph.Visits do
			count += if visit.Id == square and graph.Part[visit.Cell] == part then 1 else 0
		end
		local wanted = if count > 0 then index % count + 1 else 0
		for _, visit in graph.Visits do
			if visit.Id == square and graph.Part[visit.Cell] == part then
				wanted -= 1
				if wanted == 0 then
					around(w, graph, visit.Cell, index)
					plan(w, graph, visit.Cell, "Party")
					w.Hurry = true
					return
				end
			end
		end
	end
	if graph.Part[graph.Heart[1]] == part then
		local cell = graph.Heart[index % math.min(8, #graph.Heart) + 1]
		around(w, graph, cell, index)
		plan(w, graph, cell, "Party")
	else
		stroll(w, graph, dice)
		w.Act = "Party"
	end
	w.Hurry = true
end

-- No plan, just away.
function CaveWalk.Scare(w: Walker, graph: Graph, dice: Dice)
	if (graph.Part[w.Cell] or 0) > 0 then
		stroll(w, graph, dice)
	end
end

function CaveWalk.New(graph: Graph, taste: number, dice: Dice): Walker
	local cell = graph.Ground[dice:NextInteger(1, #graph.Ground)]
	local x, y = CavePaths.Floor(graph.Shape, cell)
	local lane = PEOPLE.Lane + (taste * 2 - 1) * PEOPLE.LaneSpread
	local w: Walker = {
		Mode = "Go",
		Cell = cell,
		Next = cell,
		Share = 0,
		Kind = "Walk",
		Lane = lane,
		Taste = taste,
		X = x,
		Y = y,
		Z = lane,
		Climbing = false,
		Goal = cell,
		Act = "Idle",
		PlanX = x,
		PlanY = y,
		PlanZ = lane,
		PlanSide = 0,
		PlanId = 0,
		Hurry = false,
		SpotX = x,
		SpotY = y,
		SpotZ = lane,
		SpotSide = 0,
		SpotId = 0,
		Doing = "Idle",
		Off = 0,
		Until = 0,
		Speed = 0,
		FromX = 0,
		FromY = 0,
		CheerUntil = 0,
		CheerX = 0,
		CheerY = 0,
		Distance = 0,
	}
	CaveWalk.Errand(w, graph, dice)
	return w
end

local STAY: { [Act]: { number } } = {
	Idle = { 0.6, 2.5 },
	Heart = { 2.5, 9 },
	Pick = { PEOPLE.PickSeconds * 0.7, PEOPLE.PickSeconds * 1.2 },
	Party = { 0, 0 }, -- until the music stops
	Door = { 1.5, 7 },
	Stand = { 2, 5 },
	Sleep = { 7, 16 },
	Read = { 4, 9 },
	Sit = { 4, 10 },
	Water = { 2.5, 4 },
	Swing = { 5, 11 },
	Look = { 2, 5 },
}

-- One step in time. `pace` is this person's walking speed in units per second.
function CaveWalk.Step(w: Walker, graph: Graph, activity: Activity, now: number, dt: number, pace: number, dice: Dice)
	local shape = graph.Shape
	if w.Mode == "Escape" then
		-- Out in front of the rock and into the cave again
		w.Share = math.min(1, w.Share + dt / PEOPLE.HopSeconds)
		local x, y = CavePaths.Floor(shape, w.Next)
		local t = smooth(w.Share / 0.7)
		w.X, w.Y = w.FromX + (x - w.FromX) * t, w.FromY + (y - w.FromY) * t + 0.05 * math.sin(t * math.pi)
		w.Z = PEOPLE.OutZ + (w.Lane - PEOPLE.OutZ) * smooth((w.Share - 0.7) / 0.3)
		if w.Share >= 1 then
			w.Mode, w.Speed, w.Share = "Drop", 0, 0
		end
		return
	elseif w.Mode == "Drop" then
		local cell = graph.Foot[CavePaths.CellAt(shape, w.X, w.Y + 0.001)]
		local x, y = CavePaths.Floor(shape, cell)
		w.Speed = math.min(PEOPLE.DropSpeed, w.Speed + PEOPLE.DropGain * dt)
		if w.Y + HEIGHT > graph.Ceiling[cell] * shape.Cell.Y then
			w.Speed = PEOPLE.DuckSpeed -- out from under the rock that has just come down there
		end
		w.X = toward(w.X, x, pace * 2 * dt)
		w.Y = math.max(y, w.Y - w.Speed * dt)
		w.Z = toward(w.Z, w.Lane, PEOPLE.SideSpeed * 2 * dt)
		if w.Y <= y and w.X == x then
			w.Mode, w.Cell, w.Next, w.Share = "Go", cell, cell, 0
			CaveWalk.Errand(w, graph, dice)
		end
		return
	end

	-- They stop to wave and to cheer, but not in the middle of a jump
	local midair = w.Next ~= w.Cell and (w.Kind == "Hop" or w.Kind == "Jump")
	if (activity == "Wave" or now < w.CheerUntil) and not midair then
		return
	end

	local speed = pace * (if activity == "Panic" then 1 elseif w.Hurry then PEOPLE.HurrySpeed else 1)
	if w.Mode == "Go" then
		local left = speed * dt
		for _ = 1, 6 do
			if w.Next == w.Cell then
				local next = CavePaths.Toward(graph, w.Cell, w.Goal)
				if next == nil then
					if w.Goal ~= w.Cell or activity == "Panic" then
						stroll(w, graph, dice) -- there is no way there, or no time to stop
					else
						w.SpotX, w.SpotY, w.SpotZ, w.SpotSide = w.PlanX, w.PlanY, w.PlanZ, w.PlanSide
						w.SpotId, w.Doing = w.PlanId, w.Act
						w.Mode, w.Off = "Enter", 0
					end
					break
				end
				w.Next, w.Share = next :: number, 0
				w.Kind = CavePaths.Kind(shape, w.Cell, w.Next)
			end
			local long = shape.Cell.X
			if w.Kind == "Climb" then
				long = shape.Cell.Y / PEOPLE.ClimbSpeed
			elseif w.Kind == "Jump" then
				long *= 1.2 -- two cells, at a run
			elseif w.Kind == "Hop" then
				long *= 1.3
			end
			local rest = (1 - w.Share) * long
			if rest > left then
				w.Share += left / long
				break
			end
			left -= rest
			w.Cell, w.Share = w.Next, 0
		end
	elseif w.Mode == "Enter" or w.Mode == "Leave" then
		local x, y = CavePaths.Floor(shape, w.Cell)
		local far = math.max(0.03, math.abs(w.SpotX - x) + math.abs(w.SpotY - y) + math.abs(w.SpotZ - w.Lane) * 0.7)
		local by = speed * dt / far
		w.Off = math.clamp(w.Off + (if w.Mode == "Enter" then by else -by), 0, 1)
		if w.Mode == "Enter" and w.Off >= 1 then
			local stay = STAY[w.Doing]
			w.Mode, w.Until, w.Hurry = "Stay", now + dice:NextNumber(stay[1], stay[2]), false
		elseif w.Mode == "Leave" and w.Off <= 0 then
			w.Mode = "Go"
		end
	elseif now >= w.Until and activity ~= "Dance" then
		CaveWalk.Errand(w, graph, dice)
	end
	place(w, graph)
	local z = w.Lane
	if w.Mode ~= "Go" then
		z += (w.SpotZ - z) * w.Off
		w.Z = toward(w.Z, z, math.max(PEOPLE.SideSpeed, speed * 1.5) * dt)
	else
		w.Z = toward(w.Z, if w.Climbing then PEOPLE.ClimbZ else z, PEOPLE.SideSpeed * dt)
	end
end

type Near = { Front: CavePaths.Front, Far: number }

-- When the rock changes ------------------------------------------------------------------------------------------

local function nearestOpen(graph: Graph, x: number, y: number): number
	local best, bestDistance = graph.Heart[1], math.huge
	for cell, foot in graph.Foot do
		if foot > 0 then
			local cx, cy = CavePaths.Floor(graph.Shape, cell)
			local distance = (cx - x) ^ 2 + (cy - y) ^ 2
			if distance < bestDistance then
				best, bestDistance = cell, distance
			end
		end
	end
	return best
end

local function hasVisit(graph: Graph, id: number): boolean
	for _, visit in graph.Visits do
		if visit.Id == id then
			return true
		end
	end
	return false
end

-- Puts somebody right after the cave they were in became `graph`.
function CaveWalk.Adapt(w: Walker, graph: Graph, dice: Dice)
	local shape = graph.Shape
	local links = graph.Links
	if w.Mode == "Escape" then
		if graph.Foot[w.Next] > 0 then
			return
		end
	end
	local cell = CavePaths.CellAt(shape, w.X, w.Y + 0.001)
	if w.Mode == "Escape" or graph.Foot[cell] == 0 then
		-- Rock where they stand: out through the front, and into the nearest hollow
		w.Mode, w.Share, w.Off = "Escape", 0, 0
		w.Next = nearestOpen(graph, w.X, w.Y)
		w.Cell = w.Next
		w.FromX, w.FromY, w.Z = w.X, w.Y, PEOPLE.OutZ
		w.Climbing = false
		return
	elseif w.Mode == "Drop" then
		return
	end

	local ways = links[w.Cell]
	local holds = ways ~= nil and (w.Next == w.Cell or (links[w.Next] ~= nil and table.find(ways, w.Next) ~= nil))
	if holds and w.Mode ~= "Go" then
		-- Doing something next to the path: the ground has to be there
		holds = graph.Foot[w.Cell] == w.Cell
	end
	if not holds then
		w.Mode, w.Speed, w.Off, w.Climbing = "Drop", 0, 0, false
		return
	end

	if w.Off > 0 then
		-- On a bed or a swing that is no more, under a lower ceiling
		local most = graph.Ceiling[cell] * shape.Cell.Y - HEIGHT
		w.SpotY, w.Y = math.min(w.SpotY, most), math.min(w.Y, most)
	end
	local pointless = links[w.Goal] == nil
		or graph.Part[w.Goal] ~= graph.Part[w.Cell]
		or (w.PlanId > 0 and not hasVisit(graph, w.PlanId))
		or (w.Act == "Pick" and graph.Foot[w.Goal + w.PlanSide] > 0)
		-- Somebody built a house where they stood
		or (w.Mode == "Stay" and w.SpotZ > w.Lane + 0.12 and w.SpotId == 0 and not graph.Free[w.Cell])
	if pointless then
		CaveWalk.Errand(w, graph, dice)
	end
end

-- The player dug (or filled) `cells`: people near by turn round and cheer, and the nearest run there with their picks.
function CaveWalk.Notice(walkers: { Walker }, graph: Graph, cells: { number }, dug: boolean, now: number)
	local shape = graph.Shape
	for _, w in walkers do
		w.Distance = math.huge
		for _, cell in cells do
			local x, y = CavePaths.Floor(shape, cell)
			y += shape.Cell.Y / 2
			local distance = math.sqrt((x - w.X) ^ 2 + (y - w.Y) ^ 2)
			if distance < w.Distance then
				w.Distance = distance
				if now > w.CheerUntil then
					w.CheerX, w.CheerY = x, y
				end
			end
		end
		local asleep = w.Mode == "Stay" and (w.Doing == "Door" or w.Doing == "Sleep")
		if w.Distance < PEOPLE.SeenWithin and now > w.CheerUntil + PEOPLE.CheerAgain and not asleep then
			w.CheerUntil = now + PEOPLE.CheerSeconds * (0.7 + w.Taste * 0.6)
		end
	end
	if not dug or #graph.Fronts == 0 then
		return
	end

	-- How far each rock face is from the change, in cells
	local fronts: { Near } = {}
	for _, front in graph.Fronts do
		local column, row = Cave.At(shape, front.Cell)
		local far = math.huge
		for _, cell in cells do
			local c, r = Cave.At(shape, cell)
			far = math.min(far, math.abs(c - column) + math.abs(r - row))
		end
		if far <= PEOPLE.DigWithin then
			table.insert(fronts, { Front = front, Far = far + front.Cell / 1000 })
		end
	end
	table.sort(fronts, function(a: Near, b: Near): boolean
		return a.Far < b.Far
	end)
	if #fronts == 0 then
		return
	end
	table.sort(walkers, function(a: Walker, b: Walker): boolean
		return a.Distance < b.Distance
	end)
	local digging, sent = 0, 0
	for _, w in walkers do
		if digging >= PEOPLE.Diggers then
			break
		elseif w.Mode == "Drop" or w.Mode == "Escape" or w.Act == "Party" then
			continue
		elseif w.Act == "Pick" and w.Distance < PEOPLE.SeenWithin / 2 then
			digging += 1 -- hard at work here already
			w.Until = math.max(w.Until, now + PEOPLE.PickSeconds)
			continue
		end
		local part = graph.Part[w.Cell]
		for i = 0, math.min(#fronts, 6) - 1 do
			local front = fronts[(sent + i) % math.min(#fronts, 6) + 1].Front
			if graph.Part[front.Cell] == part then
				digging += 1
				sent += 1
				pick(w, graph, front)
				w.Hurry = true
				break
			end
		end
	end
end

-- How much room is over their head, in units; never less than 0.
function CaveWalk.Headroom(w: Walker, graph: Graph): number
	local shape = graph.Shape
	local top = math.huge
	for side = -0.045, 0.045, 0.09 do
		local ceiling = graph.Ceiling[CavePaths.CellAt(shape, w.X + side, w.Y + 0.001)]
		if ceiling > 0 then
			top = math.min(top, ceiling * shape.Cell.Y)
		end
	end
	return if top == math.huge then 0 else math.max(0, top - w.Y - HEIGHT)
end

return table.freeze(CaveWalk)
