--!strict
-- Achievements. Each tracks one lifetime stat (ProfileData.Stats, or a derived value) and, when Goal is
-- reached, pays Reward coins and unlocks Title, which the player can equip to show above their head.
-- Derived stats: "IndexCount" (Sprout Index entries), "Rebirths", "Earned" (lifetime coins).
export type Achievement = {
	Id: string,
	Name: string,
	Description: string,
	Stat: string,
	Goal: number,
	Reward: number,
	Title: string,
}

local list: { Achievement } = {
	-- stylua: ignore start
	{ Id = "FirstSprout",   Name = "First Sprout",      Description = "Harvest your first Sprout.",        Stat = "Harvests",     Goal = 1,         Reward = 50,      Title = "Sprout Tender" },
	{ Id = "GreenThumb",    Name = "Green Thumb",       Description = "Harvest 100 Sprouts.",              Stat = "Harvests",     Goal = 100,       Reward = 2_000,   Title = "Green Thumb" },
	{ Id = "OrchardMaster", Name = "Orchard Master",    Description = "Harvest 1,000 Sprouts.",            Stat = "Harvests",     Goal = 1_000,     Reward = 25_000,  Title = "Orchard Master" },
	{ Id = "SkyThief",      Name = "Sky Thief",         Description = "Steal a Sprout and bring it home.", Stat = "Steals",       Goal = 1,         Reward = 300,     Title = "Sky Thief" },
	{ Id = "CloudBandit",   Name = "Cloud Bandit",      Description = "Steal 25 Sprouts.",                 Stat = "Steals",       Goal = 25,        Reward = 10_000,  Title = "Cloud Bandit" },
	{ Id = "WindRider",     Name = "Wind Rider",        Description = "Glide through 25 Wind Rings.",      Stat = "Rings",        Goal = 25,        Reward = 1_500,   Title = "Wind Rider" },
	{ Id = "StormChaser",   Name = "Storm Chaser",      Description = "Harvest 10 mutated Sprouts.",       Stat = "Mutations",    Goal = 10,        Reward = 3_000,   Title = "Storm Chaser" },
	{ Id = "CometCatcher",  Name = "Comet Catcher",     Description = "Grab a falling comet.",             Stat = "Comets",       Goal = 1,         Reward = 1_000,   Title = "Comet Catcher" },
	{ Id = "MerchantFriend",Name = "Merchant's Friend", Description = "Buy 50 seeds from the Sky Merchant.", Stat = "SeedsBought", Goal = 50,        Reward = 1_000,   Title = "Merchant's Friend" },
	{ Id = "Trader",        Name = "Trader",            Description = "Complete 5 trades.",                Stat = "Trades",       Goal = 5,         Reward = 1_500,   Title = "Trader" },
	{ Id = "Collector",     Name = "Collector",         Description = "Fill 20 Sprout Index entries.",     Stat = "IndexCount",   Goal = 20,        Reward = 5_000,   Title = "Collector" },
	{ Id = "Completionist", Name = "Completionist",     Description = "Fill 60 Sprout Index entries.",     Stat = "IndexCount",   Goal = 60,        Reward = 100_000, Title = "Completionist" },
	{ Id = "Reborn",        Name = "Reborn",            Description = "Rebirth once.",                     Stat = "Rebirths",     Goal = 1,         Reward = 0,       Title = "Reborn" },
	{ Id = "Phoenix",       Name = "Phoenix",           Description = "Rebirth 5 times.",                  Stat = "Rebirths",     Goal = 5,         Reward = 0,       Title = "Phoenix" },
	{ Id = "Prosperous",    Name = "Prosperous",        Description = "Earn 100,000 coins in total.",      Stat = "Earned",       Goal = 100_000,   Reward = 5_000,   Title = "Prosperous" },
	{ Id = "GaleForce",     Name = "Gale Force",        Description = "Hit 25 gardeners with a Gust.",     Stat = "Gusts",        Goal = 25,        Reward = 1_500,   Title = "Gale Force" },
	{ Id = "Guardian",      Name = "Guardian",          Description = "Gust 5 Sprouts back from thieves.", Stat = "Rescues",      Goal = 5,         Reward = 2_500,   Title = "Guardian" },
	{ Id = "Skyjacker",     Name = "Skyjacker",         Description = "Snatch 3 Sprouts from a thief.",    Stat = "Snatches",     Goal = 3,         Reward = 3_000,   Title = "Skyjacker" },
	{ Id = "Landscaper",    Name = "Landscaper",        Description = "Place 10 decorations.",             Stat = "Decor",        Goal = 10,        Reward = 2_000,   Title = "Landscaper" },
	{ Id = "BountyHunter",  Name = "Bounty Hunter",     Description = "Collect 5 bounties.",               Stat = "Bounties",     Goal = 5,         Reward = 3_000,   Title = "Bounty Hunter" },
	{ Id = "SkyRacer",      Name = "Sky Racer",         Description = "Finish the Sky Race 5 times.",      Stat = "Races",        Goal = 5,         Reward = 2_000,   Title = "Sky Racer" },
	{ Id = "Grafter",       Name = "Grafter",           Description = "Graft 10 Sprouts.",                 Stat = "Grafts",       Goal = 10,        Reward = 2_000,   Title = "Grafter" },
	{ Id = "WellLiked",     Name = "Well Liked",        Description = "Get 25 likes on your island.",      Stat = "Likes",        Goal = 25,        Reward = 2_500,   Title = "Island Star" },
	{ Id = "Millionaire",   Name = "Millionaire",       Description = "Earn 1,000,000 coins in total.",    Stat = "Earned",       Goal = 1_000_000, Reward = 50_000,  Title = "Millionaire" },
	-- stylua: ignore end
}

local byId: { [string]: Achievement } = {}
for _, achievement in list do
	byId[achievement.Id] = table.freeze(achievement)
end

return table.freeze({
	List = table.freeze(list),
	ById = table.freeze(byId),
	-- Stats that are computed from other data rather than counted.
	Derived = table.freeze({ IndexCount = true, Rebirths = true, Earned = true }),
})
