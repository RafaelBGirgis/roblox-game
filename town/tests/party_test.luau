--!nonstrict
-- Parties into the mine (DEEP.md, "Parties"): who may go, what those sent alone bring, who rests, what is saved, and that
-- those who follow a hero keep up, fight, dig and stay out of the rock.
return function(h)
	local DeepConfig = h.load("Config/DeepConfig")
	local DeepMap = h.load("Sim/DeepMap")
	local DeepSim = h.load("Sim/DeepSim")
	local Expeditions = h.load("Sim/Expeditions")
	local KingdomSim = h.load("Sim/KingdomSim")
	local Parties = h.load("Sim/Parties")
	local PartyConfig = h.load("Config/PartyConfig")
	local InsideConfig = h.load("Config/InsideConfig")
	local People = h.load("Config/CityMeshes/People")
	local expect, test, check = h.expect, h.test, h.check
	local play = require("./deep_bot")(h).Play
	local HOUR = 3600

	local function town()
		local state = KingdomSim.new(7, "Partytown")
		state.People.Settlers = 30
		state.MostPeople = 40
		state.Army = { Spears = 5, Archers = 3 }
		state.Totals.Deepest = 2
		state.Mood = 0.5
		return state
	end
	local CREW = { Spears = 3, Archers = 2, Settlers = 4 }

	test("every hero of InsideConfig can lead, every figure is there", function()
		local count = 0
		for hero in InsideConfig.Heroes do
			count += 1
			check(PartyConfig.Heroes[hero] ~= nil and table.find(PartyConfig.HeroOrder, hero) ~= nil, hero)
		end
		expect(#PartyConfig.HeroOrder).toBe(count)
		expect(#PartyConfig.Depths).toBe(#DeepConfig.Levels)
		for _, kind in PartyConfig.Order do
			for _, figure in PartyConfig.Kinds[kind].Figures do
				check(People[figure] ~= nil, figure)
			end
		end
	end)

	test("who may go", function()
		local state = town()
		expect((Parties.CanGo(state, 1, "Clay", CREW))).toBe(true)
		expect((Parties.CanGo(state, 3, "Clay", CREW))).toBe(false)
		expect((Parties.CanGo(state, 1, "Crystal", CREW))).toBe(false)
		expect((Parties.CanGo(state, 1, "Clay", { Settlers = 1 }))).toBe(false)
		expect((Parties.CanGo(state, 1, "Clay", { Settlers = 13 }))).toBe(false)
		expect((Parties.CanGo(state, 1, "Clay", { Spears = 6 }))).toBe(false)
		expect((Parties.CanGo(state, 0, "Clay", CREW))).toBe(false)
		expect(Parties.Free(state, "Settlers")).toBe(15)
	end)

	test("a crew from a client", function()
		check(Parties.Clean({ Spears = 2 }) ~= nil, "plain")
		for _, bad in
			{ { Spears = -1 }, { Spears = 0.5 }, { Spears = 0 / 0 }, { Spears = 99 }, { Dragons = 1 }, { 3 }, "x" }
		do
			expect(Parties.Clean(bad)).toBe(nil)
		end
	end)

	test("sent alone: away, back, hurt, rested", function()
		local state = town()
		state.Totals.Deepest = 5
		expect((Parties.Send(state, 5, "Clay", CREW, HOUR))).toBe(true)
		local party = state.Expeditions[1]
		check(party.Hurt ~= nil, "far too deep, and nobody was hurt")
		expect(Parties.Free(state, "Spears")).toBe(2)
		expect(Expeditions.Out(state)).toBe(4)
		expect((Parties.CanGo(state, 1, "Clay", { Settlers = 2 }))).toBe(false)
		Expeditions.Step(state, HOUR + 1)
		expect(party.Left).toBe(0)
		expect(Parties.Free(state, "Spears")).toBe(5 - (party.Hurt.Spears or 0))
		check(state.Heroes.Clay > 0, "the hero learned nothing")
		Expeditions.Step(state, PartyConfig.Hurt.RestSeconds)
		expect(Parties.Free(state, "Spears")).toBe(5)
		expect(state.Hurt).toBe(nil)
		expect((Expeditions.Unpack(state, party.Id))).toBe(true)
	end)

	test("soldiers in the mine or resting don't fight on Battle Isle", function()
		local state = town()
		expect(Parties.ArmyAtHome(state).Spears).toBe(5)
		local id = Parties.Lead(state, 1, "Clay", { Spears = 2, Settlers = 2 })
		expect(Parties.ArmyAtHome(state).Spears).toBe(3)
		Parties.Return(state, id, { Spears = 1 })
		expect(Parties.ArmyAtHome(state).Spears).toBe(4)
		expect(state.Army.Spears).toBe(5)
		Parties.Lead(state, 1, "Clay", { Spears = 4 })
		expect(Parties.ArmyAtHome(state).Spears).toBe(nil)
	end)

	test("led: no clock, and the hurt rest", function()
		local state = town()
		local id = Parties.Lead(state, 1, "Clay", CREW)
		Expeditions.Step(state, 9 * HOUR)
		expect(#state.Expeditions).toBe(1)
		Parties.Return(state, id, { Spears = 2, Settlers = 99 })
		expect(#state.Expeditions).toBe(0)
		expect(Parties.Free(state, "Spears")).toBe(3)
		expect(Parties.Resting(state, "Settlers")).toBe(4)
	end)

	test("saved: a party that is out, the hurt and the heroes; a led one is home", function()
		local state = town()
		Parties.Teach(state, "Slate", 123)
		Parties.Send(state, 1, "Slate", { Settlers = 3, Spears = 1 }, HOUR)
		Parties.Return(state, Parties.Lead(state, 1, "Clay", { Settlers = 2 }), { Settlers = 1 })
		Parties.Lead(state, 1, "Clay", { Settlers = 2 })
		local back = KingdomSim.Import(KingdomSim.Export(state), 7, "Partytown")
		expect(#back.Expeditions).toBe(1)
		expect(back.Expeditions[1].Crew.Settlers).toBe(3)
		expect(back.Expeditions[1].Hero).toBe("Slate")
		expect(back.Heroes.Slate).toBe(123)
		expect(Parties.Resting(back, "Settlers")).toBe(1)
	end)

	test("levels of a hero", function()
		expect((Parties.LevelOf(0))).toBe(1)
		expect((Parties.LevelOf(PartyConfig.Level.Step))).toBe(2)
		expect((Parties.LevelOf(1e9))).toBe(PartyConfig.Level.Most)
	end)

	-- What a trip is worth in Stone, as Expeditions count it
	local worth = h.load("Config/ExpeditionConfig").Worth
	local function value(goods)
		local sum = 0
		for good, amount in goods do
			sum += amount * (worth[good] or 0)
		end
		return sum
	end

	test("leading pays more than sending, and people make a difference", function()
		local minutes = 5
		local party = { Hero = "Fieldstone", Level = 1, Crew = { Settlers = 4 } }
		local army = { Hero = "Fieldstone", Level = 1, Crew = { Settlers = 5, Spears = 4, Archers = 3 } }
		-- Three days together: one map says little
		local function days(crew)
			local all = { Home = {}, Falls = 0, Hurt = 0, Learned = 0 }
			for seed = 3, 5 do
				local run = play(1, 0, 0.6, minutes, seed, false, crew)
				for good, amount in run.Home do
					all.Home[good] = (all.Home[good] or 0) + amount / 3
				end
				all.Falls += run.Falls
				all.Hurt += Parties.Count(run.Miner.Hurt)
				all.Learned += run.Miner.Learned / 3
			end
			return all
		end
		local alone, few, many = days(nil), days(party), days(army)
		local function hourly(run)
			return value(run.Home) * 60 / minutes
		end
		local state = town()
		local sent = value(Parties.Expected(state, 1, "Fieldstone", party.Crew, HOUR))
		print(
			string.format(
				"level 1, stone's worth an hour: alone %d (falls %d), 4 settlers %d (falls %d, hurt %d), 12 %d (falls %d, hurt %d), 4 sent %d; learned %d, %d",
				hourly(alone),
				alone.Falls,
				hourly(few),
				few.Falls,
				few.Hurt,
				hourly(many),
				many.Falls,
				many.Hurt,
				sent,
				few.Learned,
				many.Learned
			)
		)
		check(hourly(few) > hourly(alone), "settlers bring nothing")
		check(hourly(many) > hourly(few), "an army brings nothing")
		check(sent < hourly(few) * 0.6, "sending pays too well")
	end)

	test("they keep up and stay out of the rock", function()
		for number = 1, #DeepConfig.Levels do
			local level = DeepSim.NewLevel(number, 4, 4)
			level.Mobs, level.BossAt = {}, math.huge
			local miner = DeepSim.NewMiner(
				1,
				{},
				nil,
				{ Hero = "Slate", Level = 1, Crew = { Settlers = 6, Spears = 6 } }
			)
			DeepSim.Enter(level, miner, level.Map.Entry)
			local goal = level.Map.Arena
			local field = DeepMap.Field(level.Map, DeepMap.CellAt(level.Map.Size, goal.X, goal.Z), math.huge)
			local size, worst = level.Map.Size, 0
			for step = 1, 20 * 25 do
				local here = DeepMap.CellAt(size, miner.X, miner.Z)
				local best = here
				for _, next in { here - size, here + size, here - 1, here + 1 } do
					if field[next] and field[next] < (field[best] or math.huge) then
						best = next
					end
				end
				local x, z = DeepMap.Middle(size, best)
				local far = math.max(0.01, math.sqrt((x - miner.X) ^ 2 + (z - miner.Z) ^ 2))
				local pace = math.min(far, PartyConfig.HeroSpeed / 20)
				miner.X += (x - miner.X) / far * pace
				miner.Z += (z - miner.Z) / far * pace
				DeepSim.Step(level, 1 / 20)
				for _, mate in miner.Mates do
					check(DeepMap.IsOpen(level.Map, mate.X, mate.Z), "somebody stands in rock")
					worst = math.max(worst, math.sqrt((mate.X - miner.X) ^ 2 + (mate.Z - miner.Z) ^ 2))
				end
			end
			check(worst < PartyConfig.LostAt, `level {number}: somebody was {worst} studs behind`)
		end
	end)

	test("a hero fresh from level 2 can beat the guardian of level 3, with people along", function()
		for _, hero in { "Fieldstone", "Slate" } do
			local wins = 0
			for seed = 1, 10 do
				local party = { Hero = hero, Level = 4, Crew = { Settlers = 10 } }
				wins += if play(3, 1, 0.4, 6, seed, true, party).Won then 1 else 0
			end
			check(wins >= 6, `{hero} wins {wins} of 10`)
		end
	end)

	test("every rune does something", function()
		for _, hero in PartyConfig.HeroOrder do
			local level = DeepSim.NewLevel(1, 4, 4)
			local miner = DeepSim.NewMiner(1, {}, nil, { Hero = hero, Level = 3, Crew = { Settlers = 2 } })
			DeepSim.Enter(level, miner, level.Map.Entry)
			miner.Health = 10
			local before = 0
			for _, mob in level.Mobs do
				mob.X, mob.Z, mob.State = miner.X + 12, miner.Z, "Hunt"
				before += mob.Health
			end
			level.Veins[1].X, level.Veins[1].Z = miner.X, miner.Z + 20
			local vein = level.Veins[1].Left
			expect(DeepSim.Skill(level, 1)).toBe(true)
			expect(DeepSim.Skill(level, 1)).toBe(false)
			local after, stunned = 0, false
			for _, mob in level.Mobs do
				after += mob.Health
				stunned = stunned or mob.State == "Stun"
			end
			check(
				after < before or stunned or miner.Health > 10 or level.Veins[1].Left < vein or miner.WallUntil > 0,
				`{hero}'s rune did nothing`
			)
		end
	end)
end
