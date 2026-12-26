--!strict
-- The land of the golem, second version: every district is a grid of small cells. It replaces the fixed plots.
--
-- "Cave" grids are rock seen from the front (or the back): Columns along X, Rows upwards. Cells are "0" rock, "1" dug,
-- "2" dug with a floor at the bottom of the cell; ask Grid.IsDug.
-- "Deck" grids are ground seen from above: Columns along X, Rows along Z from front (-Z) to back. Cells are "." free
-- ground, "r" road, "w" water, "#" kingdom wall, "x" no ground (never changes).
-- A state string has one character per cell; cells count from 1 along X, then the next row.
--
-- "Cavern" grids (CAVERNS.md) take the place of the six caves while `Caverns` is true: floors seen from above, like a
-- deck, with rock "0" around them that is dug into open floor ".". Their numbers stand beside the caves' own below.
--
-- "Storey" grids (STOREYS.md) are there with the caverns only: timber floors over a cavern, cell over cell. "x" no floor
-- there yet, "." floor, "r" road. Their numbers are in StoreyConfig.
local ShelfData = require(script.Parent.ShelfData)
local StoreyConfig = require(script.Parent.StoreyConfig)

export type GridId =
	"Chest"
	| "LeftShoulder"
	| "RightShoulder"
	| "LeftArm"
	| "RightArm"
	| "LeftLeg"
	| "RightLeg"
	| "Skull"
	| "Back"
	| "Crown"
	| "Chest2"
	| "Chest3"
	| "LeftArm2"
	| "RightArm2"
	| "LeftLeg2"
	| "RightLeg2"
	| "Skull2"
	| "LeftCliff1"
	| "LeftCliff2"
	| "LeftCliff3"
	| "RightCliff1"
	| "RightCliff2"
	| "RightCliff3"
	| "BackCliff1"
	| "BackCliff2"
	| "BackCliff3"

-- The switch of CAVERNS.md. The game runs with it on; tests and previews set it themselves, whatever it says here: see
-- "Running with the switch on" there. Keep the line exactly like this, they look for it.
local CAVERNS = true

export type Grid = {
	Name: string,
	Kind: "Cave" | "Deck" | "Cavern" | "Storey",
	BodyPart: string, -- an R15 part
	Center: Vector3, -- body units from the part's centre: caves: the middle of the floor; decks: of the ground (of its
	-- highest step). Of a cavern it tells where its mouth is on the body, as Depth and Faces do: the cavern itself is not there
	Columns: number,
	Rows: number,
	Faces: "Front" | "Back", -- the side a cave is open to; doors on a deck face the nearest road
	Depth: number, -- of a cave's room, in body units
	Shelf: { Rows: number, Drop: number, Out: number }?, -- a deck in steps: after this many rows it goes down and out
	Round: boolean?, -- corners of the deck are "x"
	Land: { { number } }?, -- of a deck whose rim is uneven: the first and the last column of each row; all others are "x"
	People: number, -- how many must live on the golem before it opens; 0 from birth
	Sun: number, -- share of each weather that reaches it
	Rain: number,
	Wind: number,
	Quake: number,
	Hint: string,
	Order: number,
	Over: GridId?, -- of a storey: its cavern
	Storey: number?, -- of a storey: which floor it is, 2 or 3
	Pack: { Part: string, Level: number }?, -- of a shelf in the packed rock: it is there from this level of a part of MassConfig on,
	-- however many people live here
	Roof: number?, -- of a shelf with another one above it: how high a building may be, body units
	Fall: { number }?, -- first and last column of the water that falls down a cliff: there from birth
}

local CELL = 0.046 -- body units, both ways: a cottage of 3 x 3 cells is about 0.14 wide

local v = Vector3.new
-- Behind the head there is a hollow, and at both ends of the first rows the turf of the shoulders hangs down; further out
-- the green thins out unevenly into bare rock
local BackLand: { { number } } = {
	{ 8, 35 },
	{ 8, 35 },
	{ 1, 42 },
	{ 1, 42 },
	{ 1, 42 },
	{ 1, 42 },
	{ 1, 42 },
	{ 1, 42 },
	{ 1, 42 },
	{ 1, 41 },
	{ 2, 39 },
	{ 4, 36 },
	{ 7, 33 },
	{ 8, 16 },
}

