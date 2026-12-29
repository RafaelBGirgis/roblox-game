--!strict
-- Digging takes time (KINGDOM.md, "Second round"). A stroke only marks rock; the people dig the marked cells that touch a
-- cave, oldest first, whatever else the player does, and also while the player is away.
--
-- In a cavern they dig nook by nook, four to a cell, and raise ceilings (CARVING.md): Kingdom/Carving keeps those marks. What
-- is said here of cells there holds for all four nooks of them. The same people lay the floors of the storeys, before they
-- dig on (STOREYS.md): Kingdom/Storeys keeps those marks.
local Carve = require(script.Parent.Parent.Parent.Carve)
local CarveConfig = require(script.Parent.Parent.Parent.Config.CarveConfig)
local Carving = require(script.Parent.Carving)
local Core = require(script.Parent.Core)
local Grid = require(script.Parent.Parent.Parent.Grid)
local GridConfig = require(script.Parent.Parent.Parent.Config.GridConfig)
local Inner = require(script.Parent.Parent.Parent.Inner)
local KingdomTypes = require(script.Parent.Parent.Parent.KingdomTypes)
local PowerConfig = require(script.Parent.Parent.Parent.Config.PowerConfig)
local RuneConfig = require(script.Parent.Parent.Parent.Config.RuneConfig)
local Storeys = require(script.Parent.Storeys)
local StoreyConfig = require(script.Parent.Parent.Parent.Config.StoreyConfig)
local SecretConfig = require(script.Parent.Parent.Parent.Config.SecretConfig)
local TownConfig = require(script.Parent.Parent.Parent.Config.TownConfig)

type KingdomState = KingdomTypes.KingdomState
type KingdomEvent = KingdomTypes.KingdomEvent
type GridId = KingdomTypes.GridId

local KINGDOM = TownConfig.Kingdom
local DIG = KINGDOM.Digging

local Digging = {}

local caves: { GridId } = {}
for _, id in Grid.Ids do
	local kind = GridConfig.Grids[id].Kind
	if kind == "Cave" or kind == "Cavern" then -- (CAVERNS.md)
		table.insert(caves, id)
	end
end

local heart = GridConfig.Heart
local heartColumn, heartRow = (heart.Left + heart.Right) / 2, (heart.Bottom + heart.Top) / 2

-- How much longer a cell takes than one of plain rock beside the heart: the way there is long, and rock differs (INNER.md)
local function toil(townId: number, grid: GridId, cell: number): number
	local rock = Inner.Toil(townId, grid, cell)
	if GridConfig.Caverns then
		rock *= DIG.Cavern
	end
	if grid ~= heart.Grid then
		return DIG.Limb * rock
	end
	local column, row = Grid.At(grid, cell)
	local away = math.sqrt((column - heartColumn) ^ 2 + (row - heartRow) ^ 2)
	return (1 + (DIG.Limb - 1) * math.min(1, away / DIG.FarCells)) * rock
end

-- Cells a second, as things are now, at this cell. The quick start of a new town is for its first rooms, not for ceilings.
local function rateAt(state: KingdomState, grid: GridId, cell: number, raise: boolean?): number
	local floor = Grid.Shape(grid).Storey
	if not raise and not floor and state.Totals.Dug < DIG.QuickCells then
		return DIG.QuickRate
	end
	local free = 0
	for _, workers in state.Workers :: { [any]: { Free: number } } do
		free += workers.Free
	end
	local tools = Core.Unit(state.Goods.Tools / DIG.ToolsForAll)
	local rate = (DIG.Base + DIG.PerRoot * math.sqrt(math.max(0, free)))
		* (1 + DIG.ToolShare * tools)
		* (1 + PowerConfig.Pick.PerLevel * DIG.PickShare * (state.Power.Pick or 0))
		* Inner.DigBoost(state)
	-- The Rune of the Digger, once a deed of Giants' Rest has woken it: read from what is saved, nothing else
	local rune = RuneConfig.Digger
	if rune.Ready and state.Discoveries[rune.Discovery] == true then
		rate *= 1 + rune.Share
	end
	return math.clamp(rate / (if floor then DIG.Cavern else toil(state.TownId, grid, cell)), DIG.Least, DIG.Most)
