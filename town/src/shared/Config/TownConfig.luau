--!strict
-- Tuning for the town simulation (Sim/TownSim). Rates are per second.
local TownConfig = {
	StepSeconds = 0.5, -- simulation step on the server
	SendSeconds = 1, -- how often states go to clients

	StartPopulation = 2,
	StartResources = { Water = 15, Food = 15, Wood = 30, Ore = 0 },
	BaseCapacity = { Water = 30, Food = 30, Wood = 60, Ore = 30 },

	WaterPerPerson = 0.012,
	FoodPerPerson = 0.01,
	GatherRate = 2.5, -- Wood or Ore while standing at a grove or outcrop
	TradeRate = 0.4, -- of the scarcest good while a bridge is open

	ArrivalSeconds = 7, -- one person per this many seconds when there is room, food, water and good mood
	LeaveSeconds = 14, -- one person leaves per this many seconds when mood is under LeaveMood
	LeaveMood = 0.2,
	MinPopulation = 2, -- they never all leave
	MoodSpeed = 0.05, -- how fast mood moves to its target

	-- Quakes come from hard landings, and a little from running
	QuakeFrom = 0.25, -- impacts under this do nothing
	QuakeDamage = 0.45, -- health lost by a Fragile = 1 building at impact 1
	RunShake = 0.0, -- running alone never breaks anything; it feeds windmills
	QuakeCooldown = 1.2,
	BrokenBelow = 0.35,
	RepairWoodShare = 0.3, -- share of the wood cost for a full repair
	SelfRepair = 0.01, -- health regained while the body is still for RestSeconds
	RestSeconds = 5,

	-- Flood
	FloodFromRain = 0.035, -- once every barrel is full
	FloodDrain = 0.03, -- when it is not raining
	FloodDamageAbove = 0.6,
	FloodDamage = 0.012,

	-- Growing. Scale multiplies a normal avatar; population needed for each tier.
	Tiers = {
		{ Population = 0, Scale = 4, Name = "Camp" },
		{ Population = 12, Scale = 4.6, Name = "Hamlet" },
		{ Population = 26, Scale = 5.3, Name = "Village" },
		{ Population = 48, Scale = 6.1, Name = "Town" },
		{ Population = 80, Scale = 7, Name = "City" },
	},
	CultureFrom = 60, -- points before a town has a culture of its own
	MaxLegends = 12,
}

return table.freeze(TownConfig)
