--!strict
-- Central tuning values. Keep all balance numbers here (or in the other Config modules), not in services.
local GameConfig = {
	-- New players
	StartingCoins = 50,
	StartingSeeds = { Puffbud = 2 } :: { [string]: number },
	-- One island per server slot (Players.MaxPlayers), clamped to this range. Players beyond the max
	-- are told the server is full.
	MinPlotsPerServer = 8,
	MaxPlotsPerServer = 16,
	MaxInventory = 120, -- harvested Sprouts a player can hold (not counting pedestals)

	-- World layout (studs). Everything floats at WorldHeight above the void.
	WorldHeight = 200,
	HubRadius = 34,
	IslandRadius = 38,
	IslandRingRadius = 165, -- minimum; grows with the island count so neighbours keep IslandGap apart
	IslandGap = 46,
	VoidDepth = 70, -- falling this far below WorldHeight sends you home
	UpdraftVelocity = 135, -- upward launch speed from updraft pads

	-- Glider
	GlideSpeed = 34,
	GlideCarrySpeed = 22,
	GlideSinkSpeed = 6,
	GlideDeployDelay = 0.25, -- seconds of free fall before the glider opens
	GlideGroundClearance = 10, -- won't deploy when ground is closer than this
	-- Wind Rings along glide routes: fly through while gliding for a burst of speed and lift.
	WindRingRadius = 7,
	WindRingBoostSeconds = 3,
	WindRingSpeedMultiplier = 1.8,
	WindRingLift = 14, -- upward velocity added when passing through
	GlideRedeploySeconds = 1.2, -- after jumping out of a glide, how long before it can open again

	-- Economy
	SellPriceFraction = 0.8, -- a Sprout sells for this × its seed price (× mutation × player multiplier)
	IncomeTickSeconds = 1,
	OfflineCapSeconds = 2 * 60 * 60,
	OfflineMinSeconds = 60,
	RebirthBaseCost = 50_000,
	RebirthCostGrowth = 3,
	RebirthMultiplierStep = 0.5, -- +50% income per rebirth

	-- Seed Stall
	RestockSeconds = 360, -- the Sky Merchant's airship brings new stock this often
	-- Sky Race: a ring course arcing around the hub, below hub level (studs are relative to the hub center).
	RaceRingCount = 14,
	RaceRadius = 62,
	RaceArcDegrees = 270,
	RaceStartAngle = 205, -- degrees around the hub where the course begins (post sits 10 deg before, clear of other E prompts)
	RaceFirstRingY = -1,
	RaceDropPerRing = 2.2, -- matches a boosted full-speed glide (6 studs/s sink at ~61 studs/s over ~22 studs)
	RaceRingRadius = 9,
	RaceTimeoutSeconds = 60,
	-- Anti-cheat: average horizontal speed between checkpoints. Fastest legit glide is ~76 studs/s
	-- (34 x 1.24 Tailwind x 1.8 ring boost); updrafts are vertical so they don't count. This per-ring cap
	-- is loose (timing jitter on short hops) and catches teleports; the whole-run floor below is the tight one.
	RaceMaxSpeed = 110,
	-- A finished run faster than course length / this speed can't be legit and isn't recorded.
	RaceFastestLegitSpeed = 80,
	RaceRewardCoins = 750,
	RaceLeaderboardStoreName = "SkyRaceBest_v1", -- OrderedDataStore of best times in centiseconds (lower = better)
	-- Gust: the wind burst used to shove others back and blow Sprouts out of thieves' hands.
	GustCooldownSeconds = 1.4,
	GustRange = 12, -- studs
	GustHeight = 14, -- max vertical gap between attacker and target
	GustConeDot = 0.25, -- how far off-centre a target may be (cosine; 0.25 is about 75 degrees each side)
	GustPointBlank = 4.5, -- inside this range the direction doesn't matter
	GustKnockback = 52, -- studs/s away from the attacker...
	GustPushSeconds = 0.25, -- ...held for this long (about 13 studs)
	GustLift = 22, -- studs/s upward
	GustWindedSeconds = 1.2, -- after being hit: no Gust, no stealing, glider closed
	GustHitImmunitySeconds = 0.8, -- a target can't be hit again for this long (no stun-locking)
	GustHubPadding = 6, -- the hub (its radius plus this) is a safe zone
	-- Bounties: each delivered steal puts a price on the thief's head (see BountyService).
	BountyFraction = 0.5, -- of the stolen Sprout's sell value
	BountyMin = 100,
	BountyMax = 50_000,
	BountyDecayPerMinute = 0.1,
	VisitorAlertCooldownSeconds = 60, -- island owners hear about each visitor at most this often
	-- Thornvine Snares: one-shot pedestal traps that foil the next steal and root the thief.
	SnareCost = 2_500,
	SnareMaxArmed = 4,
	SnareRootSeconds = 2.5,
	-- Grafting: this many identical plain Sprouts become one mutated Sprout (expected value ~1.9x of one).
	GraftInputCount = 3,
	GraftWeights = { Rainy = 70, Frostbitten = 22, Gilded = 7, Starlit = 1 } :: { [string]: number },
	-- Island likes: once per visitor per island per UTC day; the owner earns coins for the first few a day.
	LikeRewardCoins = 50,
	LikeRewardsPerDay = 10,
	MerchantDockSeconds = 50, -- how long the airship stays docked above the stall
	-- Every visit features one guaranteed Legendary+ seed (1 per player), rolled with these weights.
	MerchantSpecialWeights = { Legendary = 85, Mythic = 15 } :: { [string]: number },

	-- Stealing
	NormalWalkSpeed = 16,
	CarryWalkSpeed = 10,
	TagDistance = 6, -- another player this close to a carrier makes them drop the Sprout
	StealCooldownSeconds = 6,
	MaxCarrySpeed = 60, -- studs/s horizontally; faster than any legit movement while carrying (anti-exploit)
	CarrySpeedSlack = 8, -- extra studs allowed per check for network jitter
	InteractDistance = 16, -- max distance for remote-driven actions on a tile/pedestal
	StationReach = 25, -- how close you must be to the Seed Stall / Sell Booth to buy or sell

	-- Trading
	TradeMaxSlots = 6, -- Sprouts each side can offer
	TradeInviteSeconds = 20,
	TradeCountdownSeconds = 3, -- after both accept; any change cancels the countdown
	TradeMaxDistance = 60, -- walking further apart cancels the trade
	TradePromptHoldSeconds = 0.4,
	TradePromptDistance = 10,
	TradeInviteCooldownSeconds = 3,
	-- No trading for this long after a rebirth, so Sprouts can't be parked with a friend across the
	-- reset and handed straight back.
	TradeLockoutAfterRebirthSeconds = 10 * 60,

	-- Comet Showers: a comet crashes somewhere every so often; first to grab it wins a seed.
	CometIntervalMin = 360,
	CometIntervalMax = 600,
	CometLifetimeSeconds = 60, -- fizzles if nobody grabs it
	CometFallSeconds = 4,
	CometGrabHoldSeconds = 2,
	CometGrabRadius = 16, -- server-side distance check for the grab
	CometRarityWeights = { Rare = 60, Epic = 30, Legendary = 9, Mythic = 1 } :: { [string]: number },

	-- Shields
	-- Bloom Shield: a charge (0-100) that fills over time and from harvesting, drains while raised.
	ShieldFullDurationSeconds = 90, -- how long a full charge keeps the dome up
	ShieldMinChargeToRaise = 25,
	ShieldPassiveChargePerSecond = 0.3, -- ~5.5 min from empty to full without harvesting
	ShieldChargePerHarvest = 6,
	ShieldStartingCharge = 50,
	JoinShieldSeconds = 90, -- free protection right after joining

	-- Data
	DataStoreName = "SkyOrchard_Profiles_v1",
	AutosaveSeconds = 60,
	SessionLockSeconds = 180, -- a lock older than this is treated as abandoned
	LoadRetries = 5,
	LoadRetryDelay = 3,
	MaxStoredPurchaseIds = 50,
	PassCheckRetries = 6, -- waits 5, 10, 15... seconds between tries
	PassCheckRetryDelay = 5,
	StudioStoreSuffix = "_Studio", -- play-tests in Studio use their own stores, never players' real saves

	-- Leaderboard
	LeaderboardStoreName = "SkyOrchard_TotalEarned_v1",
	LeaderboardRefreshSeconds = 60,
	LeaderboardSize = 10,

	-- Day / night: one full day takes this long
	DayLengthSeconds = 600,

	-- Misc
	TeleportCooldownSeconds = 5,
	TutorialSeconds = 600, -- guidance covers one full round, and stops after this long even if unfinished
	TutorialPedestals = 2, -- the two starting seeds each get a pedestal
	FirstGrowSeconds = 5, -- plants ripen this fast until the first harvest, so a newcomer is never left waiting
}

return table.freeze(GameConfig)
