--!strict
-- War of the Seven Kingdoms (WAR.md).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Modes.Kingdoms)
local RealmConfig = require(Shared.Config.RealmConfig)
local WarSim = require(Shared.Sim.WarSim)

local Kingdoms = {}

function Kingdoms.Start(run: any)
	for id, realm in RealmConfig.Realms do
		local own = Config.Realms[id]
		WarSim.AddPlace(run.War, {
			Id = id,
			Name = realm.Name,
			X = realm.X,
			Z = realm.Z,
			Radius = Config.Radius,
			Income = own.Income,
			Unit = own.Unit,
		})
		for _, kind in own.Guards do
			local squad = WarSim.AddSquad(run.War, 0, kind, realm.X, realm.Z, own.Men)
			if squad then
				squad.Order = { Do = "Defend", Place = id }
			end
		end
	end
end

function Kingdoms.Join(run: any, player: Player)
	run.AddPlayer(player, 1)
end

return Kingdoms
