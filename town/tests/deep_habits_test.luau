--!nonstrict
-- What the areas of the Deep can be made of: habits of mobs, sites, hazards, the secret room and finds. Every test
-- lends a level something and takes it back.
return function(h)
	local DeepConfig = h.load("Config/DeepConfig")
	local DeepMap = h.load("Sim/DeepMap")
	local DeepSim = h.load("Sim/DeepSim")
	local expect, test, check = h.expect, h.test, h.check
	local DT = 1 / DeepConfig.Rules.StepRate
	local FIST = DeepConfig.Rules.Fist

	-- Sets the keys, runs, and puts everything back
	local function lend(target, changes, run)
		local before = {}
		for key, value in changes do
			before[key] = if target[key] == nil then "nothing" else target[key]
			target[key] = value
		end
		local ok, problem = pcall(run)
		for key, value in before do
			target[key] = if value == "nothing" then nil else value
		end
		if not ok then
			error(problem, 0)
		end
	end

	local function quiet(number)
		local level = DeepSim.NewLevel(number, 1, 3)
		level.Mobs, level.Vents = {}, {}
		local miner = DeepSim.NewMiner(1, {})
		DeepSim.Enter(level, miner, level.Map.Entry)
		miner.NextMob, miner.NextFall, miner.SafeUntil = math.huge, math.huge, 0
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

	local function mobAt(level, kind, x, z)
		local mob = table.clone(DeepSim.NewLevel(3, 1, 1).Mobs[1])
		local health = DeepConfig.Mobs[kind].Health
		level.NextId += 1
		mob.Id, mob.Kind, mob.X, mob.Z, mob.State, mob.Until = level.NextId, kind, x, z, "Hunt", 0
		mob.Health, mob.MaxHealth, mob.Helpers = health, health, {}
		table.insert(level.Mobs, mob)
		return mob
	end

	-- In the middle of a hall, with a mob to the right
	local function meet(kind, far)
		local level, miner = quiet(1)
		local hall = level.Map.Halls[1]
		miner.X, miner.Z, miner.Safe = hall.X, hall.Z, false
		local mob = mobAt(level, kind, hall.X + far, hall.Z)
		mob.DX, mob.DZ = -1, 0
		return level, miner, mob
	end

	local gnawling, grumblehide = DeepConfig.Mobs.Gnawling, DeepConfig.Mobs.Grumblehide

	h.section("The Deep: habits of mobs")

	test("a shield stops blows from the front, not from behind or while it rests", function()
		lend(grumblehide, { Shield = 0.2 }, function()
			local level, _, mob = meet("Grumblehide", 12)
			DeepSim.Hit(level, 1, 1, 0)
			expect(mob.MaxHealth - mob.Health).toBe(FIST * 0.2)
			mob.DX = 1
			level.Clock += 1
			DeepSim.Hit(level, 1, 1, 0)
			expect(mob.MaxHealth - mob.Health).toBe(FIST * 1.2)
			mob.DX, mob.State = -1, "Rest"
			level.Clock += 5
			DeepSim.Hit(level, 1, 1, 0)
			expect(mob.MaxHealth - mob.Health).toBe(FIST * 2.2)
		end)
	end)

	test("one falls apart into others, and one bursts", function()
		local burst = { Look = "Slam", Damage = 9, Warning = 0.8, Rest = 0, Range = 0, Radius = 14, Push = 0 }
		lend(gnawling, { Splits = { Kind = "Spitcap", Count = 2 }, Bursts = burst }, function()
			local level, miner, mob = meet("Gnawling", 9)
			mob.Health = 1
			DeepSim.Hit(level, 1, 1, 0)
			local events = pass(level, DT)
			check(find(events, "MobDown") and find(events, "Rise") and find(events, "Mark"), "not all happened")
			expect(#level.Mobs).toBe(2)
			local before = miner.Health
			pass(level, 1)
			check(miner.Health < before, "the burst hurt nobody")
		end)
	end)

	test("a thief runs with part of the bag, and gives it back when beaten", function()
		lend(gnawling, { Steals = { Share = 0.5, Seconds = 6 }, Loot = {} }, function()
			for _, caught in { true, false } do
				local level, miner, mob = meet("Gnawling", 15)
				miner.Bag = { Ore = 10 }
				check(find(pass(level, 3), "Stolen"), "it took nothing")
				expect(miner.Bag).toEqual({ Ore = 5 })
				check(mob.State == "Flee" or mob.State == "Rest", mob.State)
				if caught then
					mob.X, mob.Z, mob.Health = miner.X + 9, miner.Z, 1
					miner.HitAt = 0
					DeepSim.Hit(level, 1, 1, 0)
					expect(miner.Bag).toEqual({ Ore = 10 })
				else
					check(find(pass(level, 9), "Gone"), "it never got away")
					expect(#level.Mobs).toBe(0)
				end
			end
		end)
	end)

	test("one mends the others", function()
		lend(grumblehide, { Mends = { Radius = 60, Share = 0.1 } }, function()
			local level, miner, mob = meet("Gnawling", 70)
			mobAt(level, "Grumblehide", mob.X, mob.Z)
			miner.Down = true
			mob.Health = 1
			pass(level, 3)
			check(mob.Health > mob.MaxHealth * 0.2, `{mob.Health}`)
		end)
	end)

	test("one that burrows can't be hit until it comes up", function()
		lend(gnawling, { Burrows = 20 }, function()
			local level, _, mob = meet("Gnawling", 50)
			pass(level, 0.1)
			expect(mob.State).toBe("Under")
			mob.X -= 38
			DeepSim.Hit(level, 1, 1, 0)
			expect(mob.Health).toBe(mob.MaxHealth)
			check(find(pass(level, 0.2), "Woke"), "it did not come up")
			pass(level, 0.7)
			check(mob.State ~= "Under" and mob.State ~= "Rise", mob.State)
		end)
	end)

	test("a fan is one blow with many marks, a named look does what it is like, and ground goes on hurting", function()
		local attack = table.clone(gnawling.Attacks[1])
		attack.Look, attack.Like = "Thorns", "Line"
		attack.Fan = { Count = 3, Degrees = 30 }
		attack.Stay = { Seconds = 2, Every = 0.5, Share = 0.5 }
		lend(gnawling, { Attacks = { attack } }, function()
			local level, miner, mob = meet("Gnawling", 15)
			local marks, hurts = 0, 0
			for _, event in pass(level, 0.1) do
				marks += if event.Kind == "Mark" and event.Name == "Thorns" then 1 else 0
			end
			expect(marks).toBe(3)
			local x = mob.X
			for _, event in pass(level, attack.Warning) do
				hurts += if event.Kind == "Hurt" then 1 else 0
			end
			expect(hurts).toBe(1)
			expect(mob.X).toBe(x)
			mob.State, mob.Until = "Rest", math.huge
			for _, event in pass(level, 2.5) do
				hurts += if event.Kind == "Hurt" then 1 else 0
			end
			check(hurts >= 3 and hurts <= 5, `{hurts} times`)
			expect(#level.Marks).toBe(0)
			check(miner.Health > 0)
		end)
	end)

	h.section("The Deep: sites, hazards and the secret room")

	local plan = DeepConfig.Levels[1]
	local function site(does, more)
		local made = {
			Name = "Bell",
			Text = "It rings.",
			Where = "Hall",
			Count = 1,
			Size = 8,
			Toughness = 20,
			Back = 5,
			Does = does,
		}
		for key, value in more or {} do
			made[key] = value
		end
		return made
	end

	local function strike(level, miner, index)
		local place = level.Sites[index]
		miner.X, miner.Z, miner.Safe = place.X - 9, place.Z, false
		if not DeepMap.IsOpen(level.Map, miner.X, miner.Z) then
			miner.X, miner.Z = place.X, place.Z
		end
		local events = pass(level, 1.6, function()
			if place.Left > 0 then
				DeepSim.Hit(level, 1, 1, 0)
			end
		end)
		return events, place
	end

	test("a site is struck, does what it says, and comes back", function()
		lend(plan, { Sites = { Bell = site({ Kind = "Stun", Radius = 90, Seconds = 4 }, { Find = 2 }) } }, function()
			local level, miner = quiet(1)
			local place = level.Sites[1]
			local mob = mobAt(level, "Grumblehide", place.X, place.Z + 60)
			local events = strike(level, miner, 1)
			expect(find(events, "SiteUsed").Name).toBe("It rings.")
			expect(find(events, "Find").Amount).toBe(2)
			expect(mob.State).toBe("Stun")
			check(find(pass(level, 6), "SiteBack") and place.Left == 20, "it never came back")
		end)
	end)

	test("a lamp keeps mobs away and everybody whole, but is no lift", function()
		lend(plan, { Sites = { Bell = site({ Kind = "Lamp", Radius = 40, Seconds = 8 }) } }, function()
			local level, miner = quiet(1)
			local _, place = strike(level, miner, 1)
			check(miner.Lamp and not miner.Safe, "not in the light")
			local mob = mobAt(level, "Grumblehide", place.X + 20, place.Z)
			check(find(pass(level, 5), "Hurt") == nil, "hurt in the light")
			check(math.sqrt((mob.X - place.X) ^ 2 + (mob.Z - place.Z) ^ 2) >= 19, "it came closer")
			pass(level, 4)
			check(not miner.Lamp, "it burns for ever")
		end)
	end)

	test("a burst hurts mobs, calm makes the Deep forget, and a heal heals", function()
		local attack =
			{ Look = "Slam", Damage = 0, Foes = 50, Warning = 0.5, Rest = 0, Range = 0, Radius = 40, Push = 0 }
		lend(plan, { Sites = { Bell = site({ Kind = "Burst", Attack = attack }) } }, function()
			local level, miner = quiet(1)
			local place = level.Sites[1]
			mobAt(level, "Gnawling", place.X, place.Z + 30)
			check(find(strike(level, miner, 1), "MobDown"), "nobody fell")
			expect(miner.Beaten).toBe(1)
		end)
		lend(plan, { Sites = { Bell = site({ Kind = "Calm", Radius = 60, Steps = 3 }) } }, function()
			local level, miner = quiet(1)
			miner.Out = 200
			strike(level, miner, 1)
			check(DeepSim.Danger(miner) < 1.3, `{DeepSim.Danger(miner)}`)
		end)
		lend(plan, { Sites = { Bell = site({ Kind = "Heal", Radius = 60, Share = 0.5 }) } }, function()
			local level, miner = quiet(1)
			miner.Health, miner.HurtAt = 10, 1e9
			strike(level, miner, 1)
			expect(miner.Health).toBe(10 + miner.Stats.Health * 0.5)
		end)
	end)

	test("a group counts only when all are used in time", function()
		local all = { Within = 30, Text = "All of them!", Does = { Kind = "Loot", Loot = { Gems = 5 } }, Find = 3 }
		lend(plan, { Sites = { Bell = site({ Kind = "None" }, { Count = 3, All = all, Back = 100 }) } }, function()
			local level, miner = quiet(1)
			expect(#level.Sites).toBe(3)
			strike(level, miner, 1)
			pass(level, 31)
			check(level.Sites[1].Left > 0, "the first one waits for ever")
			strike(level, miner, 1)
			strike(level, miner, 2)
			local events = strike(level, miner, 3)
			expect(find(events, "SitesDone").Name).toBe("All of them!")
			expect(find(events, "Find").Amount).toBe(3)
			expect(miner.Bag.Gems).toBe(5)
		end)
	end)

	test("places are dangerous for mobs too, and only near a golem", function()
		local attack = {
			Look = "Geyser",
			Like = "Slam",
			Damage = 10,
			Foes = 30,
			Warning = 1,
			Rest = 0,
			Range = 0,
			Radius = 12,
			Push = 0,
		}
		local hazard = { Name = "Geyser", Where = "Place", Count = 5, Every = { 2, 3 }, Attack = attack }
		lend(plan, { Hazards = { hazard } }, function()
			local level = DeepSim.NewLevel(1, 1, 3)
			local miner = DeepSim.NewMiner(1, {})
			DeepSim.Enter(level, miner, level.Map.Entry)
			miner.NextMob = math.huge
			expect(#level.Vents).toBe(5)
			local vent = level.Vents[1]
			for _, other in level.Vents do
				check(DeepSim.LiftAt(level.Map, other.X, other.Z) == nil, "in the light of a lift")
			end
			miner.X, miner.Z, miner.Safe = 0, 0, false
			check(find(pass(level, 5), "Mark") == nil, "it blows for nobody")
			miner.X, miner.Z = vent.X, vent.Z
			mobAt(level, "Gnawling", vent.X + 4, vent.Z).Until = math.huge
			level.Mobs[1].State = "Rest"
			local events = pass(level, 5)
			check(find(events, "Hurt") and find(events, "MobHit"), "it hurt only one of them")
		end)
	end)

	test("the secret room is shut until its wall is struck down, every day", function()
		local sites = { Chest = site({ Kind = "Loot", Loot = { Gems = 3 } }, { Where = "Nook" }) }
		lend(plan, { Nook = { Toughness = 50, Text = "A secret room!" }, Sites = sites }, function()
			for day = 1, 40 do
				local map = DeepMap.Make(1, day)
				local nook = map.Nook
				check(nook, `no secret room on day {day}`)
				local opened = DeepMap.Opened(map)
				check(not DeepMap.IsOpen(map, nook.Room.X, nook.Room.Z), "open from the start")
				check(DeepMap.IsOpen(opened, nook.Room.X, nook.Room.Z), "never open")
				local entry = DeepMap.CellAt(map.Size, map.Entry.X, map.Entry.Z)
				local field = DeepMap.Field(opened, entry, math.huge)
				for _, cell in nook.Cells do
					check(field[cell], `day {day}: a corner of it is shut off`)
				end
				expect(map.Sites[1].X).toBe(nook.Room.X)
			end
			local level, miner = quiet(1)
			local nook = level.Map.Nook
			miner.X, miner.Z, miner.Safe = nook.X + nook.DX * 12, nook.Z + nook.DZ * 12, false
			local events = pass(level, 4, function()
				DeepSim.Hit(level, 1, -nook.DX, -nook.DZ)
			end)
			check(find(events, "NookOpen"), "the wall stands")
			check(DeepMap.Clear(level.Map, miner.X, miner.Z, nook.Room.X, nook.Room.Z), "no way in")
		end)
	end)

	test("three finds of a level make a golem stronger", function()
		lend(plan, { Reward = { Name = "", Text = "", Stat = "Health", Share = 0.5 } }, function()
			local finds = DeepSim.WithFind(DeepSim.WithFind(0, 1, 1), 1, 3)
			check(
				DeepSim.HasFind(finds, 1, 3) and not DeepSim.HasFind(finds, 1, 2) and not DeepSim.HasFind(finds, 2, 1)
			)
			local before = DeepSim.StatsOf({}, finds).Health
			expect(DeepSim.StatsOf({}, DeepSim.WithFind(finds, 1, 2)).Health).toBe(before + 50)
		end)
	end)

	h.section("The Deep: guardians and those who follow a hero")

	test("a guardian hard pressed rages once, and strikes its rage first", function()
		for number = 1, #DeepConfig.Levels do
			local level, miner = quiet(number)
			local fresh = DeepSim.NewLevel(number, 1, 3)
			for _, mob in fresh.Mobs do
				if DeepConfig.Mobs[mob.Kind].Boss then
					table.insert(level.Mobs, mob)
				end
			end
			local boss = level.Mobs[1]
			local fury = DeepConfig.Mobs[boss.Kind].Fury
			check(fury and fury.Attack and #fury.Text > 0, `{boss.Kind} has no rage`)
			miner.X, miner.Z, miner.Health = boss.X + 14, boss.Z, math.huge
			pass(level, 3)
			boss.Health = boss.MaxHealth * 0.2
			local furies = 0
			for _, event in pass(level, 12) do
				furies += if event.Kind == "Fury" then 1 else 0
			end
			expect(furies).toBe(1)
			check(boss.Furious, `{boss.Kind} is calm`)
		end
	end)

	test("they stand round a creature, not between it and the hero", function()
		local party = { Hero = "Clay", Level = 1, Crew = { Settlers = 4 }, Gift = {} }
		local level = DeepSim.NewLevel(1, 1, 3)
		level.Mobs, level.Vents, level.Veins = {}, {}, {}
		local miner = DeepSim.NewMiner(1, {}, 0, party)
		DeepSim.Enter(level, miner, level.Map.Entry)
		local hall = level.Map.Halls[1]
		miner.X, miner.Z, miner.Safe, miner.SafeUntil = hall.X - 12, hall.Z, false, 0
		miner.NextMob, miner.NextFall = math.huge, math.huge
		local mob = mobAt(level, "Grumblehide", hall.X, hall.Z)
		for _, mate in miner.Mates do
			mate.X, mate.Z = hall.X - 14, hall.Z + mate.Slot
		end
		pass(level, 2, function()
			mob.X, mob.Z, mob.Health = hall.X, hall.Z, mob.MaxHealth
			miner.X, miner.Z, miner.Health = hall.X - 12, hall.Z, miner.Stats.Health
			for _, mate in miner.Mates do
				mate.Health = mate.MaxHealth
			end
		end)
		check(#miner.Mates == 4, "somebody is missing")
		for _, mate in miner.Mates do
			check(math.abs(mate.Z - hall.Z) > 3 or mate.X > hall.X, `{mate.Slot} stands before the hero`)
		end
	end)
end
