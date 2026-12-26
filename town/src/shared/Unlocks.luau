--!strict
-- What is open for a kingdom and what comes next (UNLOCKS.md): the steps of UnlockConfig and the districts of the body in one
-- list, by how many people they need. What has opened never shuts again, because MostPeople never falls.
local GridConfig = require(script.Parent.Config.GridConfig)
local KingdomTypes = require(script.Parent.KingdomTypes)
local UnlockConfig = require(script.Parent.Config.UnlockConfig)

export type Step = {
	Id: string,
	People: number,
	Name: string,
	Text: string,
	Icon: string,
	Region: string?,
	Quiet: boolean,
}
type Kingdom = KingdomTypes.KingdomState

local Unlocks = {}

local all = false
local list: { Step } = {}
local byId: { [string]: Step } = {}
local ofRegion: { [string]: Step } = {}

for id, step in UnlockConfig.Steps do
	local made: Step = {
		Id = id,
		People = step.People,
		Name = step.Name,
		Text = step.Text,
		Icon = step.Icon,
		Region = step.Region,
		Quiet = step.Quiet == true,
	}
	table.insert(list, made)
	if made.Region then
		ofRegion[made.Region] = made
	end
end
for id, grid in GridConfig.Grids do
	if grid.Kind == "Storey" then
		continue -- its stairs open it, not people (STOREYS.md)
	elseif grid.Pack then
		continue -- the rock of its part opens it (MassConfig)
	end
	table.insert(list, {
		Id = id,
		People = grid.People,
		Name = grid.Name,
		Text = grid.Hint,
		Icon = if grid.Kind == "Deck" then "Shoulder" else "Caves",
		Region = nil,
		Quiet = true, -- "New land to settle"
	})
end
table.sort(list, function(a: Step, b: Step): boolean
	return if a.People ~= b.People then a.People < b.People else a.Name < b.Name
end)
for _, step in list do
	assert(byId[step.Id] == nil, `two steps are called {step.Id}`)
	byId[step.Id] = step
end
Unlocks.List = table.freeze(list) :: { Step }

-- For trying things out in Studio: every place is open, whoever lives here (UnlockService).
function Unlocks.SetAll(on: boolean)
	all = on
end

function Unlocks.Step(id: string): Step
	return byId[id]
end

function Unlocks.IsOpen(state: Kingdom, id: string): boolean
	local step = byId[id]
	local grid = GridConfig.Grids[id :: any]
	if grid and grid.Pack then
		return state.Open[id :: any] == true
	elseif step == nil or state.MostPeople >= step.People then
		return true
	elseif GridConfig.Grids[id :: any] then
		return false -- the simulation opens these, and only by people
	end
	-- Whoever knew the way down before there were steps keeps it
	return all or (id == "Deep" and (state.Totals.Deepest or 0) > 0)
end

-- Land without a region is the sea, which is open to all.
function Unlocks.IsRegionOpen(state: Kingdom, region: string?): boolean
	local step = if region then ofRegion[region] else nil
	return step == nil or Unlocks.IsOpen(state, step.Id)
end

function Unlocks.OfRegion(region: string): Step?
	return ofRegion[region]
end

-- Why it is still shut, in words for the player; nil when it is open.
function Unlocks.Refusal(state: Kingdom, id: string): string?
	if Unlocks.IsOpen(state, id) then
		return nil
	end
	return `{byId[id].Name} opens when {byId[id].People} people live on you.`
end

-- The step that opens next, and how far it is there, 0..1; nil when everything is open.
function Unlocks.Next(state: Kingdom): (Step?, number)
	local before = 0
	for _, step in list do
		if not Unlocks.IsOpen(state, step.Id) then
			return step, math.clamp((state.MostPeople - before) / math.max(1, step.People - before), 0, 1)
		end
		before = math.max(before, step.People)
	end
	return nil, 1
end

return table.freeze(Unlocks)
