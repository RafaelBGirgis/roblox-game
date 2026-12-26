--!strict
-- The golem every player is: an animated R15 body whose own parts are invisible, dressed in stone (Shared/Golem).
export type Kind = {
	Name: string,
	Text: string,
	Stone: Color3,
	Dark: Color3,
	Accent: Color3, -- what grows or lies on it: moss, sand, snow
	Glow: Color3, -- eyes, cracks and heart
	Spot: Color3, -- small things that differ from one golem to the next
	Material: Enum.Material,
	AccentMaterial: Enum.Material,
	UnlockPopulation: number, -- most people the town has ever had
	Order: number,
}

local rgb = Color3.fromRGB
local GolemConfig = {
	Default = "Fieldstone",
	Kinds = {
		Fieldstone = {
			Name = "Fieldstone",
			Text = "Mossy, steady, a little slow to wake.",
			Stone = rgb(218, 188, 150),
			Dark = rgb(116, 110, 104),
			Accent = rgb(100, 171, 47),
			Glow = rgb(255, 196, 92),
			Spot = rgb(222, 88, 70),
			Material = Enum.Material.Slate,
			AccentMaterial = Enum.Material.Grass,
			UnlockPopulation = 0,
			Order = 1,
		},
		Clay = {
			Name = "River Clay",
			Text = "Still has a thumbprint from somewhere.",
			Stone = rgb(196, 122, 86),
			Dark = rgb(150, 86, 62),
			Accent = rgb(232, 190, 130),
			Glow = rgb(120, 226, 214),
			Spot = rgb(58, 132, 158),
			Material = Enum.Material.Sandstone,
			AccentMaterial = Enum.Material.Sand,
			UnlockPopulation = 0,
			Order = 2,
		},
		Slate = {
			Name = "Blue Slate",
			Text = "Came down from the mountain for the view.",
			Stone = rgb(104, 122, 146),
			Dark = rgb(72, 86, 108),
			Accent = rgb(232, 240, 246),
			Glow = rgb(255, 226, 122),
			Spot = rgb(176, 222, 244),
			Material = Enum.Material.Slate,
			AccentMaterial = Enum.Material.Snow,
			UnlockPopulation = 0,
			Order = 3,
		},
		Ember = {
			Name = "Ember Rock",
			Text = "Warm to live on. Do not lick.",
			Stone = rgb(92, 82, 84),
			Dark = rgb(66, 57, 62),
			Accent = rgb(166, 72, 46),
			Glow = rgb(255, 118, 48),
			Spot = rgb(168, 156, 152),
			Material = Enum.Material.Basalt,
			AccentMaterial = Enum.Material.Slate,
			UnlockPopulation = 30,
			Order = 4,
		},
		Crystal = {
			Name = "Rose Quartz",
			Text = "Rings softly when it walks.",
			Stone = rgb(226, 168, 190),
			Dark = rgb(180, 116, 150),
			Accent = rgb(250, 226, 238),
			Glow = rgb(111, 240, 255),
			Spot = rgb(168, 124, 214),
			Material = Enum.Material.Marble,
			AccentMaterial = Enum.Material.Marble,
			UnlockPopulation = 60,
			Order = 5,
		},
	} :: { [string]: Kind },
	-- The chest's stone doors, as `ChestDoor` on the host: 0 shut .. 100 drawn back into the rim of the opening
	-- Kinds that wear the sculpted body (art/golem), and its set of meshes (MeshConfig). Without them they
	-- are put together from the stones of GolemShape like the others.
	Sculpted = {
		Fieldstone = "GolemFieldstone",
		Clay = "GolemClay",
		Slate = "GolemSlate",
		Ember = "GolemEmber",
		Crystal = "GolemCrystal",
	} :: { [string]: string },
	-- Golem<kind>Light, with fewer triangles, is worn on a screen beyond this many studs from the camera for each unit of
	-- body scale, by the quality of the picture. It casts a shadow up to ShadowWithin, likewise.
	LightBeyond = { High = 26, Medium = 0, Low = 0 } :: { [string]: number },
	ShadowWithin = { High = 60, Medium = 30, Low = 0 } :: { [string]: number },
	WearSlack = 1.15, -- a golem goes this much further out before it changes, so that it does not flicker
	SculptedMaterial = Enum.Material.Plaster, -- a little rough, still bright; SmoothPlastic shines like porcelain (seen in Studio)
	-- Parts of a seated, sculpted golem between the camera and an open cave; they are not seen while one looks into it
	SculptedVeils = {
		LeftArm = {
			"LeftUpperLeg",
			"LeftLowerLeg",
			"LeftFoot",
			"LidLeftLeg",
			"MassLeft",
			"MassBelly",
			"CliffLeft",
			"CliffBelly",
		},
		RightArm = {
			"RightUpperLeg",
			"RightLowerLeg",
			"RightFoot",
			"LidRightLeg",
			"MassRight",
			"MassBelly",
			"CliffRight",
			"CliffBelly",
		},
		LeftLeg = { "UpperTorso", "Door", "MassLeft", "MassBelly", "CliffLeft", "CliffBelly" },
		RightLeg = { "UpperTorso", "Door", "MassRight", "MassBelly", "CliffRight", "CliffBelly" },
	} :: { [string]: { string } }, -- the start of a name is enough
	DoorAjar = 100, -- while walking about
	DoorAjarSculpted = 48, -- the same for a sculpted golem: the middle is open, a rim of boulders stays
	DoorSpan = 0.2, -- a sculpted golem's chest opens stone by stone; each takes this share of the way
	DoorOpen = 100, -- while sitting to build
	DoorShut = 0, -- in a fight
	DoorStiffness = 55, -- how eagerly the stone grows, and how much it is slowed down
	DoorDamping = 13,

	-- The heart
	BeatsAtRest = 0.75, -- per second
	BeatsRunning = 2.1,
	BeatSize = 0.18, -- how much it swells
	HeartLight = 0.7, -- brightness in a happy town; more turns the sculpted stones yellow
	HeartRange = 1.9, -- body units its light reaches: the hollow and the rim of its opening

	-- Phones show several full-grown golems at once. Most stones a dressed golem may have, near the camera and far
	-- from it; tests/preview/golem_smoke.luau counts them for every kind.
	Parts = { Near = 98, Far = 56 },
	DetailWithin = 30, -- studs from the camera for each unit of body scale; further away only `Far` stones are shown
	DetailSlack = 1.15, -- and this much further before they go again
	DetailLookSeconds = 1, -- how often a far golem is looked through for stones that arrived late
	ShadowVolume = 0.05, -- cubic body units; smaller stones cast no shadow

	BlinkSeconds = 0.16,
	BlinkEvery = { 2.5, 6.5 },
	SleepyLids = 0.42, -- Old Moss
	AnimateWithin = 640, -- studs from the camera
}

return table.freeze(GolemConfig)
