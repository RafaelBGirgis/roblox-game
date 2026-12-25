--!nonstrict
-- The special rooms of the mine: the guarded coffer, the trapped one and the old rune stone.
return function(h)
	local DeepConfig = h.load("Config/DeepConfig")
	local DeepMap = h.load("Sim/DeepMap")
	local DeepSim = h.load("Sim/DeepSim")
	local Gear = h.load("Sim/Gear")
	local Rooms = h.load("Config/Deep/Rooms")
	local test, check, expect = h.test, h.check, h.expect
	local DT = 1 / DeepConfig.Rules.StepRate
	h.section("The Deep: special rooms")

	-- A level with a certain room, a hero beside it, and nothing else that could come
	local function enter(kind, number)
		for day = 1, 60 do
			local level = DeepSim.NewLevel(number or 1, day, 1)
			for index, site in level.Sites do
				if site.Kind == kind then
					level.Mobs = {}
					local party = { Hero = "Fieldstone", Level = 1, Crew = { Settlers = 4 } }
					local miner = DeepSim.NewMiner(1, {}, 0, party)
					DeepSim.Enter(level, miner, level.Map.Entry)
					miner.NextMob, miner.NextFall = math.huge, math.huge
					miner.X, miner.Z = site.X - 11, site.Z
					miner.Stats.Health, miner.Health = 1e6, 1e6
					return level, miner, site, index
				end
			end
		end
		error(`no {kind} in sixty days`)
	end

	local function run(level, seconds, each)
		local seen = {}
		for _ = 1, math.ceil(seconds / DT) do
			if each then
				each()
			end
			for _, event in DeepSim.Step(level, DT) do
				seen[event.Kind] = seen[event.Kind] or {}
				table.insert(seen[event.Kind], event)
			end
		end
		return seen
	end

	test("each kind comes on every level, two of them a day", function()
		for number = 1, #DeepConfig.Levels do
			local days = {}
			for day = 1, 30 do
				local count = 0
				for _, site in DeepMap.Make(number, day).Sites do
					if table.find(Rooms.Kinds, site.Kind) then
						days[site.Kind] = (days[site.Kind] or 0) + 1
						count += 1
					end
				end
				expect(count).toBe(Rooms.PerLevel)
			end
			for _, kind in Rooms.Kinds do
				check((days[kind] or 0) >= 8, `level {number}: {kind} on {days[kind]} of 30 days`)
			end
		end
	end)

	test("a guarded coffer opens when both waves are beaten", function()
		local level, miner, site = enter("RoomGuarded")
		miner.Stats.Pick, miner.Stats.Fist = 1e4, 1e4
		DeepSim.Hit(level, 1, 1, 0)
		local first = #level.Mobs
		check(first >= 2, "nobody guards it")
		check(DeepSim.Count(miner.Bag) == 0, "it opened at once")
		local seen = run(level, 40, function()
			local mob = level.Mobs[1]
			if mob then
				miner.X, miner.Z = mob.X - 6, mob.Z
				DeepSim.Hit(level, 1, 1, 0)
			end
		end)
		expect(#(seen.Guards or {})).toBe(1)
		expect(#(seen.GuardsDown or {})).toBe(1)
		expect(#(seen.Spoils or {})).toBe(1)
		expect(seen.Spoils[1].Name).toBe("Room")
		check(DeepSim.Count(miner.Bag) > 0, "nothing in it")
		check(site.Left <= 0 and #level.Fights == 0, "it is not over")
	end)

	test("guards that are left alone go, and the coffer closes again", function()
		local level, miner, site = enter("RoomGuarded")
		miner.Stats.Pick = 1e4
		DeepSim.Hit(level, 1, 1, 0)
		run(level, 1)
		miner.Mates = {}
		DeepSim.Leave(level, 1)
		local seen = run(level, DeepConfig.Rules.ForgetSeconds + 20)
		check(seen.GuardsDown == nil, "it opened for nobody")
		check(seen.SiteBack and site.Left > 0 and #level.Fights == 0, "it stays broken")
	end)

	test("the plates strike one after the other, and rest when the coffer is open", function()
		local level, miner, site = enter("RoomTrapped")
		miner.X = site.X
		local seen = run(level, 12)
		local last
		local count = 0
		for _, mark in seen.Mark or {} do
			if mark.Name == Rooms.Hazard then
				count += 1
				check(last == nil or last ~= mark.X * 1000 + mark.Z, "the same plate twice")
				last = mark.X * 1000 + mark.Z
			end
		end
		check(count >= 12 and count <= 18, `{count} strikes in 12 seconds`)
		check(seen.Hurt == nil, "it hurts beside the coffer")
		miner.Stats.Pick, miner.X = 1e4, site.X - 11
		level.Mobs = {}
		DeepSim.Hit(level, 1, 1, 0)
		seen = run(level, 0.1)
		expect(#(seen.Spoils or {})).toBe(1)
		run(level, 2)
		for _, mark in run(level, 8).Mark or {} do
			check(mark.Name ~= Rooms.Hazard, "the plates go on")
		end
	end)

	test("a rune stone makes everybody near strike harder for a while", function()
		local level, miner, site = enter("RoomShrine")
		miner.Stats.Pick = 1e4
		DeepSim.Hit(level, 1, 1, 0)
		local does = DeepConfig.Levels[1].Sites.RoomShrine.Does
		expect(miner.Bless).toBe(does.Share)
		check(site.Left <= 0)
		local seen = run(level, does.Seconds + 1)
		check(seen.Bless and seen.BlessOver and miner.Bless == 0, "it never ends")
	end)

	test("a level's coffers hold a weapon or an armour once a day", function()
		local state = { Expeditions = {} }
		local id = Gear.Find(state, 5, "Room", 10, "Clay", 0, 0)
		check(id == "EmberBlade" or id == "HollowMail", tostring(id))
		check(Gear.Find(state, 5, "Room", 10, "Clay", 0, 0) == nil, "twice a day")
		check(Gear.Find(state, 5, "Guardian", 10, "Clay", 0.99, 0) ~= nil, "the guardian has its own")
		check(Gear.Find(state, 5, "Room", 11, "Clay", 0.99, 0) ~= nil, "not the next day")
	end)
end
