--!nonstrict
return function(h)
	local Sim = h.load("Sim/War/SiegeSim")
	local Mind = h.load("Sim/War/SiegeMind")
	local Crew = h.load("Sim/War/SiegeCrew")
	local Way = h.load("Sim/War/SiegeWay")
	local CONFIG = h.load("Config/Modes/Siege")
	local WAYS = h.load("Config/Modes/SiegeRoutes")
	local Colossus = h.load("Colossus")
	local expect, test, check = h.expect, h.test, h.check

	local function dice(seed)
		local state = seed * 7919 + 13
		return function()
			state = (state * 48271) % 2147483647
			return state / 2147483647
		end
	end

	-- A quiet siege with one sieger beside the right foot
	local function alone()
		local siege = Sim.New(dice(1))
		local x, z = Sim.HoldAt(siege, "FootR")
		return siege, Sim.AddSieger(siege, 1, "One", false, x, z)
	end
	local function pass(siege, seconds)
		local all = {}
		for _ = 1, math.floor(seconds / 0.2 + 0.5) do
			for _, event in Sim.Step(siege, 0.2) do
				table.insert(all, event)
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
	local function put(sieger, node)
		sieger.State, sieger.Spot, sieger.Toward = "Climb", Sim.SpotOf(node), nil
	end

	test("every way joins two nodes, and every stone can be climbed to", function()
		for _, way in WAYS do
			check(CONFIG.Nodes[way.From] ~= nil and CONFIG.Nodes[way.To] ~= nil, way.From)
			check(#way.Points >= 2 and way.Length > 0.3, way.From)
		end
		for stone in CONFIG.Stones do
			local next, far = Crew.NextOn("FootL", stone)
			check(next ~= nil and far < 8, stone)
		end
	end)

	test("body and world are the same place", function()
		local giant = Sim.New(dice(1)).Giant
		giant.Turn = 1.1
		local x, z = Sim.ToWorld(giant, 0.7, -2)
		local bx, bz = Sim.ToBody(giant, x, z)
		check(math.abs(bx - 0.7) < 1e-9 and math.abs(bz + 2) < 1e-9)
	end)

	test("a sieger takes hold, climbs to the knee and breaks the stone", function()
		local siege, one = alone()
		check(Sim.Grab(siege, 1), "grab")
		check(not Sim.Go(siege, 1, "Nape"), "only to the next place")
		check(Sim.Go(siege, 1, "KneeR"))
		pass(siege, 6)
		expect(Sim.NodeAt(one.Spot)).toEqual("KneeR")
		local events = {}
		for _ = 1, 20 do
			Sim.Hammer(siege, 1)
			for _, event in pass(siege, 0.6) do
				table.insert(events, event)
			end
		end
		expect(siege.Giant.Stones.KneeR).toEqual(0)
		expect(siege.Giant.Knelt).toBeNil()
	end)

	test("who lets go a hair before a hold still gets there, in the middle he stays", function()
		for _, share in { 0.9, 0.5 } do
			local siege, one = alone()
			one.State, one.Spot = "Climb", { Way = 1, Share = share }
			check(Sim.Go(siege, 1, "KneeR"))
			check(Sim.Go(siege, 1, nil))
			pass(siege, 1.5)
			expect(Sim.NodeAt(one.Spot), `{share}`).toEqual(if share == 0.9 then "KneeR" else nil)
		end
	end)

	test("holding up from the hip gets to the shoulder, because it rests on the ledges", function()
		local siege, one = alone()
		siege.Giant.Stones.KneeR = 0
		put(one, "HipR")
		local resting, rested = false, 0
		for _ = 1, 400 do
			local goal = Way.Goal(siege, one.Spot)
			local was = resting
			resting = Sim.NodeAt(one.Spot) ~= goal and Way.Rests(one.Spot, one.Grip, resting)
			rested += if resting and not was then 1 else 0
			Sim.Go(siege, 1, if resting then nil else (Way.Up(one.Spot, goal)))
			Sim.Step(siege, 0.1)
			expect(one.State).toEqual("Climb")
			if Sim.NodeAt(one.Spot) == goal then
				break
			end
		end
		expect(CONFIG.Nodes[Sim.NodeAt(one.Spot)].Stone ~= nil).toEqual(true)
		expect(rested, "belt and neck").toEqual(2)
	end)

	test("a foot can be taken from the front and from behind, not from the camp", function()
		local siege, one = alone()
		one.X, one.Z = Sim.ToWorld(siege.Giant, 0.62, -1.4)
		expect(Sim.CanGrab(siege, one), "toes").toEqual("FootR")
		one.X, one.Z = Sim.ToWorld(siege.Giant, -0.62, 1.2)
		expect(Sim.CanGrab(siege, one), "heel").toEqual("FootL")
		one.X, one.Z = Sim.Camp(1)
		check(Sim.CanGrab(siege, one) == nil, "camp")
	end)

	test("the crown stays shut until the other four are broken", function()
		local siege, one = alone()
		put(one, "Crown")
		check(not Sim.Hammer(siege, 1))
		for _, stone in { "KneeL", "KneeR", "ShoulderL", "ShoulderR" } do
			siege.Giant.Stones[stone] = 0
		end
		siege.Giant.Stones.Crown = 5
		check(Sim.Hammer(siege, 1))
		expect(siege.Over).toEqual("Won")
	end)

	test("two broken knees bring it down, a broken shoulder lames the arm", function()
		local siege, one = alone()
		siege.Giant.Stones.KneeL, siege.Giant.Stones.KneeR, siege.Giant.Stones.ShoulderL = 0, 1, 1
		put(one, "KneeR")
		Sim.Hammer(siege, 1)
		check(siege.Giant.Knelt ~= nil)
		pass(siege, 4)
		put(one, "ShoulderL")
		Sim.Hammer(siege, 1)
		check(siege.Giant.Limp.Left ~= nil)
		pass(siege, 4)
		check(not Sim.Stomp(siege, 0, 0), "it cannot stomp on its knees")
		local x, z = Sim.ToWorld(siege.Giant, -1, -2)
		check(Sim.Slam(siege, x, z))
		expect(siege.Giant.Act.Side).toEqual("Right")
	end)

	test("a slam warns, hurts who stays and leaves the fist to climb on", function()
		local siege, one = alone()
		pass(siege, 3.2)
		one.X, one.Z = Sim.ToWorld(siege.Giant, 0.8, -2)
		check(Sim.Slam(siege, one.X, one.Z))
		check(not Sim.Slam(siege, one.X, one.Z), "one move at a time")
		check(has(pass(siege, 1.4), "Hit") == nil, "not before it lands")
		check(has(pass(siege, 0.6), "Hit") ~= nil)
		expect(one.Hearts).toEqual(CONFIG.Hearts - 1)
		expect(Sim.Stuck(siege)).toEqual("Right")
		pass(siege, CONFIG.DownFor + 0.2)
		expect(Sim.CanGrab(siege, one)).toEqual("FistR")
	end)

	test("ropes keep the fist longer, and a fist in the ring pulls the stake out", function()
		local siege = alone()
		pass(siege, 3.2)
		Sim.Slam(siege, 0, 0)
		local short = siege.Giant.Act.Hold
		siege.Giant.Act = nil
		siege.Ropes.RopeNorth, siege.Ropes.RopeEast = true, true
		Sim.Slam(siege, CONFIG.Home.X, CONFIG.Home.Z - 96)
		expect(siege.Giant.Act.Hold).toEqual(short + 2 * CONFIG.StuckPerRope)
		check(has(pass(siege, 2), "RopeOut") ~= nil)
		expect(Sim.HeldRopes(siege)).toEqual(1)
	end)

	test("holding tight survives a shake, letting it happen does not for long", function()
		for _, held in { true, false } do
			local siege, one = alone()
			pass(siege, 3.2)
			put(one, "Belt")
			one.Grip = 40
			Sim.Shake(siege)
			Sim.Hold(siege, 1, held)
			local events = pass(siege, 3)
			expect(has(events, "Fell") == nil, `held {held}`).toEqual(held)
		end
	end)

	test("who climbs on gets away from a swat", function()
		for _, goes in { true, false } do
			local siege, one = alone()
			pass(siege, 3.2)
			put(one, "ShoulderR")
			check(Sim.Swat(siege, 1))
			expect(siege.Giant.Act.Side).toEqual("Left")
			if goes then
				check(Sim.Go(siege, 1, "Nape"))
			end
			expect(has(pass(siege, 2), "Hit") == nil, `goes {goes}`).toEqual(goes)
		end
		local siege, one = alone()
		pass(siege, 3.2)
		put(one, "Belt")
		check(not Sim.Swat(siege, 1), "no hand gets to the belt")
	end)

	test("a shout draws the fists", function()
		local function slams(shouts)
			local count = 0
			for seed = 1, 60 do
				local siege = Sim.New(dice(seed))
				local up = Sim.AddSieger(siege, 1, "Up", false, 0, 0)
				put(up, "Belt")
				local x, z = Sim.ToWorld(siege.Giant, 0.5, -2)
				Sim.AddSieger(siege, 2, "Down", false, x, z)
				siege.Clock, siege.Giant.Ready = 5, 0
				if shouts then
					Sim.Shout(siege, 2)
				end
				Mind.Think(siege)
				count += if siege.Giant.Act and siege.Giant.Act.Move == "Slam" then 1 else 0
			end
			return count
		end
		local quiet, loud = slams(false), slams(true)
		check(loud > quiet + 10, `{quiet} and {loud}`)
	end)

	test("whole sieges by computer players end, and are neither sure nor hopeless", function()
		local won, lost, clock, late = 0, 0, 0, 0
		for seed = 1, 60 do
			local siege = Sim.New(dice(seed))
			local crew = {}
			for id = 1, 3 do
				local x, z = Sim.Camp(-id)
				Sim.AddSieger(siege, -id, "Bot", true, x, z)
			end
			while siege.Over == nil do
				Sim.Step(siege, 0.2, function(on, dt)
					Mind.Think(on)
					Crew.Think(on, crew, dt)
				end)
				for _, sieger in siege.Siegers do
					check(sieger.X == sieger.X and sieger.Grip <= CONFIG.Grip)
				end
			end
			clock += siege.Clock
			if siege.Over == "Won" then
				won += 1
			else
				lost += 1
			end
			late += if siege.Clock >= CONFIG.Seconds then 1 else 0
		end
		print(
			`siege: three computer players won {won} of {won + lost}, {late} ran out of time, {math.floor(clock / 60)} s on average`
		)
		check(won >= 5 and won <= 57, `{won} won`)
	end)

	test("a kneeling giant can be taken from before, beside and behind", function()
		local siege, one = alone()
		siege.Giant.Knelt = 0
		for _, spot in { { 0.6, -1.9 }, { 1.3, -0.5 }, { 0.6, 1.9 }, { -1.3, 0.8 }, { -0.5, -1.9 }, { 0, 0 } } do
			one.X, one.Z = Sim.ToWorld(siege.Giant, spot[1], spot[2])
			check(Sim.CanGrab(siege, one) ~= nil, `{spot[1]}, {spot[2]}`)
		end
		one.X, one.Z = Sim.ToWorld(siege.Giant, 0.6, -2.8)
		check(Sim.CanGrab(siege, one) == nil, "too far")
	end)

	test("up leads to a glowing stone from everywhere, down to the ground", function()
		local siege = alone()
		local function walk(from, next)
			local spot, high = Sim.SpotOf(from), {}
			for _ = 1, 12 do
				local to, way = next(spot)
				if to == nil then
					return Sim.NodeAt(spot), high
				end
				-- In the middle of the way it still says the same
				for _, share in { 0.02, 0.5, 0.98 } do
					local at = if WAYS[way].To == to then share else 1 - share
					expect((next({ Way = way, Share = at })), `{from} to {to}`).toEqual(to)
				end
				table.insert(high, CONFIG.Nodes[to].Height)
				spot = { Way = way, Share = if WAYS[way].To == to then 1 else 0 }
			end
			error("goes round and round from " .. from)
		end
		for node in CONFIG.Nodes do
			for stone in CONFIG.Stones do
				expect((walk(node, function(spot)
					return Way.Up(spot, stone)
				end))).toEqual(stone)
			end
			local last, high = walk(node, Way.Down)
			check(CONFIG.Nodes[last].Grab ~= nil, `{node} down to {last}`)
			for index = 2, #high do
				check(high[index] < high[index - 1], `{node}: down is down`)
			end
		end
		expect(Way.Goal(siege, Sim.SpotOf("FootR"))).toEqual("KneeR")
		siege.Giant.Stones.KneeR = 0
		check(CONFIG.Nodes[Way.Goal(siege, Sim.SpotOf("KneeR"))].Height > 1, "on up, not down the other leg")
		siege.Giant.Stones.KneeL, siege.Giant.Stones.ShoulderL = 0, 0
		expect(Way.Goal(siege, Sim.SpotOf("ShoulderL"))).toEqual("ShoulderR")
		siege.Giant.Stones.ShoulderR = 0
		expect(Way.Goal(siege, Sim.SpotOf("ShoulderR"))).toEqual("Crown")
	end)

	-- One player and two computer players. The player holds up, hammers, holds tight and rests, a moment late and not always
	local function led(seed, plays, minds)
		local siege, crew = Sim.New(dice(seed), CONFIG.FallsAlone), {}
		local x, z = Sim.Camp(1)
		local one = Sim.AddSieger(siege, 1, "One", false, x, z)
		for id = 1, 2 do
			local bx, bz = Sim.Camp(-id)
			Sim.AddSieger(siege, -id, "Bot", true, bx, bz)
		end
		local seen, at, heeds, rests = nil, 0, true, false
		while siege.Over == nil do
			Sim.Step(siege, 0.2, function(on, dt)
				Mind.Think(on)
				Crew.Think(on, crew, dt)
				if not plays then
					return
				end
				local act = on.Giant.Act
				if act ~= seen then
					seen, at, heeds = act, on.Clock + 0.7, on.Random() < minds
				end
				local danger = act and not act.Landed and on.Clock >= at and heeds
				if one.State == "Ground" then
					if not Sim.Grab(on, 1) then
						local gx, gz = Sim.HoldAt(on, if on.Giant.Stones.KneeR > 0 then "FootR" else "FootL")
						local dx, dz = gx - one.X, gz - one.Z
						local far = math.max(1, math.sqrt(dx * dx + dz * dz))
						Sim.Place(on, 1, one.X + dx / far * 25 * dt, one.Z + dz / far * 25 * dt)
					end
				elseif one.State == "Climb" then
					local shake = act and act.Move == "Shake" and heeds and on.Clock >= at
					Sim.Hold(on, 1, shake == true)
					if shake then
						return
					end
					local node = Sim.NodeAt(one.Spot)
					local goal = Way.Goal(on, one.Spot)
					rests = node ~= nil and CONFIG.Nodes[node].Ledge == true and one.Grip < (if rests then 85 else 35)
					if
						danger
						and act.Move == "Swat"
						and act.Spot
						and Sim.Between(act.Spot, one.Spot) < CONFIG.SwatReach
					then
						Sim.Go(on, 1, (Way.Down(one.Spot)))
					elseif not rests and goal == node then
						Sim.Hammer(on, 1)
					elseif not rests and goal then
						Sim.Go(on, 1, (Way.Up(one.Spot, goal)))
					end
				end
			end)
		end
		return siege, one
	end

	test("with a player the helpers draw the fists, and do not win by themselves", function()
		for seed = 1, 10 do
			local siege = led(seed, false, 0)
			expect(siege.Over).toEqual("Lost")
			expect(Sim.Broken(siege)).toEqual(0)
		end
		-- Who minds three warnings in four, and who minds hardly any
		local wins = {}
		for index, minds in { 0.75, 0.5, 0.25, 0 } do
			local won, clock = 0, 0
			for seed = 1, 40 do
				local siege, one = led(seed, true, minds)
				won += if siege.Over == "Won" then 1 else 0
				clock += siege.Clock
				if siege.Over == "Won" then
					check(one.Damage > 900, "the player broke the stones")
				end
			end
			print(`siege: a player who minds {minds * 100}% won {won} of 40, {math.floor(clock / 40)} s on average`)
			wins[index] = won
		end
		check(wins[1] >= 25, "a careful player wins")
		check(wins[4] < wins[1], "a careless one less often")
	end)

	test("told to climb, the helpers hammer too, but leave the crown", function()
		local siege, crew = Sim.New(dice(3)), {}
		Sim.AddSieger(siege, 1, "One", false, Sim.Camp(1))
		siege.Order = "Climb"
		for id = 1, 2 do
			Sim.AddSieger(siege, -id, "Bot", true, Sim.Camp(-id))
		end
		local hit = false
		for _ = 1, 300 do
			Sim.Step(siege, 0.2, function(on, dt)
				Crew.Think(on, crew, dt)
			end)
			hit = hit or siege.Giant.Stones.KneeL + siege.Giant.Stones.KneeR < 280
		end
		check(hit, "they hammer")
		for stone in CONFIG.Stones do
			siege.Giant.Stones[stone] = if stone == "Crown" then 300 else 0
		end
		for _ = 1, 600 do
			Sim.Step(siege, 0.2, function(on, dt)
				Crew.Think(on, crew, dt)
			end)
		end
		expect(siege.Giant.Stones.Crown).toEqual(300)
	end)

	test("the colossus can be played, and only when it is free", function()
		local siege = alone()
		siege.Giant.Player = 9
		pass(siege, 3.2)
		Mind.Think(siege)
		expect(siege.Giant.Act).toBeNil()
		check(Sim.Stomp(siege, 0, 0))
		pass(siege, Colossus.Length({ Move = "Stomp" }) + 0.2)
		check(not Sim.Free(siege))
		pass(siege, CONFIG.RestAsPlayer + 0.2)
		check(Sim.Free(siege))
	end)
end
