--!strict
-- How fights in the mine are seen and felt on the screen: the camera, the hero's blows, and what a hit does. None of it
-- changes who wins. Lengths are studs, times seconds, turns degrees.
export type Blow = {
	Seconds: number, -- all of it; the blow lands after `Lands`
	Lands: number,
	-- The right arm, the body's turn and its lean, at the wind-up and at the end of the swing
	Arm: { number },
	Aside: { number }, -- of the arm, to the outside
	Turn: { number },
	Lean: { number },
	Left: number, -- the other arm goes along by this much
	Arc: { From: number, To: number, Reach: number, High: number }, -- the bright trace of it, round the hero
}

local Blows: { Blow } = {
	-- From the right to the left
	{
		Seconds = 0.36,
		Lands = 0.12,
		Arm = { 70, 78 },
		Aside = { 70, -35 },
		Turn = { -42, 48 },
		Lean = { 4, -10 },
		Left = -30,
		Arc = { From = 75, To = -70, Reach = 15, High = 7 },
	},
	-- And back
	{
		Seconds = 0.36,
		Lands = 0.12,
		Arm = { 82, 70 },
		Aside = { -40, 75 },
		Turn = { 48, -44 },
		Lean = { 2, -8 },
		Left = 25,
		Arc = { From = -75, To = 70, Reach = 15, High = 8 },
	},
	-- Over the head and down, with all the weight
	{
		Seconds = 0.52,
		Lands = 0.17,
		Arm = { 175, 20 },
		Aside = { 5, 0 },
		Turn = { -14, 6 },
		Lean = { 16, -26 },
		Left = 60,
		Arc = { From = 100, To = -100, Reach = 20, High = 2 },
	},
}

return table.freeze({
	Camera = table.freeze({
		Far = 56,
		Upright = 1.3, -- so many times further on a screen that is higher than wide
		Zoom = { 0.7, 1.35 }, -- the player's own
		Pitch = { 24, 62 }, -- looking down
		First = 36,
		Top = 70, -- studs over the hero it never rises above: there is a roof
		High = 9, -- above the hero's feet: what the camera looks at
		Follow = 11, -- how fast it goes after the hero, and after everything else
		Drift = 3.5,
		-- It leans towards those that attack, never so far that the hero leaves the middle of the screen
		Fight = { Within = 60, Most = 9 },
		Guardian = { Within = 120, Most = 17, Further = 1.22 },
		-- Its head stays below the panels at the top: for that the camera rises, and then goes further away, as long as the
		-- hero's feet are not lower than this share of the screen. Air: the share left over its
		-- head. Rears: so much taller it gets when it lifts its arms
		Fit = { Furthest = 1.95, Low = 0.18, Air = 0.02, Rears = 1.12 },
		ShowSeconds = 1.7, -- it looks at a guardian that wakes, falls or grows furious
		ShowHigher = 16, -- over its middle, so that its face is below its name
		ShowShare = 0.72, -- of the way there
		ShakeSeconds = 0.32,
		ShakeStuds = 1.5,
		Cut = { Every = 0.05, Margin = 5, Speed = 7, High = 15, Within = 120 }, -- what stands in the way becomes see-through
	}),
	MarkHigh = 0.6, -- of a warning over the ground: some guardians stand in shallow water
	-- What a hero who has come far glows in (DeepLegend). Strong colours: neon makes pale ones white
	Legend = table.freeze({
		Fieldstone = Color3.fromRGB(70, 200, 60),
		Clay = Color3.fromRGB(255, 120, 20),
		Slate = Color3.fromRGB(30, 110, 255),
		Ember = Color3.fromRGB(255, 50, 10),
		Crystal = Color3.fromRGB(180, 50, 255),
	} :: { [string]: Color3 }),
	Blows = table.freeze(Blows),
	Lunge = 26, -- studs a second that a hero goes into a blow
	-- For so long the one who strikes and the one who is struck stand still. The game itself does not
	Stop = table.freeze({ Small = 0.045, Big = 0.1 }),
	-- How far a creature gives way on the screen, how it is squeezed, and how long it takes
	Reel = table.freeze({ Small = 2.2, Big = 5, Squeeze = 0.22, Seconds = 0.26 }),
	Fall = table.freeze({ Push = { 26, 58 } }), -- pieces fly the way of the blow
})
