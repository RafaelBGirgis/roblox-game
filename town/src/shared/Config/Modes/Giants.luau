--!strict
-- The giants wake (WAR.md, mode "Giants"): one of the sleepers of THEME.md gets up in his sleep and walks at the little
-- kingdoms. Golems and squads tire him out until he lies down again. The rules are in Sim/War/GiantsSim.
-- Studs and seconds. A length with "Units" is in body units: times the giant's Scale.

export type Power = {
	Name: string,
	Text: string, -- told when he does it for the first time
	-- "Rain": spots on and round those who stand near. "Line": one behind the other, towards one of them.
	-- "Ring": in a circle round him, with calm ground close to his feet. "Fan": wide and wider, the way he looks
	Shape: "Rain" | "Line" | "Ring" | "Fan",
	Look: "Fire" | "Water" | "Snow" | "Wind" | "Root" | "Rock",
	Move: string, -- of Shared/Colossus
	Spots: number,
	Radius: number,
	Reach: number, -- how far from him the furthest is
	Later: number, -- seconds between one spot and the next
	Golems: number, -- what it does to a golem, a squad and a wall
	Squads: number,
	Walls: number,
}

export type Giant = {
	Name: string,
	Region: string, -- where he sleeps, and whose land the battlefield looks like
	Kind: string, -- of stone, a key of GolemConfig.Kinds
	Scale: number,
	Story: string,
	Realm: string, -- the kingdom he walks at
	Power: Power,
	Order: number,
}

local Giants: { [string]: Giant } = {
	Ember = {
		Name = "The Ember",
		Region = "RedSteps",
		Kind = "Ember",
		Scale = 26,
		Story = "The fire in his chest burns too hot tonight. He walks, and does not know it.",
		Realm = "Rustgate",
		Power = {
			Name = "Embers",
			Text = "Embers fall where the ground glows. Step out of the rings!",
			Shape = "Rain",
			Look = "Fire",
			Move = "Roar",
			Spots = 6,
			Radius = 24,
			Reach = 190,
			Later = 0.35,
			Golems = 130,
			Squads = 25,
			Walls = 6,
		},
		Order = 1,
	},
	Weeping = {
		Name = "The Weeping One",
		Region = "Fen",
		Kind = "Clay",
		Scale = 25,
		Story = "He weeps in his dream, and his tears run after whoever wakes him.",
		Realm = "Sallowmere",
		Power = {
			Name = "The flood",
			Text = "His tears run in a line. Step aside!",
			Shape = "Line",
			Look = "Water",
			Move = "Slam",
			Spots = 6,
			Radius = 26,
			Reach = 230,
			Later = 0.28,
			Golems = 150,
			Squads = 27,
			Walls = 6,
		},
		Order = 2,
	},
	SnowedIn = {
		Name = "The Snowed-in One",
		Region = "Frostcrown",
		Kind = "Slate",
		Scale = 28,
		Story = "The snow slid off his back, and the cold wind got him to his feet.",
		Realm = "Hoarhold",
		Power = {
			Name = "The avalanche",
			Text = "Snow slides down all round him. Stay close to his feet, or far away!",
			Shape = "Ring",
			Look = "Snow",
			Move = "Shake",
			Spots = 9,
			Radius = 34,
			Reach = 112,
			Later = 0.06,
			Golems = 140,
			Squads = 26,
			Walls = 6,
		},
		Order = 3,
	},
	Breathing = {
		Name = "The Breathing One",
		Region = "Downs",
		Kind = "Fieldstone",
		Scale = 27,
		Story = "He took one deep breath and stood up. His eyes are still shut.",
		Realm = "Larkmoor",
		Power = {
			Name = "The great breath",
			Text = "He breathes out, wide and far. Get out from before his face!",
			Shape = "Fan",
			Look = "Wind",
			Move = "Roar",
			Spots = 6,
			Radius = 30,
			Reach = 210,
			Later = 0.22,
			Golems = 135,
			Squads = 28,
			Walls = 6,
		},
		Order = 4,
	},
	Rooted = {
		Name = "The Rooted One",
		Region = "Elderwood",
		Kind = "Fieldstone",
		Scale = 27,
		Story = "The forest let go of him, but its roots still do what he dreams.",
		Realm = "Thornhallow",
		Power = {
			Name = "The roots",
			Text = "Roots break out of the ground in a line. Step aside!",
			Shape = "Line",
			Look = "Root",
			Move = "Stomp",
			Spots = 7,
			Radius = 22,
			Reach = 240,
			Later = 0.2,
			Golems = 145,
			Squads = 26,
			Walls = 6,
		},
		Order = 5,
	},
	Wader = {
		Name = "The Wader",
		Region = "Shallows",
		Kind = "Clay",
		Scale = 28,
		Story = "He walked into the sea once and stopped. Tonight he walks out of it again.",
		Realm = "Saltmere",
		Power = {
			Name = "The wave",
			Text = "A wave runs out from him. Stay close to his feet, or far away!",
			Shape = "Ring",
			Look = "Water",
			Move = "Stomp",
			Spots = 9,
			Radius = 34,
			Reach = 112,
			Later = 0.06,
			Golems = 140,
			Squads = 26,
			Walls = 6,
		},
		Order = 6,
	},
	Eldest = {
		Name = "The Eldest",
		Region = "Rest",
		Kind = "Fieldstone",
		Scale = 30,
		Story = "The first who lay down is the last one should wake. He is up, and the valley shakes.",
		Realm = "Thornhallow",
		Power = {
			Name = "The stones",
			Text = "Stones fall where the ground is dark. Step out of the rings!",
			Shape = "Rain",
			Look = "Rock",
			Move = "Slam",
			Spots = 7,
			Radius = 25,
			Reach = 190,
			Later = 0.3,
			Golems = 140,
			Squads = 26,
			Walls = 6,
		},
		Order = 7,
	},
}
for _, giant in Giants do
	table.freeze(giant)