end

local function round(rate: number): number
	return math.floor(rate * 100 + 0.5) / 100
end

function Digging.Count(state: KingdomState): number
	local count = 0
	for id, cells in state.Marks or {} :: { [GridId]: { number } } do
		count += if Grid.Shape(id).Storey then 0 else #cells -- floor to be laid is nothing to dig
	end
	return count
end

-- A stroke of cells in a cavern marks the nooks of each that are rock.
local function markNooks(state: KingdomState, grid: GridId, cells: { number }): (number, string?)
	local known: { [number]: boolean } = {}
	for _, nook in Carving.Marked(state, grid) do
		known[nook] = true
	end
	local rock = Carving.Rock(state, grid)
	local wanted: { number } = {}
	local reason: string? = nil
	for _, cell in cells do
		if not Grid.IsCell(grid, cell) then
			continue
		end
		local allowed, problem = Grid.CanMark(state, grid, cell)
		if not allowed then
			reason = reason or problem
			continue
		end
		for _, nook in { Carve.NooksOf(grid, cell) } do
			if not known[nook] and Carve.LevelAt(rock, nook) == 0 then
				known[nook] = true
				table.insert(wanted, nook)
			end
		end
	end
	local new, full = Carving.Mark(state, grid, wanted)
	local count = #Carve.CellsOf(grid, new)
	if count > 0 then
		local painted = Core.Memory(state).Painted
		painted.Mark = (painted.Mark or 0) + count
	end
	return count, full or (if count == 0 then reason else nil)
end

-- Marks cells to be dug. Returns how many are new, and why not all of them, if there is something to say.
function Digging.Mark(state: KingdomState, grid: GridId, cells: { number }): (number, string?)
	if Carve.Is(grid) then
		return markNooks(state, grid, cells)
	end
	local marks: { [GridId]: { number } } = state.Marks or {}
	local list = marks[grid] or {}
	local known: { [number]: boolean } = {}
	for _, cell in list do
		known[cell] = true
	end
	local room = DIG.MostMarks - Digging.Count(state)
	local count, reason = 0, nil :: string?
	local full = false
	for _, cell in cells do
		if known[cell] or not Grid.IsCell(grid, cell) then
			continue
		end
		local allowed, problem = Grid.CanMark(state, grid, cell)
		if not allowed then
			reason = reason or problem
		elseif count >= room then
			full = true
			break
		else
			known[cell] = true
			count += 1
			if count == 1 then
				state.Marks = marks
				marks[grid] = list
			end
			table.insert(list, cell)
		end
	end
	if count > 0 then
		local painted = Core.Memory(state).Painted
		painted.Mark = (painted.Mark or 0) + count
	end
	if full then
		return count, `That's plenty to dig! We'll do these {DIG.MostMarks} first.`
	end
	return count, if count == 0 then reason else nil
end

local function forget(state: KingdomState, grid: GridId, gone: { [number]: boolean }): number
	local marks = state.Marks
	local list = if marks then marks[grid] else nil
	if marks == nil or list == nil then
		return 0
	end
	local kept: { number } = {}
	for _, cell in list do
		if not gone[cell] then
			table.insert(kept, cell)
		end
	end
	marks[grid] = if #kept > 0 then kept else nil
	if next(marks) == nil then
		state.Marks = nil
	end
	return #list - #kept
end

-- Takes marks away. Returns how many there were.
function Digging.Unmark(state: KingdomState, grid: GridId, cells: { number }): number
	if Carve.Is(grid) then
		local nooks: { number } = {}
		for _, cell in cells do
			if Grid.IsCell(grid, cell) then
				for _, nook in { Carve.NooksOf(grid, cell) } do
					table.insert(nooks, nook)
				end
			end
		end
		local dig = Carving.Unmark(state, grid, nooks, false)
		return #Carve.CellsOf(grid, dig)
	end
	local gone: { [number]: boolean } = {}
	for _, cell in cells do
		gone[cell] = true
	end
	local count = forget(state, grid, gone)
	local at = state.Digging
	if at and at.Grid == grid and gone[at.Cell] then
		state.Digging = nil
	end
	return count
