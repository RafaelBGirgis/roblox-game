--!strict
-- The weight of a golem's body: how slowly it gets going, turns and stops, and how it gives under its own steps. Lengths are
-- in units of BodyScale, angles in degrees. Numbers given as a pair are for a small and for a full-grown golem.
local HeftConfig = {
	SmallScale = 4,
	BigScale = 14,

	-- How the player's own golem moves, outside fights and the mine: those are tuned to quick feet
	Move = {
		StartSeconds = { 0.55, 0.95 }, -- from standing to the full pace
		StopSeconds = { 0.35, 0.6 }, -- from the full pace to standing
		Turn = { 210, 130 }, -- degrees a second
		Pivot = 0.12, -- share of the pace that is left while it looks the wrong way
		Breakaway = 0.45, -- the share of its push that it has at first; more comes as it gets going
		StepDip = 0.2, -- share of the pace lost as a foot comes down
		DipSeconds = { 0.22, 0.34 },
		JumpSeconds = { 0.14, 0.24 }, -- it crouches this long before it jumps
	},

	-- How the body gives. Quick: how fast it answers, for a small golem; a big one is slower by the square root of its size.
	Sink = { Quick = 11, Damping = 0.62, Step = 0.11, Land = { 0.22, 0.55 }, Jump = 0.4, Bent = 0.05, Most = 0.75 },
	Sway = { Quick = 8, Damping = 0.8, Aside = 0.09, Roll = 3 }, -- onto the foot that carries it
	Lean = { Quick = 6.5, Damping = 0.42, Degrees = 9, Remember = 0.4, Land = 11, Step = 1.4, Most = 16 },
	Twist = { Quick = 6, Damping = 0.55, Share = 0.09, Most = 11, Roll = 2.5 }, -- the chest follows the hips late
	Arms = { Quick = 9, Drag = 1.5 }, -- hang after the body like stone; Drag is how much more than the chest they swing
	HeadShare = 0.55, -- how much of the chest's lean the head takes back, so that it keeps looking ahead
	LiftFull = 0.3, -- a foot this much higher than the other carries nothing
	FadeSeconds = 0.35, -- into and out of all this, when it sits down or its towns are looked at
}

return table.freeze(HeftConfig)
