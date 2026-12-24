-- A kingdom made by hand, for pictures and checks of the land: see Grid.ReadPlaces.
local Maps = {}

local LEGEND = {
	H = "House", J = "House 2", F = "GrainFarm", N = "TreeNursery", M = "Windmill 2", R = "RainBarrel 2",
	S = "Storehouse 2", K = "Market 2", G = "Gatehouse", E = "Gatehouse 2", C = "Keep", W = "Watchtower",
	B = "Brickworks 2", Y = "Bakery 2", L = "Weaver 2", Q = "Sawmill 2", T = "Tavern 2", P = "Sheepfold", O = "HerbGarden",
	U = "Fountain", X = "Statue", A = "Armory", D = "DripWell", V = "MushroomCellar", Z = "OreMine", I = "HeartForge", b = "Barracks 2",
	s = "SunTemple 2", t = "Tree", c = "CoalPit", q = "Quarry", l = "Lantern", a = "Toolsmith", j = "Jeweller", h = "Bathhouse",
	e = "EchoHall", o = "School", d = "FishingDock 1", f = "Flowerbed", i = "House 3", k = "House 1",
}

Maps.Full = {
	Chest = {
		"#########.##########",
		"######........######",
		"....................",
		"....................",
		"..H..H........H..H..",
		"########.....#######",
		"########.##.########",
		"###............#####",
		"###............#####",
		"###...I.....D..#####",
		"###.##########.#####",
		"#..........##......#",
		"#..........##......#",
		"#..V....V#.....Y...#",
		"#########.##########",
		"######....#......###",
		"######.#.##......###",
		"####..............##",
		"####..............##",
		"####...a....T....###",
	},
	LeftShoulder = {
		".......ww......",
		".J..J...w......",
		"........w...N..",
		"rrrrrrrrrr.....",
		".r.....w.r.....",
		".r.....w.r.....",
		".r..J..w.r.R...",
		".r.....w.r.....",
		".rrrrrrrrrrrrr.",
		".r.....w.....r.",
		".r.....ww..H.r.",
		".r......w....r.",
		".r..F...w....r.",
		".r......ww...r.",
		".r.......w.J.r.",
		".r.......w...r.",
		".rrrrrrrrrrrrr.",
	},
	RightShoulder = {
		"......r........",
		".J..J.r.J..J...",
		"......r........",
		"rrrrrrrrrrrrrr.",
		"......r......r.",
		"..S...r..K...r.",
		"......r......r.",
		"......r......r.",
		"..rrrrrrrrrrrr.",
		"..r...r........",
		"..r.k.r..www...",
		"..r...r.wwwwww.",
		"..r...r.wwwwww.",
		"..r.k.r..wwww..",
		"..r...r...ww...",
		"..r...r........",
		"..rrrrrrrrrrrr.",
	},
	LeftArm = {
		"####.####",
		"#.......#",
		"#..Z....#",
		"######.##",
		"#.......#",
		"#.......#",
		"#..q....#",
	},
	RightArm = {
		"####.####",
		"##.....##",
		"##..H..##",
		"##.######",
		"#.......#",
		"#.......#",
		"#..c....#",
	},
	Back = {
		"..........r....w.....",
		"..........r....w.....",
		".J..J..J..r.J..w..B..",
		"..........r....w.....",
		"rrrrrrrrrrrrrrrrrrrrr",
		"r..............w....r",
		"r..............w....r",
		"r.Y...L..J..T..w..R.r",
		"r..............w....r",
		"rrrrrrrrrrrrrrrrrrrrr",
		"r..............ww....",
		"r...............w....",
		"r...N....P...O..w.O..",
		"r...............w....",
		"r...............w....",
	},
	LeftLeg = {
		"####.####",
		"####.####",
		"###...###",
		"#.......#",
		"#...V...#",
		"#########",
	},
	RightLeg = {
		"####.####",
		"#.......#",
		"#.......#",
		"#...c...#",
		"#######.#",
		"#.......#",
	},
	Skull = {
		"#####.#####",
		"##.......##",
		"##.......##",
		"##.......##",
		"##..o....##",
		"########.##",
		"#.........#",
		"#.........#",
		"#..j......#",
		"#####.#####",
	},
	Crown = {
		"........r........",
		"..wwwwwwrwwwwww..",
		"..w#####G#####w..",
		"..w#rrrrrrrrr#w..",
		"..w#r.......r#w..",
		"..w#r.......r#w..",
		"..w#r.......r#w..",
		"..w#r...C...r#w..",
		"..w#r.......r#w..",
		"..w#r.......r#w..",
		"..w#r.......r#w..",
		"..w#rrrrrrrrr#w..",
		"..w#####E#####w..",
		"..wwwwwwrwwwwww..",
		"...rrrrrrrrrrr...",
		"........r........",
		"........r........",
	},
}

-- A whole kingdom's state. `land` is a table like Maps.Full; grids that are left out are not open yet.
function Maps.State(Grid, CityConfig, land, townId)
	local state = {
		Version = 2, TownId = townId or 7, Name = "Test", Land = Grid.NewLand(), Open = {}, Buildings = {}, Tier = 3,
		Golem = "Fieldstone", Goods = {}, Mood = 1, Flood = 0, NextId = 1, People = {}, Culture = {}, Expeditions = {},
	}
	local problems = {}
	for id, picture in land do
		state.Open[id] = true
		local wide = {}
		for _ = 1, 2 do
			for _, line in picture do
				table.insert(wide, line .. line)
			end
		end
		local cells, places = Grid.ReadPlaces(id, wide, LEGEND)
		state.Land[id].Cells = cells
		for _, place in places do
			local fits, why = Grid.Fits(state, id, place.Kind, place.Plot, place.Turn)
			if not fits then
				local column, row = Grid.At(id, place.Plot)
				table.insert(problems, `{id} {place.Kind} {column},{row}: {why}`)
			else
				table.insert(state.Buildings, {
					Id = state.NextId, Kind = place.Kind, Grid = id, Plot = place.Plot, Turn = place.Turn,
					Level = if CityConfig[place.Kind].MaxLevel then 1 + state.NextId % CityConfig[place.Kind].MaxLevel else 1,
					Health = 1, Progress = 1, Work = 1,
				})
				state.NextId += 1
			end
		end
	end
	return state, problems
end

return Maps
