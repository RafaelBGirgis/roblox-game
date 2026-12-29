--!strict
-- Walking by itself: a golem goes to a spot chosen on the map without its player's hand (WalkService finds the way,
-- WalkController walks it). Studs and seconds; "units" are multiplied by the golem's scale.
local WalkConfig = {
	-- Finding the way (Shared/World/WalkRoute)
	Cell = 24, -- squares of land that are looked at
	SteepMost = 1.1, -- rise over run a golem gets up; full-grown ones got stuck where 1.6 was let through
	SteepFrom = 0.7, -- from here on it would rather go a long way round
	Pocket = 80, -- free ground of fewer squares than this, with no way out, is no place to go to
	-- What a stud of the way counts as: roads are liked, slopes and water are gone round where that is not far
	RoadWeight = 0.6,
	SlopeWeight = 2.5, -- more for each 1 of slope
	SteepWeight = 2, -- more for each 1 over SteepFrom
	WadeWeight = 1.8, -- water up to the hips
	SwimWeight = 4,
	LedgeUnits = 1.8, -- a wall in the ground, no higher than its hips, it steps onto
	WadeUnits = 2,
	-- How eagerly it searches straight for the goal. With 1 the ways are the best there are, but the longest take three
	-- times as long to find
	Guess = 1.8,
	-- The box a body bumps with, over the ground: half its width (at least LeastHalf, or thin walls slip between two looks),
	-- from what it steps over to its crown
	HalfUnits = 1,
	LeastHalf = 6.5,
	StepUnits = 1.4,
	HeightUnits = 5.2,
	GoalReach = 200, -- as far from the chosen spot it looks for free ground
	GoalStep = 8,
	NearBetter = 40, -- a way that ends short of the goal must bring the golem at least this much nearer
	MostNodes = 90000,
	MistRoom = 14, -- kept from shut land
	BodyRoom = 1.1, -- units, between the middles of two golems for each of their scales
	StraightMost = 260, -- the longest piece without a corner
	BudgetSeconds = 0.004, -- of one server frame

	-- Walking it
	AheadUnits = 1.2, -- it aims for a point of the way this far ahead, plus Ahead
	Ahead = 8,
	StopUnits = 0.9, -- a golem comes to rest over about this way (HeftConfig)
	OffWay = 90, -- further from the way than this it looks for a new one
	TakeOverSeconds = 0.15, -- the player's own hand for so long ends the walk
	JumpAway = 150, -- moved this far in one frame: into the golem and out again, or a teleport
	AwaySeconds = 3, -- not back by then: it was a teleport, and the walk is over
	StuckSeconds = 3, -- without getting StuckStuds further
	StuckStuds = 5,
	MostTries = 4, -- new ways in a row, without getting TryStuds further, before it gives up
	TryStuds = 80,
	AnswerSeconds = 25, -- longest wait for the server's way
	HudSeconds = 0.25,
	-- The time left: it makes about this share of its speed on the way (measured in Studio), until it has walked for longer
	-- than PaceSeconds and its own pace counts more
	PaceShare = 0.78,
	PaceSeconds = 20,
}

return table.freeze(WalkConfig)
