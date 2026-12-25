--!nonstrict
-- Where things of the client stand: Land.StandAt, the walkable surface of the Terrain, against Land.HeightAt, and the
-- rabbit of the meadow, whose ears alone show when it ducks.
return function(h)
	local expect, test, check = h.expect, h.test, h.check
	local Land = h.load("World/Land")
	local LifeConfig = h.load("Config/LifeConfig")
	local Models = h.load("Config/ModelData/WorldHomeFolk")
	local WorldConfig = h.load("Config/WorldConfig")
	local LIFT = WorldConfig.TerrainLift

	test("one stands on the surface of the Terrain, not at the height the land is worked out with", function()
		check(LIFT >= 1.5 and LIFT <= 2, "as measured: 1.5 to 2 studs")
		check(math.abs(Land.HeightAt(0, 0)) < 0.01, "the meadow is worked out at 0")
		check(math.abs(Land.StandAt(0, 0) - 2) < 0.01, "and walked on at 2")
		for _, at in { { 60, 40 }, { -214, -118 }, { 316, 140 }, { -1174, 1041 }, { 1245, 1791 } } do
			local x, z = at[1], at[2]
			check(math.abs(Land.StandAt(x, z) - Land.HeightAt(x, z) - LIFT) < 1e-6, `at {x}, {z}`)
		end
	end)

	test("water stays where it is", function()
		local lake
		for _, gather in WorldConfig.Gathers do
			if Land.WaterAt(gather.At.X, gather.At.Z) then
				lake = gather.At
			end
		end
		check(lake ~= nil, "a place in the water")
		expect(Land.WaterAt(lake.X, lake.Z)).toBe(WorldConfig.WaterLevel)
	end)

	test("a rabbit stands on its feet, and ducks until only its ears show", function()
		local rule, model = LifeConfig.Rabbit, Models.Rabbit
		local tall = model.Size.Y * rule.Scale
		check(math.abs(model.At.Y - model.Size.Y / 2) < 0.05, "its lowest point is its foot")
		local head = 3.45 * rule.Scale -- the top of its head, art/world/homefolk.py
		-- On hills the ground is up to half a stud lower than Land.StandAt says
		check(rule.Duck - (LIFT - 1.5) >= head, "the head is under the grass")
		check(tall - rule.Duck > 0.7, "the ears are not")
	end)
end
