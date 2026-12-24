--!strict
-- The town on Old Moss, already grown up. Follows the same rules as any town: one building per plot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BuildingConfig = require(Shared.Config.BuildingConfig)
local DistrictConfig = require(Shared.Config.DistrictConfig)
local TownSim = require(Shared.Sim.TownSim)
local Types = require(Shared.Types)

local MossTown = {}

-- One entry per plot, in plot order.
local PLAN: { [Types.DistrictId]: { string } } = {
	LeftShoulder = { "Farm", "Cottage", "RainBarrel", "Hut", "Cottage", "Springs" },
	RightShoulder = { "BridgeHouse", "Cottage", "Storehouse", "Square", "Dock", "Springs" },
	Back = { "Cottage", "Hut", "Cottage", "IceMine", "Cottage", "Storehouse", "Hut", "RainBarrel" },
	Chest = { "MushroomCellar", "DripWell", "Burrow", "Burrow", "HeartForge", "Burrow", "EchoHall", "Burrow" },
	Head = { "Windmill", "Lantern", "Farm", "Farm", "Windmill" },
	Chest = { "MushroomCellar", "Burrow", "DripWell", "Burrow", "EchoHall", "Storehouse", "Burrow", "HeartForge" },
}

local LEGENDS = {
	"He sat down for one night. That was four hundred years ago.",
	"A bird asked him the time. He is still thinking about it.",
	"He sneezed in spring. We named the new valley after it.",
	"The Lantern Tower was lit, and he smiled in his sleep.",
	"His heart beats once a minute. We set our clocks by it.",
}

function MossTown.Create(townId: number, name: string, tier: number, population: number): Types.TownState
	local state = TownSim.new(townId, name)
	state.Tier = tier
	state.Population = population
	state.Mood = 0.9
	state.Culture.Rest = 300
	state.Culture.Rain = 90
	state.Legends = table.clone(LEGENDS)
	for district in DistrictConfig do
		state.Unlocked[district] = true
		for plot, kind in PLAN[district] do
			assert(DistrictConfig[district].Plots[plot] and BuildingConfig[kind], `bad plan for {district} {plot}`)
			table.insert(state.Buildings, {
				Id = state.NextBuildingId,
				Kind = kind,
				District = district,
				Plot = plot,
				Health = 1,
				Progress = 1,
			})
			state.NextBuildingId += 1
			local config = BuildingConfig[kind]
			state.Housing += config.Housing or 0
			for resource, amount in config.Capacity or {} do
				state.Capacity[resource] += amount
			end
		end
	end
	MossTown.Provide(state, population)
	return state
end

-- An old town always has something in store, and has stopped growing.
function MossTown.Provide(state: Types.TownState, population: number)
	state.Population = population
	for resource, capacity in state.Capacity do
		state.Resources[resource] = math.max(state.Resources[resource], capacity * 0.6)
	end
end

return table.freeze(MossTown)