end

-- What the rock of a cell gives, and the hidden place it belongs to (INNER.md). Returns the cells of rock that open with it.
-- `glimpse`: only a part of the cell is open.
local function reveal(
	state: KingdomState,
	grid: GridId,
	cell: number,
	events: { KingdomEvent },
	glimpse: boolean?
): { number }?
	local find = Inner.Unearth(state, grid, cell, glimpse)
	local spot = find.Spot
	for good, amount in find.Goods do
		if spot then
			-- More than the stores hold, if need be: it never comes back
			state.Goods[good] += amount
		else
			Core.Give(state, good, amount)
		end
	end
	if spot == nil then
		return nil
	end
	state.Coins += find.Coins
	state.Mood = Core.Unit(state.Mood + find.Mood)
	Core.Legend(state, spot.Text)
	table.insert(
		events,
		{ Kind = "Found", Grid = grid, Amount = cell, Cells = spot.Cells, Id = spot.Id, Text = spot.Text }
	)
	return find.Opens
end

-- What was buried in a cell, if it has not been found yet. Returns the cells of rock that open with it: an old chamber.
local function unearth(state: KingdomState, grid: GridId, cell: number, events: { KingdomEvent }): { number }?
	local land = state.Land[grid]
	if string.sub(land.Found, cell, cell) == "1" then
		return nil
	end
	land.Found = Grid.Set(land.Found, cell, "1")
	local opens = reveal(state, grid, cell, events)
	local id = Grid.Secret(state.TownId, grid, cell)
	if id == nil then
		return opens
	end
	local secret = SecretConfig[id]
	for good, amount in secret.Gives do
		-- More than the stores hold, if need be: it never comes back
		local now = if good == "Ore" then "Ore" else Core.OldGoods[good]
		state.Goods[now] += amount
	end
	if id == "Crystal" then
		state.Goods.Gems += 1
	end
	state.Mood = Core.Unit(state.Mood + (secret.Mood or 0))
	local text = secret.Texts[cell % #secret.Texts + 1]
	-- The event carries the text, so no "Legend" event repeats it.
	local told = Core.Memory(state).Told
	if secret.Legend == "Always" or (secret.Legend == "First" and not told["Secret" .. id]) then
		told["Secret" .. id] = true
		Core.Legend(state, text)
	end
	table.insert(events, { Kind = "Secret", Grid = grid, Amount = cell, Id = id, Text = text })
	return opens
end

-- What follows from open nooks: hidden places are found with the first nook of any of their cells, what lies in a cell
-- when it is open whole.
local function finishNooks(
	state: KingdomState,
	grid: GridId,
	nooks: { number },
	before: string,
	events: { KingdomEvent }
)
	if #nooks == 0 then
		return
	end
	local land = state.Land[grid]
	local memory = Core.Memory(state)
	Core.TellOnce(state, events, "Dig", "Our first dig! You giggled, and we all held on.")
	-- An old chamber is hollow: all of it is open as soon as somebody breaks through
	local chambers: { { number } } = {}
	local found: { KingdomEvent } = {}
	local touched = Carve.CellsOf(grid, nooks)
	for _, cell in touched do
		local spot = Inner.SpotAt(state.TownId, grid, cell)
		if spot and not Inner.IsFound(state, spot) and reveal(state, grid, cell, found, true) then
			table.insert(chambers, spot.Cells)
		end
	end
	for _, cells in chambers do
		local also = Carving.Open(state, grid, cells, CarveConfig.Chamber)
		table.move(also, 1, #also, #nooks + 1, nooks)
		table.move(cells, 1, #cells, #touched + 1, touched)
	end
	table.insert(events, { Kind = "Carved", Grid = grid, Nooks = nooks, Id = "Dig" })
	local whole: { number }, seen: { [number]: boolean } = {}, {}
	for _, cell in touched do
		if not seen[cell] and not Grid.IsDug(before, cell) and Grid.IsDug(land.Cells, cell) then
			seen[cell] = true
			table.insert(whole, cell)
		end
	end
	if #whole > 0 then
		memory.Painted.Dig = (memory.Painted.Dig or 0) + #whole
		state.Totals.Dug += #whole
		table.insert(events, { Kind = "Painted", Grid = grid, Cells = whole, Id = "Dig" })
	end
	table.move(found, 1, #found, #events + 1, events)
	for _, cell in whole do
		unearth(state, grid, cell, events)
	end
	-- A spring that has been found fills its cells with water as they open
	local wet = land.Cells
	for _, cell in whole do
		if string.sub(wet, cell, cell) == "." and Grid.IsFed(state, grid, cell) then
			wet = Grid.Set(wet, cell, "w")
		end
	end
	land.Cells = wet
end

-- They lay floors, and dig and raise in the caverns, for this much work, in cells. Returns how much they used, and where they
-- go on: in a cavern at a nook, on a storey at a cell.
local function workNooks(
	state: KingdomState,
	work: number,
	order: { GridId },
	events: { KingdomEvent }
): (number, GridId?, number?, boolean)
	local spent, storey, cell = Storeys.Work(state, work, events)
	if storey then
		return spent, storey, cell, false
	end
	for _, id in order do
		local dig, raise = Carving.Marked(state, id), Carving.Raised(state, id)
		if #dig == 0 and #raise == 0 then
			continue
		end
		local before = state.Land[id].Cells
		local done = Carving.Work(state, id, dig, raise, work - spent)
		spent += done.Spent
		if #done.Raised > 0 then
			table.insert(events, { Kind = "Carved", Grid = id, Nooks = done.Raised, Id = "Raise" })
		end
		finishNooks(state, id, done.Dug, before, events)
		local following = done.Next
		if following then
			-- The chamber they broke into may have opened it
			local rock = Carving.Rock(state, id)
			if done.Raise or Carve.LevelAt(rock, following) == 0 then
				return spent, id, following, done.Raise
			end
			return spent, id, nil, false
		end
	end
	return spent, nil, nil, false
end

-- Opens up to `most` of the cells that can be dug now, the first ones first; one that can't yet may touch a cave once the
-- others are gone. Returns the open ones and the next one that can be dug, if it stopped at `most`.
local function open(state: KingdomState, grid: GridId, cells: { number }, most: number): ({ number }, number?)
	local land = state.Land[grid]
	local dug: { number } = {}
	local left = cells
	local before = -1
	while #left > 0 and #dug > before do
		before = #dug
		local waiting: { number } = {}
		for _, cell in left do
			if not Grid.CanPaint(state, grid, cell, "Dig") then
				table.insert(waiting, cell)
			elseif #dug >= most then
				return dug, cell
			else
				land.Cells = Grid.Set(land.Cells, cell, Grid.Leaves("Dig", grid))
				table.insert(dug, cell)
			end
		end
		left = waiting
	end
	return dug, nil
end

-- What follows from open cells: finds, what is told, and no marks where there is no rock.
local function finish(state: KingdomState, grid: GridId, dug: { number }, events: { KingdomEvent })
	if #dug == 0 then
		return
	end
	local gone: { [number]: boolean } = {}
	for _, cell in dug do
		gone[cell] = true
	end
	forget(state, grid, gone)
	local memory = Core.Memory(state)
	memory.Painted.Dig = (memory.Painted.Dig or 0) + #dug
	state.Totals.Dug += #dug
	table.insert(events, { Kind = "Painted", Grid = grid, Cells = dug, Id = "Dig" })
	Core.TellOnce(state, events, "Dig", "Our first dig! You giggled, and we all held on.")
	local also: { number } = {}
	for _, cell in dug do
		for _, other in unearth(state, grid, cell, events) or {} :: { number } do
			table.insert(also, other)
		end
	end
	-- An old chamber is hollow: all of it is open as soon as somebody breaks through. Rock that holds a building up stays,
	-- and so does rock right under what is marked or was dug just now: a room planned there keeps its ground.
	local opened: { number } = {}
	if #also > 0 then
		local columns, count = GridConfig.Grids[grid].Columns, Grid.Count(grid)
		local marked: { [number]: boolean } = {}
		for _, cell in (if state.Marks then state.Marks[grid] else nil) or {} :: { number } do
			marked[cell] = true
		end
		for _, cell in dug do
			marked[cell] = true
		end
		-- A planned building keeps its room, and the rock under its lowest row
		for _, plan in state.Plans or {} :: { KingdomTypes.Plan } do
			if plan.Grid == grid then
				for _, cell in Grid.Footprint(grid, plan.Kind, plan.Plot, plan.Turn) do
					marked[cell] = true
					marked[cell + columns] = true
				end
			end
		end
		local free: { number } = {}
		for _, cell in also do
			local above = cell + columns
			if above > count or not marked[above] then
				table.insert(free, cell)
			end
		end
		-- A cavern's chamber is a floor: nothing stands on the rock that goes, so all of it opens
		opened = open(state, grid, if Grid.Shape(grid).Cavern then also else free, math.huge)
	end
	if #opened > 0 then
		local fallen: { [number]: boolean } = {}
		for _, cell in opened do
			fallen[cell] = true
		end
		forget(state, grid, fallen)
		state.Totals.Dug += #opened
		table.insert(events, { Kind = "Painted", Grid = grid, Cells = opened, Id = "Dig" })
		for _, cell in opened do
			unearth(state, grid, cell, events)
		end
	end
	-- In a cavern a spring that has been found fills its cells with water as they open
	if Grid.Shape(grid).Cavern then
		local land = state.Land[grid]
		for _, cells in { dug, opened } do
			for _, cell in cells do
				if Grid.IsFed(state, grid, cell) and string.sub(land.Cells, cell, cell) == "." then
					land.Cells = Grid.Set(land.Cells, cell, "w")
				end
			end
		end
	end
end

-- Where they dig: they finish the cave they are in before they walk to another. Digs up to `most` cells.
local function orderOf(state: KingdomState): { GridId }
	local at = state.Digging
	local order: { GridId } = if at then { at.Grid } else {}
	for _, id in caves do
		if at == nil or id ~= at.Grid then
			table.insert(order, id)
		end
	end
	return order
end

local function work(state: KingdomState, most: number, events: { KingdomEvent }): (number, GridId?, number?)
	local count = 0
	for _, id in orderOf(state) do
		local list = if state.Marks then state.Marks[id] else nil
		if list then
			local dug, following = open(state, id, list, most - count)
			finish(state, id, dug, events)
			count += #dug
			if following then
				return count, id, following
			end
		end
	end
	return count, nil, nil
end

-- Opens these cells at once, marked or not: for towns that are laid out rather than played. Returns how many.
function Digging.Now(state: KingdomState, grid: GridId, cells: { number }): number
	if Carve.Is(grid) then
		local nooks: { number } = {}
		for _, cell in cells do
			for _, nook in { Carve.NooksOf(grid, cell) } do
				table.insert(nooks, nook)
			end
		end
		local before = state.Land[grid].Cells
		local done = Carving.Work(state, grid, nooks, {}, math.huge)
		finishNooks(state, grid, done.Dug, before, Core.Memory(state).Pending)
		local count, now = 0, state.Land[grid].Cells
		for _, cell in cells do
			count += if not Grid.IsDug(before, cell) and Grid.IsDug(now, cell) then 1 else 0
		end
		return count
	end
	local dug = open(state, grid, cells, math.huge)
	finish(state, grid, dug, Core.Memory(state).Pending)
	return #dug
end

-- How much of the cell in work is done: its open nooks and a part of this one; of a ceiling, that of the nook.
local function shareOf(state: KingdomState, id: GridId, nook: number, raise: boolean, work: number): number
	local rock = Carving.Rock(state, id)
	local share
	if raise then
		local toil = CarveConfig.RaiseToil[Carve.LevelAt(rock, nook) + 1] or 1
		share = work / (Carving.Part * toil)
	else
		local open = 0
		for _, one in { Carve.NooksOf(id, Carve.CellOf(id, nook)) } do
			open += if Carve.LevelAt(rock, one) > 0 then 1 else 0
		end
		share = open * Carving.Part + math.min(work, Carving.Part)
	end
	return math.floor(math.min(1, share) * 100) / 100
end

-- How much of a cell of floor is done
local function floorShare(work: number): number
	return math.floor(math.min(1, work / StoreyConfig.Toil) * 100) / 100
end

local function stepNooks(state: KingdomState, memory: Core.Memory, dt: number, events: { KingdomEvent })
	if not Carving.Waits(state) and not Storeys.Waits(state) then
		state.Digging, memory.DigWork = nil, 0
		state.DigRate = round(rateAt(state, heart.Grid, Grid.Cell(heart.Grid, heart.Left, heart.Bottom)))
		return
	end
	memory.DigLook -= dt
	local at = state.Digging
	if at then
		local rate = rateAt(state, at.Grid, at.Cell, at.Raise)
		state.DigRate = round(rate)
		memory.DigWork += rate * dt
		if at.Nook then
			at.Share = shareOf(state, at.Grid, at.Nook, at.Raise == true, memory.DigWork)
		else
			at.Share = floorShare(memory.DigWork)
		end
	end
	if memory.DigLook > 0 and state.Totals.Dug >= DIG.QuickCells then
		return
	end
	memory.DigLook = DIG.TogetherSeconds
	local spent, grid, nook, raise = workNooks(state, memory.DigWork, orderOf(state), events)
	memory.DigWork = math.max(0, memory.DigWork - spent)
	if grid and nook and Grid.Shape(grid).Storey then
		state.Digging = { Grid = grid, Cell = nook, Share = floorShare(memory.DigWork) }
	elseif grid and nook then
		state.Digging = {
			Grid = grid,
			Cell = Carve.CellOf(grid, nook),
			Share = shareOf(state, grid, nook, raise, memory.DigWork),
			Nook = nook,
			Raise = if raise then true else nil,
		}
	else
		state.Digging = nil
		memory.DigWork = 0
	end
end

function Digging.Step(state: KingdomState, memory: Core.Memory, dt: number, events: { KingdomEvent })
	if GridConfig.Caverns then
		stepNooks(state, memory, dt, events)
		return
	end
	if state.Marks == nil then
		state.Digging, memory.DigWork = nil, 0
		-- What they could do is worth knowing before anything is marked
		state.DigRate = round(rateAt(state, heart.Grid, Grid.Cell(heart.Grid, heart.Left, heart.Bottom)))
		return
	end
	memory.DigLook -= dt
	local at = state.Digging
	if at then
		local rate = rateAt(state, at.Grid, at.Cell)
		state.DigRate = round(rate)
		memory.DigWork += rate * dt
		at.Share = math.floor(math.min(1, memory.DigWork) * 100) / 100
	end
	-- Every change of the land costs a new look at all roads and tunnels, so a big town opens several cells at a time.
	if memory.DigLook > 0 and state.Totals.Dug >= DIG.QuickCells then
		return
	end
	memory.DigLook = DIG.TogetherSeconds
	local whole = math.floor(memory.DigWork + 1e-6)
	local count, grid, cell = work(state, whole, events)
	if grid and cell then
		memory.DigWork -= count
		local share = math.floor(math.min(1, memory.DigWork) * 100) / 100
		state.Digging = { Grid = grid, Cell = cell, Share = share }
	else
		state.Digging, memory.DigWork = nil, 0
	end
end

-- They went on while nobody was there.
function Digging.Away(state: KingdomState, seconds: number)
	if state.Marks == nil and not Carving.Waits(state) then -- the marks of the storeys are in Marks
		return
	end
	local rate = math.clamp(state.DigRate or DIG.Least, DIG.Least, DIG.Most)
	local events = Core.Memory(state).Pending
	if GridConfig.Caverns then
		workNooks(state, math.min(DIG.MostMarks, rate * seconds), orderOf(state), events)
		state.Digging = nil
		return
	end
	work(state, math.min(DIG.MostMarks, math.floor(rate * seconds)), events)
	state.Digging = nil
end

return table.freeze(Digging)
