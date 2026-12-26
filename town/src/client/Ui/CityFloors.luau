--!strict
-- The floors above each other in a cavern (STOREYS.md) as the screens show them: which there are, where one stands, and what
-- the next one needs. Pure. With only one floor to a cave, as without caverns, every list here is empty or has one entry.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityUiConfig = require(Shared.Config.CityUiConfig)
local GridConfig = require(Shared.Config.GridConfig)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local Grid = require(Shared.Grid)
local KingdomSim = require(Shared.Sim.KingdomSim)
local KingdomTypes = require(Shared.KingdomTypes)

local CityLand = require(script.Parent.CityLand)

type State = KingdomTypes.KingdomState
type GridId = KingdomTypes.GridId

export type Floor = {
	Id: string,
	Number: number, -- 1 is the cavern's own ground, or the uppermost shelf
	Name: string?, -- what it is, if no floor
	Look: "Here" | "Open" | "New", -- New: can be asked for
	Text: string,
	Can: boolean,
}

local CityFloors = {}

-- The shelves in the packed rock of one part of the golem, from above: they are chosen like the floors of a cave
local shelves: { [string]: { GridId } } = {}
for id, grid in GridConfig.Grids do
	if grid.Pack then
		shelves[grid.Pack.Part] = shelves[grid.Pack.Part] or {}
		table.insert(shelves[grid.Pack.Part], id)
	end
end
for _, list in shelves do
	table.sort(list, function(a, b)
		return GridConfig.Grids[a].Order < GridConfig.Grids[b].Order
	end)
	table.freeze(list)
end

-- A cave's floors from below, for any of them; a grid without others is its only one.
function CityFloors.Of(id: GridId): { GridId }
	local pack = GridConfig.Grids[id].Pack
	return if pack then shelves[pack.Part] else Grid.Storeys(id)
end

function CityFloors.IsShelf(id: GridId): boolean
	return GridConfig.Grids[id].Pack ~= nil
end

function CityFloors.Ground(id: GridId): GridId
	return CityFloors.Of(id)[1]
end

function CityFloors.IsStorey(id: GridId): boolean
	return CityLand.IsStorey(id)
end

-- Cells over the cavern's own floor
function CityFloors.High(id: GridId): number
	return Grid.HighOf(id)
end

-- Whether it is time to speak of more floors: not in the first minutes of a new golem.
function CityFloors.Known(state: State): boolean
	return (state.MostPeople or 0) >= CityUiConfig.RaiseFrom or state.Raising ~= nil
end

-- What the stairs to a floor cost: "80 wood, 40 stone and 150 coins"
function CityFloors.Price(id: GridId): string
	local goods, coins = KingdomSim.StoreyCost(id)
	local names: { string } = {}
	for good in goods do
		table.insert(names, good)
	end
	table.sort(names, function(a, b)
		return goods[a] > goods[b]
	end)
	local parts: { string } = {}
	for _, good in names do
		table.insert(parts, `{goods[good]} {string.lower(GoodsConfig[good].Name)}`)
	end
	return `{table.concat(parts, ", ")} and {coins} coins`
end

-- What the keys at the side show, from above: every open floor and the next that can be asked for. Empty when there is
-- nothing to choose.
function CityFloors.List(state: State, here: GridId): { Floor }
	local list: { Floor } = {}
	local all = CityFloors.Of(here)
	local at = table.find(all, here) or 1
	if CityFloors.IsShelf(here) then
		for number, id in all do
			if state.Open[id] == true then
				local floor: Floor = {
					Id = id,
					Number = number,
					Name = "Shelf",
					Look = if id == here then "Here" else "Open",
					Text = if id == here then "You are here" elseif number < at then "Above" else "Below",
					Can = true,
				}
				table.insert(list, floor)
			end
		end
		return if #list > 1 then list else {}
	end
	for number, id in all do
		if state.Open[id] == true then
			local floor: Floor = { Id = id, Number = number, Look = "Open", Text = "Above", Can = true }
			if id == here then
				floor.Look, floor.Text = "Here", "You are here"
			elseif number < at then
				floor.Text = "Below"
			end
			table.insert(list, 1, floor)
		elseif number > 1 then
			if state.Open[all[1]] == true and CityFloors.Known(state) then
				local floor: Floor = { Id = id, Number = number, Look = "New", Text = CityFloors.Price(id), Can = true }
				local can, reason = KingdomSim.CanOpenStorey(state, id)
				floor.Can, floor.Text = can, reason or floor.Text
				table.insert(list, 1, floor)
			end
			break
		end
	end
	return if #list > 1 then list else {}
end

-- The next open floor up (1) or down (-1), if there is one
function CityFloors.Step(state: State, here: GridId, way: number): GridId?
	local all = CityFloors.Of(here)
	local id = all[(table.find(all, here) or 1) + (if CityFloors.IsShelf(here) then -way else way)]
	return if id and state.Open[id] == true then id else nil
end

return table.freeze(CityFloors)
