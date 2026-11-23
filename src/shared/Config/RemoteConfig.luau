--!strict
-- Every network remote the game uses. Remotes.luau creates these on the server and looks them up on the client.
-- Any remote the client can send (Direction "ToServer" or "Both") MUST have MaxCalls + WindowSeconds:
-- each player may make at most MaxCalls calls per WindowSeconds (token bucket, so short bursts are allowed).

export type RemoteKind = "Event" | "Function"
export type Direction = "ToServer" | "ToClient" | "Both"

export type RemoteDefinition = {
	Kind: RemoteKind,
	Direction: Direction,
	MaxCalls: number?,
	WindowSeconds: number?,
}

local definitions: { [string]: RemoteDefinition } = {
	-- Server → client toast/notification text. (message: string)
	Notify = { Kind = "Event", Direction = "ToClient" },
}

for _, definition in definitions do
	table.freeze(definition)
end

return table.freeze(definitions)
