--!strict
-- Digging a cavern freely and raising its ceiling (CARVING.md). Lengths are in cells unless it says nooks: a nook is a
-- square of half a cell.
return table.freeze({
	-- The ceiling levels: how high the ceiling hangs over the floor. All that is dug new has the first one
	Ceilings = table.freeze({ 4, 7, 11, 16 }),
	Born = 2, -- the level of the heart's hollow, the first cavern and the mouths, and of all that an old save had open
	Chamber = 2, -- and of an old chamber, which opens whole

	-- The brush: how far it reaches from the line it is drawn along. A stroke names its radius by its place in this list
	Radius = table.freeze({ 0.75, 1.5, 3 }),
	MostPoints = 48, -- in one stroke
	Snap = 8, -- points are rounded to an eighth of a cell, on both sides of the wire
	MostLength = 96, -- a longer stroke ends here
	Beyond = 4, -- points may lie so far outside the grid

	-- How long a nook takes to be raised to a level, in times of what it takes to dig one there: about by the rock in it
	RaiseToil = table.freeze({ 1, 0.75, 1, 1.25 }),
	-- Marked nooks in all caverns, to be dug and to be raised: as many as TownConfig.Kingdom.Digging.MostMarks cells
	MostMarks = 2400,
	UndoStrokes = 30, -- the last strokes of each cavern that can be taken back

	-- Room that a building needs over its highest point, so that its smoke gets out
	Air = 0.6,
	-- The ceiling level that each kind needs at each of its levels, from the heights of the models, where their smoke starts, and Air: the lowest
	-- that is high enough. What is not named here is content with the first. tests/carve_sim_test measures the models.
	Tall = table.freeze({
		House = { 1, 1, 2, 2 },
		OreMine = { 2 },
		HeartForge = { 2 },
		Storehouse = { 1, 2, 2 },
		Market = { 1, 2, 2 },
		WayfarersHall = { 2 },
		Tavern = { 1, 2, 2 },
		School = { 2, 2, 2 },
		EchoHall = { 1, 2, 2 },
		Watchtower = { 2, 2, 2 },
		Barracks = { 1, 1, 2 },
		CoralPalace = { 2 },
		DreamGarden = { 2 },
	}) :: { [string]: { number } },

	-- The line round open ground (Carve.Outline), in nooks. It never cuts into an open nook.
	Line = table.freeze({
		Out = 0.35, -- how far a straight wall stands back from the open nooks
		Bend = 0.65, -- where the round corner of a room begins, before the corner
		Cut = 1, -- how much of a corner of rock is taken off, along each side
		Slope = 3, -- a step of one nook is smoothed into a slope at most this long
		Passage = 6, -- how far the line follows a way out of the grid (CavernStyle.Mouth.Long)
	}),
})
