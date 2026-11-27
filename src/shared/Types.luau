--!strict
-- Shared data shapes. Profile data is saved to DataStores, so it only holds strings, numbers, booleans
-- and tables that are either arrays or string-keyed dictionaries.

-- A harvested Sprout.
export type SproutRecord = {
	Id: string,
	SeedId: string,
	Mutation: string?,
}

-- A seed growing in a soil tile. Times are Unix seconds (os.time / GetServerTimeNow).
export type PlantRecord = {
	SeedId: string,
	PlantedAt: number,
	ReadyAt: number,
	Mutation: string?,
}

export type Upgrades = {
	Soil: number,
	Pedestals: number,
	Growth: number,
	Sprite: number,
	Courier: number,
	Porter: number,
	Cart: number,
	Land: number, -- Bigger Island level (kept through rebirths)
}
-- One placed decoration (island-local position; Color is a DecorConfig.Palette index).
export type DecorRecord = {
	Id: string,
	Piece: string,
	X: number,
	Z: number,
	Rot: number,
	Scale: number,
	Color: number,
}
export type Daily = { LastClaimDay: number, Streak: number }
export type Quests = {
	Day: number,
	Ids: { string },
	Progress: { [string]: number },
	Claimed: { [string]: boolean },
	Rerolls: number,
}
export type Settings = {
	Music: boolean,
	Sfx: boolean,
	MusicVolume: number, -- 0..1
	SfxVolume: number, -- 0..1
	Scenery: string, -- "High" | "Low"
	ShowTitles: boolean,
	ReduceMotion: boolean,
}

export type ProfileData = {
	Version: number,
	Coins: number,
	TotalEarned: number,
	Rebirths: number,
	Seeds: { [string]: number },
	Inventory: { SproutRecord },
	Soil: { [string]: PlantRecord }, -- key: tostring(tileIndex)
	Pedestals: { [string]: SproutRecord }, -- key: tostring(pedestalIndex)
	Upgrades: Upgrades,
	LastOnline: number,
	Funnel: { [string]: boolean },
	PurchaseIds: { string },
	Settings: Settings,
	TutorialDone: boolean,
	Daily: Daily,
	Index: { [string]: boolean }, -- key: Economy.IndexKey(seedId, mutation)
	Quests: Quests,
	TipsSeen: { [string]: boolean },
	Stats: { [string]: number },
	Achievements: { [string]: boolean },
	EquippedTitle: string,
	Theme: string,
	ThemesOwned: { [string]: boolean },
	GliderSkin: string,
	GlidersOwned: { [string]: boolean },
	Companion: string, -- Sprout Index key, "" = none
	RedeemedCodes: { [string]: boolean },
	StarTokens: number,
	Likes: number, -- likes received, lifetime
	Snares: { [string]: boolean },
	Decor: { DecorRecord }, -- island decorations (kept through rebirths)
	RaceBest: number, -- seconds, 0 = never finished
	LastRebirthAt: number, -- os.time() of the latest rebirth, 0 = never (trade lockout)
	RaceRewardDay: number, -- armed Thornvine Snares by pedestal index
	LikesGiven: { [string]: number }, -- owner UserId -> UTC day number of the last like
	LikeRewardDay: number,
	LikeRewardsToday: number,
	Perks: { [string]: number },
}

export type ShopItem = { SeedId: string, Stock: number, Special: boolean? }
export type ShopStock = { RestockId: number, NextRestockAt: number, Items: { ShopItem } }

-- What the server sends to the owning client.
export type PlayerState = {
	Coins: number,
	Rebirths: number,
	Seeds: { [string]: number },
	Inventory: { SproutRecord },
	Soil: { [string]: PlantRecord },
	Pedestals: { [string]: SproutRecord },
	Upgrades: Upgrades,
	Settings: Settings,
	TutorialDone: boolean,
	PlotIndex: number,
	Multiplier: number,
	IncomePerSecond: number,
	ShieldCharge: number,
	ShieldActive: boolean,
	JoinShieldUntil: number,
	ShopBought: { [string]: number },
	RestockId: number,
	Passes: { [string]: boolean },
	Carrying: boolean,
	Daily: Daily,
	DailyClaimable: boolean,
	NextDailyAt: number,
	DailyRewardIndex: number,
	TipsSeen: { [string]: boolean },
	Index: { [string]: boolean },
}

return {}
