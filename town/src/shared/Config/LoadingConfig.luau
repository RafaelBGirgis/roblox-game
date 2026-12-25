--!strict
-- The cover over the screen while the golem, its cave and the meadow are still being made (LoadingController).
return table.freeze({
	Least = 1, -- seconds it stays, so that it never only flashes
	-- It never keeps a player out for longer than this, whatever is missing: for the golem and its cave, and for the meadow
	Most = 40,
	MostForWorld = 25,
	Settle = 0.6, -- seconds everything has to be there before it goes
	Fade = 0.5,
	Sets = { "WorldNature", "WorldLand", "WorldMarks", "WorldHome" }, -- what a new golem sees around it
	-- Shown once behind the cover (client/Town/Reveal), in the order in which they are made
	Warm = {
		"Cavern",
		"GolemFieldstoneLight",
		"LandMountains",
		"WorldHome",
		"WorldLand",
		"WorldMarks",
		"WorldNature",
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
