--!strict
-- Plans, rows and moves as the player sees them: at once. Each is laid over what the server last said, sent in order
-- inside the remotes' limits, and taken back where the server does not agree, as CityStrokes does it for the land. Here
-- too is the one order in which strokes, buildings, plans and moves are undone and done again.
--
-- A plan is drawn as a pale building site (City/CityRenderer, by way of `Patch`) with an id below zero that no building
-- and no site of CityController can have: -(1e6 + its own id) once the server knows it, -(2e6 + a count) before.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityUiConfig = require(Shared.Config.CityUiConfig)
local Grid = require(Shared.Grid)
local KingdomSim = require(Shared.Sim.KingdomSim)
local KingdomTypes = require(Shared.KingdomTypes)
local UiConfig = require(Shared.Config.UiConfig)

local CityLand = require(script.Parent.CityLand)
local CityRules = require(script.Parent.CityRules)

type State = KingdomTypes.KingdomState
type Building = KingdomTypes.Building
type GridId = KingdomTypes.GridId

export type Spot = { Plot: number, Turn: number }
-- A plan on the screen. `PlanId` is the server's, nil while it has not answered.
export type Seen = { Id: number, PlanId: number?, Kind: string, Grid: GridId, Plot: number, Turn: number }
-- One call of the Plan remote: plots of one kind that face the same way
export type Part = { Kind: string, Grid: GridId, Turn: number, Plots: { number } }
type Where = { Grid: GridId, Plot: number, Turn: number }

-- `Gone`: taken back before the server answered. It is off the screen at once, and taken away the moment it stands.
type Site = { Key: number, Plot: number, Built: boolean, Met: boolean, Gone: boolean? }
type Op = {
	Type: "Plan" | "Unplan" | "Wait" | "Move",
	SentAt: number?,
	Kind: string,
	Grid: GridId,
	Turn: number,
	Now: boolean,
	Sites: { Site },
	Ids: { number },
	Wait: boolean,
	Id: number,
	Plot: number,
}
type Entry = {
	Type: "Stroke" | "Carve" | "Build" | "Plan" | "Unplan" | "Move", -- "Carve": a free stroke in a cavern (CityCarve)
	Grid: GridId,
	Other: GridId?, -- where a moved building came from
	Parts: { Part },
	Now: boolean,
	Id: number,
	From: Where?,
	To: Where?,
}

export type Actions = {
	Send: (name: string, ...any) -> (),
	Patch: (patch: { [string]: any }) -> (), -- StageController.Patch
	Host: () -> Instance?, -- the body the kingdom is drawn on
	Strokes: any, -- CityStrokes
	Carve: any?, -- CityCarve
	-- Takes away a site the player built by hand: (true) done, or it will be the moment the server answers; (false, why)
	-- it can't be; (false) there is none any more; (nil) not yet, ask again
	Unbuild: (kind: string, grid: GridId, plot: number) -> (boolean?, string?),
	Rebuild: (kind: string, grid: GridId, plot: number, turn: number) -> boolean,
	Lost: () -> (), -- the server never answered, and the screen is back at what is true
}

local KNOWN, NEW = 1e6, 2e6
local WAITS = "One moment, that is still on its way."

local CityPlans = {}

function CityPlans.IsPlan(id: number): boolean
	return id <= -KNOWN
end

local function column(id: GridId, cell: number): (number, number)
	return Grid.At(id, cell)
end

local function fake(id: number, kind: string, grid: GridId, plot: number, turn: number): Building
	return {
		Id = id,
		Kind = kind,
		Grid = grid,
		Plot = plot,
		Turn = turn,
		Level = 1,
		Health = 1,
		Progress = 0,
		Work = 0,
	}
end

local function withBuildings(state: State): State
	local copy = table.clone(state)
	copy.Buildings = table.clone(state.Buildings)
	return copy
end