local Grids: { [GridId]: Grid } = {
	Chest = {
		Name = "Chest",
		Kind = "Cave",
		BodyPart = "UpperTorso",
		Center = v(0, -1.1, -0.31),
		Columns = 40,
		Rows = 40,
		Faces = "Front",
		Depth = 1.28,
		People = 0,
		Sun = 0,
		Rain = 0,
		Wind = 0,
		Quake = 0.5,
		Hint = "Dig your own caves, right beside your heart.",
		Order = 1,
	},
	LeftShoulder = {
		Name = "Left Shoulder",
		Kind = "Deck",
		BodyPart = "UpperTorso",
		Center = v(-1.44, 1.43, 0),
		Columns = 30,
		Rows = 34,
		Faces = "Front",
		Depth = 0,
		People = 0,
		Sun = 1,
		Rain = 1,
		Wind = 0.7,
		Quake = 1,
		Hint = "Sunny and open. Good for fields.",
		Order = 2,
	},
	RightShoulder = {
		Name = "Right Shoulder",
		Kind = "Deck",
		BodyPart = "UpperTorso",
		Center = v(1.44, 1.43, 0),
		Columns = 30,
		Rows = 34,
		Faces = "Front",
		Depth = 0,
		People = 30,
		Sun = 1,
		Rain = 1,
		Wind = 0.7,
		Quake = 1,
		Hint = "Sunny and open. Good for fields.",
		Order = 3,
	},
	LeftArm = {
		Name = "Left Arm",
		Kind = "Cave",
		BodyPart = "LeftLowerArm",
		Center = v(-0.24, -0.48, -0.18),
		Columns = 18,
		Rows = 14,
		Faces = "Front",
		Depth = 0.6,
		People = 45,
		Sun = 0,
		Rain = 0,
		Wind = 0,
		Quake = 0.7,
		Hint = "Swings when you walk. Rich in ore.",
		Order = 4,
	},
	RightArm = {
		Name = "Right Arm",
		Kind = "Cave",
		BodyPart = "RightLowerArm",
		Center = v(0.24, -0.48, -0.18),
		Columns = 18,
		Rows = 14,
		Faces = "Front",
		Depth = 0.6,
		People = 70,
		Sun = 0,
		Rain = 0,
		Wind = 0,
		Quake = 0.7,
		Hint = "Swings when you walk. Rich in ore.",
		Order = 5,
	},
	Back = { -- the green top of his round back, behind the head and the shoulders
		Name = "Golem's Back", -- "Back" alone reads like a key that leads back
		Kind = "Deck",
		BodyPart = "UpperTorso",
		Center = v(0, 0.7, 1.122),
		Columns = 42,
		Rows = 14,
		Land = BackLand,
		Faces = "Back",
		Depth = 0,
		People = 100,
		Sun = 0.5,
		Rain = 0.5,
		Wind = 0.2,
		Quake = 0.4,
		Hint = "A sheltered slope behind your shoulders.",
		Order = 6,
	},
	LeftLeg = {
		Name = "Left Leg",
		Kind = "Cave",
		BodyPart = "LeftLowerLeg",
		Center = v(-0.07, -0.41, -0.27),
		Columns = 18,
		Rows = 12,
		Faces = "Front",
		Depth = 0.44,
		People = 220,
		Sun = 0,
		Rain = 0,
		Wind = 0,
		Quake = 1.3,
		Hint = "Deep and old. Stone and coal lie here.",
		Order = 7,
	},
	RightLeg = {
		Name = "Right Leg",
		Kind = "Cave",
		BodyPart = "RightLowerLeg",
		Center = v(0.07, -0.41, -0.27),
		Columns = 18,
		Rows = 12,
		Faces = "Front",
		Depth = 0.44,
		People = 280,
		Sun = 0,
		Rain = 0,
		Wind = 0,
		Quake = 1.3,
		Hint = "Deep and old. Stone and coal lie here.",
		Order = 8,
	},
	Skull = {
		Name = "Skull",
		Kind = "Cave",
		BodyPart = "Head",
		Center = v(0, -0.4, 0.25),
		Columns = 22,
		Rows = 20,
		Faces = "Back",
		Depth = 0.6,
		People = 120,
		Sun = 0,
		Rain = 0,
		Wind = 0,
		Quake = 0.6,
		Hint = "Behind your eyes. Ideas echo in here.",
		Order = 9,
	},
	Crown = {
		Name = "Crown",
		Kind = "Deck",
		BodyPart = "Head",
		Center = v(0, 0.66, 0),
		Columns = 34,
		Rows = 34,
		Faces = "Front",
		Depth = 0,
		Round = true,
		People = 150,
		Sun = 1,
		Rain = 1.2,
		Wind = 1.5,
		Quake = 0.8,
		Hint = "The top of your world. Fit for a castle.",
		Order = 10,
	},
}

