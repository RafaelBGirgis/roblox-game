--!nonstrict
-- The giants wake (WAR.md, mode Giants): the seven who can, their ways over the land, their blows, kneeling, and how it ends for one
-- player who fights, for one who only looks on, and for four.
return function(h)
	local test, check, expect = h.test, h.check, h.expect
	local Colossus = h.load("Colossus")
	local GiantsConfig = h.load("Config/Modes/Giants")
	local GiantsSim = h.load("Sim/War/GiantsSim")
	local GolemConfig = h.load("Config/GolemConfig")
	local GiantsField = h.load("Sim/War/GiantsField")
	local ModeConfig = h.load("Config/ModeConfig")
	local RealmConfig = h.load("Config/RealmConfig")
	local RegionConfig = h.load("Config/RegionConfig")
	local WarConfig = h.load("Config/WarConfig")
	local WarSim = h.load("Sim/WarSim")
	local FIELD = h.load("World/Battlefield")
		.New({ Land = "RedSteps", Flat = GiantsConfig.Field.Flat, Castle = "Rustgate" })
	local DT = WarConfig.StepSeconds
	local MOVES = WarConfig.Golem.Moves

	local function far(ax, az, bx, bz)
		return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
	end

	local function near(value, wanted, most)
		check(math.abs(value - wanted) <= most, `{value}, not {wanted}`)
	end

	local function begin(id, players, seed)
		seed = seed or 11
		local war = WarSim.New(function()
			seed = (seed * 48271) % 2147483647
			return seed / 2147483647
		end, nil, FIELD)
		local fight = GiantsSim.New(war, id, players, FIELD)
		local bots, spots = {}, {}
		for index = 1, players do
			local side = 100 + index
			WarSim.AddSide(war, side, { Name = "Bot", Team = GiantsConfig.Players, Color = "Blue" })
			local x, z = GiantsField.StartOf(FIELD, spots)
			table.insert(spots, { x, z })
			local body = WarSim.AddBody(war, {
				Side = side,
				Kind = "Golem",
				Name = "Bot",
				X = x,
				Z = z,
				Radius = WarConfig.Golem.Radius,
				Health = WarConfig.Golem.Health,
			})
			WarSim.SetTroops(war, side, GiantsConfig.Troops)
			for _, kind in GiantsConfig.Squads do
				WarSim.AddSquad(war, side, kind, x + 20, z)
			end
			table.insert(
				bots,
				{ Side = side, Body = body.Id, Ready = { Stomp = 0, Throw = 0 }, Blows = {}, UpAt = nil }
			)
		end
		return fight, bots
	end

	-- Walks to him, stomps and throws when it can, sends its squads at him. It steps out of a ring `care` of the time
	local function play(fight, bot, care)
		local war = fight.War
		local me, him = war.Bodies[bot.Body], war.Bodies[fight.Body]
		if me.Down then
			bot.UpAt = bot.UpAt or war.Clock + WarConfig.Golem.DownSeconds
			if war.Clock >= bot.UpAt then
				bot.UpAt = nil
				WarSim.RaiseBody(war, me.Id, me.Most * WarConfig.Golem.UpShare)
			end
			return
		end
		if him == nil or him.Down or him.Safe then
			return
		end
		for index = #bot.Blows, 1, -1 do
			local blow = bot.Blows[index]
			if war.Clock >= blow.At then
				table.remove(bot.Blows, index)
				local x, z = if blow.X then blow.X else me.X, if blow.Z then blow.Z else me.Z
				WarSim.Strike(war, bot.Side, x, z, MOVES[blow.Move].Radius, MOVES[blow.Move].Bodies, "Bodies")
			end
		end
		for _, kind in GiantsConfig.Squads do -- everybody out, as with Call
			WarSim.Recruit(war, bot.Side, kind)
		end
		local mine = {}
		for id, squad in war.Squads do
			if squad.Side == bot.Side and squad.Order.Body ~= him.Id then
				table.insert(mine, id)
			end
		end
		if #mine > 0 then
			WarSim.Order(war, bot.Side, mine, { Do = "Attack", Body = him.Id })
		end
		local goX, goZ = him.X, him.Z
		local away = false
		for _, spot in fight.Spots do
			if far(spot.X, spot.Z, me.X, me.Z) < spot.Radius + 8 and war.Random() < care then
				goX, goZ, away = me.X * 2 - spot.X + 0.1, me.Z * 2 - spot.Z, true
			end
		end
		local gap = far(me.X, me.Z, him.X, him.Z)
		if away or gap > him.Radius + 30 then
			local long = math.max(0.1, far(goX, goZ, me.X, me.Z))
			WarSim.MoveBody(war, me.Id, me.X + (goX - me.X) / long * 45 * DT, me.Z + (goZ - me.Z) / long * 45 * DT)
		end
		for _, move in { "Stomp", "Throw" } do
			local reach = if move == "Stomp" then MOVES.Stomp.Radius + him.Radius - 4 else MOVES.Throw.Range
			if war.Clock >= bot.Ready[move] and gap < reach then
				bot.Ready[move] = war.Clock + MOVES[move].Cooldown
				table.insert(bot.Blows, {
					Move = move,
					At = war.Clock + MOVES[move].WindUp,
					X = if move == "Throw" then him.X else nil,
					Z = if move == "Throw" then him.Z else nil,
				})
			end
		end
	end

	local function run(fight, bots, care, each)
		local notes = {}
		while not fight.Over and fight.War.Clock < 1200 do
			for _, bot in bots do
				if care then
					play(fight, bot, care)
				end
			end
			WarSim.Step(fight.War, DT)
			for _, note in GiantsSim.Step(fight, DT) do
				note.At = fight.War.Clock
				table.insert(notes, note)
			end
			if each then
				each()
			end
		end
		return notes
	end
	local function count(notes, kind)
		local many = 0
		for _, note in notes do
			many += if note.Kind == kind then 1 else 0
		end
		return many
	end

	test("each area has one giant who can wake, and what he is made of exists", function()
		local seen = {}
		for id, giant in GiantsConfig.Giants do
			check(RegionConfig.Regions[giant.Region] ~= nil and not seen[giant.Region], id)
			seen[giant.Region] = true
			check(GolemConfig.Kinds[giant.Kind] ~= nil, `{id}: stone`)
			check(Colossus.Moves[giant.Power.Move] ~= nil, `{id}: move`)
			check(GiantsConfig.Colors[giant.Power.Look] ~= nil, `{id}: look`)
			check(#giant.Power.Text <= 80 and #giant.Story <= 90, `{id}: long words`)
			check(RealmConfig.Realms[giant.Realm] ~= nil, `{id}: {giant.Realm}`)
		end
		expect(seen.Home, nil) -- Old Moss stays where he is
	end)

	test("nobody stops him: the castle falls, and it takes a while", function()
		for id in GiantsConfig.Giants do
			local fight, bots = begin(id, 1)
			-- The bot sits far away
			WarSim.MoveBody(fight.War, bots[1].Body, FIELD.X, -900)
			local notes = run(fight, bots, nil)
			expect(notes[#notes].Kind, "Lost")
			expect(count(notes, "Falls"), 1)
			local seconds = fight.War.Clock
			print(`  {id}: {seconds // 1} s alone`)
			check(seconds > 150 and seconds < 420, `{id}: {seconds} s`)
			expect(GiantsSim.CoinsFor(fight), GiantsConfig.Coins.Lost)
		end
	end)

	test("one golem who fights puts him to sleep, whoever he is, in a few minutes", function()
		for id in GiantsConfig.Giants do
			local won, all, falls = 0, 0, 0
			for seed = 1, 6 do
				local fight, bots = begin(id, 1, seed * 17)
				local notes = run(fight, bots, 0.6)
				if notes[#notes].Kind == "Won" then
					won += 1
					expect(count(notes, "Kneels"), 3)
				end
				all += fight.War.Clock
				falls += count(notes, "Falls")
			end
			print(`  {id}: {won} of 6 won, {all / 6 // 1} s, {falls / 6} castles`)
			check(won >= 4, `{id}: only {won} of 6 won`)
			check(all / 6 > 110 and all / 6 < 360, `{id}: {all / 6} s`)
		end
	end)

	test("there are soldiers with him until the end, and they run out of his rings", function()
		for _, id in { "Ember", "SnowedIn", "Eldest" } do
			local empty, all = 0, 0
			local fight, bots = begin(id, 1, 51)
			run(fight, bots, 0.6, function()
				if fight.Phase == "March" or fight.Phase == "Siege" or fight.Phase == "Kneel" then
					all += 1
					empty += if WarSim.CountSquads(fight.War, bots[1].Side) == 0 then 1 else 0
				end
			end)
			print(`  {id}: {all * DT // 1} s, without soldiers for {empty * DT // 1} s`)
			check(empty / all < 0.15, `{id}: {empty / all}`)
		end
		local fight = begin("Ember", 1)
		while fight.Phase == "Wake" do
			WarSim.Step(fight.War, DT)
			GiantsSim.Step(fight, DT)
		end
		local him = fight.War.Bodies[fight.Body]
		local squad = WarSim.AddSquad(fight.War, 101, "Spears", him.X + 90, him.Z)
		local now = fight.War.Clock
		table.insert(fight.Spots, {
			X = squad.X + 8,
			Z = squad.Z,
			Radius = 24,
			From = now,
			At = now + 2,
			Look = "Blow",
			Golems = 0,
			Squads = 30,
			Walls = 0,
		})
		local x, before = squad.X + 8, squad.Health
		for _ = 1, 11 do
			WarSim.Step(fight.War, DT)
			GiantsSim.Step(fight, DT)
		end
		check(far(squad.X, squad.Z, x, him.Z) > 24, `still in it: {squad.X - x}`)
		expect(squad.Health, before)
	end)

	test("four golems need about as long as one, and it is not over at once", function()
		local fight, bots = begin("Eldest", 4)
		local notes = run(fight, bots, 0.6)
		expect(notes[#notes].Kind, "Won")
		print(`  four: {fight.War.Clock // 1} s`)
		check(fight.War.Clock > 90, `{fight.War.Clock} s`)
	end)

	test("he is announced: every ring is seen long enough, and none is left when he kneels", function()
		local fight, bots = begin("Ember", 1)
		local least, kinds = math.huge, {}
		run(fight, bots, 0.6, function()
			for _, spot in fight.Spots do
				least = math.min(least, spot.At - spot.From)
				kinds[spot.Look] = true
			end
			if fight.Phase == "Kneel" or fight.Phase == "Sleep" then
				expect(#fight.Spots, 0)
			end
			check(#fight.Spots <= 12, "too many rings")
		end)
		check(least >= 1.4, `only {least} s`)
		check(kinds.Fire and kinds.Blow, "no embers or no blows")
	end)

	test("a slam lands where Colossus puts the fist", function()
		local slams, each = 0, {}
		for seed = 11, 15 do -- one fight alone may see few of them
			local fight, bots = begin("Ember", 1, seed)
			local last
			local before = slams
			run(fight, bots, 0.3, function()
				local act = fight.Act
				if act and act ~= last and act.Move == "Slam" then
					last = act
					local him = fight.War.Bodies[fight.Body]
					local units = far(act.X, act.Z, him.X, him.Z) / fight.Giant.Scale
					check(units >= Colossus.ReachLeast - 0.01 and units <= Colossus.ReachMost + 0.01, `{units}`)
					local dx, dz = act.X - him.X, act.Z - him.Z
					local right = dx * math.cos(fight.Turn) - dz * math.sin(fight.Turn)
					check((right < 0) == (act.Side == "Left") or math.abs(right) < 0.1, "the other arm")
					check(fight.Spots[1] ~= nil and far(fight.Spots[1].X, fight.Spots[1].Z, act.X, act.Z) < 0.2, "ring")
					slams += 1
				end
			end)
			table.insert(each, slams - before)
		end
		check(slams >= 10, table.concat(each, ", ") .. " slams")
		print("  slams: " .. table.concat(each, ", "))
	end)

	test("on his knees blows count for more", function()
		local fight, bots = begin("Ember", 1)
		local him = fight.War.Bodies[fight.Body]
		while fight.Phase == "Wake" do
			WarSim.Step(fight.War, DT)
			GiantsSim.Step(fight, DT)
		end
		check(not him.Safe, "still safe")
		WarSim.HurtBody(fight.War, him.Id, him.Most * 0.26, bots[1].Side)
		GiantsSim.Step(fight, DT)
		expect(fight.Phase, "Kneel")
		local before = him.Health
		WarSim.HurtBody(fight.War, him.Id, 100, bots[1].Side)
		GiantsSim.Step(fight, DT)
		near(before - him.Health, 100 * GiantsConfig.Kneel.Hurt, 0.01)
	end)

	test("somebody joins: he is as tired as before", function()
		local fight = begin("Ember", 1)
		local him = fight.War.Bodies[fight.Body]
		him.Health = him.Most * 0.6
		GiantsSim.SetPlayers(fight, 3)
		near(him.Health / him.Most, 0.6, 1e-6)
		near(him.Most, GiantsSim.HealthFor(3), 1e-6)
		GiantsSim.SetPlayers(fight, 1)
		near(him.Most, GiantsConfig.Health, 1e-6)
	end)

	test("what is sent is small, and the mode has its entry", function()
		local fight, bots = begin("SnowedIn", 1)
		local most = 0
		run(fight, bots, 0.6, function()
			most = math.max(most, #GiantsSim.View(fight).Spots)
		end)
		check(most <= 12, `{most}`)
		check(ModeConfig.Giants ~= nil and ModeConfig.Giants.Open, "no entry")
	end)

	test("eight players have room between him and the castle", function()
		local spots = {}
		local wakeX, wakeZ = GiantsField.WakeOf(FIELD)
		for index = 1, 8 do
			local x, z = GiantsField.StartOf(FIELD, spots)
			check(far(x, z, wakeX, wakeZ) >= GiantsConfig.Start.Away - 0.01, `{index} is too near`)
			check(far(x, z, FIELD.X, FIELD.Z) < GiantsConfig.Field.Flat, `{index} stands in the hills`)
			check(far(x, z, FIELD.Castle.X, FIELD.Castle.Z) > FIELD.Castle.Radius + 30, `{index} stands in the castle`)
			for _, other in spots do
				check(far(x, z, other[1], other[2]) >= GiantsConfig.Start.Apart - 0.01, "two stand in each other")
			end
			table.insert(spots, { x, z })
		end
	end)
end