-- The way along the road before a building's door, towards `goal`: each step with how far the road has turned by then,
-- in quarter turns. nil where no road runs along its front, or where the road leads away from it.
local function roadWay(state: State, id: GridId, kind: string, plot: number, turn: number, goal: number): { Spot }?
	local cells = CityLand.CellsOf(state, id)
	local function isRoad(cell: number): boolean
		return string.sub(cells, cell, cell) == "r"
	end
	local pc, pr = column(id, plot)
	local gc, gr = column(id, goal)
	local first: number? = nil
	for _, cell in Grid.Front(id, kind, plot, turn) do
		local c, r = column(id, cell)
		if isRoad(cell) and (c == pc or r == pr) then
			first = cell
		end
	end
	if first == nil then
		return nil
	end
	local along = if turn % 2 == 0 then Vector2.new(1, 0) else Vector2.new(0, 1)
	local way = Vector2.new(gc - pc, gr - pr)
	if math.abs(way:Dot(along)) < math.abs(way.X * along.Y + way.Y * along.X) then
		return nil -- across the road: a straight line
	end
	local heading = along * (if way:Dot(along) < 0 then -1 else 1)
	local fc, fr = column(id, first)
	-- The goal as the road sees it: the spot on the road before it
	local target = Vector2.new(gc + (fc - pc), gr + (fr - pr))
	local steps: { { Cell: number, Quarters: number } } = {}
	local at, facing, quarters = Vector2.new(fc, fr), heading, 0
	local seen = { [first] = true }
	for _ = 1, 80 do
		local best: Vector2?, bestTurn, bestFar = nil, 0, (target - at).Magnitude
		-- Straight on first, then round a corner
		for _, quarter in { 0, 1, -1 } do
			local step = if quarter == 0
				then facing
				elseif quarter == 1 then Vector2.new(facing.Y, -facing.X)
				else Vector2.new(-facing.Y, facing.X)
			local c, r = at.X + step.X, at.Y + step.Y
			if Grid.Within(id, c, r) then
				local cell = Grid.Cell(id, c, r)
				local far = (target - Vector2.new(c, r)).Magnitude
				if isRoad(cell) and not seen[cell] and far < bestFar - 1e-6 then
					best, bestTurn, bestFar = step, quarter, far
				end
			end
		end
		if best == nil then
			break
		end
		at += best
		facing = best
		quarters = (quarters + bestTurn) % 4
		local cell = Grid.Cell(id, at.X, at.Y)
		seen[cell] = true
		table.insert(steps, { Cell = cell, Quarters = quarters })
	end
	if #steps == 0 then
		return nil
	end
	-- From the road back to where a building stands beside it
	local offset = Vector2.new(pc - fc, pr - fr)
	local anchors: { Spot } = {}
	for _, step in steps do
		local aside = offset
		for _ = 1, step.Quarters do
			aside = Vector2.new(aside.Y, -aside.X)
		end
		local c, r = column(id, step.Cell)
		if Grid.Within(id, c + aside.X, r + aside.Y) then
			table.insert(anchors, { Plot = Grid.Cell(id, c + aside.X, r + aside.Y), Turn = (turn + step.Quarters) % 4 })
		end
	end
	return anchors
end