-- Caverns: the same six districts as wide floors. Everything not named here is as in the cave above; Center, Depth and
-- Faces then only say where the mouth shows on the body.
local CavernSizes: { [GridId]: { Columns: number, Rows: number } } = {
	Chest = { Columns = 48, Rows = 44 },
	LeftArm = { Columns = 22, Rows = 36 },
	RightArm = { Columns = 22, Rows = 36 },
	LeftLeg = { Columns = 22, Rows = 36 },
	RightLeg = { Columns = 22, Rows = 36 },
	Skull = { Columns = 32, Rows = 30 },
}
local Caves: { [GridId]: Grid } = {} -- the six as caves, whatever the switch says: what shows of them on the body
for id, grid in Grids do
	if grid.Kind == "Cave" then
		Caves[id] = grid
	end
end
if CAVERNS then
	for id, size in CavernSizes do
		local cavern = table.clone(Grids[id])
		cavern.Kind = "Cavern"
		cavern.Columns, cavern.Rows = size.Columns, size.Rows
		cavern.Center = Vector3.zero -- its places are measured from the middle of its own floor (Grid.Place)
		Grids[id] = cavern
	end
	for id, storey in StoreyConfig.Storeys do
		local over = storey.Over :: GridId
		local grid = table.clone(Grids[over])
		grid.Kind = "Storey"
		grid.Name, grid.Order = storey.Name, storey.Order
		grid.Over, grid.Storey = over, storey.Storey
		grid.Hint = "A timber floor over your cavern. Stairs lead up to it."
		Grids[id :: GridId] = grid
	end
end

-- Shelves: land for towns on the cliffs of packed rock (Config/MassConfig), three on each arm and three down the back. Their
-- places come from art/golem/shelves.py, which makes their rock as well
local SHELF_LEVELS = { 2, 5, 8 } -- of rock on the part, from the uppermost shelf down
local HasShelves: { [string]: boolean } = {} -- parts of MassConfig
-- What is too tall to stand on a shelf with another one above it (`Roof`): tests/shelf_test measures the models
local TooTall: { [string]: boolean } = { Keep = true }
local SHELF_NAMES = { "Upper", "Middle", "Lower" }
for _, side in
	{
		{ Name = "Left Cliff", Id = "LeftCliff", Part = "LeftArm", On = "LeftLowerArm", Order = 20 },
		{ Name = "Right Cliff", Id = "RightCliff", Part = "RightArm", On = "RightLowerArm", Order = 23 },
		{ Name = "Back Cliff", Id = "BackCliff", Part = "Back", On = "UpperTorso", Order = 26 },
	}
