--!strict
-- What changed in a kingdom since it was last sent, and how a client puts it into the state it has. Pure.
--
-- A patch is a KingdomState with most of it left out: every top-level key in it replaces the old value whole, except
-- `Buildings` (only the ones that are new or changed, each whole) and `Land` (only the grids that changed: whole for its own
-- player, whose client may have changed its picture already; for the others only the cells that changed, when they are few).
-- `Marks` is text for each grid (MarkCode): "+" and what is new at the end, or "=" and all of them. That a dug cell is no
-- longer marked goes without saying. The others hear of marks only with the whole state.
-- Caverns (CARVING.md): in `Land` the rock goes as `Carved`, by level the nooks that have it now, or packed whole as `Rock`; and
-- `Carving` and `Raising` are text for each grid as `Marks` is, of nooks. The marked cells follow from them. After Apply the
-- patch holds the whole land and the whole lists.
-- The storeys over them (STOREYS.md) go as decks do, but for their own player packed by run lengths; the cells marked for
-- floor are their `Marks`.
-- Besides: `Removed`, ids of buildings that are gone, and `Cleared`, top-level keys that are nil now.
-- `Plans` and `PlansWait` are for the kingdom's own player alone: KingdomPatch.Outside is the whole state for the others.
--
--     local patch = KingdomPatch.Diff(base, state, now)   -- server; nil when nothing changed; `base` remembers
--     KingdomPatch.Apply(state, patch)                    -- client; changes `state`
local Carve = require(script.Parent.Carve)
local Grid = require(script.Parent.Grid)
local GridConfig = require(script.Parent.Config.GridConfig)
local KingdomTypes = require(script.Parent.KingdomTypes)
local MarkCode = require(script.Parent.MarkCode)
local SendConfig = require(script.Parent.Config.SendConfig)
local TownConfig = require(script.Parent.Config.TownConfig)

type KingdomState = KingdomTypes.KingdomState
type Building = KingdomTypes.Building

export type View = "Mine" | "Theirs"
export type Patch = { [string]: any }
export type Base = {
	View: View,
	Values: { [string]: any },
	SentAt: { [string]: number },
	Buildings: { [number]: any },
	Land: { [string]: { Cells: string, Found: string, Rock: string? } },
	Marks: { [string]: { number } },
	Nooks: { [string]: { [string]: { number } } }, -- "Carving" and "Raising" → grid → nooks
}

local KingdomPatch = {}

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in value do
		result[key] = copy(item)
	end
	return result
end

local function differs(old: any, new: any, step: number, quiet: { [string]: boolean }?): boolean
	if type(old) ~= type(new) then
		return true
	elseif type(new) == "number" then
		return old ~= new and (math.abs(old - new) >= step or new == 0 or old == 0)
	elseif type(new) == "table" then
		for key, item in new do
			if differs(old[key], item, if quiet and quiet[key] then math.huge else step, quiet) then
				return true
			end
		end
		for key in old do
			if new[key] == nil then
				return true
			end
		end
		return false
	end
	return old ~= new
end

local function buildingDiffers(old: any, new: any, steps: { [string]: number }, view: View): boolean
	for key, value in new do
		local before = old[key]
		if before == value or (view == "Theirs" and SendConfig.OnlyMine[key]) then
			continue
		end
		local step = steps[key]
		if
			step == nil
			or type(before) ~= "number"
			or math.abs(before - value) >= step
			or value == 0
			or value == 1
			or (key == "Health" and (before < TownConfig.BrokenBelow) ~= (value < TownConfig.BrokenBelow))
		then
			return true
		end
	end
	for key in old do
		if new[key] == nil and not (view == "Theirs" and SendConfig.OnlyMine[key]) then
			return true
		end
	end
	return false
end

-- The fields of a state that nobody but its own player is ever sent
local PRIVATE: { string } = { "Plans", "PlansWait", "Carving", "Raising" }

-- The fields that are compared in ways of their own
local OWN_WAY: { [string]: boolean } = { Buildings = true, Land = true, Marks = true, Carving = true, Raising = true }
local NOOKS: { string } = { "Carving", "Raising" }

local function rockOf(id: any, land: any): string?
	return if Carve.Is(id) then Carve.Rock(id, land) else nil
end

