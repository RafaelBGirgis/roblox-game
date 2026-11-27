--!nonstrict
-- Cross-checks between the config modules in src/shared/Config: ids that must exist elsewhere, unique
-- ids, and totals that two places must agree on.
return function(t)
	local test, expect, check = t.test, t.expect, t.check
	local GameConfig = t.load("Config/GameConfig")
	local SeedConfig = t.load("Config/SeedConfig")
	local MutationConfig = t.load("Config/MutationConfig")
	local UpgradeConfig = t.load("Config/UpgradeConfig")
	local PerkConfig = t.load("Config/PerkConfig")
	local SeasonConfig = t.load("Config/SeasonConfig")
	local RarityConfig = t.load("Config/RarityConfig")
	local RewardConfig = t.load("Config/RewardConfig")
	local WeatherConfig = t.load("Config/WeatherConfig")
	local QuestConfig = t.load("Config/QuestConfig")
	local AchievementConfig = t.load("Config/AchievementConfig")
	local Types = t.load("Types")

	local function count(dictionary): number
		local n = 0
		for _ in dictionary do
			n += 1
		end
		return n
	end

	local function expectUniqueIds(list, what: string)
		local seen = {}
		for index, entry in list do
			check(type(entry.Id) == "string" and entry.Id ~= "", `{what} #{index} has no Id`)
			check(not seen[entry.Id], `{what} Id "{entry.Id}" is used twice`)
			seen[entry.Id] = true
		end
	end

	local seasonalSeeds = {}
	for seedId, seed in SeedConfig.ById do
		if seed.Season then
			seasonalSeeds[seedId] = true
		end
	end

	test("Types module loads and returns a table", function()
		expect(type(Types)).toBe("table")
	end)

	-- Seeds ------------------------------------------------------------------------------------------
	test("SeedConfig: 16 seeds; every Order entry exists in ById and matches its key", function()
		expect(#SeedConfig.Order).toBe(16)
		expect(count(SeedConfig.ById)).toBe(16)
		local seen = {}
		for _, seedId in SeedConfig.Order do
			local seed = SeedConfig.ById[seedId]
			check(seed ~= nil, `Order has "{seedId}" which is not in ById`)
			expect(seed.Id, seedId).toBe(seedId)
			check(not seen[seedId], `"{seedId}" is in Order twice`)
			seen[seedId] = true
		end
	end)

	test("SeedConfig: every seed has a known rarity", function()
		for _, seedId in SeedConfig.Order do
			local rarity = SeedConfig.ById[seedId].Rarity
			check(RarityConfig[rarity] ~= nil, `{seedId} has unknown rarity "{rarity}"`)
		end
	end)

	test("SeedConfig: Order is cheapest first, from Puffbud (10) to Comet Core (250,000)", function()
		expect(SeedConfig.Order[1]).toBe("Puffbud")
		expect(SeedConfig.Order[16]).toBe("CometCore")
		for i = 2, #SeedConfig.Order do
			local previous, current = SeedConfig.ById[SeedConfig.Order[i - 1]], SeedConfig.ById[SeedConfig.Order[i]]
			check(previous.Price <= current.Price, `{previous.Id} ({previous.Price}) is before {current.Id}`)
		end
	end)

	test("SeedConfig: prices, grow times and incomes are positive; price and grow time are whole", function()
		for _, seedId in SeedConfig.Order do
			local seed = SeedConfig.ById[seedId]
			check(seed.Price > 0 and seed.Price % 1 == 0, `{seedId} Price {seed.Price}`)
			check(seed.GrowSeconds > 0 and seed.GrowSeconds % 1 == 0, `{seedId} GrowSeconds {seed.GrowSeconds}`)
			check(seed.Income > 0, `{seedId} Income {seed.Income}`)
			check(seed.DisplayName ~= "", `{seedId} DisplayName`)
		end
	end)

	test("SeedConfig: season windows are real calendar dates", function()
		local daysIn = { 31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
		expect(count(seasonalSeeds)).toBe(4)
		for seedId in seasonalSeeds do
			local season = SeedConfig.ById[seedId].Season
			for _, pair in { { season.FromMonth, season.FromDay }, { season.ToMonth, season.ToDay } } do
				local month, day = pair[1], pair[2]
				check(month >= 1 and month <= 12 and month % 1 == 0, `{seedId} month {month}`)
				check(day >= 1 and day <= daysIn[month] and day % 1 == 0, `{seedId} day {month}/{day}`)
			end
		end
	end)

	test("SeedConfig: every rarity has at least one always-available seed", function()
		local has = {}
		for _, seed in SeedConfig.ById do
			if seed.Season == nil then
				has[seed.Rarity] = true
			end
		end
		for rarity in RarityConfig do
			check(has[rarity], `no non-seasonal seed of rarity {rarity}`)
		end
	end)

	-- Rarities ---------------------------------------------------------------------------------------
	test("RarityConfig: 6 tiers, Name matches key, Order is 1-6 without repeats, sane stock numbers", function()
		expect(count(RarityConfig)).toBe(6)
		local orders = {}
		for key, rarity in RarityConfig do
			expect(rarity.Name, key).toBe(key)
			check(orders[rarity.Order] == nil, `Order {rarity.Order} used by {key} and {orders[rarity.Order]}`)
			orders[rarity.Order] = key
			check(rarity.StockChance > 0 and rarity.StockChance <= 1, `{key} StockChance`)
			check(rarity.StockMin >= 1 and rarity.StockMin <= rarity.StockMax, `{key} StockMin/StockMax`)
		end
		expect(#orders).toBe(6)
		expect(orders[1]).toBe("Common")
		expect(orders[6]).toBe("Mythic")
	end)

	-- Mutations --------------------------------------------------------------------------------------
	test("MutationConfig: Id matches key and every multiplier is above 1", function()
		expect(count(MutationConfig)).toBe(4)
		for key, mutation in MutationConfig do
			expect(mutation.Id, key).toBe(key)
			check(mutation.Multiplier > 1, `{key} Multiplier {mutation.Multiplier}`)
		end
	end)

	test("Mutation ids used elsewhere exist (weather, graft weights)", function()
		for weatherId, weather in WeatherConfig.Types do
			expect(weather.Id, weatherId).toBe(weatherId)
			check(MutationConfig[weather.Mutation] ~= nil, `weather {weatherId} -> unknown mutation {weather.Mutation}`)
			check(weather.ChancePerRoll > 0 and weather.ChancePerRoll <= 1, `weather {weatherId} ChancePerRoll`)
			check(weather.Weight > 0 and weather.DurationSeconds > 0, `weather {weatherId} Weight/Duration`)
		end
		for mutationId, weight in GameConfig.GraftWeights do
			check(MutationConfig[mutationId] ~= nil, `GraftWeights has unknown mutation {mutationId}`)
			check(weight > 0, `GraftWeights.{mutationId}`)
		end
	end)

	test("GameConfig: grafting 3 plain Sprouts is worth about 1.9x one Sprout, as the comment says", function()
		local totalWeight, weighted = 0, 0
		for mutationId, weight in GameConfig.GraftWeights do
			totalWeight += weight
			weighted += weight * MutationConfig[mutationId].Multiplier
		end
		expect(totalWeight).toBe(100)
		expect(weighted / totalWeight).toBeNear(1.94, 1e-9) -- (70x1.5 + 22x2 + 7x5 + 1x10) / 100
		check(weighted / totalWeight < GameConfig.GraftInputCount, "grafting must not be worth more than its inputs")
	end)

	-- Seasons ----------------------------------------------------------------------------------------
	test("SeasonConfig: unique ids; each event's SeedId is a seasonal seed and BoostMutation exists", function()
		expectUniqueIds(SeasonConfig.List, "season event")
		expect(#SeasonConfig.List).toBe(4)
		for _, event in SeasonConfig.List do
			check(SeedConfig.ById[event.SeedId] ~= nil, `{event.Id}: seed {event.SeedId} does not exist`)
			check(seasonalSeeds[event.SeedId], `{event.Id}: seed {event.SeedId} has no Season window`)
			check(MutationConfig[event.BoostMutation] ~= nil, `{event.Id}: unknown mutation {event.BoostMutation}`)
			check(event.BoostMultiplier >= 1, `{event.Id}: BoostMultiplier`)
			check(#event.ParticleColors >= 1, `{event.Id}: ParticleColors`)
			expect(SeasonConfig.ById[event.Id] == event, event.Id).toBe(true)
		end
	end)

	test("SeasonConfig: every seasonal seed is featured by exactly one event", function()
		local featured = {}
		for _, event in SeasonConfig.List do
			check(featured[event.SeedId] == nil, `{event.SeedId} is featured by two events`)
			featured[event.SeedId] = event.Id
		end
		for seedId in seasonalSeeds do
			check(featured[seedId] ~= nil, `seasonal seed {seedId} has no event`)
		end
	end)

	-- Quests / achievements --------------------------------------------------------------------------
	test("QuestConfig: unique ids, positive goals and rewards, enough quests for a day plus a reroll", function()
		expectUniqueIds(QuestConfig.Pool, "quest")
		expect(#QuestConfig.Pool).toBe(14)
		check(#QuestConfig.Pool >= QuestConfig.QuestsPerDay + QuestConfig.RerollsPerDay, "pool too small")
		for _, quest in QuestConfig.Pool do
			check(quest.Goal >= 1 and quest.Goal % 1 == 0, `{quest.Id} Goal`)
			check(quest.Reward > 0, `{quest.Id} Reward`)
			check(
				quest.Goal == 1 or string.find(quest.Text, "{goal}", 1, true) ~= nil,
				`{quest.Id} text lacks the goal`
			)
		end
	end)

	test("QuestConfig: every Stat is one of the declared stats", function()
		local stats = {
			Plant = true,
			Harvest = true,
			Sell = true,
			Place = true,
			Earn = true,
			Mutation = true,
			Race = true,
			Graft = true,
			Rings = true,
		}
		for _, quest in QuestConfig.Pool do
			check(stats[quest.Stat], `{quest.Id} has unknown Stat {quest.Stat}`)
		end
	end)

	test("AchievementConfig: unique ids, ById matches List, goals positive", function()
		expectUniqueIds(AchievementConfig.List, "achievement")
		expect(#AchievementConfig.List).toBe(23)
		expect(count(AchievementConfig.ById)).toBe(23)
		for _, achievement in AchievementConfig.List do
			expect(AchievementConfig.ById[achievement.Id] == achievement, achievement.Id).toBe(true)
			check(achievement.Goal >= 1, `{achievement.Id} Goal`)
			check(achievement.Reward >= 0, `{achievement.Id} Reward`)
			check(achievement.Title ~= "", `{achievement.Id} Title`)
		end
	end)

	test("AchievementConfig: the number in each description equals its Goal", function()
		for _, achievement in AchievementConfig.List do
			local digits = string.match(achievement.Description, "%d[%d,]*")
			if digits then
				local stated = tonumber((string.gsub(digits, ",", "")))
				expect(stated, `{achievement.Id} "{achievement.Description}"`).toBe(achievement.Goal)
			else
				-- "Harvest your first Sprout." / "Rebirth once." / "Grab a falling comet."
				expect(achievement.Goal, `{achievement.Id} "{achievement.Description}"`).toBe(1)
			end
		end
	end)

	test("AchievementConfig: every Derived stat is used by an achievement", function()
		local used = {}
		for _, achievement in AchievementConfig.List do
			used[achievement.Stat] = true
		end
		for stat in AchievementConfig.Derived do
			check(used[stat], `Derived stat {stat} is not used`)
		end
	end)

	-- Sprout Index -----------------------------------------------------------------------------------
	test("Index: variants are Normal plus exactly the mutations in MutationConfig", function()
		local variants = RewardConfig.IndexVariants
		expect(variants[1]).toBe("Normal")
		expect(#variants).toBe(count(MutationConfig) + 1)
		local seen = {}
		for i = 2, #variants do
			check(MutationConfig[variants[i]] ~= nil, `IndexVariants has unknown mutation {variants[i]}`)
			check(not seen[variants[i]], `IndexVariants repeats {variants[i]}`)
			seen[variants[i]] = true
		end
	end)

	test("Index: 16 seeds x 5 variants = 80 entries, and IndexCount achievement goals fit in it", function()
		local total = #SeedConfig.Order * #RewardConfig.IndexVariants
		expect(total).toBe(80)
		local indexAchievements = 0
		for _, achievement in AchievementConfig.List do
			if achievement.Stat == "IndexCount" then
				indexAchievements += 1
				check(achievement.Goal <= total, `{achievement.Id} needs {achievement.Goal} of {total} entries`)
			end
		end
		expect(indexAchievements).toBe(2) -- Collector (20) and Completionist (60)
		-- Without any seasonal seed there are 12 x 5 = 60 entries, exactly the Completionist goal.
		expect((#SeedConfig.Order - count(seasonalSeeds)) * #RewardConfig.IndexVariants).toBe(60)
		expect(AchievementConfig.ById.Completionist.Goal).toBe(60)
	end)

	-- Perks ------------------------------------------------------------------------------------------
	test("PerkConfig: unique ids; Cost, MaxLevel and PerLevel positive; ById matches List", function()
		expectUniqueIds(PerkConfig.List, "perk")
		expect(#PerkConfig.List).toBe(6)
		for _, perk in PerkConfig.List do
			check(perk.Cost > 0 and perk.Cost % 1 == 0, `{perk.Id} Cost {perk.Cost}`)
			check(perk.MaxLevel > 0 and perk.MaxLevel % 1 == 0, `{perk.Id} MaxLevel {perk.MaxLevel}`)
			check(perk.PerLevel > 0, `{perk.Id} PerLevel`)
			check(string.find(perk.Description, "{value}", 1, true) ~= nil, `{perk.Id} description lacks the value`)
			check(perk.Unit == "%" or perk.Unit == "coins" or perk.Unit == "tiles", `{perk.Id} Unit {perk.Unit}`)
			expect(PerkConfig.ById[perk.Id] == perk, perk.Id).toBe(true)
		end
		check(PerkConfig.StarTokensPerRebirth >= 1, "StarTokensPerRebirth")
	end)

	test("PerkConfig: buying everything costs 24 Star Tokens", function()
		local tokens = 0
		for _, perk in PerkConfig.List do
			tokens += perk.Cost * perk.MaxLevel
		end
		expect(tokens).toBe(24) -- 5 + 4 + 3 + 3 + 3 + 6
	end)

	-- Upgrades ---------------------------------------------------------------------------------------
	test("UpgradeConfig: Order lists every upgrade once; costs are positive and rising", function()
		expect(#UpgradeConfig.Order).toBe(count(UpgradeConfig.Upgrades))
		for _, upgradeId in UpgradeConfig.Order do
			local upgrade = UpgradeConfig.Upgrades[upgradeId]
			check(upgrade ~= nil, `Order has unknown upgrade {upgradeId}`)
			expect(upgrade.Id, upgradeId).toBe(upgradeId)
			check(#upgrade.Costs >= 1, `{upgradeId} has no levels`)
			for level, cost in upgrade.Costs do
				check(cost > 0, `{upgradeId} level {level} cost`)
				check(level == 1 or cost > upgrade.Costs[level - 1], `{upgradeId} level {level} is not dearer`)
			end
		end
	end)

	test("UpgradeConfig: max levels reach exactly the tiles and pedestals that are built", function()
		expect(UpgradeConfig.BaseSoil + #UpgradeConfig.Upgrades.Soil.Costs).toBe(UpgradeConfig.TotalSoil) -- 4 + 8 = 12
		expect(UpgradeConfig.BasePedestals + #UpgradeConfig.Upgrades.Pedestals.Costs).toBe(
			UpgradeConfig.TotalPedestals - UpgradeConfig.PassPedestals
		) -- 4 + 8 = 16 - 4
		-- max growth level must leave a positive grow time: 5 x 10% = 50%
		check(#UpgradeConfig.Upgrades.Growth.Costs * UpgradeConfig.GrowthPercentPerLevel < 1, "growth reaches 100%")
		expect(#UpgradeConfig.Upgrades.Growth.Costs).toBe(5)
	end)

	-- Rewards / misc ids -----------------------------------------------------------------------------
	test(
		"Seed ids used in GameConfig.StartingSeeds and RewardConfig.DailyRewards exist and are not seasonal",
		function()
			for seedId, amount in GameConfig.StartingSeeds do
				check(SeedConfig.ById[seedId] ~= nil, `StartingSeeds has unknown seed {seedId}`)
				check(not seasonalSeeds[seedId], `StartingSeeds has seasonal seed {seedId}`)
				check(amount >= 1, `StartingSeeds.{seedId}`)
			end
			expect(#RewardConfig.DailyRewards).toBe(7)
			for day, reward in RewardConfig.DailyRewards do
				check(reward.Coins ~= nil or reward.Seeds ~= nil, `daily reward {day} gives nothing`)
				check(reward.Coins == nil or reward.Coins > 0, `daily reward {day} Coins`)
				for seedId, amount in reward.Seeds or {} do
					check(SeedConfig.ById[seedId] ~= nil, `daily reward {day} has unknown seed {seedId}`)
					check(not seasonalSeeds[seedId], `daily reward {day} has seasonal seed {seedId}`)
					check(amount >= 1, `daily reward {day} {seedId} amount`)
				end
			end
		end
	)

	test("Rarity ids used in GameConfig weights exist and have a seed to give", function()
		local hasSeed = {}
		for _, seed in SeedConfig.ById do
			if seed.Season == nil then
				hasSeed[seed.Rarity] = true
			end
		end
		for name, weights in
			{
				CometRarityWeights = GameConfig.CometRarityWeights,
				MerchantSpecialWeights = GameConfig.MerchantSpecialWeights,
			}
		do
			local total = 0
			for rarity, weight in weights do
				check(RarityConfig[rarity] ~= nil, `{name} has unknown rarity {rarity}`)
				check(hasSeed[rarity], `{name}: no seed of rarity {rarity}`)
				check(weight > 0, `{name}.{rarity}`)
				total += weight
			end
			expect(total, name).toBe(100)
		end
	end)

	test("GameConfig: economy constants the tests above rely on", function()
		expect(GameConfig.SellPriceFraction).toBe(0.8)
		expect(GameConfig.RebirthBaseCost).toBe(50000)
		expect(GameConfig.RebirthCostGrowth).toBe(3)
		expect(GameConfig.RebirthMultiplierStep).toBe(0.5)
		check(GameConfig.SellPriceFraction < 1, "plain Sprouts must sell below seed price")
		check(GameConfig.MinPlotsPerServer <= GameConfig.MaxPlotsPerServer, "plot range")
		check(GameConfig.CometIntervalMin <= GameConfig.CometIntervalMax, "comet interval range")
		check(WeatherConfig.ClearSecondsMin <= WeatherConfig.ClearSecondsMax, "clear weather range")
	end)
end
