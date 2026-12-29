--!strict
-- Travelling to found places, and the map of the world. Studs and seconds; pixels are layout pixels.
local rgb = Color3.fromRGB

local TravelConfig = {
	Gap = 4, -- a golem arrives this far outside the place's own circle, for each unit of its scale: half a body is 1
	-- The camera stands right behind the golem, whose body would hide the place. So it looks past the place, which is then
	-- this many degrees right of the middle of the screen. A golem reaches 19 degrees to each side there, and 28 leaves room
	-- for a place of 26 studs' radius beside the arm at the largest size. More needs a larger Gap: the sine of Aside may be
	-- at most the way from golem to place over the way from camera to golem
	Aside = 28,
	-- Two bodies arriving at one place stay this far apart, for each unit of their scales, plus Room
	BodyShare = 1.1,
	Room = 4,
	Rings = 10, -- circles of spots around a place, one behind the other: so many reach the shore from inside the big lake
	-- If all of them lie far above or below the place, it can't be seen from there (a seat on a summit). Then these are tried,
	-- in place of Gap, where the golem may hide a part of it
	CloseGaps = { 3, 2, 1.3 },
	LevelMost = 60, -- studs up or down that still count as beside the place
	-- What keeps out of cliffs: from fist to fist and from shoulder to shoulder, for each unit of scale. Low things may touch it
	Arms = { Half = 2.2, Heights = { 1.9, 3.6 }, Room = 1 },
	RingStep = 30,
	PlacesOnRing = 16,
	DryAbove = 1.5, -- over the water's surface
	SceneryReach = 45, -- scenery this near to the place can be in the way, for each unit of scale
	SteepMost = 0.55, -- rise over run
	Lift = 1, -- the body is let down onto the ground from here
	ReserveSeconds = 3, -- a place stays taken this long for a body that is on its way

	-- How far outside its own circle a kingdom, or the stair to the Deep, counts as found; Height: up or down
	SiteReach = { Realm = 40, Door = 24, Height = 120 },

	Cooldown = 8, -- after arriving
	FadeSeconds = 0.55, -- the server waits this long, so that the screen is covered when the body jumps
	StreamSeconds = 3, -- longest wait for the land there to reach the player

	-- On the player's side
	Client = {
		FadeIn = 0.4,
		FadeOut = 0.6,
		Settle = 0.45, -- covered after arriving, while the camera finds its place
		BoundSeconds = 1.5, -- after arriving the camera forgets where the golem went; longer than UiConfig.ArriveSeconds
		MostCovered = 7, -- if the server never says that the golem is there
		RegionSeconds = 3,
		RegionPause = 60, -- before the same region is announced again
		RegionSure = 0.8, -- how long a golem has to be in a region before it counts
		RegionLift = 700, -- higher than this is not the overworld
		MoveSeconds = 0.1, -- between two looks at where everybody is, while the map is open
		LookReach = 34, -- pixels: a tap this near to a place tells about it
		MessageSeconds = 5,
	},

	-- The picture of the land: squares of ground, equal neighbours drawn as one
	Map = {
		Columns = 86,
		Rows = 76,
		BudgetSeconds = 0.003, -- of one frame, while the land is measured
		TilesPerFrame = 40,
		StartAfter = 4, -- seconds after joining, when the game is busy enough with itself
		MostTiles = 1150, -- checked by tests/map_ui: more would be slow to draw on phones
		ShadeFrom = 0.1, -- slope across the light from which a hillside is lit or shaded
		RoadStuds = 26,
		RiverStuds = 52,
		Colors = {
			Shoal = rgb(126, 206, 212),
			Grass = rgb(150, 194, 100),
			Fen = rgb(128, 180, 124),
			Rest = rgb(178, 204, 128),
			Dry = rgb(208, 198, 112),
			Forest = rgb(88, 142, 80),
			Mud = rgb(132, 146, 98),
			Sand = rgb(240, 218, 164),
			Red = rgb(214, 134, 88),
			Rock = rgb(160, 150, 146),
			Snow = rgb(246, 249, 255),
		} :: { [string]: Color3 },
		Sea = rgb(84, 172, 202),
		Road = rgb(250, 232, 190),
		Shades = { 0.2, 0, 0.13 }, -- how far towards white for the lit side, and towards ink for the shaded one
	},
}

return table.freeze(TravelConfig)
