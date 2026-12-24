--!strict
-- Every network remote. src/shared/Remotes.luau (shared with Sky Orchard) creates these.
export type RemoteKind = "Event" | "Function"
export type Direction = "ToServer" | "ToClient" | "Both"

export type RemoteDefinition = {
	Kind: RemoteKind,
	Direction: Direction,
	MaxCalls: number?,
	WindowSeconds: number?,
}

local definitions: { [string]: RemoteDefinition } = {
	-- Server → client
	-- One town's full state. Sent to everyone about once a second, and at once after a build. (state: Types.TownState)
	TownState = { Kind = "Event", Direction = "ToClient" },
	-- (townId: number, events: { Types.TownEvent })
	TownEvents = { Kind = "Event", Direction = "ToClient" },
	-- (townId: number)
	TownRemoved = { Kind = "Event", Direction = "ToClient" },
	-- A bridge between two towns opened or closed. (townA: number, townB: number, open: boolean)
	Bridge = { Kind = "Event", Direction = "ToClient" },
	-- Short message for this player. (text: string, kind: "Info" | "Good" | "Bad")
	Notify = { Kind = "Event", Direction = "ToClient" },

	-- (state: Types.BattleState)
	BattleState = { Kind = "Event", Direction = "ToClient" },
	-- (events: { Types.BattleEvent })
	BattleEvents = { Kind = "Event", Direction = "ToClient" },

	-- Client → server
	-- Choose what stone the golem is made of. (kind: string, a key of GolemConfig.Kinds)
	GolemPick = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 5 },
	-- Go to Battle Isle, or back to the peaceful island. (enter: boolean)
	BattleEnter = { Kind = "Event", Direction = "ToServer", MaxCalls = 3, WindowSeconds = 5 },
	-- (move: BattleMove, aim: Vector3 unit direction, holding: boolean for Brace)
	BattleMove = { Kind = "Event", Direction = "ToServer", MaxCalls = 20, WindowSeconds = 2 },
	-- The client is ready for the state of every town.
	Ready = { Kind = "Event", Direction = "ToServer", MaxCalls = 3, WindowSeconds = 10 },
	-- (kind: string, district: string, plot: number)
	Build = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 2 },
	-- Dig out cells of a cave, or fill them with rock again. (district: string, cells: { number } at most 24, fill: boolean)
	Dig = { Kind = "Event", Direction = "ToServer", MaxCalls = 14, WindowSeconds = 2 },
	-- (buildingId: number)
	Repair = { Kind = "Event", Direction = "ToServer", MaxCalls = 8, WindowSeconds = 2 },
	-- (buildingId: number)
	Remove = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 2 },
	-- Sit down to build, or stand up again. (sitting: boolean)
	Sit = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 3 },
}

for _, definition in definitions do
	table.freeze(definition)
end

return table.freeze(definitions)
