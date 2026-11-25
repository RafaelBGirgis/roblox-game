--!strict
-- Daily quests. Each UTC day every player gets QuestsPerDay quests picked from Pool (seeded by day +
-- UserId, so it's stable across servers). Stats are counted by the services that do the action.
-- Coin rewards (and "Earn" goals) scale with the player's rebirth multiplier.
export type Stat = "Plant" | "Harvest" | "Sell" | "Place" | "Earn" | "Mutation"

export type Quest = {
	Id: string,
	Text: string, -- "{goal}" is replaced with the goal
	Stat: Stat,
	Goal: number,
	Reward: number,
	ScaleGoal: boolean?, -- multiply Goal by the rebirth multiplier (coin goals)
}

local QuestConfig = {
	QuestsPerDay = 3,
	RerollsPerDay = 1,
	Pool = table.freeze({
		table.freeze({ Id = "Plant5", Text = "Plant {goal} seeds", Stat = "Plant", Goal = 5, Reward = 150 }),
		table.freeze({ Id = "Plant15", Text = "Plant {goal} seeds", Stat = "Plant", Goal = 15, Reward = 450 }),
		table.freeze({ Id = "Harvest5", Text = "Harvest {goal} Sprouts", Stat = "Harvest", Goal = 5, Reward = 200 }),
		table.freeze({ Id = "Harvest15", Text = "Harvest {goal} Sprouts", Stat = "Harvest", Goal = 15, Reward = 550 }),
		table.freeze({ Id = "Sell3", Text = "Sell {goal} Sprouts", Stat = "Sell", Goal = 3, Reward = 150 }),
		table.freeze({ Id = "Sell10", Text = "Sell {goal} Sprouts", Stat = "Sell", Goal = 10, Reward = 400 }),
		table.freeze({
			Id = "Place3",
			Text = "Place {goal} Sprouts on pedestals",
			Stat = "Place",
			Goal = 3,
			Reward = 150,
		}),
		table.freeze({
			Id = "Earn1k",
			Text = "Earn {goal} coins",
			Stat = "Earn",
			Goal = 1_000,
			Reward = 300,
			ScaleGoal = true,
		}),
		table.freeze({
			Id = "Earn10k",
			Text = "Earn {goal} coins",
			Stat = "Earn",
			Goal = 10_000,
			Reward = 1_200,
			ScaleGoal = true,
		}),
		table.freeze({ Id = "Mutation1", Text = "Grow a mutated Sprout", Stat = "Mutation", Goal = 1, Reward = 600 }),
	}) :: { Quest },
}

return table.freeze(QuestConfig)
