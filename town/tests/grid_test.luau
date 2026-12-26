--!nonstrict
-- The golem's land (Shared/Grid): cells, digging, painting, what fits where, roads and ways, places for buildings.
return function(h)
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local CityConfig = h.load("Config/CityConfig")
	local SecretConfig = h.load("Config/SecretConfig")
	local expect, test, check = h.expect, h.test, h.check

	local function fresh()
		local open = {}
		for _, id in Grid.Ids do
			open[id] = true
		end
		return { Land = Grid.NewLand(), Open = open, Buildings = {}, NextId = 1 }
	end

	local function put(state, id, column, row, character)
		local land = state.Land[id]
		land.Cells = Grid.Set(land.Cells, Grid.Cell(id, column, row), character)
	end

	local function fill(state, id, left, right, bottom, top, character)
		for row = bottom, top do
			for column = left, right do
				put(state, id, column, row, character)
			end
		end
	end

	local function add(state, id, kind, column, row, turn)
		local building = {
			Id = state.NextId,
			Kind = kind,
			Grid = id,
			Plot = Grid.Cell(id, column, row),
			Turn = turn or 0,
			Level = 1,
			Health = 1,
			Progress = 1,
			Work = 0,
		}
		state.NextId += 1
		table.insert(state.Buildings, building)
		return building
	end

	local function refused(ok, reason, word)
		check(not ok and reason and string.find(reason, word, 1, true), `{ok} {reason}, wanted {word}`)
	end

	local function dice(seed)
		local value = seed * 7919 + 13
		return function(most)
			value = (value * 48271) % 2147483647
			return value % most + 1
		end
	end

	-- Digs or paints in the order given, as the sim will
	local function paint(state, id, cells, tool)
		for index, cell in cells do
			local ok, reason = Grid.CanPaint(state, id, cell, tool)
			check(ok, `{tool} {index} of {#cells} in {id}: {reason}`)
			state.Land[id].Cells = Grid.Set(state.Land[id].Cells, cell, Grid.Leaves(tool, id))
		end
	end

	test("ten grids and nine shelves with sound starts, cells and places", function()
		expect(#Grid.Ids).toBe(19)
		local all = 0
		for _, id in Grid.Ids do
			local config, count = Grid.Of(id), Grid.Count(id)
			all += count
			expect(count).toBe(config.Columns * config.Rows)
			check(Grid.Valid(id, Grid.Start(id)), id)
			check(not Grid.Valid(id, Grid.Start(id) .. "0") and not Grid.Valid(id, 5), id)
			for cell = 1, count do
				local column, row = Grid.At(id, cell)
				check(Grid.Within(id, column, row) and Grid.Cell(id, column, row) == cell, id)
				local place = Grid.Place(id, cell)
				local lifted = { X = place.X, Y = place.Y + GridConfig.Cell / 2, Z = place.Z }
				if string.sub(Grid.Start(id), cell, cell) ~= "x" then
					expect(Grid.CellAt(id, lifted), id).toBe(cell)
				end
			end
			check(not Grid.IsCell(id, 0) and not Grid.IsCell(id, count + 1) and not Grid.IsCell(id, 1.5), id)
			check(not Grid.IsCell(id, 0 / 0) and not Grid.IsCell(id, "1") and Grid.IsCell(id, count), id)
		end
		check(not Grid.IsCell("Elbow", 1) and not Grid.IsCell(nil, 1))
		print(`  {all} cells`)
		check(all >= 6700) -- 7,432 until his back lost its terraces
	end)

	test("ways lead there and back over ground that is always open", function()
		for _, way in GridConfig.Ways do
			local a, b = Grid.Cell(way.A, way.ColumnA, way.RowA), Grid.Cell(way.B, way.ColumnB, way.RowB)
			check(Grid.Within(way.A, way.ColumnA, way.RowA) and Grid.Within(way.B, way.ColumnB, way.RowB), way.B)
			check(Grid.IsWay(way.A, a) and Grid.IsWay(way.B, b))
			expect(Grid.WayTo(way.A, a)).toEqual({ Grid = way.B, Cell = b })
			expect(Grid.WayTo(way.B, b)).toEqual({ Grid = way.A, Cell = a })
			for id, cell in { [way.A] = a, [way.B] = b } do
				local open = if Grid.Of(id).Kind == "Deck" then "r" else "1"
				expect(string.sub(Grid.Start(id), cell, cell)).toBe(open)
				check(not Grid.IsHeart(id, cell))
				for _, tool in { "Fill", "Clear", "Water", "Wall" } do
					check(not Grid.CanPaint(fresh(), id, cell, tool), `{id} {tool}`)
				end
			end
		end
	end)

	test("hills are gentle, keep to their terrace and off the ways and the edges", function()
		for id in GridConfig.Hills do
			local config, high = Grid.Of(id), 0
			check(config.Kind == "Deck", id)
			for cell = 1, Grid.Count(id) do
				local column, row = Grid.At(id, cell)
				local rise = Grid.Rise(id, column, row)
				high = math.max(high, rise)
				if
					Grid.IsWay(id, cell)
					or column == 1
					or row == 1
					or column == config.Columns
					or row == config.Rows
				then
					check(rise < 0.012, `{id} {column}, {row}: {rise}`)
				end
				if column < config.Columns then
					local step = math.abs(Grid.Rise(id, column + 1, row) - rise)
					check(step < 0.048, `{id} {column}, {row}: a step of {step}`)
				end
				if row < config.Rows and Grid.Shelf(id, row) == Grid.Shelf(id, row + 1) then
					local step = math.abs(Grid.Rise(id, column, row + 1) - rise)
					check(step < 0.048, `{id} {column}, {row}: a step of {step}`)
				elseif row < config.Rows then
					check(rise < 0.012 and Grid.Rise(id, column, row + 1) < 0.012, `{id} {row}: over the brink`)
				end
			end
			check(high > 0.03, `{id} is flat`)
			-- People walk up the steepest slope, onto a bridge as well; down a terrace they take a ladder
			local ledge = h.load("Config/CityPeopleConfig").Ledge
			local style = h.load("Config/LandStyle")
			check(0.048 + style.BridgeTop - style.RoadTop < ledge, `a hill is a ledge of {ledge}`)
			check(config.Shelf == nil or config.Shelf.Drop > ledge * 2, `{id}: a terrace is no ledge`)
			-- What a building stands on differs little from its middle
			for _, hill in Grid.Mounds(id) do
				check(hill.Middle < 0 and hill.Size.Y > 0)
			end
		end
		expect(Grid.Rise("Chest", 20, 20)).toBe(0)
		for cell = 1, Grid.Count("LeftShoulder") do
			local column, row = Grid.At("LeftShoulder", cell)
			expect(Grid.Rise("RightShoulder", 31 - column, row)).toBeNear(Grid.Rise("LeftShoulder", column, row), 1e-9)
		end
	end)

	test("mountains are one smooth slope: no steps, no hollows, no kinks, level only where they say so", function()
		local people = h.load("Config/CityPeopleConfig")
		local style = h.load("Config/LandStyle")
		-- From cell to cell: how much it climbs at most, and how much that may change from one cell to the next. The crown's
		-- slope comes up steeply to the level ring for wall and moat; that is where it is steepest, and its only bend
		local most = {
			LeftShoulder = { 0.074, 0.042 },
			RightShoulder = { 0.074, 0.042 },
			Crown = { 0.074, 0.03 },
			Back = { 0.074, 0.042 },
		}
		for id, config in GridConfig.Grids do
			if config.Pack then
				most[id] = most.Back
			end
		end
		for id, mountain in GridConfig.Mountains do
			local config = Grid.Of(id)
			check(config.Kind == "Deck" and config.Shelf == nil and GridConfig.Hills[id] == nil, id)
			local count = table.create(#mountain.Tiers + 1, 0)
			local last, highest, steepest, sharpest, level = 0, 0, 0, 0, 0
			local summit = mountain.Tiers[#mountain.Tiers].Up
			for index, tier in mountain.Tiers do
				check(tier.Up > last, `{id}: tier {index} is not higher`)
				last = tier.Up
			end
			local function rise(column, row)
				return Grid.Rise(id, column, row)
			end
			local function isLevel(column, row)
				local tier = mountain.Tiers[Grid.Tier(id, Grid.Cell(id, column, row))]
				return tier ~= nil and tier.Level == true
			end
			for cell = 1, Grid.Count(id) do
				local column, row = Grid.At(id, cell)
				local tier, up = Grid.Tier(id, cell), rise(column, row)
				check(tier % 1 == 0 and tier >= 0 and tier <= #mountain.Tiers, `{id} {cell}: tier {tier}`)
				count[tier + 1] += 1
				highest = math.max(highest, up)
				check(up >= 0 and up <= summit, `{id} {column}, {row}: {up} high`)
				expect(Grid.Place(id, cell).Y).toBeNear(config.Center.Y + up, 1e-9)
				expect(Grid.Ground(id, Grid.Place(id, cell).X, Grid.Place(id, cell).Z)).toBeNear(
					config.Center.Y + up,
					1e-9
				)
				check(not Grid.OnHill(id, cell), `{id} {cell} is on a hill`)
				if config.Land then
					-- His back is high at the shoulders and runs out at the bottom
					check(row < config.Rows or up < 2 * GridConfig.Cell, `{id} {column}, {row}: the rim lies {up} high`)
				elseif column == 1 or row == 1 or column == config.Columns or row == config.Rows then
					-- A spur may still stand a little where it runs over the rim into the golem's stone
					check(up < 1.4 * GridConfig.Cell, `{id} {column}, {row}: the rim lies {up} high`)
				end
				-- Level where a wall and a moat go round, to the last digit
				if isLevel(column, row) then
					level += 1
					expect(up).toBe(mountain.Tiers[tier].Up)
				end
				for index, side in { { 1, 0 }, { 0, 1 }, { 1, 1 }, { 1, -1 } } do
					if Grid.Within(id, column + side[1], row + side[2]) then
						local other = rise(column + side[1], row + side[2])
						if index <= 2 then
							steepest = math.max(steepest, math.abs(other - up))
							check(math.abs(other - up) <= most[id][1], `{id} {column}, {row}: a step of {other - up}`)
						end
						-- The outlines that streets and rings follow lie side by side; where the slope is steepest three run close
						local far = math.abs(Grid.Tier(id, Grid.Cell(id, column + side[1], row + side[2])) - tier)
						local beside = Grid.Cell(id, column + side[1], row + side[2])
						local ground = string.sub(Grid.Start(id), cell, cell) ~= "x"
							and string.sub(Grid.Start(id), beside, beside) ~= "x"
						check(not ground or far <= 3, `{id} {column}, {row}: {far} tiers to a neighbour`)
					end
				end
				for _, side in { { 1, 0 }, { 0, 1 } } do
					local x, z = side[1], side[2]
					if Grid.Within(id, column + x, row + z) and Grid.Within(id, column - x, row - z) then
						local bend = math.abs(rise(column + x, row + z) + rise(column - x, row - z) - 2 * up)
						local ring = isLevel(column, row)
							or isLevel(column + x, row + z)
							or isLevel(column - x, row - z)
						if not ring then
							sharpest = math.max(sharpest, bend)
							check(bend <= most[id][2], `{id} {column}, {row}: a kink of {bend}`)
						end
					end
				end
				-- Between the middles of cells the ground is bilinear, so a straight way from one to the next is straight
				if column < config.Columns and row < config.Rows then
					local a, b = rise(column + 1, row), rise(column, row + 1)
					local c = rise(column + 1, row + 1)
					for _, x in { 0, 0.25, 0.5, 0.99 } do
						for _, z in { 0, 0.5, 0.75 } do
							local flat = (up * (1 - x) + a * x) * (1 - z) + (b * (1 - x) + c * x) * z
							expect(rise(column + x, row + z)).toBeNear(flat, 1e-9)
						end
					end
				end
				-- Between spurs it goes down as well, but never into a hollow where rain would stand
				if column > 1 and column < config.Columns and row > 1 and row < config.Rows then
					local lowest = math.huge
					for x = -1, 1 do
						for z = -1, 1 do
							if x ~= 0 or z ~= 0 then
								lowest = math.min(lowest, rise(column + x, row + z))
							end
						end
					end
					check(lowest <= up + 1e-9, `{id} {column}, {row}: a hollow, {lowest - up} deep`)
				end
			end
			print(
				string.format(
					"    %s: %.3f high, at most %.3f from cell to cell, bends by %.3f, %d cells level",
					id,
					highest,
					steepest,
					sharpest,
					level
				)
			)
			check(highest > summit - 0.02, `{id}: only {highest} high`)
			check((level > 0) == (id == "Crown"), `{id}: {level} level cells`)
			-- People walk up everywhere, onto a bridge as well
			check(steepest + style.BridgeTop - style.RoadTop < people.Ledge, `{id} is a ledge`)
			-- Beside the deck the ground goes on as at its rim
			expect(rise(-3, 7)).toBe(rise(1, 7))
			expect(rise(5, config.Rows + 9)).toBe(rise(5, config.Rows))
			expect(#mountain.Tiers).toBe(if config.Pack then 3 elseif config.Land then 6 else 7)
			if config.Pack then
				continue -- a shelf runs along the limb: it has no peak and no rings
			end
			-- Every ring goes all the way round, and the summit holds two houses (a house covers 9 cells)
			for index = 1, #mountain.Tiers + 1 do
				check(count[index] >= 20, `{id}: tier {index - 1} has {count[index]} cells`)
			end
			-- The peak lies off the middle, where the highest tier has its own; that of his back would lie before its first row
			local peak = mountain.Tiers[#mountain.Tiers]
			local top = Grid.Cell(
				id,
				math.floor(mountain.Column + (if mountain.Mirror then -peak.X else peak.X)),
				math.max(1, math.floor(mountain.Row + peak.Z))
			)
			expect(Grid.Tier(id, top)).toBe(#mountain.Tiers)
			-- No outline is a circle or an oval: spurs and hollows of more than a cell, without a kink
			local most, least = -math.huge, math.huge
			for step = 0, 359 do
				local spur = Grid.Spur(id, math.rad(step), 3)
				most, least = math.max(most, spur), math.min(least, spur)
				check(math.abs(Grid.Spur(id, math.rad(step + 1), 3) - spur) < 0.25, `{id}: a kink at {step}`)
			end
			check(most > 1 and least < -1, `{id}: spurs from {least} to {most}`)
		end
		expect(Grid.Tier("Chest", 20)).toBe(0)
		expect(Grid.Tier("Crown", 0)).toBe(0)
		expect(Grid.Spur("Chest", 1, 1)).toBe(0)
		for cell = 1, Grid.Count("LeftShoulder") do
			local column, row = Grid.At("LeftShoulder", cell)
			for _, part in { 0, 0.3 } do
				local left = Grid.Rise("LeftShoulder", column + part, row + part)
				expect(Grid.Rise("RightShoulder", 31 - column - part, row + part)).toBeNear(left, 1e-9)
			end
			expect(Grid.Tier("RightShoulder", Grid.Cell("RightShoulder", 31 - column, row))).toBe(
				Grid.Tier("LeftShoulder", cell)
			)
		end
	end)

	test("a building on a slope stands on its highest cell, on a base down to the lowest", function()
		local bare = fresh()
		for id in GridConfig.Mountains do
			bare.Open[id] = true
			bare.Land[id].Cells = string.gsub(bare.Land[id].Cells, "r", ".") -- without the first street
		end
		for id, mountain in GridConfig.Mountains do
			local config = Grid.Of(id)
			local level, upper, places, steepest = 0, 0, 0, 0
			for cell = 1, Grid.Count(id) do
				local column, row = Grid.At(id, cell)
				for _, kind in { "House", "Keep", "Lantern" } do
					for turn = 0, 1 do
						local stand, place = Grid.Stand(id, kind, cell, turn), Grid.Place(id, cell)
						local low, high = math.huge, 0
						for _, under in Grid.Footprint(id, kind, cell, turn) do
							local c, r = Grid.At(id, under)
							low, high = math.min(low, Grid.Rise(id, c, r)), math.max(high, Grid.Rise(id, c, r))
						end
						expect(stand.X).toBe(place.X)
						expect(stand.Z).toBe(place.Z)
						expect(stand.Y).toBeNear(config.Center.Y + high, 1e-9)
						-- Nearly level counts as level: nobody would see so low a base
						local foot = if high - low < GridConfig.LevelWithin then 0 else high - low
						expect(Grid.Foot(id, kind, cell, turn)).toBeNear(foot, 1e-9)
						check(stand.Y >= place.Y - 1e-9, `{id} {column}, {row}: {kind} sinks`)
						if kind == "House" and turn == 0 and Grid.Fits(bare, id, kind, cell, turn) then
							places += 1
							level += if foot == 0 then 1 else 0
							upper += if foot == 0 and low > 0.05 then 1 else 0
							steepest = math.max(steepest, foot)
						end
					end
				end
			end
			-- Every slope carries houses. Who wants level ground finds it on the crown's level ring, on the shoulders near the
			-- rim; the shoulders' peaks are too narrow for it. A cell is 0.046 wide: a base is never higher than a house is wide
			check(
				places > (if config.Pack then 100 elseif id == "Back" then 350 else 600),
				`{id}: only {places} places for a house`
			)
			-- His back slopes everywhere
			check(level >= (if id == "Back" or config.Pack then 0 else 25), `{id}: only {level} level places`)
			check(upper >= (if id == "Crown" then 40 else 0), `{id}: only {upper} level places up on the mountain`)
			check(steepest < 3.7 * GridConfig.Cell, `{id}: a base {steepest} high under a house`)
			print(
				string.format(
					"    %s: %d places for a house, %d level, %d of them up on the mountain, bases up to %.3f high",
					id,
					places,
					level,
					upper,
					steepest
				)
			)
			if not config.Land then
				expect(Grid.Foot(id, "House", 1, 0)).toBe(0) -- a corner without ground, or on the flat
			end
			check(mountain.Tiers[1].Up > 0)
		end
		-- Elsewhere a building stands where its middle cell is
		for _, id in { "Chest", "Skull" } do
			for cell = 1, Grid.Count(id), 7 do
				local stand, place = Grid.Stand(id, "House", cell, 0), Grid.Place(id, cell)
				check(stand.X == place.X and stand.Y == place.Y and stand.Z == place.Z, `{id} {cell}`)
				expect(Grid.Foot(id, "House", cell, 0)).toBe(0)
			end
		end
		-- Slopes forbid nothing that level ground allows
		local state = fresh()
		for id in GridConfig.Mountains do
			for cell = 1, Grid.Count(id) do
				local column, row = Grid.At(id, cell)
				local start = string.sub(Grid.Start(id), cell, cell)
				if start == "x" or Grid.IsWay(id, cell) then
					continue
				end
				for _, tool in { "Water", "Wall", "Road" } do
					if not (tool == "Road" and start == "r" or tool == "Water" and start == "w") then
						local ok, reason = Grid.CanPaint(state, id, cell, tool)
						check(ok, `{id} {column}, {row}: {tool}: {reason}`)
					end
				end
			end
		end
		-- A house on the side of the shoulder: its base is as high as the slope climbs under it
		local side = Grid.Cell("LeftShoulder", 9, 22)
		check(Grid.Fits(state, "LeftShoulder", "House", side, 0), "a house on the slope")
		expect(Grid.Foot("LeftShoulder", "House", side, 0)).toBeNear(
			Grid.Rise("LeftShoulder", 10, 21) - Grid.Rise("LeftShoulder", 8, 23),
			1e-9
		)
		check(Grid.Foot("LeftShoulder", "House", side, 0) > 0.06)
	end)

	test("the left shoulder is joined from birth, so that a first house can stand there", function()
		local state = fresh()
		expect(Grid.Reached(state)).toEqual({ Chest = true, LeftShoulder = true })
		local home = add(state, "LeftShoulder", "House", 20, 16, 2)
		check(Grid.Fits(state, "LeftShoulder", "House", Grid.Cell("LeftShoulder", 20, 20), 0))
		check(Grid.Reach(state)[home.Id])
	end)

	test("digging starts at an edge and leaves what holds something", function()
		local state = fresh()
		local function can(column, row, tool)
			return Grid.CanPaint(state, "Chest", Grid.Cell("Chest", column, row), tool or "Dig")
		end
		local ok, reason = can(3, 5)
		refused(ok, reason, "edge")
		check(can(39, 36), "beside the way")
		check(select(2, can(20, 32)) == nil, "already open")
		ok, reason = can(20, 32, "Fill")
		refused(ok, reason, "heart")
		ok, reason = can(1, 36, "Fill")
		refused(ok, reason, "way")
		check(can(13, 32, "Fill"))
		check(not can(13, 32, "Road") and not can(13, 32, "Dig") and not can(13, 32, "Pickle"))

		fill(state, "Chest", 2, 4, 5, 7, "1")
		add(state, "Chest", "House", 3, 5)
		add(state, "Chest", "CaveLamp", 14, 34)
		ok, reason = can(3, 4)
		refused(ok, reason, "holds up")
		ok, reason = can(2, 7, "Fill")
		refused(ok, reason, "House")
		check(can(1, 5) and can(3, 8))
		ok, reason = can(14, 34, "Fill")
		refused(ok, reason, "in the way")
		state.Open.Chest = false
		ok, reason = can(1, 5)
		refused(ok, reason, "opens when")
	end)

	test("floors carry houses, and stay while they do", function()
		local state = fresh()
		local function can(tool, column, row)
			return Grid.CanPaint(state, "Chest", Grid.Cell("Chest", column, row), tool)
		end
		local function fits(kind, column, row)
			return Grid.Fits(state, "Chest", kind, Grid.Cell("Chest", column, row), 0)
		end
		local function no(word, ok, reason)
			refused(ok, reason, word)
		end
		-- A hall without a floor half way up, over rock
		fill(state, "Chest", 2, 12, 5, 14, "1")
		no("rock or a floor", fits("House", 5, 9))
		no("Dig there", can("Floor", 5, 3))
		paint(state, "Chest", { Grid.Cell("Chest", 4, 9), Grid.Cell("Chest", 5, 9) }, "Floor")
		no("rock or a floor", fits("House", 5, 9))
		paint(state, "Chest", { Grid.Cell("Chest", 6, 9), Grid.Cell("Chest", 7, 9) }, "Floor")
		check(fits("House", 5, 9))
		check(Grid.Valid("Chest", state.Land.Chest.Cells))
		check(select(2, can("Floor", 5, 9)) == nil and not can("Floor", 5, 9), "has one")
		no("runs through", fits("House", 5, 8))
		no("rock or a floor", fits("CaveLamp", 9, 8))
		check(fits("CaveLamp", 5, 8), "hangs from the floor")

		local cells = state.Land.Chest.Cells
		check(Grid.IsDug(cells, Grid.Cell("Chest", 5, 9)) and Grid.IsDug(cells, Grid.Cell("Chest", 5, 8)))
		check(not Grid.IsDug(cells, Grid.Cell("Chest", 5, 4)))
		check(Grid.Walkable(state, "Chest", Grid.Cell("Chest", 5, 9)), "people walk on floors")

		local house = add(state, "Chest", "House", 5, 9)
		no("holds up the", can("Clear", 5, 9))
		no("way", can("Floor", 5, 10))
		no("way", can("Fill", 5, 9))
		check(can("Clear", 7, 9))
		table.remove(state.Buildings)
		add(state, "Chest", "CaveLamp", 5, 8)
		no("holds up the", can("Clear", 5, 9))
		check(can("Clear", 4, 9) and can("Fill", 4, 9))
		table.remove(state.Buildings)
		check(can("Clear", 5, 9))
		expect(Grid.Leaves("Clear", "Chest")).toBe("1")
		expect(Grid.Leaves("Clear", "Back")).toBe(".")

		-- With a floor put in, the rock below a house can go; then the floor must stay
		house = add(state, "Chest", "House", 9, 5)
		no("holds up the", can("Dig", 9, 4))
		for column = 8, 10 do
			check(can("Floor", column, 5))
			put(state, "Chest", column, 5, "2")
		end
		check(can("Clear", 9, 5), "it stands on rock without it")
		check(can("Dig", 9, 4))
		put(state, "Chest", 9, 4, "1")
		no("holds up the", can("Clear", 9, 5))
		check(can("Clear", 8, 5) and house)

		no("heart", can("Floor", 20, 32))
		no("way", can("Floor", 1, 36))
		check(not can("Road", 9, 6) and not can("Unmark", 9, 6))
		check(not Grid.CanPaint(state, "Back", 1, "Floor"))
	end)

	test("rock never comes back where it would wall something in", function()
		local state = fresh()
		local function can(column, row)
			return Grid.CanPaint(state, "Chest", Grid.Cell("Chest", column, row), "Fill")
		end
		local function no(word, ok, reason)
			refused(ok, reason, word)
		end
		-- A tunnel down from the first cave to a room with a house in it
		fill(state, "Chest", 22, 22, 12, 26, "1")
		fill(state, "Chest", 20, 24, 9, 11, "1")
		check(Grid.Fits(state, "Chest", "House", Grid.Cell("Chest", 22, 9), 0), "the house fits")
		local house = add(state, "Chest", "House", 22, 9)
		check(Grid.Reach(state)[house.Id], "and people get to it")
		no("People live behind there", can(22, 20))
		no("People live behind there", can(22, 12))
		no("People live behind there", can(22, 26))
		check(can(20, 9), "a corner of the room beside the house is nobody's way")
		check(Grid.Reach(state)[house.Id], "asking changes nothing")
		-- Another building: the words name it
		house.Kind = "MushroomCellar"
		no("only way to the Mushroom Cellar", can(22, 20))
		-- Nothing behind but open cave: people may stand there
		table.remove(state.Buildings)
		no("only way in there", can(22, 20))
		-- The end of a tunnel is the way to nothing
		fill(state, "Chest", 23, 27, 20, 20, "1")
		check(can(27, 20), "a dead end can be filled")
		no("only way in there", can(25, 20))
		fill(state, "Chest", 23, 27, 20, 20, "0")
		-- A second tunnel: now either may go, but not both
		fill(state, "Chest", 18, 18, 10, 26, "1")
		put(state, "Chest", 19, 10, "1")
		house = add(state, "Chest", "House", 22, 9)
		check(can(22, 20), "with two ways one may be filled")
		put(state, "Chest", 22, 20, "0")
		check(Grid.Reach(state)[house.Id], "people take the other one")
		no("People live behind there", can(18, 20))
		no("People live behind there", can(19, 10))
		check(can(22, 21), "what is left of the first one is a dead end")
		-- What nobody can get to anyway may go
		fill(state, "Chest", 3, 5, 3, 3, "1")
		check(can(4, 3), "a hollow that nothing leads to")
		-- The first tunnel is the way to the shoulder
		state = fresh()
		check(can(5, 36), "half of a wide tunnel")
		put(state, "Chest", 5, 36, "0")
		no("only way in there", can(5, 37))
	end)

	test("rock may be marked before anything reaches it", function()
		local state = fresh()
		local function mark(column, row)
			return Grid.CanMark(state, "Chest", Grid.Cell("Chest", column, row))
		end
		check(mark(3, 5) and not Grid.CanPaint(state, "Chest", Grid.Cell("Chest", 3, 5), "Dig"))
		fill(state, "Chest", 2, 6, 5, 8, "1")
		expect({ mark(3, 5) }).toEqual({ false })
		add(state, "Chest", "House", 4, 5)
		add(state, "Chest", "CaveLamp", 6, 8)
		refused(mark(4, 4), select(2, mark(4, 4)), "holds up")
		refused(mark(6, 9), select(2, mark(6, 9)), "holds up")
		check(mark(2, 4) and mark(6, 4))
		check(not Grid.CanMark(state, "Back", 5) and not Grid.CanMark(state, "Elbow", 5))
		state.Open.LeftArm = false
		refused(false, select(2, Grid.CanMark(state, "LeftArm", 5)), "opens when")
	end)

	test("painting decks", function()
		local state = fresh()
		local id = "LeftShoulder"
		local cell = Grid.Cell(id, 14, 5) -- in the valley between the two front hills
		for _, tool in { "Road", "Water", "Wall", "Clear" } do
			if tool == "Clear" then
				check(Grid.CanPaint(state, id, cell, tool))
			end
			paint(state, id, { cell }, tool)
			local ok, reason = Grid.CanPaint(state, id, cell, tool)
			check(not ok and reason == nil, tool)
			if tool == "Road" then
				check(string.sub(state.Land[id].Cells, cell, cell) == "r")
			end
		end
		check(not Grid.CanPaint(state, id, cell, "Dig") and not Grid.CanPaint(state, id, cell, "Fill"))
		add(state, id, "House", 5, 5)
		local ok, reason = Grid.CanPaint(state, id, Grid.Cell(id, 6, 6), "Road")
		refused(ok, reason, "House")
		check(Grid.CanPaint(state, id, Grid.Cell(id, 7, 6), "Road"))
		check(not Grid.CanPaint(state, "Crown", 1, "Road"), "no ground")
	end)

	test("water stays in the valleys, everything else may be painted on a hill", function()
		local LandStyle = h.load("Config/LandStyle")
		check(GridConfig.HillFoot < LandStyle.WaterTop, "a hill's foot would show in the water")
		for id in GridConfig.Hills do
			local state = fresh()
			local hilly, level = 0, 0
			for cell = 1, Grid.Count(id) do
				local column, row = Grid.At(id, cell)
				if string.sub(Grid.Start(id), cell, cell) == "x" or Grid.IsWay(id, cell) then
					continue
				end
				local ok, reason = Grid.CanPaint(state, id, cell, "Water")
				if Grid.OnHill(id, cell) then
					hilly += 1
					refused(ok, reason, "Water stays in the valleys.")
					check(Grid.CanPaint(state, id, cell, "Wall"), `{id} {column}, {row}: a wall`)
					if string.sub(Grid.Start(id), cell, cell) ~= "r" then
						check(Grid.CanPaint(state, id, cell, "Road"), `{id} {column}, {row}: a road`)
					end
				else
					level += 1
					check(ok, `{id} {column}, {row}: {reason}`)
					-- Level ground all round the water, so that it lies as flat as the rest
					for x = -0.5, 0.5, 0.5 do
						for z = -0.5, 0.5, 0.5 do
							check(Grid.Rise(id, column + x, row + z) == 0, `{id} {column}, {row} rises`)
						end
					end
				end
				if Grid.Rise(id, column, row) > 0 then
					check(Grid.OnHill(id, cell), `{id} {column}, {row}`)
				end
			end
			check(hilly > 0 and level > hilly * 0.6, `{id}: {hilly} cells on hills, {level} level`)
			-- Water that was there before the rule stays, and can be taken away
			local cell = Grid.Cell(id, GridConfig.Hills[id][1].Column // 1, GridConfig.Hills[id][1].Row // 1)
			check(Grid.OnHill(id, cell), id)
			state.Land[id].Cells = Grid.Set(state.Land[id].Cells, cell, "w")
			check(Grid.Valid(id, state.Land[id].Cells) and Grid.CanPaint(state, id, cell, "Clear"), id)
			check(Grid.CanPaint(state, id, cell, "Road"), id)
		end
		check(not Grid.OnHill("Chest", 5) and not Grid.OnHill("Crown", 0) and not Grid.OnHill("Crown", 1e6))
	end)

	test("the Keep stands level on the Crown's summit, walls round it, and a closed moat below them", function()
		local id = "Crown"
		local state = fresh()
		local mountain = GridConfig.Mountains[id]
		local summit = #mountain.Tiers
		local top = mountain.Tiers[summit]
		local keep = Grid.Cell(id, math.ceil(mountain.Column + top.X - 0.5), math.ceil(mountain.Row + top.Z))
		check(Grid.Fits(state, id, "Keep", keep, 0))
		local stands = {}
		for _, cell in Grid.Footprint(id, "Keep", keep, 0) do
			stands[cell] = true
			expect(Grid.Tier(id, cell)).toBe(summit)
		end
		expect(Grid.Foot(id, "Keep", keep, 0), "no base under the Keep").toBe(0)
		local function around(cell, corners)
			local column, row = Grid.At(id, cell)
			local list = {}
			for z = -1, 1 do
				for x = -1, 1 do
					if
						(x ~= 0 or z ~= 0)
						and (corners or x == 0 or z == 0)
						and Grid.Within(id, column + x, row + z)
					then
						table.insert(list, Grid.Cell(id, column + x, row + z))
					end
				end
			end
			return list
		end
		-- The wall is the inner edge of the level ring, the moat its outer one, corners included (LotFinder.Ring)
		local ring = 4
		expect(mountain.Tiers[ring].Level).toBe(true)
		local walls, moat = 0, 0
		for cell = 1, Grid.Count(id) do
			local tier = Grid.Tier(id, cell)
			local edge, foot = false, false
			for _, other in around(cell, true) do
				edge = edge or tier == ring and Grid.Tier(id, other) > ring
				foot = foot or tier == ring and Grid.Tier(id, other) < ring
			end
			local column, row = Grid.At(id, cell)
			if edge then
				walls += 1
				check(not stands[cell], `the Keep reaches the edge at {column}, {row}`)
				-- A lawn between the Keep's sides and the wall; the wall's bends may touch its corners
				for _, other in around(cell, false) do
					check(not stands[other], `no lawn between Keep and wall at {column}, {row}`)
				end
				check(Grid.CanPaint(state, id, cell, "Wall"), `a wall at {column}, {row}`)
				state.Land[id].Cells = Grid.Set(state.Land[id].Cells, cell, "#")
			elseif foot then
				moat += 1
				local ok, reason = Grid.CanPaint(state, id, cell, "Water")
				check(ok, `no water at {column}, {row}: {reason}`)
				state.Land[id].Cells = Grid.Set(state.Land[id].Cells, cell, "w")
			end
		end
		check(walls >= 24 and moat >= walls, `{walls} cells of wall, {moat} of moat`)
		check(Grid.Valid(id, state.Land[id].Cells))
		-- Closed: from the Keep nobody comes down the mountain without crossing the water, and inside the wall
		-- nobody comes to the water
		for _, stop in { "w", "#" } do
			local seen, queue = { [keep] = true }, { keep }
			while #queue > 0 do
				local cell = table.remove(queue)
				for _, other in around(cell, false) do
					local ground = string.sub(state.Land[id].Cells, other, other)
					if not seen[other] and ground ~= stop and ground ~= "x" then
						seen[other] = true
						table.insert(queue, other)
					end
				end
			end
			for cell in seen do
				local column, row = Grid.At(id, cell)
				if stop == "w" then
					check(Grid.Tier(id, cell) >= ring, `the moat is open: {column}, {row}`)
				else
					check(Grid.Tier(id, cell) >= ring, `the wall is open: {column}, {row}`)
				end
			end
		end
		-- And the Keep still fits with wall and water round it
		check(Grid.Fits(state, id, "Keep", keep, 0))
	end)

	test("a ray from above meets the cell it aims at, on a hill as well", function()
		for id in GridConfig.Hills do
			local config = Grid.Of(id)
			local long = if config.Shelf then config.Shelf.Rows else config.Rows
			local missed, hills = 0, 0
			for cell = 1, Grid.Count(id) do
				local column, row = Grid.At(id, cell)
				local place = Grid.Place(id, cell)
				hills += if Grid.Rise(id, column, row) > 0.02 then 1 else 0
				-- From where the camera looks: at the terraces of the back from behind, at the others from the front
				for _, back in { if id == "Back" then 5 else -4 } do
					if string.sub(Grid.Start(id), cell, cell) == "x" then
						continue -- no ground
					end
					local from = { X = place.X + 0.3, Y = place.Y + 5, Z = place.Z + back }
					local along = { X = place.X - from.X, Y = place.Y - from.Y, Z = place.Z - from.Z }
					local far = Grid.Meets(id, from, along, (row - 1) // long)
					local at = { X = from.X + along.X * far, Y = place.Y, Z = from.Z + along.Z * far }
					-- Behind the brow of a steep hill the ground of the same cell is met a little sooner, or later where the
					-- ray just clears it
					if math.abs(far - 1) > 0.005 or Grid.CellAt(id, at) ~= cell then
						missed += 1
					end
				end
			end
			check(hills > 20, `{id}: {hills} cells high on a hill`)
			expect(missed, id).toBe(0)
		end
		-- Level ground, and a ray that points away from it
		local rim = Grid.Of("LeftShoulder").Center
		local far = Grid.Meets("LeftShoulder", { X = rim.X, Y = rim.Y + 2, Z = rim.Z - 3 }, { X = 0, Y = -1, Z = 0 }, 0)
		expect(far).toBeNear(2 - Grid.Rise("LeftShoulder", 15.5, 1), 1e-9)
		check(Grid.Meets("LeftShoulder", { X = -1.44, Y = 0, Z = 0 }, { X = 0, Y = -1, Z = 0 }, 0) <= 0)
	end)

	test("a ray meets the slope of a mountain where it first comes through it, from above and from low down", function()
		for id in GridConfig.Mountains do
			local config = Grid.Of(id)
			local seen, hidden, looks, steep = 0, 0, 0, 0
			local seconds = 0
			for cell = 1, Grid.Count(id) do
				if string.sub(Grid.Start(id), cell, cell) == "x" then
					continue
				end
				local place = Grid.Place(id, cell)
				-- Straight from above, in the middle of the cell and beside it
				for _, off in { 0, 0.011 } do
					local x, z = place.X + off, place.Z - off / 2
					local ground = Grid.Ground(id, x, z)
					local down = Grid.Meets(id, { X = x, Y = ground + 3, Z = z }, { X = 0, Y = -1, Z = 0 }, 0)
					expect(down).toBeNear(3, 2e-6)
				end
				-- From where a camera looks, in front, to the sides and behind; the last three are as low as 7 degrees
				for index, eye in
					{
						{ 0.31, 5.03, -4.07 },
						{ -2.53, 3.07, -2.31 },
						{ 3.01, 2.43, 0.47 },
						{ 0.23, 2.09, 2.97 },
						{ 0, 0.9, -3 },
						{ 2.9, 0.5, -1.2 },
						{ -4, 0.5, 0 },
					}
				do
					-- His back is looked at from behind
					local ahead = if config.Faces == "Back" then -eye[3] else eye[3]
					local from = { X = place.X + eye[1], Y = place.Y + eye[2], Z = place.Z + ahead }
					local along = { X = -eye[1], Y = -eye[2], Z = -ahead }
					local clock = os.clock()
					local met = Grid.Meets(id, from, along, 0)
					seconds += os.clock() - clock
					looks += 1
					local function over(far)
						return from.Y + along.Y * far - Grid.Ground(id, from.X + along.X * far, from.Z + along.Z * far)
					end
					check(met <= 1 + 1e-9, `{id} {cell}: the ray goes through the ground to {met}`)
					check(math.abs(over(met)) < 2e-6, `{id} {cell}: met {over(met)} off the ground`)
					-- And nowhere before
					for step = 1, 200 do
						local far = met * (1 - (step / 200) ^ 2) - 1e-7
						if far > 0 and over(far) < 0 then
							check(false, `{id} {cell}: ground at {far}, met at {met}`)
						end
					end
					local at = { X = from.X + along.X * met, Y = from.Y + along.Y * met, Z = from.Z + along.Z * met }
					if met > 1 - 1e-5 then
						seen += 1
						expect(Grid.CellAt(id, at), `{id} {cell}`).toBe(cell)
					else
						-- Only higher ground hides a cell
						hidden += 1
						steep += if index == 1 then 1 else 0
						local _, row = Grid.At(id, cell)
						check(index > 1 or row > GridConfig.Mountains[id].Row, `{id} {cell}: hidden on the near side`)
						check(at.Y > place.Y, `{id} {cell}: hidden by lower ground`)
					end
				end
			end
			-- From 51 degrees above nothing hides a shoulder's cells. The crown's slope behind its level ring is steeper
			-- than that, so a few cells there can only be tapped from another side
			check(steep <= (if id == "Crown" then 18 else 0), `{id}: {steep} cells are hidden from high above`)
			check((hidden > 30 or config.Pack) and seen > hidden * 2, `{id}: {seen} seen, {hidden} hidden`)
			print(
				string.format(
					"    %s: %d rays, %d meet higher ground first (%d from above), %.1f us each",
					id,
					looks,
					hidden,
					steep,
					seconds / looks * 1e6
				)
			)
			-- Beside the deck the ground goes on as high as its rim, so that a stroke may leave it
			local half = config.Columns * GridConfig.Cell / 2
			local out = { X = config.Center.X - half - 0.5, Y = config.Center.Y + 1, Z = config.Center.Z }
			local far = Grid.Meets(id, out, { X = 0, Y = -1, Z = 0 }, 0)
			expect(far).toBeNear(1 - Grid.Rise(id, 1, (config.Rows + 1) / 2), 1e-9)
			-- Nothing under the ground is met. A shelf is a thin one: there its middle isn't under it by as much
			check(
				config.Pack
					or Grid.Meets(
							id,
							{ X = config.Center.X, Y = config.Center.Y + 0.1, Z = config.Center.Z },
							{ X = 1, Y = -1, Z = 0 },
							0
						)
						<= 0
			)
		end
	end)

	test("valleys two cells wide lead across every deck and to its rim", function()
		for id in GridConfig.Hills do
			local config = Grid.Of(id)
			local columns = config.Columns
			local long = if config.Shelf then config.Shelf.Rows else config.Rows
			local function ground(column, row)
				return Grid.Within(id, column, row)
					and string.sub(Grid.Start(id), Grid.Cell(id, column, row), Grid.Cell(id, column, row)) ~= "x"
			end
			local function level(column, row)
				return ground(column, row) and not Grid.OnHill(id, Grid.Cell(id, column, row))
			end
			for first = 1, config.Rows, long do
				local last = math.min(config.Rows, first + long - 1)
				-- A river of two by two cells: where its front left cell can be
				local function wide(column, row)
					return row >= first
						and row < last
						and level(column, row)
						and level(column + 1, row)
						and level(column, row + 1)
						and level(column + 1, row + 1)
				end
				-- From the front of the terrace over level ground only
				local seen, queue = {}, {}
				local function visit(column, row)
					local key = row * 100 + column
					if not seen[key] and wide(column, row) then
						seen[key] = true
						table.insert(queue, { column, row })
					end
				end
				local front = config.Rows
				for row = first, last do
					for column = 1, columns do
						if level(column, row) then
							front = math.min(front, row)
						end
					end
				end
				for column = 1, columns do
					visit(column, front)
				end
				local rear, sides = false, { false, false }
				local at = 1
				while queue[at] do
					local column, row = queue[at][1], queue[at][2]
					at += 1
					rear = rear or row == last - 1
					-- The rim at the side; on a round deck that is about half way back, before its first and last column
					if not config.Round or math.abs(row - (first + last) / 2) < long / 4 then
						sides[1] = sides[1] or not ground(column - 1, row)
						sides[2] = sides[2] or not ground(column + 2, row)
					end
					visit(column + 1, row)
					visit(column - 1, row)
					visit(column, row + 1)
					visit(column, row - 1)
				end
				check(rear, `{id} from row {first}: no valley from the front to the back`)
				check(sides[1] and sides[2], `{id} from row {first}: no valley from side to side`)
				-- And no level ground is shut in between hills: from every level cell a brook one cell wide finds the rim
				local open, brook = {}, {}
				local function reach(column, row)
					local key = row * 100 + column
					if row >= first and row <= last and not open[key] and level(column, row) then
						open[key] = true
						table.insert(brook, { column, row })
					end
				end
				for row = first, last do
					for column = 1, columns do
						if not ground(column - 1, row) or not ground(column + 1, row) or row == last then
							reach(column, row)
						end
					end
				end
				at = 1
				while brook[at] do
					local column, row = brook[at][1], brook[at][2]
					at += 1
					reach(column + 1, row)
					reach(column - 1, row)
					reach(column, row + 1)
					reach(column, row - 1)
				end
				local shut = 0
				for row = first, last do
					for column = 1, columns do
						if level(column, row) and not open[row * 100 + column] then
							shut += 1
						end
					end
				end
				check(shut == 0, `{id} from row {first}: {shut} level cells shut in by hills`)
			end
		end
	end)

	test("what fits in a cave", function()
		local state = fresh()
		local function fits(kind, column, row)
			return Grid.Fits(state, "Chest", kind, Grid.Cell("Chest", column, row), 0)
		end
		local function no(kind, column, row, word)
			local ok, reason = fits(kind, column, row)
			refused(ok, reason, word)
		end
		no("House", 3, 5, "bigger")
		fill(state, "Chest", 1, 8, 5, 8, "1")
		check(fits("House", 2, 5))
		no("House", 1, 5, "bigger")
		no("House", 4, 6, "rock or a floor")
		no("CaveLamp", 4, 7, "hang")
		check(fits("CaveLamp", 4, 8) and fits("Swing", 4, 8))
		no("TreeNursery", 4, 5, "sky")
		no("Bunk", 20, 30, "heart")
		no("Fern", 1, 36, "way")
		add(state, "Chest", "House", 2, 5)
		no("House", 4, 5, "already")
		check(fits("House", 5, 5))
		check(not fits("Rocket", 5, 5) and not Grid.Fits(state, "Chest", "House", 4000, 0))
	end)

	test("what fits on a deck, turned or not", function()
		local state = fresh()
		local id = "LeftShoulder"
		local function fits(kind, column, row, turn, grid)
			return Grid.Fits(state, grid or id, kind, Grid.Cell(grid or id, column, row), turn or 0)
		end
		local function no(word, ...)
			local ok, reason = fits(...)
			refused(ok, reason, word)
		end
		check(fits("House", 2, 2) and fits("Storehouse", 3, 2) and fits("Storehouse", 2, 3, 1))
		no("no ground", "Storehouse", 2, 2, 0)
		no("no ground", "House", 30, 34)
		no("rock", "OreMine", 5, 5)
		no("way", "House", 4, 18)
		fill(state, id, 1, 13, 6, 6, "r")
		no("road", "House", 5, 6)
		check(fits("House", 5, 4) and fits("House", 5, 8))
		no("water", "FishingDock", 5, 4)
		put(state, id, 3, 4, "w")
		check(fits("FishingDock", 5, 4))
		no("wet", "House", 4, 4)
		-- A gate stands in a wall over a road
		fill(state, id, 8, 8, 1, 13, "#")
		no("road", "Gatehouse", 8, 3, 1)
		put(state, id, 8, 6, "r")
		check(fits("Gatehouse", 8, 6, 1))
		no("ground or wall", "Gatehouse", 8, 6, 0)
		check(fits("Watchtower", 8, 2))
		no("wall", "House", 8, 2)
		add(state, id, "House", 5, 4)
		no("already", "House", 5, 2)
		-- Uneven rims and missing corners
		check(fits("House", 9, 2, 0, "Back") and fits("House", 2, 4, 0, "Back"))
		no("no ground", "House", 8, 2, 0, "Back")
		no("no ground", "House", 5, 12, 0, "Back")
		no("no ground", "House", 2, 2, 0, "Crown")
		check(fits("Keep", 17, 14, 0, "Crown"))
	end)

	test("owner, footprint and what lies beside agree", function()
		local random = dice(3)
		for _, id in Grid.Ids do
			for kind, config in CityConfig do
				local plot, turn = random(Grid.Count(id)), random(4) - 1
				local building = { Kind = kind, Grid = id, Plot = plot, Turn = turn }
				local cells = Grid.Footprint(id, kind, plot, turn)
				local owner = Grid.Owner(id, { building })
				local count = 0
				for _ in owner do
					count += 1
				end
				expect(count).toBe(#cells)
				check(#cells <= config.Fit.W * (if Grid.Of(id).Kind == "Deck" then config.Fit.D else config.Fit.H))
				for cell = 1, Grid.Count(id) do
					check((Grid.BuildingAt(id, { building }, cell) == building) == (owner[cell] ~= nil), kind)
				end
			end
		end
	end)

	test("doors look where Facing says", function()
		for turn = 0, 3 do
			local facing = Grid.Facing("LeftShoulder", turn)
			local plot = Grid.Cell("LeftShoulder", 7, 7)
			local front = Grid.Front("LeftShoulder", "Storehouse", plot, turn)
			expect(#front).toBe(5)
			local middle = Grid.Place("LeftShoulder", front[3])
			local at = Grid.Place("LeftShoulder", plot)
			expect(middle.X - at.X).toBeNear(facing.X * 2 * GridConfig.Cell, 1e-9)
			expect(middle.Z - at.Z).toBeNear(facing.Z * 2 * GridConfig.Cell, 1e-9)
		end
		expect(Grid.Facing("Skull", 2).Z).toBe(1)
		expect(Grid.Facing("Chest", 1).Z).toBe(-1)
		local state = fresh()
		fill(state, "LeftShoulder", 10, 10, 1, 17, "r")
		expect(Grid.BestTurn(state, "LeftShoulder", "House", Grid.Cell("LeftShoulder", 8, 5), 0)).toBe(3)
		expect(Grid.BestTurn(state, "LeftShoulder", "House", Grid.Cell("LeftShoulder", 12, 5), 0)).toBe(1)
		expect(Grid.BestTurn(state, "LeftShoulder", "House", Grid.Cell("LeftShoulder", 4, 5), 2)).toBe(2)
	end)

	-- Roads ----------------------------------------------------------------------------------------------------

	-- With nothing but the first cave
	local function closed()
		local state = fresh()
		fill(state, "Chest", 2, 13, 36, 37, "0")
		return state
	end

	-- The way out of the start cave to the left shoulder
	local function joined()
		local state = fresh()
		fill(state, "Chest", 2, 16, 36, 36, "1")
		return state
	end

	test("no town loses a road: where its door was asked for before still counts", function()
		for _, id in { "LeftShoulder", "Chest" } do
			local plot = Grid.Cell(id, 14, 14)
			for kind in CityConfig do
				for turn = 0, 3 do
					local doors = Grid.Doors(id, kind, plot, turn)
					local before = if Grid.Of(id).Kind == "Cave" or kind == "Gatehouse"
						then Grid.Footprint(id, kind, plot, turn)
						else Grid.Front(id, kind, plot, turn)
					for _, cell in before do
						check(table.find(doors, cell), `{kind} in {id}, turn {turn}`)
					end
				end
			end
		end
	end)

	test("a road that touches any square of a building gives it access, at its corners too", function()
		for _, kind in { "House", "Bakery", "Storehouse", "Lantern" } do
			for turn = 0, 3 do
				local state = joined()
				local plot = Grid.Cell("LeftShoulder", 14, 12)
				local around = Grid.Doors("LeftShoulder", kind, plot, turn)
				local fit = CityConfig[kind].Fit
				expect(#around, kind).toBe(2 * (fit.W + fit.D) + 4)
				local seen, own = {}, {}
				for _, cell in Grid.Footprint("LeftShoulder", kind, plot, turn) do
					own[cell] = true
				end
				local home = add(state, "LeftShoulder", kind, 14, 12, turn)
				local bare = state.Land.LeftShoulder.Cells
				for _, cell in around do
					check(not seen[cell] and not own[cell], "each cell once, none under it")
					seen[cell] = true
					state.Land.LeftShoulder.Cells = Grid.Set(bare, cell, "r")
					local touching, linked = Grid.Access(state, "LeftShoulder", kind, plot, turn)
					expect(touching).toEqual({ cell })
					check(not linked and Grid.Reach(state)[home.Id] == nil, "a road from nowhere leads nowhere")
				end
				state.Land.LeftShoulder.Cells = bare
				expect((Grid.Access(state, "LeftShoulder", kind, plot, turn))).toEqual({})
				-- A road that only passes its corner
				local column, row = Grid.At("LeftShoulder", around[#around])
				fill(state, "LeftShoulder", column, 25, row, row, "r")
				fill(state, "LeftShoulder", 25, 25, math.min(row, 18), math.max(row, 18), "r")
				local touching, linked = Grid.Access(state, "LeftShoulder", kind, plot, turn)
				expect(#touching, "one corner").toBe(1)
				check(linked and Grid.Reach(state)[home.Id], `{kind}, turn {turn}: joined at a corner`)
			end
		end
	end)

	test("reach: roads, doors, storehouses, broken and unfinished ones", function()
		local state = closed()
		fill(state, "LeftShoulder", 6, 25, 18, 18, "r")
		local home = add(state, "LeftShoulder", "House", 8, 16, 2)
		expect(Grid.Reach(state)[home.Id]).toBeNil()
		expect(Grid.Reached(state).LeftShoulder).toBeNil()
		fill(state, "Chest", 2, 16, 36, 36, "1")
		expect(Grid.Reached(state).LeftShoulder).toBe(true)
		-- (17,36) heart → (1,36): 16 steps, 1 over the way, 25 → 10, the corner of the house: 15
		expect(Grid.Reach(state)[home.Id]).toBe(32)
		check(Grid.Reach(state) == Grid.Reach(state), "kept")
		for turn = 0, 3 do
			home.Turn = turn
			expect(Grid.Reach(state)[home.Id], "whichever way its door faces").toBe(32)
		end
		home.Turn = 2
		local store = add(state, "LeftShoulder", "Storehouse", 16, 16, 2)
		expect(Grid.Reach(state)[home.Id]).toBe(3)
		expect(Grid.Reach(state)[store.Id]).toBe(0)
		store.Progress = 0.5
		expect(Grid.Reach(state)[home.Id]).toBe(32)
		store.Progress, store.Health = 1, 0.1
		expect(Grid.Reach(state)[home.Id]).toBe(32)
		store.Health = 1
		expect(Grid.Reach(state)[home.Id]).toBe(3)
		put(state, "Chest", 4, 36, "0")
		expect(Grid.Reach(state)[home.Id], "a storehouse of its own is no town").toBeNil()
		put(state, "Chest", 4, 36, "1")
		state.Open.LeftShoulder = false
		expect(Grid.Reach(state)[home.Id]).toBeNil()
		state.Open.LeftShoulder = true
		table.remove(state.Buildings, 2)
		expect(Grid.Reach(state)[home.Id]).toBe(32)
		expect(Grid.Reach(state)[store.Id]).toBeNil()
		local near = Grid.Near(state, home.Id, 5)
		expect(near).toEqual({ [home.Id] = 0 })
		local market = add(state, "LeftShoulder", "Market", 15, 20, 0)
		expect(Grid.Near(state, home.Id, 5)[market.Id]).toBe(2)
		expect(Grid.Near(state, home.Id, 1)[market.Id]).toBeNil()
	end)

	-- Counted anew with plain tables, for comparison
	local function slowReach(state)
		local function key(id, column, row)
			return `{id} {column} {row}`
		end
		local function walks(id, column, row)
			local cell = Grid.Within(id, column, row) and Grid.Cell(id, column, row)
			local letter = cell and state.Open[id] and string.sub(state.Land[id].Cells, cell, cell)
			return letter == (if Grid.Of(id).Kind == "Deck" then "r" else "1")
		end
		local function spread(line)
			local steps = {}
			for _, at in line do
				steps[key(at[1], at[2], at[3])] = 0
			end
			local head = 1
			while line[head] do
				local id, column, row = line[head][1], line[head][2], line[head][3]
				head += 1
				local next = {
					{ id, column + 1, row },
					{ id, column - 1, row },
					{ id, column, row + 1 },
					{ id, column, row - 1 },
				}
				for _, way in GridConfig.Ways do
					if way.A == id and way.ColumnA == column and way.RowA == row then
						table.insert(next, { way.B, way.ColumnB, way.RowB })
					elseif way.B == id and way.ColumnB == column and way.RowB == row then
						table.insert(next, { way.A, way.ColumnA, way.RowA })
					end
				end
				for _, at in next do
					if walks(at[1], at[2], at[3]) and steps[key(at[1], at[2], at[3])] == nil then
						steps[key(at[1], at[2], at[3])] = steps[key(id, column, row)] + 1
						table.insert(line, at)
					end
				end
			end
			return steps
		end
		local function doors(building)
			local id, kind = building.Grid, building.Kind
			if Grid.Of(id).Kind == "Cave" then
				return Grid.Footprint(id, kind, building.Plot, building.Turn)
			end
			-- All around it, corners too
			local column, row = Grid.At(id, building.Plot)
			local fit = CityConfig[kind].Fit
			local wide, deep = (fit.W - 1) // 2 + 1, (fit.D - 1) // 2 + 1
			if building.Turn % 2 == 1 then
				wide, deep = deep, wide
			end
			local cells = {}
			for r = row - deep, row + deep do
				for c = column - wide, column + wide do
					if
						Grid.Within(id, c, r)
						and (kind == "Gatehouse" or math.abs(c - column) == wide or math.abs(r - row) == deep)
					then
						table.insert(cells, Grid.Cell(id, c, r))
					end
				end
			end
			return cells
		end
		local function best(steps, building)
			local least = nil
			for _, cell in doors(building) do
				local count = steps[key(building.Grid, Grid.At(building.Grid, cell))]
				least = if count and (least == nil or count < least) then count else least
			end
			return least
		end
		local sources = {}
		for cell = 1, Grid.Count("Chest") do
			if Grid.IsHeart("Chest", cell) then
				table.insert(sources, { "Chest", Grid.At("Chest", cell) })
			end
		end
		local first = spread(table.clone(sources))
		for _, building in state.Buildings do
			if building.Kind == "Storehouse" and best(first, building) then
				for _, cell in doors(building) do
					local column, row = Grid.At(building.Grid, cell)
					if walks(building.Grid, column, row) then
						table.insert(sources, { building.Grid, column, row })
					end
				end
			end
		end
		local steps, reach = spread(sources), {}
		for _, building in state.Buildings do
			reach[building.Id] = best(steps, building)
		end
		return reach
	end

	-- A town grown at random with FindRoom; returns it and how many buildings stand
	local function grown(seed, wanted)
		local random = dice(seed)
		local state = joined()
		local kinds =
			{ "House", "House", "Bakery", "Storehouse", "Market", "Brewery", "Lantern", "House", "Watchtower" }
		-- First the ways, so that every grid can be reached
		fill(state, "Chest", 20, 20, 37, 40, "1")
		fill(state, "Chest", 25, 40, 36, 36, "1")
		fill(state, "Chest", 20, 20, 1, 28, "1")
		fill(state, "Chest", 10, 31, 1, 1, "1")
		fill(state, "LeftShoulder", 4, 25, 18, 18, "r")
		fill(state, "RightShoulder", 6, 27, 18, 18, "r")
		fill(state, "Skull", 12, 12, 1, 20, "1")
		local tries = 0
		while #state.Buildings < wanted and tries < wanted * 4 do
			tries += 1
			local id = Grid.Ids[random(#Grid.Ids)]
			local kind = kinds[random(#kinds)]
			local plot, turn, cells = Grid.FindRoom(state, id, kind)
			if plot then
				paint(state, id, cells, if Grid.Of(id).Kind == "Deck" then "Road" else "Dig")
				local ok, reason = Grid.Fits(state, id, kind, plot, turn)
				check(ok, `{kind} in {id}: {reason}`)
				local column, row = Grid.At(id, plot)
				add(state, id, kind, column, row, turn)
			end
		end
		return state
	end

	test("towns grow by FindRoom, all joined to the heart; Reach agrees with a slow count", function()
		for seed = 1, 6 do
			local state = grown(seed, 60)
			check(#state.Buildings >= 40, `only {#state.Buildings}`)
			local reach, slow = Grid.Reach(state), nil
			for _, building in state.Buildings do
				check(reach[building.Id], `{building.Kind} in {building.Grid} is cut off`)
			end
			-- Without the kinds that may be reached from any side
			local plain = table.clone(state)
			plain.Buildings = {}
			for _, building in state.Buildings do
				if CityConfig[building.Kind].Fit.W > 1 then
					table.insert(plain.Buildings, building)
				end
			end
			local random = dice(seed)
			for _ = 1, 25 do
				reach, slow = Grid.Reach(plain), slowReach(plain)
				for _, building in plain.Buildings do
					expect(reach[building.Id], building.Kind).toBe(slow[building.Id])
				end
				-- Break something, without asking whether that is allowed
				local id = Grid.Ids[random(#Grid.Ids)]
				local cell = random(Grid.Count(id))
				local land = table.clone(plain.Land)
				if Grid.IsHeart(id, cell) then
					continue
				end
				land[id] = {
					Cells = Grid.Set(land[id].Cells, cell, if Grid.Of(id).Kind == "Deck" then "w" else "0"),
					Found = "",
				}
				plain.Land = land
				if random(4) == 1 then
					table.remove(plain.Buildings, random(#plain.Buildings))
				end
			end
		end
	end)

	test("a path walks cell by cell, over ways, as short as Reach says", function()
		local state = grown(2, 50)
		local heart = Grid.Cell("Chest", 20, 32)
		for _, building in state.Buildings do
			local path = Grid.Path(state, "Chest", heart, building.Grid, building.Plot)
			check(path, building.Kind)
			for index, spot in path do
				check(Grid.Walkable(state, spot.Grid, spot.Cell), "off the road")
				if index > 1 then
					local found = false
					for _, near in Grid.Neighbours(state, path[index - 1].Grid, path[index - 1].Cell) do
						found = found or (near.Grid == spot.Grid and near.Cell == spot.Cell)
					end
					check(found, `jumps in {spot.Grid}`)
				end
			end
			local back = Grid.Path(state, building.Grid, building.Plot, "Chest", heart)
			expect(#back).toBe(#path)
		end
		local self = Grid.Path(state, "Chest", heart, "Chest", heart)
		expect(self).toEqual({ { Grid = "Chest", Cell = heart } })
		expect(Grid.Path(closed(), "Chest", heart, "Crown", Grid.Cell("Crown", 17, 17))).toBeNil()
		expect(Grid.Path(state, "Chest", 0, "Chest", heart)).toBeNil()
	end)

	test("every grid is roomy, and every kind fits somewhere", function()
		for _, id in Grid.Ids do
			local config = Grid.Of(id)
			check(config.Columns >= 14 and config.Rows >= (if config.Pack then 10 else 12), id)
		end
		for kind in CityConfig do
			local found = false
			for _, id in Grid.Ids do
				local state = fresh()
				if kind == "FishingDock" then
					fill(state, id, 5, 5, 5, 5, if Grid.Of(id).Kind == "Deck" then "w" else "1")
				end
				if kind == "Gatehouse" then
					found = true -- needs a road first
				end
				found = found or Grid.FindRoom(state, id, kind) ~= nil
			end
			check(found, `no place for {kind}`)
		end
	end)

	test("pictures of kingdoms", function()
		local rows = {}
		for row = 1, 34 do
			rows[row] = string.rep(if row == 18 then "r" else " ", 30)
		end
		rows[7] = "   H   M  ##G##" .. string.rep(" ", 15)
		rows[8] = string.rep(" ", 13) .. "w" .. string.rep(" ", 16)
		local cells, places = Grid.ReadPlaces("LeftShoulder", rows, { H = "House 2", M = "Market 2", G = "Gatehouse" })
		check(Grid.Valid("LeftShoulder", cells))
		expect(#places).toBe(3)
		expect(places[1]).toEqual({ Kind = "House", Plot = Grid.Cell("LeftShoulder", 4, 7), Turn = 2 })
		expect(string.sub(cells, places[3].Plot, places[3].Plot)).toBe("r")
		local cave = {}
		for row = 1, Grid.Of("Chest").Rows do
			cave[row] = string.rep("#", 40)
		end
		cave[30] = "#=" .. string.rep("#", 38)
		cave[40] = "#..H" .. string.rep("#", 36)
		cells, places = Grid.ReadPlaces("Chest", cave, { H = "House" })
		check(Grid.Valid("Chest", cells))
		expect(string.sub(cells, 1, 6)).toBe("011110")
		expect(string.sub(cells, 43, 46)).toBe("1110")
		expect(string.sub(cells, 402, 402)).toBe("2")
		expect(places[1].Plot).toBe(4)
	end)

	test("secrets are in SecretConfig, only in rock, and arms are rich in ore", function()
		local count = {}
		for _, id in Grid.Ids do
			count[id] = 0
			for town = 1, 60 do
				for cell = 1, Grid.Count(id) do
					local secret = Grid.Secret(town * 3779, id, cell)
					check(secret == nil or SecretConfig[secret], secret)
					count[id] += if secret == "Ore" then 1 / 60 / Grid.Count(id) else 0
				end
			end
			check((count[id] == 0) == (Grid.Of(id).Kind == "Deck"), id)
		end
		check(count.LeftArm > count.Chest * 1.5)
	end)

	test("quick enough for a full kingdom", function()
		local state = grown(5, 400)
		local function time(name, most, times, run)
			local begun = os.clock()
			for turn = 1, times do
				run(turn)
			end
			local each = (os.clock() - begun) / times * 1e6
			print(string.format("  %s: %.0f us", name, each))
			check(each < most * 6, `{name}: {each} us`) -- the other tests run beside it
		end
		print(`  {#state.Buildings} buildings`)
		time("Reach, nothing changed", 20, 200, function()
			Grid.Reach(state)
		end)
		local open, cell = true, Grid.Cell("Chest", 3, 36)
		time("Reach after a change", 1500, 50, function()
			open = not open
			state.Land.Chest.Cells = Grid.Set(state.Land.Chest.Cells, cell, if open then "1" else "0")
			Grid.Reach(state)
		end)
		local ids = state.Buildings
		time("Path", 600, 100, function(turn)
			local from, to = ids[turn % #ids + 1], ids[turn * 7 % #ids + 1]
			Grid.Path(state, from.Grid, from.Plot, to.Grid, to.Plot)
		end)
		time("Fits", 60, 400, function(turn)
			Grid.Fits(state, "Chest", "House", turn, 0)
		end)
		time("CanPaint", 60, 400, function(turn)
			Grid.CanPaint(state, "Chest", turn, "Dig")
		end)
		time("FindRoom", 20000, 10, function(turn)
			Grid.FindRoom(state, Grid.Ids[turn], "House")
		end)
	end)
end
