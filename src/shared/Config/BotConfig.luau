--!strict
-- Bots: computer-controlled gardeners that fill quiet servers so there is always someone to raid, race
-- against on the boards, and defend from. They are labelled "Bot <name>" everywhere, never saved, and
-- leave as real players join.
local BotConfig = {
	Enabled = true,
	-- Bots top the server up to this many gardeners (real players + bots), at most MaxBots of them.
	-- With no real players online there are no bots at all.
	TargetPopulation = 4,
	MaxBots = 3,
	-- Always leave this many islands free for players who are joining.
	ReserveFreePlots = 2,

	Names = { "Bramble", "Clover", "Thistle", "Juniper", "Sorrel", "Tansy", "Fennel", "Yarrow" },
	-- Shirt colours, picked in order.
	Colors = {
		Color3.fromRGB(96, 170, 110),
		Color3.fromRGB(230, 150, 70),
		Color3.fromRGB(110, 150, 220),
		Color3.fromRGB(200, 110, 170),
	},

	ThinkSeconds = 1.2, -- pause between a bot's actions
	WalkSpeed = 13,
	GlideSpeed = 30, -- studs/s between islands
	CarryGlideSpeed = 20, -- slower while carrying a stolen Sprout, so owners can catch up and tag it

	-- What a bot's island starts with (so it is worth raiding straight away).
	StartCoinsMin = 200,
	StartCoinsMax = 1_500,
	StartSproutsMin = 2,
	StartSproutsMax = 4,
	StartSeeds = { Puffbud = 4, Mossling = 2 } :: { [string]: number },
	StartSproutPool = { "Puffbud", "Puffbud", "Mossling", "Mossling", "Dewdrop", "Pebblepod", "Cloudberry" },
	StartMutationChance = 0.12,
	DecorPieces = 6, -- decorations a bot's island starts with
	-- A bot never buys seeds dearer than this fraction of its coins, and keeps upgrading while it can.
	SeedBudgetFraction = 0.4,
	MaxSeedPrice = 5_000, -- bots stay a few tiers behind active players

	-- Raids on other islands.
	RaidEnabled = true,
	RaidIntervalMin = 150, -- seconds between one bot's raid attempts
	RaidIntervalMax = 300,
	RaidVictimCooldown = 360, -- a given island is raided by bots at most this often
	RaidMinVictimSprouts = 2, -- never take a gardener's only Sprout
	RaidWindupSeconds = 2, -- pause on the pedestal before grabbing: time for the owner to react
	-- Defending: a bot at home chases a thief carrying its Sprout while they are within this range.
	GuardRange = 70,
}

return table.freeze(BotConfig)
