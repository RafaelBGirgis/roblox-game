--!nonstrict
-- The core of the war (WAR.md): sides and teams, marching along roads, orders, who beats whom, taking places, recruiting, blows, limits.
return function(h)
	local test, check, expect = h.test, h.check, h.expect
	local Land = h.load("World/Land")
	local ModeConfig = h.load("Config/ModeConfig")
	local RealmConfig = h.load("Config/RealmConfig")
	local WarConfig = h.load("Config/WarConfig")
	local WarRoute = h.load("World/WarRoute")
	local WarSim = h.load("Sim/WarSim")
	local DT = WarConfig.StepSeconds

	local function new(kinds)
		local seed = 5
		local war = WarSim.New(function()
			seed = (seed * 48271) % 2147483647
			return seed / 2147483647
		end, kinds)
		WarSim.AddSide(war, 1, { Name = "One", Team = 1, Color = "Blue", Supplies = 100 })
		WarSim.AddSide(war, 2, { Name = "Two", Team = 2, Color = "Red", Supplies = 100 })
		return war
	end
	local function run(war, seconds, each)
		local all = {}
		for _ = 1, math.ceil(seconds / DT) do
			for _, event in WarSim.Step(war, DT) do
				table.insert(all, event)
			end
			if each and each() then
				break
			end
		end
		return all
	end
	local function has(events, kind)
		for _, event in events do
			if event.Kind == kind then
				return event
			end
		end
		return nil
	end
	local function far(a, x, z)
		return math.sqrt((a.X - x) ^ 2 + (a.Z - z) ^ 2)
	end

	test("every kingdom has a squad of its own, and every kind makes sense", function()
		local of = {}
		for id, kind in WarConfig.Kinds do
			check(kind.Men >= 6 and kind.Men <= 16, id)
			check(kind.Class == nil or WarConfig.Beats[kind.Class] ~= nil, `{id}: class {kind.Class}`)
			if kind.Realm then
				check(RealmConfig.Realms[kind.Realm] ~= nil and of[kind.Realm] == nil, id)
				of[kind.Realm] = id
			else
				check(table.find(WarConfig.Trained, id) ~= nil, `{id} comes from nowhere`)
			end
		end
		for realm in RealmConfig.Realms do
			check(of[realm] ~= nil, `{realm} sends nobody`)
		end
		for id, mode in ModeConfig do
			check(#mode.Name <= 30 and #mode.Text <= 130 and mode.Most >= 1, id)
		end
	end)

	test("squads find dry ways between all kingdoms, not much longer than the crow flies", function()
		for from, a in RealmConfig.Realms do
			for to, b in RealmConfig.Realms do
				if from ~= to then
					local way = WarRoute.Find(a.X, a.Z, b.X, b.Z)
					local last = way[#way]
					expect(last[1]).toBe(b.X)
					local x, z, wet, long = a.X, a.Z, 0, 0
					for _, point in way do
						wet += WarRoute.Wet(x, z, point[1], point[2])
						long += far({ X = x, Z = z }, point[1], point[2])
						x, z = point[1], point[2]
					end
					local crow = far({ X = a.X, Z = a.Z }, b.X, b.Z)
					check(wet < 60, `{from} to {to}: {math.round(wet)} studs through water`)
					check(
						long < crow * 2.2 + 200,
						`{from} to {to}: {math.round(long)} studs, {math.round(crow)} straight`
					)
				end
			end
		end
	end)

	test("a squad marches where it is sent, and stays there", function()
		local war = new()
		local squad = WarSim.AddSquad(war, 1, "Spears", 0, 60)
		local obey = WarSim.Order(war, 1, { squad.Id }, { Do = "Move", X = 347, Z = 90 })
		expect(obey).toBe(1)
		run(war, 40)
		check(far(squad, 347, 90) < 12, `it stands at {squad.X}, {squad.Z}`)
		expect(squad.Order.Do).toBe("Defend")
		expect(squad.Moving).toBe(false)
	end)

	test("nobody commands the squads of others, and bad orders are told", function()
		local war = new()
		local mine, theirs = WarSim.AddSquad(war, 1, "Spears", 0, 60), WarSim.AddSquad(war, 2, "Spears", 900, 60)
		expect((WarSim.Order(war, 1, { theirs.Id }, { Do = "Move", X = 0, Z = 0 }))).toBe(0)
		for _, order in
			{
				{ Do = "Attack", Squad = mine.Id },
				{ Do = "Attack", Squad = 999 },
				{ Do = "Capture", Place = "Nowhere" },
				{ Do = "Defend" },
				{ Do = "Dance" },
				{ Do = "Move", X = 3 },
			}
		do
			local many, reason = WarSim.Order(war, 1, { mine.Id }, order)
			expect(many).toBe(0)
			check(type(reason) == "string", "no reason")
		end
	end)

	-- How much is left of the winner, 0..1, and who it is
	local function duel(a, b, apart)
		local war = new()
		local one = WarSim.AddSquad(war, 1, a, 0, 0)
		local two = WarSim.AddSquad(war, 2, b, apart or 40, 0)
		WarSim.Order(war, 1, { one.Id }, { Do = "Attack", Squad = two.Id })
		WarSim.Order(war, 2, { two.Id }, { Do = "Attack", Squad = one.Id })
		local begun = war.Clock
		run(war, 120, function()
			return war.Squads[one.Id] == nil or war.Squads[two.Id] == nil
		end)
		local won = if war.Squads[one.Id] then 1 elseif war.Squads[two.Id] then 2 else 0
		return won, war.Clock - begun
	end

	test("spears beat climbers, climbers beat archers, archers beat spears", function()
		for a, b in WarConfig.Beats do
			local won, seconds = duel(a, b)
			expect(won).toBe(1)
			check(seconds > 5 and seconds < 45, `{a} against {b} took {seconds} s`)
			expect((duel(b, a))).toBe(2)
		end
	end)

	test("a place is taken by who beats its guards and stands in it", function()
		local war = new()
		local realm = RealmConfig.Realms.Harrowmead
		WarSim.AddPlace(
			war,
			{
				Id = "Harrowmead",
				Name = "Harrowmead",
				X = realm.X,
				Z = realm.Z,
				Radius = 60,
				Income = 30,
				Unit = "Reapers",
			}
		)
		local guard = WarSim.AddSquad(war, 0, "Reapers", realm.X, realm.Z, 8)
		local ids = {}
		for index, kind in { "Spears", "Archers", "Climbers" } do
			ids[index] = WarSim.AddSquad(war, 1, kind, 250, 60 + index * 15).Id
		end
		local can, why = WarSim.CanRecruit(war, 1, "Reapers")
		check(not can and string.find(why, "Harrowmead"), "Reapers before Harrowmead is taken")
		WarSim.Order(war, 1, ids, { Do = "Capture", Place = "Harrowmead" })
		local events = run(war, 90)
		check(war.Squads[guard.Id] == nil, "the guards still stand")
		local taken = has(events, "PlaceTaken")
		check(taken and taken.Side == 1 and taken.By == 0, "not taken")
		expect(war.Sides[1].PerMinute).toBe(WarConfig.Supplies.PerMinute + 30)
		local squad = WarSim.Recruit(war, 1, "Reapers")
		check(squad and far(squad, realm.X, realm.Z) < 40, "the new squad is not at its kingdom")
		-- One enemy in the ring keeps it from changing hands
		local foe = WarSim.AddSquad(war, 2, "Spears", realm.X + 20, realm.Z)
		WarSim.Step(war, DT)
		expect(war.Places.Harrowmead.Share).toBe(0)
		WarSim.RemoveSquad(war, foe.Id)
		-- Gone sides leave their places
		WarSim.RemoveSide(war, 1)
		expect(war.Places.Harrowmead.Owner).toBe(0)
		expect(WarSim.CountSquads(war, 1)).toBe(0)
	end)

	test("a place for one team is not for the others", function()
		local war = new()
		WarSim.AddPlace(war, { Id = "Gem", Name = "Gem", X = 0, Z = 0, Radius = 30, Owner = 1, For = 2, Seconds = 5 })
		WarSim.AddSide(war, 3, { Name = "Three", Team = 3, Color = "Gold" })
		local other = WarSim.AddSquad(war, 3, "Spears", 0, 0)
		expect((WarSim.Order(war, 3, { other.Id }, { Do = "Capture", Place = "Gem" }))).toBe(0)
		run(war, 8)
		expect(war.Places.Gem.Owner).toBe(1)
		WarSim.RemoveSquad(war, other.Id)
		WarSim.AddSquad(war, 2, "Spears", 0, 0)
		run(war, 8)
		expect(war.Places.Gem.Owner).toBe(2)
	end)

	test("bodies fall, are left alone, and get up again", function()
		local war = new()
		local golem =
			WarSim.AddBody(war, { Side = 2, Kind = "Golem", Name = "Rival", X = 60, Z = 0, Radius = 12, Health = 60 })
		local squad = WarSim.AddSquad(war, 1, "Hammers", 0, 0)
		WarSim.Order(war, 1, { squad.Id }, { Do = "Attack", Body = golem.Id })
		check(has(run(war, 20), "BodyDown"), "it still stands")
		expect(golem.Down).toBe(true)
		expect(squad.Order.Do).toBe("Defend")
		WarSim.HurtBody(war, golem.Id, 50, 1)
		expect(golem.Health).toBe(0)
		WarSim.RaiseBody(war, golem.Id, 30)
		check(not golem.Down and golem.Health == 30, "it does not get up")
		golem.Safe = true
		expect(WarSim.Strike(war, 1, 60, 0, 40, 10)).toBe(0)
		expect(golem.Health).toBe(30)
	end)

	test("guards go along with a body that moves", function()
		local war = new()
		local wagon =
			WarSim.AddBody(war, { Side = 1, Kind = "Wagon", Name = "Wagon", X = 0, Z = 60, Radius = 5, Health = 100 })
		local squad = WarSim.AddSquad(war, 1, "Spears", 0, 40)
		WarSim.Order(war, 1, { squad.Id }, { Do = "Defend", Body = wagon.Id })
		run(war, 20, function()
			WarSim.MoveBody(war, wagon.Id, wagon.X + 12 * DT, wagon.Z)
			return false
		end)
		check(far(squad, wagon.X, wagon.Z) < 40, `{far(squad, wagon.X, wagon.Z)} studs behind`)
	end)

	test("a body with a blow of its own strikes who is near", function()
		local war = new()
		WarSim.AddBody(
			war,
			{
				Side = 2,
				Kind = "Giant",
				Name = "Giant",
				X = 0,
				Z = 0,
				Radius = 10,
				Health = 5000,
				Damage = 40,
				Reach = 50,
				Every = 2,
			}
		)
		local squad = WarSim.AddSquad(war, 1, "Spears", 20, 0)
		run(war, 5)
		check(squad.Health < squad.Most - 60, `only {squad.Most - squad.Health} hurt`)
	end)

	test("a strike hurts enemies only, and less at its edge", function()
		local war = new()
		local mine = WarSim.AddSquad(war, 1, "Spears", 5, 0)
		local near, edge = WarSim.AddSquad(war, 2, "Spears", 0, 0), WarSim.AddSquad(war, 2, "Spears", 38, 0)
		expect(WarSim.Strike(war, 1, 0, 0, 40, 50)).toBe(2)
		expect(mine.Health).toBe(mine.Most)
		check(near.Health < edge.Health and edge.Health < edge.Most, "the same everywhere")
	end)

	test("squads get their men back at home", function()
		local war = new()
		WarSim.AddBody(war, { Side = 1, Kind = "Golem", Name = "Me", X = 0, Z = 0, Radius = 12, Health = 100 })
		local home, out = WarSim.AddSquad(war, 1, "Spears", 20, 0, 4), WarSim.AddSquad(war, 1, "Spears", 600, 0, 4)
		run(war, 45)
		expect(WarSim.Men(home)).toBe(WarConfig.Kinds.Spears.Men)
		expect(WarSim.Men(out)).toBe(4)
	end)

	test("recruiting costs supplies and has its limits", function()
		local war = new()
		local _, homeless = WarSim.Recruit(war, 1, "Spears")
		check(homeless ~= nil, "from nowhere")
		WarSim.AddBody(war, { Side = 1, Kind = "Golem", Name = "Me", X = 0, Z = 0, Radius = 12, Health = 100 })
		check(WarSim.Recruit(war, 1, "Spears") ~= nil, "no spears")
		expect(war.Sides[1].Supplies).toBe(100 - WarConfig.Kinds.Spears.Cost)
		WarSim.Recruit(war, 1, "Spears")
		local none, poor = WarSim.Recruit(war, 1, "Spears")
		check(none == nil and string.find(poor, "supplies"), "without supplies")
		WarSim.Give(war, 1, 1e9)
		expect(war.Sides[1].Supplies).toBe(WarConfig.Supplies.Most)
		while WarSim.CountSquads(war, 1) < WarConfig.Most.SideSquads do
			WarSim.AddSquad(war, 1, "Spears", 0, 0)
		end
		check(WarSim.Recruit(war, 1, "Spears") == nil, "more than a side can lead")
		for _ = 1, 100 do
			WarSim.AddSquad(war, 2, "Spears", 0, 0)
		end
		local many = 0
		for _ in war.Squads do
			many += 1
		end
		expect(many).toBe(WarConfig.Most.Squads)
	end)

	test("a mode's own kind of squad, whose men leave it one by one", function()
		local kind = table.clone(WarConfig.Kinds.Spears)
		kind.Name, kind.Class, kind.Look, kind.Men = "Gnawers", nil, "Mode", 10
		local war = new({ Gnawer = kind })
		local squad = WarSim.AddSquad(war, 2, "Gnawer", 0, 0)
		check(not WarSim.CanRecruit(war, 2, "Gnawer"), "somebody called them")
		expect(WarSim.TakeMen(war, squad.Id, 4)).toBe(4)
		expect(WarSim.Men(squad)).toBe(6)
		expect(WarSim.TakeMen(war, squad.Id, 40)).toBe(6)
		check(war.Squads[squad.Id] == nil and not has(run(war, 1), "SquadLost"), "they were lost")
	end)

	test("a full field is stepped quickly", function()
		local war = new()
		for _, realm in RealmConfig.Realms do
			WarSim.AddPlace(war, { Id = realm.Name, Name = realm.Name, X = realm.X, Z = realm.Z, Radius = 60 })
		end
		local names = {}
		for id in RealmConfig.Realms do
			table.insert(names, id)
		end
		table.sort(names)
		for index = 1, WarConfig.Most.Squads do
			local side = index % 2 + 1
			local squad = WarSim.AddSquad(war, side, WarConfig.Trained[index % 3 + 1], index * 20 - 400, 100)
			WarSim.Order(war, side, { squad.Id }, { Do = "Capture", Place = names[index % 7 + 1] })
		end
		local begun = os.clock()
		run(war, 60)
		local each = (os.clock() - begun) / (60 / DT) * 1000
		check(each < 12, `{each} ms a step`)
		for _, squad in war.Squads do
			check(squad.X == squad.X and Land.IsInside(squad.X, squad.Z), "out of the world")
		end
	end)
end