end

return table.freeze({
	Giants = table.freeze(Giants),
	Players = 1, -- the team of the golems and the kingdoms
	Giant = 2, -- and his

	-- How much it takes until he is tired out. For each further player so much of it more
	Health = 7000,
	PerPlayer = 0.75,
	Radius = 1.25, -- Units: as near as this to his middle, he is hit
	Speed = 0.6, -- Units a second
	SlowedShare = 0.6, -- of it, while somebody hurts him
	SlowedFor = 2.5, -- seconds after the last blow at him
	TurnSpeed = 0.75, -- radians a second

	WakeSeconds = 14, -- until he stands: time to get there
	RiseAfter = 5, -- of these, before he begins to get up
	-- On his knees at these shares of his health. He takes Hurt times the damage then
	KneelsAt = table.freeze({ 0.75, 0.5, 0.25 }),
	Kneel = table.freeze({ Seconds = 13, Hurt = 1.8 }),
	-- After a slam his fist sticks in the ground (Colossus.Moves.Slam.Hold): then too
	StuckHurt = 1.4,
	LieSeconds = 9, -- from his last blow until it is over

	-- The walls of the castle
	Walls = table.freeze({ Health = 2200 }),
	StandOff = 1.7, -- Units from the walls' edge at which he stops
	Militia = 1, -- squads of its own kind that a kingdom puts out
	Gift = 1, -- and gives to each player when he comes for it

	Lead = 0.65, -- seconds that the ground shows a blow before he lifts his arm
	NearUnits = 4.2, -- whom he goes for: this near
	PauseMarch = { 6, 9 }, -- seconds between two blows on the way
	PauseSiege = { 2.4, 3.6 }, -- and at a wall
	PowerEvery = { 17, 24 },
	-- Units: how big the spot is, and how far ahead of him its middle
	Blows = table.freeze({
		Slam = table.freeze({ Radius = 1, Golems = 170, Squads = 32, Walls = 125 }),
		Sweep = table.freeze({ Radius = 1.55, Golems = 120, Squads = 20, Walls = 60, Ahead = 1.5 }),
		Stomp = table.freeze({ Radius = 1.95, Golems = 110, Squads = 18, Walls = 0, Ahead = 0 }),
	}),
	-- How likely he goes for one of these, when they are near
	Likes = table.freeze({ Wall = 3, Golem = 2.2, Squad = 0.8 }),

	Coins = table.freeze({ Won = 300, PerWall = 300, Lost = 120 }), -- PerWall: when the castle still stands

	Squads = table.freeze({ "Spears", "Archers", "Climbers" }), -- of each player, at the start
	Colors = table.freeze({
		Fire = Color3.fromRGB(255, 122, 44),
		Water = Color3.fromRGB(86, 178, 214),
		Snow = Color3.fromRGB(214, 234, 246),
		Wind = Color3.fromRGB(222, 232, 206),
		Root = Color3.fromRGB(122, 92, 58),
		Rock = Color3.fromRGB(150, 138, 118),
		Blow = Color3.fromRGB(214, 92, 60), -- the ring of a blow
	}),

	-- The battlefield, in studs from its middle: he wakes in the west, and the castle stands in the east
	Field = table.freeze({ Flat = 420, WakeX = -330, WakeZ = 0 }),
	-- Where the players stand then: between him and the castle, this far from him and beside each other
	Start = table.freeze({
		Away = 175,
		Apart = 130, -- a fully grown golem is 128 wide
		Step = 20, -- between two places that are tried
		Edge = 40, -- from the end of the level ground, at least
	}),

	-- How it looks, on each player's own screen
	Show = table.freeze({
		Parts = table.freeze({ High = 90, Medium = 60, Low = 30 }), -- that fly about, at most
		Ring = table.freeze({ Thick = 5, Edge = 0.72, Fill = 0.5 }), -- a warning; how clear the disc is, and the one that grows in it
		View = 19, -- body units of the player's own golem: from how far away it is seen in this fight
		Ghost = table.freeze({ Clear = 0.72, Units = 1.7 }), -- he fades while he stands before the player's golem: how clear, and how wide he is
		Follow = 7, -- how fast he turns to where the server says
		Lids = table.freeze({ Walk = 0.42, Kneel = 0.75 }), -- he walks in his sleep
		Hear = 34, -- Units: at this distance his steps are only half as loud
		Sink = table.freeze({ Seconds = 2.6, Share = 0.62, Tilt = 13 }), -- walls that fall: of their height, degrees
	}),
})
