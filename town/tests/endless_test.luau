--!nonstrict
-- The endless depths (DEEP.md): that every floor can be walked and its goal reached, that floors differ, how hard they get
-- for simulated heroes, and what a town keeps of them.
return function(h)
	local DeepConfig = h.load("Config/DeepConfig")
	local EndlessConfig = h.load("Config/Deep/Endless")
	local DeepMap = h.load("Sim/DeepMap")
	local DeepPlace = h.load("DeepPlace")
	local DeepSim = h.load("Sim/DeepSim")
	local Endless = h.load("Sim/Endless")
	local Gear = h.load("Sim/Gear")
	local GearConfig = h.load("Config/GearConfig")
	local KingdomSim = h.load("Sim/KingdomSim")
	local Parties = h.load("Sim/Parties")
	local PartyConfig = h.load("Config/PartyConfig")
	local expect, test, check = h.expect, h.test, h.check
	local bot = require("./deep_bot")(h)
	local RULES = DeepConfig.Rules
	local DT = 1 / RULES.StepRate

	local function find(events, kind)
		for _, event in events do
			if event.Kind == kind then
				return event
			end
		end
		return nil
	end

	h.section("Endless depths: floors")

	test("where veins have to be dug there are enough for a blunt pick", function()
		local floors = 0
		for number = #DeepConfig.Levels + 1, #DeepConfig.Levels + 60 do
			local plan = DeepConfig.Levels[number]
			if plan.Goal and plan.Goal.Kind == "Dig" then
				floors += 1
				local soft = 0
				for kind, count in plan.Veins do
					soft += if DeepConfig.Veins[kind].Pick == 0 then count else 0
				end
				check(soft > plan.Goal.Need, `floor {number}: {soft} soft veins for {plan.Goal.Need}`)
			end
		end
		check(floors > 5, "no floor asks for it")
	end)

	test("the levels are still five, and below them there is always one more", function()
		expect(#DeepConfig.Levels).toBe(5)
		local count = 0
		for _ in DeepConfig.Levels do
			count += 1
		end
		expect(count).toBe(5)
		check(DeepConfig.Levels[6].Goal, "no first floor")
		check(DeepConfig.Levels[EndlessConfig.Most], "no last floor")
		check(DeepConfig.Levels[0] == nil and DeepConfig.Levels[6.5] == nil and DeepConfig.Levels[1000] == nil)
		expect(DeepConfig.Levels[1].Sites.RuneSeal).toBe(nil) -- a floor changes nothing of the level it is made of
	end)

	test("neighbours never share area, goal or twist, and each block has all areas", function()
		for number = 6, 205 do
			local floor, next = DeepConfig.Levels[number], DeepConfig.Levels[number + 1]
			check(floor.Area ~= next.Area, `floors {number} and {number + 1} look alike`)
			check(floor.Text ~= next.Text, `floors {number} and {number + 1} have the same twist`)
			check(floor.Goal.Kind ~= next.Goal.Kind, `floors {number} and {number + 1} have the same goal`)
			local twin = floor.Guardians and #floor.Guardians == 2 and floor.Guardians[1] ~= floor.Guardians[2]
			check((twin == true) == Endless.IsLandmark(number), `floor {number}: wrong guardians`)
			if (number - 6) % 5 == 0 then
				local seen = {}
				for at = number, number + 4 do
					seen[DeepConfig.Levels[at].Area] = true
				end
				expect(#seen).toBe(5)
			end
		end
	end)

	test("the first floors show every kind of goal, and floors look like their names", function()
		local seen = {}
		for number = 6, 10 do
			seen[DeepConfig.Levels[number].Goal.Kind] = true
		end
		for _, kind in { "Hunt", "Dig", "Seals", "Waves", "Guardian" } do
			check(seen[kind], `no {kind} among the first floors`)
		end
		local function far(a, b)
			return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B)
		end
		for number = 6, 45 do
			local floor = DeepConfig.Levels[number]
			local own, best, least = nil, nil, math.huge
			for _, tint in EndlessConfig.Tints do
				if string.find(floor.Name, tint.Name, 1, true) == 1 then
					own = tint
				end
				if far(floor.Rock, tint.Rock) < least then
					best, least = tint, far(floor.Rock, tint.Rock)
				end
			end
			check(own == best, `floor {number}, {floor.Name}, looks {best.Name}`)
		end
	end)

	test("they get harder without end, and richer up to a point", function()
		local function average(from, key)
			local sum = 0
			for number = from, from + 39 do
				sum += DeepConfig.Levels[number][key] / 40
			end
			return sum
		end
		for _, key in { "Tough", "Fierce" } do
			check(average(46, key) > average(6, key) * 2, `{key} hardly grows`)
			check(average(86, key) > average(46, key) * 2, `{key} stops growing`)
		end
		expect(DeepConfig.Levels[200].Loot).toBe(EndlessConfig.Loot.Most)
	end)

	test("every floor has its ways, its goal and room for all of it", function()
		for number = 6, 125 do
			local floor = DeepConfig.Levels[number]
			local map = DeepMap.Make(number, 20000 + number % 7)
			local field = DeepMap.Field(map, DeepMap.CellAt(map.Size, map.Entry.X, map.Entry.Z), math.huge)
			local open = 0
			for cell = 1, map.Size * map.Size do
				if string.byte(map.Open, cell) == 49 then
					open += 1
					check(field[cell], `floor {number}: cell {cell} is shut off`)
				end
			end
			check(open > 300 and open < 1300, `floor {number}: {open} open cells`)
			check(field[DeepMap.CellAt(map.Size, map.Shaft.X, map.Shaft.Z)] >= 18, `floor {number}: the shaft is near`)
			local sites = {}
			for _, site in map.Sites do
				sites[site.Kind] = (sites[site.Kind] or 0) + 1
			end
			local goal = floor.Goal
			if goal.Kind == "Seals" then
				expect(sites.RuneSeal).toBe(goal.Need)
			elseif goal.Kind == "Waves" then
				expect(sites.RoomGuarded).toBe(1)
			elseif goal.Kind == "Guardian" then
				check(map.Arena, `floor {number} has no arena`)
			elseif goal.Kind == "Dig" then
				check(#map.Veins >= goal.Need, `floor {number}: {#map.Veins} veins`)
			end
			for _, set in DeepConfig.SetsOf(number) do
				check(type(set) == "string")
			end
		end
	end)

	test("floors lie apart from each other and from the levels", function()
		local places = {}
		for number = 0, 149 do
			local at = DeepPlace.Center(number)
			for other, spot in places do
				local far = math.sqrt((at.X - spot.X) ^ 2 + (at.Z - spot.Z) ^ 2)
				check(far >= RULES.Apart, `{number} lies on {other}`)
			end
			places[number] = at
			local x, z = DeepPlace.ToLocal(number, DeepPlace.ToWorld(number, 100, 60))
			check(math.abs(x - 100) < 0.01 and math.abs(z - 60) < 0.01)
		end
	end)

	h.section("Endless depths: goals")

	local function floorWith(goal, landmark)
		for number = 6, 60 do
			if DeepConfig.Levels[number].Goal.Kind == goal and Endless.IsLandmark(number) == (landmark or false) then
				return number
			end
		end
		error("no floor with " .. goal)
	end

	test("both guardians have to fall, and they don't come back", function()
		local number = floorWith("Guardian", true)
		local level = DeepSim.NewLevel(number, 3, 3)
		local miner = DeepSim.NewMiner(1, {})
		DeepSim.Enter(level, miner, level.Map.Entry)
		miner.Stats.Fist = 1e6
		local bosses = {}
		for _, mob in level.Mobs do
			if DeepConfig.Mobs[mob.Kind].Boss then
				table.insert(bosses, mob)
			end
		end
		expect(#bosses).toBe(2)
		check(math.abs(bosses[1].X - bosses[2].X) > 30, "they sleep on top of each other")
		level.Mobs = bosses
		for index, boss in table.clone(bosses) do
			check(not DeepSim.IsGoalDone(level), "open too early")
			miner.Down, miner.Health, miner.HitAt = false, 1e9, 0
			miner.X, miner.Z = boss.X, boss.Z
			boss.State = "Hunt"
			for _ = 1, 20 do
				DeepSim.Hit(level, 1, 1, 0)
				local event = find(DeepSim.Step(level, DT), "Goal")
				if event then
					expect(event.Left).toBe(2 - index)
				end
			end
		end
		check(DeepSim.IsGoalDone(level), "the shaft stays shut")
		expect(level.BossAt).toBe(math.huge)
	end)

	test("a strong hero does not wait long for something to hunt", function()
		local slowest = 0
		for number = 6, 60 do
			if DeepConfig.Levels[number].Goal.Kind == "Hunt" then
				local level = DeepSim.NewLevel(number, 3, 3)
				local miner = DeepSim.NewMiner(1, {})
				DeepSim.Enter(level, miner, level.Map.Entry)
				local vein = level.Veins[1]
				miner.X, miner.Z = vein.X, vein.Z
				miner.Stats.Fist = 1e9
				while not DeepSim.IsGoalDone(level) and level.Clock < 600 do
					miner.Health, miner.Down = 1e9, false
					for _, mob in level.Mobs do
						if mob.State ~= "Rise" and mob.State ~= "Hide" and mob.State ~= "Sleep" then
							miner.X, miner.Z, miner.HitAt = mob.X, mob.Z, 0
							DeepSim.Hit(level, 1, 1, 0)
							break
						end
					end
					DeepSim.Step(level, DT)
				end
				slowest = math.max(slowest, level.Clock)
			end
		end
		print(string.format("  the slowest hunt for a hero of unlimited strength: %.0f s", slowest))
		check(slowest < 120, "hunting takes too long")
	end)

	test("other goals don't count, nor more than is needed", function()
		local level = DeepSim.NewLevel(floorWith("Dig"), 3, 3)
		local miner = DeepSim.NewMiner(1, bot.Power(20))
		DeepSim.Enter(level, miner, level.Map.Entry)
		miner.Stats.Pick, miner.Stats.Bag = 1e6, 1e6
		level.Mobs = {}
		for _, vein in level.Veins do
			miner.X, miner.Z, miner.HitAt = vein.X, vein.Z, 0
			miner.Health, miner.NextMob, miner.NextFall = 1e9, math.huge, math.huge
			DeepSim.Hit(level, 1, 1, 0)
			DeepSim.Step(level, DT)
		end
		check(DeepSim.IsGoalDone(level), "nothing was counted")
		expect(level.Goal.Done).toBe(level.Goal.Need)
	end)

	h.section("Endless depths: simulated heroes")

	-- How often a hero with this strength opens the shaft of a floor at the first try
	local function rate(from, hero, level, strength, grade, depth)
		local state = KingdomSim.new(1)
		state.Totals.Depth = depth or 0
		state.Gear, state.Worn = {}, { [hero] = {} }
		if grade > 0 then
			for id, piece in GearConfig.Pieces do
				if piece.Level == 5 then
					state.Gear[id] = GearConfig.Grades[grade]
					state.Worn[hero][piece.Slot] = id
				end
			end
		end
		local won, seconds, runs = 0, 0, 0
		for number = from, from + 4 do
			local party = {
				Hero = hero,
				Level = level,
				Crew = { Spears = 4, Archers = 4, Settlers = 4 },
				Gift = Gear.GiftOf(state, hero),
			}
			local result = bot.Play(number, strength, 0.8, 10, number, false, party, true)
			runs += 1
			won += if result.Won then 1 else 0
			seconds += result.Seconds
		end
		return won / runs, seconds / runs
	end

	test(
		"a hero fresh from the last level gets down a few floors, a legend much further, and nobody for ever",
		function()
			local function row(name, ...)
				local wins, seconds = {}, {}
				for _, from in { 6, 11, 16, 21, 31, 41 } do
					local won, time = rate(from, ...)
					table.insert(wins, won)
					table.insert(seconds, string.format("%d-%d: %d%% in %.0f s", from, from + 4, won * 100, time))
				end
				print(`  {name}: {table.concat(seconds, ", ")}`)
				return wins
			end
			local fresh = row("fresh, Ember 10, power 13, gear I", "Ember", 10, 13, 1)
			local legend = row("legend, Ember 20, power 20, gear V", "Ember", 20, 20, 5)
			check(fresh[1] >= 0.6 and fresh[5] <= 0.4, "wrong for a hero fresh from the last level")
			check(legend[3] >= 0.8 and legend[5] < 1 and legend[6] <= 0.2, "wrong for a legend")
			local more = 0
			for index, won in legend do
				more += won - fresh[index]
			end
			check(more >= 0.6, "getting stronger does not lead deeper")
		end
	)

	h.section("Endless depths: the town")

	local function town()
		local state = KingdomSim.new(1)
		state.People = { Settlers = 60 }
		state.MostPeople = 200
		state.Totals.Deepest = 5
		return state
	end

	test("a party starts behind the landmarks that were passed", function()
		local state = town()
		local crew = { Settlers = 3 }
		check(not Parties.CanGo(state, 6, "Fieldstone", crew), "nobody has been there")
		for _, case in { { 0, nil }, { 6, 6 }, { 10, 6 }, { 11, 11 }, { 23, 21 } } do
			expect(Endless.Start(case[1])).toBe(case[2])
		end
		KingdomSim.CountDeep(state, { Depth = 13 })
		KingdomSim.CountDeep(state, { Depth = 6 })
		expect(state.Totals.Depth).toBe(13)
		for number = 6, 20 do
			local can = Parties.CanGo(state, number, "Fieldstone", crew)
			check(can == (number == 6 or number == 11), `floor {number}: {can}`)
		end
		check(not Parties.Send(state, 11, "Fieldstone", crew, 3600), "they went without their player")
		check(Parties.Lead(state, 11, "Fieldstone", crew), "they can't be led")
	end)

	test("landmarks make every hero stronger, and the record is saved", function()
		local state = town()
		local before = Gear.GiftOf(state, "Clay")
		state.Totals.Depth = 21
		local after = Gear.GiftOf(state, "Clay")
		check(math.abs((after.Health or 0) - (before.Health or 0) - 3 * EndlessConfig.Mark.Health) < 1e-9)
		check(math.abs((after.Fist or 0) - (before.Fist or 0) - 3 * EndlessConfig.Mark.Fist) < 1e-9)
		expect(KingdomSim.Import(KingdomSim.Export(state), 1, "Ann").Totals.Depth).toBe(21)
	end)

	test("a party needs more the deeper it starts", function()
		local state = town()
		local before = math.huge
		for _, number in { 5, 6, 11, 16, 60 } do
			local ready = Parties.Ready(state, number, "Fieldstone", { Settlers = 6 })
			check(ready < before and ready > 0)
			before = ready
		end
	end)
end