-- A row of one kind from where the first one stands towards the cell `goal`: along the road before their doors, round its
-- corners too, or in a straight line. Wall to wall, leaving out what is in the way; `most` at most. The first one is
-- always in it, and is taken to fit.
function CityPlans.Row(
	state: State,
	id: GridId,
	kind: string,
	plot: number,
	turn: number,
	goal: number,
	most: number
): { Spot }
	local row: { Spot } = { { Plot = plot, Turn = turn } }
	if goal == plot or most <= 1 then
		return row
	end
	local work = withBuildings(state)
	table.insert(work.Buildings, fake(-NEW, kind, id, plot, turn))
	local deck = Grid.Of(id).Kind ~= "Cave"
	local anchors: { Spot }? = if deck then roadWay(state, id, kind, plot, turn, goal) else nil
	if anchors == nil then
		local list: { Spot } = {}
		local pc, pr = column(id, plot)
		local gc, gr = column(id, goal)
		local dc, dr = gc - pc, gr - pr
		if not deck or math.abs(dc) >= math.abs(dr) then
			for step = 1, math.abs(dc) do
				table.insert(list, { Plot = Grid.Cell(id, pc + step * math.sign(dc), pr), Turn = turn })
			end
		else
			for step = 1, math.abs(dr) do
				table.insert(list, { Plot = Grid.Cell(id, pc, pr + step * math.sign(dr)), Turn = turn })
			end
		end
		anchors = list
	end
	for _, anchor in anchors or {} do
		if #row >= most then
			break
		end
		if Grid.Fits(work, id, kind, anchor.Plot, anchor.Turn) then
			table.insert(row, anchor)
			table.insert(work.Buildings, fake(-NEW - #row, kind, id, anchor.Plot, anchor.Turn))
		end
	end
	return row
end

-- A row as the Plan remote takes it: one part for each run of plots that face the same way.
function CityPlans.Parts(kind: string, grid: GridId, row: { Spot }): { Part }
	local parts: { Part } = {}
	for _, spot in row do
		local last = parts[#parts]
		if last == nil or last.Turn ~= spot.Turn then
			local part: Part = { Kind = kind, Grid = grid, Turn = spot.Turn, Plots = {} }
			last = part
			table.insert(parts, part)
		end
		table.insert(last.Plots, spot.Plot)
	end
	return parts
end

function CityPlans.new(actions: Actions)
	local plans = {}
	local ops: { Op } = {}
	local nextKey = 0
	local calls: { [string]: { number } } = {} -- times of the last calls of each remote
	local truth: State? = nil -- as the server last said
	local drawn: { [number]: string } = {} -- what the picture was told, by id
	local drawnOn: Instance? = nil
	local undo: { Entry } = {}
	local redo: { Entry } = {}

	local function op(type: "Plan" | "Unplan" | "Wait" | "Move"): Op
		local new: Op = {
			Type = type,
			Kind = "",
			Grid = "Chest",
			Turn = 0,
			Now = false,
			Sites = {},
			Ids = {},
			Wait = false,
			Id = 0,
			Plot = 0,
		}
		table.insert(ops, new)
		return new
	end

	-- What is on screen ---------------------------------------------------------------------------------

	-- Whether plans are only laid out, with what is on its way.
	function plans.Waits(): boolean
		for index = #ops, 1, -1 do
			if ops[index].Type == "Wait" then
				return ops[index].Wait
			end
		end
		local said = truth
		return said ~= nil and CityRules.Waits(said)
	end

	-- Every plan the player sees, in the order they will be built: the server's without those being cancelled, then those
	-- on their way.
	function plans.List(): { Seen }
		local list: { Seen } = {}
		local gone: { [number]: boolean } = {}
		for _, entry in ops do
			if entry.Type == "Unplan" then
				for _, id in entry.Ids do
					gone[id] = true
				end
			end
		end
		local said = truth
		for _, plan in if said then CityRules.Plans(said) else {} do
			if not gone[plan.Id] then
				table.insert(list, {
					Id = -KNOWN - plan.Id,
					PlanId = plan.Id,
					Kind = plan.Kind,
					Grid = plan.Grid,
					Plot = plan.Plot,
					Turn = plan.Turn,
				})
			end
		end
		for _, entry in ops do
			if entry.Type == "Plan" then
				for _, site in entry.Sites do
					if not site.Met and not site.Built and not site.Gone then
						table.insert(list, {
							Id = site.Key,
							Kind = entry.Kind,
							Grid = entry.Grid,
							Plot = site.Plot,
							Turn = entry.Turn,
						})
					end
				end
			end
		end
		return list
	end

	function plans.Find(id: number): Seen?
		for _, seen in plans.List() do
			if seen.Id == id then
				return seen
			end
		end
		return nil
	end

	-- The plan that covers a cell.
	function plans.At(grid: GridId, cell: number): Seen?
		for _, seen in plans.List() do
			if seen.Grid == grid and table.find(Grid.Footprint(grid, seen.Kind, seen.Plot, seen.Turn), cell) then
				return seen
			end
		end
		return nil
	end

	-- Lays everything on its way over a copy of the state whose buildings and goods are its own: plans as sites that have
	-- not begun, what a row builds at once paid for, moved buildings where they go.
	function plans.Foresee(copy: State)
		CityRules.AsSites(copy)
		for _, seen in plans.List() do
			table.insert(copy.Buildings, fake(seen.Id, seen.Kind, seen.Grid, seen.Plot, seen.Turn))
		end
		for _, entry in ops do
			if entry.Type == "Plan" then
				for _, site in entry.Sites do
					if site.Built and not site.Met and not site.Gone then
						local cost, coins = KingdomSim.CostOf(copy, entry.Kind)
						for good, amount in cost do
							copy.Goods[good] = (copy.Goods[good] or 0) - amount
						end
						copy.Coins -= coins
						table.insert(copy.Buildings, fake(site.Key, entry.Kind, entry.Grid, site.Plot, entry.Turn))
					end
				end
			elseif entry.Type == "Move" then
				for index, building in copy.Buildings do
					if building.Id == entry.Id then
						local moved = table.clone(building)
						moved.Grid, moved.Plot, moved.Turn = entry.Grid, entry.Plot, entry.Turn
						copy.Buildings[index] = moved
					end
				end
			end
		end
	end

	-- Tells the picture what changed: plans come and go as pale sites, moved buildings stand where they will.
	function plans.Show()
		local host = actions.Host()
		if host ~= drawnOn then
			drawnOn = host
			table.clear(drawn)
		end
		local wanted: { [number]: Building } = {}
		for _, seen in plans.List() do
			local site = fake(seen.Id, seen.Kind, seen.Grid, seen.Plot, seen.Turn)
			site.Progress = CityUiConfig.PlanProgress
			wanted[seen.Id] = site
		end
		local real: { [number]: Building } = {}
		local said = truth
		for _, building in if said then said.Buildings else {} do
			real[building.Id] = building
		end
		for _, entry in ops do
			if entry.Type == "Plan" then
				for _, site in entry.Sites do
					if site.Built and not site.Met and not site.Gone then
						local begun = fake(site.Key, entry.Kind, entry.Grid, site.Plot, entry.Turn)
						begun.Progress = CityUiConfig.PlanProgress
						wanted[site.Key] = begun
					end
				end
			elseif entry.Type == "Move" and real[entry.Id] then
				local moved = table.clone(real[entry.Id])
				moved.Grid, moved.Plot, moved.Turn = entry.Grid, entry.Plot, entry.Turn
				wanted[entry.Id] = moved
			end
		end
		local changed: { Building } = {}
		local removed: { number } = {}
		for id, building in wanted do
			local sign = `{building.Kind} {building.Grid} {building.Plot} {building.Turn}`
			if drawn[id] ~= sign then
				drawn[id] = sign
				table.insert(changed, building)
			end
		end
		for id in drawn do
			if wanted[id] == nil then
				drawn[id] = nil
				if id > 0 then
					-- A move that is over: where the server has it
					if real[id] then
						table.insert(changed, real[id])
					end
				else
					table.insert(removed, id)
				end
			end
		end
		if #changed > 0 or #removed > 0 then
			actions.Patch({
				Buildings = if #changed > 0 then changed else nil,
				Removed = if #removed > 0 then removed else nil,
			})
		end
	end

	-- The server ------------------------------------------------------------------------------------------

	local function stands(state: State, kind: string, grid: GridId, plot: number): boolean
		for _, plan in CityRules.Plans(state) do
			if plan.Kind == kind and plan.Grid == grid and plan.Plot == plot then
				return true
			end
		end
		for _, building in state.Buildings do
			if building.Kind == kind and building.Grid == grid and building.Plot == plot then
				return true
			end
		end
		return false
	end

	-- What was taken back while it was on its way stands now: away with it. Returns the plans to cancel.
	local function settle(entry: Op, site: Site, state: State, ids: { number })
		for _, plan in CityRules.Plans(state) do
			if plan.Kind == entry.Kind and plan.Grid == entry.Grid and plan.Plot == site.Plot then
				table.insert(ids, plan.Id)
				return
			end
		end
		actions.Unbuild(entry.Kind, entry.Grid, site.Plot)
	end

	local function answered(entry: Op, state: State): boolean
		if entry.Type == "Plan" then
			local all = true
			local ids: { number } = {}
			for _, site in entry.Sites do
				if not site.Met and stands(state, entry.Kind, entry.Grid, site.Plot) then
					site.Met = true
					if site.Gone then
						settle(entry, site, state, ids)
					end
				end
				all = all and site.Met
			end
			if #ids > 0 then
				op("Unplan").Ids = ids
			end
			return all
		elseif entry.Type == "Unplan" then
			for _, plan in CityRules.Plans(state) do
				if table.find(entry.Ids, plan.Id) then
					return false
				end
			end
			return true
		elseif entry.Type == "Wait" then
			return CityRules.Waits(state) == entry.Wait
		end
		for _, building in state.Buildings do
			if building.Id == entry.Id then
				return building.Grid == entry.Grid and building.Plot == entry.Plot and building.Turn == entry.Turn
			end
		end
		return true -- it is gone
	end

	-- A new state from the server, whole or with `patch`. What it has by now is no longer on its way.
	function plans.Meet(state: State, patch: { [string]: any }?)
		truth = state
		for index = #ops, 1, -1 do
			-- Only what was sent can have been answered: an older state may look like the answer
			if ops[index].SentAt and answered(ops[index], state) then
				table.remove(ops, index)
			end
		end
		if patch == nil then
			table.clear(drawn) -- the picture began anew with what the server said
		else
			for _, building in patch.Buildings or {} do
				drawn[building.Id] = nil -- the picture has it where the server had it
			end
		end
		plans.Show()
	end

	function plans.OldestSent(): number?
		for _, entry in ops do
			if entry.SentAt then
				return entry.SentAt
			end
		end
		return nil
	end

	-- The server said no to the oldest one.
	function plans.Refused()
		for index, entry in ops do
			if entry.SentAt then
				table.remove(ops, index)
				break
			end
		end
		plans.Show()
	end

	function plans.Busy(): boolean
		return #ops > 0
	end

	local function free(name: string, time: number): boolean
		local most, window = CityRules.Limit(name)
		local list = calls[name] or {}
		calls[name] = list
		while list[1] and time - list[1] > window + 0.2 do
			table.remove(list, 1)
		end
		return #list < most - 1
	end

	-- Sends what waits, in order; `busy` while strokes are still on their way that it may need. Returns true when
	-- something was lost because the server never answered.
	function plans.Step(time: number, busy: boolean)
		for index, entry in ops do
			if entry.SentAt then
				if time - entry.SentAt > UiConfig.PendingSeconds then
					table.remove(ops, index)
					plans.Show()
					actions.Lost()
					return
				end
				continue
			end
			local name = if entry.Type == "Wait" then "PlansWait" else entry.Type
			if busy or not free(name, time) then
				return
			end
			entry.SentAt = time
			table.insert(calls[name], time)
			if entry.Type == "Plan" then
				local plots: { number } = {}
				for _, site in entry.Sites do
					table.insert(plots, site.Plot)
				end
				actions.Send("Plan", entry.Kind, entry.Grid, plots, entry.Turn, entry.Now)
			elseif entry.Type == "Unplan" then
				actions.Send("Unplan", entry.Ids)
			elseif entry.Type == "Wait" then
				actions.Send("PlansWait", entry.Wait)
			else
				actions.Send("Move", entry.Id, entry.Grid, entry.Plot, entry.Turn)
			end
		end
	end

	-- Doing -----------------------------------------------------------------------------------------------

	-- One part, as the rules will take it: each plot built if `now` and it can be paid at this moment, else planned.
	-- `state` is the kingdom with everything on its way. Returns the plots taken, how many of them are built, and why the
	-- first one that was not taken could not be.
	-- A site that was taken back while the server had not answered, to do it again after all
	local function revive(kind: string, grid: GridId, plot: number): Site?
		for _, entry in ops do
			if entry.Type == "Plan" and entry.Kind == kind and entry.Grid == grid then
				for _, site in entry.Sites do
					if site.Plot == plot and site.Gone and not site.Met then
						site.Gone = nil
						return site
					end
				end
			end
		end
		return nil
	end

	local function lay(state: State, part: Part, now: boolean): ({ number }, number, string?)
		local work = withBuildings(state)
		work.Goods = table.clone(state.Goods)
		local room = CityRules.MostPlans - #plans.List()
		local sites: { Site } = {}
		local taken: { number } = {}
		local built, reason = 0, nil :: string?
		for _, plot in part.Plots do
			local back = revive(part.Kind, part.Grid, plot)
			if back then
				-- Taken back a moment ago and still on its way: it simply stays
				table.insert(taken, plot)
				built += if back.Built then 1 else 0
				room -= if back.Built then 0 else 1
				table.insert(work.Buildings, fake(back.Key, part.Kind, part.Grid, plot, part.Turn))
				continue
			end
			local ok, why = CityRules.CanPlan(work, part.Kind, part.Grid, plot, part.Turn)
			if not ok then
				reason = reason or why or "That doesn't fit there."
				continue
			end
			local pays = now and (KingdomSim.CanAfford(work, part.Kind))
			if not pays and room <= 0 then
				reason = reason or `That is plenty of plans! {CityRules.MostPlans} at once.`
				continue
			end
			nextKey += 1
			table.insert(sites, { Key = -NEW - nextKey, Plot = plot, Built = pays, Met = false })
			table.insert(taken, plot)
			if pays then
				built += 1
				local cost, coins = KingdomSim.CostOf(work, part.Kind)
				for good, amount in cost do
					work.Goods[good] = (work.Goods[good] or 0) - amount
				end
				work.Coins -= coins
			else
				room -= 1
			end
			table.insert(work.Buildings, fake(-NEW - nextKey, part.Kind, part.Grid, plot, part.Turn))
		end
		if #sites > 0 then
			local new = op("Plan")
			new.Kind, new.Grid, new.Turn, new.Now, new.Sites = part.Kind, part.Grid, part.Turn, now, sites
		end
		return taken, built, reason
	end

	local function keep(entry: Entry)
		table.clear(redo)
		table.insert(undo, entry)
		if #undo > CityUiConfig.UndoStrokes * 2 then
			table.remove(undo, 1)
		end
	end

	local function entryOf(type: "Stroke" | "Carve" | "Build" | "Plan" | "Unplan" | "Move", grid: GridId): Entry
		return { Type = type, Grid = grid, Parts = {}, Now = false, Id = 0 }
	end

	local function layAll(state: State, parts: { Part }, now: boolean): ({ Part }, number, number, string?)
		local done: { Part } = {}
		local built, planned, reason = 0, 0, nil :: string?
		for _, part in parts do
			local taken, paid, why = lay(state, part, now)
			built += paid
			planned += #taken - paid
			reason = reason or why
			if #taken > 0 then
				table.insert(done, { Kind = part.Kind, Grid = part.Grid, Turn = part.Turn, Plots = taken })
				-- The next part sees these
				state = withBuildings(state)
				plans.Foresee(state)
			end
		end
		return done, built, planned, reason
	end

	-- Plans a row, or one. Returns how many are built at once, how many are planned, and why some could not be.
	function plans.Lay(state: State, parts: { Part }, now: boolean): (number, number, string?)
		local done, built, planned, reason = layAll(state, parts, now)
		if #done > 0 then
			local entry = entryOf("Plan", done[1].Grid)
			entry.Parts, entry.Now = done, now
			keep(entry)
			plans.Show()
		end
		return built, planned, reason
	end

	local function setWait(wait: boolean)
		if plans.Waits() ~= wait then
			op("Wait").Wait = wait
		end
	end
	plans.SetWait = setWait

	-- Cancels plans by the ids the screen knows them by. One the server has not heard of is simply not sent.
	-- With `owing`, one that is on its way is taken off the screen and cancelled the moment the server knows it.
	local function cancel(ids: { number }, owing: boolean?): ({ Part }, boolean)
		local parts: { Part } = {}
		local known: { number } = {}
		local late = false
		for _, id in ids do
			local seen = plans.Find(id)
			if seen == nil then
				continue
			end
			if seen.PlanId then
				table.insert(known, seen.PlanId)
			else
				local dropped = false
				for index = #ops, 1, -1 do
					local entry = ops[index]
					if entry.Type == "Plan" and entry.SentAt == nil then
						for at, site in entry.Sites do
							if site.Key == id then
								table.remove(entry.Sites, at)
								dropped = true
								break
							end
						end
						if #entry.Sites == 0 then
							table.remove(ops, index)
						end
					end
				end
				if not dropped then
					-- Sent, and the server has not said which plan it is
					local owed = false
					for _, entry in if owing then ops else {} do
						for _, site in if entry.Type == "Plan" then entry.Sites else {} do
							if site.Key == id then
								site.Gone, owed = true, true
							end
						end
					end
					if not owed then
						late = true
						continue
					end
				end
			end
			table.insert(parts, { Kind = seen.Kind, Grid = seen.Grid, Turn = seen.Turn, Plots = { seen.Plot } })
		end
		if #known > 0 then
			op("Unplan").Ids = known
		end
		return parts, late
	end

	-- Returns how many were cancelled; and a word when some are still on their way.
	function plans.Unplan(ids: { number }): (number, string?)
		local parts, late = cancel(ids)
		if #parts > 0 then
			local entry = entryOf("Unplan", parts[1].Grid)
			entry.Parts = parts
			keep(entry)
			if #plans.List() == 0 then
				setWait(false) -- the next thing that can't be paid is built as soon as it can
			end
			plans.Show()
		end
		return #parts, if late then WAITS else nil
	end

	function plans.Clear(): (number, string?)
		local ids: { number } = {}
		for _, seen in plans.List() do
			table.insert(ids, seen.Id)
		end
		return plans.Unplan(ids)
	end

	-- Builds a plan now if it can be paid at this moment: it leaves the list and comes back as a site.
	function plans.BuildNow(state: State, id: number): (boolean, string?)
		local seen = plans.Find(id)
		if seen == nil then
			return false, "That plan is gone."
		end
		-- The plan itself is not in the way of the building
		local work = table.clone(state)
		work.Buildings = {}
		for _, building in state.Buildings do
			if building.Id ~= id then
				table.insert(work.Buildings, building)
			end
		end
		local pays, why = KingdomSim.CanAfford(work, seen.Kind)
		if not pays then
			return false, why
		end
		local parts, late = cancel({ id })
		if #parts == 0 then
			return false, if late then WAITS else "That plan is gone."
		end
		lay(work, parts[1], true)
		plans.Show()
		return true, nil
	end

	local function move(id: number, to: Where)
		for index = #ops, 1, -1 do
			if ops[index].Type == "Move" and ops[index].Id == id and ops[index].SentAt == nil then
				table.remove(ops, index) -- only the last place counts
			end
		end
		local new = op("Move")
		new.Id, new.Grid, new.Plot, new.Turn = id, to.Grid, to.Plot, to.Turn
	end

	-- Moves a building or a site. `state` is the kingdom with everything on its way.
	function plans.Move(state: State, id: number, grid: GridId, plot: number, turn: number): (boolean, string?)
		local from: Where? = nil
		for _, building in state.Buildings do
			if building.Id == id then
				from = { Grid = building.Grid, Plot = building.Plot, Turn = building.Turn }
			end
		end
		if from == nil then
			return false, "It is gone."
		end
		local ok, why = CityRules.CanMove(state, id, grid, plot, turn)
		if not ok then
			return false, why or "It can't go there."
		end
		local to: Where = { Grid = grid, Plot = plot, Turn = turn }
		move(id, to)
		local entry = entryOf("Move", grid)
		entry.Other, entry.Id, entry.From, entry.To = from.Grid, id, from, to
		keep(entry)
		plans.Show()
		return true, nil
	end

	-- One order of undo ------------------------------------------------------------------------------------

	-- CityStrokes kept a stroke; CityController built something by hand.
	function plans.Stroke(grid: GridId)
		keep(entryOf("Stroke", grid))
	end

	function plans.Carved(grid: GridId)
		keep(entryOf("Carve", grid))
	end

	function plans.Built(kind: string, grid: GridId, plot: number, turn: number)
		local entry = entryOf("Build", grid)
		entry.Parts = { { Kind = kind, Grid = grid, Turn = turn, Plots = { plot } } }
		keep(entry)
	end

	local function isHere(entry: Entry, grid: GridId): boolean
		return entry.Grid == grid or entry.Other == grid
	end

	-- The last thing done on a part of the golem, and where it is in the list: every part has its own order, so the key
	-- always takes back what the player did last where they are looking. A stroke CityStrokes no longer keeps says
	-- nothing any more.
	local function last(list: { Entry }, grid: GridId, can: "CanUndo" | "CanRedo"): (Entry?, number)
		for index = #list, 1, -1 do
			local entry = list[index]
			if isHere(entry, grid) then
				local keeper: any = if entry.Type == "Stroke"
					then actions.Strokes
					elseif entry.Type == "Carve" then actions.Carve
					else nil
				if keeper == nil or keeper[can](entry.Grid) then
					return entry, index
				end
				table.remove(list, index)
			end
		end
		return nil, 0
	end

	function plans.CanUndo(grid: GridId): boolean
		return last(undo, grid, "CanUndo") ~= nil
	end

	function plans.CanRedo(grid: GridId): boolean
		return last(redo, grid, "CanRedo") ~= nil
	end

	-- A site that a row builds at once and that is still on its way: (true) it is gone, or will be the moment the server
	-- answers; (nil) there is none.
	local function dropSite(kind: string, grid: GridId, plot: number): boolean?
		for index, entry in ops do
			if entry.Type == "Plan" and entry.Kind == kind and entry.Grid == grid then
				for at, site in entry.Sites do
					if site.Plot == plot and site.Built and not site.Met and not site.Gone then
						if entry.SentAt then
							site.Gone = true
							return true
						end
						table.remove(entry.Sites, at)
						if #entry.Sites == 0 then
							table.remove(ops, index)
						end
						return true
					end
				end
			end
		end
		return nil
	end

	-- Takes away what a part put there: plans are cancelled, sites that have not been finished are removed; what is
	-- still on its way goes the moment the server answers. Returns how many, why the first of the others could not be,
	-- and whether anything of it was still there at all.
	local function takeBack(parts: { Part }): (number, string?, boolean)
		local count = 0
		local reasons: { string } = {}
		local ids: { number } = {}
		for _, part in parts do
			for _, plot in part.Plots do
				local found = false
				for _, seen in plans.List() do
					if seen.Kind == part.Kind and seen.Grid == part.Grid and seen.Plot == plot then
						table.insert(ids, seen.Id)
						found = true
					end
				end
				if not found then
					local ok, why = dropSite(part.Kind, part.Grid, plot), nil :: string?
					if ok == nil then
						ok, why = actions.Unbuild(part.Kind, part.Grid, plot)
						why = if ok == nil then WAITS else why
					end
					if ok then
						count += 1
					elseif why then
						table.insert(reasons, why)
					end
				end
			end
		end
		local cancelled, late = cancel(ids, true)
		count += #cancelled
		if count > 0 and #plans.List() == 0 then
			setWait(false)
		end
		if late then
			table.insert(reasons, WAITS)
		end
		return count, reasons[1], count > 0 or #reasons > 0
	end

	-- Takes back the last thing done here, and only that: never an older thing in its place while the last one stands.
	-- Returns whether anything changed, and a word for the player when not all of it could be.
	function plans.Undo(grid: GridId, state: State): (boolean, string?)
		local entry, index = last(undo, grid, "CanUndo")
		if entry == nil then
			return false, "Nothing to undo."
		end
		table.remove(undo, index)
		local done, reason = false, nil :: string?
		if entry.Type == "Stroke" then
			local count, why = actions.Strokes.Undo(entry.Grid, state)
			done = count > 0
			reason = if done then why else why or "Nothing is left of that."
		elseif entry.Type == "Carve" then
			done = (actions.Carve :: any).Undo(entry.Grid)
		elseif entry.Type == "Build" or entry.Type == "Plan" then
			local count, why, there = takeBack(entry.Parts)
			if not there then
				-- The server never took it, or the player removed it since: what was done before it is the last thing
				plans.Show()
				return plans.Undo(grid, state)
			elseif count == 0 then
				-- It still stands, finished or on its way, so it is still the last thing done: the key stays with it and never
				-- takes the rock back from around it
				table.insert(undo, index, entry)
			end
			done, reason = count > 0, why
		elseif entry.Type == "Unplan" then
			local parts, built, planned = layAll(state, entry.Parts, false)
			entry.Parts = parts
			done = built + planned > 0
			reason = if done then nil else "There is no room for it any more."
		elseif entry.From then
			local from = entry.From
			local ok, why = CityRules.CanMove(state, entry.Id, from.Grid, from.Plot, from.Turn)
			if ok then
				move(entry.Id, from)
			end
			done, reason = ok, why
		end
		if done then
			table.insert(redo, entry)
		end
		plans.Show()
		return done, reason
	end

	function plans.Redo(grid: GridId, state: State): (boolean, string?)
		local entry, index = last(redo, grid, "CanRedo")
		if entry == nil then
			return false, "Nothing to do again."
		end
		table.remove(redo, index)
		local done, reason = false, nil :: string?
		if entry.Type == "Stroke" then
			done = actions.Strokes.Redo(entry.Grid, state) > 0
			reason = if done then nil else "That can't be done again."
		elseif entry.Type == "Carve" then
			done = (actions.Carve :: any).Redo(entry.Grid, state)
			reason = if done then nil else "That can't be done again."
		elseif entry.Type == "Build" then
			local part = entry.Parts[1]
			done = actions.Rebuild(part.Kind, part.Grid, part.Plots[1], part.Turn)
			reason = if done then nil else "That doesn't fit there any more."
		elseif entry.Type == "Plan" then
			local parts, built, planned, why = layAll(state, entry.Parts, entry.Now)
			entry.Parts = parts
			done, reason = built + planned > 0, why
		elseif entry.Type == "Unplan" then
			local count, why = takeBack(entry.Parts)
			done, reason = count > 0, why
		elseif entry.To then
			local to = entry.To
			local ok, why = CityRules.CanMove(state, entry.Id, to.Grid, to.Plot, to.Turn)
			if ok then
				move(entry.Id, to)
			end
			done, reason = ok, why
		end
		if done then
			table.insert(undo, entry)
		end
		plans.Show()
		return done, reason
	end

	return plans
end

return CityPlans
