--!nonstrict
-- The hint of the first minutes at the key "Inside" (Ui/CityLand.ShowsWayIn): until the first house stands, and never
-- over the key "Go down" at the stair to the Deep.
return function(h)
	local test, check = h.test, h.check
	local CityLand = h.load("Client/CityLand")
	local KingdomSim = h.load("Sim/KingdomSim")

	local function house(progress)
		return { Id = 1, Kind = "House", Grid = "Chest", Plot = 1, Turn = 0, Level = 1, Health = 1, Progress = progress }
	end

	test("a newborn golem is shown the way in, but not while it can go down the stair", function()
		local state = KingdomSim.new(7, "Test")
		check(CityLand.ShowsWayIn(state, false), "shown")
		check(not CityLand.ShowsWayIn(state, true), "it gives way to the key")
		check(CityLand.ShowsWayIn(state, false), "and comes back")
	end)

	test("it rests while the people ask for something outside", function()
		local state = KingdomSim.new(7, "Test")
		state.Request = { Id = 2, Kind = "FirstHouse", Progress = 0 }
		check(not CityLand.ShowsWayIn(state, false), "a house in the sun is not inside")
		state.Request = { Id = 1, Kind = "FirstDig", Progress = 0 }
	end)

	test("it is over once the first house stands", function()
		local state = KingdomSim.new(7, "Test")
		state.Buildings = { house(0.5) }
		check(CityLand.ShowsWayIn(state, false), "a site is no house yet")
		state.Buildings = { house(1) }
		check(CityLand.IsLearning(state), "still learning to dig")
		check(not CityLand.ShowsWayIn(state, false), "but it knows the way in")
	end)
end
