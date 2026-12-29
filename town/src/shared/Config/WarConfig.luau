--!strict
-- The numbers of the war (WAR.md) that every mode shares: kinds of squads, how they fight and march, and what a golem does.
-- Studs and seconds. The rules are in Sim/WarSim.
export type Kind = {
	Name: string,
	Text: string,
	Men: number, -- in a full squad
	Health: number, -- of one man
	Damage: number, -- of one man in a second
	Reach: number,
	Speed: number, -- studs a second
	Siege: number, -- share of the damage that a body feels
	Cost: number, -- supplies
	Class: string?, -- "Spears" | "Archers" | "Climbers": what beats it, and what it beats
	Order: number,
	Realm: string?, -- only from this kingdom, while one holds it
	Heart: boolean?, -- false: they never run (creatures, stone)
	Look: string, -- "Spears" | "Archers" | "Climbers" | "Shield" | "Hammer": what the men carry; "Mode": the mode draws them
}

local Kinds: { [string]: Kind } = {
	Spears = {
		Name = "Spears",
		Text = "Sturdy. Good against climbers.",
		Men = 12,
		Health = 11,
		Damage = 0.62,
		Reach = 12,
		Speed = 24,
		Siege = 0.6,
		Cost = 40,
		Class = "Spears",
		Order = 1,
		Look = "Spears",
	},
	Archers = {
		Name = "Archers",
		Text = "Shoot from afar. Good against spears.",
		Men = 10,
		Health = 8,
		Damage = 0.6,
		Reach = 62,
		Speed = 25,
		Siege = 0.45,
		Cost = 45,
		Class = "Archers",
		Order = 2,
		Look = "Archers",
	},
	Climbers = {
		Name = "Climbers",
		Text = "Quick, and good against archers and golems.",
		Men = 10,
		Health = 9,
		Damage = 0.6,
		Reach = 12,
		Speed = 34,
		Siege = 1.1,
		Cost = 45,
		Class = "Climbers",
		Order = 3,
		Look = "Climbers",
	},
	-- One for each kingdom
	Reapers = {
		Name = "Reapers",
		Text = "Farmhands of Harrowmead. Many, and cheap.",
		Men = 16,
		Health = 9,
		Damage = 0.55,
		Reach = 12,
		Speed = 25,
		Siege = 0.5,
		Cost = 35,
		Class = "Spears",
		Order = 4,
		Realm = "Harrowmead",
		Look = "Spears",
	},
	Reedrunners = {
		Name = "Reed runners",
		Text = "The fastest there are, from Sallowmere.",
		Men = 10,
		Health = 9,
		Damage = 0.62,
		Reach = 12,
		Speed = 44,
		Siege = 0.7,
		Cost = 45,
		Class = "Climbers",
		Order = 5,
		Realm = "Sallowmere",
		Look = "Climbers",
	},
	Shieldwall = {
		Name = "Shield wall",
		Text = "Miners of Hoarhold. Slow, and hard to move.",
		Men = 12,
		Health = 19,
		Damage = 0.5,
		Reach = 12,
		Speed = 18,
		Siege = 0.5,
		Cost = 60,
		Class = "Spears",
		Order = 6,
		Realm = "Hoarhold",
		Look = "Shield",
	},
	Slingers = {
		Name = "Slingers",
		Text = "Shepherds of Larkmoor. Light on their feet.",
		Men = 12,
		Health = 7,
		Damage = 0.55,
		Reach = 52,
		Speed = 32,
		Siege = 0.5,
		Cost = 45,
		Class = "Archers",
		Order = 7,
		Realm = "Larkmoor",
		Look = "Archers",
	},
	Longbows = {
		Name = "Longbows",
		Text = "Foresters of Thornhallow. They shoot furthest.",
		Men = 9,
		Health = 8,
		Damage = 0.75,
		Reach = 92,
		Speed = 22,
		Siege = 0.45,
		Cost = 60,
		Class = "Archers",
		Order = 8,
		Realm = "Thornhallow",
		Look = "Archers",
	},
	Hammers = {
		Name = "Hammers",
		Text = "Smiths of Rustgate. They bring golems down.",
		Men = 9,
		Health = 14,
		Damage = 0.75,
		Reach = 12,
		Speed = 21,
		Siege = 2,
		Cost = 60,
		Class = "Spears",
		Order = 9,
		Realm = "Rustgate",
		Look = "Hammer",
	},
	Harpooners = {
		Name = "Harpooners",
		Text = "Sailors of Saltmere. Their ropes bite into stone.",
		Men = 9,
		Health = 9,
		Damage = 0.7,
		Reach = 40,
		Speed = 25,
		Siege = 1.5,
		Cost = 60,
		Class = "Climbers",
		Order = 10,
		Realm = "Saltmere",
		Look = "Hammer",
	},
}
for _, kind in Kinds do
	table.freeze(kind)