do
	HasShelves[side.Part] = true
	for index, level in SHELF_LEVELS do
		local shelf = ShelfData[side.Part .. index]
		Grids[(side.Id .. index) :: GridId] = {
			Name = `{SHELF_NAMES[index]} {side.Name}`,
			Kind = "Deck",
			BodyPart = side.On,
			Center = shelf.Center,
			Columns = shelf.Columns,
			Rows = shelf.Rows,
			Land = shelf.Land,
			Faces = if side.Part == "Back" then "Back" else "Front",
			Depth = 0,
			People = 0,
			Pack = { Part = side.Part, Level = level },
			Roof = if index > 1 then 0.34 else nil,
			Fall = shelf.Fall,
			Sun = 0.8,
			Rain = 0.7,
			Wind = 0.8,
			Quake = 1,
			Hint = "A shelf in your packed rock. Room for a cliffside town.",
			Order = side.Order + index - 1,
		}
	end
end

-- Ways between districts. Both cells are always open ground ("1" or road) and nothing is built on them. A district is
-- part of the town once its way is reached by road or tunnel. Caves: column, row. Decks: column, row.
export type Way = {
	A: GridId,
	ColumnA: number,
	RowA: number,
	B: GridId,
	ColumnB: number,
	RowB: number,
	-- Stairs in the middle of a cavern, from A up to the storey B: no door, and until that storey is open A's end is ground
	-- like any other (STOREYS.md)
	Stairs: boolean?,
}
local Ways: { Way } = {
	{ A = "Chest", ColumnA = 1, RowA = 36, B = "LeftShoulder", ColumnB = 25, RowB = 18 },
	{ A = "Chest", ColumnA = 40, RowA = 36, B = "RightShoulder", ColumnB = 6, RowB = 18 },
	{ A = "LeftShoulder", ColumnA = 4, RowA = 18, B = "LeftArm", ColumnB = 10, RowB = 14 },
	{ A = "RightShoulder", ColumnA = 27, RowA = 18, B = "RightArm", ColumnB = 9, RowB = 14 },
	{ A = "Chest", ColumnA = 20, RowA = 20, B = "Back", ColumnB = 22, RowB = 8 },
	{ A = "Chest", ColumnA = 10, RowA = 1, B = "LeftLeg", ColumnB = 10, RowB = 12 },
	{ A = "Chest", ColumnA = 31, RowA = 1, B = "RightLeg", ColumnB = 9, RowB = 12 },
	{ A = "Chest", ColumnA = 20, RowA = 40, B = "Skull", ColumnB = 12, RowB = 1 },
	{ A = "Skull", ColumnA = 12, RowA = 20, B = "Crown", ColumnB = 18, RowB = 28 },
}
-- The same neighbours for caverns, and the same cells on the decks. Every cavern has its mouth in the middle of its front
-- edge (row 1); the chest's leads to the left shoulder. The chest has more doors: in its right side to the right
-- shoulder (and so to the right arm), in its left side to the back, at the back corners to the legs, and stairs in the
-- middle of the back up into the skull. A way's cell in a cavern is a road.
local CavernWays: { Way } = {
	{ A = "Chest", ColumnA = 24, RowA = 1, B = "LeftShoulder", ColumnB = 25, RowB = 18 },
	{ A = "Chest", ColumnA = 48, RowA = 22, B = "RightShoulder", ColumnB = 6, RowB = 18 },
	{ A = "LeftShoulder", ColumnA = 4, RowA = 18, B = "LeftArm", ColumnB = 11, RowB = 1 },
	{ A = "RightShoulder", ColumnA = 27, RowA = 18, B = "RightArm", ColumnB = 11, RowB = 1 },
	{ A = "Chest", ColumnA = 1, RowA = 22, B = "Back", ColumnB = 22, RowB = 8 },
	{ A = "Chest", ColumnA = 2, RowA = 44, B = "LeftLeg", ColumnB = 11, RowB = 1 },
	{ A = "Chest", ColumnA = 47, RowA = 44, B = "RightLeg", ColumnB = 11, RowB = 1 },
	{ A = "Chest", ColumnA = 24, RowA = 44, B = "Skull", ColumnB = 16, RowB = 1 },
	{ A = "Skull", ColumnA = 16, RowA = 30, B = "Crown", ColumnB = 18, RowB = 28 },
}
if CAVERNS then
	local stairs: { Way } = {}
	for id, storey in StoreyConfig.Storeys do
		local at = storey.Stairs
		table.insert(stairs, {
			A = at.From :: GridId,
			ColumnA = at.Column,
			RowA = at.Row,
			B = id :: GridId,
			ColumnB = at.Column,
			RowB = at.Row,
			Stairs = true,
		})
	end
	table.sort(stairs, function(a: Way, b: Way): boolean
		return Grids[a.B].Order < Grids[b.B].Order
	end)
	table.move(stairs, 1, #stairs, #CavernWays + 1, CavernWays)
end

-- How the golem opens for a cave in a limb or the skull (the chest has its own doors). tests/grid_fit checks these numbers
-- with every kind of golem in every pose.
--   * Stones held by the grid's BodyPart are hidden when Grid.Hides says so: they lie in the room or before its opening.
--     Grid.Cut gives the pieces that stay of them behind the room, so the other side of the limb and the face do not change.
--   * Rock takes the place of the rest: walls, floor, roof and back between the room that Grid.Room gives and the box from
--     Low to High (body units from the BodyPart's centre). It is no bigger than the limb's own stones, and reaches as far
--     down as they do: a forearm is long, so the floor under its cave is thick.
--   * Moves are stones of other body parts that would reach into the room, written for the right side as in GolemShape
--     (those on UpperTorso as they stand there). `Kind` keeps a move to one kind of stone. `From` tells stones of one name apart. Without a Size the stone is
--     hidden while the cave is open; the others look the same while the limb is closed and can be set for good.
--   * DoorLow does the same for GolemShape.Door.Low.
--   * Door: the stone of the open chest door that waits low on this side lies on a seated golem's shin, before the
--     opening: it is not shown while the cave is open.
export type Move = { Kind: string?, On: string, Name: string, From: Vector3?, At: Vector3?, Size: Vector3? }
export type Shell = { Low: Vector3, High: Vector3, Moves: { Move }, Door: boolean? }
-- A bent elbow brings the cave up against the front of the upper arm: that draws back. Clay's is round
local ELBOW: { Move } = {
	{ Kind = "Clay", On = "RightUpperArm", Name = "Arm", At = v(0.3, 0.011, 0.16), Size = v(0.56, 0.68, 0.68) },
}
for _, kind in { "Fieldstone", "Slate", "Ember", "Crystal" } do
	local move: Move =
		{ Kind = kind, On = "RightUpperArm", Name = "Arm", At = v(0.3, 0.011, 0.15), Size = v(1.06, 0.56, 0.7) }
	table.insert(ELBOW, move)
end
local KNEE: { Move } = {
	{ On = "RightUpperLeg", Name = "Thigh", At = v(0.04, -0.14, 0.225), Size = v(1.0, 0.94, 0.53) },
}
-- Lifted to sit, the shins come up against the lower corners of the chest. A seated golem's shin is looked into from
-- above, so nothing of the chest may hang over its room either: both stones of the corner are hidden, none is moved
local function knee(...: Move): { Move }
	local moves = table.clone(KNEE)
	for _, move in { ... } do
		table.insert(moves, move)
	end
	return moves
end
local LEFT_KNEE = knee(
	{ On = "UpperTorso", Name = "Rim", From = v(-0.8, -1.1, -1.12) },
	{ On = "UpperTorso", Name = "Rim", From = v(-1.03, -0.56, -1.07) }
)
local RIGHT_KNEE = knee(
	{ On = "UpperTorso", Name = "Rim", From = v(0.84, -1.08, -1.13) },
	{ On = "UpperTorso", Name = "Rim", From = v(1.04, -0.46, -1.09) }
)
local Shells: { [GridId]: Shell } = {
	LeftArm = { Low = v(-0.84, -0.9, -0.52), High = v(0.28, 0.34, 0.18), Moves = ELBOW },
	RightArm = { Low = v(-0.28, -0.9, -0.52), High = v(0.84, 0.34, 0.18), Moves = ELBOW },
	LeftLeg = { Low = v(-0.65, -0.64, -0.53), High = v(0.47, 0.18, 0.01), Moves = LEFT_KNEE, Door = true },
	RightLeg = { Low = v(-0.47, -0.64, -0.53), High = v(0.65, 0.18, 0.01), Moves = RIGHT_KNEE, Door = true },
	Skull = { Low = v(-0.62, -0.58, -0.11), High = v(0.62, 0.58, 0.57), Moves = {} },
}

-- The hollow around the heart: open from birth, never filled, nothing is built in it.
local Heart: { Grid: GridId, Left: number, Right: number, Bottom: number, Top: number } =
	{ Grid = "Chest", Left = 17, Right = 24, Bottom = 29, Top = 36 }

-- In a cavern it lies in the middle of the chest's floor: 8 x 8 cells, Bottom the front row and Top the back one
local CavernHeart: typeof(Heart) = { Grid = "Chest", Left = 21, Right = 28, Bottom = 19, Top = 26 }

-- The round cave a new golem starts with, around the heart: half its width, its middle row, half its height
local Start = { Across = 10, Row = 32, Up = 5.2 }
-- The round cavern a new golem starts with: a ring of floor around the heart's hollow. Half its width and half its depth
-- in cells, around the row in the middle of the hollow.
local CavernStart: typeof(Start) = { Across = 6.5, Row = 22.5, Up = 6.5 }

-- Open from birth as well, so that a new golem can build outside before anything is dug: a tunnel from the first cave to the
-- left shoulder, and the beginning of a street there
local Paths: { { Grid: GridId, Left: number, Right: number, Bottom: number, Top: number } } = {
	{ Grid = "Chest", Left = 1, Right = 16, Bottom = 36, Top = 37 },
	{ Grid = "LeftShoulder", Left = 16, Right = 25, Bottom = 18, Top = 18 },
}
-- With caverns: a road from the hollow to the mouth in the front edge, and the same street on the shoulder
local CavernPaths: typeof(Paths) = {
	{ Grid = "Chest", Left = 24, Right = 24, Bottom = 1, Top = 18 },
	{ Grid = "LeftShoulder", Left = 16, Right = 25, Bottom = 18, Top = 18 },
}

-- Small hills on a level deck, the same on every golem: none now that every deck is a slope. Nothing but water is forbidden on them: a building stands as high as
-- its middle cell, on a stone base. Column and Row are the middle of a hill, Wide and Deep how far it reaches from there
-- (cells), Up its height in body units. Where two meet, the higher one shows. Grid.Rise tells the height anywhere.
-- Between the hills of a deck valleys lead to its rim, wide enough for a river; tests/grid_test checks that.
-- A rocky hill has steeper sides, and rock shows on them.
export type Hill = { Column: number, Row: number, Wide: number, Deep: number, Up: number, Rocky: boolean? }
-- A hill is the cap of a flattened ball that is this much wider than what shows of it
local HillWider = { Gentle = 1.05, Rocky = 1.02 }
local Hills: { [GridId]: { Hill } } = {}

-- The shoulders, the crown and the back are each ONE mountain, one smooth uneven slope: highest near the middle, running out near
-- the rim in spurs and hollows. Column and Row are its middle (cells). Tiers are the outlines that give it its shape, from the foot to the summit:
-- Wide and Deep how far one reaches from the middle (cells), Up how high the ground lies inside it, over the flat ground
-- (body units). An outline is |x / Wide| ^ Power + |z / Deep| ^ Power = 1, where the radius swells and shrinks by the Waves
-- with the angle (Grid.Spur), so that no outline is a circle. The ground runs straight from outline to outline and is then rounded: a
-- table of heights at the middles of cells, bilinear in between (Grid.Rise). There are no steps. Only a tier marked Level is
-- exactly level, and the slopes run up to it. Which tier a cell belongs to (Grid.Tier) is for planning streets and rings.
-- Nothing is forbidden on a mountain that is allowed on flat ground; a building stands at the height of its highest cell
-- (Grid.Stand). tests/grid_test checks that the slope is smooth and without hollows, tests/grid_fit that roofs up there stay
-- clear of the head and the arms.
export type Tier = {
	Wide: number,
	Deep: number,
	Up: number,
	X: number, -- its middle, from the mountain's
	Z: number,
	Swing: number, -- how much of the spurs and hollows it follows
	Level: boolean?,
}
-- Spurs and hollows: Count of them on the way round, Size cells out and in, turned by Turn
export type Wave = { Count: number, Size: number, Turn: number }
export type Mountain = {
	Column: number,
	Row: number,
	Mirror: boolean?,
	Waves: { Wave },
	Twist: number, -- by how much a spur winds from tier to tier
	Tiers: { Tier },
}
local function tier(wide: number, deep: number, up: number, x: number, z: number, swing: number, level: boolean?): Tier
	return { Wide = wide, Deep = deep, Up = up, X = x, Z = z, Swing = swing, Level = level }
end
local function wave(count: number, size: number, turn: number): Wave
	return { Count = count, Size = size, Turn = turn }
end
local MountainPower = 2.2
-- Ground under a building that differs by less than this counts as level (Grid.Foot): the Keep on the summit needs no base
local LevelWithin = 0.01
-- Seven outlines each, about a cell and a half apart. From one cell to the next the shoulders climb at most 0.039; the
-- crown up to 0.073 where the slope comes up to its level ring, and less elsewhere.
-- The shoulders' middle lies a cell nearer the neck, so that the way to the arm (column 4) comes out on flat ground
local SHOULDER: { Tier } = {
	tier(14.0, 16.6, 0.05, 0.0, 0.0, 0.3),
	tier(11.6, 14.0, 0.11, 0.2, 0.3, 0.75),
	tier(9.4, 11.6, 0.18, 0.4, 0.7, 1.0),
	tier(7.4, 9.4, 0.25, 0.6, 1.1, 1.0),
	tier(5.6, 7.2, 0.32, 0.9, 1.6, 0.85),
	tier(3.9, 5.0, 0.39, 1.2, 2.0, 0.6),
	tier(2.3, 2.9, 0.45, 1.4, 2.3, 0.3),
}
local SPURS: { Wave } = { wave(2, 0.6, 0.9), wave(3, 1.4, 2.2), wave(5, 1.15, 0.4), wave(8, 0.3, 1.0) }
local Mountains: { [GridId]: Mountain } = {
	LeftShoulder = { Column = 16, Row = 17.5, Waves = SPURS, Twist = 0.25, Tiers = SHOULDER },
	-- The left one seen in a mirror
	RightShoulder = { Column = 15, Row = 17.5, Mirror = true, Waves = SPURS, Twist = 0.25, Tiers = SHOULDER },
	-- His back falls away from the shoulders outwards: only the outer side of a broad mountain, whose summit would lie
	-- where his head is
	Back = {
		Column = 21.5,
		Row = -1,
		Waves = { wave(3, 0.5, 0.4), wave(5, 0.65, 1.7), wave(8, 0.35, 0.3) },
		Twist = 0.35,
		Tiers = {
			tier(35, 15.6, 0.08, 0, 0, 0.8),
			tier(34, 13.5, 0.2, 0, 0, 0.8),
			tier(33, 11.6, 0.32, 0, 0, 0.8),
			tier(32, 9.6, 0.42, 0, 0, 0.8),
			tier(31, 7, 0.51, 0, 0, 0.6),
			tier(30, 4, 0.58, 0, 0, 0.4),
		},
	},
	-- For a castle on the summit; the fourth tier is wide and level, for a wall and a closed moat (KingdomPlans). The
	-- summit lies towards the face, so that the meadow round it is broad behind and narrow in front
	Crown = {
		Column = 17.5,
		Row = 17.5,
		Waves = { wave(2, 0.65, 0.5), wave(3, 0.8, 1.1), wave(5, 0.4, 2.6) },
		Twist = 0,
		Tiers = {
			tier(16.4, 16.4, 0.05, 0, 0, 0.3),
			tier(14.7, 14.7, 0.13, 0, 0, 0.65),
			tier(13.0, 13.0, 0.20, 0, 0, 0.9),
			tier(11.4, 11.4, 0.264, 0, 0, 1, true),
			tier(8.8, 8.8, 0.30, -0.1, -0.3, 1),
			tier(7.6, 7.6, 0.36, -0.3, -0.6, 0.7),
			tier(6.3, 6.3, 0.43, -0.5, -0.9, 0.2),
		},
	},
}
-- The ground of a shelf climbs a little from its lip to the rock behind it, all the way round the limb
local SHELF_SLOPE = { 0.02, 0.045, 0.07 }
local SHELF_WAVES: { Wave } = { wave(7, 0.5, 0.3), wave(11, 0.3, 1.1) }
for id, grid in Grids do
	if grid.Pack then
		local shelf = ShelfData[grid.Pack.Part .. string.sub(id, -1)]
		local tiers: { Tier } = {}
		for index, up in SHELF_SLOPE do
			local far = shelf.Lip + (shelf.Wall - shelf.Lip) * index / (#SHELF_SLOPE + 1)
			table.insert(tiers, tier(far, far, up, 0, 0, 1))
		end
		Mountains[id] = {
			Column = shelf.Axis.Column,
			Row = shelf.Axis.Row,
			Mirror = grid.Pack.Part == "RightArm" or nil,
			Waves = SHELF_WAVES,
			Twist = 0.3,
			Tiers = tiers,
		}
	end
end

-- On the Back's hills water stays in the valleys: a cell may be painted with it where the ground of every hill, its foot
-- under the meadow included (Grid.Skin), lies lower than this. Under a river's surface (LandStyle.WaterTop), so that no
-- hill shows in the water. On a mountain it may lie anywhere: it runs down the slope, and stands level on level ground.
local HillFoot = -0.024

-- How often each find of SecretConfig lies in a cell of rock
export type Secret = "Ore" | "Spring" | "Fossil" | "Crystal" | "Timber"
type Chance = { Id: Secret, Share: number }
local function buried(ore: number, spring: number, timber: number, crystal: number, fossil: number): { Chance }
	return {
		{ Id = "Ore" :: Secret, Share = ore },
		{ Id = "Spring" :: Secret, Share = spring },
		{ Id = "Timber" :: Secret, Share = timber },
		{ Id = "Crystal" :: Secret, Share = crystal },
		{ Id = "Fossil" :: Secret, Share = fossil },
	}
end
local ARM, LEG = buried(0.09, 0.02, 0.02, 0.02, 0.01), buried(0.05, 0.04, 0.02, 0.02, 0.03)
local Secrets: { [GridId]: { Chance } } = {
	Chest = buried(0.04, 0.025, 0.025, 0.015, 0.01),
	LeftArm = ARM,
	RightArm = ARM,
	LeftLeg = LEG,
	RightLeg = LEG,
	Skull = buried(0.02, 0.02, 0.03, 0.05, 0.03),
}

return table.freeze({
	Cell = CELL,
	Caverns = CAVERNS,
	Grids = table.freeze(Grids),
	Caves = table.freeze(Caves),
	HasShelves = table.freeze(HasShelves),
	TooTall = table.freeze(TooTall),
	CavernSizes = table.freeze(CavernSizes),
	Ways = table.freeze(if CAVERNS then CavernWays else Ways),
	Shells = table.freeze(Shells),
	DoorLow = v(1.06, -0.55, -1.08),
	Heart = table.freeze(if CAVERNS then CavernHeart else Heart),
	Start = table.freeze(if CAVERNS then CavernStart else Start),
	Paths = table.freeze(if CAVERNS then CavernPaths else Paths),
	Hills = table.freeze(Hills),
	Mountains = table.freeze(Mountains),
	MountainPower = MountainPower,
	LevelWithin = LevelWithin,
	HillFoot = HillFoot,
	HillWider = table.freeze(HillWider),
	Secrets = table.freeze(Secrets),
})
