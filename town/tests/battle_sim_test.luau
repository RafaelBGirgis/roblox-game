--!nonstrict
return function(h)
	local BattleSim = h.load("Sim/BattleSim")
	local BattleConfig = h.load("Config/BattleConfig")
	local CityConfig = h.load("Config/CityConfig")
	local GolemConfig = h.load("Config/GolemConfig")
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local KingdomMaker = h.load("Sim/KingdomMaker")
	local KingdomSim = h.load("Sim/KingdomSim")
	local PowerConfig = h.load("Config/PowerConfig")
	local TownConfig = h.load("Config/TownConfig")
	local expect, test, check = h.expect, h.test, h.check
	local RULES, WEAPONS = BattleConfig.Rules, BattleConfig.Weapons

	local function v(x, y, z)
		return { X = x, Y = y, Z = z }
	end

	-- Fixed dice, so a failing fight fails again
	local function dice(seed)
		local state = seed * 7919 + 13
		return function()
			state = (state * 48271) % 2147483647
			return state / 2147483647
		end
	end

	local function near(a, b, why)
		check(math.abs(a - b) < 1e-6, `{why or ""} {a} is not {b}`)
	end

	-- kinds: { { kind, grid, plot } }; these tests put them down wherever they like
	local function town(kinds, people)
		local state = KingdomSim.new(1, "Test")
		for rank in state.People do
			state.People[rank] = 0
		end
		state.People.Settlers = people or 10
		for _, id in Grid.Ids do
			state.Open[id] = true
		end
		state.Buildings = {}
		for index, entry in kinds do
			table.insert(state.Buildings, {
				Id = index,
				Kind = entry[1],
				Grid = entry[2],
				Plot = entry[3],
				Turn = 0,
				Level = 1,
				Health = 1,
				Progress = 1,
				Work = 1,
			})
		end
		return state
	end
	local function crowd(people)
		return RULES.PeopleCourage * people / (people + RULES.PeopleHalf)
	end
	-- Two places on the upper terrace of the back, left and right, and one on the lowest
	local B1, B2, B3 = Grid.Cell("Back", 3, 3), Grid.Cell("Back", 18, 3), Grid.Cell("Back", 3, 13)
	local L1, L2 = Grid.Cell("LeftShoulder", 3, 3), Grid.Cell("LeftShoulder", 3, 13)

	local function fighter(state)
		local view = {
			TownId = state.TownId,
			Name = "Test",
			Courage = 0,
			MaxCourage = 0,
			Points = 0,
			Status = "Fighting",
			Bracing = false,
			SlowUntil = 0,
			ReadyAt = {},
		}
		return view, BattleSim.Restore(state, view)
	end

	test("every building has a weapon, and its texts fit", function()
		for kind, config in CityConfig do
			if config.Decor then
				expect(WEAPONS[kind], kind).toBe(nil)
				continue
			end
			check(WEAPONS[kind] ~= nil, kind)
			check(#WEAPONS[kind].Text <= 50, kind)
			check((WEAPONS[kind].Role == "Shot") == (WEAPONS[kind].Shot ~= nil), kind)
		end
		for kind in WEAPONS do
			check(CityConfig[kind] ~= nil, kind)
		end
	end)

	test("loadout: homes and people give courage, up to the most there is", function()
		near(BattleSim.Loadout(town({}, 10)).Courage, RULES.BaseCourage + crowd(10))
		near(
			BattleSim.Loadout(town({ { "House", "Back", B1 } }, 10)).Courage,
			RULES.BaseCourage + crowd(10) + WEAPONS.House.Amount
		)
		near(
			BattleSim.Loadout(
				town({ { "House", "Back", B1 }, { "Keep", "Back", B2 }, { "Barracks", "Back", B3 } }, 5000)
			).Courage,
			RULES.MaxCourage
		)
	end)

	test("loadout: a house of a higher level is braver", function()
		local state = town({ { "House", "Back", B1 } }, 0)
		state.Buildings[1].Level = 4
		near(
			BattleSim.Loadout(state).Courage,
			RULES.BaseCourage + WEAPONS.House.Amount * (1 + 3 * RULES.HouseLevelCourage)
		)
	end)

	test("loadout: the golem's power counts, softened", function()
		local plain = BattleSim.Loadout(town({ { "GrainFarm", "Back", B1 }, { "Toolsmith", "Back", B2 } }))
		local state = town({ { "GrainFarm", "Back", B1 }, { "Toolsmith", "Back", B2 } })
		state.Power = { Skin = 5, Fists = 10, Core = 4, Pick = 15, Bag = 10 }
		local strong = BattleSim.Loadout(state)
		local function more(id, level)
			return 1 + level * PowerConfig[id].PerLevel * PowerConfig[id].InBattle
		end
		near(strong.Courage, plain.Courage * more("Skin", 5))
		near(strong.Shove, plain.Shove * more("Fists", 10))
		near(strong.Stomp, plain.Stomp * more("Fists", 10))
		near(strong.Shots[1].Damage, plain.Shots[1].Damage * more("Fists", 10))
		near(strong.Mend, plain.Mend * more("Core", 4))
		near(strong.Down, 1 / more("Core", 4))
		expect(strong.Dash).toBe(plain.Dash)
		for id, power in PowerConfig do
			state.Power[id] = power.MostLevel
		end
		check(BattleSim.Loadout(state).Courage <= plain.Courage * 2, "the strongest skin more than doubles courage")
	end)

	test(
		"loadout: pebbles without a weapon, less for each shot in a crowd but more in all, up to a full volley",
		function()
			local none = BattleSim.Loadout(town({}))
			expect(#none.Shots).toBe(1)
			near(none.Shots[1].Damage, RULES.Volley.BaseShot.Damage)
			local last = 0
			for count = 1, RULES.Volley.MostShots + 5 do
				local farms = {}
				for index = 1, count do
					farms[index] = { "GrainFarm", "Back", index }
				end
				local total = 0
				local shots = BattleSim.Loadout(town(farms)).Shots
				for _, shot in shots do
					total += shot.Damage
				end
				check(total <= count * WEAPONS.GrainFarm.Amount + 1e-6)
				if count <= RULES.Volley.MostShots then
					check(total > last)
				else
					near(total, last)
					expect(#shots).toBe(RULES.Volley.MostShots)
				end
				last = total
			end
		end
	)

	test("loadout: the same effect again adds less", function()
		local one = BattleSim.Loadout(town({ { "Windmill", "Crown", 1 } })).Shove - 1
		local two = BattleSim.Loadout(town({ { "Windmill", "Crown", 1 }, { "Windmill", "Crown", 2 } })).Shove - 1
		near(two, one * (1 + RULES.StackShare))
	end)

	test("loadout: broken and unfinished buildings give nothing", function()
		local state = town({ { "GrainFarm", "Back", B1 }, { "Lantern", "Back", B2 }, { "Windmill", "Back", B3 } })
		state.Buildings[1].Health = TownConfig.BrokenBelow - 0.01
		state.Buildings[2].Progress = 0.9
		local loadout = BattleSim.Loadout(state)
		expect(loadout.Shots[1].Building).toBe(nil)
		check(loadout.Shove > 1)
		state.Buildings[3].Health = 0
		expect(BattleSim.Loadout(state).Shove).toBe(1)
	end)

	test("a hit lands on the grid that faces it, and never on wild land", function()
		local state = town({})
		local bare = {
			{ v(-1, 0, -1), "LeftShoulder" },
			{ v(1, 0, -1), "RightShoulder" },
			{ v(0.2, 0, 1), "Back" },
			{ v(0.1, 1, 0.1), "Back" }, -- nothing up there yet
			{ v(0, 0, -1), "Chest" },
			{ v(0.5, 0.2, -1), "Chest" },
			{ v(1, -1, 0), "RightShoulder" },
		}
		for index, case in bare do
			expect(BattleSim.HitGrid(state, case[1]), index).toBe(case[2])
		end
		local all = {}
		for index, id in { "Crown", "Skull", "LeftArm", "RightArm", "LeftLeg", "RightLeg" } do
			all[index] = { "Quarry", id, 5 }
		end
		state = town(all)
		local full = {
			{ v(0.1, 1, 0.1), "Crown" },
			{ v(0.1, 0.5, 1), "Skull" },
			{ v(0.1, 0, 1), "Back" },
			{ v(-1, 0, 0), "LeftArm" },
			{ v(1, 0, 0), "RightArm" },
			{ v(1, 0.4, 0), "RightShoulder" },
			{ v(1, -1, 0), "RightLeg" },
			{ v(-0.1, -1, 1), "LeftLeg" },
			{ v(0, 0, -1), "Chest" },
		}
		for index, case in full do
			expect(BattleSim.HitGrid(state, case[1]), index).toBe(case[2])
		end
		state.Buildings[1].Health = 0
		expect(BattleSim.HitGrid(state, v(0, 1, 0))).toBe("Skull")
		state.Open = { LeftShoulder = true }
		for _, from in { v(1, 0, 0), v(0, 0, 1), v(0, 1, 0), v(0, -1, 0), v(0, 0, -1), v(0, 0, 0) } do
			expect(BattleSim.HitGrid(state, from)).toBe("LeftShoulder")
		end
	end)

	test("a hit costs courage and hurts the building that faces it", function()
		local state = town({ { "House", "Back", B1 }, { "House", "Back", B2 }, { "House", "LeftShoulder", L1 } })
		local view = fighter(state)
		local before = view.Courage
		local hit = BattleSim.ApplyHit(state, view, 10, "Back", false, v(0.8, 0, 0.6))
		expect(hit.BuildingId).toBe(2)
		near(hit.Amount, 10 * RULES.BodyShare)
		near(view.Courage, before - hit.Amount)
		near(
			state.Buildings[2].Health,
			1 - 10 * math.max(RULES.LeastFragile, CityConfig.House.Fragile) / RULES.BuildingHealth
		)
		expect(state.Buildings[1].Health).toBe(1)
		expect(state.Buildings[3].Health).toBe(1)
		near(BattleSim.ApplyHit(state, view, 10, "Crown", false, v(0, 1, 0)).Amount, 10 * RULES.BareShare)
	end)

	test("a building breaks once, and the next hit finds the next one", function()
		local state = town({ { "GrainFarm", "Back", B1 }, { "House", "Back", B2 } })
		local view = fighter(state)
		local first = BattleSim.ApplyHit(state, view, 90, "Back", false, v(-1, 0, 0))
		check(first.Broken and first.BuildingId == 1)
		expect(BattleSim.Refresh(state, view).Shots[1].Building).toBe(nil)
		local second = BattleSim.ApplyHit(state, view, 1, "Back", false, v(-1, 0, 0))
		check(second.BuildingId == 2 and not second.Broken)
	end)

	test("shields, bracing and their floor", function()
		local state = town({ { "Springs", "Back", B1 } })
		local view = fighter(state)
		local share = 1 - WEAPONS.Springs.Amount
		near(BattleSim.ApplyHit(state, view, 10, "Back", false).Amount, 10 * share * RULES.BodyShare)
		near(BattleSim.ApplyHit(state, view, 10, "LeftShoulder", false).Amount, 10 * RULES.BareShare)
		near(
			BattleSim.ApplyHit(state, view, 10, "LeftShoulder", true).Amount,
			10 * RULES.BareShare * RULES.Brace.DamageShare
		)
		local springs = {}
		for plot = 1, 8 do
			springs[plot] = { "Springs", "Back", plot }
		end
		near(BattleSim.Loadout(town(springs)).Shields.Back, RULES.ShieldFloor)
	end)

	test("the chest's doors keep part of a hit out, and all of it from the town while bracing", function()
		local state = town({ { "House", "Chest", 22 }, { "House", "Back", B1 } })
		local view = fighter(state)
		near(BattleSim.ApplyHit(state, view, 10, "Chest", false).Amount, 10 * RULES.DoorShare * RULES.BodyShare)
		check(state.Buildings[1].Health < 1)
		state.Buildings[1].Health = 1
		local braced = BattleSim.ApplyHit(state, view, 10, "Chest", true)
		near(braced.Amount, 10 * RULES.DoorShare * RULES.BareShare * RULES.Brace.DamageShare)
		expect(braced.BuildingId).toBe(nil)
		expect(state.Buildings[1].Health).toBe(1)
		check(BattleSim.ApplyHit(state, view, 10, "Back", true).BuildingId == 2, "a brace shuts no door on the back")
	end)

	test("a hit on the chest finds the house in front of it, and never a decoration", function()
		local function at(column, row)
			return Grid.Cell("Chest", column, row)
		end
		-- Four corners and the middle, with a lamp in the very middle
		local state = town({
			{ "House", "Chest", at(6, 32) },
			{ "House", "Chest", at(35, 32) },
			{ "House", "Chest", at(6, 4) },
			{ "House", "Chest", at(35, 4) },
			{ "House", "Chest", at(20, 18) },
			{ "CaveLamp", "Chest", at(20, 24) },
			{ "Pond", "Chest", at(20, 16) },
		})
		local view = fighter(state)
		for id, from in { v(-0.5, 0.6, -1), v(0.5, 0.6, -1), v(-0.5, -0.6, -1), v(0.5, -0.6, -1), v(0, 0, -1) } do
			expect(BattleSim.HitGrid(state, from)).toBe("Chest")
			expect(BattleSim.ApplyHit(state, view, 1, "Chest", false, from).BuildingId).toBe(id)
		end
		-- Level hits, as most are, go to the side they come from
		expect(BattleSim.ApplyHit(state, view, 1, "Chest", false).BuildingId).toBe(5)
		state.Buildings[5].Health = 0
		check(BattleSim.ApplyHit(state, view, 1, "Chest", false, v(-0.4, 0, -1)).BuildingId % 2 == 1)
		check(BattleSim.ApplyHit(state, view, 1, "Chest", false, v(0.4, 0, -1)).BuildingId % 2 == 0)
		-- With every house broken the hit goes to the body
		for id = 1, 5 do
			state.Buildings[id].Health = 0
		end
		expect(BattleSim.ApplyHit(state, view, 1, "Chest", false, v(0, 0, -1)).BuildingId).toBe(nil)
	end)

	test("decorations are not buildings in a fight", function()
		local state =
			town({ { "House", "Back", B1 }, { "Fern", "Chest", 1 }, { "Fern", "Chest", 2 }, { "Fern", "Chest", 3 } })
		expect(BattleSim.FinishedCount(state)).toBe(1)
		expect((BattleSim.CanEnter(state))).toBe(false)
		state.Buildings[2].Health = 0.1
		BattleSim.Mend(state, 0.5)
		expect(state.Buildings[2].Health).toBe(0.1)
	end)

	test("courage ends at zero, once, and odd damage does nothing", function()
		local state = town({ { "House", "Back", B1 } })
		local view = fighter(state)
		for _, damage in { 0, -5, 0 / 0, math.huge } do
			expect(BattleSim.ApplyHit(state, view, damage, "Back", false).Amount).toBe(0)
		end
		expect(BattleSim.ApplyHit(state, view, 1e6, "Back", false).Down).toBe(true)
		expect(view.Courage).toBe(0)
		expect(BattleSim.ApplyHit(state, view, 10, "Back", false).Down).toBe(false)
		BattleSim.Restore(state, view)
		expect(view.Courage).toBe(view.MaxCourage)
		expect(state.Buildings[1].Health).toBe(1)
	end)

	test("the repair crew mends what still works first", function()
		local state = town({ { "House", "Back", B1 }, { "House", "Back", B2 } })
		state.Buildings[1].Health, state.Buildings[2].Health = 0.1, 0.6
		BattleSim.Mend(state, 0.5)
		expect(state.Buildings[2].Health).toBe(1)
		BattleSim.Mend(state, 0.5)
		near(state.Buildings[1].Health, 0.6)
	end)

	test("size counts for half, and the brave get more out of a hit", function()
		check(BattleSim.FightScale(14) < 14 and BattleSim.FightScale(14) > 8)
		-- On the isle a full-grown golem is less than twice as big as a new one, whatever they are at home
		local tiers, last = TownConfig.Kingdom.Tiers, 0
		for _, tier in tiers do
			local size = BattleSim.BodySize(tier.Scale)
			check(size > last)
			last = size
		end
		near(BattleSim.BodySize(tiers[1].Scale), RULES.Size.From)
		near(last, RULES.Size.To)
		check(last < RULES.Size.From * 2)
		check(BattleSim.Underdog(8, 20) > 1 and BattleSim.Underdog(20, 8) < 1)
		near(BattleSim.PushFactor(5, 5, false), 1)
		near(BattleSim.PushFactor(5, 5, true), RULES.Brace.PushShare)
	end)

	test("shots reach what they are aimed at", function()
		for _, case in { { 20, 0, 115, 0.6 }, { 160, 12, 200, 0 }, { 90, -10, 140, 0.9 } } do
			local flat, up, speed, arc = table.unpack(case)
			local path = BattleSim.Path(flat, up, speed, arc)
			near(path.Time * speed, flat)
			near(path.Rise * path.Time - path.Gravity * path.Time ^ 2 / 2, up)
			local seconds = BattleSim.FlightSeconds(path.Rise, path.Gravity, 15, 9)
			if arc > 0 then
				near(path.Rise * seconds - path.Gravity * seconds ^ 2 / 2, -15)
			else
				expect(seconds).toBe(9)
			end
		end
		near(BattleSim.FlightSeconds(-10, 0, 20, 9), 2)
	end)

	test("closest: passes, misses, and goes over", function()
		local gap, at = BattleSim.Closest(v(-10, 5, 3), v(10, 5, 3), 0, 0, 0, 10)
		near(gap, 3)
		near(at, 0.5)
		near(BattleSim.Closest(v(-10, 14, 0), v(10, 14, 0), 0, 0, 0, 10), 4)
		near(BattleSim.Closest(v(1, 30, 0), v(1, 5, 0), 0, 0, 0, 10), 1)
		near(BattleSim.Closest(v(2, 5, 0), v(2, 5, 0), 0, 0, 0, 10), 2)
	end)

	test("the winner has most points, then most courage taken", function()
		local function result(id, points, dealt)
			return { TownId = id, Points = points, Dealt = dealt }
		end
		expect(BattleSim.Winner({ result(1, 0, 0), result(2, 0, 0) })).toBe(nil)
		expect(BattleSim.Winner({ result(1, 3, 10), result(2, 4, 0) })).toBe(2)
		expect(BattleSim.Winner({ result(1, 3, 10), result(-10, 3, 12) })).toBe(-10)
	end)

	test("the hint to brace: for blows that knock out or send flying, until two were taken braced", function()
		local hint = BattleConfig.Rules.BraceHint
		local bare = BattleConfig.Rules.BareShare
		check(BattleSim.BigBlow(0, hint.FlyPush, 300), "a push that sends flying")
		check(not BattleSim.BigBlow(10, hint.FlyPush - 1, 300), "a small blow")
		check(BattleSim.BigBlow(20 / bare, 0, 20), "all the courage that is left")
		check(not BattleSim.BigBlow(19 / bare, 0, 20), "nearly all of it")
		check(BattleSim.BigBlow(BattleConfig.Rules.Shove.Damage, BattleConfig.Rules.Shove.Push, 300), "a plain shove")
		check(
			not BattleSim.BigBlow(BattleConfig.Rules.Stomp.Damage, BattleConfig.Rules.Stomp.Push, 300),
			"a plain stomp"
		)
		check(BattleSim.WantsBraceHint(0, false), "a new player")
		check(BattleSim.WantsBraceHint(hint.Braces - 1, false), "one brace short")
		check(not BattleSim.WantsBraceHint(hint.Braces, false), "has learned it")
		check(not BattleSim.WantsBraceHint(0, true), "is bracing")
		expect(BattleSim.BraceHintText("R")).toBe("Big hit coming! Hold R to brace.")
		expect(BattleSim.BraceHintText("LT")).toBe("Big hit coming! Hold LT to brace.")
		expect(BattleSim.BraceHintText(nil)).toBe("Big hit coming! Hold the Brace button.")
		check(#BattleSim.BraceHintText("Click") <= 50, "fits the notice")
	end)

	test("the score list has the round's winner on top, also with a gemstone and no points", function()
		local function ids(list)
			local found = {}
			for _, fighter in list do
				table.insert(found, tostring(fighter.TownId))
			end
			return table.concat(found, " ")
		end
		local fighters = { { TownId = 7, Points = 0 }, { TownId = -10, Points = 10 }, { TownId = -11, Points = 0 } }
		expect(ids(BattleSim.Ranking(fighters, nil))).toBe("-10 -11 7")
		expect(ids(BattleSim.Ranking(fighters, 7))).toBe("7 -10 -11")
		expect(ids(BattleSim.Ranking(fighters, -10))).toBe("-10 -11 7")
		expect(fighters[1].TownId).toBe(7) -- the list it was given is left alone
	end)

	-- Every building stands where Grid would let it stand, on a road that leads home
	local function sound(state, name)
		for index, building in state.Buildings do
			local others = table.clone(state)
			others.Buildings = table.clone(state.Buildings)
			table.remove(others.Buildings, index)
			local fits, reason = Grid.Fits(others, building.Grid, building.Kind, building.Plot, building.Turn)
			check(fits, `{name}: {building.Kind} in {building.Grid} {building.Plot}: {reason}`)
		end
		local reach = Grid.Reach(state)
		for _, building in state.Buildings do
			check(reach[building.Id] ~= nil, `{name}: {building.Kind} in {building.Grid} {building.Plot} is cut off`)
		end
	end

	test("rivals' kingdoms follow the rules of any kingdom", function()
		local looks, slowest = {}, 0
		for size = RULES.Rivals.MinBuildings, RULES.Rivals.MaxBuildings, 3 do
			local begun = os.clock()
			local state = KingdomMaker.Rival(-10, "Rival", size, dice(size))
			slowest = math.max(slowest, os.clock() - begun)
			local people = 0
			for _, count in state.People do
				people += count
			end
			local count = BattleSim.FinishedCount(state)
			check(count >= size and count <= size + 6, `{size}: {count} buildings`)
			check(people >= size and people <= state.MostPeople, `{size}: {people} people`)
			check(GolemConfig.Kinds[state.Golem].UnlockPopulation <= state.MostPeople, state.Golem)
			sound(state, `size {size}`)
			for _, building in state.Buildings do
				check(CityConfig[building.Kind].People <= state.MostPeople, building.Kind)
				check(state.Open[building.Grid])
			end
			looks[state.Land.Chest.Cells .. state.Buildings[2].Kind .. state.Buildings[3].Kind] = true
			check((BattleSim.CanEnter(state)))
		end
		local different = 0
		for _ in looks do
			different += 1
		end
		check(different >= 12, `only {different} different kingdoms`)
		print(string.format("    the slowest rival took %.0f ms to make", slowest * 1000))
	end)

	test("Old Moss has a castle and one of nearly everything, and goes on living", function()
		local begun = os.clock()
		local state = KingdomMaker.OldMoss(-1, "Old Moss", 4)
		local took = os.clock() - begun
		sound(state, "Old Moss")
		local has = {}
		for _, building in state.Buildings do
			has[building.Kind] = true
		end
		for kind, config in CityConfig do
			check(has[kind] or config.Decor or config.Culture, `no {kind}`)
		end
		local calm = {
			Speed = 0,
			Impact = 0,
			Rain = 0,
			Sun = 1,
			Cold = 0,
			Submerged = 0,
			StillSeconds = 100,
			Night = false,
			Friend = false,
		}
		local count = #state.Buildings
		for _ = 1, 600 do
			KingdomSim.Step(state, calm, 0.5)
			KingdomMaker.Provide(state)
		end
		expect(#state.Buildings).toBe(count)
		local people = 0
		for _, amount in state.People do
			people += amount
		end
		check(people > 180, `{people} people are left`)
		check(
			state.Castle.Rank >= 3,
			`castle rank {state.Castle.Rank}, walls {state.Castle.Walls}, moat {state.Castle.Moat}`
		)
		local work, working, lacks = 0, 0, {}
		for _, building in state.Buildings do
			if CityConfig[building.Kind].Workers > 0 then
				work += building.Work
				working += 1
				if building.Lacks then
					lacks[building.Lacks] = (lacks[building.Lacks] or 0) + 1
				end
			end
		end
		check(work / working > 0.5, "Old Moss hardly works")
		for name, times in lacks do
			print(`    lacks {name}: {times}`)
		end
		print(
			string.format(
				"    Old Moss: %d buildings, %d people, castle rank %d, work %.2f, made in %.0f ms",
				count,
				people,
				state.Castle.Rank,
				work / working,
				took * 1000
			)
		)
	end)

	-- Fights without geometry -----------------------------------------------------------------------------------
	-- Two giants stay in contact. `Hits`: how often each kind of move lands; people take a moment between shoves.

	local HITS = { Shove = 0.65, Stomp = 0.5, Volley = 0.45 }
	local LAG = 0.45 -- average extra seconds before a move that is ready is used
	local BRACED = 0.15

	local function duel(stateA, stateB, roll, most)
		local sides = {}
		for index, state in { stateA, stateB } do
			local view, loadout = fighter(state)
			sides[index] =
				{ State = state, View = view, Loadout = loadout, Shove = 0, Stomp = 1, Volley = 0.5, Broken = 0 }
		end
		local time = 0
		while time < (most or 120) do
			time += 0.1
			for index, me in sides do
				local other = sides[3 - index]
				local function strike(damage, up)
					local angle = (roll() - 0.5) * 2.2 + (if roll() < 0.2 then math.pi else 0)
					local from = v(math.sin(angle), up, -math.cos(angle))
					local grid = BattleSim.HitGrid(other.State, from)
					local balance =
						BattleSim.Underdog(BattleSim.FinishedCount(me.State), BattleSim.FinishedCount(other.State))
					local hit =
						BattleSim.ApplyHit(other.State, other.View, damage * balance, grid, roll() < BRACED, from)
					if hit.Broken then
						me.Broken += 1
					end
					other.Loadout = BattleSim.Refresh(other.State, other.View)
				end
				for _, move in { "Shove", "Stomp", "Volley" } do
					if time < me[move] then
						continue
					end
					me[move] = time + BattleSim.Cooldown(me.Loadout, move) + roll() * 2 * LAG
					if move == "Volley" then
						for _, shot in me.Loadout.Shots do
							if roll() < HITS.Volley then
								strike(shot.Damage, if roll() < 0.2 then 3 else 0.2)
							end
						end
					elseif roll() < HITS[move] then
						strike(
							if move == "Shove"
								then BattleSim.ShoveDamage(me.Loadout)
								else BattleSim.StompDamage(me.Loadout, roll()),
							0
						)
					end
				end
				BattleSim.Mend(me.State, me.Loadout.Mend * 0.1)
			end
			local a, b = sides[1].View.Courage, sides[2].View.Courage
			if a <= 0 or b <= 0 then
				-- Both in one step: a coin
				local winner = if a <= 0 and b <= 0 then (if roll() < 0.5 then 1 else 2) elseif b <= 0 then 1 else 2
				return winner, time, sides[winner].Broken
			end
		end
		return nil, time, 0
	end

	-- Share of fights won by the first town, middle time of all fights, buildings broken by the winner
	local function many(makeA, makeB, count, seed)
		local roll = dice(seed)
		local wins, times, broken = 0, {}, 0
		for _ = 1, count do
			local winner, time, breaks = duel(makeA(roll), makeB(roll), roll)
			wins += if winner == 1 then 1 elseif winner == nil then 0.5 else 0
			broken += breaks
			table.insert(times, time)
		end
		table.sort(times)
		return wins / count,
			times[math.ceil(count / 2)],
			broken / count,
			times[math.ceil(count * 0.1)],
			times[math.ceil(count * 0.9)]
	end

	local function sized(size)
		return function(roll)
			return KingdomMaker.Rival(1, "Test", size, roll)
		end
	end

	test("fights: a knockout takes about 15 to 30 seconds of contact", function()
		for _, size in { 5, 12, 25, 50 } do
			local _, middle, broken, fast, slow = many(sized(size), sized(size), 400, size)
			print(
				string.format(
					"    %2d buildings each: knockout after %.0f s (%.0f to %.0f), %.1f buildings broken",
					size,
					middle,
					fast,
					slow,
					broken
				)
			)
			check(middle >= 13 and middle <= 30, `{size}: {middle}`)
		end
	end)

	test("fights: the bigger town is ahead, the smaller one has a chance", function()
		-- 25 against 40 win about 46 of 100. Of 400 fights that share is off by 2.5 in the usual case, so that now
		-- and then it came out over a half: this pair needs more fights, the others lie far from both limits.
		for _, pair in { { 5, 10, 400 }, { 10, 20, 400 }, { 10, 40, 400 }, { 25, 40, 2400 }, { 5, 25, 400 } } do
			local share, middle = many(sized(pair[1]), sized(pair[2]), pair[3], pair[1] * 100 + pair[2])
			print(
				string.format("    %d against %d buildings: wins %.0f%%, %.0f s", pair[1], pair[2], share * 100, middle)
			)
			check(share > 0.08 and share < 0.5, `{pair[1]} against {pair[2]}: {share}`)
		end
	end)

	test("fights: no building is the only good one, and none is useless", function()
		-- Everyone has the same six; each kind then plays every other, three of a kind against three of the other
		-- (what can only be built once comes with two houses)
		local BASE = { "House", "House", "GrainFarm", "RainBarrel", "Windmill", "House" }
		local function build(kind)
			return function()
				local kinds = {}
				for index = 1, 9 do
					local grid = ({ "LeftShoulder", "RightShoulder", "Back" })[(index - 1) % 3 + 1]
					local extra = if index > 7 and CityConfig[kind].OnlyOne then "House" else kind
					local own = BASE[index] or extra
					local inside = CityConfig[own].Place == "Cave"
					table.insert(kinds, {
						own,
						if inside then "Chest" else grid,
						if inside
							then index * 3 - 19
							else Grid.Cell(grid, 4 + (index % 2) * 6, 2 + (index - 1) // 3 * 5),
					})
				end
				local state = town(kinds, 50)
				state.Open.Crown = false
				return state
			end
		end
		local names, sums = {}, {}
		for kind, config in CityConfig do
			if not config.Decor then
				table.insert(names, kind)
				sums[kind] = 0
			end
		end
		table.sort(names)
		for i, kind in names do
			for j = i + 1, #names do
				local share = many(build(kind), build(names[j]), 14, i * 100 + j)
				sums[kind] += share
				sums[names[j]] += 1 - share
			end
		end
		local lines = {}
		for kind, sum in sums do
			table.insert(lines, { kind, sum / (#names - 1) })
		end
		table.sort(lines, function(a, b)
			return a[2] > b[2]
		end)
		for _, line in lines do
			print(string.format("    %-12s %.0f%%", line[1], line[2] * 100))
		end
		for _, line in lines do
			check(line[2] > 0.25 and line[2] < 0.72, `{line[1]}: {line[2]}`)
		end
	end)
end
