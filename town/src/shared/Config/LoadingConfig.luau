--!strict
-- The cover over the screen while the golem, its cave and the meadow are still being made (LoadingController).
return table.freeze({
	Least = 1, -- seconds it stays, so that it never only flashes
	-- It never keeps a player out for longer than this, whatever is missing: seconds from the start until it stops waiting for
	-- the far lands, for the meadow, for the first look at every shape, and for anything at all
	MostForFar = 22,
	MostForWorld = 24,
	MostForLook = 38,
	Most = 40,
	Calm = 3, -- seconds at most to wait for a smooth picture in the end
	Fade = 0.5,
	-- The land's shapes come into the world behind the cover. It is over when so many frames in a row were quick, not before
	-- LookLeast seconds. LookSeconds is what the bar reckons with.
	LookLeast = 1,
	LookFrames = 30,
	LookSeconds = 20,
	-- On the server (Shared/Models): seconds from the start until the land is dressed with those meshes that are there, if some
	-- are missing, and between two looks at what the golems see by now
	HoldMost = 20,
	DressEvery = 0.5,
	DressNew = 4, -- shapes at most that are new to the picture in each of these looks: Windows takes in about ten a second
	DressAtOnce = 200, -- studs: this near to a new golem, or to where one teleports, nothing waits for its turn
	Sets = { "WorldNature", "WorldLand", "WorldMarks", "WorldHome" }, -- what a new golem sees around it
	-- What can be seen from there on the horizon. All of it is made first, with the camera turned to the sky: whatever is in
	-- the picture meanwhile makes the making slower. Then the server dresses what is near, and bit by bit what is further away
	-- (Shared/Models).
	Far = {
		"WorldHomeFolk",
		"WorldTrade",
		"WorldArmy",
		"WorldRealm",
		"WorldRest",
		"WorldFen",
		"WorldFrostcrown",
		"WorldDowns",
		"WorldElderwood",
		"WorldRedSteps",
		"WorldShallows",
	},
	Words = {
		"Waking up your golem...",
		"Stacking the stones...",
		"Watering the moss...",
		"Lighting the heart...",
		"Calling the tiny people...",
	},
	WordSeconds = 3,
})
