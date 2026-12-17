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
	-- Server → client ---------------------------------------------------------------------------
	-- Toast message. (message: string, kind: "Info" | "Good" | "Bad")
	Notify = { Kind = "Event", Direction = "ToClient" },
	-- World event message, not shown to players who are still learning the basics. (message: string, kind: string)
	News = { Kind = "Event", Direction = "ToClient" },
	-- The player was just teleported and should look this way. (direction: Vector3)
	Facing = { Kind = "Event", Direction = "ToClient" },
	-- Full snapshot of the player's own state (see Types.PlayerState).
	PlayerState = { Kind = "Event", Direction = "ToClient" },
	-- Open a UI panel. (panel: string)
	OpenPanel = { Kind = "Event", Direction = "ToClient" },
	-- Ask the player to pick something. (kind: "Plant" | "Place", context: number)
	OpenPicker = { Kind = "Event", Direction = "ToClient" },
	-- Current Seed Stall stock for everyone. (stock: Types.ShopStock)
	ShopStock = { Kind = "Event", Direction = "ToClient" },
	-- Play a sound / effect. (name: string, position: Vector3?)
	Effect = { Kind = "Event", Direction = "ToClient" },

	-- Client → server ---------------------------------------------------------------------------
	-- (seedId: string)
	BuySeed = { Kind = "Event", Direction = "ToServer", MaxCalls = 8, WindowSeconds = 2 },
	-- (tileIndex: number, seedId: string)
	PlantSeed = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 2 },
	-- (pedestalIndex: number, sproutId: string)
	PlaceSprout = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 2 },
	-- (sproutId: string)
	SellSprout = { Kind = "Event", Direction = "ToServer", MaxCalls = 10, WindowSeconds = 2 },
	-- ()
	SellAll = { Kind = "Event", Direction = "ToServer", MaxCalls = 2, WindowSeconds = 3 },
	-- (upgradeId: string)
	BuyUpgrade = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 2 },
	-- ()
	Rebirth = { Kind = "Event", Direction = "ToServer", MaxCalls = 2, WindowSeconds = 5 },
	-- ()
	ActivateShield = { Kind = "Event", Direction = "ToServer", MaxCalls = 3, WindowSeconds = 3 },
	-- (destination: "Home" | "Hub")
	Teleport = { Kind = "Event", Direction = "ToServer", MaxCalls = 3, WindowSeconds = 3 },
	-- (gliding: boolean)
	GliderState = { Kind = "Event", Direction = "ToServer", MaxCalls = 10, WindowSeconds = 2 },
	-- (settings: { [string]: any }) partial update; every field is validated on the server
	SaveSettings = { Kind = "Event", Direction = "ToServer", MaxCalls = 5, WindowSeconds = 5 },
	-- ()
	TutorialDone = { Kind = "Event", Direction = "ToServer", MaxCalls = 2, WindowSeconds = 10 },
	-- Trading -----------------------------------------------------------------------------------
	-- Server → client: someone wants to trade. (fromUserId: number, fromName: string)
	TradeInvite = { Kind = "Event", Direction = "ToClient" },
	-- Server → client: current trade session for this player, or nil when it ended. (session: table?)
	TradeUpdate = { Kind = "Event", Direction = "ToClient" },
	-- (fromUserId: number, accept: boolean)
	TradeRespond = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 4 },
	-- (sproutIds: { string }) replaces this player's whole offer
	TradeOffer = { Kind = "Event", Direction = "ToServer", MaxCalls = 10, WindowSeconds = 4 },
	-- (accepted: boolean)
	TradeAccept = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 4 },
	-- ()
	TradeCancel = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 4 },
	-- ()
	ClaimDaily = { Kind = "Event", Direction = "ToServer", MaxCalls = 2, WindowSeconds = 5 },
	-- (nextRing: number (0 = not racing), startedAt: server time, best: seconds) Sky Race progress
	RaceUpdate = { Kind = "Event", Direction = "ToClient" },
	-- (pieceId, x, z, rotDegrees, scale, colorIndex) buy a decoration and place it on your island
	DecorPlace = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 4 },
	-- (decorId, x, z, rotDegrees, scale, colorIndex) move / turn / resize / recolour a placed piece
	DecorUpdate = { Kind = "Event", Direction = "ToServer", MaxCalls = 12, WindowSeconds = 4 },
	-- (decorId) remove a placed piece for a partial refund
	DecorRemove = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 4 },
	-- () fire a Gust in the direction your character faces (the server decides who is hit)
	Gust = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 3 },
	-- (origin: Vector3, direction: Vector3) someone gusted: draw the wind
	GustFx = { Kind = "Event", Direction = "ToClient" },
	-- (velocity: Vector3) you were hit by a Gust: apply this push to your character
	Knockback = { Kind = "Event", Direction = "ToClient" },
	-- (seedId: string) graft GraftInputCount plain Sprouts of this seed into one mutated Sprout
	Graft = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 3 },
	-- (perkId: string) spend Star Tokens on a rebirth perk
	BuyPerk = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 4 },
	-- (code: string) redeem a promo code; deliberately slow to stop guessing
	RedeemCode = { Kind = "Event", Direction = "ToServer", MaxCalls = 3, WindowSeconds = 20 },
	-- (indexKey: string, "" = none) pick a discovered Sprout as your companion
	SetCompanion = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 4 },
	-- (skinId: string) buys/unlocks the glider skin if needed, then equips it
	SetGlider = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 4 },
	-- (themeId: string) buys the island theme if needed, then equips it
	SetTheme = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 4 },
	-- (achievementId: string, "" = none)
	EquipTitle = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 4 },
	-- () the client glided through a Wind Ring (server re-checks it)
	RingPassed = { Kind = "Event", Direction = "ToServer", MaxCalls = 3, WindowSeconds = 2 },
	-- (tipId: string) the client showed a one-time tip
	TipSeen = { Kind = "Event", Direction = "ToServer", MaxCalls = 5, WindowSeconds = 10 },
	-- (questId: string)
	ClaimQuest = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 4 },
	-- ()
	RerollQuests = { Kind = "Event", Direction = "ToServer", MaxCalls = 2, WindowSeconds = 5 },
	-- Ask the server to resend state + shop stock (sent once when the client UI is ready). ()
	RequestState = { Kind = "Event", Direction = "ToServer", MaxCalls = 3, WindowSeconds = 10 },
}

for _, definition in definitions do
	table.freeze(definition)
end

return table.freeze(definitions)
