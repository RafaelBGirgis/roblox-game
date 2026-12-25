--!strict
-- What changed in a kingdom since it was last sent, and how a client puts it into the state it has. Pure.
--
-- A patch is a KingdomState with most of it left out: every top-level key in it replaces the old value whole, except
-- `Buildings` (only the ones that are new or changed, each whole) and `Land` (only the grids that changed: whole for its own
-- player, whose client may have changed its picture already; for the others only the cells that changed, when they are few).
-- `Marks` is text for each grid (MarkCode): "+" and what is new at the end, or "=" and all of them. That a dug cell is no
-- longer marked goes without saying. The others hear of marks only with the whole state.
-- Besides: `Removed`, ids of buildings that are gone, and `Cleared`, top-level keys that are nil now.
-- `Plans` and `PlansWait` are for the kingdom's own player alone: KingdomPatch.Outside is the whole state for the others.
--
--     local patch = KingdomPatch.Diff(base, state, now)   -- server; nil when nothing changed; `base` remembers
--     KingdomPatch.Apply(state, patch)                    -- client; changes `state`
local Grid = require(script.Parent.Grid)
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
	Land: { [string]: { Cells: string, Found: string } },
	Marks: { [string]: { number } },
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
local PRIVATE: { string } = { "Plans", "PlansWait" }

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
	local base: Base = { View = view, Values = {}, SentAt = {}, Buildings = {}, Land = {}, Marks = {} }
	for key, value in state :: any do
		if key == "Buildings" or key == "Land" or key == "Marks" then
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
		base.Land[id] = { Cells = land.Cells, Found = land.Found }
	end
	for id, cells in state.Marks or {} :: any do
		base.Marks[id] = table.clone(cells)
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

-- How a client that knows of the marks `old` gets to know the marks `new`; nil when they are the same.
local function newMarks(old: { number }, new: { number }): string?
	for index, cell in old do
		if new[index] ~= cell then
			return "=" .. MarkCode.Write(new)
		end
	end
	return if #new > #old then "+" .. MarkCode.Write(new, #old + 1) else nil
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
		if key == "Buildings" or key == "Land" or key == "Marks" then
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
		if before == nil or before.Cells ~= ground.Cells or before.Found ~= ground.Found then
			local cells = if before and view == "Theirs" then newCells(before.Cells, ground.Cells) else nil
			local found = if before and cells then newCells(before.Found, ground.Found) else nil
			land[id] = if cells and found then { Changed = cells, Looked = found } else ground
			base.Land[id] = { Cells = ground.Cells, Found = ground.Found }
			base.Marks[id] = stillRock(base.Marks[id], ground) :: any
		end
	end
	local marks: { [string]: string } = {}
	if view == "Mine" then
		for id in state.Land do
			local list = if state.Marks then state.Marks[id] else nil
			local text = newMarks(base.Marks[id] or {}, list or {})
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

-- Puts a patch into a state in place. Buildings keep their order; new ones come last.
function KingdomPatch.Apply(state: KingdomState, patch: Patch)
	local target = state :: any
	for key, value in patch do
		if key ~= "Buildings" and key ~= "Land" and key ~= "Marks" and key ~= "Removed" and key ~= "Cleared" then
			target[key] = value
		end
	end
	for _, key in patch.Cleared or {} do
		target[key] = nil
	end
	for id, sent in patch.Land or {} do
		local land = sent
		if sent.Changed then
			local before = target.Land[id]
			land = { Cells = withCells(before.Cells, sent.Changed), Found = withCells(before.Found, sent.Looked) }
			patch.Land[id] = land -- whoever looks at the patch finds the whole grid
		end
		target.Land[id] = land
		if state.Marks then
			state.Marks[id :: any] = stillRock(state.Marks[id :: any], land) :: any
		end
	end
	for id, text in patch.Marks or {} do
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
