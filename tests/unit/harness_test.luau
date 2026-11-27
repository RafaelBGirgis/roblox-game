--!nonstrict
-- Checks the harness itself: the fake DateTime against known Unix times (worked out with Python's
-- calendar.timegm) and against the CLI's own os.date, the fake Color3, and the module loader.
return function(t)
	local test, expect = t.test, t.expect
	local DateTime, Color3 = t.DateTime, t.Color3

	test("DateTime.fromUniversalTime matches known Unix timestamps", function()
		expect(DateTime.fromUniversalTime(1970, 1, 1, 0, 0, 0).UnixTimestamp).toBe(0)
		expect(DateTime.fromUniversalTime(2000, 2, 29, 12, 0, 0).UnixTimestamp).toBe(951825600)
		expect(DateTime.fromUniversalTime(2026, 11, 30, 23, 59, 59).UnixTimestamp).toBe(1796083199)
		expect(DateTime.fromUniversalTime(2027, 1, 7, 23, 59, 59).UnixTimestamp).toBe(1799366399)
		expect(DateTime.fromUniversalTime(2028, 2, 29, 0, 0, 0).UnixTimestamp).toBe(1835395200)
	end)

	test("DateTime:ToUniversalTime splits a timestamp into UTC fields", function()
		local d = DateTime.fromUnixTimestamp(1796083199):ToUniversalTime()
		expect(d.Year).toBe(2026)
		expect(d.Month).toBe(11)
		expect(d.Day).toBe(30)
		expect(d.Hour).toBe(23)
		expect(d.Minute).toBe(59)
		expect(d.Second).toBe(59)
		local leap = DateTime.fromUnixTimestamp(951825600):ToUniversalTime()
		expect(leap.Month).toBe(2)
		expect(leap.Day).toBe(29)
		expect(leap.Hour).toBe(12)
	end)

	test("DateTime agrees with os.date for every day from 2024 to 2032 (and round-trips)", function()
		local start = t.utc(2024, 1, 1, 13, 7, 9)
		for i = 0, 9 * 366 do
			local unix = start + i * 86400
			local mine = DateTime.fromUnixTimestamp(unix):ToUniversalTime()
			local ref = os.date("!*t", unix)
			local label = `unix {unix}`
			expect(mine.Year, label).toBe(ref.year)
			expect(mine.Month, label).toBe(ref.month)
			expect(mine.Day, label).toBe(ref.day)
			expect(mine.Hour, label).toBe(ref.hour)
			expect(mine.Minute, label).toBe(ref.min)
			expect(mine.Second, label).toBe(ref.sec)
			expect(t.utc(mine.Year, mine.Month, mine.Day, mine.Hour, mine.Minute, mine.Second), label).toBe(unix)
		end
	end)

	test("Color3.fromRGB / new / Lerp", function()
		local c = Color3.fromRGB(255, 0, 51)
		expect(c.R).toBe(1)
		expect(c.G).toBe(0)
		expect(c.B).toBeNear(0.2)
		local mid = Color3.new(0, 0, 0):Lerp(Color3.new(1, 0.5, 0), 0.5)
		expect(mid.R).toBeNear(0.5)
		expect(mid.G).toBeNear(0.25)
		expect(mid.B).toBe(0)
	end)

	test("loader: require is cached and script.Parent mirrors the Rojo tree", function()
		local seedA = t.load("Config/SeedConfig")
		local seedB = t.load("Config/SeedConfig")
		expect(seedA == seedB).toBe(true)
		-- Economy must see the same SeedConfig table through `require(script.Parent.Config.SeedConfig)`.
		local Economy = t.load("Economy")
		expect(Economy.SproutIncome({ Id = "x", SeedId = "Puffbud" })).toBe(seedA.ById.Puffbud.Income)
		expect(table.isfrozen(Economy)).toBe(true)
	end)

	test("loader: a missing module is an error, not a silent nil", function()
		local ok = pcall(t.load, "Config/NoSuchConfig")
		expect(ok).toBe(false)
	end)
end
