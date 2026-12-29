--!nonstrict
-- The battlefields (WAR.md, "Battlefields"): the ground of every place, ways through the gate, troops, lines, forms, heart, and whole
-- battles between two captains.
return function(h)
	local test, check, expect = h.test, h.check, h.expect
	local Battle = h.load("Sim/War/Battle")
	local Battlefield = h.load("World/Battlefield")
	local Captain = h.load("Sim/War/Captain")
	local FieldConfig = h.load("Config/FieldConfig")
	local RealmConfig = h.load("Config/RealmConfig")
	local RegionConfig = h.load("Config/RegionConfig")
	local WarConfig = h.load("Config/WarConfig")
	local WarSim = h.load("Sim/WarSim")
	local DT = WarConfig.StepSeconds
	local MOVES = WarConfig.Golem.Moves

	local function dice(seed)
		return function()
			seed = (seed * 48271) % 2147483647
			return seed / 2147483647
		end
	end
	local function far(a, x, z)
		return math.sqrt((a.X - x) ^ 2 + (a.Z - z) ^ 2)
	end
	local function new(spec, seed)
		local field = Battlefield.New(spec)
		local war = WarSim.New(dice(seed or 5), nil, field)
		for team = 1, 2 do
			WarSim.AddSide(
				war,
				team,
				{ Name = `Team {team}`, Team = team, Color = if team == 1 then "Blue" else "Red" }
			)
			WarSim.AddBody(war, {
				Side = team,
				Kind = "Golem",
				Name = `Golem {team}`,
				X = field.Starts[team].X,
				Z = field.Starts[team].Z,
				Radius = WarConfig.Golem.Radius,
				Health = WarConfig.Golem.Health,
			})
		end
		return war, field
	end
	local function golem(war, side)
		for _, body in war.Bodies do
			if body.Side == side and body.Kind == "Golem" then
				return body
			end
		end
	end
	local function run(war, seconds)
		local all = {}
		for _ = 1, math.ceil(seconds / DT) do
			for _, event in WarSim.Step(war, DT) do
				all[event.Kind] = (all[event.Kind] or 0) + 1
			end
		end
		return all
	end

	test("every place makes a field: level in the middle, closed in by hills, then the shore", function()
		local specs = {}
		for id in RealmConfig.Realms do
			table.insert(specs, { Land = id, Castle = id })
			table.insert(specs, { Land = id })
		end
		for id in RegionConfig.Regions do
			table.insert(specs, { Land = id, Flat = 420 })
		end
		table.insert(specs, { Land = { X = -66, Z = 28 }, Night = true })
		for _, spec in specs do
			local field = Battlefield.New(spec)
			local name = if type(spec.Land) == "string" then spec.Land else "spot"
			expect(field.HeightAt(field.X, field.Z)).toBe(0)
			for turn = 0, 15 do
				local x, z = math.cos(turn * math.pi / 8), math.sin(turn * math.pi / 8)
				local flat = (spec.Flat or FieldConfig.Flat) - 1
				expect(field.HeightAt(field.X + x * flat, field.Z + z * flat)).toBe(0)
				local rim = field.HeightAt(field.X + x * 640, field.Z + z * 640)
				check(rim > 25, `{name}: the hills are {rim} high`)
				check(field.HeightAt(field.X + x * 825, field.Z + z * 825) < -20, `{name}: no shore`)
				for out = 0, 440, 40 do
					local height = field.HeightAt(field.X + x * out, field.Z + z * out)
					check(height >= FieldConfig.Pond and height <= FieldConfig.Highest, `{name}: {height}`)
				end
			end
			for _, start in field.Starts do
				check(math.abs(field.HeightAt(start.X, start.Z)) < 26, `{name}: a golem begins on a hill`)
			end
			local castle = field.Castle
			if spec.Castle then
				expect(field.HeightAt(castle.X, castle.Z)).toBe(0)
				check(field.InYard(castle.X, castle.Z) and not field.InYard(field.X, field.Z), name)
				check(field.IsInside(castle.X + castle.Radius, castle.Z), `{name}: the castle sticks out`)
			end
		end
	end)

	test("ways go through the gate and round the walls", function()
		for id in RealmConfig.Realms do
			local field = Battlefield.New({ Land = id, Castle = id })
			local castle = field.Castle
			local way = field.Find(field.X, field.Z + 100, castle.X, castle.Z)
			check(
				far({ X = way[#way - 1][1], Z = way[#way - 1][2] }, castle.GateX, castle.GateZ) < 30,
				`{id}: not by the gate`
			)
			-- From the north to the south side, past the castle
			local x, z = castle.X, castle.Z - castle.Radius - 30
			for _, point in field.Find(x, z, castle.X, castle.Z + castle.Radius + 30) do
				for part = 0, 20 do
					local px, pz = x + (point[1] - x) * part / 20, z + (point[2] - z) * part / 20
					check(not field.InYard(px, pz), `{id}: through the wall`)
				end
				x, z = point[1], point[2]
			end
		end
	end)

	test("soldiers come out of the golem, and nobody does once it is down", function()
		local war = new({ Land = "Harrowmead" })
		WarSim.SetTroops(war, 1, { Spears = 2, Archers = 1 })
		expect((WarSim.CountTroops(war, 1))).toBe(3)
		local body = golem(war, 1)
		local squad = WarSim.Recruit(war, 1, "Spears")
		check(squad and far(squad, body.X, body.Z) < body.Radius, "not out of the golem")
		check(WarSim.Recruit(war, 1, "Archers") == nil, "all at once")
		check(WarSim.Recruit(war, 1, "Climbers") == nil, "who isn't there")
		run(war, 6)
		check(far(squad, body.X, body.Z) > body.Radius + 10, "stands under the golem")
		check(WarSim.Recruit(war, 1, "Archers") ~= nil, "the second")
		run(war, 2)
		WarSim.HurtBody(war, body.Id, 1e6, 2)
		local none, reason = WarSim.Recruit(war, 1, "Spears")
		check(none == nil and reason ~= nil, "out of a fallen golem")
	end)

	test("squads sent to a spot make a line there, bows behind", function()
		local war, field = new({ Land = "Harrowmead" })
		local ids = {}
		for index, kind in { "Archers", "Spears", "Climbers", "Spears" } do
			table.insert(ids, WarSim.AddSquad(war, 1, kind, field.X - 150, field.Z + index * 20 - 50).Id)
		end
		WarSim.Order(war, 1, ids, { Do = "Move", X = field.X, Z = field.Z })
		run(war, 14)
		local bows = war.Squads[ids[1]]
		for index = 2, 4 do
			local squad = war.Squads[ids[index]]
			check(math.abs(squad.X - field.X) < 12, `not in line: {squad.X - field.X}`)
			check(bows.X < squad.X - 12, "the bows stand in front")
			check(math.abs(math.sin(squad.Turn) + 1) < 0.1, "looks the wrong way")
			for other = index + 1, 4 do
				check(far(squad, war.Squads[ids[other]].X, war.Squads[ids[other]].Z) > 20, "on each other's feet")
			end
		end
	end)

	test("a loose line minds a stomp less, and who loses heart runs home", function()
		local war, field = new({ Land = "Harrowmead" })
		local line = WarSim.AddSquad(war, 1, "Spears", field.X, field.Z)
		local loose = WarSim.AddSquad(war, 1, "Spears", field.X, field.Z)
		WarSim.Form(war, 1, { loose.Id }, "Loose")
		expect(WarSim.Form(war, 2, { loose.Id }, "Wall")).toBe(0)
		WarSim.Strike(war, 2, field.X, field.Z, 40, 40, "Squads")
		check(loose.Health > line.Health + 15, "no difference")
		WarSim.SetTroops(war, 1, {})
		WarSim.HurtSquad(war, line.Id, line.Most * 0.45, 2)
		local events = run(war, 1)
		check(events.SquadFled == 1 and war.Squads[line.Id] == nil, "nobody ran")
		check((select(2, WarSim.CountTroops(war, 1))) > 0, "their men are gone")
	end)

	test("worn squads beside their golem become whole ones, but not in a fight or far away", function()
		local war = new({ Land = "Harrowmead" })
		local body = golem(war, 1)
		local full = WarConfig.Kinds.Spears.Men
		WarSim.SetTroops(war, 1, { Archers = 1 })
		local function add(kind, men, x)
			local squad = WarSim.AddSquad(war, 1, kind, body.X + 40 + (x or 0), body.Z, men)
			squad.Order = if x then { Do = "Defend", X = squad.X, Z = squad.Z } else { Do = "Defend", Body = body.Id }
			return squad
		end
		add("Spears", 4)
		add("Spears", 3)
		add("Climbers", 2)
		local away = add("Spears", 2, 260)
		local before = WarSim.MenOf(war, 1)
		run(war, 25)
		local after = WarSim.MenOf(war, 1)
		for kind, men in before do
			expect(after[kind]).toBe(men)
		end
		expect(WarSim.CountSquads(war, 1)).toBe(3)
		-- Then fresh men come down to the one that is still short
		war.Sides[1].Troops.Spears = full
		run(war, 10)
		check(war.Squads[away.Id] and WarSim.Men(away) == 2, "the one far away has changed")
		local whole = 0
		for _, squad in war.Squads do
			whole += if squad.Kind == "Spears" and WarSim.Men(squad) == full then 1 else 0
		end
		expect(whole).toBe(1)
		expect(war.Sides[1].Troops.Spears).toBe(7)

		-- Hurt a moment ago: not yet
		local one, two = add("Archers", 3), add("Archers", 3)
		for _ = 1, 20 do
			one.HurtAt, two.HurtAt = war.Clock, war.Clock
			run(war, 1)
		end
		check(war.Squads[one.Id] and war.Squads[two.Id], "they join up under fire")
	end)

	test("a shut gate keeps them out until it breaks", function()
		local war, field = new({ Land = "Harrowmead", Castle = "Harrowmead" })
		local gate = Battle.ShutGate(war, 2)
		local castle = field.Castle
		local squad = WarSim.AddSquad(war, 1, "Hammers", castle.GateX - 60, castle.GateZ)
		WarSim.Order(war, 1, { squad.Id }, { Do = "Move", X = castle.X - 30, Z = castle.Z })
		run(war, 8)
		check(not field.InYard(squad.X, squad.Z), "through a shut gate")
		check(gate.Health < gate.Most, "nobody knocks")
		WarSim.HurtBody(war, gate.Id, 1e6, 1)
		run(war, 10)
		check(field.InYard(squad.X, squad.Z), "stays outside of a broken gate")
	end)

	test("before a shut gate they lose heart more slowly, and take heart when it breaks", function()
		local war, field = new({ Land = "Harrowmead", Castle = "Harrowmead" })
		local gate = Battle.ShutGate(war, 2)
		local castle = field.Castle
		local archers = WarSim.AddSquad(war, 1, "Archers", castle.GateX - 60, castle.GateZ)
		local guards = WarSim.AddSquad(war, 2, "Archers", castle.GateX + 60, castle.GateZ)
		WarSim.HurtSquad(war, archers.Id, archers.Most * 0.4, 2)
		WarSim.HurtSquad(war, guards.Id, guards.Most * 0.4, 1)
		local before = archers.Heart
		check(before > guards.Heart + 0.1, "as afraid as those inside")
		local inside = guards.Heart
		WarSim.HurtBody(war, gate.Id, 1e6, 1)
		check(archers.Heart > before + 0.2 and guards.Heart == inside, "nobody takes heart")
	end)

	test(
		"when the gate breaks, whoever waits behind it stands in the way; whoever was told something else does that",
		function()
			local war, field = new({ Land = "Harrowmead", Castle = "Harrowmead" })
			local gate = Battle.ShutGate(war, 2)
			WarSim.SetTroops(war, 2, { Spears = 2, Archers = 1 })
			run(war, 2)
			local spears = WarSim.Recruit(war, 2, "Spears")
			run(war, 2)
			local others = WarSim.Recruit(war, 2, "Spears")
			run(war, 2)
			local bows = WarSim.Recruit(war, 2, "Archers")
			check(spears and others and bows, "nobody comes out")
			WarSim.Order(war, 2, { others.Id }, { Do = "Defend", Body = golem(war, 2).Id })
			run(war, 8)
			WarSim.HurtBody(war, gate.Id, 1e6, 1)
			run(war, 12)
			check(
				far(spears, gate.X, gate.Z) < 60 and field.InYard(spears.X, spears.Z),
				"the gate is open for everybody"
			)
			check(far(bows, gate.X, gate.Z) < 80, "no bows behind them")
			expect(others.Order.Body).toBe(golem(war, 2).Id)
		end
	)

	test("soldiers of a golem at the shut gate come out before it", function()
		local war, field = new({ Land = "Harrowmead", Castle = "Harrowmead" })
		local gate = Battle.ShutGate(war, 2)
		local castle = field.Castle
		WarSim.SetTroops(war, 1, { Spears = 1 })
		WarSim.MoveBody(war, golem(war, 1).Id, castle.GateX - 2, castle.GateZ)
		local squad = WarSim.Recruit(war, 1, "Spears")
		check(squad and not field.InYard(squad.X, squad.Z), "comes out behind the gate")
		run(war, 6)
		check(not field.InYard(squad.X, squad.Z), "walks through it")
		check(gate.Health < gate.Most, "nobody knocks")
	end)

	test("those who storm a broken gate reach bows that stand close behind it", function()
		for _, kind in { "Spears", "Archers", "Climbers" } do
			local war, field = new({ Land = "Harrowmead", Castle = "Harrowmead" })
			local gate = Battle.ShutGate(war, 2)
			local castle = field.Castle
			WarSim.HurtBody(war, gate.Id, 1e6, 1)
			WarSim.MoveBody(war, golem(war, 2).Id, castle.X + 60, castle.Z)
			local bows = WarSim.AddSquad(war, 2, "Archers", castle.GateX + 27, castle.GateZ).Id
			local squad = WarSim.AddSquad(war, 1, kind, castle.GateX - 7, castle.GateZ)
			WarSim.Order(war, 1, { squad.Id }, { Do = "Charge" })
			run(war, 10)
			check(
				war.Squads[bows] == nil or war.Squads[squad.Id] == nil or field.InYard(squad.X, squad.Z),
				`{kind} stand outside the broken gate`
			)
			check(
				war.Squads[bows] == nil or WarSim.Men(war.Squads[bows]) < war.Kinds.Archers.Men,
				`{kind} never strike`
			)
		end
	end)

	test("a crowd at the shut gate pushes nobody through it", function()
		local war, field = new({ Land = "Harrowmead", Castle = "Harrowmead" })
		Battle.ShutGate(war, 2)
		local castle = field.Castle
		for index = 0, 9 do
			WarSim.AddSquad(war, 1, "Archers", castle.GateX - 4 - index % 2, castle.GateZ + index % 5)
		end
		for _ = 1, 40 do
			run(war, 0.1)
			for _, squad in war.Squads do
				check(squad.Side ~= 1 or not field.InYard(squad.X, squad.Z), "pushed through the gate")
			end
		end
	end)

	-- What the server does for a captain's golem
	local function lead(war, captain, state)
		local body = war.Bodies[captain.Body]
		if state.Blow and war.Clock >= state.Blow.At then
			local blow, move = state.Blow, MOVES[state.Blow.Move]
			state.Blow = nil
			if not body.Down then
				WarSim.Strike(war, captain.Side, blow.X, blow.Z, move.Radius, move.Squads, "Squads")
				WarSim.Strike(war, captain.Side, blow.X, blow.Z, move.Radius, move.Bodies, "Bodies")
			end
		end
		if not body.Down then
			local way = war.Field.Find(body.X, body.Z, captain.GoX, captain.GoZ)[1]
			local dx, dz = way[1] - body.X, way[2] - body.Z
			local long = math.sqrt(dx * dx + dz * dz)
			if long > 4 then
				local go = math.min(1, captain.Numbers.Speed * DT / long)
				WarSim.MoveBody(war, body.Id, body.X + dx * go, body.Z + dz * go)
			end
		end
		state.Ready = state.Ready or {}
		local blow = Captain.Step(war, captain, state.Ready)
		if blow then
			state.Ready[blow.Move] = war.Clock + MOVES[blow.Move].Cooldown
			state.Blow = { At = war.Clock + MOVES[blow.Move].WindUp, Move = blow.Move, X = blow.X, Z = blow.Z }
		end
	end
	local KEEN = { ThinkEvery = 1.5, Out = 6, Wait = 10, Dare = 0.5, Speed = 28, Aim = 8, Pause = 5, Forms = true }
	local EASY = { ThinkEvery = 3, Out = 4, Wait = 26, Dare = 0.4, Speed = 20, Aim = 20, Pause = 10, Forms = false }
	local function battle(seed, spec, one, two, troopsOne, troopsTwo)
		local war = new(spec, seed)
		WarSim.SetTroops(war, 1, troopsOne)
		WarSim.SetTroops(war, 2, troopsTwo)
		if spec.Castle then
			Battle.ShutGate(war, 2)
		end
		local captains = { Captain.New(war, 1, golem(war, 1).Id, one), Captain.New(war, 2, golem(war, 2).Id, two) }
		local states = { {}, {} }
		local most, gateAt = 0, nil
		while war.Clock < 600 do
			lead(war, captains[1], states[1])
			lead(war, captains[2], states[2])
			WarSim.Step(war, DT)
			local men = 0
			for _, squad in war.Squads do
				men += WarSim.Men(squad)
			end
			most = math.max(most, men)
			if war.Gate and war.Bodies[war.Gate].Down then
				gateAt = gateAt or war.Clock
			end
			local won = if war.Clock > 5 then Battle.Winner(war) else nil
			if won then
				return won, war.Clock, most, gateAt, war
			end
		end
		return nil, war.Clock, most, gateAt, war
	end
	local TROOPS = { Spears = 4, Archers = 3, Climbers = 3 }

	test("a battle between equals is won by both sides, in a few minutes", function()
		local won = { [0] = 0, 0, 0 }
		for seed = 1, 10 do
			local by, at, most, _, war = battle(seed * 71, { Land = "Harrowmead" }, KEEN, KEEN, TROOPS, TROOPS)
			print(
				`  {by} at {math.floor(at)} s, {most} men; golems {math.floor(golem(war, 1).Health)} {math.floor(
					golem(war, 2).Health
				)}`
			)
			check(by ~= nil, "nobody wins")
			won[by] += 1
			check(at > 60 and at < 420, `{at} s`)
		end
		check(won[1] >= 2 and won[2] >= 2, `{won[1]} to {won[2]}`)
	end)
	test("a castle can be stormed, and held", function()
		local won = { [0] = 0, 0, 0 }
		for seed = 1, 10 do
			local by, at, most, gate, war = battle(
				seed * 37,
				{ Land = "Harrowmead", Castle = "Harrowmead" },
				KEEN,
				EASY,
				TROOPS,
				{ Spears = 3, Reapers = 3, Archers = 2 }
			)
			print(
				`  {by} at {math.floor(at)} s, {most} men, gate at {gate and math.floor(gate)}; golems {math.floor(
					golem(war, 1).Health
				)} {math.floor(golem(war, 2).Health)}`
			)
			check(by ~= nil, "nobody wins")
			won[by] += 1
			check(gate and gate > 15, "the gate")
		end
		check(won[1] >= 5, `{won[1]} to {won[2]}`)
	end)

	test("who waits inside a golem that has fallen counts no more", function()
		local war = new({ Land = "Harrowmead", Castle = "Harrowmead" })
		WarSim.SetTroops(war, 1, { Spears = 2 })
		local _, inside = WarSim.CountTroops(war, 1)
		check(inside > 0, "nobody waits inside")
		expect(WarSim.CanFight(war, 1)).toBe(inside)
		golem(war, 1).Down = true
		expect(WarSim.CanFight(war, 1)).toBe(0)
	end)

	test("squads sent into the yard through a broken gate all go in, and none waits behind the wall", function()
		local war, field = new({ Land = "Harrowmead", Castle = "Harrowmead" })
		golem(war, 2).Safe = true
		Battle.ShutGate(war, 2).Down = true
		local castle, ids = field.Castle, {}
		-- Close to the wall, inside
		local x, z = castle.X, castle.Z
		while field.InYard(x, z + 14) do
			z += 2
		end
		for index = 1, 6 do
			local squad = WarSim.AddSquad(war, 1, "Spears", castle.GateX - 60, castle.GateZ - 30 + index * 10)
			table.insert(ids, squad.Id)
			check(not field.InYard(squad.X, squad.Z), "one starts inside")
		end
		check(WarSim.Order(war, 1, ids, { Do = "Move", X = x, Z = z }) == 6, "they don't go")
		run(war, 90)
		for _, id in ids do
			local squad = war.Squads[id]
			check(squad.Order.Do == "Defend", `one never arrives: {squad.X - castle.X}, {squad.Z - castle.Z}`)
			check(field.InYard(squad.X, squad.Z), `one stands outside at {squad.X - castle.X}, {squad.Z - castle.Z}`)
		end
	end)
	test("a charge without an enemy goes for the places to take, not all for the same one", function()
		local war, field = new({ Land = "Harrowmead" })
		golem(war, 2).Safe = true
		local ids = {}
		for index, dx in { -60, 60 } do
			WarSim.AddPlace(
				war,
				{ Id = `Rope{index}`, Name = "Rope", X = field.X + dx, Z = field.Z, Radius = 16, Seconds = 4, For = 1 }
			)
			table.insert(ids, WarSim.AddSquad(war, 1, "Spears", field.X - 20, field.Z + 90 + index).Id)
		end
		check(WarSim.Order(war, 1, ids, { Do = "Charge" }) == 2, "they don't go")
		run(war, 25)
		for index = 1, 2 do
			check(war.Places[`Rope{index}`].Owner == 1, `nobody took rope {index}`)
		end
		-- An enemy comes first again
		local foe = WarSim.AddSquad(war, 2, "Spears", field.X, field.Z + 150)
		run(war, 1)
		check(war.Squads[ids[1]].FoeSquad == foe.Id, "they stay where they are")
	end)
	test("above: ten squads and their golem fit in the first picture of an upright phone", function()
		local AboveMath = h.load("AboveMath")
		local war, field = new({ Land = "Harrowmead", Castle = "Harrowmead", Above = true })
		local at = golem(war, 1)
		for _ = 1, 10 do
			local squad = WarSim.AddSquad(war, 1, "Spears", at.X, at.Z)
			squad.Order = { Do = "Defend", Body = at.Id }
		end
		run(war, 20)
		local first = FieldConfig.Above.FirstAt
		local x, z = field.Starts[1].X + first.X, field.Starts[1].Z + first.Z
		local wide, high = 390, 844
		local half = AboveMath.PerPixel(AboveMath.First(wide, high), high) * wide / 2
		local function fits(what, one, room)
			local right = AboveMath.OnMap(one.X - x, one.Z - z, 1)
			check(math.abs(right) + room <= half - 5, `{what}: {right} of {half}`)
		end
		fits("golem", at, 25) -- its shoulders reach further than its Radius
		for id, squad in war.Squads do
			fits(`squad {id}`, squad, 13) -- half of what a squad is wide in the picture
		end
	end)
end
