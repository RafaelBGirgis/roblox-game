--!strict
-- The town on Old Moss, already grown up. Follows the same rules as any town: one building per plot, and in the caves of
-- his chest one per room.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BattleSim = require(Shared.Sim.BattleSim)
local BuildingConfig = require(Shared.Config.BuildingConfig)
local CavePlans = require(Shared.Config.CavePlans)
local DistrictConfig = require(Shared.Config.DistrictConfig)
local TownSim = require(Shared.Sim.TownSim)
local Types = require(Shared.Types)

local MossTown = {}

-- One entry per plot, in plot order; in the chest one per room of CavePlans.OldMoss.
local PLAN: { [Types.DistrictId]: { string } } = {
	LeftShoulder = { "Farm", "Cottage", "RainBarrel", "Hut", "Cottage", "Springs" },
	RightShoulder = { "BridgeHouse", "Cottage", "Storehouse", "Square", "Dock", "Springs" },
	Back = { "Cottage", "Hut", "Cottage", "IceMine", "Cottage", "Storehouse", "Hut", "RainBarrel" },
	Head = { "Windmill", "Lantern", "Farm", "Farm", "Windmill" },
	Chest = { "HeartForge", "EchoHall", "Burrow", "Burrow", "Storehouse", "Burrow", "MushroomCellar", "DripWell" },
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
		local rooms = if DistrictConfig[district].Cave
			then BattleSim.UsePlan(state, district, CavePlans.OldMoss, false)
			else nil
		for index, kind in PLAN[district] do
			local plot = if rooms then rooms[index].Plot else index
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
