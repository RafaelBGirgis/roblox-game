--!strict
-- Rock that players pack onto their golem. Every part grows by itself, level by level, so that each golem gets its own
-- shape; the land and the caves on it keep their places. Level 0 is a new golem. The numbers behind it: Shared/Mass.
export type Part = {
	Name: string,
	Text: string,
	Gives: "Hit" | "Steady" | "Courage" | "Dash",
	PerLevel: number, -- share added per level
	Order: number,
	Shelves: string?, -- what the shelves in its rock are called together (GridConfig, Pack)
}

local ARM = "Hits harder"
local LEG = "Harder to push over"

local MassConfig = {
	MostLevel = 8, -- of each part
	-- Level n + 1 costs Stone * Growth ^ n, rounded; taking a level off again gives this share of its price back
	Stone = 20,
	Growth = 1.3,
	GiveBack = 0.5,
	-- What each level of any part takes from the golem's speed: a full-grown heap of rock keeps 86 percent
	SlowPerLevel = 0.003,
	-- The meshes of the rock (art/golem/mass.py) have their full size at the last level. At this share of it they would just
	-- vanish inside the body; each level makes them bigger by the same step.
	SizeAtNone = 0.68,
	Parts = {
		LeftArm = { Name = "Left arm", Text = ARM, Gives = "Hit", PerLevel = 0.015, Order = 1, Shelves = "Left cliffs" },
		RightArm = {
			Name = "Right arm",
			Text = ARM,
			Gives = "Hit",
			PerLevel = 0.015,
			Order = 2,
			Shelves = "Right cliffs",
		},
		LeftLeg = { Name = "Left leg", Text = LEG, Gives = "Steady", PerLevel = 0.03, Order = 3 },
		RightLeg = { Name = "Right leg", Text = LEG, Gives = "Steady", PerLevel = 0.03, Order = 4 },
		Belly = { Name = "Belly", Text = "More health", Gives = "Courage", PerLevel = 0.025, Order = 5 },
		Head = { Name = "Head", Text = "Charges further", Gives = "Dash", PerLevel = 0.03, Order = 6 },
		Back = {
			Name = "Back",
			Text = "More health",
			Gives = "Courage",
			PerLevel = 0.015,
			Order = 7,
			Shelves = "Back cliffs",
		},
	} :: { [string]: Part },
}

return table.freeze(MassConfig)
