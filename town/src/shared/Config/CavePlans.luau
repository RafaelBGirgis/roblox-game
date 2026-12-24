--!strict
-- Caves made by hand, for golems without a player: Old Moss and the rivals of Battle Isle. "." is dug, anything else is
-- rock; the top row comes first. Rooms and things are given by their cell (column, row), counted from the bottom left.
export type Plan = {
	People: number, -- fits a town of this many people or more
	Picture: { string },
	Rooms: { { Column: number, Row: number, Height: number } }, -- three cells wide
	Things: { { Kind: string, Column: number, Row: number } }, -- decorations
}

local function room(column: number, row: number, height: number)
	return { Column = column, Row = row, Height = height }
end

local function thing(kind: string, column: number, row: number)
	return { Kind = kind, Column = column, Row = row }
end

local OldMoss: Plan = {
	People = 44,
	Picture = {
		"#..######...",
		".......#....",
		"............",
		"............",
		".....#######",
		"###.....#...",
		"............",
		"............",
		".....#######",
		"###.........",
		"##..........",
		"#...........",
	},
	Rooms = {
		room(11, 9, 4),
		room(2, 8, 4),
		room(11, 5, 3),
		room(7, 5, 3),
		room(2, 4, 3),
		room(11, 1, 3),
		room(8, 1, 3),
		room(5, 1, 3),
	},
	Things = {
		thing("Statue", 9, 9),
		thing("CaveLamp", 8, 10),
		thing("Swing", 5, 11),
		thing("Banner", 4, 11),
		thing("Fern", 9, 5),
		thing("CaveLamp", 9, 6),
		thing("GlowCaps", 2, 1),
		thing("CaveLamp", 3, 2),
	},
}

local Rivals: { Plan } = {
	{ -- one shaft down to a hollow with a slanting roof
		People = 0,
		Picture = {
			"####....####",
			"##........##",
			"##........##",
			"##........##",
			"#####..#####",
			"#####...####",
			"######...###",
			"######....##",
			"####......##",
			"###.......##",
			"###......###",
			"############",
		},
		Rooms = { room(4, 9, 3), room(9, 9, 3), room(6, 2, 3) },
		Things = { thing("CaveLamp", 9, 6), thing("GlowCaps", 9, 2) },
	},
	{ -- a winding burrow, left and then right
		People = 0,
		Picture = {
			"############",
			"#####.....##",
			"###.......##",
			"##........##",
			"##..########",
			"#...########",
			"#.....######",
			"#......#####",
			"#####...####",
			"######....##",
			"####.......#",
			"####.......#",
		},
		Rooms = { room(9, 9, 3), room(3, 5, 3), room(9, 1, 3) },
		Things = { thing("Pond", 6, 1), thing("CaveLamp", 6, 6) },
	},
	{ -- a warren of small rooms
		People = 24,
		Picture = {
			"##....######",
			"#..........#",
			"#..........#",
			"#..........#",
			"######.#####",
			"#...##....##",
			"#.........##",
			"#.........##",
			"#####.######",
			"###......###",
			"##.........#",
			"##.........#",
		},
		Rooms = {
			room(3, 9, 3),
			room(9, 9, 3),
			room(3, 5, 3),
			room(9, 5, 3),
			room(5, 1, 3),
			room(8, 1, 3),
		},
		Things = { thing("CaveLamp", 10, 2), thing("Bunk", 11, 1), thing("Fern", 11, 9) },
	},
	{ -- one high hall, with a cellar for long evenings
		People = 24,
		Picture = {
			"####...#####",
			"#..........#",
			"#..........#",
			"#..........#",
			"######..####",
			"##........##",
			"#..........#",
			"#..........#",
			"#..........#",
			"######.#####",
			"##........##",
			"##........##",
		},
		Rooms = { room(3, 9, 3), room(10, 9, 3), room(4, 4, 4), room(9, 4, 4) },
		Things = {
			thing("LongTable", 4, 1),
			thing("CaveLamp", 4, 2),
			thing("Bookshelf", 9, 1),
			thing("Bunk", 10, 1),
		},
	},
	{ -- hollow through and through
		People = 44,
		Picture = {
			"...#########",
			"....#.......",
			"............",
			"............",
			"#######.....",
			"...#.....###",
			"............",
			"............",
			"#######.....",
			".........###",
			"..........##",
			"..........##",
		},
		Rooms = {
			room(2, 9, 4),
			room(11, 8, 4),
			room(2, 5, 3),
			room(6, 5, 3),
			room(11, 4, 3),
			room(2, 1, 3),
			room(5, 1, 3),
			room(8, 1, 3),
		},
		Things = {
			thing("Statue", 4, 9),
			thing("CaveLamp", 5, 10),
			thing("Fern", 4, 5),
			thing("GlowCaps", 10, 1),
			thing("CaveLamp", 10, 2),
		},
	},
}

return table.freeze({ OldMoss = OldMoss, Rivals = Rivals })
