--!strict
-- What changed in a kingdom since it was last sent, and how a client puts it into the state it has. Pure.
--
-- A patch is a KingdomState with most of it left out: every top-level key in it replaces the old value whole, except
-- `Buildings` (only the ones that are new or changed, each whole) and `Land` (only the grids that changed, each whole).
-- Besides: `Removed`, ids of buildings that are gone, and `Cleared`, top-level keys that are nil now.
--
--     local patch = KingdomPatch.Diff(base, state, now)   -- server; nil when nothing changed; `base` remembers
--     KingdomPatch.Apply(state, patch)                    -- client; changes `state`
local KingdomTypes = require(script.Parent.KingdomTypes)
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

-- Everything as it is now counts as sent.
function KingdomPatch.Base(state: KingdomState, view: View, now: number): Base
	local base: Base = { View = view, Values = {}, SentAt = {}, Buildings = {}, Land = {} }
	for key, value in state :: any do
		if key == "Buildings" or key == "Land" then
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
	return base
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
		if key == "Buildings" or key == "Land" then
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
			land[id] = ground
			base.Land[id] = { Cells = ground.Cells, Found = ground.Found }
		end
	end

	if #changed > 0 then
		patch.Buildings = changed
	end
	if next(land) then
		patch.Land = land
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
		if key ~= "Buildings" and key ~= "Land" and key ~= "Removed" and key ~= "Cleared" then
			target[key] = value
		end
	end
	for _, key in patch.Cleared or {} do
		target[key] = nil
	end
	for id, land in patch.Land or {} do
		target.Land[id] = land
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
