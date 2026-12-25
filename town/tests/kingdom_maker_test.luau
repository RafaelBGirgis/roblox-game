--!nonstrict
-- CAVERNS: both
-- The ground laid out in KingdomPlans, and the kingdoms KingdomMaker builds on it: small rivals up to full golems.
return function(h)
	local Grid = h.load("Grid")
	local KingdomMaker = h.load("Sim/KingdomMaker")
	local KingdomPlans = h.load("Config/KingdomPlans")
	local GridConfig = h.load("Config/GridConfig")
	local KingdomSim = h.load("Sim/KingdomSim")
	local test, check = h.test, h.check

	local function dice(seed)
		local value = seed * 7919 + 13
		return function()
			value = (value * 48271) % 2147483647
			return value / 2147483647
		end
	end

	-- Every building stands as a player could have put it, and is part of the town
	local function sound(state, name)
		local reach = Grid.Reach(state)
		local others = table.clone(state)
		for index, building in state.Buildings do
			others.Buildings = table.clone(state.Buildings)
			table.remove(others.Buildings, index)
			local column, row = Grid.At(building.Grid, building.Plot)
			local where = `{name}: {building.Kind} in {building.Grid} at {column}, {row}`
			local fits, reason = Grid.Fits(others, building.Grid, building.Kind, building.Plot, building.Turn)
			check(fits, `{where}: {reason}`)
			check(reach[building.Id], `{where} is cut off`)
		end
		for _, id in Grid.Ids do
			check(Grid.Valid(id, state.Land[id].Cells), `{name}: {id}`)
			check(#state.Land[id].Found == Grid.Count(id), `{name}: {id}`)
			-- Moats and ponds lie in the valleys, as a player's do
			for cell = 1, Grid.Count(id) do
				if string.sub(state.Land[id].Cells, cell, cell) == "w" and Grid.OnHill(id, cell) then
					local column, row = Grid.At(id, cell)
					check(false, `{name}: water on a hill of {id} at {column}, {row}`)
				end
			end
		end
	end

	test("every lot lies inside its grid, and none on another", function()
		for id, plan in KingdomPlans.Grids do
			local config, taken = Grid.Of(id), {}
			for stage, part in plan do
				for _, lot in part.Lots do
					local wide, deep = (lot.W - 1) // 2, (lot.D - 1) // 2
					if lot.Turn % 2 == 1 then
						wide, deep = deep, wide
					end
					local bottom, top = lot.Row - deep, lot.Row + deep
					if config.Kind == "Cave" then
						bottom, top = lot.Row, lot.Row + lot.D - 1
					end
					for column = lot.Column - wide, lot.Column + wide do
						for row = bottom, top do
							local where = `{id} {stage}: {lot.Column}, {lot.Row}`
							check(Grid.Within(id, column, row), where)
							local cell = Grid.Cell(id, column, row)
							check(not taken[cell], `{where} on another`)
							taken[cell] = true
						end
					end
				end
			end
		end
	end)

	test("the towns on the mountains follow the slope, round a castle with a level, closed moat", function()
		for id in GridConfig.Mountains do
			local lots, across = 0, 0
			for _, stage in KingdomPlans.Grids[id] do
				for _, lot in stage.Lots do
					if lot.W >= 3 and lot.D >= 3 then
						local wide, deep = (lot.W - 1) // 2, (lot.D - 1) // 2
						if lot.Turn % 2 == 1 then
							wide, deep = deep, wide
						end
						local low, high = math.huge, 0
						for column = lot.Column - wide, lot.Column + wide do
							for row = lot.Row - deep, lot.Row + deep do
								local tier = Grid.Tier(id, Grid.Cell(id, column, row))
								low, high = math.min(low, tier), math.max(high, tier)
							end
						end
						lots, across = lots + 1, across + high - low
						check(high - low <= 2, `{id}: a lot across {high - low} steps at {lot.Column}, {lot.Row}`)
					end
				end
			end
			check(lots >= 34 and across / lots < 1.45, `{id}: {lots} lots, across {across / lots} steps each`)
		end
		local state = KingdomMaker.OldMoss(-1, "Old Moss", 4)
		local castle = KingdomSim.CastleOf(state)
		check(castle.Walls == 1 and castle.Moat == 1, `walls {castle.Walls}, moat {castle.Moat}`)
		for cell = 1, Grid.Count("Crown") do
			local ground = string.sub(state.Land.Crown.Cells, cell, cell)
			if ground == "w" or ground == "#" then
				local column, row = Grid.At("Crown", cell)
				check(Grid.Tier("Crown", cell) == 4, `{ground} at {column}, {row} is not on the wide tier`)
			end
		end
		for _, id in { "LeftShoulder", "RightShoulder" } do
			local tiers = {}
			for cell = 1, Grid.Count(id) do
				if string.sub(state.Land[id].Cells, cell, cell) == "w" then
					tiers[Grid.Tier(id, cell)] = true
				end
			end
			check(tiers[0] and tiers[1] and tiers[2], `the brook of the {id} falls down to the flat ground`)
		end
	end)

	test("rivals of every size up to a full golem", function()
		for _, size in { 5, 20, 60, 120, 200, 300 } do
			local state = KingdomMaker.Rival(-7, "Rival", size, dice(size))
			sound(state, `size {size}`)
			check(#state.Buildings >= size, `{size}: only {#state.Buildings}`)
		end
	end)

	test("Old Moss fills his land", function()
		local state = KingdomMaker.OldMoss(-1, "Old Moss", 4)
		sound(state, "Old Moss")
		local people, on = 0, {}
		for _, count in state.People do
			people += count
		end
		for _, building in state.Buildings do
			on[building.Grid] = (on[building.Grid] or 0) + 1
		end
		check(#state.Buildings >= 350 and #state.Buildings <= 420, `{#state.Buildings} buildings`)
		check(people > 1000, `{people} people`)
		for _, id in Grid.Ids do
			check((on[id] or 0) >= 6, `{on[id]} in {id}`)
		end
		print(`    {#state.Buildings} buildings, {people} people`)
	end)
end
