--!strict
-- Every shape that crosses a module or network boundary.

export type DistrictId = "LeftShoulder" | "RightShoulder" | "Head" | "Back" | "Chest"
export type ResourceId = "Water" | "Food" | "Wood" | "Ore"
export type CultureId = "Sun" | "Rain" | "Sea" | "Peak" | "Wind" | "Rest"

export type Building = {
	Id: number, -- unique within the town
	Kind: string, -- key of BuildingConfig
	District: DistrictId,
	Plot: number,
	Health: number, -- 0..1; below TownConfig.BrokenBelow it gives nothing until repaired
	Progress: number, -- 0..1 while under construction, 1 when finished
}

export type Request = {
	Id: number,
	Kind: string, -- key of RequestConfig
	Progress: number, -- 0..1
}

-- What the town's own simulation holds, and exactly what is sent to every client.
export type TownState = {
	TownId: number, -- UserId, or a negative number for a giant without a player
	Name: string,
	Population: number, -- fractional while someone is on the way; show math.floor
	Housing: number,
	Mood: number, -- 0..1
	Resources: { [ResourceId]: number },
	Capacity: { [ResourceId]: number },
	Buildings: { Building },
	Unlocked: { [DistrictId]: boolean },
	Culture: { [CultureId]: number }, -- lifetime points
	Tier: number, -- 1.. ; index into TownConfig.Tiers, decides body scale
	Request: Request?,
	Flood: number, -- 0..1, water standing in the streets
	Legends: { string }, -- newest last, at most TownConfig.MaxLegends
	NextBuildingId: number,
	NextRequestId: number,
	Clock: number, -- seconds this town has existed
	Residents: { string }, -- keys of ResidentConfig, in the order they came
	Festivals: { [string]: number }, -- key of FestivalConfig → times held
	Festival: string?, -- the one going on now
	Discoveries: { [string]: boolean }, -- keys of DiscoveryConfig
	-- What has been dug in each cave district, and which cells already gave what was buried there; see Shared/Cave
	Caves: { [DistrictId]: { Dug: string, Found: string } },
	Golem: string, -- key of GolemConfig.Kinds
	MostPeople: number, -- the most that ever lived here
	Totals: { Quakes: number, FriendSeconds: number, NightSeconds: number, Visitors: number },
}

-- What the body feels, sampled on the server once per simulation step. All 0..1 unless noted.
export type Sensors = {
	Speed: number, -- 1 = running flat out
	Impact: number, -- hardest landing since the last step
	Rain: number,
	Sun: number, -- 0 at night and under cloud
	Cold: number,
	Submerged: number, -- 1 = the whole body is under water
	StillSeconds: number, -- seconds since the body last moved
	Night: boolean,
	Gathering: string?, -- key of TownConfig.Kingdom.Gather while standing at a grove, an outcrop or another such place
	Wind: number?, -- 0..1: blows on a body that stands still, too. It is no movement
	Friend: boolean, -- a bridge to another town is open
	At: string?, -- key of DiscoveryConfig while the body stands there
	GatherShare: number?, -- by how much gathering by hand counts here: more near a hamlet that grew (HamletRules)
}

-- One-off things the simulation reports, in order. Sent to every client with TownEvent.
export type TownEvent = {
	Kind: string,
	-- "Arrived" (Amount), "Left" (Amount), "Built" (BuildingId), "Damaged" (BuildingId), "Broken" (BuildingId),
	-- "Repaired" (BuildingId), "Quake" (Amount 0..1), "FloodStart", "FloodEnd", "RequestNew" (Text),
	-- "RequestDone" (Text), "DistrictUnlocked" (District), "TierUp" (Amount = new tier), "Legend" (Text),
	-- "Shortage" (Resource), "Resident" (Id, Text), "FestivalStart" (Id), "FestivalEnd" (Id), "Discovery" (Id, Text),
	-- "Dug" (District, Cells, Amount = 1 dug or 0 filled), "Secret" (District, Amount = cell, Id = Cave.Secret, Text),
	-- "Away" (Amount = seconds, Text), once after coming back to a saved town
	Amount: number?,
	BuildingId: number?,
	Cells: { number }?,
	District: DistrictId?,
	Resource: ResourceId?,
	Text: string?,
	Id: string?,
}

-- Fighting mode -------------------------------------------------------------------------------------------

export type BattleMove = "Shove" | "Stomp" | "Volley" | "Dash" | "Brace"

-- Sent to every client with BattleState, a few times a second while a round runs.
export type Fighter = {
	TownId: number,
	Name: string,
	Courage: number,
	MaxCourage: number,
	Points: number,
	Status: "Fighting" | "Safe" | "Down",
	Bracing: boolean,
	SlowUntil: number, -- workspace:GetServerTimeNow()
	ReadyAt: { [BattleMove]: number }, -- workspace:GetServerTimeNow() when each move can be used again
}

export type BattleState = {
	Phase: "Waiting" | "Round" | "Break",
	EndsAt: number, -- workspace:GetServerTimeNow()
	Fighters: { Fighter },
	Winner: number?, -- TownId, during Break
}

-- Sent with BattleEvents, in order.
export type BattleEvent = {
	Kind: string,
	-- "Shove" | "Stomp" | "Dash" | "BraceOn" | "BraceOff" (From),
	-- "Shot" (From, BuildingId?, Look, Start, Velocity, Gravity, Seconds): clients draw it, the server decides what it hits,
	-- "Hit" (From, To, Amount, Grid, BuildingId?, Position), "BuildingBroken" (To, BuildingId), "Down" (From?, To),
	-- "Fell" (From?, To), "Back" (To), "RoundStart", "RoundEnd" (To = winner,
	-- Reason? when it was won in another way than by points),
	-- "Warn" (From, To, Reason = the move, Seconds until it lands): a big blow is coming for a player, see BattleSim.BigBlow
	From: number?,
	To: number?,
	Amount: number?,
	Grid: string?, -- key of GridConfig.Grids
	District: DistrictId?, -- no longer sent
	BuildingId: number?,
	Reason: string?,
	Look: string?,
	Start: Vector3?,
	Velocity: Vector3?,
	Gravity: number?,
	Seconds: number?,
	Position: Vector3?,
}

return nil