-- A cavern's land with its rock packed, to be sent
local function packed(id: any, land: any): any
	local rock = rockOf(id, land)
	return if rock then { Cells = land.Cells, Found = land.Found, Rock = Carve.Pack(rock) } else land
end

-- The whole state to be sent: the state itself, or with caverns a copy of its first level with the rock packed
-- (Carve.Rock reads it either way) and without the land of storeys and shelves that are not there yet. Whoever gets it calls
-- KingdomPatch.Fill.
function KingdomPatch.Whole(state: KingdomState): KingdomState
	local seen: any = state
	for id, land in state.Land do
		if Carve.Is(id) then
			if seen == state then
				seen = table.clone(state :: any)
				seen.Land = table.clone(state.Land :: any)
			end
			seen.Land[id] = packed(id, land)
		elseif not state.Open[id] and (Grid.Shape(id).Storey or GridConfig.Grids[id].Pack) then
			if seen == state then
				seen = table.clone(state :: any)
				seen.Land = table.clone(state.Land :: any)
			end
			seen.Land[id] = nil
		end
	end
	return seen
end

-- Puts back into a whole state that was sent what goes without saying: the land of storeys that are not there yet.
function KingdomPatch.Fill(state: KingdomState)
	for _, id in Grid.Ids do
		if state.Land[id] == nil and (Grid.Shape(id).Storey or GridConfig.Grids[id].Pack) then
			state.Land[id] = { Cells = Grid.Start(id), Found = Grid.Searched(id) }
		end
	end
end

-- The whole state as the others may see it: the state itself, or a copy of its first level without what is private.
function KingdomPatch.Outside(state: KingdomState): KingdomState
	local seen: any = state
	for _, key in PRIVATE do
		if (state :: any)[key] ~= nil then
			if seen == state then
				seen = table.clone(state :: any)
			end
			seen[key] = nil
		end
	end
	return seen
end

-- Everything as it is now counts as sent.
function KingdomPatch.Base(state: KingdomState, view: View, now: number): Base
	local base: Base = { View = view, Values = {}, SentAt = {}, Buildings = {}, Land = {}, Marks = {}, Nooks = {} }
	for key, value in state :: any do
		if OWN_WAY[key] then
			continue
		elseif view == "Theirs" and table.find(PRIVATE, key) then
			continue
		end
		base.Values[key] = copy(value)
		base.SentAt[key] = now
	end
	for _, building in state.Buildings do
		base.Buildings[building.Id] = table.clone(building :: any)
	end
	for id, land in state.Land do
		base.Land[id] = { Cells = land.Cells, Found = land.Found, Rock = rockOf(id, land) }
	end
	for id, cells in state.Marks or {} :: any do
		base.Marks[id] = table.clone(cells)
	end
	for _, key in NOOKS do
		base.Nooks[key] = {}
		for id, nooks in (state :: any)[key] or {} do
			base.Nooks[key][id] = table.clone(nooks)
		end
	end
	return base
end

-- The marks of a grid that are still rock; nil when there are none.
local function stillRock(marks: { number }?, land: { Cells: string }): { number }?
	local left: { number } = {}
	for _, cell in marks or {} :: { number } do
		if not Grid.IsDug(land.Cells, cell) then
			table.insert(left, cell)
		end
	end
	return if #left > 0 then left else nil
end

-- The marked nooks that still wait: rock for those to be dug, an open one as high as before for those to be raised.
local function stillWaiting(key: string, nooks: { number }?, before: string?, after: string?): { number }?
	if nooks == nil or before == nil or after == nil then
		return nooks
	end
	local left: { number } = {}
	for _, nook in nooks do
		local now = Carve.LevelAt(after, nook)
		if if key == "Carving" then now == 0 else now > 0 and now == Carve.LevelAt(before, nook) then
			table.insert(left, nook)
		end
	end
	return if #left > 0 then left else nil
end

-- How a client that knows of the marks `old` gets to know the marks `new`; nil when they are the same.
local function newMarks(old: { number }, new: { number }, write: (cells: { number }, first: number?) -> string): string?
	for index, cell in old do
		if new[index] ~= cell then
			return "=" .. write(new)
		end
	end
	return if #new > #old then "+" .. write(new, #old + 1) else nil
end