end

return table.freeze({
	Kinds = table.freeze(Kinds),
	Trained = table.freeze({ "Spears", "Archers", "Climbers" }), -- everybody can call these
	-- Attacker's class → the class it is good against, and what that is worth both ways
	Beats = table.freeze({ Spears = "Climbers", Climbers = "Archers", Archers = "Spears" }) :: { [string]: string },
	Good = 1.5,
	Bad = 0.7,

	-- Never more in one run. A side of a player or a warlord has at most SideSquads
	Most = table.freeze({ Squads = 48, SideSquads = 10, Bodies = 36, Places = 16 }),

	StepSeconds = 0.2,
	MovesEvery = 0.2, -- seconds between two messages about where everybody is
	StateEvery = 0.5, -- and at most so often about the rest

	-- Marching
	RoadSpeed = 1.35, -- times, on roads and bridges
	WetSpeed = 0.35, -- wading
	Direct = 170, -- studs that are walked straight, without looking for a road
	Arrived = 7,
	Apart = 15, -- between the middles of two squads of a team that stand together
	ChargeApart = 80, -- studs further a squad that charges goes for a place of its own, for each friend who is on the way to this one
	ChargeMost = 3, -- squads that go for the same place then
	Guard = 75, -- who defends goes for enemies this near to what they guard
	Leash = 110, -- and turns back this far from it
	Notice = 45, -- on the way to a place they stop for enemies this near

	-- On the march blows are half as good
	MarchDamage = 0.5,
	-- Not hurt for RestAfter, near their golem or a place of their side: men come back
	Rest = table.freeze({ After = 7, Within = 90, PerSecond = 0.035 }), -- share of the full squad

	-- On a battlefield (WAR.md): how they stand. Speed on the march, Hand: what their own blows are worth; then the share of harm they
	-- take from arrows, by hand, and from a golem's stomps and rocks
	Forms = table.freeze({
		Line = table.freeze({ Speed = 1, Hand = 1, Arrows = 1, Hands = 1, Blows = 1, Gap = 1 }),
		Wall = table.freeze({ Speed = 0.6, Hand = 0.9, Arrows = 0.5, Hands = 0.8, Blows = 1.35, Gap = 0.72 }),
		Loose = table.freeze({ Speed = 1.1, Hand = 0.8, Arrows = 0.65, Hands = 1.15, Blows = 0.45, Gap = 1.65 }),
	}) :: { [string]: { Speed: number, Hand: number, Arrows: number, Hands: number, Blows: number, Gap: number } },
	-- Squads side by side, one row behind the other, and before their golem in rows of Escort. Whoever strikes further than Reach
	-- shoots, and stands behind. Wall: what is left of arrows over a castle's wall. Harm: a battle takes longer than a skirmish
	Line = table.freeze({
		Wide = 34,
		Deep = 26,
		Reach = 30,
		Before = 44,
		Escort = 4,
		OutEvery = 1.4,
		-- Worn squads beside their golem: not hurt for so many seconds they join up, and so many men come down to them each step
		JoinAfter = 4,
		JoinMen = 1,
		GateBack = 20, -- so far behind a broken gate those stand in line who defend it and were told nothing else
		Harm = 0.42,
		Wall = 0.5,
		-- Soldiers decide a battle, not two golems that trade blows: harm of soldiers to a golem, and of a golem to another
		ToGolem = 1.5,
		Duel = 0.65,
		Blow = 0.6, -- and of its stomps and rocks to soldiers
	}),
	-- Heart: lost with every man, and when the golem falls; it comes back when nobody hurts them
	-- Storm: share of that for those who wait before a shut gate, and GateOpen: what it gives them back when it breaks
	Heart = table.freeze({
		PerLoss = 1.45,
		GolemDown = 0.5,
		After = 5,
		PerSecond = 0.02,
		Near = 0.06,
		Storm = 0.6,
		GateOpen = 0.5,
	}),
	-- Who waits inside a player's golem when a mode says nothing else
	Troops = table.freeze({ Spears = 4, Archers = 3, Climbers = 3 }) :: { [string]: number },

	-- Taking a place
	Hold = table.freeze({
		Seconds = 14,
		PerSquad = 0.5, -- faster for each further squad
		Fastest = 2.5,
		Fade = 0.5, -- times as fast back when nobody stands in it
	}),
	AttackedEvery = 15,

	Supplies = table.freeze({ Start = 60, PerMinute = 25, Most = 400 }),

	Golem = table.freeze({
		Health = 1100,
		Radius = 14,
		HealPerSecond = 9, -- not hurt for so many seconds
		HealAfter = 10,
		DownSeconds = 18,
		UpShare = 0.6, -- of its courage, when it gets up
		Speed = 1.5, -- times its usual pace
		Moves = table.freeze({
			Stomp = table.freeze({ Radius = 42, Squads = 46, Bodies = 90, Cooldown = 6, WindUp = 0.55, Range = 0 }),
			Throw = table.freeze({ Radius = 20, Squads = 52, Bodies = 70, Cooldown = 8, WindUp = 1.5, Range = 320 }),
		}),
	}),

	-- The first squads of a player, and how far from the golem they stand
	Start = table.freeze({ Squads = table.freeze({ "Spears", "Archers", "Climbers" }), Out = 34 }),
	PlayerColors = table.freeze({ "Blue", "Gold", "Green", "Purple" }), -- Red and Dark are for whoever is no player
	MostCoins = 600, -- one run pays no more to a player

	-- What one sees
	Look = table.freeze({
		Figures = table.freeze({ High = 150, Medium = 84, Low = 40 }), -- soldiers drawn at once, the nearest squads first
		PerSquad = table.freeze({ High = 8, Medium = 6, Low = 4 }),
		-- On a battlefield there is nothing else to draw: every man is there, in ranks of Columns, Gap studs apart in a line
		Field = table.freeze({
			Figures = table.freeze({ High = 260, Medium = 170, Low = 84 }),
			PerSquad = table.freeze({ High = 16, Medium = 10, Low = 5 }),
			Columns = 6,
			Gap = 5,
			Arrows = table.freeze({ High = 26, Medium = 14, Low = 0 }), -- in the air at once
		}),
		-- Seen from above: men of the set WorldArmy, whose size is Man times their model's, a small flag, and Fight: seconds between two
		-- puffs of dust in a squad that fights
		Above = table.freeze({ Man = 2.75, Gap = 5.6, Banner = 15, Cloth = 5, Fight = 0.55 }),
		Within = 750, -- studs from the camera
		Tall = 9, -- studs: a soldier; far bigger than townsfolk, or one doesn't see them beside golems and trees
		Banner = 24,
		Colors = table.freeze({
			Blue = Color3.fromRGB(58, 122, 206),
			Red = Color3.fromRGB(204, 66, 54),
			Gold = Color3.fromRGB(226, 168, 48),
			Green = Color3.fromRGB(74, 146, 84),
			Purple = Color3.fromRGB(134, 88, 172),
			Grey = Color3.fromRGB(104, 98, 92),
			Dark = Color3.fromRGB(70, 60, 78),
		}),
	}),
})
