--!strict
-- The numbers that the wars over the seven kingdoms share (WAR.md, "The two wars over the kingdoms"): armies travel on the war map,
-- and every fight is on a battlefield. Studs and seconds; the map's clock stands still while they fight. The rules are in
-- Sim/War/Campaign, what the two modes don't share in Config/Modes/Kingdoms and Config/Modes/Warlord.
local Captain = require(script.Parent.Parent.Sim.War.Captain)

export type Realm = { Unit: string, Guards: { [string]: number } }
export type Lord = {
	Name: string,
	Stone: string,
	Buildings: number,
	Health: number,
	HealthPerRealm: number, -- of his courage, for each kingdom he holds
	HealthPerPlayer: number, -- share more for each player after the first
	Troops: { [string]: number }, -- squads at the start
	Most: number, -- squads
	Muster: number, -- times as fast as a player
	MusterPerMinute: number, -- and so much more every minute of the map
	MusterMost: number,
	ThinkEvery: number,
	From: number, -- seconds of the map before he moves
	Dare: number, -- attacks what he is so many times as strong as
	Least: number, -- squads: with fewer he goes home
	Captain: Captain.Numbers,
}
export type Rules = {
	Owners: { [string]: number }, -- kingdoms that have a team from the start
	Homes: { string }, -- of teams 1 and 2: where their armies begin
	Win: { number }, -- of teams 1 and 2: holding so many kingdoms wins; 0: that isn't how they win
	WinHold: number,
	Seconds: number?, -- of the map; then whoever holds more has won
	Lord: Lord,
}

return table.freeze({
	-- Who guards a free kingdom, and the squads one gets from it
	Realms = table.freeze({
		Harrowmead = { Unit = "Reapers", Guards = { Reapers = 2, Archers = 1 } },
		Hoarhold = { Unit = "Shieldwall", Guards = { Shieldwall = 2, Archers = 1 } },
		Sallowmere = { Unit = "Reedrunners", Guards = { Reedrunners = 2, Archers = 1 } },
		Thornhallow = { Unit = "Longbows", Guards = { Longbows = 2, Spears = 3 } },
		Larkmoor = { Unit = "Slingers", Guards = { Slingers = 3, Spears = 2 } },
		Rustgate = { Unit = "Hammers", Guards = { Hammers = 2, Spears = 2, Archers = 2 } },
		Saltmere = { Unit = "Harpooners", Guards = { Harpooners = 3, Spears = 2 } },
	}) :: { [string]: Realm },

	-- On the map
	Speed = 65,
	Meet = 60, -- so near to each other two enemies fight
	At = 26, -- so near to the middle of a kingdom one is there
	Near = 230, -- armies so near to a fight take part in it, with their soldiers
	Rest = 14, -- so long nobody touches an army after a fight
	Beaten = 24, -- and so long one that has lost stays where it fled to
	SiegeSeconds = 26, -- a computer's army before a kingdom without a player near: time to come and help

	-- Soldiers
	Troops = table.freeze({ Spears = 3, Archers = 3, Climbers = 2 }) :: { [string]: number }, -- of a player, at the start
	Most = 10, -- squads in an army,
	MostPerRealm = 1, -- and so many more for each kingdom of its team
	Muster = 20, -- until the next squad comes
	MusterPerRealm = 0.2, -- faster for each kingdom
	MusterHome = 2, -- times as fast in a kingdom of its own
	Joins = 2, -- squads of a kingdom that come along when it is taken
	Left = 3, -- a beaten army has at least so many squads again
	Garrison = 4, -- squads that a held kingdom puts on its walls
	GarrisonEvery = 35,
	-- When nobody watches: what a golem and a wall are worth, in squads
	Golem = 3,
	Wall = 1.25,

	-- What a fight takes, in squads: for each on the walls, for each of an army behind them, and for each of one in the open. With
	-- Good times as many somebody who plays for the first time wins, with less than Slim times as many hardly anybody
	Odds = table.freeze({ Guard = 0.85, Behind = 0.8, Open = 0.6, Good = 1.15, Slim = 0.65 }),

	Fight = 8 * 60, -- seconds; then the attackers go home
	First = 10, -- squads that march out by themselves: everybody there is room for
	Beside = table.freeze({ X = 0, Z = -210 }), -- on the war map a golem stands so far beside the castle it is in, so that one sees both
	-- Those on the walls, without a golem
	Guard = table.freeze({
		ThinkEvery = 2.5,
		Out = 0,
		Wait = 0,
		Dare = 0,
		Speed = 0,
		Aim = 0,
		Pause = 1000,
		Forms = false,
	}) :: Captain.Numbers,
	Colors = table.freeze({ "Blue", "Red" }), -- of the teams, "Grey" of the free
})
