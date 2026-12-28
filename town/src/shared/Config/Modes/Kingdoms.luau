--!strict
-- The numbers of War of the Seven Kingdoms (WAR.md).
local RealmConfig = require(script.Parent.Parent.RealmConfig)

export type Realm = { Income: number, Unit: string, Guards: { string }, Men: number }

return table.freeze({
	-- What holding a kingdom brings, and who stands in it at the start
	Realms = table.freeze({
		Harrowmead = { Income = 20, Unit = "Reapers", Guards = { "Spears" }, Men = 6 },
		Hoarhold = { Income = 30, Unit = "Shieldwall", Guards = { "Shieldwall" }, Men = 8 },
		Sallowmere = { Income = 25, Unit = "Reedrunners", Guards = { "Climbers", "Archers" }, Men = 7 },
		Thornhallow = { Income = 30, Unit = "Longbows", Guards = { "Longbows", "Spears" }, Men = 7 },
		Larkmoor = { Income = 25, Unit = "Slingers", Guards = { "Slingers", "Spears" }, Men = 8 },
		Rustgate = { Income = 35, Unit = "Hammers", Guards = { "Hammers", "Spears" }, Men = 8 },
		Saltmere = { Income = 35, Unit = "Harpooners", Guards = { "Harpooners", "Spears" }, Men = 8 },
	}) :: { [string]: Realm },
	Radius = RealmConfig.Room + 8, -- of the ring round a kingdom
})
