--!strict
-- Everywhere a golem can travel to from the map once it has been there: the places of DiscoveryConfig (no runes), and the
-- sites, which are no hidden places but worth going back to: the little kingdoms and the stair to the Deep. Found sites
-- are kept beside the found places, in state.Discoveries, under their ids. Pure.
local DeepConfig = require(script.Parent.Config.DeepConfig)
local DiscoveryConfig = require(script.Parent.Config.DiscoveryConfig)
local RealmConfig = require(script.Parent.Config.RealmConfig)
local RegionConfig = require(script.Parent.Config.RegionConfig)
local TravelConfig = require(script.Parent.Config.TravelConfig)

export type Place = {
	Name: string,
	Region: RegionConfig.RegionId,
	Position: Vector3,
	Radius: number, -- golems arrive outside this circle
}
export type Site = Place & {
	Near: number, -- found from this close to its middle
	Quiet: boolean, -- nothing is said when it is found
}

local Destinations = {}

Destinations.Door = "DeepDoor"

local sites: { [string]: Site } = {
	[Destinations.Door] = {
		Name = "The Deep",
		Region = "Home",
		Position = DeepConfig.Door.Position,
		Radius = DeepConfig.Door.Radius,
		Near = DeepConfig.Door.Radius + TravelConfig.SiteReach.Door,
		Quiet = true, -- every golem passes it in its first minutes
	},
}
for id, realm in RealmConfig.Realms do
	sites[id] = {
		Name = realm.Name,
		Region = realm.Region,
		Position = Vector3.new(realm.X, realm.Y, realm.Z),
		Radius = RealmConfig.Room,
		Near = RealmConfig.Room + TravelConfig.SiteReach.Realm,
		Quiet = false,
	}
end

local places: { [string]: Place } = {}
for id, place in DiscoveryConfig do
	if not place.Deed then
		places[id] = { Name = place.Name, Region = place.Region, Position = place.Position, Radius = place.Radius }
	end
end
for id, site in sites do
	assert(DiscoveryConfig[id] == nil, `a site and a hidden place are both called {id}`)
	places[id] = site
end

Destinations.Places = table.freeze(places)
Destinations.Sites = table.freeze(sites)

-- The site a body at this position has reached. Not from far above it, where the Deep and Battle Isle are.
function Destinations.SiteAt(position: Vector3): string?
	for id, site in sites do
		local x, z = position.X - site.Position.X, position.Z - site.Position.Z
		if
			x * x + z * z <= site.Near * site.Near
			and math.abs(position.Y - site.Position.Y) < TravelConfig.SiteReach.Height
		then
			return id
		end
	end
	return nil
end

return table.freeze(Destinations)
