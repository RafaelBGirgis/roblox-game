--!strict
-- Tuning for the town simulation (Sim/TownSim). Rates are per second.
local TownConfig = {
	StepSeconds = 0.5, -- simulation step on the server
	SendSeconds = 1, -- how often states go to clients

	StartPopulation = 2,
	StartResources = { Water = 15, Food = 15, Wood = 30, Ore = 0 },
	BaseCapacity = { Water = 30, Food = 30, Wood = 60, Ore = 30 },

	WaterPerPerson = 0.016,
	FoodPerPerson = 0.014,
	BareRainRate = 0.3, -- water caught in cups and hats when no rain barrel works, so nobody is ever stuck
	HeartAtRest = 0.25, -- how fast the heart beats while the body stands still; 1 = at a full run
	GatherRate = 2.5, -- Wood or Ore while standing at a grove or outcrop
	TradeRate = 0.4, -- of the scarcest good while a bridge is open

	-- One person per this many seconds while there is a free bed, food, water and a good mood. The mood changes the
	-- pace: this exactly at mood 0.6, 1.4 times as fast at mood 1.
	ArrivalSeconds = 25,
	LeaveSeconds = 14, -- one person leaves per this many seconds when mood is under LeaveMood
	LeaveMood = 0.2,
	MinPopulation = 2, -- they never all leave
	MoodSpeed = 0.05, -- how fast mood moves to its target
	ArrivalMood = 0.45, -- nobody new comes to a town gloomier than this

	-- What mood moves towards: Base plus or minus these, clamped to 0..1.
	Mood = {
		Base = 0.6,
		NoWater = 0.35,
		NoFood = 0.35,
		Homeless = 0.25, -- when nobody has a home; less when some have
		Damage = 0.3, -- when every building is at 0 health
		Flood = 0.35, -- at flood 1
		Rest = 0.1, -- while the body is still for RestSeconds
		MaxFromBuildings = 0.35,
		MaxFromDecor = 0.06, -- fifteen small things in the caves; more are only for looks
	},

	-- Quakes come from hard landings, and a little from running
	QuakeFrom = 0.25, -- impacts under this do nothing
	QuakeDamage = 0.3, -- health lost by a Fragile = 1 building at impact 1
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

	FloodStartAt = 0.2, -- "FloodStart" is reported here
	FloodEndAt = 0.05, -- and "FloodEnd" here

	-- Requests
	RequestGapSeconds = 3, -- pause between a finished request and the next
	RepeatGapSeconds = 20, -- extra pause before they ask for something they have asked before
	FeelAbove = 0.4, -- a sensor over this counts for "Feel:" requests

	-- Caves
	DigMostCells = 24, -- in one Dig remote
	DigSendSeconds = 0.2, -- a player who paints sees the true cave at least this far apart; others with the next step
	DigNoticeSeconds = 3, -- the reason why digging fails is told at most this often

	-- Festivals and residents
	FestivalBreakSpeed = 0.3, -- moving faster than this ends a festival; so does a quake
	FestivalRestSeconds = 150, -- before the same festival can come back
	ResidentGapSeconds = 20, -- new residents come at least this far apart

	-- Growing. Scale multiplies a normal avatar; population needed for each tier.
	Tiers = {
		{ Population = 0, Scale = 4, Name = "Camp" },
		{ Population = 8, Scale = 4.6, Name = "Hamlet" },
		{ Population = 24, Scale = 5.3, Name = "Village" },
		{ Population = 44, Scale = 6.1, Name = "Town" },
		{ Population = 70, Scale = 7, Name = "City" },
	},
	CultureFrom = 60, -- points before a town has a culture of its own
	-- Points per second at full sensor. Sun shines on everyone, so it counts for less.
	CultureRates = { Sun = 0.2, Rain = 1, Sea = 1.5, Peak = 1.2, Wind = 0.6, Rest = 0.25 },
	QuakeLegendSeconds = 120, -- at most one quake story per this many seconds
	MaxLegends = 12,
}

return table.freeze(TownConfig)
