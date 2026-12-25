--!strict
-- Digging takes time (KINGDOM.md, "Second round"). A stroke only marks rock; the people dig the marked cells that touch a
-- cave, oldest first, whatever else the player does, and also while the player is away.
local Core = require(script.Parent.Core)
local Grid = require(script.Parent.Parent.Parent.Grid)
local GridConfig = require(script.Parent.Parent.Parent.Config.GridConfig)
local Inner = require(script.Parent.Parent.Parent.Inner)
local KingdomTypes = require(script.Parent.Parent.Parent.KingdomTypes)
local PowerConfig = require(script.Parent.Parent.Parent.Config.PowerConfig)
local RuneConfig = require(script.Parent.Parent.Parent.Config.RuneConfig)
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
	if GridConfig.Grids[id].Kind ~= "Deck" then -- caves, or caverns (CAVERNS.md)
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

-- Cells a second, as things are now, at this cell
local function rateAt(state: KingdomState, grid: GridId, cell: number): number
	if state.Totals.Dug < DIG.QuickCells then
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
	return math.clamp(rate / toil(state.TownId, grid, cell), DIG.Least, DIG.Most)
end

local function round(rate: number): number
	return math.floor(rate * 100 + 0.5) / 100
end

function Digging.Count(state: KingdomState): number
	local count = 0
	for _, cells in state.Marks or {} :: { [GridId]: { number } } do
		count += #cells
	end
	return count
end

-- Marks cells to be dug. Returns how many are new, and why not all of them, if there is something to say.
function Digging.Mark(state: KingdomState, grid: GridId, cells: { number }): (number, string?)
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
local function reveal(state: KingdomState, grid: GridId, cell: number, events: { KingdomEvent }): { number }?
	local find = Inner.Unearth(state, grid, cell)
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
local function work(state: KingdomState, most: number, events: { KingdomEvent }): (number, GridId?, number?)
	local count = 0
	local at = state.Digging
	local order: { GridId } = if at then { at.Grid } else {}
	for _, id in caves do
		if at == nil or id ~= at.Grid then
			table.insert(order, id)
		end
	end
	for _, id in order do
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
	local dug = open(state, grid, cells, math.huge)
	finish(state, grid, dug, Core.Memory(state).Pending)
	return #dug
end

function Digging.Step(state: KingdomState, memory: Core.Memory, dt: number, events: { KingdomEvent })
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
	if state.Marks == nil then
		return
	end
	local rate = math.clamp(state.DigRate or DIG.Least, DIG.Least, DIG.Most)
	local events = Core.Memory(state).Pending
	work(state, math.min(DIG.MostMarks, math.floor(rate * seconds)), events)
	state.Digging = nil
end

return table.freeze(Digging)
