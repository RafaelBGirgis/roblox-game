--!strict
-- The things that stand about in a town: beside its buildings and along its roads. Only for the eye: they are on free
-- ground, take no room, and go when something is built there. Keys are those of CityMeshes/Props.
local StreetPropsConfig = {
	-- By quality, on the player's own golem only
	Most = { High = 44, Medium = 18, Low = 0 } :: { [string]: number },
	Seconds = 0.6, -- which ones are the nearest is looked at this often
	PlanSeconds = 1.5, -- where they stand is worked out anew at most this often
	PerStep = 4, -- made in one go
	Keep = 0.8, -- one that is drawn stays until another is this much nearer
	BesideBuilding = 0.42, -- share of the free cells beside a building that have something
	AlongRoad = 0.3,
	LampEvery = 6, -- cells along a road
	Shift = 0.16, -- cells towards what it belongs to
	Turn = 14, -- degrees to either side

	-- By the group of the building in CityConfig, and by its kind where that says more
	Beside = {
		Homes = { "Barrel_1_1", "FlowerBed_1_1", "FlowerBed_1_2", "Woodpile_1_1", "StreetBench_1_1", "Crate_1_1" },
		Raw = { "Sacks_1_1", "Crate_1_1", "Crate_1_2", "Barrel_1_2", "Cart_1_2", "Trough_1_1" },
		Workshops = { "Barrel_1_1", "Barrel_1_2", "Crate_1_1", "Sacks_1_1", "Sacks_1_2", "Woodpile_1_1", "Wagon_1_2" },
		Services = { "StreetBench_1_1", "StreetBench_1_2", "FlowerBed_1_1", "FlowerBed_1_2", "StreetBanner_1_1" },
		Defence = { "Barrel_1_1", "Crate_1_1", "Flag_1_1" },
		Kingdom = { "StreetBanner_1_1", "FlowerBed_1_1", "FlowerBed_1_2", "Flag_1_1" },
	} :: { [string]: { string } },
	BesideKind = {
		GrainFarm = { "HayStack_1_1", "HayStack_1_2", "Sacks_1_1", "Cart_1_2" },
		Sheepfold = { "HayStack_1_2", "Trough_1_1", "Fence_1_1" },
		Windmill = { "Sacks_1_1", "Sacks_1_2", "Cart_1_1" },
		Sawmill = { "Woodpile_1_1", "Cart_1_2" },
		Market = { "MarketStall_1_1", "MarketStall_1_2", "Crate_1_2", "Sacks_1_2" },
		Storehouse = { "Crate_1_1", "Barrel_1_2", "Sacks_1_1", "Wagon_1_1" },
		Tavern = { "Barrel_1_1", "Barrel_1_2", "StreetBench_1_1" },
	} :: { [string]: { string } },
	Road = { "StreetBench_1_1", "FlowerBed_1_1", "FlowerBed_1_2", "Signpost_1_1", "StreetBench_1_2" },
	Lamps = { "LampPost_1_1", "LampPost_1_2" },
}

return table.freeze(StreetPropsConfig)
