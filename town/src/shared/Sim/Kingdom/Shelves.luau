--!strict
-- The shelves in a golem's packed rock (GridConfig, `Pack`): the rock opens them, not the people, and steps of their own
-- lead to them (LinkConfig, `Own`) as soon as both ends are free. Everything else about them is as on any other deck.
local Config = script.Parent.Parent.Parent.Config
local Grid = require(script.Parent.Parent.Parent.Grid)
local GridConfig = require(Config.GridConfig)
local KingdomTypes = require(script.Parent.Parent.Parent.KingdomTypes)
local LinkConfig = require(Config.LinkConfig)

type KingdomState = KingdomTypes.KingdomState
type GridId = GridConfig.GridId

local Shelves = {}

local ALL: { GridId } = {} -- from the uppermost down, part by part
for _, id in Grid.Ids do
	if GridConfig.Grids[id].Pack then
		table.insert(ALL, id)
	end
end
Shelves.All = table.freeze(ALL)

local OWN: { string } = {}
for link, config in LinkConfig.Links do
	if config.Own then
		table.insert(OWN, link)
	end
end
table.sort(OWN, function(a: string, b: string): boolean
	return LinkConfig.Links[a].Order < LinkConfig.Links[b].Order
end)

-- Lays the steps between open towns whose ends are free. True when some are new.
function Shelves.Join(state: KingdomState): boolean
	local links: { [string]: number }? = nil
	for _, link in OWN do
		local known = links or state.Links or {}
		if known[link] or not Grid.CanLink(state, link) then
			continue
		end
		local fresh = table.clone(known)
		fresh[link] = 1
		links = fresh
		for _, place in { Grid.LinkEnds(link) } do
			local land = state.Land[place.Grid]
			land.Cells = Grid.Set(land.Cells, place.Cell, "r")
		end
	end
	if links then
		state.Links = links
	end
	return links ~= nil
end

-- Opens the shelves that the rock has room for and shuts the others, whose land starts again. Returns the new ones.
function Shelves.Settle(state: KingdomState): { GridId }
	local new: { GridId } = {}
	for _, id in ALL do
		local open = Grid.Earned(id, state.MostPeople, state.Mass)
		if open == (state.Open[id] == true) then
			continue
		end
		state.Open[id] = open
		if open then
			table.insert(new, id)
			continue
		end
		state.Land[id].Cells = Grid.Start(id)
		local links: { [string]: any } = table.clone(state.Links or {}) :: any
		for _, link in OWN do
			local config = LinkConfig.Links[link]
			if config.A == id or config.B == id then
				links[link] = nil
			end
		end
		state.Links = links
	end
	Shelves.Join(state)
	return new
end

-- The shelf that keeps the topmost level of a part's rock from being taken off, because something stands on it
function Shelves.Holds(state: KingdomState, part: string): GridId?
	local level = (state.Mass[part] or 0) - 1
	for _, id in ALL do
		local pack = GridConfig.Grids[id].Pack
		if pack and pack.Part == part and pack.Level > level and state.Open[id] then
			for _, building in state.Buildings do
				if building.Grid == id then
					return id
				end
			end
		end
	end
	return nil
end

return table.freeze(Shelves)
