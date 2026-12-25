--!nonstrict
-- Rock packed onto the golem: prices, limits, saving, and what it does on Battle Isle.
return function(h)
	local KingdomSim = h.load("Sim/KingdomSim")
	local KingdomPatch = h.load("KingdomPatch")
	local BattleSim = h.load("Sim/BattleSim")
	local Mass = h.load("Mass")
	local MassConfig = h.load("Config/MassConfig")
	local expect, test, check = h.expect, h.test, h.check

	local function fresh(stone)
		local state = KingdomSim.new(1, "Test")
		state.Goods.Stone, state.Limits.Stone = stone, 100000
		return state
	end

	local function full()
		local levels = {}
		for part in MassConfig.Parts do
			levels[part] = MassConfig.MostLevel
		end
		return levels
	end

	test("mass: a level costs its stone, and taking it off gives some of it back", function()
		local state = fresh(100)
		check(KingdomSim.PackMass(state, "LeftArm", true))
		expect(state.Mass).toEqual({ LeftArm = 1 })
		expect(state.Goods.Stone).toBe(100 - Mass.Cost(0))
		check(KingdomSim.PackMass(state, "LeftArm", false))
		expect(state.Mass).toEqual({})
		expect(state.Goods.Stone).toBe(100 - Mass.Cost(0) + Mass.Refund(1))
		check(state.Goods.Stone < 100, "packing and taking off must never earn stone")
	end)

	test("mass: refused without stone, without rock, at the top and for no such part", function()
		local state = fresh(Mass.Cost(0) - 1)
		for _, case in { { "Belly", true }, { "Belly", false }, { "Tail", true } } do
			local done, reason = KingdomSim.PackMass(state, case[1], case[2])
			expect(done).toBe(false)
			check(#reason > 5, "no reason")
		end
		expect(state.Goods.Stone).toBe(Mass.Cost(0) - 1)
		state = fresh(100000)
		for _ = 1, MassConfig.MostLevel do
			check(KingdomSim.PackMass(state, "Head", true))
		end
		local stone = state.Goods.Stone
		expect((KingdomSim.PackMass(state, "Head", true))).toBe(false)
		expect(state.Goods.Stone).toBe(stone)
	end)

	test("mass: a store of the first size holds every level's stone", function()
		local state = KingdomSim.new(1, "Test")
		check(Mass.Cost(MassConfig.MostLevel - 1) <= state.Limits.Stone, "the last level needs a storehouse")
	end)

	test("mass: saved, and nonsense in a save is dropped", function()
		local state = fresh(1000)
		KingdomSim.PackMass(state, "RightLeg", true)
		KingdomSim.PackMass(state, "RightLeg", true)
		local data = KingdomSim.Export(state)
		expect(KingdomSim.Import(data, 1, "Test").Mass).toEqual({ RightLeg = 2 })
		data.State.Mass = { RightLeg = 99, Belly = -4, Head = 0 / 0, Tail = 3, LeftArm = "2" }
		local mass = KingdomSim.Import(data, 1, "Test").Mass
		expect(mass.Belly).toBeNil()
		expect(mass.Tail).toBeNil()
		for _, level in mass do
			check(level >= 1 and level <= MassConfig.MostLevel and level % 1 == 0, `level {level}`)
		end
		data.State.Mass = nil -- a save from before there was any
		expect(KingdomSim.Import(data, 1, "Test").Mass).toEqual({})
	end)

	test("mass: others hear of it", function()
		local state = fresh(1000)
		local base = KingdomPatch.Base(state, "Theirs", 0)
		KingdomSim.PackMass(state, "Belly", true)
		expect(KingdomPatch.Diff(base, state, 100).Mass).toEqual({ Belly = 1 })
	end)

	test("mass: each part does its own thing in a fight, and nothing runs away", function()
		local plain = BattleSim.Loadout(fresh(0))
		expect(plain.Steady).toBe(1)
		local fields = { LeftArm = "Shove", RightArm = "Shove", LeftLeg = "Steady", RightLeg = "Steady" }
		fields.Belly, fields.Head = "Courage", "Dash"
		for part, field in fields do
			local state = fresh(0)
			state.Mass = { [part] = 3 }
			local loadout = BattleSim.Loadout(state)
			for _, other in { "Shove", "Steady", "Courage", "Dash", "Stomp" } do
				if other == field then
					check(loadout[other] > plain[other], `{part} does not help {other}`)
				else
					expect(loadout[other], `{part} {other}`).toBe(plain[other])
				end
			end
		end
		local state = fresh(0)
		state.Mass = full()
		local loadout = BattleSim.Loadout(state)
		for _, field in { "Shove", "Steady", "Courage", "Dash" } do
			check(loadout[field] <= plain[field] * 1.5, `{field} grows too much`)
		end
	end)

	test("mass: weight slows a golem, but not much", function()
		expect(Mass.Speed({})).toBe(1)
		local slow = Mass.Speed(full())
		check(slow < 0.95 and slow > 0.8, `{slow} of its speed`)
	end)
end
