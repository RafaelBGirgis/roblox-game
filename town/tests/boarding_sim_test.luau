--!nonstrict
return function(h)
	local BoardingSim = h.load("Sim/BoardingSim")
	local BoardingConfig = h.load("Config/BoardingConfig")
	local CityConfig = h.load("Config/CityConfig")
	local GoodsConfig = h.load("Config/GoodsConfig")
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local expect, test, check = h.expect, h.test, h.check

	local STEP = BoardingConfig.StepSeconds
	local LEFT = { X = -1, Y = 0, Z = 0 }

	-- Fixed dice, so a failing fight fails again
	local function dice(seed)
		local state = seed * 7919 + 13
		return function()
			state = (state * 48271) % 2147483647
			return state / 2147483647
		end
	end

	local nextId = 0
	local function building(kind, grid, column, row, more)
		nextId += 1
		local made = {
			Id = nextId,
			Kind = kind,
			Grid = grid,
			Plot = Grid.Cell(grid, column, row),
			Turn = 0,
			Level = 1,
			Health = 1,
			Progress = 1,
			Work = 1,
		}
		for key, value in more or {} do
			made[key] = value
		end
		return made
	end

	-- Paints a rectangle of cells
	local function paint(state, id, letter, c1, r1, c2, r2)
		local cells = string.split(state.Land[id].Cells, "")
		for column = c1, c2 do
			for row = r1, r2 do
				local cell = Grid.Cell(id, column, row)
				if not Grid.IsWay(id, cell) and not Grid.IsHeart(id, cell) then
					cells[cell] = letter
				end
			end
		end
		state.Land[id].Cells = table.concat(cells)
	end

	-- A golem with roads and a tunnel from both shoulders to the heart
	local function town(id, buildings, more)
		local state = {
			TownId = id,
			Name = `Town {id}`,
			Land = {},
			Open = { Chest = true, LeftShoulder = true, RightShoulder = true },
			Buildings = buildings or {},
			Goods = {},
			Coins = 0,
			People = { Settlers = 20 },
			Castle = { Rank = 0, Walls = 0, Moat = 0 },
		}
		for grid in GridConfig.Grids do
			state.Land[grid] = { Cells = Grid.Start(grid), Found = "" }
		end
		paint(state, "Chest", "1", 1, 36, 40, 36)
		paint(state, "LeftShoulder", "r", 1, 18, 30, 18)
		paint(state, "RightShoulder", "r", 1, 18, 30, 18)
		for key, value in more or {} do
			state[key] = value
		end
		return state
	end

	local function run(battle, seconds, each)
		local events = {}
		for _ = 1, math.round(seconds / STEP) do
			BoardingSim.Step(battle, STEP)
			for _, event in battle.Events do
				table.insert(events, event)
			end
			table.clear(battle.Events)
			if each then
				each()
			end
			if battle.Winner then
				break
			end
		end
		return events
	end

	local function count(events, kind)
		local total = 0
		for _, event in events do
			total += if event.Kind == kind then 1 else 0
		end
		return total
	end

	local function start(a, armyA, b, armyB, seed)
		local battle = BoardingSim.new(dice(seed or 1))
		BoardingSim.Join(battle, a, armyA)
		BoardingSim.Join(battle, b, armyB)
		battle.Clock = BoardingConfig.AfterSeconds
		return battle
	end

	-- Sends every wave as soon as it can go; the seconds until the gem is taken, or nil
	local function siege(battle, seconds, direction)
		local began = battle.Clock
		run(battle, seconds, function()
			BoardingSim.Board(battle, 1, 2, direction or LEFT)
		end)
		return if battle.Winner == 1 then battle.Clock - began else nil
	end

	test("config: goods, kinds and landings exist", function()
		for name, kind in BoardingConfig.Kinds do
			for good in kind.Cost or {} do
				check(
					GoodsConfig[good] or (GoodsConfig.Goods and GoodsConfig.Goods[good]),
					`{name} costs unknown {good}`
				)
			end
		end
		for id in BoardingConfig.Landings do
			check(GridConfig.Grids[id], `no district {id}`)
		end
		for _, kind in BoardingConfig.Trained do
			check(BoardingConfig.Kinds[kind].Cost, `{kind} has no price`)
		end
	end)

	test("every cell of an open golem leads to the heart, also from solid rock", function()
		local state = town(1)
		for id in GridConfig.Grids do
			state.Open[id] = true
		end
		for _, id in { "Chest" } do
			paint(state, id, "0", 1, 1, 40, 40)
		end
		local field = BoardingSim.Field(state, BoardingConfig.Ground)
		for id in GridConfig.Grids do
			for cell = 1, Grid.Count(id) do
				if string.sub(state.Land[id].Cells, cell, cell) ~= "x" then
					check(field.Left[BoardingSim.Node(id, cell)], `{id} {cell} is cut off`)
				end
			end
		end
	end)

	test("closed districts cannot be entered", function()
		local field = BoardingSim.Field(town(1), BoardingConfig.Ground)
		expect(field.Left[BoardingSim.Node("Back", 1)]).toBe(nil)
	end)

	test("soldiers take the road round a wall, and climbers go over it", function()
		local state = town(1)
		paint(state, "LeftShoulder", "#", 13, 9, 14, 34)
		paint(state, "LeftShoulder", "r", 12, 8, 15, 8)
		local from = BoardingSim.Node("LeftShoulder", Grid.Cell("LeftShoulder", 12, 18))
		local function crosses(ground)
			local field = BoardingSim.Field(state, ground)
			local node = from
			while field.Next[node] do
				node = field.Next[node]
				local id, cell = BoardingSim.Place(node)
				if string.sub(state.Land[id].Cells, cell, cell) == "#" then
					return true
				end
			end
			return false
		end
		expect(crosses(BoardingConfig.ClimberGround)).toBe(true)
		check(
			BoardingSim.Field(state, BoardingConfig.Ground).Left[from]
				> BoardingSim.Field(state, BoardingConfig.ClimberGround).Left[from],
			"a wall costs climbers less"
		)
	end)

	test("Step1 walks from anywhere to anywhere", function()
		local field = BoardingSim.Field(town(1), BoardingConfig.Ground)
		local a = BoardingSim.Node("LeftShoulder", Grid.Cell("LeftShoulder", 4, 6))
		local b = BoardingSim.Node("RightShoulder", Grid.Cell("RightShoulder", 18, 24))
		local node, steps = a, 0
		while node ~= b and steps < 600 do
			node = BoardingSim.Step1(field, node, b)
			steps += 1
		end
		expect(node).toBe(b)
		expect(BoardingSim.Step1(field, b, b)).toBe(nil)
	end)

	test("training needs barracks, room and goods, and pays for them", function()
		local state = town(1)
		local army = {}
		local ok, why = BoardingSim.Train(state, army, "Spears")
		expect(ok).toBe(false)
		expect(why).toBe("Build barracks first.")
		table.insert(state.Buildings, building("Barracks", "Chest", 10, 30))
		ok, why = BoardingSim.Train(state, army, "Spears")
		expect(ok).toBe(false)
		check(string.find(why, "Needs"), why)
		state.Goods = { Weapons = 100, Bread = 100, Cloth = 100 }
		state.Coins = 1000
		for _ = 1, CityConfig.Barracks.Soldiers do
			expect((BoardingSim.Train(state, army, "Spears"))).toBe(true)
		end
		expect(state.Goods.Weapons).toBe(100 - CityConfig.Barracks.Soldiers * BoardingConfig.Kinds.Spears.Cost.Weapons)
		expect((BoardingSim.Train(state, army, "Archers"))).toBe(false)
		expect((BoardingSim.Train(state, army, "Militia"))).toBe(false)
		expect((BoardingSim.Train(state, army, "Nonsense"))).toBe(false)
		expect(BoardingSim.ArmySize(army)).toBe(CityConfig.Barracks.Soldiers)
	end)

	test("CleanArmy drops everything that is not an army", function()
		expect(BoardingSim.ArmySize(BoardingSim.CleanArmy(nil))).toBe(0)
		expect(
			BoardingSim.ArmySize(BoardingSim.CleanArmy({ Spears = 0 / 0, Archers = -3, Climbers = "9", Dragons = 4 }))
		).toBe(0)
		expect(BoardingSim.ArmySize(BoardingSim.CleanArmy({ Spears = 2.9, Archers = math.huge }))).toBe(2)
		expect(BoardingSim.ArmySize(BoardingSim.CleanArmy({ Spears = 999, Archers = 999 }))).toBe(
			BoardingConfig.MostSoldiers
		)
	end)

	test("boarding waits for the ropes, a living golem and soldiers", function()
		local battle = BoardingSim.new(dice(1))
		BoardingSim.Join(battle, town(1), { Spears = 10 })
		BoardingSim.Join(battle, town(2), {})
		expect((BoardingSim.Board(battle, 1, 2, LEFT))).toBe(false) -- the round is too young
		battle.Clock = BoardingConfig.AfterSeconds
		expect((BoardingSim.Board(battle, 1, 1, LEFT))).toBe(false)
		expect((BoardingSim.Board(battle, 1, 9, LEFT))).toBe(false)
		expect((BoardingSim.Board(battle, 2, 1, LEFT))).toBe(false) -- townsfolk stay at home
		expect((BoardingSim.Board(battle, 1, 2, LEFT, { Archers = true }))).toBe(false)
		expect((BoardingSim.Board(battle, 1, 2, LEFT))).toBe(true)
		expect(BoardingSim.AtHome(battle, 1)).toBe(10 - BoardingConfig.WaveSize)
		expect((BoardingSim.Board(battle, 1, 2, LEFT))).toBe(false) -- the next wave takes a while
		expect(battle.Events[1].Grid).toBe("LeftShoulder")
		expect(#battle.Events[1].Units).toBe(BoardingConfig.WaveSize)
	end)

	test("a wave lands on the side that faces the attacker, if it is open", function()
		local state = town(1)
		expect(BoardingSim.Landing(state, { X = 1, Y = 0, Z = 0 })).toBe("RightShoulder")
		check(BoardingSim.Landing(state, { X = 0.1, Y = 0, Z = 1 }) ~= "Back", "the back is still closed")
		state.Open.Back = true
		state.Open.LeftLeg = true
		expect(BoardingSim.Landing(state, { X = 0.1, Y = 0, Z = 1 })).toBe("Back")
		expect(BoardingSim.Landing(state, { X = -0.1, Y = 0, Z = -1 })).toBe("LeftLeg")
	end)

	test("torn ropes bring everybody back, bruises and all", function()
		local battle = start(town(1), { Spears = 4 }, town(2), {})
		BoardingSim.Board(battle, 1, 2, LEFT)
		expect(#BoardingSim.Ropes(battle)).toBe(1)
		BoardingSim.Snap(battle, 1, 2)
		expect(#BoardingSim.Ropes(battle)).toBe(0)
		run(battle, BoardingConfig.ReturnSeconds + 0.2)
		expect(BoardingSim.AtHome(battle, 1)).toBe(4)
	end)

	test("an undefended gem falls, but not at once", function()
		local seconds = siege(start(town(1), { Spears = 6, Climbers = 3, Archers = 3 }, town(2), {}), 140)
		check(seconds, "twelve soldiers must beat a few townsfolk")
		print(`  12 soldiers against townsfolk: {math.round(seconds)} s`)
		check(seconds > 22 and seconds < 90, `took {seconds} s`)
	end)

	test("equal armies hold out longer than none", function()
		local army = { Spears = 6, Climbers = 3, Archers = 3 }
		local home = { building("Barracks", "Chest", 9, 36), building("Barracks", "Chest", 31, 36) }
		local taken, slept = 0, 0
		for seed = 1, 6 do
			local seconds = siege(start(town(1), army, town(2, home), army, seed), 138)
			print(`  equal armies, sleeping golem: {if seconds then math.round(seconds) .. " s" else "held"}`)
			slept += seconds or 138
			-- The golem helps: it stomps now and then, and throws nobody out
			local battle = start(town(1), army, town(2, home), army, seed)
			local next = 0
			run(battle, 138, function()
				BoardingSim.Board(battle, 1, 2, LEFT)
				if battle.Clock > next then
					next = battle.Clock + 8
					BoardingSim.Stomp(battle, 2)
				end
			end)
			taken += if battle.Winner then 1 else 0
		end
		print(`  with stomps {taken} of 6 fell`)
		check(slept / 6 > 55, `a sleeping golem lost its gem after {slept / 6} s`)
		check(taken <= 3, `{taken} of 6 fell`)
	end)

	test("knocking the golem down again and again opens the way for equal armies", function()
		local army = { Spears = 6, Climbers = 3, Archers = 3 }
		local taken, quickest = 0, math.huge
		for seed = 1, 6 do
			local home = { building("Barracks", "Chest", 9, 36), building("Barracks", "Chest", 31, 36) }
			local battle = start(town(1), army, town(2, home), army, seed)
			local began, next = battle.Clock, 10
			run(battle, 138, function()
				BoardingSim.Board(battle, 1, 2, LEFT)
				local arrived = 0
				for _, unit in battle.Units do
					arrived += if unit.Status == "Aboard" and unit.Fighting then 1 else 0
				end
				if battle.Clock - began > next and arrived >= 3 then
					next = battle.Clock - began + 20 -- a golem that times its blows
					BoardingSim.Knockdown(battle, 2, 5)
				end
			end)
			taken += if battle.Winner then 1 else 0
			quickest = math.min(quickest, battle.Clock - began)
		end
		print(`  with knockdowns {taken} of 6 fell, the first after {math.round(quickest)} s`)
		check(taken >= 2, `only {taken} of 6 fell`)
	end)

	test("walls, a moat, a gate and towers slow boarders down", function()
		local function arrival(prepare)
			local state = town(2, {}, { People = {} })
			prepare(state)
			local battle = start(town(1), { Spears = 6 }, state, {})
			for index = #battle.Units, 1, -1 do
				if battle.Units[index].Kind == "Militia" then
					table.remove(battle.Units, index)
				end
			end
			local out = 0
			local began = battle.Clock
			run(battle, 200, function()
				BoardingSim.Board(battle, 1, 2, LEFT)
				for _, unit in battle.Units do
					out += if unit.Status == "Resting" and unit.Wait == BoardingConfig.RestSeconds.Raider then 1 else 0
				end
			end)
			return battle.Clock - began, out
		end
		local open = arrival(function() end)
		local walled = arrival(function(state)
			paint(state, "LeftShoulder", "#", 9, 1, 9, 34)
			paint(state, "LeftShoulder", "w", 6, 1, 8, 34)
		end)
		local gate = arrival(function(state)
			paint(state, "LeftShoulder", "#", 9, 1, 9, 34)
			paint(state, "LeftShoulder", "r", 9, 18, 9, 18)
			table.insert(state.Buildings, building("Gatehouse", "LeftShoulder", 9, 18, { Turn = 1 }))
		end)
		local _, shot = arrival(function(state)
			for _, row in { 13, 14, 22, 23 } do
				table.insert(state.Buildings, building("Watchtower", "LeftShoulder", 12, row))
			end
		end)
		local filled = arrival(function(state)
			paint(state, "Chest", "0", 1, 1, 16, 40)
			paint(state, "Chest", "0", 25, 1, 40, 40)
		end)
		print(
			string.format(
				"  open %.0f, moat and wall %.0f, gate %.0f, sealed heart %.0f s; four towers stop %d of 6",
				open,
				walled,
				gate,
				filled,
				shot
			)
		)
		check(walled > open + 5 and gate > open + 1 and shot > 0 and filled > open + 10, "defences must cost time")
		check(filled < 200, "no golem can seal its heart")
	end)

	test("a broken gate no longer holds anybody up", function()
		local state = town(2)
		local gate = building("Gatehouse", "LeftShoulder", 13, 18, { Turn = 1 })
		table.insert(state.Buildings, gate)
		paint(state, "LeftShoulder", "#", 13, 1, 13, 34)
		local battle = start(town(1), { Spears = 1 }, state, {})
		local node = BoardingSim.Node("LeftShoulder", gate.Plot)
		expect(battle.Sides[2].Ways.Cost[node]).toBe(BoardingConfig.Ground.Gate)
		expect(#battle.Sides[2].Towers).toBe(1)
		gate.Health = 0.1
		BoardingSim.Board(battle, 1, 2, LEFT)
		run(battle, BoardingConfig.CrossSeconds + 2 * BoardingConfig.LookSeconds)
		expect(battle.Sides[2].Ways.Cost[node]).toBe(BoardingConfig.Ground.Ground)
		expect(#battle.Sides[2].Towers).toBe(0)
	end)

	test("a stomp shakes boarders off the decks", function()
		local battle = start(town(1), { Climbers = 4 }, town(2, {}, { People = {} }), {})
		BoardingSim.Board(battle, 1, 2, LEFT)
		run(battle, BoardingConfig.CrossSeconds + 0.3)
		for _ = 1, 4 do
			BoardingSim.Stomp(battle, 2)
		end
		expect(count(battle.Events, "Out")).toBe(4)
		for _, unit in battle.Units do
			check(unit.Owner == 1 or unit.Health > 0, "the golem's own people hold on")
		end
	end)

	test("a knockdown calls soldiers home and dazes the ones who stay", function()
		local battle = start(town(1), { Spears = 6 }, town(2), { Spears = 2 })
		BoardingSim.Board(battle, 1, 2, LEFT)
		run(battle, 3)
		BoardingSim.Knockdown(battle, 2, 5)
		expect(#battle.Events).toBe(0) -- they had nobody out
		run(battle, 1)
		for _, unit in battle.Units do
			check(unit.Owner == 1 or unit.Dazed > 3, "defenders see stars")
		end
		BoardingSim.Knockdown(battle, 1, 5)
		expect(battle.Events[1].Kind).toBe("Home")
		expect((BoardingSim.Recall(battle, 1))).toBe(false)
	end)

	test("a defender in the heart stops the clock, and a free gem slips back", function()
		local battle = start(town(1), { Spears = 1 }, town(2, {}, { People = {} }), {})
		local raider, defender
		for _, unit in battle.Units do
			raider = if unit.Owner == 1 and unit.Kind == "Spears" then unit else raider
			defender = if unit.Owner == 2 then unit else defender
		end
		battle.Units = { raider }
		raider.Status, raider.On, raider.Node = "Aboard", 2, defender.Node
		run(battle, 3)
		local share = battle.Sides[2].Grip.Share
		check(share > 0.2 and share < 0.5, `share {share}`)
		table.insert(battle.Units, defender)
		run(battle, 1)
		expect(battle.Sides[2].Contested).toBe(true)
		expect(battle.Sides[2].Grip.Share).toBe(share)
		BoardingSim.Recall(battle, 1)
		local events = run(battle, BoardingConfig.ReleaseSeconds)
		expect(battle.Sides[2].Grip).toBe(nil)
		expect(count(events, "Freed")).toBe(1)
	end)

	test("a castle holds its gem longer", function()
		local function hold(rank)
			local battle = start(
				town(1),
				{ Spears = 1 },
				town(2, {}, { Castle = { Rank = rank, Walls = 0, Moat = 0 } }),
				{}
			)
			local raider
			for index = #battle.Units, 1, -1 do
				local unit = battle.Units[index]
				if unit.Kind == "Militia" then
					table.remove(battle.Units, index)
				else
					raider = unit
				end
			end
			raider.Status, raider.On = "Aboard", 2
			raider.Node = battle.Sides[2].Posts[1]
			run(battle, 60)
			return battle.Clock - BoardingConfig.AfterSeconds
		end
		local plain, castle = hold(0), hold(5)
		check(math.abs(plain - BoardingConfig.HoldSeconds) < 0.3, `{plain}`)
		check(castle > plain + 5, `{castle}`)
	end)

	test("leaving takes one's soldiers along and frees gems", function()
		local battle = start(town(1), { Spears = 6 }, town(2), { Spears = 3 })
		BoardingSim.Board(battle, 1, 2, LEFT)
		run(battle, 5)
		BoardingSim.Leave(battle, 1)
		for _, unit in battle.Units do
			expect(unit.Owner).toBe(2)
		end
		run(battle, 5)
		battle = start(town(1), { Spears = 6 }, town(2), { Spears = 3 })
		BoardingSim.Board(battle, 1, 2, LEFT)
		run(battle, 5)
		BoardingSim.Leave(battle, 2)
		run(battle, 5)
		expect(BoardingSim.AtHome(battle, 1)).toBe(6)
	end)

	test("a new round puts everybody and every gem back", function()
		local battle = start(town(1), { Spears = 12 }, town(2), {})
		siege(battle, 140)
		expect(battle.Winner).toBe(1)
		BoardingSim.Restart(battle)
		expect(battle.Winner).toBe(nil)
		expect(battle.Sides[2].Grip).toBe(nil)
		expect(BoardingSim.AtHome(battle, 1)).toBe(12)
		for _, unit in battle.Units do
			expect(unit.Health).toBe(BoardingConfig.Kinds[unit.Kind].Health)
		end
	end)

	test("a snapshot tells clients where everybody is", function()
		local battle = start(town(1), { Spears = 4, Archers = 4 }, town(2), { Spears = 3 })
		expect(#BoardingSim.Read(BoardingSim.Snapshot(battle))).toBe(0) -- nobody aboard, nothing to show
		BoardingSim.Board(battle, 1, 2, LEFT)
		run(battle, 6)
		local snapshot = BoardingSim.Snapshot(battle)
		local seen = BoardingSim.Read(snapshot)
		local units = {}
		for _, unit in battle.Units do
			units[unit.Id] = unit
		end
		check(#seen >= 6, `{#seen} seen`)
		for _, one in seen do
			local unit = units[one.Id]
			expect(one.Owner).toBe(unit.Owner)
			expect(one.On).toBe(2)
			expect(one.Kind).toBe(unit.Kind)
			expect(one.Node).toBe(unit.Node)
			expect(one.To).toBe(unit.To)
			check(math.abs(one.Share - unit.Share) < 0.01, "share")
		end
		for _, view in snapshot.Sides do
			if view.TownId == 1 then
				expect(view.Home.Spears or 0).toBe(0)
				expect(view.Away + view.Resting + BoardingSim.AtHome(battle, 1)).toBe(8)
			end
		end
	end)

	test("eight golems with full armies are cheap to step", function()
		local battle = BoardingSim.new(dice(3))
		for id = 1, 8 do
			local state =
				town(id, { building("Barracks", "Chest", 9, 36), building("Watchtower", "LeftShoulder", 18, 15) })
			for grid in GridConfig.Grids do
				state.Open[grid] = true
			end
			BoardingSim.Join(battle, state, { Spears = 12, Archers = 6, Climbers = 6 })
		end
		battle.Clock = BoardingConfig.AfterSeconds
		local began = os.clock()
		local steps = 600
		for _ = 1, steps do
			for id = 1, 8 do
				BoardingSim.Board(battle, id, id % 8 + 1, LEFT)
			end
			BoardingSim.Step(battle, STEP)
			battle.Winner = nil
			table.clear(battle.Events)
		end
		local each = (os.clock() - began) / steps * 1000
		print(
			string.format(
				"  a step of 8 golems and %d soldiers: %.2f ms; snapshot %d bytes",
				#battle.Units,
				each,
				buffer.len(BoardingSim.Snapshot(battle).Units)
			)
		)
		check(each < 6, `{each} ms`)
	end)
end
