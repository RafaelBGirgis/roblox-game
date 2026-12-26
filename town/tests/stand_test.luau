--!nonstrict
-- Where things stand: what is seen of the Terrain lies at Land.HeightAt, because World/Ground fills it lower, and the
-- rabbit of the meadow.
return function(h)
	local expect, test, check = h.expect, h.test, h.check
	local Land = h.load("World/Land")
	local LifeConfig = h.load("Config/LifeConfig")
	local Models = h.load("Config/ModelData/WorldHomeFolk")
	local WorldConfig = h.load("Config/WorldConfig")
	local LIFT = WorldConfig.TerrainLift

	test("one stands at the height the land is worked out with", function()
		check(LIFT >= 1.5 and LIFT <= 2, "as measured: 1.5 to 2 studs")
		check(math.abs(Land.HeightAt(0, 0)) < 0.01, "the meadow is worked out at 0")
		check(math.abs(Land.StandAt(0, 0)) < 0.01, "and walked on at 0")
		for _, at in { { 60, 40 }, { -214, -118 }, { 316, 140 }, { -1174, 1041 }, { 1245, 1791 } } do
			local x, z = at[1], at[2]
			check(math.abs(Land.StandAt(x, z) - Land.HeightAt(x, z)) < 1e-6, `at {x}, {z}`)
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

	test("a rabbit stands on its feet, smaller than a villager, and is still seen when it ducks", function()
		local rule, model = LifeConfig.Rabbit, Models.Rabbit
		local tall = model.Size.Y * rule.Scale
		check(math.abs(model.At.Y - model.Size.Y / 2) < 0.05, "its lowest point is its foot")
		check(tall < 2.5, "a villager is 2.5 studs tall")
		check(tall > 1.5, "a golem's player can still see it")
		-- On hills the ground is up to half a stud lower than Land.StandAt says
		local head = 3.45 * rule.Scale -- the top of its head, art/world/homefolk.py
		check(head - rule.Duck - (LIFT - 1.5) > 0.4, "its head stays above the ground")
	end)
end