-- The cells that differ, by what is in them now; nil when it is shorter to send all of them.
local function newCells(old: string, new: string): { [string]: string }?
	if #old ~= #new then
		return nil
	end
	local lists: { [string]: { number } } = {}
	local count = 0
	for cell = 1, #new do
		if string.byte(old, cell) ~= string.byte(new, cell) then
			local now = string.sub(new, cell, cell)
			lists[now] = lists[now] or {}
			table.insert(lists[now], cell)
			count += 1
		end
	end
	if count * 4 > #new then
		return nil
	end
	local changes: { [string]: string } = {}
	for now, cells in lists do
		changes[now] = MarkCode.Write(cells)
	end
	return changes
end

-- The same for the nooks of a cavern's rock. nil when so many differ that the packed rock is shorter.
local MANY = 500
local function newNooks(old: string, new: string): { [string]: string }?
	if #old ~= #new then
		return nil
	end
	local lists: { [string]: { number } } = {}
	local count = 0
	for nook = 1, #new do
		if string.byte(old, nook) ~= string.byte(new, nook) then
			local now = string.sub(new, nook, nook)
			lists[now] = lists[now] or {}
			table.insert(lists[now], nook)
			count += 1
		end
	end
	if count > MANY then
		return nil
	end
	local changes: { [string]: string } = {}
	for now, nooks in lists do
		changes[now] = Carve.Write(nooks)
	end
	return changes
end

local function withNooks(id: any, old: string, changes: { [string]: string }): string
	for now, text in changes do
		old = Carve.Set(old, Carve.Read(id, text), tonumber(now) or 0)
	end
	return old
end

local function withCells(old: string, changes: { [string]: string }): string
	local letters = string.split(old, "")
	for now, text in changes do
		for _, cell in MarkCode.Read(text) do
			if letters[cell] then
				letters[cell] = now
			end
		end
	end
	return table.concat(letters)
end

-- The land and all marks of one grid as they are, for a client that showed something else.
function KingdomPatch.Ground(state: KingdomState, id: KingdomTypes.GridId): Patch
	if Carve.Is(id) then
		local carving = if state.Carving then state.Carving[id] else nil
		local raising = if state.Raising then state.Raising[id] else nil
		return {
			Land = { [id] = packed(id, state.Land[id]) },
			Carving = { [id] = "=" .. Carve.Write(carving or {}) },
			Raising = { [id] = "=" .. Carve.Write(raising or {}) },
		}
	end
	local marks = if state.Marks then state.Marks[id] else nil
	return { Land = { [id] = state.Land[id] }, Marks = { [id] = "=" .. MarkCode.Write(marks or {}) } }
end

local EVERY_PATCH: SendConfig.KeyRule = { Mine = 0, Step = 0 }

