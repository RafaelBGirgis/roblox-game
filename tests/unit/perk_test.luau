--!nonstrict
-- PerkConfig.Value in src/shared/Config/PerkConfig.luau
return function(t)
	local test, expect = t.test, t.expect
	local PerkConfig = t.load("Config/PerkConfig")

	test("Value: missing perks table is 0", function()
		expect(PerkConfig.Value(nil, "Haggler")).toBe(0)
		expect(PerkConfig.Value(nil, "GreenStart")).toBe(0)
	end)

	test("Value: perk the player has not bought is 0", function()
		expect(PerkConfig.Value({}, "Haggler")).toBe(0)
		expect(PerkConfig.Value({ RichStart = 3 }, "Haggler")).toBe(0)
		expect(PerkConfig.Value({ Haggler = 0 }, "Haggler")).toBe(0)
	end)

	test("Value: unknown perk id is 0, even with a stored level", function()
		expect(PerkConfig.Value({ Haggler = 2 }, "NoSuchPerk")).toBe(0)
		expect(PerkConfig.Value({ NoSuchPerk = 3 }, "NoSuchPerk")).toBe(0)
		expect(PerkConfig.Value(nil, "NoSuchPerk")).toBe(0)
	end)

	test("Value: PerLevel x level", function()
		expect(PerkConfig.Value({ Haggler = 1 }, "Haggler")).toBeNear(0.08)
		expect(PerkConfig.Value({ Haggler = 2 }, "Haggler")).toBeNear(0.16)
		expect(PerkConfig.Value({ Haggler = 3 }, "Haggler")).toBeNear(0.24)
		expect(PerkConfig.Value({ RichStart = 1 }, "RichStart")).toBe(500)
		expect(PerkConfig.Value({ RichStart = 5 }, "RichStart")).toBe(2500)
		expect(PerkConfig.Value({ GreenStart = 1 }, "GreenStart")).toBe(1)
		expect(PerkConfig.Value({ GreenStart = 2 }, "GreenStart")).toBe(2)
		expect(PerkConfig.Value({ BloomBattery = 3 }, "BloomBattery")).toBeNear(0.60)
		expect(PerkConfig.Value({ Tailwind = 3 }, "Tailwind")).toBeNear(0.24)
		expect(PerkConfig.Value({ LuckySky = 2 }, "LuckySky")).toBeNear(0.40)
	end)

	test("Value: only reads the perk asked for", function()
		local perks = { Haggler = 3, RichStart = 2, GreenStart = 1 }
		expect(PerkConfig.Value(perks, "RichStart")).toBe(1000)
		expect(PerkConfig.Value(perks, "GreenStart")).toBe(1)
		expect(PerkConfig.Value(perks, "Tailwind")).toBe(0)
	end)
end
