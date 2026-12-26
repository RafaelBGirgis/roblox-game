--!nonstrict
-- Every area of the Deep keeps the promises of its plan: everything asked for stands there on every day, all three
-- finds can be had, and its guardian shows all it can do and can be beaten with the strength of that hour. An area
-- without finds is not finished yet and is left out.
return function(h)
	local DeepConfig = h.load("Config/DeepConfig")
	local DeepMap = h.load("Sim/DeepMap")
	local Rooms = h.load("Config/Deep/Rooms")
	local DeepSim = h.load("Sim/DeepSim")
	local GoodsConfig = h.load("Config/GoodsConfig")
	local power = require("./deep_bot")(h).Power
	local test, check = h.test, h.check
	local DT = 1 / DeepConfig.Rules.StepRate
	local STRENGTH = { 0, 3, 6, 9, 13 }

	for number, plan in DeepConfig.Levels do
		if #plan.Finds == 0 then
			print(`  (level {number} is not finished: no finds)`)
			continue
		end
		h.section(`The Deep: {plan.Name}`)

		test("the plan names only what exists", function()
			check(plan.Boss and DeepConfig.Mobs[plan.Boss] and DeepConfig.Mobs[plan.Boss].Boss, "no guardian")
			for _, entry in plan.Mobs do
				check(DeepConfig.Mobs[entry.Kind], entry.Kind)
			end
			check(plan.Mobs[1].From == 0, "nobody comes at first")
			check(DeepConfig.Mobs[plan.Lurker or "Lurkstone"], "no such lurker")
			check(DeepConfig.Mobs[plan.Calls or "Gnawling"], "no such helper")
			for kind in plan.Veins do
				check(DeepConfig.Veins[kind], kind)
				for good in DeepConfig.Veins[kind].Loot do
					check(GoodsConfig[good] and table.find(DeepConfig.Worth, good), `{kind} holds {good}`)
				end
			end
			check(DeepSim.StatsOf({})[plan.Reward.Stat], `no such stat: {plan.Reward.Stat}`)
			check(plan.Reward.Share > 0 and plan.Reward.Share <= 0.25, "the reward is out of proportion")
			local from = {}
			local function give(find)
				if find then
					from[find] = (from[find] or 0) + 1
				end
			end
			give(DeepConfig.Mobs[plan.Boss].Find)
			for _, site in plan.Sites do
				give(site.Find)
				give(if site.All then site.All.Find else nil)
			end
			for index = 1, 3 do
				check(plan.Finds[index] and from[index], `find {index} can't be had`)
			end
		end)

		test("everything stands there on each of sixty days", function()
			for day = 1, 60 do
				local map = DeepMap.Make(number, day)
				check(map.Arena, "no arena")
				check(plan.Nook == nil or map.Nook, `day {day}: no secret room`)
				local have = {}
				for _, site in map.Sites do
					have[site.Kind] = (have[site.Kind] or 0) + 1
					local opened = DeepMap.Opened(map)
					check(DeepMap.IsOpen(opened, site.X, site.Z), `day {day}: {site.Kind} in the rock`)
					check(DeepSim.LiftAt(map, site.X, site.Z) == nil, `day {day}: {site.Kind} at a lift`)
				end
				local rooms = 0
				for name, site in plan.Sites do
					if site.Where == "Room" then
						rooms += have[name] or 0
						check((have[name] or 0) <= 1, `day {day}: {name} twice`)
					elseif site.Toughness then
						check(have[name] == site.Count, `day {day}: {have[name]} of {site.Count} {name}`)
					end
				end
				check(rooms == Rooms.PerLevel, `day {day}: {rooms} special rooms`)
				local vents, wanted = #map.Vents, 0
				vents -= if have.RoomTrapped then Rooms.Plates.Count else 0
				for _, hazard in plan.Hazards do
					wanted += if hazard.Where == "Place" then hazard.Count else 0
				end
				check(vents >= wanted * 0.6, `day {day}: {vents} of {wanted} dangerous places`)
				local arena, lift = map.Arena, map.Entry
				local far = math.sqrt((arena.X - lift.X) ^ 2 + (arena.Z - lift.Z) ^ 2)
				check(far > DeepConfig.Boss.Wakes + 30, `day {day}: the guardian wakes at the lift`)
			end
		end)

		test("the guardian shows all its blows and can be beaten", function()
			local level = DeepSim.NewLevel(number, 1, 1)
			local boss
			for _, mob in level.Mobs do
				boss = if mob.Kind == plan.Boss then mob else boss
			end
			level.Mobs, level.Vents = { boss }, {}
			check(boss.State == "Sleep", "it does not wait")
			local miner = DeepSim.NewMiner(1, power(STRENGTH[number]))
			DeepSim.Enter(level, miner, level.Map.Entry)
			miner.NextMob, miner.NextFall = math.huge, math.huge
			local arena = level.Map.Arena
			miner.X, miner.Z = arena.X + 40, arena.Z
			local looks, seconds = {}, 0
			local config = DeepConfig.Mobs[plan.Boss]
			-- First keeps its distance, then beats it from close by
			while seconds < 75 do
				miner.Health = miner.Stats.Health
				if math.sqrt((boss.X - miner.X) ^ 2 + (boss.Z - miner.Z) ^ 2) < config.Radius + 11 then
					miner.X = arena.X + (if miner.X > arena.X then -45 else 45)
				end
				for _, event in DeepSim.Step(level, DT) do
					if event.Kind == "Mark" then
						looks[event.Name] = true
					end
				end
				seconds += DT
			end
			for _, attack in config.Attacks do
				check(looks[attack.Look], `never saw {attack.Look}`)
			end
			local took = 0
			while table.find(level.Mobs, boss) and took < 240 do
				miner.X, miner.Z = boss.X - 10, boss.Z
				if not DeepMap.IsOpen(level.Map, miner.X, miner.Z) then
					miner.X = boss.X + 10
				end
				miner.Health = miner.Stats.Health
				DeepSim.Hit(level, 1, (boss.X - miner.X) / 10, 0)
				DeepSim.Step(level, DT)
				took += DT
			end
			print(string.format("  %s falls after %.0f seconds of blows without a pause", config.Name, took))
			check(took > 12 and took < 110, `took {took} seconds`)
		end)
	end
end
