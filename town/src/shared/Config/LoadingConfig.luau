--!strict
-- The cover over the screen while the golem, its cave and the meadow are still being made (LoadingController).
return table.freeze({
	Least = 1, -- seconds it stays, so that it never only flashes
	-- It never keeps a player out for longer than this, whatever is missing: seconds from the start until it stops waiting for
	-- the far lands, for the meadow, for the first look at every shape, and for anything at all
	MostForFar = 22,
	MostForWorld = 24,
	MostForLook = 32,
	Most = 40,
	Calm = 3, -- seconds at most to wait for a smooth picture in the end
	Fade = 0.5,
	-- On the server (Shared/Models): seconds from the last land mesh until the land is dressed with all of them at once, and
	-- from the start until it is done with those that are there
	HeadStart = 1,
	HoldMost = 20,
	Sets = { "WorldNature", "WorldLand", "WorldMarks", "WorldHome" }, -- what a new golem sees around it
	-- What can be seen from there on the horizon. All of it is made first, with the camera turned to the sky: whatever is in
	-- the picture meanwhile makes the making slower. Then every shape is shown once (client/Town/Reveal).
	Far = {
		"WorldHomeFolk",
		"WorldTrade",
		"WorldRealm",
		"WorldRest",
		"WorldFen",
		"WorldFrostcrown",
		"WorldDowns",
		"WorldElderwood",
		"WorldRedSteps",
		"WorldShallows",
	},
	-- Not drawn in the first picture, but one tap away: shown once as well
	Soon = { "Cavern", "LandMountains" },
	Words = {
		"Waking up your golem...",
		"Stacking the stones...",
		"Watering the moss...",
		"Lighting the heart...",
		"Calling the tiny people...",
	},
	WordSeconds = 3,
})
