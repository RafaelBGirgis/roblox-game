--!nonstrict
-- src/shared/Util/Format.luau
return function(t)
	local test, expect = t.test, t.expect
	local Format = t.load("Util/Format")

	test("Number: below 1,000 is shown as is", function()
		expect(Format.Number(0)).toBe("0")
		expect(Format.Number(1)).toBe("1")
		expect(Format.Number(15)).toBe("15")
		expect(Format.Number(999)).toBe("999")
	end)

	test("Number: small fractions keep one decimal", function()
		expect(Format.Number(0.5)).toBe("0.5")
		expect(Format.Number(2.5)).toBe("2.5")
		expect(Format.Number(12.75)).toBe("12.7") -- truncated, not rounded
		expect(Format.Number(999.5)).toBe("999")
		expect(Format.Number(0.05)).toBe("0")
	end)

	test("Number: thousands boundary", function()
		expect(Format.Number(1000)).toBe("1K")
		expect(Format.Number(1234)).toBe("1.23K")
		expect(Format.Number(1500)).toBe("1.5K")
		expect(Format.Number(1999)).toBe("1.99K") -- truncates
		expect(Format.Number(12345)).toBe("12.3K")
		expect(Format.Number(123456)).toBe("123K")
		expect(Format.Number(999999)).toBe("999K")
	end)

	test("Number: millions, billions and beyond", function()
		expect(Format.Number(1e6)).toBe("1M")
		expect(Format.Number(2500000)).toBe("2.5M")
		expect(Format.Number(1e9)).toBe("1B")
		expect(Format.Number(1.5e9)).toBe("1.5B")
		expect(Format.Number(1e12)).toBe("1T")
		expect(Format.Number(1e15)).toBe("1Qa")
		expect(Format.Number(1e18)).toBe("1Qi")
		expect(Format.Number(1e21)).toBe("1000Qi") -- no suffix past Qi
	end)

	test("Number: negatives and NaN", function()
		expect(Format.Number(-15)).toBe("-15")
		expect(Format.Number(-1500)).toBe("-1.5K")
		expect(Format.Number(-0.5)).toBe("-0.5")
		expect(Format.Number(0 / 0)).toBe("0")
	end)

	test("Number: game values (rebirth costs, seed prices)", function()
		expect(Format.Number(50000)).toBe("50K")
		expect(Format.Number(150000)).toBe("150K")
		expect(Format.Number(450000)).toBe("450K")
		expect(Format.Number(1350000)).toBe("1.35M")
		expect(Format.Number(18000)).toBe("18K")
		expect(Format.Number(250000)).toBe("250K")
	end)

	t.test("Number: every whole number from 1,000 to 99,999 is truncated exactly", function()
		local wrong = 0
		local first = ""
		for value = 1000, 99999 do
			local want: string
			if value >= 10000 then
				local tenths = value // 100
				want = string.format("%d.%d", tenths // 10, tenths % 10)
			else
				local hundredths = value // 10
				want = string.format("%d.%02d", hundredths // 100, hundredths % 100)
			end
			want = (string.gsub(want, "0+$", ""))
			want = (string.gsub(want, "%.$", "")) .. "K"
			local got = Format.Number(value)
			if got ~= want then
				wrong += 1
				if first == "" then
					first = `first: {value} shows "{got}", want "{want}"`
				end
			end
		end
		t.check(wrong == 0, `{wrong} values wrong; {first}`)
	end)

	test("Time: minutes and seconds", function()
		expect(Format.Time(0)).toBe("0:00")
		expect(Format.Time(1)).toBe("0:01")
		expect(Format.Time(59)).toBe("0:59")
		expect(Format.Time(60)).toBe("1:00")
		expect(Format.Time(75)).toBe("1:15")
		expect(Format.Time(3599)).toBe("59:59")
	end)

	test("Time: hours", function()
		expect(Format.Time(3600)).toBe("1:00:00")
		expect(Format.Time(3725)).toBe("1:02:05")
		expect(Format.Time(7200)).toBe("2:00:00")
		expect(Format.Time(360000)).toBe("100:00:00")
	end)

	test("Time: negative clamps to zero, fractions round up", function()
		expect(Format.Time(-1)).toBe("0:00")
		expect(Format.Time(-5000)).toBe("0:00")
		expect(Format.Time(0.2)).toBe("0:01")
		expect(Format.Time(59.5)).toBe("1:00")
		expect(Format.Time(3599.1)).toBe("1:00:00")
	end)
end
