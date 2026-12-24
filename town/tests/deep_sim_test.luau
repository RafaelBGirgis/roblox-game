--!nonstrict
-- The Deep's rules, and a simulated golem who mines, fights, dodges and brings the haul home, to see that every level
-- can be played with the strength one has by then, and that nobody gets rich by standing still.
return function(h)
	local DeepConfig = h.load("Config/DeepConfig")
	local DeepMap = h.load("Sim/DeepMap")
	local DeepSim = h.load("Sim/DeepSim")
	local PowerConfig = h.load("Config/PowerConfig")
	local GoodsConfig = h.load("Config/GoodsConfig")
	local expect, test, check = h.expect, h.test, h.check
	local RULES = DeepConfig.Rules
	local DT = 1 / RULES.StepRate

	local function count(goods)
		return DeepSim.Count(goods)
	end

	local function power(level)
		local result = {}
		for id, config in PowerConfig do
			result[id] = math.min(level, config.MostLevel)
		end
		return result
	end

	local function quiet(number, seed)
		-- A level where nothing comes by itself
		local level = DeepSim.NewLevel(number, 1, seed)
		level.Mobs = {}
		local miner = DeepSim.NewMiner(1, {})
		DeepSim.Enter(level, miner, level.Map.Entry)
		miner.NextMob, miner.NextFall = math.huge, math.huge
		miner.SafeUntil = 0 -- everybody is safe for a moment after arriving
		return level, miner
	end

	local function pass(level, seconds, each)
		local all = {}
		for _ = 1, math.ceil(seconds / DT) do
			if each then
				each()
			end
			for _, event in DeepSim.Step(level, DT) do
				table.insert(all, event)
			end
		end
		return all
	end

	local function find(events, kind)
		for _, event in events do
			if event.Kind == kind then
				return event
			end
		end
		return nil
	end

	-- In front of a vein of this kind
	local function standAt(level, miner, kind)
		for index, vein in level.Veins do
			if vein.Kind == kind then
				local place = level.Map.Veins[index]
				miner.X, miner.Z = place.X + place.DX * 9, place.Z + place.DZ * 9
				miner.Safe = false
				return index, -place.DX, -place.DZ
			end
		end
		error("no " .. kind)
	end

	local function mobAt(level, kind, x, z)
		-- Through the front door: wake a lurker's place up as another kind
		local lurker = DeepSim.NewLevel(3, 1, 1).Mobs[1]
		local mob = table.clone(lurker)
		local health = DeepConfig.Mobs[kind].Health * DeepConfig.Levels[level.Number].Tough
		mob.Kind, mob.X, mob.Z, mob.State, mob.Until = kind, x, z, "Hunt", 0
		mob.Health, mob.MaxHealth, mob.Helpers = health, health, {}
		level.NextId += 1
		mob.Id = level.NextId
		table.insert(level.Mobs, mob)
		return mob
	end

	-- A simulated player ---------------------------------------------------------------------------------------------

	local function away(level, x, z, dx, dz, far)
		return DeepMap.IsOpen(level.Map, x + dx * far, z + dz * far)
	end

	-- `skill`: how often a warning is seen in time. Returns what came home, falls, blows taken.
	local function play(number, strength, skill, minutes, seed)
		local level = DeepSim.NewLevel(number, seed, seed)
		local dice = DeepMap.Dice(seed + 99)
		local miner = DeepSim.NewMiner(1, power(strength))
		DeepSim.Enter(level, miner, level.Map.Entry)
		local home, falls, hurts, beaten, seen = {}, 0, 0, 0, {}
		local field, fieldAt, goal = nil, 0, nil
		local downUntil = nil
		local mostSteps = 0

		local walk
		local function steer(toX, toZ, dt)
			local x, z = miner.X, miner.Z
			walk(toX, toZ, dt)
			if not DeepMap.IsOpen(level.Map, miner.X, miner.Z) then
				-- Cut a corner: back to the middle of the way
				miner.X, miner.Z = DeepMap.Middle(level.Map.Size, DeepMap.CellAt(level.Map.Size, x, z))
			end
		end
		function walk(toX, toZ, dt)
			if DeepMap.Clear(level.Map, miner.X, miner.Z, toX, toZ) then
				local far = math.sqrt((toX - miner.X) ^ 2 + (toZ - miner.Z) ^ 2)
				local step = math.min(far, 46 * dt)
				if far > 0.01 then
					miner.X += (toX - miner.X) / far * step
					miner.Z += (toZ - miner.Z) / far * step
				end
				return
			end
			local cell = DeepMap.CellAt(level.Map.Size, toX, toZ)
			if cell ~= fieldAt then
				field, fieldAt = DeepMap.Field(level.Map, cell, math.huge), cell
			end
			local size = level.Map.Size
			local here = DeepMap.CellAt(size, miner.X, miner.Z)
			local best, lowest = here, field[here] or math.huge
			for _, next in { here - size, here + size, here - 1, here + 1 } do
				if field[next] and field[next] < lowest then
					best, lowest = next, field[next]
				end
			end
			local x, z = DeepMap.Middle(size, best)
			local far = math.max(0.01, math.sqrt((x - miner.X) ^ 2 + (z - miner.Z) ^ 2))
			local step = math.min(far, 46 * dt)
			miner.X += (x - miner.X) / far * step
			miner.Z += (z - miner.Z) / far * step
		end

		for _ = 1, minutes * 60 / DT do
			if downUntil then
				if level.Clock >= downUntil then
					downUntil = nil
					DeepSim.Spill(miner, RULES.StashShare) -- what they never fetch
					for good, amount in miner.Bag do
						home[good] = (home[good] or 0) + amount
					end
					miner.Bag = {}
					miner.Health = miner.Stats.Health
					DeepSim.Enter(level, miner, level.Map.Entry)
				end
			else
				-- Danger first
				local fled = false
				for _, mark in level.Marks do
					if seen[mark.Id] == nil then
						seen[mark.Id] = dice.Range(0, 1) < skill
					end
					if seen[mark.Id] and mark.Speed == 0 and mark.At - level.Clock < mark.Radius / 46 + 0.35 then
						local x, z = miner.X - mark.X, miner.Z - mark.Z
						local along = math.clamp(x * mark.DX + z * mark.DZ, 0, mark.Length)
						local offX, offZ = x - mark.DX * along, z - mark.DZ * along
						local far = math.sqrt(offX * offX + offZ * offZ)
						if far < mark.Radius + 5 then
							if mark.At - level.Clock < 0.2 then
								DeepSim.Dash(level, 1) -- too late to walk
							end
							if far < 0.5 then
								offX, offZ, far = mark.DZ + 0.01, -mark.DX, 1
							end
							local dx, dz = offX / far, offZ / far
							if not away(level, miner.X, miner.Z, dx, dz, 12) then
								dx, dz = -dz, dx
							end
							if away(level, miner.X, miner.Z, dx, dz, 46 * DT) then
								miner.X += dx * 46 * DT
								miner.Z += dz * 46 * DT
							end
							fled = true
							break
						end
					elseif
						seen[mark.Id]
						and mark.Speed > 0
						and math.abs(
								(level.Clock + 0.15 - mark.At) * mark.Speed
									- math.sqrt((miner.X - mark.X) ^ 2 + (miner.Z - mark.Z) ^ 2)
							)
							< 8
					then
						DeepSim.Dash(level, 1)
					end
				end
				if not fled then
					local foe, nearest = nil, 45
					for _, mob in level.Mobs do
						local far = math.sqrt((mob.X - miner.X) ^ 2 + (mob.Z - miner.Z) ^ 2)
						if far < nearest and mob.State ~= "Hide" and mob.State ~= "Sleep" and mob.State ~= "Rise" then
							foe, nearest = mob, far
						end
					end
					local bag = count(miner.Bag)
					if
						miner.Health < miner.Stats.Health * 0.35
						or (goal == "Heal" and miner.Health < miner.Stats.Health * 0.95)
					then
						goal = "Heal"
						foe = nil
					elseif bag >= miner.Stats.Bag * 0.9 then
						goal = "Bank"
					elseif goal == "Heal" or goal == "Bank" and bag == 0 then
						goal = nil
					end
					if foe then
						local far = math.max(0.01, nearest)
						if nearest < RULES.Hit.Reach + DeepConfig.Mobs[foe.Kind].Radius - 2 then
							DeepSim.Hit(level, 1, (foe.X - miner.X) / far, (foe.Z - miner.Z) / far)
						else
							steer(foe.X, foe.Z, DT)
						end
					elseif goal then
						local lift = level.Map.Entry
						local shaft = level.Map.Shaft
						if
							shaft
							and (shaft.X - miner.X) ^ 2 + (shaft.Z - miner.Z) ^ 2 < (lift.X - miner.X) ^ 2 + (lift.Z - miner.Z) ^ 2
						then
							lift = shaft
						end
						steer(lift.X, lift.Z, DT)
						if miner.Safe then
							for good, amount in miner.Bag do
								home[good] = (home[good] or 0) + amount
							end
							miner.Bag = {}
						end
					else
						local best, least = nil, math.huge
						for _, vein in level.Veins do
							local kind = DeepConfig.Veins[vein.Kind]
							if vein.Left > 0 and miner.Stats.PickLevel >= kind.Pick then
								local far = math.sqrt((vein.X - miner.X) ^ 2 + (vein.Z - miner.Z) ^ 2)
								local worth = (kind.Loot.Gems or 0) * 25 + (kind.Loot.Ore or 0) * 6
								if far - worth < least then
									best, least = vein, far - worth
								end
							end
						end
						if best then
							local far = math.sqrt((best.X - miner.X) ^ 2 + (best.Z - miner.Z) ^ 2)
							if far < RULES.Hit.Reach + 2 then
								far = math.max(far, 0.01)
								DeepSim.Hit(level, 1, (best.X - miner.X) / far, (best.Z - miner.Z) / far)
							else
								steer(best.X, best.Z, DT)
							end
						end
					end
				end
			end
			for _, event in DeepSim.Step(level, DT) do
				if event.Kind == "Hurt" then
					hurts += 1
				elseif event.Kind == "Down" then
					falls += 1
					downUntil = level.Clock + RULES.DownSeconds
				elseif event.Kind == "MobDown" then
					beaten += 1
				end
			end
			mostSteps = math.max(mostSteps, #level.Mobs)
			check(DeepMap.IsOpen(level.Map, miner.X, miner.Z), "the simulated player walked into rock")
			for _, mob in level.Mobs do
				check(mob.X == mob.X and DeepMap.IsOpen(level.Map, mob.X, mob.Z), `{mob.Kind} stands in rock`)
			end
			check(count(miner.Bag) <= miner.Stats.Bag, "more in the bag than fits")
		end
		return { Home = home, Falls = falls, Hurts = hurts, Beaten = beaten, Most = mostSteps }
	end

	local function average(number, strength, skill)
		local sum = { Falls = 0, Hurts = 0, Beaten = 0, Most = 0, Home = {} }
		local runs, minutes = 4, 8
		for seed = 1, runs do
			local result = play(number, strength, skill, minutes, seed)
			for good, amount in result.Home do
				sum.Home[good] = (sum.Home[good] or 0) + amount / runs / minutes
			end
			sum.Falls += result.Falls / runs / minutes
			sum.Hurts += result.Hurts / runs / minutes
			sum.Beaten += result.Beaten / runs / minutes
			sum.Most = math.max(sum.Most, result.Most)
		end
		local text = {}
		for _, good in DeepConfig.Worth do
			table.insert(text, string.format("%s %.1f", good, sum.Home[good] or 0))
		end
		print(
			string.format(
				"  level %d, power %2d, skill %.1f | a minute: %s | beaten %.1f, hurt %.1f, falls %.2f, most mobs %d",
				number,
				strength,
				skill,
				table.concat(text, ", "),
				sum.Beaten,
				sum.Hurts,
				sum.Falls,
				sum.Most
			)
		)
		return sum
	end

	h.section("The Deep: ways")

	test("every level of sixty days can be walked from end to end", function()
		for day = 1, 60 do
			for number, plan in DeepConfig.Levels do
				local map = DeepMap.Make(number, day)
				local start = DeepMap.CellAt(map.Size, map.Entry.X, map.Entry.Z)
				local field = DeepMap.Field(map, start, math.huge)
				local open = 0
				for cell = 1, map.Size * map.Size do
					if string.byte(map.Open, cell) == 49 then
						open += 1
						check(field[cell], `level {number}, day {day}: cell {cell} is shut off`)
					end
				end
				check(open > 350 and open < 1300, `level {number}, day {day}: {open} open cells`)
				local goal = map.Shaft or map.Arena
				check(goal, "no way on")
				local steps = field[DeepMap.CellAt(map.Size, goal.X, goal.Z)]
				check(steps >= 22, `level {number}, day {day}: only {steps} steps across`)
				local wanted = 0
				for _, many in plan.Veins do
					wanted += many
				end
				check(#map.Veins >= wanted * 0.85, `level {number}, day {day}: {#map.Veins} of {wanted} veins`)
				check(#map.Lurkers >= plan.Hidden - 3, `level {number}, day {day}: {#map.Lurkers} lurkers`)
				for _, vein in map.Veins do
					check(DeepMap.IsOpen(map, vein.X, vein.Z), "vein inside the rock")
					check(DeepSim.LiftAt(map, vein.X, vein.Z) == nil, "vein in the light of a lift")
				end
			end
		end
	end)

	test("the ways are the same for the same day and change with it", function()
		expect(DeepMap.Make(2, 5)).toEqual(DeepMap.Make(2, 5))
		check(DeepMap.Make(2, 5).Open ~= DeepMap.Make(2, 6).Open)
		check(DeepMap.Make(2, 5).Open ~= DeepMap.Make(3, 5).Open)
	end)

	h.section("The Deep: strength and bag")

	test("power costs grow, stay payable, and all goods exist", function()
		for id, config in PowerConfig do
			local before = 0
			for level = 0, config.MostLevel - 1 do
				local cost = DeepSim.PowerCost(id, level)
				check(cost and next(cost), `{id} {level} is free`)
				local sum = 0
				for good, amount in cost do
					check(GoodsConfig[good], `{id} wants unknown {good}`)
					-- Limits: five storehouses at the very end
					check(amount <= GoodsConfig[good].Limit + 300, `{id} {level}: {amount} {good} never fits`)
					if level < 5 then
						check(amount <= GoodsConfig[good].Limit, `{id} {level}: {amount} {good} needs a storehouse`)
					end
					sum += amount
				end
				check(sum >= before, `{id} {level} is cheaper than the one before`)
				before = sum
			end
			expect(DeepSim.PowerCost(id, config.MostLevel)).toBe(nil)
		end
	end)

	test("power makes the golem stronger, and nonsense does not", function()
		local weak, strong = DeepSim.StatsOf({}), DeepSim.StatsOf(power(5))
		for _, key in { "Health", "Fist", "Pick", "Bag", "Heal" } do
			check(strong[key] > weak[key], key)
		end
		expect(DeepSim.StatsOf({ Skin = 1e9, Fists = -5 }).Health).toBe(DeepSim.StatsOf({ Skin = 20 }).Health)
		expect(DeepSim.StatsOf({ Fists = -5 }).Fist).toBe(RULES.Fist)
	end)

	test("a full bag lets go of stone for gems, never the other way", function()
		local miner = DeepSim.NewMiner(1, {})
		DeepSim.Pack(miner, { Stone = 100 })
		expect(count(miner.Bag)).toBe(RULES.Bag)
		local got = DeepSim.Pack(miner, { Gems = 3, Coal = 2 })
		expect(got).toEqual({ Gems = 3, Coal = 2 })
		expect(miner.Bag).toEqual({ Stone = RULES.Bag - 5, Gems = 3, Coal = 2 })
		miner.Bag = { Gems = RULES.Bag }
		expect(DeepSim.Pack(miner, { Stone = 4 })).toEqual({})
		expect(DeepSim.Spill(miner, 0.5)).toEqual({ Gems = RULES.Bag / 2 })
		expect(miner.Bag).toEqual({ Gems = RULES.Bag / 2 })
	end)

	h.section("The Deep: blows")

	test("a vein cracks, bursts and fills the bag, and grows back when nobody looks", function()
		local level, miner = quiet(1, 3)
		local index, dx, dz = standAt(level, miner, "Coal")
		local events = pass(level, 5, function()
			DeepSim.Hit(level, 1, dx, dz)
		end)
		check(find(events, "VeinHit") and find(events, "VeinBroken"), "not broken")
		expect(find(events, "Loot").Goods).toEqual({ Coal = 4, Stone = 1 })
		expect(level.Veins[index].Left).toBe(0)
		expect(miner.Mined).toBe(5)
		check(find(pass(level, 200), "VeinBack") == nil, "it grew back under their nose")
		miner.X, miner.Z = level.Map.Entry.X, level.Map.Entry.Z
		check(find(pass(level, 5), "VeinBack"), "it never grew back")
		miner.NextMob = math.huge
	end)

	test("blows keep their rhythm, and every third is a big one", function()
		local level, miner = quiet(1, 3)
		local _, dx, dz = standAt(level, miner, "Ore")
		local swings = {}
		for _, event in
			pass(level, 3, function()
				DeepSim.Hit(level, 1, dx, dz)
			end)
		do
			if event.Kind == "Swing" then
				table.insert(swings, event.Amount)
			end
		end
		check(#swings >= 6 and #swings <= 3 / RULES.Hit.Cooldown + 2, `{#swings} blows in three seconds`)
		expect(swings[1]).toBe(1)
		expect(swings[3]).toBe(3)
		expect(swings[4]).toBe(1)
	end)

	test("rich veins need a sharper pick, and a full bag breaks nothing", function()
		local level, miner = quiet(3, 3)
		local index, dx, dz = standAt(level, miner, "Gems")
		DeepSim.Hit(level, 1, dx, dz)
		expect(find(pass(level, DT), "TooHard").Amount).toBe(DeepConfig.Veins.Gems.Pick)
		DeepSim.SetPower(miner, power(5))
		miner.Bag = { Gems = miner.Stats.Bag }
		local events = pass(level, 1, function()
			DeepSim.Hit(level, 1, dx, dz)
		end)
		check(find(events, "Full"), "nobody said the bag is full")
		expect(level.Veins[index].Left).toBe(DeepConfig.Veins.Gems.Toughness)
	end)

	test("facing away hits nothing", function()
		local level, miner = quiet(1, 3)
		local index, dx, dz = standAt(level, miner, "Coal")
		DeepSim.Hit(level, 1, -dx, -dz)
		expect(level.Veins[index].Left).toBe(DeepConfig.Veins.Coal.Toughness)
	end)

	test("a blow is announced first, stepping aside or dashing saves", function()
		for _, way in { "stand", "step", "dash" } do
			local level, miner = quiet(1, 3)
			local _, dx, dz = standAt(level, miner, "Coal")
			mobAt(level, "Gnawling", miner.X - dx * 15, miner.Z - dz * 15)
			local events, warned = {}, nil
			for _ = 1, 40 do
				for _, event in DeepSim.Step(level, DT) do
					table.insert(events, event)
					if event.Kind == "Mark" and warned == nil then
						warned = level.Clock
						check(event.Seconds >= 0.5, "no time to react")
						if way == "step" then
							miner.X += dz * 12
							miner.Z += dx * 12
						end
					end
				end
				if way == "dash" and warned and level.Clock > warned + 0.4 and level.Clock < warned + 0.5 then
					DeepSim.Dash(level, 1)
				end
				if warned and level.Clock > warned + 0.7 then
					break
				end
			end
			check(warned, "it never attacked")
			check((find(events, "Hurt") ~= nil) == (way == "stand"), `{way}: {miner.Health}`)
			check((find(events, "Dodge") ~= nil) == (way == "dash"), way)
		end
	end)

	test("hitting a small mob while it winds up stops its attack", function()
		local level, miner = quiet(1, 3)
		local _, dx, dz = standAt(level, miner, "Coal")
		mobAt(level, "Gnawling", miner.X - dx * 12, miner.Z - dz * 12)
		local events = pass(level, 0.1)
		check(find(events, "Mark"), "no warning")
		DeepSim.Hit(level, 1, -dx, -dz)
		check(find(pass(level, 0.1), "Cancel"), "it went on")
		expect(#level.Marks).toBe(0)
	end)

	test("no mob comes into the light of a lift, and nothing hurts there", function()
		local level, miner = quiet(4, 3)
		miner.Health = 20
		local entry = level.Map.Entry
		for _, way in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local x, z = entry.X + way[1] * 45, entry.Z + way[2] * 45
			if DeepMap.IsOpen(level.Map, x, z) then
				mobAt(level, "Grumblehide", x, z)
				mobAt(level, "Spitcap", x, z)
			end
		end
		check(#level.Mobs >= 2, "nobody there")
		local events = pass(level, 10, function()
			for _, mob in level.Mobs do
				check(DeepSim.LiftAt(level.Map, mob.X, mob.Z) == nil, "a mob in the light")
			end
		end)
		check(find(events, "Hurt") == nil, "hurt in the light")
		expect(miner.Health).toBe(miner.Stats.Health)
	end)

	test("lurkstones wait, and wake when touched or stared at", function()
		local level = DeepSim.NewLevel(3, 1, 1)
		local miner = DeepSim.NewMiner(1, {})
		DeepSim.Enter(level, miner, level.Map.Entry)
		miner.NextMob, miner.NextFall = math.huge, math.huge
		local lurker = level.Mobs[1]
		expect(lurker.State).toBe("Hide")
		pass(level, 5)
		expect(lurker.State).toBe("Hide")
		miner.X, miner.Z = lurker.X + lurker.DX * 9, lurker.Z + lurker.DZ * 9
		check(find(pass(level, 2), "Woke"), "it sleeps on")
	end)

	test("friends share a vein: both get all of it, a bystander nothing", function()
		local level, miner = quiet(1, 3)
		local index, dx, dz = standAt(level, miner, "Ore")
		for id = 2, 3 do
			local friend = DeepSim.NewMiner(id, {})
			DeepSim.Enter(level, friend, level.Map.Entry)
			friend.X, friend.Z = miner.X, miner.Z
			friend.NextMob, friend.NextFall = math.huge, math.huge
		end
		pass(level, 5, function()
			if level.Veins[index].Left > 0 then
				DeepSim.Hit(level, 1, dx, dz)
				DeepSim.Hit(level, 2, dx, dz)
			end
		end)
		expect(level.Miners[1].Bag).toEqual({ Ore = 3, Stone = 1 })
		expect(level.Miners[2].Bag).toEqual({ Ore = 3, Stone = 1 })
		expect(level.Miners[3].Bag).toEqual({})
	end)

	h.section("The Deep: Hollowheart")

	test("it sleeps, wakes, shows all its attacks, can be beaten, and comes back", function()
		local level = DeepSim.NewLevel(5, 1, 1)
		level.Mobs = { level.Mobs[#level.Mobs] }
		local boss = level.Mobs[1]
		expect(boss.Kind).toBe("Hollowheart")
		expect(boss.State).toBe("Sleep")
		local miner = DeepSim.NewMiner(1, power(12))
		DeepSim.Enter(level, miner, level.Map.Entry)
		miner.NextMob, miner.NextFall = math.huge, math.huge
		miner.X, miner.Z = level.Map.Arena.X + 40, level.Map.Arena.Z
		local looks = {}
		for _, event in
			pass(level, 60, function()
				miner.Health = miner.Stats.Health
				-- They keep running from one side to the other
				if math.sqrt((boss.X - miner.X) ^ 2 + (boss.Z - miner.Z) ^ 2) < 24 then
					miner.X = level.Map.Arena.X + (if miner.X > level.Map.Arena.X then -45 else 45)
				end
			end)
		do
			if event.Kind == "Mark" then
				looks[event.Name] = true
			end
		end
		for _, attack in DeepConfig.Mobs.Hollowheart.Attacks do
			check(looks[attack.Look], `never saw {attack.Look}`)
		end
		local seconds, events = 0, {}
		while table.find(level.Mobs, boss) and seconds < 240 do
			local far = math.max(0.01, math.sqrt((boss.X - miner.X) ^ 2 + (boss.Z - miner.Z) ^ 2))
			miner.X, miner.Z = boss.X - 10, boss.Z
			if not DeepMap.IsOpen(level.Map, miner.X, miner.Z) then
				miner.X = boss.X + 10
			end
			miner.Health = miner.Stats.Health
			DeepSim.Hit(level, 1, (boss.X - miner.X) / 10, 0)
			for _, event in DeepSim.Step(level, DT) do
				table.insert(events, event)
			end
			seconds += DT
			check(far < 1e4)
		end
		check(seconds < 120, `took {seconds} seconds`)
		check((miner.Bag.Gems or 0) >= 14, "no gems")
		miner.X, miner.Z = level.Map.Entry.X, level.Map.Entry.Z
		pass(level, DeepConfig.Boss.BackSeconds + 1)
		local back = false
		for _, mob in level.Mobs do
			back = back or mob.Kind == "Hollowheart"
		end
		check(back, "it never came back")
	end)

	h.section("The Deep: simulated players")

	test("levels pay more the deeper, and are survivable with the strength of that hour", function()
		local worth = { Stone = 0.5, Coal = 0.8, Ore = 2, Gems = 12 }
		local before = 0
		for number, strength in { 0, 3, 6, 9, 13 } do
			local good = average(number, strength, 0.8)
			local poor = average(number, strength, 0.35)
			local value = 0
			for id, amount in good.Home do
				value += amount * worth[id]
			end
			check(value > before * 1.15, `level {number} is worth {value} a minute, the one before {before}`)
			before = value
			check(good.Falls < 0.2, `level {number}: a careful player falls {good.Falls} times a minute`)
			check(poor.Hurts > good.Hurts * 1.25, `level {number}: care makes no difference`)
			check(good.Beaten > 1, `level {number} is empty`)
			check(good.Most <= RULES.Danger.Together + DeepConfig.Levels[number].Hidden, "too many mobs")
		end
	end)

	test("too deep too early does not pay", function()
		local early, right = average(4, 1, 0.6), average(2, 3, 0.6)
		check(early.Falls > right.Falls + 0.05, `only {early.Falls} falls a minute`)
		check(early.Home.Ore < right.Home.Ore * 0.8, `{early.Home.Ore} ore a minute`)
	end)

	test("standing about in the dark does not pay", function()
		local level = DeepSim.NewLevel(2, 4, 4)
		local miner = DeepSim.NewMiner(1, power(3))
		DeepSim.Enter(level, miner, level.Map.Entry)
		local _ = standAt(level, miner, "Ore")
		check(find(pass(level, 240), "Down"), "nothing happened to them")
		expect(count(miner.Bag)).toBe(0)
	end)

	test("a step costs little, with six golems on one level", function()
		local level = DeepSim.NewLevel(5, 2, 2)
		for id = 1, 6 do
			local miner = DeepSim.NewMiner(id, power(20))
			miner.Stats.Health, miner.Health = 1e9, 1e9
			DeepSim.Enter(level, miner, level.Map.Entry)
			local vein = level.Map.Veins[id * 3]
			miner.X, miner.Z = vein.X + vein.DX * 9, vein.Z + vein.DZ * 9
		end
		local begun = os.clock()
		pass(level, 120)
		local each = (os.clock() - begun) / (120 / DT) * 1000
		print(string.format("  %.3f ms a step, %d mobs", each, #level.Mobs))
		check(each < 1, `{each} ms`)
	end)
end
