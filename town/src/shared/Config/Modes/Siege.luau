--!strict
-- All numbers of the golem siege (Sim/War/SiegeSim). Lengths marked "units" are body units of the colossus: times Scale in studs.
-- The way it should feel: one climbs while another draws the fists; letting go in time matters more than climbing fast.
export type Node = {
	Height: number, -- units over the ground, of a standing colossus
	Ledge: boolean?, -- a climber gets his breath back here
	Stone: string?, -- the glowing stone that can be broken here
	Swat: boolean?, -- its hands get here
	Grab: "Always" | "Stuck" | "Kneels" | nil, -- when somebody on the ground can take hold here
	Side: "Left" | "Right" | nil, -- of its body
}
export type Stone = { Name: string, Health: number, After: number } -- After: how many others have to be broken first

local Siege = {
	-- The colossus
	Kind = "Slate", -- of GolemConfig.Kinds
	Name = "The Slate King",
	Scale = 40, -- 216 studs tall
	Home = table.freeze({ X = 0, Z = 40 }), -- in the Waking Meadow: flat, with nothing in reach of its fists
	Leash = 45, -- studs it goes from there
	Pace = 9, -- studs a second
	TurnSpeed = math.rad(26), -- a second
	SlamRadius = 32, -- studs around the fist
	StompRadius = 48, -- around the foot
	SwatReach = 0.34, -- units along the climb
	StompWithin = 58, -- studs: who is closer than this gets the foot, not the fist
	StuckFor = 2.6, -- seconds a fist stays in the ground
	StuckPerRope = 1, -- and longer for each rope that soldiers hold
	Rest = table.freeze({ 1.5, 2.6 }), -- seconds between two moves
	RestLess = 0.09, -- share of it gone with every broken stone
	RestAsPlayer = 0.6, -- a player who is the colossus chooses faster
	KneelSpare = 2.5, -- seconds of peace while it staggers and goes down
	SquadDamage = 60, -- of a slam or a stomp, on soldiers in the ring

	-- Siegers
	Siegers = 3, -- places; computer players fill what is empty
	Hearts = 3,
	Falls = 10, -- times that all together may be knocked out, less with fewer than two players, see FallsAlone
	FallsAlone = 12,
	OutFor = 6, -- seconds a knocked-out sieger is away
	DownFor = 2.2, -- lies on the ground after a blow or a fall
	SafeFor = 1.6, -- and cannot be hit right after getting up
	HighFall = 1.4, -- units: a fall from higher up costs a heart
	SiegerScale = 6, -- size every sieger's golem is held at
	SiegerPace = 34, -- studs a second, of a computer player on foot
	GrabWithin = 34, -- studs from a foot or a fist to take hold
	ShoutFor = 7, -- seconds the colossus minds who shouted
	ShoutEvery = 9,

	-- Climbing
	Climb = 0.23, -- units a second
	Grip = 100,
	GripMoving = 6.5, -- lost a second
	GripStill = 2,
	GripHammer = 5, -- a blow
	GripLedge = 26, -- won a second on a ledge
	GripShake = 38, -- lost a second while it shakes itself
	GripShakeHeld = 7, -- for somebody who holds on tight
	GripPerRope = 0.12, -- share that a shake is weaker for each held rope
	GripSlam = 30, -- lost by who sits on the arm that comes down
	HammerEvery = 0.6,
	HammerDamage = 10,
	BotDamage = 0.6, -- share of it for computer players: the players' own hammers count most

	Seconds = 420, -- then it walks away

	-- Computer players
	Bot = table.freeze({
		Eyes = table.freeze({ 0.45, 0.95 }), -- seconds before one understands what is coming
		Heeds = 0.85, -- how often he does at all
		RestUntil = 88, -- grip, on a ledge
		LeaveAt = 30, -- grip at which he goes back to a ledge
		Stand = 74, -- studs from the colossus, while drawing its fists
		MindSquads = 0.5, -- how much the colossus minds soldiers beside a golem
	}),

	-- Soldiers hold these. Studs from Home; a fist or a foot in the ring pulls the stake out.
	Ropes = table.freeze({
		{ Id = "RopeNorth", Name = "North rope", X = 0, Z = -96 },
		{ Id = "RopeEast", Name = "East rope", X = 96, Z = 0 },
		{ Id = "RopeSouth", Name = "South rope", X = 0, Z = 96 },
		{ Id = "RopeWest", Name = "West rope", X = -96, Z = 0 },
	}),
	RopeRadius = 20,
	RopeSeconds = 7,

	Coins = table.freeze({ Won = 250, Lost = 60 }),

	Stones = table.freeze({
		KneeL = { Name = "Left knee", Health = 90, After = 0 },
		KneeR = { Name = "Right knee", Health = 90, After = 0 },
		ShoulderL = { Name = "Left shoulder", Health = 120, After = 0 },
		ShoulderR = { Name = "Right shoulder", Health = 120, After = 0 },
		Crown = { Name = "Crown", Health = 170, After = 4 },
	}) :: { [string]: Stone },

	Nodes = table.freeze({
		FootL = { Height = 0.1, Grab = "Always", Side = "Left" },
		FootR = { Height = 0.1, Grab = "Always", Side = "Right" },
		KneeL = { Height = 1, Ledge = true, Stone = "KneeL", Swat = true, Side = "Left" },
		KneeR = { Height = 1, Ledge = true, Stone = "KneeR", Swat = true, Side = "Right" },
		HipL = { Height = 1.6, Swat = true, Grab = "Kneels", Side = "Left" },
		HipR = { Height = 1.6, Swat = true, Grab = "Kneels", Side = "Right" },
		Belt = { Height = 2.15, Ledge = true },
		Nape = { Height = 3.9, Ledge = true },
		Crown = { Height = 5, Ledge = true, Stone = "Crown", Swat = true },
		ShoulderL = { Height = 4.4, Ledge = true, Stone = "ShoulderL", Swat = true, Side = "Left" },
		ShoulderR = { Height = 4.4, Ledge = true, Stone = "ShoulderR", Swat = true, Side = "Right" },
		ElbowL = { Height = 2.65, Swat = true, Side = "Left" },
		ElbowR = { Height = 2.65, Swat = true, Side = "Right" },
		FistL = { Height = 1.3, Grab = "Stuck", Side = "Left" },
		FistR = { Height = 1.3, Grab = "Stuck", Side = "Right" },
	}) :: { [string]: Node },
}

return table.freeze(Siege)
