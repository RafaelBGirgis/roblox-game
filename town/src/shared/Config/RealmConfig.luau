--!strict
-- The little kingdoms of the overworld that golems trade with (TRADE.md). "Realm" in code, because KingdomState is the player's
-- own town. Where they stand and what they are called belongs to the overworld (OVERWORLD.md); prices are in TradeConfig.
local RegionConfig = require(script.Parent.RegionConfig)

export type Realm = {
	Name: string,
	Region: RegionConfig.RegionId, -- it can be reached once this region is open
	X: number, -- its middle, on level ground
	Z: number,
	Gate: { number }, -- x, z: the open gate in its wall, where wagons go in and out
	Road: { number }, -- x, z: where its lane meets one of RegionConfig.Roads
	Order: number,
}

local order = 0
local function realm(
	name: string,
	region: RegionConfig.RegionId,
	x: number,
	z: number,
	gate: { number },
	road: { number }
): Realm
	order += 1
	return { Name = name, Region = region, X = x, Z = z, Gate = gate, Road = road, Order = order }
end

local Realms: { [string]: Realm } = {
	Harrowmead = realm("Harrowmead", "Home", 366, 21, { 347, 63 }, { 333, 92 }),
	Sallowmere = realm("Sallowmere", "Fen", -763, 186, { -742, 227 }, { -728, 256 }),
	Hoarhold = realm("Hoarhold", "Frostcrown", 636, 107, { 629, 152 }, { 624, 184 }),
	Larkmoor = realm("Larkmoor", "Downs", -1304, 1725, { -1261, 1709 }, { -1231, 1698 }),
	Thornhallow = realm("Thornhallow", "Elderwood", 876, 1417, { 889, 1373 }, { 899, 1342 }),
	Rustgate = realm("Rustgate", "RedSteps", -1018, 2300, { -973, 2286 }, { -943, 2277 }),
	Saltmere = realm("Saltmere", "Shallows", 559, 2422, { 520, 2448 }, { 494, 2465 }),
}

for _, one in Realms do
	table.freeze(one)
end

return table.freeze({
	Realms = table.freeze(Realms),
	Room = 55, -- studs round the middle that belong to it
})
