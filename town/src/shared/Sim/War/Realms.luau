--!strict
-- What the wars over the seven kingdoms share (War of the Seven Kingdoms, Rival warlord): the field, how many a team holds, and a
-- fallen golem's gemstone. Pure; the numbers are in Config/Modes/Kingdoms.
local Config = require(script.Parent.Parent.Parent.Config.Modes.Kingdoms)
local RealmConfig = require(script.Parent.Parent.Parent.Config.RealmConfig)
local WarSim = require(script.Parent.Parent.WarSim)

local GEM = "Gem "

local Realms = {}

-- `owners`: kingdoms that belong to somebody from the start; free people guard the others
function Realms.Lay(war: WarSim.War, owners: { [string]: number }?)
	for id, realm in RealmConfig.Realms do
		local own = Config.Realms[id]
		local owner = if owners then owners[id] or 0 else 0
		WarSim.AddPlace(war, {
			Id = id,
			Name = realm.Name,
			X = realm.X,
			Z = realm.Z,
			Radius = Config.Radius,
			Income = own.Income,
			Unit = own.Unit,
			Owner = owner,
		})
		if owner == 0 then
			for _, kind in own.Guards do
				local squad = WarSim.AddSquad(war, 0, kind, realm.X, realm.Z, own.Men)
				if squad then
					squad.Order = { Do = "Defend", Place = id }
				end
			end
		end
	end
end

-- Kingdoms, not gemstones
function Realms.Held(war: WarSim.War, team: number): number
	local many = 0
	for id, place in war.Places do
		local side = war.Sides[place.Owner]
		if Config.Realms[id] and side and side.Id ~= 0 and side.Team == team then
			many += 1
		end
	end
	return many
end

-- Golems that sit on the ground let their gemstone be taken: a ring round each of them, as long as it is down. Whose golem lost
-- its gemstone; nil when none did.
function Realms.Gems(war: WarSim.War): (WarSim.Body?, number?)
	for id, body in war.Bodies do
		local key = GEM .. tostring(id)
		local place = war.Places[key]
		if body.Kind ~= "Golem" then
			continue
		elseif place and place.Owner ~= body.Side then
			return body, place.Owner
		elseif body.Down and not place then
			local own = war.Sides[body.Side]
			local foe: number? = nil
			for sideId, side in war.Sides do
				if sideId ~= 0 and own and side.Team ~= own.Team then
					foe = side.Team
				end
			end
			if foe then
				WarSim.AddPlace(war, {
					Id = key,
					Name = `{body.Name}'s gemstone`,
					X = body.X,
					Z = body.Z,
					Radius = Config.Gem.Radius,
					Seconds = Config.Gem.Seconds,
					Owner = body.Side,
					For = foe,
				})
			end
		elseif place and not body.Down then
			WarSim.RemovePlace(war, key)
		end
	end
	for key in war.Places do
		if string.sub(key, 1, #GEM) == GEM and not war.Bodies[tonumber(string.sub(key, #GEM + 1)) or 0] then
			WarSim.RemovePlace(war, key)
		end
	end
	return nil, nil
end

return table.freeze(Realms)