-- What to send now, or nil. The patch shares tables with the state: send it at once. `hurry`: the player just did
-- something, so nothing waits for its turn.
function KingdomPatch.Diff(base: Base, state: KingdomState, now: number, hurry: boolean?): Patch?
	local patch: Patch = {}
	local view = base.View
	local function due(key: string): (boolean, SendConfig.KeyRule)
		local rule = SendConfig.Keys[key] or EVERY_PATCH
		local every = if view == "Mine" then rule.Mine else rule.Theirs
		if every == nil then
			return false, rule
		end
		return hurry == true or now - (base.SentAt[key] or -math.huge) >= every - 0.01, rule
	end

	local cleared: { string } = {}
	for key, value in state :: any do
		if OWN_WAY[key] then
			continue
		end
		local isDue, rule = due(key)
		if isDue and differs(base.Values[key], value, rule.Step, rule.Quiet) then
			patch[key] = value
			base.Values[key] = copy(value)
			base.SentAt[key] = now
		end
	end
	for key in base.Values do
		if (state :: any)[key] == nil and due(key) then
			table.insert(cleared, key)
		end
	end
	for _, key in cleared do
		base.Values[key] = nil
	end

	local steps = if view == "Mine" then SendConfig.Building.Mine else SendConfig.Building.Theirs
	local changed: { Building }, seen: { [number]: boolean } = {}, {}
	for _, building in state.Buildings do
		seen[building.Id] = true
		local before = base.Buildings[building.Id]
		if before == nil or buildingDiffers(before, building, steps, view) then
			table.insert(changed, building)
			base.Buildings[building.Id] = table.clone(building :: any)
		end
	end
	local removed: { number } = {}
	for id in base.Buildings do
		if not seen[id] then
			table.insert(removed, id)
		end
	end
	for _, id in removed do
		base.Buildings[id] = nil
	end

	local land: { [string]: any } = {}
	for id, ground in state.Land do
		local before = base.Land[id]
		local rock = rockOf(id, ground)
		if
			before
			and rock
			and before.Rock ~= rock
			and before.Cells == ground.Cells
			and before.Found == ground.Found
		then
			-- Parts of cells, or ceilings: the cells are as they were
			local carved = newNooks(before.Rock :: string, rock)
			land[id] = if carved then { Carved = carved } else packed(id, ground)
			base.Land[id] = { Cells = ground.Cells, Found = ground.Found, Rock = rock }
			for _, key in NOOKS do
				base.Nooks[key][id] = stillWaiting(key, base.Nooks[key][id], before.Rock, rock) :: any
			end
		elseif before == nil or before.Cells ~= ground.Cells or before.Found ~= ground.Found then
			local cells = if before and view == "Theirs" then newCells(before.Cells, ground.Cells) else nil
			local found = if before and cells then newCells(before.Found, ground.Found) else nil
			if rock then
				local carved = if before and before.Rock then newNooks(before.Rock, rock) else nil
				if carved == nil then
					land[id] = packed(id, ground)
				elseif cells and found then
					land[id] = { Changed = cells, Looked = found, Carved = carved }
				else
					land[id] = {
						Cells = Carve.PackCells(ground.Cells) or ground.Cells,
						Found = Carve.PackCells(ground.Found) or ground.Found,
						Carved = carved,
					}
				end
				for _, key in NOOKS do
					local waiting = base.Nooks[key][id]
					base.Nooks[key][id] = stillWaiting(key, waiting, if before then before.Rock else nil, rock) :: any
				end
			elseif Grid.Shape(id).Storey and not cells then
				land[id] = { Cells = Carve.PackCells(ground.Cells) or ground.Cells } :: any
			else
				land[id] = if cells and found then { Changed = cells, Looked = found } else ground
			end
			base.Land[id] = { Cells = ground.Cells, Found = ground.Found, Rock = rock }
			base.Marks[id] = stillRock(base.Marks[id], ground) :: any
		end
	end
	local marks: { [string]: string } = {}
	if view == "Mine" then
		for id in state.Land do
			if Carve.Is(id) then
				for _, key in NOOKS do
					local lists = (state :: any)[key]
					local list = if lists then lists[id] else nil
					local text = newMarks(base.Nooks[key][id] or {}, list or {}, Carve.Write)
					if text then
						patch[key] = patch[key] or {}
						patch[key][id] = text
						base.Nooks[key][id] = (if list then table.clone(list) else nil) :: any
					end
				end
				continue
			end
			local list = if state.Marks then state.Marks[id] else nil
			local text = newMarks(base.Marks[id] or {}, list or {}, MarkCode.Write)
			if text then
				marks[id] = text
				base.Marks[id] = (if list then table.clone(list) else nil) :: any
			end
		end
	end

	if #changed > 0 then
		patch.Buildings = changed
	end
	if next(land) then
		patch.Land = land
	end
	if next(marks) then
		patch.Marks = marks
	end
	if #removed > 0 then
		patch.Removed = removed
	end
	if #cleared > 0 then
		patch.Cleared = cleared
	end
	return if next(patch) then patch else nil
end

-- Nook marks of a patch, and the marked cells that follow from all of them.
local function applyNooks(state: KingdomState, patch: Patch, moved: { [any]: boolean })
	local target = state :: any
	for _, key in NOOKS do
		for id, text in patch[key] or {} do
			local lists = target[key] or {}
			local nooks: { number }, known: { [number]: boolean } = {}, {}
			for _, nook in if string.sub(text, 1, 1) == "+" then lists[id] or {} else {} do
				known[nook] = true
				table.insert(nooks, nook)
			end
			for _, nook in Carve.Read(id, string.sub(text, 2)) do
				if not known[nook] then
					known[nook] = true
					table.insert(nooks, nook)
				end
			end
			lists[id] = if #nooks > 0 then nooks else nil
			target[key] = lists
			patch[key][id] = nooks -- whoever looks at the patch finds all of them
			if key == "Carving" then
				moved[id] = true
			end
		end
		if target[key] and next(target[key]) == nil then
			target[key] = nil
		end
	end
	for id in moved do
		local cells = Carve.CellsOf(id, if state.Carving then state.Carving[id] or {} else {})
		local marks: any = state.Marks or {}
		marks[id] = if #cells > 0 then cells else nil
		state.Marks = marks
		patch.Marks = patch.Marks or {}
		patch.Marks[id] = "=" .. MarkCode.Write(cells)
	end
	if state.Marks and next(state.Marks) == nil then
		state.Marks = nil
	end
