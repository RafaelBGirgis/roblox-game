--!nonstrict
-- The giants wake (WAR.md, mode Giants): the seven who can, their ways over the land, their blows, kneeling, and how it ends for one
-- player who fights, for one who only looks on, and for four.
return function(h)
	local test, check, expect = h.test, h.check, h.expect
	local Colossus = h.load("Colossus")
	local GiantsConfig = h.load("Config/Modes/Giants")
	local GiantsSim = h.load("Sim/War/GiantsSim")
	local GolemConfig = h.load("Config/GolemConfig")
	local HamletConfig = h.load("Config/HamletConfig")
	local Land = h.load("World/Land")
	local ModeConfig = h.load("Config/ModeConfig")
	local RealmConfig = h.load("Config/RealmConfig")
	local RegionConfig = h.load("Config/RegionConfig")
	local WarConfig = h.load("Config/WarConfig")
	local WarSim = h.load("Sim/WarSim")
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
		end)
		local fight = GiantsSim.New(war, id, players)
		local bots = {}
		for index = 1, players do
			local side = 100 + index
			WarSim.AddSide(war, side, { Name = "Bot", Team = GiantsConfig.Players, Color = "Blue", Supplies = 60 })
			local x, z = fight.Giant.Wake[1] + 150, fight.Giant.Wake[2] + index * 20
			local body = WarSim.AddBody(war, {
				Side = side,
				Kind = "Golem",
				Name = "Bot",
				X = x,
				Z = z,
				Radius = WarConfig.Golem.Radius,
				Health = WarConfig.Golem.Health,
			})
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
			check(#giant.Path >= 2, `{id} goes at one kingdom only`)
			check(#giant.Power.Text <= 80 and #giant.Story <= 90, `{id}: long words`)
			for _, leg in giant.Path do
				check(RealmConfig.Realms[leg.Realm] ~= nil, `{id}: {leg.Realm}`)
			end
		end
		expect(seen.Home, nil) -- Old Moss stays where he is
	end)

	test("their ways are not steep, not through deep water, and past the villages", function()
		for id, giant in GiantsConfig.Giants do
			local x, z = giant.Wake[1], giant.Wake[2]
			for _, leg in giant.Path do
				local realm = RealmConfig.Realms[leg.Realm]
				local points = table.clone(leg.Way)
				table.insert(points, { realm.X, realm.Z })
				for _, point in points do
					local long = far(x, z, point[1], point[2])
					local before
					for step = 0, math.floor(long / 40) do
						local px, pz = x + (point[1] - x) * step * 40 / long, z + (point[2] - z) * step * 40 / long
						local y = Land.HeightAt(px, pz)
						check(Land.IsInside(px, pz), `{id} leaves the land at {px // 1}, {pz // 1}`)
						check(y > -48, `{id} walks under water at {px // 1}, {pz // 1}: {y // 1}`)
						if before then
							local steep = math.abs(math.max(y, -20) - before) / 40
							check(steep < 0.75, `{id} climbs {steep} at {px // 1}, {pz // 1}`)
						end
						before = math.max(y, -20)
						for name, hamlet in HamletConfig.Hamlets do
							check(
								far(px, pz, hamlet.X, hamlet.Z) > 55,
								`{id} walks through {hamlet.Name} ({name}) at {px // 1}, {pz // 1}`
							)
						end
						for name, other in RealmConfig.Realms do
							check(
								name == leg.Realm or step < 3 or far(px, pz, other.X, other.Z) > 80,
								`{id} walks through {name}`
							)
						end
					end
					x, z = point[1], point[2]
				end
			end
		end
	end)

	test("nobody stops him: every kingdom on his way falls, and it takes a while", function()
		for id in GiantsConfig.Giants do
			local fight, bots = begin(id, 1)
			-- The bot sits far away
			WarSim.MoveBody(fight.War, bots[1].Body, 0, -900)
			local notes = run(fight, bots, nil)
			expect(notes[#notes].Kind, "Lost")
			expect(count(notes, "Falls"), #fight.Walls)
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
			print(`  {id}: {won} of 6 won, {all / 6 // 1} s, {falls / 6} kingdoms fell`)
			check(won >= 4, `{id}: only {won} of 6 won`)
			check(all / 6 > 110 and all / 6 < 360, `{id}: {all / 6} s`)
		end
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
		local fight, bots = begin("Ember", 1)
		local slams = 0
		local last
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
		check(slams >= 3, `{slams} slams`)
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

	test("eight players have dry, open ground to stand on before each giant", function()
		local GiantsField = h.load("Sim/War/GiantsField")
		local WorldConfig = h.load("Config/WorldConfig")
		for id, giant in GiantsConfig.Giants do
			local spots = {}
			for index = 1, 8 do
				local x, z = GiantsField.StartOf(id, index)
				check(Land.HeightAt(x, z) > WorldConfig.WaterLevel, `{id}: {index} stands in water`)
				check(Land.SlopeAt(x, z) <= GiantsConfig.Start.Slope, `{id}: {index} stands on a cliff`)
				local away = far(x, z, giant.Wake[1], giant.Wake[2])
				check(away > 150 and away < 580, `{id}: {index} is {away} studs away`)
				for _, other in spots do
					check(
						far(x, z, other[1], other[2]) >= GiantsConfig.Start.Apart - 0.01,
						`{id}: two stand in each other`
					)
				end
				table.insert(spots, { x, z })
			end
		end
	end)
end
