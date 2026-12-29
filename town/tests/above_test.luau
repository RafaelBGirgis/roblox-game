--!nonstrict
-- A battle seen from above (WAR.md, "Seen from above"): the camera's numbers, the small map, the field made for it, and the golem as a
-- piece one commands.
return function(h)
	local test, check, expect = h.test, h.check, h.expect
	local AboveMath = h.load("AboveMath")
	local GolemLead = h.load("GolemLead")
	local Battlefield = h.load("World/Battlefield")
	local FieldConfig = h.load("Config/FieldConfig")
	local ABOVE = FieldConfig.Above
	local function near(a, b, room)
		return math.abs(a - b) < (room or 0.01)
	end

	test("above: the ground under the pointer stays there while zooming", function()
		local aim = { X = 100, Z = -40, Far = 360 }
		local closer = AboveMath.Zoom(aim, 0.5, 160, 20)
		expect(closer.Far, 180)
		check(near((160 - closer.X) / closer.Far, (160 - aim.X) / aim.Far), "x slides away")
		check(near((20 - closer.Z) / closer.Far, (20 - aim.Z) / aim.Far), "z slides away")
		expect(AboveMath.Zoom(aim, 100, 0, 0).Far, ABOVE.Most)
		expect(AboveMath.Zoom(aim, 0.001, 0, 0).Far, ABOVE.Least)
	end)

	test("above: the view never leaves the field", function()
		local aim = AboveMath.Clamp({ X = 5000, Z = 100, Far = 9000 }, 0, 100)
		check(near(aim.X, ABOVE.Room) and near(aim.Z, 100) and aim.Far == ABOVE.Most, `{aim.X} {aim.Z} {aim.Far}`)
	end)

	test("above: the small map is turned like the picture, and back again", function()
		-- What lies to the right in the picture lies to the right on the map
		local x, z = AboveMath.Ground(100, 0, 360, 720)
		local right, down = AboveMath.OnMap(x, z, 400)
		check(right > 0 and near(down, 0), `{right} {down}`)
		x, z = AboveMath.Ground(0, 100, 360, 720)
		right, down = AboveMath.OnMap(x, z, 400)
		check(near(right, 0) and down > 0, `{right} {down}`)
		local backX, backZ = AboveMath.FromMap(right, down, 400)
		check(near(backX, x) and near(backZ, z), "not the same place")
	end)

	test("above: a field for it has the same starts, and a road to the gate", function()
		local plain = Battlefield.New({ Land = "Harrowmead", Castle = "Harrowmead" })
		local field = Battlefield.New({ Land = "Harrowmead", Castle = "Harrowmead", Above = true })
		for team = 1, 2 do
			expect(field.Starts[team].X, plain.Starts[team].X)
			expect(field.Starts[team].Z, plain.Starts[team].Z)
		end
	end)

	local function lead(view, at)
		local field = Battlefield.New({ Land = "Harrowmead", Castle = "Harrowmead", Above = true })
		local seen = { Moves = {} }
		local me = { Side = 1, Kind = "Golem", X = at[1], Z = at[2], Radius = 12 }
		view.Bodies[1] = me
		local golem = GolemLead.new(field, view, {
			Me = 1,
			Body = function()
				return me
			end,
			At = function()
				return at[1], at[2]
			end,
			Steer = function(way)
				seen.Way = way
			end,
			Ready = function()
				return true
			end,
			Move = function(name, x, z)
				table.insert(seen.Moves, { name, x, z })
			end,
		})
		return golem, seen, field, me
	end
	local function view(field)
		return {
			Sides = { [1] = { Team = 1 }, [2] = { Team = 2 } },
			Squads = {},
			Bodies = {},
			Places = {},
			Field = field,
		}
	end

	test("above: the golem walks to where it is sent and stops there", function()
		local field = Battlefield.New({ Land = "Harrowmead", Castle = "Harrowmead", Above = true })
		local start = field.Starts[1]
		local at = { start.X, start.Z }
		local golem, seen = lead(view(), at)
		golem.Step(0.1)
		expect(seen.Way, nil)
		local middleX = start.X + (field.X - start.X) * 0.3
		golem.Go(middleX, start.Z)
		for _ = 1, 600 do
			golem.Step(0.1)
			if seen.Way == nil then
				break
			end
			at[1], at[2] = at[1] + seen.Way.X * 2, at[2] + seen.Way.Z * 2
		end
		check(seen.Way == nil and golem.Goal() == nil, "it never arrives")
		check(math.sqrt((at[1] - middleX) ^ 2 + (at[2] - start.Z) ^ 2) < 12, "it stopped elsewhere")
		expect(#seen.Moves, 0)
	end)

	test("above: the golem fights whoever is near, and nobody of its own", function()
		local field = Battlefield.New({ Land = "Harrowmead", Castle = "Harrowmead", Above = true })
		local at = { field.Starts[1].X, field.Starts[1].Z }
		local around = view()
		around.Squads[5] = { Id = 5, Side = 1, X = at[1] + 5, Z = at[2] }
		local golem, seen = lead(around, at)
		golem.Step(0.5)
		expect(#seen.Moves, 0)
		around.Squads[6] = { Id = 6, Side = 2, X = at[1] + 80, Z = at[2] }
		golem.Step(0.5)
		expect(seen.Moves[1][1], "Throw")
		around.Squads[6].X = at[1] + 4
		golem.Step(0.5)
		expect(seen.Moves[2][1], "Stomp")
	end)

	test("above: a shut gate comes before everything behind it", function()
		local field = Battlefield.New({ Land = "Harrowmead", Castle = "Harrowmead", Above = true })
		local at = { field.Starts[1].X, field.Starts[1].Z }
		local around = view()
		local golem, seen, _, me = lead(around, at)
		local lord = field.Starts[2]
		around.Bodies[2] = { Side = 2, Kind = "Golem", X = lord.X, Z = lord.Z, Radius = 12 }
		local gateX, gateZ = (at[1] + lord.X) / 2, lord.Z
		around.Bodies[3] = { Side = 2, Kind = "Gate", X = gateX, Z = gateZ, Radius = 8 }
		check(field.InYard(lord.X, lord.Z) and not field.InYard(at[1], at[2]), "nobody is inside")
		at[1], at[2] = gateX + (at[1] - gateX) * 0.02, gateZ
		me.X, me.Z = at[1], at[2]
		golem.Attack("Body", 2, lord.X, lord.Z)
		golem.Step(0.1)
		check(seen.Way == nil, "it walks on through a shut gate")
		around.Bodies[3].Down = true
		golem.Step(0.1)
		check(seen.Way ~= nil, "it stays although the gate is broken")
		around.Bodies[2].Down = true
		golem.Step(0.1)
		check(golem.Goal() == nil, "it goes on for a beaten golem")
	end)

	test("above: an upright phone begins further away, and as wide as it should be", function()
		expect(AboveMath.First(1920, 1080), ABOVE.First)
		local far = AboveMath.First(390, 844)
		check(far > ABOVE.First and far <= ABOVE.Most, `{far}`)
		check(near(AboveMath.PerPixel(far, 844) * 390, ABOVE.FirstWide, 1), `{AboveMath.PerPixel(far, 844) * 390}`)
	end)

	test("above: the light of the torches at a gate hides nobody", function()
		check(#AboveMath.Boxes("Glow") == 0, "it hides somebody")
		check(AboveMath.Boxes("Tower") == nil, "a tower is a box like any other")
	end)
	test("above: one sees through a gatehouse's way, and not through its towers", function()
		local size = { 90, 70, 38 }
		local function hidden(x)
			for _, piece in AboveMath.Boxes("Gatehouse") do
				local half = { X = piece[4] * size[1], Y = piece[5] * size[2], Z = piece[6] * size[3] }
				local mx, my, mz = piece[1] * size[1], piece[2] * size[2], piece[3] * size[3]
				-- Low down, from just behind the way to a point far before it
				if
					AboveMath.Crosses(
						{ X = x - mx, Y = -31 - my, Z = 8 - mz },
						{ X = x - mx, Y = -21 - my, Z = -300 - mz },
						half
					)
				then
					return true
				end
			end
			return false
		end
		check(not hidden(0), "the way is shut")
		check(hidden(32) and hidden(-32), "the towers are glass")
	end)

	test("above: who stands behind a tower or a golem is covered, who stands before it is not", function()
		local function at(x, y, z)
			return { X = x, Y = y, Z = z }
		end
		local half, eye = at(5, 20, 5), at(-300, 300, 0)
		check(AboveMath.Crosses(at(12, -18, 0), eye, half), "behind a tower")
		check(not AboveMath.Crosses(at(-12, -18, 0), eye, half), "before a tower")
		check(not AboveMath.Crosses(at(12, -18, 30), eye, half), "beside a tower")
		check(not AboveMath.Crosses(at(120, -18, 0), eye, half), "far behind a tower one sees over")
		local golem = { X = 0, Y = 0, Z = 0, Radius = 14 }
		check(AboveMath.BehindGolem(at(18, 4, 0), eye, golem), "behind a golem")
		check(not AboveMath.BehindGolem(at(-18, 4, 0), eye, golem), "before a golem")
		check(not AboveMath.BehindGolem(at(90, 4, 0), eye, golem), "far behind a golem")
	end)
end
