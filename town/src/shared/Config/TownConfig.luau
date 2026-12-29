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

	-- Residents
	ResidentGapSeconds = 20, -- new residents come at least this far apart

	-- Growing. Scale multiplies a normal avatar: a new golem is about 21 studs tall, a grown one about 73. Each step is
	-- about a third bigger than the last, so that every one is seen. Population needed for each tier.
	Tiers = {
		{ Population = 0, Scale = 4, Name = "Camp" },
		{ Population = 8, Scale = 5.5, Name = "Hamlet" },
		{ Population = 24, Scale = 7.5, Name = "Village" },
		{ Population = 44, Scale = 10.5, Name = "Town" },
		{ Population = 70, Scale = 14, Name = "City" },
	},
	CultureFrom = 60, -- points before a town has a culture of its own
	-- Points per second at full sensor. Sun shines on everyone, so it counts for less.
	CultureRates = { Sun = 0.2, Rain = 1, Sea = 1.5, Peak = 1.2, Wind = 0.6, Rest = 0.25 },
	QuakeLegendSeconds = 120, -- at most one quake story per this many seconds
	MaxLegends = 12,

	-- The second version of the town (Sim/KingdomSim). Rates are per minute unless they say seconds. Of the numbers above
	-- it still uses: quakes, flood, bare rain, resting, requests, residents, culture and legends.
	Kingdom = {
		StartPeople = 2,
		StartCoins = 60,
		-- As Tiers above, by the most people that ever lived here. The body sizes are the same.
		Tiers = {
			{ People = 0, Scale = 4, Name = "Camp" },
			{ People = 12, Scale = 5.5, Name = "Hamlet" },
			{ People = 45, Scale = 7.5, Name = "Village" },
			{ People = 120, Scale = 10.5, Name = "Town" },
			{ People = 250, Scale = 14, Name = "Kingdom" },
		},

		BuildSeconds = {
			Homes = 6,
			Raw = 8,
			Workshops = 12,
			Services = 12,
			Defence = 10,
			Kingdom = 45,
			Small = 2,
		},
		RemoveShare = 0.5, -- of goods and coins; everything comes back from a building site and from a Keep
		LevelGain = 0.5, -- of its Stock, Range, Soldiers and Defence that each level above the first adds to a building
		SoldierPay = 0.5, -- coins a minute for each soldier, besides the upkeep of the barracks
		WallUpkeep = 0.05, -- coins a minute for each cell of wall
		RepairShare = 0.2, -- wood for a full repair, as a share of all the goods it cost

		-- What a stroke on the land costs per cell
		Paint = {
			Dig = {}, -- marks only; the digging itself takes time
			Unmark = {},
			Floor = { Wood = 0.25 },
			Fill = {},
			Road = { Wood = 0.5 },
			Water = {},
			Wall = { Bricks = 1 },
			Clear = {},
		},
		-- The share of its price that comes back when a road, a wall or a floor is cleared or painted over. What lay there
		-- when the golem was born costs nothing to lay again and gives nothing back.
		PaintBack = 1,
		-- How often a stroke of Fill goes over the cells again that would have walled something in (Grid.CanPaint): they
		-- may be filled once the cells behind them are
		FillPasses = 3,

		-- How fast the people dig what is marked, in cells a second
		Digging = {
			QuickCells = 40, -- the first of a new town go at this rate, whatever else
			QuickRate = 6,
			Base = 0.5, -- when everybody is busy elsewhere: after work
			PerRoot = 0.13, -- times the root of the people without other work
			ToolShare = 0.5, -- more with tools for everyone, which this many in the stores are
			ToolsForAll = 40,
			PickShare = 0.5, -- of what a level of the golem's Pick adds in the Deep
			Limb = 1.5, -- times as long in arms, legs and head, and this far from the heart
			FarCells = 30,
			Cavern = 1.3, -- times as long for every cell of a cavern (CAVERNS.md): there is more rock in the way of a room
			Least = 0.4,
			Most = 4,
			TogetherSeconds = 2, -- cells open together this far apart
			MostMarks = 600, -- in all caves
		},

		-- Weather never stops work: this share of full work is always done
		Least = {
			Sun = 0.35,
			Rain = 0.25,
			Wind = 0.4,
			Motion = 0.5,
			Heart = 0.5,
			Dark = 1,
			Water = 0,
		},
		Breeze = 0.6, -- of the district's wind while the body stands still; running brings the rest
		LooksPerStep = 3, -- after a change, so many services look anew whom they reach in one step; each look is slow
		DockCells = 3, -- painted water cells beside a dock for full work
		-- What the rock of a district gives more of
		Riches = {
			LeftArm = { Ore = 1.5 },
			RightArm = { Ore = 1.5 },
			LeftLeg = { Stone = 1.5, Coal = 1.5 },
			RightLeg = { Stone = 1.5, Coal = 1.5 },
		},
		BareRain = 12, -- water in cups and hats at full rain
		-- By hand, for each minute at such a place (Sensors.Gathering): a grove is "Wood", an outcrop "Ore"
		Gather = {
			Wood = { Wood = 40 },
			Ore = { Stone = 24, Ore = 6 },
			Fish = { Fish = 24 },
			Mushrooms = { Mushrooms = 30 },
			Grain = { Grain = 26 },
			Clay = { Clay = 20 },
			Herbs = { Herbs = 18 },
			Wool = { Wool = 18 },
			Coal = { Coal = 11 },
			Gems = { Gems = 0.8 },
		},
		Trade = 12, -- of the scarcest raw good while a bridge is open

		HelpShare = 0.5, -- how much somebody of a higher rank gets done in a simpler job
		HappyWork = { Least = 0.6, From = 0.5 }, -- work of an unhappy rank; full work from this content
		-- With a nearly empty purse, upkeep takes at most this share of the income; what is not paid slows the work.
		PoorBelow = 40,
		PoorShare = 0.7,
		UnpaidWork = 0.6,

		NeedSeconds = 12, -- how fast a need follows what is there
		Vital = { Water = 2, Food = 2 }, -- weight in content; everything else 1
		MetFrom = 0.9, -- a need met this well counts for rising
		RiseFade = 0.5, -- of the pace at which it grew, when a need is not met
		LeastPay = 0.4, -- of their coins that people pay when nothing is met

		SettleSeconds = 95, -- one person per this while a bed is free; faster with many free beds
		SettleBeds = 5, -- each this many more free beds are one person more in that time
		SettleSlowest = 0.2, -- of that pace, however sad the town
		ComeBack = 2, -- times that pace until as many live here as once did
		LeaveSeconds = 25,
		LeaveBelow = 0.3, -- content of a rank
		StayShare = 0.5, -- of the beds stay taken whatever happens
		HomelessSeconds = 90, -- one person without a bed leaves per this

		Mood = {
			Base = 0.3,
			Content = 0.45,
			Homeless = 0.2,
			Damage = 0.25,
			Flood = 0.3,
			Rest = 0.05,
			MaxFromBuildings = 0.25,
			MaxFromDecor = 0.08,
		},

		-- The castle: a rank for the Keep itself, closed walls, a closed moat, a gate with two towers, a Keep of this level
		CastleKeepLevel = 3,
		CastleTowers = 2,
		CastleRays = 32, -- directions in which an open ring is measured
		CastleCoins = 0.04, -- more coins per rank
		CastleMood = 0.01,
		CastleGifts = { 200, 300, 400, 600, 1000 }, -- coins, once for each rank

		-- Buildings and plans together. All of them come back from a save, and the save stays under SaveConfig.MostBytes
		-- (tests/big_save_test.luau); a finished kingdom has about 1,000
		MostBuildings = 5000,
		-- Buildings that are laid out now and built when the goods are there
		Planning = {
			MostPlans = 60,
			MostRow = 12, -- plots in one stroke
			Seconds = 1, -- between two plans that are built
		},

		PutOffSeconds = 240, -- a request to go somewhere that lies this long makes room for the next one
		PutOffPatience = 6, -- other requests lie this many times as long before that
		AwayCoinMinutes = 45, -- coins of so many minutes wait after a long sleep
		ImportPeople = 40, -- from a town of the first version; the others follow when there are homes
	},
}

return table.freeze(TownConfig)
