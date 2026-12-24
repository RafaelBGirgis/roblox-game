--!strict
-- Festivals are recipes made of what the body does. Players find them by trying things; the town book only hints.
-- A festival starts when every sensor in `Need` has held for HoldSeconds while a working Town Square stands. It then
-- runs for its Seconds, or until the body breaks the mood (Speed over 0.3 or a quake), and can come back after a rest.
export type Festival = {
	Name: string,
	Hint: string,
	Story: string, -- the legend it leaves the first time
	Need: { [string]: number }, -- sensor → least value; Still = StillSeconds; Night and Friend = 1
	Building: string?, -- a working one of these must stand as well as the square
	HoldSeconds: number,
	Seconds: number,
	Mood: number, -- added to the mood target while it runs
	Reward: { [string]: number }, -- resources, each time
	Order: number,
}

local FestivalConfig: { [string]: Festival } = {
	QuietFeast = {
		Name = "Quiet Feast",
		Hint = "Sit in the sun and don't move a muscle.",
		Story = "The Quiet Feast: we ate so softly the giant fell asleep.",
		Need = { Sun = 0.5, Still = 6 },
		HoldSeconds = 4,
		Seconds = 40,
		Mood = 0.2,
		Reward = { Food = 25 },
		Order = 1,
	},
	RainDance = {
		Name = "Rain Dance",
		Hint = "Stand still where it pours.",
		Story = "The Rain Dance: nobody stayed dry, nobody minded.",
		Need = { Rain = 0.5, Still = 5 },
		HoldSeconds = 4,
		Seconds = 40,
		Mood = 0.2,
		Reward = { Water = 40 },
		Order = 2,
	},
	LanternNight = {
		Name = "Lantern Night",
		Hint = "Be very still after dark.",
		Story = "Lantern Night: we could see the whole island from your ear.",
		Need = { Night = 1, Still = 8 },
		HoldSeconds = 4,
		Seconds = 50,
		Mood = 0.25,
		Reward = { Wood = 20 },
		Order = 3,
	},
	SnowDay = {
		Name = "Snow Day",
		Hint = "Rest at the very top of the mountain.",
		Story = "Snow Day: school was cancelled by avalanche of children.",
		Need = { Cold = 0.8, Still = 6 },
		HoldSeconds = 4,
		Seconds = 45,
		Mood = 0.25,
		Reward = { Ore = 20 },
		Order = 4,
	},
	Regatta = {
		Name = "Bathtub Regatta",
		Hint = "Float in the lake without hurrying.",
		Story = "The Bathtub Regatta was won by the baker. Again.",
		Need = { Submerged = 0.4, Still = 4 },
		HoldSeconds = 4,
		Seconds = 45,
		Mood = 0.25,
		Reward = { Food = 30 },
		Order = 5,
	},
	TwoTowns = {
		Name = "Two Towns Fair",
		Hint = "Rest beside a friend, in the dark.",
		Story = "The Two Towns Fair: we swapped mayors for an evening.",
		Need = { Friend = 1, Night = 1, Still = 6 },
		HoldSeconds = 5,
		Seconds = 60,
		Mood = 0.3,
		Reward = { Wood = 25, Ore = 15 },
		Order = 6,
	},
	HearthNight = {
		Name = "Hearth Night",
		Hint = "Rest in the snow after dark, singing inside.",
		Story = "Hearth Night: snow outside, soup inside, and your heart kept time.",
		Need = { Cold = 0.5, Night = 1, Still = 6 },
		Building = "EchoHall",
		HoldSeconds = 4,
		Seconds = 50,
		Mood = 0.3,
		Reward = { Food = 30, Ore = 15 },
		Order = 7,
	},
}

for _, festival in FestivalConfig do
	table.freeze(festival)
end

return table.freeze(FestivalConfig)
