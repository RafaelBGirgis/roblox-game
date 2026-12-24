--!nonstrict
return function(h)
	local BattleSim = h.load("Sim/BattleSim")
	local Cave = h.load("Cave")
	local BattleConfig = h.load("Config/BattleConfig")
	local BuildingConfig = h.load("Config/BuildingConfig")
	local DistrictConfig = h.load("Config/DistrictConfig")
	local GolemConfig = h.load("Config/GolemConfig")
	local TownConfig = h.load("Config/TownConfig")
	local TownSim = h.load("Sim/TownSim")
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

	-- kinds: { { kind, district, plot } }
	local function town(kinds, people)
		local state = TownSim.new(1, "Test")
		state.Population = people or 10
		for id in DistrictConfig do
			state.Unlocked[id] = true
		end
		for index, entry in kinds do
			table.insert(state.Buildings, {
				Id = index,
				Kind = entry[1],
				District = entry[2],
				Plot = entry[3],
				Health = 1,
				Progress = 1,
			})
		end
		return state
	end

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
		for kind, config in BuildingConfig do
			if config.Decor then
				expect(WEAPONS[kind], kind).toBe(nil)
				continue
			end
			check(WEAPONS[kind] ~= nil, kind)
			check(#WEAPONS[kind].Text <= 50, kind)
			check((WEAPONS[kind].Role == "Shot") == (WEAPONS[kind].Shot ~= nil), kind)
		end
	end)

	test("loadout: homes and people give courage, up to the most there is", function()
		near(BattleSim.Loadout(town({}, 10)).Courage, 100 + 12)
		near(BattleSim.Loadout(town({ { "Hut", "Back", 1 } }, 10)).Courage, 112 + WEAPONS.Hut.Amount)
		near(BattleSim.Loadout(town({}, 5000)).Courage, RULES.MaxCourage)
	end)

	test("loadout: pebbles without a weapon, less for each shot in a crowd but more in all", function()
		local none = BattleSim.Loadout(town({}))
		expect(#none.Shots).toBe(1)
		near(none.Shots[1].Damage, RULES.Volley.BaseShot.Damage)
		local last = 0
		for count = 1, 8 do
			local farms = {}
			for plot = 1, count do
				farms[plot] = { "Farm", "Back", plot }
			end
			local total = 0
			for _, shot in BattleSim.Loadout(town(farms)).Shots do
				total += shot.Damage
			end
			check(total > last and total <= count * WEAPONS.Farm.Amount + 1e-6)
			last = total
		end
		check(last < 8 * WEAPONS.Farm.Amount * 0.85)
	end)

	test("loadout: the same effect again adds less", function()
		local one = BattleSim.Loadout(town({ { "Windmill", "Head", 1 } })).Shove - 1
		local two = BattleSim.Loadout(town({ { "Windmill", "Head", 1 }, { "Windmill", "Head", 2 } })).Shove - 1
		near(two, one * (1 + RULES.StackShare))
	end)

	test("loadout: broken and unfinished buildings give nothing", function()
		local state = town({ { "Farm", "Back", 1 }, { "Lantern", "Back", 2 }, { "Windmill", "Back", 3 } })
		state.Buildings[1].Health = TownConfig.BrokenBelow - 0.01
		state.Buildings[2].Progress = 0.9
		local loadout = BattleSim.Loadout(state)
		expect(loadout.Shots[1].Building).toBe(nil)
		check(loadout.Shove > 1)
		state.Buildings[3].Health = 0
		expect(BattleSim.Loadout(state).Shove).toBe(1)
	end)

	test("a hit lands on the district that faces it, never on wild land", function()
		local state = town({})
		expect(BattleSim.HitDistrict(state, v(-1, 0, -1))).toBe("LeftShoulder")
		expect(BattleSim.HitDistrict(state, v(1, 0, -1))).toBe("RightShoulder")
		expect(BattleSim.HitDistrict(state, v(0.2, 0, 1))).toBe("Back")
		expect(BattleSim.HitDistrict(state, v(0.1, 1, 0.1))).toBe("Head")
		expect(BattleSim.HitDistrict(state, v(0, 0, -1))).toBe("Chest")
		expect(BattleSim.HitDistrict(state, v(0.5, 0.2, -1))).toBe("Chest")
		state.Unlocked.Chest = false
		expect(BattleSim.HitDistrict(state, v(0.5, 0, -1))).toBe("RightShoulder")
		state.Unlocked = { LeftShoulder = true }
		for _, from in { v(1, 0, 0), v(0, 0, 1), v(0, 1, 0), v(0, 0, -1), v(0, 0, 0) } do
			expect(BattleSim.HitDistrict(state, from)).toBe("LeftShoulder")
		end
	end)

	test("a hit costs courage and hurts the building that faces it", function()
		local state = town({ { "Hut", "Back", 1 }, { "Hut", "Back", 3 }, { "Hut", "LeftShoulder", 1 } })
		local view = fighter(state)
		local before = view.Courage
		local hit = BattleSim.ApplyHit(state, view, 10, "Back", false, v(0.8, 0, 0.6))
		expect(hit.BuildingId).toBe(2)
		near(hit.Amount, 10 * RULES.BodyShare)
		near(view.Courage, before - hit.Amount)
		near(state.Buildings[2].Health, 1 - 10 / RULES.BuildingHealth)
		expect(state.Buildings[1].Health).toBe(1)
		expect(state.Buildings[3].Health).toBe(1)
		near(BattleSim.ApplyHit(state, view, 10, "Head", false, v(0, 1, 0)).Amount, 10 * RULES.BareShare)
	end)

	test("a building breaks once, and the next hit finds the next one", function()
		local state = town({ { "Farm", "Back", 1 }, { "Hut", "Back", 2 } })
		local view = fighter(state)
		local first = BattleSim.ApplyHit(state, view, 90, "Back", false, v(-1, 0, 0))
		check(first.Broken and first.BuildingId == 1)
		expect(BattleSim.Refresh(state, view).Shots[1].Building).toBe(nil)
		local second = BattleSim.ApplyHit(state, view, 1, "Back", false, v(-1, 0, 0))
		check(second.BuildingId == 2 and not second.Broken)
	end)

	test("shields, bracing and their floor", function()
		local state = town({ { "Springs", "Back", 1 } })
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
		local state = town({ { "Burrow", "Chest", 1 }, { "Hut", "Back", 1 } })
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
			return Cave.Cell(Cave.Shape("Chest"), column, row)
		end
		-- Four corners and the middle, with a lamp in the very middle
		local state = town({
			{ "Hut", "Chest", at(2, 9) },
			{ "Hut", "Chest", at(11, 9) },
			{ "Hut", "Chest", at(2, 1) },
			{ "Hut", "Chest", at(11, 1) },
			{ "Hut", "Chest", at(6, 5) },
			{ "CaveLamp", "Chest", at(6, 8) },
			{ "Pond", "Chest", at(6, 4) },
		})
		local view = fighter(state)
		for id, from in { v(-0.5, 0.6, -1), v(0.5, 0.6, -1), v(-0.5, -0.6, -1), v(0.5, -0.6, -1), v(0, 0, -1) } do
			expect(BattleSim.HitDistrict(state, from)).toBe("Chest")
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
			town({ { "Hut", "Back", 1 }, { "Fern", "Chest", 1 }, { "Fern", "Chest", 2 }, { "Fern", "Chest", 3 } })
		expect(BattleSim.FinishedCount(state)).toBe(1)
		expect((BattleSim.CanEnter(state))).toBe(false)
		state.Buildings[2].Health = 0.1
		BattleSim.Mend(state, 0.5)
		expect(state.Buildings[2].Health).toBe(0.1)
		near(BattleSim.Loadout(state).Courage, 112 + WEAPONS.Hut.Amount)
	end)

	test("the weapons of the inside count", function()
		local loadout = BattleSim.Loadout(town({
			{ "MushroomCellar", "Chest", 1 },
			{ "DripWell", "Chest", 2 },
			{ "Burrow", "Chest", 3 },
			{ "HeartForge", "Chest", 4 },
			{ "EchoHall", "Chest", 5 },
		}))
		expect(#loadout.Shots).toBe(1)
		check(loadout.Shots[1].Slow > 0 and loadout.VolleyWait < 1 and loadout.Shove > 1 and loadout.Stomp > 1)
		near(loadout.Courage, 112 + WEAPONS.Burrow.Amount)
		expect(loadout.Shields.Chest).toBe(1)
	end)

	test("courage ends at zero, once, and odd damage does nothing", function()
		local state = town({ { "Hut", "Back", 1 } })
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
		local state = town({ { "Hut", "Back", 1 }, { "Hut", "Back", 2 } })
		state.Buildings[1].Health, state.Buildings[2].Health = 0.1, 0.6
		BattleSim.Mend(state, 0.5)
		expect(state.Buildings[2].Health).toBe(1)
		BattleSim.Mend(state, 0.5)
		near(state.Buildings[1].Health, 0.6)
	end)

	test("size counts for half, and the brave get more out of a hit", function()
		check(BattleSim.FightScale(7) < 7 and BattleSim.FightScale(7) > 4)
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

	test("stone giants' towns follow the rules of any town", function()
		local function hasChestTown(state)
			for _, building in state.Buildings do
				if building.District == "Chest" and not BuildingConfig[building.Kind].Decor then
					return true
				end
			end
			return false
		end
		local inside, chests, caves = 0, 0, {}
		for size = 1, 40 do
			local state = BattleSim.MakeTown(-10, "Rival", size, dice(size))
			expect(BattleSim.FinishedCount(state)).toBe(math.min(size, 33))
			expect(state.MostPeople).toBe(state.Population)
			check(GolemConfig.Kinds[state.Golem].UnlockPopulation <= state.Population, state.Golem)
			inside += 1
			check(state.Unlocked.Chest and #state.Caves.Chest.Dug == 144)
			caves[state.Caves.Chest.Dug] = true
			chests += if hasChestTown(state) then 1 else 0
			local taken = {}
			for _, building in state.Buildings do
				local key = building.District .. building.Plot
				check(not taken[key] and DistrictConfig[building.District].Plots[building.Plot] ~= nil, key)
				check(state.Unlocked[building.District], key)
				check(TownSim.CanStand(building.Kind, building.District), `{building.Kind} in {key}`)
				local decor = BuildingConfig[building.Kind].Decor
				check(decor or BuildingConfig[building.Kind].UnlockPopulation <= state.Population, building.Kind)
				if building.District == "Chest" then
					local others = table.clone(state.Buildings)
					table.remove(others, table.find(others, building))
					local fits, reason = Cave.Fits(
						Cave.Shape("Chest"),
						state.Caves.Chest.Dug,
						others,
						"Chest",
						building.Kind,
						building.Plot
					)
					check(fits, `{building.Kind} in {key}: {reason}`)
				end
				taken[key] = true
			end
		end
		expect(chests, "towns in the chest").toBe(inside)
		local different = 0
		for _ in caves do
			different += 1
		end
		check(different >= 8, `only {different} different caves`)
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
					local district = BattleSim.HitDistrict(other.State, from)
					local balance = BattleSim.Underdog(#me.State.Buildings, #other.State.Buildings)
					local hit =
						BattleSim.ApplyHit(other.State, other.View, damage * balance, district, roll() < BRACED, from)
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
			return BattleSim.MakeTown(1, "Test", size, roll)
		end
	end

	test("fights: a knockout takes about 15 to 30 seconds of contact", function()
		for _, size in { 4, 10, 16, 25 } do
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
		for _, pair in { { 5, 10 }, { 10, 16 }, { 10, 25 }, { 16, 25 }, { 5, 16 } } do
			local share, middle = many(sized(pair[1]), sized(pair[2]), 1000, pair[1] * 100 + pair[2])
			print(
				string.format("    %d against %d buildings: wins %.0f%%, %.0f s", pair[1], pair[2], share * 100, middle)
			)
			check(share > 0.08 and share < 0.5, `{pair[1]} against {pair[2]}: {share}`)
		end
	end)

	test("fights: no building is the only good one, and none is useless", function()
		-- Everyone has the same six; each kind then plays every other, three of a kind against three of the other
		-- (a wonder can only be built once, so it comes with two huts)
		local BASE = { "Hut", "Cottage", "Farm", "RainBarrel", "Windmill", "Hut" }
		local SPREAD = {
			{ "LeftShoulder", 1 },
			{ "RightShoulder", 1 },
			{ "Back", 1 },
			{ "LeftShoulder", 3 },
			{ "RightShoulder", 3 },
			{ "Back", 3 },
			{ "LeftShoulder", 5 },
			{ "RightShoulder", 5 },
			{ "Back", 5 },
		}
		local function build(kind)
			return function()
				local kinds = {}
				for index, place in SPREAD do
					local extra = if index > 7 and BuildingConfig[kind].Culture then "Hut" else kind
					local own = BASE[index] or extra
					local inside = BuildingConfig[own].Place == "Inside"
					-- In the chest: side by side on its lowest row
					table.insert(
						kinds,
						{ own, if inside then "Chest" else place[1], if inside then index * 3 - 19 else place[2] }
					)
				end
				local state = town(kinds, 25)
				state.Unlocked.Head = false
				return state
			end
		end
		local names, sums = {}, {}
		for kind, config in BuildingConfig do
			if not config.Decor then
				table.insert(names, kind)
				sums[kind] = 0
			end
		end
		table.sort(names)
		for i, kind in names do
			for j = i + 1, #names do
				local share = many(build(kind), build(names[j]), 40, i * 100 + j)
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
