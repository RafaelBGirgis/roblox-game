--!nonstrict
-- Ledges in the packed rock: when they open, what they cost and give, saving.
return function(h)
	local KingdomSim = h.load("Sim/KingdomSim")
	local KingdomPatch = h.load("KingdomPatch")
	local Cliffs = h.load("Cliffs")
	local CliffConfig = h.load("Config/CliffConfig")
	local GoodsConfig = h.load("Config/GoodsConfig")
	local MassConfig = h.load("Config/MassConfig")
	local expect, test, check = h.expect, h.test, h.check

	local function fresh(levels)
		local state = KingdomSim.new(1, "Test")
		state.Mass = levels or {}
		for good in GoodsConfig do
			state.Goods[good], state.Limits[good] = 500, 1000
		end
		return state
	end

	test("cliffs: more rock opens more ledges, never fewer", function()
		for part, every in CliffConfig.LevelsPerLedge do
			check(MassConfig.Parts[part], `{part} is no part`)
			check(MassConfig.MostLevel % every == 0, `{part}: the last level opens nothing`)
			for level = 0, MassConfig.MostLevel do
				expect(Cliffs.Open(part, level)).toBe(level // every)
			end
		end
		expect(Cliffs.Open("Head", 8)).toBe(0)
	end)

	test("cliffs: a price that a first store can hold, and goods that exist", function()
		local first = KingdomSim.new(1, "Test")
		for kind, config in CliffConfig.Kinds do
			for good, amount in config.Cost do
				check(GoodsConfig[good] and amount <= first.Limits[good], `{kind}: {good}`)
			end
			check(config.Makes == nil or GoodsConfig[config.Makes.Good], kind)
		end
	end)

	test("cliffs: settled ledge by ledge, cleared from the last one, for some of the price", function()
		local state = fresh({ Belly = 4 })
		local settlers = state.Homes.Settlers
		local wood = state.Goods.Wood
		check(KingdomSim.SettleCliff(state, "Belly", "Homes"))
		expect(state.Goods.Wood).toBe(wood - CliffConfig.Kinds.Homes.Cost.Wood)
		expect(state.Homes.Settlers).toBe(settlers + CliffConfig.Kinds.Homes.Beds)
		check(KingdomSim.SettleCliff(state, "Belly", "Garden"))
		expect(state.Cliffs).toEqual({ Belly = { "Homes", "Garden" } })
		expect((KingdomSim.SettleCliff(state, "Belly", "Quarry"))).toBe(false)
		check(KingdomSim.SettleCliff(state, "Belly"))
		check(KingdomSim.SettleCliff(state, "Belly"))
		expect(state.Cliffs).toEqual({})
		expect((KingdomSim.SettleCliff(state, "Belly"))).toBe(false)
		expect(state.Homes.Settlers).toBe(settlers)
		check(state.Goods.Wood < wood, "building and clearing must never earn wood")
	end)

	test("cliffs: refused without rock, without wood, on the head and for no such thing", function()
		local state = fresh({ LeftArm = 1, Head = 8 })
		state.Goods.Wood = 1
		for _, case in { { "RightArm", "Homes" }, { "LeftArm", "Homes" }, { "Head", "Homes" }, { "LeftArm", "Castle" } } do
			local done, reason = KingdomSim.SettleCliff(state, case[1], case[2])
			expect(done).toBe(false)
			check(#reason > 5, "no reason")
		end
		expect(state.Cliffs).toEqual({})
	end)

	test("cliffs: rock with somebody on its ledge stays", function()
		local state = fresh({ Belly = 3 })
		check(KingdomSim.SettleCliff(state, "Belly", "Homes"))
		check(KingdomSim.PackMass(state, "Belly", false)) -- the ledge opened at level 2
		expect((KingdomSim.PackMass(state, "Belly", false))).toBe(false)
		expect(state.Mass.Belly).toBe(2)
		check(KingdomSim.SettleCliff(state, "Belly"))
		check(KingdomSim.PackMass(state, "Belly", false))
	end)

	test("cliffs: gardens and quarries make what they say", function()
		local state = fresh({ Belly = 6 })
		for _, kind in { "Garden", "Quarry", "Quarry" } do
			check(KingdomSim.SettleCliff(state, "Belly", kind))
		end
		expect(Cliffs.Makes(state.Cliffs)).toEqual({ Mushrooms = 5, Stone = 8 })
	end)

	test("cliffs: saved, and nonsense in a save is dropped", function()
		local state = fresh({ LeftLeg = 4, Belly = 2 })
		KingdomSim.SettleCliff(state, "LeftLeg", "Homes")
		KingdomSim.SettleCliff(state, "LeftLeg", "Quarry")
		local data = KingdomSim.Export(state)
		expect(KingdomSim.Import(data, 1, "Test").Cliffs).toEqual({ LeftLeg = { "Homes", "Quarry" } })
		data.State.Cliffs = {
			LeftLeg = { "Homes", "Castle", "Homes" },
			Belly = { "Garden", "Garden", "Garden" },
			LeftArm = { "Homes" }, -- the arms have shelves instead
			RightLeg = { "Homes" },
			Tail = { "Homes" },
			Head = 4,
		}
		expect(KingdomSim.Import(data, 1, "Test").Cliffs).toEqual({ LeftLeg = { "Homes" }, Belly = { "Garden" } })
		data.State.Cliffs = nil -- a save from before there were any
		expect(KingdomSim.Import(data, 1, "Test").Cliffs).toEqual({})
	end)

	test("cliffs: others hear of it", function()
		local state = fresh({ Belly = 2 })
		local base = KingdomPatch.Base(state, "Theirs", 0)
		KingdomSim.SettleCliff(state, "Belly", "Homes")
		expect(KingdomPatch.Diff(base, state, 100).Cliffs).toEqual({ Belly = { "Homes" } })
	end)
end
