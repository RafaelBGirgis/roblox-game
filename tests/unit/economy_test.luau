--!nonstrict
-- src/shared/Economy.luau. Expected values are worked out by hand from the config files and written
-- as literals, so a config change that moves a number shows up here as a failure to look at.
return function(t)
	local test, expect, utc = t.test, t.expect, t.utc
	local Economy = t.load("Economy")
	local SeedConfig = t.load("Config/SeedConfig")
	local SeasonConfig = t.load("Config/SeasonConfig")
	local UpgradeConfig = t.load("Config/UpgradeConfig")
	local PerkConfig = t.load("Config/PerkConfig")

	local function sprout(seedId: string, mutation: string?)
		return { Id = "test", SeedId = seedId, Mutation = mutation }
	end
	local function upgrades(soil: number, pedestals: number)
		return { Soil = soil, Pedestals = pedestals, Growth = 0, Sprite = 0 }
	end

	test("MutationMultiplier: none, each mutation, unknown", function()
		expect(Economy.MutationMultiplier(nil)).toBe(1)
		expect(Economy.MutationMultiplier("Rainy")).toBe(1.5)
		expect(Economy.MutationMultiplier("Frostbitten")).toBe(2)
		expect(Economy.MutationMultiplier("Gilded")).toBe(5)
		expect(Economy.MutationMultiplier("Starlit")).toBe(10)
		expect(Economy.MutationMultiplier("NotAMutation")).toBe(1)
	end)

	test("SproutIncome: seed income x mutation", function()
		expect(Economy.SproutIncome(sprout("Puffbud"))).toBe(0.5)
		expect(Economy.SproutIncome(sprout("Cloudberry", "Rainy"))).toBe(9) -- 6 x 1.5
		expect(Economy.SproutIncome(sprout("Sunpetal", "Gilded"))).toBe(500) -- 100 x 5
		expect(Economy.SproutIncome(sprout("CometCore", "Starlit"))).toBe(9000) -- 900 x 10
		expect(Economy.SproutIncome(sprout("Frostberry", "Frostbitten"))).toBe(64) -- 32 x 2
		expect(Economy.SproutIncome(sprout("NoSuchSeed", "Gilded"))).toBe(0)
	end)

	test("SproutSellPrice: 80% of the seed price, floored", function()
		expect(Economy.SproutSellPrice(sprout("Puffbud"))).toBe(8) -- 10 x 0.8
		expect(Economy.SproutSellPrice(sprout("Mossling"))).toBe(20) -- 25 x 0.8
		expect(Economy.SproutSellPrice(sprout("Cloudberry"))).toBe(400)
		expect(Economy.SproutSellPrice(sprout("CometCore"))).toBe(200000)
		expect(Economy.SproutSellPrice(sprout("NoSuchSeed"))).toBe(0)
	end)

	test("SproutSellPrice: mutation multiplies the price", function()
		expect(Economy.SproutSellPrice(sprout("Puffbud", "Rainy"))).toBe(12) -- 8 x 1.5
		expect(Economy.SproutSellPrice(sprout("Mossling", "Rainy"))).toBe(30)
		expect(Economy.SproutSellPrice(sprout("Cloudberry", "Frostbitten"))).toBe(800)
		expect(Economy.SproutSellPrice(sprout("Cloudberry", "Gilded"))).toBe(2000)
		expect(Economy.SproutSellPrice(sprout("Cloudberry", "Starlit"))).toBe(4000)
		expect(Economy.SproutSellPrice(sprout("Cloudberry", "NotAMutation"))).toBe(400)
	end)

	test("SproutSellPrice: Haggler perk adds 8% per level (levels 0-3)", function()
		expect(Economy.SproutSellPrice(sprout("Cloudberry"), nil)).toBe(400)
		expect(Economy.SproutSellPrice(sprout("Cloudberry"), {})).toBe(400)
		expect(Economy.SproutSellPrice(sprout("Cloudberry"), { Haggler = 0 })).toBe(400)
		expect(Economy.SproutSellPrice(sprout("Cloudberry"), { Haggler = 1 })).toBe(432) -- 400 x 1.08
		expect(Economy.SproutSellPrice(sprout("Cloudberry"), { Haggler = 3 })).toBe(496) -- 400 x 1.24
		expect(Economy.SproutSellPrice(sprout("Sunpetal"), { Haggler = 2 })).toBe(16704) -- 14,400 x 1.16
		-- floors: Puffbud 8 x 1.08 = 8.64, 8 x 1.16 = 9.28, 8 x 1.24 = 9.92
		expect(Economy.SproutSellPrice(sprout("Puffbud"), { Haggler = 1 })).toBe(8)
		expect(Economy.SproutSellPrice(sprout("Puffbud"), { Haggler = 2 })).toBe(9)
		expect(Economy.SproutSellPrice(sprout("Puffbud"), { Haggler = 3 })).toBe(9)
		-- stacks with a mutation: 3000 x 0.8 x 5 x 1.24
		expect(Economy.SproutSellPrice(sprout("Thunderleaf", "Gilded"), { Haggler = 3 })).toBe(14880)
		-- other perks do not affect it
		expect(Economy.SproutSellPrice(sprout("Cloudberry"), { RichStart = 5, LuckySky = 3 })).toBe(400)
	end)

	t.test("SproutSellPrice: Haggler level 2 pays the exact price (every seed x mutation x level 0-3)", function()
		expect(Economy.SproutSellPrice(sprout("Cloudberry"), { Haggler = 2 })).toBe(464) -- 400 x 1.16
		expect(Economy.SproutSellPrice(sprout("Thunderleaf", "Gilded"), { Haggler = 2 })).toBe(13920) -- 12,000 x 1.16
		-- price x 0.8 x mult x (1 + 0.08L) = price x 8 x (2 x mult) x (100 + 8L) / 2000, without float error
		local doubled = { Normal = 2, Rainy = 3, Frostbitten = 4, Gilded = 10, Starlit = 20 }
		for _, seedId in SeedConfig.Order do
			for mutation, m2 in doubled do
				for level = 0, 3 do
					local record = sprout(seedId, if mutation == "Normal" then nil else mutation)
					local want = (SeedConfig.ById[seedId].Price * 8 * m2 * (100 + 8 * level)) // 2000
					local label = `{seedId} {mutation} Haggler {level}`
					expect(Economy.SproutSellPrice(record, { Haggler = level }), label).toBe(want)
				end
			end
		end
	end)

	test("SproutSellPrice: is within 1 coin of the exact price for every seed x mutation x Haggler level", function()
		local doubled = { Normal = 2, Rainy = 3, Frostbitten = 4, Gilded = 10, Starlit = 20 }
		for _, seedId in SeedConfig.Order do
			for mutation, m2 in doubled do
				for level = 0, 3 do
					local record = sprout(seedId, if mutation == "Normal" then nil else mutation)
					local want = (SeedConfig.ById[seedId].Price * 8 * m2 * (100 + 8 * level)) // 2000
					local got = Economy.SproutSellPrice(record, { Haggler = level })
					t.check(
						got == want or got == want - 1,
						`{seedId} {mutation} Haggler {level}: got {got}, exact {want}`
					)
				end
			end
		end
	end)

	test("SproutSellPrice: a plain Sprout always sells below its seed price, even with max Haggler", function()
		-- Guards the rule in the comments on Economy.SproutSellPrice and PerkConfig: 0.8 x 1.24 = 0.992 < 1,
		-- otherwise buy-plant-sell is a risk-free coin loop.
		local maxLevel = PerkConfig.ById.Haggler.MaxLevel
		expect(maxLevel).toBe(3)
		for _, seedId in SeedConfig.Order do
			local price = SeedConfig.ById[seedId].Price
			for level = 0, maxLevel do
				local sell = Economy.SproutSellPrice(sprout(seedId), { Haggler = level })
				t.check(sell < price, `{seedId} costs {price} but sells for {sell} at Haggler {level}`)
			end
		end
	end)

	test("RebirthCost: 50,000 x 3^rebirths", function()
		expect(Economy.RebirthCost(0)).toBe(50000)
		expect(Economy.RebirthCost(1)).toBe(150000)
		expect(Economy.RebirthCost(2)).toBe(450000)
		expect(Economy.RebirthCost(3)).toBe(1350000)
		expect(Economy.RebirthCost(4)).toBe(4050000)
	end)

	test("RebirthMultiplier: +50% per rebirth", function()
		expect(Economy.RebirthMultiplier(0)).toBe(1)
		expect(Economy.RebirthMultiplier(1)).toBe(1.5)
		expect(Economy.RebirthMultiplier(2)).toBe(2)
		expect(Economy.RebirthMultiplier(3)).toBe(2.5)
		expect(Economy.RebirthMultiplier(10)).toBe(6)
	end)

	test("UpgradeCost: next level's price, nil when maxed or unknown", function()
		expect(Economy.UpgradeCost("Soil", 0)).toBe(100)
		expect(Economy.UpgradeCost("Soil", 7)).toBe(75000)
		expect(Economy.UpgradeCost("Soil", 8)).toBeNil()
		expect(Economy.UpgradeCost("Pedestals", 0)).toBe(150)
		expect(Economy.UpgradeCost("Growth", 4)).toBe(150000)
		expect(Economy.UpgradeCost("Growth", 5)).toBeNil()
		expect(Economy.UpgradeCost("Sprite", 0)).toBe(2000)
		expect(Economy.UpgradeCost("Sprite", 1)).toBeNil()
		expect(Economy.UpgradeCost("NoSuchUpgrade", 0)).toBeNil()
	end)

	test("GrowSeconds: 10% faster per growth level, floored", function()
		expect(Economy.GrowSeconds("Puffbud", 0)).toBe(15)
		expect(Economy.GrowSeconds("Puffbud", 1)).toBe(13) -- 13.5
		expect(Economy.GrowSeconds("Puffbud", 2)).toBe(12)
		expect(Economy.GrowSeconds("Puffbud", 3)).toBe(10) -- 10.5
		expect(Economy.GrowSeconds("Puffbud", 4)).toBe(9)
		expect(Economy.GrowSeconds("Puffbud", 5)).toBe(7) -- 7.5
		expect(Economy.GrowSeconds("Cloudberry", 0)).toBe(80)
		expect(Economy.GrowSeconds("Cloudberry", 1)).toBe(72)
		expect(Economy.GrowSeconds("Cloudberry", 5)).toBe(40)
		expect(Economy.GrowSeconds("CometCore", 5)).toBe(300)
		expect(Economy.GrowSeconds("NoSuchSeed", 0)).toBe(math.huge)
	end)

	test("GrowSeconds: never below 1 second", function()
		expect(Economy.GrowSeconds("Puffbud", 10)).toBe(1)
		expect(Economy.GrowSeconds("Puffbud", 25)).toBe(1)
	end)

	t.test("GrowSeconds: matches exact arithmetic for every seed at growth levels 0-5", function()
		local wrong = {}
		for _, seedId in SeedConfig.Order do
			for level = 0, 5 do
				local want = math.max(1, (SeedConfig.ById[seedId].GrowSeconds * (10 - level)) // 10)
				local got = Economy.GrowSeconds(seedId, level)
				if got ~= want then
					table.insert(wrong, `{seedId} L{level}: got {got}, exact {want}`)
				end
			end
		end
		t.check(#wrong == 0, table.concat(wrong, "; "))
	end)

	test("UnlockedSoil: base 4 + soil upgrades", function()
		expect(Economy.UnlockedSoil(upgrades(0, 0))).toBe(4)
		expect(Economy.UnlockedSoil(upgrades(1, 0))).toBe(5)
		expect(Economy.UnlockedSoil(upgrades(5, 0))).toBe(9)
		expect(Economy.UnlockedSoil(upgrades(8, 0))).toBe(12)
		expect(Economy.UnlockedSoil(upgrades(3, 8), {})).toBe(7) -- pedestal upgrades don't count
	end)

	test("UnlockedSoil: GreenStart perk adds tiles, capped at TotalSoil (12)", function()
		expect(UpgradeConfig.TotalSoil).toBe(12)
		expect(Economy.UnlockedSoil(upgrades(0, 0), { GreenStart = 1 })).toBe(5)
		expect(Economy.UnlockedSoil(upgrades(0, 0), { GreenStart = 2 })).toBe(6)
		expect(Economy.UnlockedSoil(upgrades(6, 0), { GreenStart = 2 })).toBe(12)
		expect(Economy.UnlockedSoil(upgrades(7, 0), { GreenStart = 2 })).toBe(12) -- 13 capped
		expect(Economy.UnlockedSoil(upgrades(8, 0), { GreenStart = 2 })).toBe(12) -- 14 capped
		expect(Economy.UnlockedSoil(upgrades(8, 0), { GreenStart = 1 })).toBe(12)
		expect(Economy.UnlockedSoil(upgrades(2, 0), { Haggler = 3 })).toBe(6) -- other perks ignored
	end)

	test("IsPedestalUnlocked: 4 to start, +1 per upgrade up to 12", function()
		expect(Economy.IsPedestalUnlocked(1, upgrades(0, 0), false)).toBe(true)
		expect(Economy.IsPedestalUnlocked(4, upgrades(0, 0), false)).toBe(true)
		expect(Economy.IsPedestalUnlocked(5, upgrades(0, 0), false)).toBe(false)
		expect(Economy.IsPedestalUnlocked(5, upgrades(0, 1), false)).toBe(true)
		expect(Economy.IsPedestalUnlocked(6, upgrades(0, 1), false)).toBe(false)
		expect(Economy.IsPedestalUnlocked(12, upgrades(0, 7), false)).toBe(false)
		expect(Economy.IsPedestalUnlocked(12, upgrades(0, 8), false)).toBe(true)
		expect(Economy.IsPedestalUnlocked(5, upgrades(8, 0), false)).toBe(false) -- soil upgrades don't count
	end)

	test("IsPedestalUnlocked: 13-16 need the pass, nothing past 16", function()
		expect(Economy.IsPedestalUnlocked(13, upgrades(0, 8), false)).toBe(false)
		expect(Economy.IsPedestalUnlocked(16, upgrades(0, 8), false)).toBe(false)
		expect(Economy.IsPedestalUnlocked(13, upgrades(0, 8), true)).toBe(true)
		expect(Economy.IsPedestalUnlocked(16, upgrades(0, 8), true)).toBe(true)
		expect(Economy.IsPedestalUnlocked(17, upgrades(0, 8), true)).toBe(false)
		-- the pass pedestals do not depend on upgrades, and the pass does not unlock upgrade pedestals
		expect(Economy.IsPedestalUnlocked(13, upgrades(0, 0), true)).toBe(true)
		expect(Economy.IsPedestalUnlocked(5, upgrades(0, 0), true)).toBe(false)
		-- an out-of-range upgrade level cannot reach the pass pedestals
		expect(Economy.IsPedestalUnlocked(13, upgrades(0, 50), false)).toBe(false)
	end)

	test("IndexKey", function()
		expect(Economy.IndexKey("Puffbud", nil)).toBe("Puffbud|Normal")
		expect(Economy.IndexKey("Puffbud", "Gilded")).toBe("Puffbud|Gilded")
		expect(Economy.IndexKey("CometCore", "Starlit")).toBe("CometCore|Starlit")
	end)

	test("DayNumber: UTC day boundaries", function()
		expect(Economy.DayNumber(0)).toBe(0)
		expect(Economy.DayNumber(86399)).toBe(0)
		expect(Economy.DayNumber(86400)).toBe(1)
		expect(Economy.DayNumber(utc(2026, 11, 26, 23, 59, 59))).toBe(20783)
		expect(Economy.DayNumber(utc(2026, 11, 27, 0, 0, 0))).toBe(20784)
	end)

	-- Each seasonal seed: last second before the window, first second, last second, first second after.
	local windows = {
		{ Seed = "MaplePuff", Before = { 10, 31 }, First = { 11, 1 }, Last = { 11, 30 }, After = { 12, 1 } },
		{ Seed = "Blossomling", Before = { 3, 19 }, First = { 3, 20 }, Last = { 4, 30 }, After = { 5, 1 } },
		{ Seed = "SunburstMelon", Before = { 6, 20 }, First = { 6, 21 }, Last = { 8, 31 }, After = { 9, 1 } },
		{ Seed = "Frostberry", Before = { 11, 30 }, First = { 12, 1 }, Last = { 1, 7 }, After = { 1, 8 } },
	}
	for _, w in windows do
		test(`SeedInSeason: {w.Seed} window edges`, function()
			for _, year in { 2026, 2027, 2028 } do
				local label = `{w.Seed} {year}`
				expect(
					Economy.SeedInSeason(w.Seed, utc(year, w.Before[1], w.Before[2], 23, 59, 59)),
					label .. " before"
				).toBe(false)
				expect(Economy.SeedInSeason(w.Seed, utc(year, w.First[1], w.First[2], 0, 0, 0)), label .. " first").toBe(
					true
				)
				expect(Economy.SeedInSeason(w.Seed, utc(year, w.Last[1], w.Last[2], 23, 59, 59)), label .. " last").toBe(
					true
				)
				expect(Economy.SeedInSeason(w.Seed, utc(year, w.After[1], w.After[2], 0, 0, 0)), label .. " after").toBe(
					false
				)
			end
		end)
	end

	test("SeedInSeason: Frostberry wraps from December into January", function()
		expect(Economy.SeedInSeason("Frostberry", utc(2026, 12, 15, 12))).toBe(true)
		expect(Economy.SeedInSeason("Frostberry", utc(2026, 12, 31, 23, 59, 59))).toBe(true)
		expect(Economy.SeedInSeason("Frostberry", utc(2027, 1, 1, 0, 0, 0))).toBe(true)
		expect(Economy.SeedInSeason("Frostberry", utc(2027, 1, 7, 12))).toBe(true)
		expect(Economy.SeedInSeason("Frostberry", utc(2027, 1, 8, 0, 0, 0))).toBe(false)
		expect(Economy.SeedInSeason("Frostberry", utc(2027, 2, 1))).toBe(false)
		expect(Economy.SeedInSeason("Frostberry", utc(2027, 7, 1))).toBe(false)
		expect(Economy.SeedInSeason("Frostberry", utc(2027, 11, 30, 23, 59, 59))).toBe(false)
	end)

	test("SeedInSeason: mid-window and far outside", function()
		expect(Economy.SeedInSeason("MaplePuff", utc(2026, 11, 15))).toBe(true)
		expect(Economy.SeedInSeason("MaplePuff", utc(2026, 5, 15))).toBe(false)
		expect(Economy.SeedInSeason("Blossomling", utc(2026, 3, 31))).toBe(true)
		expect(Economy.SeedInSeason("Blossomling", utc(2026, 4, 1))).toBe(true)
		expect(Economy.SeedInSeason("Blossomling", utc(2026, 3, 1))).toBe(false)
		expect(Economy.SeedInSeason("SunburstMelon", utc(2026, 7, 4))).toBe(true)
		expect(Economy.SeedInSeason("SunburstMelon", utc(2026, 6, 1))).toBe(false)
		expect(Economy.SeedInSeason("SunburstMelon", utc(2026, 8, 1))).toBe(true)
	end)

	test("SeedInSeason: non-seasonal seeds are always in season, unknown seeds never", function()
		for _, when in { utc(2026, 1, 1), utc(2026, 6, 30), utc(2026, 12, 31, 23, 59, 59) } do
			expect(Economy.SeedInSeason("Puffbud", when)).toBe(true)
			expect(Economy.SeedInSeason("CometCore", when)).toBe(true)
			expect(Economy.SeedInSeason("NoSuchSeed", when)).toBe(false)
		end
	end)

	test("SeasonEndsAt: 23:59:59 UTC on the window's last day", function()
		-- literals from Python's calendar.timegm
		expect(Economy.SeasonEndsAt("MaplePuff", utc(2026, 11, 1, 0, 0, 0))).toBe(1796083199) -- 2026-11-30 23:59:59
		expect(Economy.SeasonEndsAt("MaplePuff", utc(2026, 11, 30, 23, 59, 59))).toBe(1796083199)
		expect(Economy.SeasonEndsAt("Blossomling", utc(2026, 3, 25))).toBe(1777593599) -- 2026-04-30 23:59:59
		expect(Economy.SeasonEndsAt("SunburstMelon", utc(2026, 7, 4))).toBe(1788220799) -- 2026-08-31 23:59:59
	end)

	test("SeasonEndsAt: Frostberry in December ends next January; in January ends the same year", function()
		expect(Economy.SeasonEndsAt("Frostberry", utc(2026, 12, 1, 0, 0, 0))).toBe(1799366399) -- 2027-01-07 23:59:59
		expect(Economy.SeasonEndsAt("Frostberry", utc(2026, 12, 31, 23, 59, 59))).toBe(1799366399)
		expect(Economy.SeasonEndsAt("Frostberry", utc(2027, 1, 1, 0, 0, 0))).toBe(1799366399)
		expect(Economy.SeasonEndsAt("Frostberry", utc(2027, 1, 7, 23, 59, 59))).toBe(1799366399)
		expect(Economy.SeasonEndsAt("Frostberry", utc(2027, 12, 20))).toBe(1830902399) -- 2028-01-07 23:59:59
	end)

	test("SeasonEndsAt: nil when out of season, not seasonal, or unknown", function()
		expect(Economy.SeasonEndsAt("MaplePuff", utc(2026, 12, 1, 0, 0, 0))).toBeNil()
		expect(Economy.SeasonEndsAt("Frostberry", utc(2027, 1, 8, 0, 0, 0))).toBeNil()
		expect(Economy.SeasonEndsAt("Puffbud", utc(2026, 11, 15))).toBeNil()
		expect(Economy.SeasonEndsAt("NoSuchSeed", utc(2026, 11, 15))).toBeNil()
	end)

	test("SeasonEndsAt: is never in the past and the seed is still in season at that second", function()
		for _, seedId in { "MaplePuff", "Frostberry", "Blossomling", "SunburstMelon" } do
			for day = 0, 3 * 366 do
				local now = utc(2026, 1, 1, 6, 30, 0) + day * 86400
				local ends = Economy.SeasonEndsAt(seedId, now)
				if Economy.SeedInSeason(seedId, now) then
					local label = `{seedId} at {now}`
					t.check(ends ~= nil, label .. ": in season but no end time")
					t.check(ends >= now, label .. ": ends in the past")
					t.check(ends - now <= 73 * 86400, label .. ": ends more than 73 days away")
					expect(Economy.SeedInSeason(seedId, ends), label .. " at end").toBe(true)
					expect(Economy.SeedInSeason(seedId, ends + 1), label .. " after end").toBe(false)
				else
					expect(ends, `{seedId} at {now}`).toBeNil()
				end
			end
		end
	end)

	test("ActiveSeasonEvent: the right event on sample dates", function()
		local function idAt(...): string?
			local event = Economy.ActiveSeasonEvent(utc(...))
			return if event then event.Id else nil
		end
		expect(idAt(2026, 11, 1, 0, 0, 0)).toBe("HarvestWinds")
		expect(idAt(2026, 11, 26)).toBe("HarvestWinds")
		expect(idAt(2026, 11, 30, 23, 59, 59)).toBe("HarvestWinds")
		expect(idAt(2026, 12, 1, 0, 0, 0)).toBe("Frostfall")
		expect(idAt(2026, 12, 25)).toBe("Frostfall")
		expect(idAt(2027, 1, 7, 23, 59, 59)).toBe("Frostfall")
		expect(idAt(2027, 1, 8, 0, 0, 0)).toBeNil()
		expect(idAt(2027, 2, 14)).toBeNil()
		expect(idAt(2027, 3, 19, 23, 59, 59)).toBeNil()
		expect(idAt(2027, 3, 20, 0, 0, 0)).toBe("BlossomBreeze")
		expect(idAt(2027, 4, 30, 23, 59, 59)).toBe("BlossomBreeze")
		expect(idAt(2027, 5, 1, 0, 0, 0)).toBeNil()
		expect(idAt(2027, 6, 21, 0, 0, 0)).toBe("Sunburst")
		expect(idAt(2027, 7, 4)).toBe("Sunburst")
		expect(idAt(2027, 8, 31, 23, 59, 59)).toBe("Sunburst")
		expect(idAt(2027, 9, 1, 0, 0, 0)).toBeNil()
		expect(idAt(2027, 10, 31, 23, 59, 59)).toBeNil()
	end)

	test("ActiveSeasonEvent: never two events at once, every day of 2026-2028", function()
		local daysWithEvent = { [2026] = 0, [2027] = 0, [2028] = 0 }
		for year = 2026, 2028 do
			local daysInYear = if year % 4 == 0 then 366 else 365
			for day = 0, daysInYear - 1 do
				for _, hour in { 0, 12, 23 } do
					local now = utc(year, 1, 1, hour, 59, 59) + day * 86400
					local running = {}
					for _, event in SeasonConfig.List do
						if Economy.SeedInSeason(event.SeedId, now) then
							table.insert(running, event.Id)
						end
					end
					t.check(#running <= 1, `unix {now}: overlapping events {table.concat(running, ", ")}`)
					local active = Economy.ActiveSeasonEvent(now)
					expect(if active then active.Id else nil, `unix {now}`).toBe(running[1])
				end
				if Economy.ActiveSeasonEvent(utc(year, 1, 1, 12) + day * 86400) then
					daysWithEvent[year] += 1
				end
			end
		end
		-- Nov 1-30 (30) + Dec 1-Jan 7 (38) + Mar 20-Apr 30 (42) + Jun 21-Aug 31 (72) = 182; no window has Feb 29
		expect(daysWithEvent[2026]).toBe(182)
		expect(daysWithEvent[2027]).toBe(182)
		expect(daysWithEvent[2028]).toBe(182)
	end)
end
