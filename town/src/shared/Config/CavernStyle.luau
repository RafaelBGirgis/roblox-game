--!strict
-- How a cavern looks (client/City/CavernLand, CAVERNS.md): a wide floor seen from above, with rock around it that is
-- dug away. Lengths are cells unless they say otherwise; lists go by level of detail, 1 to 4.
local rgb = Color3.fromRGB

local CavernStyle = {
	Margin = 5, -- solid rock drawn around the grid, so that a cavern dug to its edge still lies in rock
	WallHigh = 3.6, -- the rock stands this high over the floor
	MassShade = 0.3, -- how dark the plain rock is, of black
	MassBelow = 0.4, -- how far it goes on under the floor

	-- The soft lines along what is dug: how much the edges of the nooks before and after count at one of them, and how far
	-- at most the line is pulled off them
	Line = { Weights = { 0.25, 0.6, 0.9, 1, 0.9, 0.6, 0.25 }, Soft = 0.32 },

	RoadTop = 0.045, -- of the roads over the floor

	Floor = {
		Thick = 0.3,
		StoneShare = 0.55, -- of the golem's own stone in the worn floor; the rest is Warm
		Warm = rgb(150, 116, 92),
		Edge = 0.5, -- how far it goes on under the boulders
		-- Worn flags: one in so many cells, where nothing stands
		FlagStep = { 0, 0, 4, 3 },
		FlagShare = 0.62,
		FlagSize = { 1.5, 2.9 },
		FlagHigh = 0.022,
		FlagTint = 0.09, -- lighter or darker than the floor
		FlagLight = 0.12, -- against the shade in the mesh
	},

	-- The boxes of the meshes (art/cavern/make.py, SHAPES), in cells. `Front` and `Back` count from the line where rock and
	-- floor meet, `Low` and `High` from the floor.
	Mesh = {
		Wall = { Wide = 4.4, Low = 0.25, High = 4, Front = 0.55, Back = 2.75 },
		Nose = { Wide = 2.8, Deep = 2.8, Low = 0.25, High = 4 },
		Nook = { Wide = 3.8, Deep = 3, Low = 0.2, High = 3.3 },
		Top = { High = 1.3, Over = 0.3 },
		Slope = { High = 9, Deep = 10 },
		Roof = { Low = 0.5, High = 1.5 }, -- from the ceiling's own height
		Crag = { Front = 0.9, Back = 3.2, Fan = 6.4 / 4.4 }, -- behind it is so much broader than its face
		Rib = { Wide = 1.9, High = 5, Tip = 4.75 },
	},

	-- The cliffs between rock and floor
	Cliff = {
		Step = { 7.5, 6.6, 3.8, 3.4 }, -- cells from one of the places they belong to to the next
		Jitter = 0.6,
		Least = 1.1, -- a shorter piece goes with the one before
		Pillar = 1.7, -- half the length of a rock that one round pier stands for
		Bend = 0.52, -- a piece is cut where the line leaves the straight way this far
		Past = 0.55, -- a piece goes on under the next one
		PastCorner = 0.25,
		Tooth = 1.7, -- a pier where a single cell of rock stands out
		Narrow = 2.3,
		Thin = 0.8,
		Tight = 0.2, -- set back beside a road or a building
		High = { 0.95, 1.04 },
		Lean = 2.5, -- degrees
		RockShare = 0.42, -- of the rock's own colour; the rest is the golem's stone
		Tint = 0.07,
		FadeDark = 0.35, -- towards the edge of the drawn rock, like its top
		Sharp = 48, -- degrees by which the line turns in a corner
		Corners = { 0, 0, 0.5, 0.8 }, -- share of the corners that get a pier or fallen blocks
		Nose = { 0.7, 0.95 },
		Nook = { 0.55, 0.85 },
		-- Stones on the floor before the wall
		Foot = { 0, 0, 0.25, 0.45 },
		FootSize = { 0.5, 1.05 },
		FootOut = { 0.55, 1.1 },
		Spires = 0.3, -- of them dripstones
	},

	-- The top of the rock: slabs that lie over each other's rims
	Top = {
		Step = { 13, 10, 7, 6.2 },
		Broad = 0.95, -- half of a slab's width, of the step
		Behind = 0.9, -- cells between the floor and a slab
		Least = 1.4,
		Bed = 0.55, -- how far the solid rock lies under them
		Lift = { 0, 0.1 },
		Lean = 0.8, -- degrees
		RockShare = 0.15,
		Dark = 0.1, -- towards the plain dark rock
		Shade = 0.8, -- of the slabs' own grey: the bed under them has none
		Tint = 0.02,
		Fade = 6, -- cells from the edge of the drawn rock where it begins to go dark
		FadeDark = 0.28,
	},

	-- Where the drawn rock ends
	Slope = {
		Every = { 60, 60, 15, 14 },
		Broad = 1.3,
		Lift = -0.1,
		Under = 1.5,
		Corner = 1.5,
		Across = 13,
	},

	-- The ceiling over the hero on foot: plates of rock at the height of its level
	Roof = {
		Step = { 9, 8, 6.8, 6.4 },
		More = 0.6, -- a higher level has bigger ones
		Broad = 1.12, -- half of a plate's width, of the step
		Sure = 0.8, -- of its half: so far from its middle it closes the roof
		Into = -0.05, -- how far it may stand out under a higher part
		Under = -0.3, -- so far its rim may come under a higher part (less than nothing: it stays away)
		Least = 1.1,
		Much = 0.4, -- of a place's own ground: those with less lay a plate only where it is needed
		Leave = 1.6, -- closer to a higher part than this the crags are the roof
		Lift = { 0, 0.22 },
		Lean = 1.6, -- degrees
		Warm = rgb(150, 122, 104),
		WarmShare = 0.25,
		Tint = 0.06,
		-- Dripstones, by level: the share of the plates with one, and how broad they are
		Drips = { 0, 0.3, 0.5, 0.7 },
		Drip = { 1.1, 2 },
	},
	-- The rock between the heights of two levels
	Crag = {
		Step = { 12, 10, 8, 7 },
		Least = 2,
		Narrow = 2.4,
		Bend = 0.8,
		Past = 0.4,
		Under = 1.2, -- it begins so far under the lower level
		Over = 0.5,
		Capital = 0.18, -- a pillar grows by this with every level
		Tint = 0.07,
	},
	-- What glows under the high parts
	Crystal = {
		From = 3, -- the lowest level that has them
		Most = { 0, 1, 2, 3 },
		Step = 13,
		Room = 60, -- nooks of that height around it, at least
		Hang = 3, -- under the roof
		Size = 0.5,
		Color = rgb(255, 206, 150),
		Share = 0.5,
		Light = { Range = 60, Brightness = 2.4 },
	},

	Pool = {
		Deep = 0.12, -- the water lies this far under the floor
		Bank = rgb(74, 82, 96),
		Water = rgb(64, 150, 196),
		Stones = 0.85, -- share of a bank's cells with a stone
		Stone = { 0.7, 1.25 },
	},

	-- A way out: the road goes on into the rock for a few cells
	Mouth = {
		Long = 3,
		Deep = 2.4,
		Dark = rgb(98, 88, 92),
		Doors = 0.7, -- cells from the middle of the way's last cell to the doors
	},

	-- What glows in the city's caverns is Neon, which shines brighter than its colour: so much darker is it painted, so
	-- that it has a colour of its own and doesn't burn to white. Its light keeps the full colour.
	GlowDim = 0.4,

	-- The heart stone hangs over the middle of its hollow, held by ribs of stone
	Heart = {
		High = 2.6, -- of its middle over the floor
		Size = 1.3,
		Grow = 0.22, -- for each level of the heart
		Halo = 1.9, -- times its size
		HaloClear = 0.9,
		Ribs = 4,
		RibOut = 3.3, -- from the middle to a rib's foot
		RibThick = 0.5,
		RibWide = 0.62,
		Iron = rgb(70, 58, 56),
		Ring = 2.4, -- the glowing ring on the floor under it, across
		-- Range in studs; more burns out the floor of a small hollow. `Foot`: this share of it for the hero on foot, who
		-- stands right beside it and has a lantern besides.
		Light = { Range = 42, Brightness = 0.75, Foot = 0.68 },
		Warm = rgb(255, 170, 96), -- the heart's glow leans towards this, so that the light is warm
		WarmShare = 0.2,
	},

	-- Lamps along the roads
	Lamp = {
		Every = 6, -- cells of road between two, at least
		Most = { 0, 5, 8, 10 }, -- posts
		Lights = { 0, 2, 4, 6 }, -- of them with a real light
		High = 1.25,
		Post = 0.11,
		Head = 0.3,
		Out = 0.5, -- from the middle of the road's cell
		Wood = rgb(92, 66, 50),
		Color = rgb(255, 190, 104),
		Light = { Range = 28, Brightness = 0.8, Foot = 0.51 }, -- Range in studs; `Foot` as for the heart
	},

	-- Rock that is marked to be dug, ceiling that is marked to be raised, and where they are at work
	Mark = {
		Chalk = rgb(250, 246, 226),
		Up = rgb(255, 186, 84),
		Wide = 0.14,
		Bend = 0.14, -- how far a stroke of chalk may be off the line
		Coarser = 6, -- so often it is drawn coarser until there are parts enough for all that is marked
		Over = 0.66, -- above the top of the rock, over its flat stones; the round brush aims at this height too
		Before = 0.95, -- from the line of the rock to the chalk on the floor
		Floor = 0.09, -- of the chalk over the floor
		Every = 2.6, -- from one flag to the next
		PegHigh = 0.8,
		SignEvery = 6, -- nooks from one sign to the next
		SignHigh = 1.5,
		Scaffold = 1.3, -- across
		Rubble = rgb(176, 160, 142),
		Wood = rgb(150, 104, 66),
		Prop = 0.2, -- how thick the timber before a cell that is being dug is
		PropHigh = 2.1,
	},

	-- The levels of the ceiling, shown on the floor from above: from a cool dark for the lowest to a warm light for the highest
	Tint = {
		Colors = { rgb(52, 84, 140), rgb(62, 146, 160), rgb(150, 190, 120), rgb(250, 214, 120) },
		Edges = { rgb(120, 156, 214), rgb(150, 222, 232), rgb(214, 240, 180), rgb(255, 240, 190) },
		Clear = 0.42,
		Most = { Low = 260, Medium = 400, High = 560 } :: { [string]: number }, -- parts
		High = 0.08, -- over the floor
		Line = 0.26,
	},
}

return table.freeze(CavernStyle)
