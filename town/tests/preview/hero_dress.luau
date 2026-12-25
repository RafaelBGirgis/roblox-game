-- What hero.luau adds by hand to the kingdom of the simulated player, who digs rooms exactly as large as what it builds
-- and never thinks of a floor to walk on: galleries in the great hall, a narrow way down with a ladder, a room with homes
-- at its end, and an arm that is lived in.
--   dig(grid, left, bottom, right, top, letter?) digs a box ("2": with a floor); put(grid, kind, column, row, level?) builds.
return function(dig, put)
	-- Galleries on both sides of the heart, level with the floor of the great hall
	dig("Chest", 12, 31, 16, 31, "2")
	dig("Chest", 25, 31, 29, 31, "2")
	put("Chest", "Bench", 13, 31)
	put("Chest", "House", 26, 31, 2)
	put("Chest", "Fern", 28, 31)
	put("Chest", "Banner", 29, 31)
	put("Chest", "Statue", 12, 31)

	-- A shaft down from the workshops, one cell wide, and a tunnel one cell high to a room of homes
	dig("Chest", 8, 15, 8, 21)
	dig("Chest", 3, 14, 11, 14)
	dig("Chest", 12, 14, 24, 17)
	dig("Chest", 13, 18, 23, 18)
	put("Chest", "House", 14, 14, 2)
	put("Chest", "House", 22, 14, 3)
	put("Chest", "Fern", 17, 14)
	put("Chest", "Bench", 19, 14)
	put("Chest", "GlowCaps", 12, 14)
	put("Chest", "CaveLamp", 20, 18)
	put("Chest", "Statue", 20, 14)
	put("Chest", "GlowCaps", 3, 14)

	-- The arm: a room under the gallery the simulated player dug
	dig("LeftArm", 3, 7, 10, 9)
	dig("LeftArm", 11, 7, 11, 7)
	dig("LeftArm", 7, 7, 11, 7, "2") -- a hidden place lies under here: without a floor the room has no ground
	dig("LeftArm", 2, 3, 12, 5)
	dig("LeftArm", 12, 6, 12, 6)
	put("LeftArm", "House", 5, 7, 1)
	put("LeftArm", "Fern", 8, 7)
	put("LeftArm", "House", 4, 3, 2)
	put("LeftArm", "LongTable", 9, 3)
	put("LeftArm", "CaveLamp", 7, 5)
	put("LeftArm", "CaveLamp", 8, 9)
end
