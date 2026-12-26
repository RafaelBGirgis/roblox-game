-- Caves to look at and to check, drawn the way one sees them from the front: top row first, "." is dug. Seen from the
-- front the golem's right is on the left, so the first column of the drawing is the last of the grid.
-- `Town` lists kind, column and row (from the bottom) of the grid.
local Maps = {
	new = {
		Rock = {
			"############",
			"####....####",
			"###......###",
			"###......###",
			"############",
			"############",
			"############",
			"############",
			"############",
			"############",
			"############",
			"############",
		},
		Town = {},
	},
	-- What somebody might have made after an hour
	home = {
		Rock = {
			"############",
			"###......###",
			"#...........",
			"#...........",
			"#...#..#....",
			"########....",
			"#..#....###.",
			"#...........",
			"#...........",
			"....#.......",
			".....###....",
			"............",
		},
		Town = {
			{ "Burrow", 10, 8 },
			{ "Hut", 3, 7 },
			{ "HeartForge", 6, 3 },
			{ "MushroomCellar", 11, 1 },
			{ "DripWell", 2, 1 },
			{ "CaveLamp", 10, 6 },
			{ "GlowCaps", 8, 1 },
			{ "Fern", 7, 8 },
			{ "CaveLamp", 9, 5 },
		},
	},
	tunnels = {
		Rock = {
			".###########",
			"..##....###.",
			"#..........#",
			"##.#....##.#",
			"##.#######..",
			"#..##....#..",
			"#.##.....#..",
			"#.......##..",
			"##.######..#",
			"##.#...##.##",
			"#......##.#.",
			"#.##........",
		},
		Town = {},
	},
	hollow = {
		Rock = {
			"............",
			"............",
			"............",
			"............",
			"............",
			"............",
			"............",
			"............",
			"............",
			"............",
			"............",
			"............",
		},
		Town = { { "Hut", 2, 1 }, { "HeartForge", 6, 1 }, { "DripWell", 10, 1 } },
	},
	decor = {
		Rock = {
			"############",
			"####........",
			"#...........",
			"#...........",
			"#...........",
			"###...######",
			"#..........#",
			"#..........#",
			"#..........#",
			"###..#######",
			"............",
			"............",
		},
		Town = {
			{ "CaveLamp", 3, 11 },
			{ "Banner", 5, 11 },
			{ "Swing", 1, 11 },
			{ "Bunk", 11, 8 },
			{ "Bookshelf", 10, 8 },
			{ "Fern", 5, 8 },
			{ "Statue", 2, 8 },
			{ "GlowCaps", 4, 8 },
			{ "CaveLamp", 10, 6 },
			{ "Pond", 3, 4 },
			{ "LongTable", 6, 4 },
			{ "Statue", 11, 4 },
			{ "Bunk", 1, 1 },
			{ "Bookshelf", 3, 1 },
			{ "GlowCaps", 5, 1 },
			{ "Fern", 6, 1 },
			{ "Pond", 9, 1 },
			{ "CaveLamp", 11, 2 },
		},
	},
}

function Maps.Dug(rock)
	local dug = {}
	for row = #rock, 1, -1 do
		for column = 1, #rock[row] do
			table.insert(dug, if string.sub(rock[row], -column, -column) == "." then "1" else "0")
		end
	end
	return table.concat(dug)
end

return Maps