end

-- Puts a patch into a state in place. Buildings keep their order; new ones come last.
function KingdomPatch.Apply(state: KingdomState, patch: Patch)
	local target = state :: any
	KingdomPatch.Fill(state)
	for key, value in patch do
		if not OWN_WAY[key] and key ~= "Removed" and key ~= "Cleared" then
			target[key] = value
		end
	end
	for _, key in patch.Cleared or {} do
		target[key] = nil
	end
	local moved: { [any]: boolean } = {} -- caverns whose marks changed
	for id, sent in patch.Land or {} do
		local land = sent
		if Carve.Is(id :: any) then
			local before = target.Land[id]
			-- The rock as the server said it last, whatever this client did to the cells since
			local old = if Carve.Valid(id :: any, before.Rock)
				then before.Rock
				else Carve.Unpack(id :: any, before.Rock) or Carve.Rock(id :: any, before)
			land = {
				Cells = if sent.Cells
					then Carve.UnpackCells(id :: any, sent.Cells)
					else (if sent.Changed then withCells(before.Cells, sent.Changed) else before.Cells),
				Found = if sent.Found
					then Carve.UnpackCells(id :: any, sent.Found)
					else (if sent.Looked then withCells(before.Found, sent.Looked) else before.Found),
				Rock = if sent.Carved then withNooks(id, old, sent.Carved) else sent.Rock,
			}
			local rock = Carve.Rock(id :: any, land)
			land.Rock = if sent.Carved then land.Rock else rock
			patch.Land[id] = land
			target.Land[id] = land
			for _, key in NOOKS do
				local waiting = if target[key] then target[key][id] else nil
				if waiting then
					target[key][id] = stillWaiting(key, waiting, old, rock)
					moved[id] = moved[id] or key == "Carving"
				end
			end
			if state.Marks and state.Marks[id :: any] and not state.Carving then
				state.Marks[id :: any] = stillRock(state.Marks[id :: any], land) :: any -- of another town
			end
			continue
		end
		if sent.Changed then
			local before = target.Land[id]
			land = { Cells = withCells(before.Cells, sent.Changed), Found = withCells(before.Found, sent.Looked) }
			patch.Land[id] = land -- whoever looks at the patch finds the whole grid
		elseif Grid.Shape(id :: any).Storey then
			land = { Cells = Carve.UnpackCells(id :: any, sent.Cells), Found = Grid.Searched(id :: any) }
			patch.Land[id] = land
		end
		target.Land[id] = land
		if state.Marks then
			state.Marks[id :: any] = stillRock(state.Marks[id :: any], land) :: any
		end
	end
	applyNooks(state, patch, moved)
	for id, text in patch.Marks or {} do
		if Carve.Is(id :: any) then
			continue
		end
		local marks: any = state.Marks or {}
		local cells: { number } = if string.sub(text, 1, 1) == "+" then marks[id] or {} else {}
		for _, cell in MarkCode.Read(string.sub(text, 2)) do
			if not table.find(cells, cell) then
				table.insert(cells, cell)
			end
		end
		marks[id] = if #cells > 0 then cells else nil
		state.Marks = marks
	end
	if state.Marks and next(state.Marks) == nil then
		state.Marks = nil
	end
	if patch.Removed then
		local gone: { [number]: boolean } = {}
		for _, id in patch.Removed do
			gone[id] = true
		end
		for index = #state.Buildings, 1, -1 do
			if gone[state.Buildings[index].Id] then
				table.remove(state.Buildings, index)
			end
		end
	end
	if patch.Buildings then
		local places: { [number]: number } = {}
		for index, building in state.Buildings do
			places[building.Id] = index
		end
		for _, building in patch.Buildings do
			local index = places[building.Id]
			if index then
				state.Buildings[index] = building
			else
				table.insert(state.Buildings, building)
			end
		end
	end
end

return table.freeze(KingdomPatch)
