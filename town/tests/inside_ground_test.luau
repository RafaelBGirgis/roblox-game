--!nonstrict
-- The ground a hero's own machine builds (Shared/InsideGround): which grids are solid, what a change of the kingdom makes
-- and removes, the trusses of the ladders and the doors a hero walks through.
return function(h)
	local Grid = h.load("Grid")
	local Inside = h.load("Inside")
	local InsideConfig = h.load("Config/InsideConfig")
	local InsideGround = h.load("InsideGround")
	local KingdomMaker = h.load("Sim/KingdomMaker")
	local KingdomSim = h.load("Sim/KingdomSim")
	local expect, test, check = h.expect, h.test, h.check

	local function fresh()
		return KingdomSim.new(-5, "Test")
	end
	local function vec(x, y, z)
		local made = Inside.Frame("Chest") * 1
		made.X, made.Y, made.Z = x, y, z
		return made
	end
	local function count(list)
		local total = 0
		for _ in list do
			total += 1
		end
		return total
	end
	-- What the client does with a diff, without the parts
	local function apply(have, want)
		local add, drop = InsideGround.Diff(have, want)
		for _, name in drop do
			have[name] = nil
		end
		for _, name in add do
			have[name] = want[name]
		end
		return #add, #drop
	end

	test("solid are the grid the hero is in and those behind its open doors", function()
		local state = fresh()
		for _, id in Grid.Ids do
			local grids = InsideGround.Grids(state, id)
			expect(grids[1]).toBe(id)
			local seen = {}
			for index, other in grids do
				check(not seen[other], `{id}: {other} twice`)
				seen[other] = true
				if index > 1 then
					check(state.Open[id] and state.Open[other], `{id}: {other} is behind a shut door`)
				end
			end
		end
		-- A new kingdom: the chest and what is open beside it, and never the whole body
		local first = InsideGround.Grids(state, "Chest")
		check(#first >= 1 and #first < #Grid.Ids, "a new kingdom has shut doors")
		for _, id in Grid.Ids do
			state.Open[id] = true
		end
		local all = InsideGround.Grids(state, "Chest")
		check(#all > #first, "open doors lead somewhere")
		for _, door in Inside.Doors(state, "Chest") do
			check(table.find(all, door.To.Grid) ~= nil, `the chest's neighbour {door.To.Grid}`)
		end
	end)

	test("the same thing has the same name, in every grid another", function()
		local state = KingdomMaker.OldMoss(-1, "Old Moss", 5)
		local names = {}
		for _, id in Grid.Ids do
			local wanted = InsideGround.Wanted(state, id)
			expect(count(wanted.Solids)).toBe(#Inside.Solids(state, id))
			expect(count(wanted.Climbs)).toBe(#Inside.Climbs(state, id))
			expect(count(wanted.Doors)).toBe(#Inside.Doors(state, id))
			for _, kind in { "Solids", "Climbs", "Doors" } do
				for name in wanted[kind] do
					check(not names[name], `{name} twice`)
					names[name] = true
					check(string.sub(name, 1, #id + 1) == id .. "/", `{name} does not say it is of {id}`)
				end
			end
			-- Asked again, nothing is new and nothing is gone
			local again = InsideGround.Wanted(state, id)
			for _, kind in { "Solids", "Climbs", "Doors" } do
				local add, drop = InsideGround.Diff(wanted[kind], again[kind])
				expect(#add + #drop).toBe(0)
			end
		end
	end)

	test("a stroke of digging changes a handful of blocks, never all of them", function()
		local state = fresh()
		local id = "Chest"
		local have = {}
		local made = apply(have, InsideGround.Wanted(state, id).Solids)
		expect(made).toBe(count(have))
		check(made > 10, "a chest has rock")
		-- Dig the cells beside some that are open already, a few at a time
		local cells = state.Land[id].Cells
		local columns = Grid.Of(id).Columns
		local dug, most = 0, 0
		for cell = 1, #cells do
			local open = string.sub(cells, cell, cell) ~= "0"
			local beside = cell % columns ~= 0 and cell + 1 or nil
			if open and beside and string.sub(state.Land[id].Cells, beside, beside) == "0" and dug < 12 then
				state.Land[id] = { Cells = Grid.Set(state.Land[id].Cells, beside, "1"), Found = state.Land[id].Found }
				dug += 1
				local want = InsideGround.Wanted(state, id).Solids
				local add, drop = apply(have, want)
				most = math.max(most, add + drop)
				check(add + drop > 0, "rock went and no block changed")
				expect(count(have)).toBe(count(want))
				for name in want do
					check(have[name] ~= nil, name)
				end
			end
		end
		check(dug > 0, "nothing to dig beside the first cave")
		check(most <= 16, `one cell changed {most} blocks`)
		check(most < made / 2, "a cell rebuilt half the chest")
	end)

	test("add and drop are told apart, in a fixed order", function()
		local add, drop = InsideGround.Diff({ a = 1, b = 2, z = 3 }, { b = true, c = true, d = true })
		expect(table.concat(add, ",")).toBe("c,d")
		expect(table.concat(drop, ",")).toBe("a,z")
		add, drop = InsideGround.Diff({}, {})
		expect(#add + #drop).toBe(0)
	end)

	test("a door that opens is another door, and leads where Shared/Inside says", function()
		local state = fresh()
		local shut = InsideGround.Wanted(state, "Chest").Doors
		for _, id in Grid.Ids do
			state.Open[id] = true
		end
		local open = InsideGround.Wanted(state, "Chest").Doors
		expect(count(open)).toBe(count(shut))
		local add, drop = InsideGround.Diff(shut, open)
		check(#add > 0 and #add == #drop, "doors that opened are made anew")
		for name, door in open do
			check(door.Open, name)
			-- Standing in the doorway takes the hero through; standing where one arrives does not take them back
			local found = InsideGround.DoorAt(open, door.Center)
			check(found ~= nil and found.Key == door.Key, `{name} is not found in its own doorway`)
			local back = InsideGround.DoorAt(InsideGround.Wanted(state, door.To.Grid).Doors, door.Arrive)
			check(back == nil, `{name}: one arrives in a doorway of {door.To.Grid}`)
			local body = vec(door.Arrive.X, door.Arrive.Y + 3, door.Arrive.Z)
			back = InsideGround.DoorAt(InsideGround.Wanted(state, door.To.Grid).Doors, body)
			check(back == nil, `{name}: a body that arrives stands in a doorway of {door.To.Grid}`)
		end
		-- A shut door takes nobody anywhere
		for name, door in shut do
			if not door.Open then
				check(InsideGround.DoorAt(shut, door.Center) == nil, `{name} is shut and lets a hero through`)
			end
		end
		-- Far from any door
		check(InsideGround.DoorAt(open, vec(0, InsideConfig.Floor, 0)) == nil)
	end)

	test("a ladder is filled with trusses that a body can climb", function()
		local found = 0
		local states = { KingdomMaker.OldMoss(-1, "Old Moss", 5), fresh() }
		local hollow = fresh()
		for _, id in Grid.Ids do
			hollow.Open[id] = true
			if Grid.Of(id).Kind == "Cave" then
				hollow.Land[id].Cells = string.rep("1", Grid.Count(id))
			end
		end
		table.insert(states, hollow)
		for _, state in states do
			for _, id in Grid.Ids do
				for _, climb in Inside.Climbs(state, id) do
					found += 1
					local trusses = InsideGround.Trusses(climb)
					check(#trusses >= 1, climb.Key)
					local top = climb.Center.Y + climb.Size.Y / 2
					local foot = climb.Center.Y - climb.Size.Y / 2
					for _, truss in trusses do
						local size = truss.Size
						-- What a TrussPart can be: two studs thick, a multiple of two long
						expect(size.X).toBe(2)
						expect(size.Z).toBe(2)
						check(size.Y >= 2 and math.abs(size.Y / 2 - math.floor(size.Y / 2 + 0.5)) < 1e-6, climb.Key)
						-- Up to the ledge and not over it, down to the ground or into it
						expect(truss.Center.Y + size.Y / 2).toBeNear(top, 1e-6)
						check(truss.Center.Y - size.Y / 2 <= foot + 1e-6, `{climb.Key} hangs in the air`)
						check(truss.Center.Y - size.Y / 2 > foot - 2, `{climb.Key} goes deep into the ground`)
						-- Within the ladder's own block
						check(math.abs(truss.Center.X - climb.Center.X) <= climb.Size.X / 2 - 1 + 1e-6, climb.Key)
						expect(truss.Center.Z).toBe(climb.Center.Z)
					end
				end
			end
		end
		check(found > 0, "no ladder anywhere to try")
		-- A terrace that is not a whole number of trusses high
		local odd = InsideGround.Trusses({
			Key = "T1",
			Grid = "Back",
			Kind = "Terrace",
			Cell = 1,
			Top = 2,
			Center = vec(0, 10, 0),
			Size = vec(6, 7.3, 2),
		})
		expect(#odd).toBe(3)
		expect(odd[1].Size.Y).toBe(8)
		expect(odd[1].Center.Y + 4).toBeNear(10 + 3.65, 1e-6)
		expect(odd[1].Center.X).toBe(-2)
		expect(odd[3].Center.X).toBe(2)
	end)

	test("the start of every kingdom stands on solid ground that is built first", function()
		for _, state in { fresh(), KingdomMaker.OldMoss(-1, "Old Moss", 5) } do
			local grid, start = Inside.Start(state)
			expect(InsideGround.Grids(state, grid)[1]).toBe(grid)
			local under = false
			for _, box in InsideGround.Wanted(state, grid).Solids do
				local c, s = box.Center, box.Size
				if
					math.abs(start.X - c.X) <= s.X / 2
					and math.abs(start.Z - c.Z) <= s.Z / 2
					and math.abs(c.Y + s.Y / 2 - start.Y) < 0.01
				then
					under = true
				end
			end
			check(under, "nothing to stand on at the start")
			expect(Inside.GridAt(vec(start.X, start.Y + 3, start.Z))).toBe(grid)
			check(start.Y > InsideConfig.Floor + 20, "the start is at the bottom of everything")
		end
	end)
end
