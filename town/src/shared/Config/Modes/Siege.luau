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

local FieldConfig = require(script.Parent.Parent.FieldConfig)

local Siege = {
	-- The colossus
	Kind = "Slate", -- of GolemConfig.Kinds
	Name = "The Slate King",
	Scale = 40, -- 216 studs tall
	Home = FieldConfig.Middle, -- it stands in the middle of the battlefield
	Land = "Home", -- what the battlefield looks like: the Waking Meadow
	Flat = 300, -- studs round Home that are level and empty: the camp, and room for the giant to fall
	Leash = 25, -- studs it goes from there
	Pace = 9, -- studs a second
	TurnSpeed = math.rad(26), -- a second
	SlamRadius = 32, -- studs around the fist
	StompRadius = 48, -- around the foot
	SwatReach = 0.34, -- units along the climb
	StompWithin = 58, -- studs: who is closer than this gets the foot, not the fist
	StuckFor = 3.2, -- seconds a fist stays in the ground
	StuckPerRope = 1, -- and longer for each rope that soldiers hold
	Rest = table.freeze({ 1, 1.9 }), -- seconds between two moves
	RestLess = 0.12, -- share of it gone with every broken stone
	ShakeEvery = 7.5, -- seconds from one shake to the next, when the computer plays it: time to climb and to hammer
	RestAsPlayer = 0.6, -- a player who is the colossus chooses faster
	KneelSpare = 2.5, -- seconds of peace while it staggers and goes down
	SquadsWait = 165, -- studs from it: soldiers who only follow their golem come no nearer, out of reach of its fists
	SquadsRound = 0.6, -- radians: so far round it they go in one stretch when their golem has changed sides
	SquadDamage = 60, -- of a slam or a stomp, on soldiers in the ring

	-- Siegers
	Siegers = 3, -- places; computer players fill what is empty
	Hearts = 3,
	Falls = 4, -- times that all together may be knocked out, see FallsAlone
	FallsAlone = 4, -- helpers do not count then
	OutFor = 6, -- seconds a knocked-out sieger is away
	DownFor = 2.2, -- lies on the ground after a blow or a fall
	SafeFor = 1.6, -- and cannot be hit right after getting up
	HighFall = 1.4, -- units: a fall from higher up costs a heart
	ChangeWithin = 25, -- seconds in which a player may still become the colossus when others are there
	Camp = 185, -- studs from Home, before its face: where they begin
	SiegerScale = 6, -- size every sieger's golem is held at
	SiegerPace = 34, -- studs a second, of a computer player on foot
	GrabWithin = 34, -- studs from a foot or a fist to take hold
	GrabAlong = table.freeze({ -- units along its legs, from toe to heel, that this counts from
		Always = table.freeze({ -0.7, 0.55 }),
		Kneels = table.freeze({ -1.4, 1.5 }), -- from before its knees to behind its heels
	}) :: { [string]: { number } },
	ShoutFor = 7, -- seconds the colossus minds who shouted
	ShoutEvery = 9,

	-- Climbing
	Cling = 1.5, -- units of a sieger between the stone and the middle of his body
	Climb = 0.23, -- units a second
	LastStep = 0.18, -- units before a hold within which a climber who stops goes on to it
	Grip = 100,
	Breath = table.freeze({ Below = 85, Until = 97 }), -- grip: up stops by itself on a ledge below the one, and goes on from the other
	GripMoving = 6.5, -- lost a second
	GripStill = 2,
	GripHammer = 5, -- a blow
	GripLedge = 26, -- won a second on a ledge
	GripShake = 46, -- lost a second while it shakes itself
	GripShakeHeld = 7, -- for somebody who holds on tight
	GripPerRope = 0.12, -- share that a shake is weaker for each held rope
	GripSlam = 30, -- lost by who sits on the arm that comes down
	HammerEvery = 0.6,
	HammerDamage = 10,
	BotDamage = 0.5, -- share of it for computer players: the players' own hammers count most

	Seconds = 420, -- then it walks away

	-- Computer players
	Bot = table.freeze({
		Eyes = table.freeze({ 0.45, 0.95 }), -- seconds before one understands what is coming
		Heeds = 0.6, -- how often he does at all
		RestUntil = 88, -- grip, on a ledge
		LeaveAt = 30, -- grip at which he goes back to a ledge
		Stand = 74, -- studs from the colossus, while drawing its fists
		Names = table.freeze({ "Orm", "Hedda", "Till" }),
		Kinds = table.freeze({ "Clay", "Ember", "Fieldstone" }), -- of GolemConfig.Kinds
		MindSquads = 0.5, -- how much the colossus minds soldiers beside a golem
	}),

	-- Soldiers hold these. Studs from Home; a fist or a foot in the ring pulls the stake out.
	Ropes = table.freeze({
		{ Id = "RopeNorth", Name = "North rope", X = 0, Z = -96 },
		{ Id = "RopeEast", Name = "East rope", X = 96, Z = 0 },
		{ Id = "RopeSouth", Name = "South rope", X = 0, Z = 96 },
		{ Id = "RopeWest", Name = "West rope", X = -96, Z = 0 },
	}),
	AllySquads = table.freeze({ "Spears", "Spears" }), -- soldiers without a player, while a player is the colossus
	RopeRadius = 20,
	RopeSeconds = 7,

	-- What one sees
	Colors = table.freeze({
		Stone = Color3.fromRGB(255, 190, 70), -- a stone that can be broken now
		Shut = Color3.fromRGB(120, 96, 70),
		Broken = Color3.fromRGB(52, 48, 46),
		Warn = Color3.fromRGB(235, 64, 40), -- where a fist or a foot comes down
		Aim = Color3.fromRGB(250, 203, 98), -- of a player who is the colossus
		Rope = Color3.fromRGB(150, 112, 70),
		Eyes = Color3.fromRGB(255, 214, 90),
		Angry = Color3.fromRGB(255, 70, 40),
	}),
	Camera = table.freeze({
		Intro = 5, -- seconds of looking up at it
		Climb = 92, -- studs away from a climber
		Ground = 78, -- behind a sieger on foot, who then sees the colossus before them
		GroundUp = 30,
		GroundLeast = 60, -- with less room than this it looks from outside
		OutsideAway = 230, -- from the middle of the colossus
		OutsideUp = 85,
		GroundWithin = 330, -- farther away from it the usual camera comes back
		KingBack = 330, -- behind the colossus, for whoever plays it
		KingUp = 300,
		FallAway = 300, -- beside it, to watch it fall
		FallUp = 130,
		Field = 62, -- degrees
	}),
	AimSpeed = 95, -- studs a second, of the ring that a player's fist is aimed with

	EndAfter = 7, -- seconds to watch it fall
	Coins = table.freeze({ Won = 250, Lost = 60 }),

	Stones = table.freeze({
		KneeL = { Name = "Left knee", Health = 140, After = 0 },
		KneeR = { Name = "Right knee", Health = 140, After = 0 },
		ShoulderL = { Name = "Left shoulder", Health = 200, After = 0 },
		ShoulderR = { Name = "Right shoulder", Health = 200, After = 0 },
		Crown = { Name = "Crown", Health = 300, After = 4 },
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
