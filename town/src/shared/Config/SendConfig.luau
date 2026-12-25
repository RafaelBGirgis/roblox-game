--!strict
-- How often the server sends what of a kingdom (Shared/KingdomPatch, StateService). The player hears everything about
-- their own kingdom soon; the others get what can be seen from outside, a little later.

export type KeyRule = {
	Mine: number?, -- seconds between two sends to its own player; nil = only with the whole state
	Theirs: number?, -- the same for everybody else
	Step: number, -- numbers that moved less than this since they were last sent have not changed
	-- Fields somewhere inside whose numbers count by themselves on the client: only reaching or leaving 0 is news
	Quiet: { [string]: boolean }?,
}

-- Top-level keys of KingdomState, apart from Buildings, Land and Marks. A key that is missing here goes to its own player with
-- every patch, and to the others with the whole state.
local Keys: { [string]: KeyRule } = {
	Goods = { Mine = 1, Step = 0.5 },
	Limits = { Mine = 1, Step = 0.5 },
	Rates = { Mine = 5, Step = 0.1 },
	Coins = { Mine = 1, Step = 0.5 },
	CoinsPerMinute = { Mine = 3, Step = 0.5 },
	People = { Mine = 1, Theirs = 3, Step = 0.25 },
	Homes = { Mine = 1, Step = 0.5 },
	Workers = { Mine = 2, Step = 0.5 },
	Needs = { Mine = 3, Step = 0.05 },
	Mood = { Mine = 1, Theirs = 5, Step = 0.02 },
	Castle = { Mine = 1, Theirs = 1, Step = 0.05 },
	Culture = { Mine = 10, Step = 1 },
	Request = { Mine = 1, Step = 0.02 },
	Flood = { Mine = 1, Theirs = 1, Step = 0.05 },
	-- When a party sets out, comes home or is unpacked
	Expeditions = { Mine = 1, Step = 0, Quiet = { Left = true } },
	Heroes = { Mine = 1, Step = 1 },
	Gear = { Mine = 1, Step = 1 },
	Worn = { Mine = 1, Step = 0 },
	Spoils = { Mine = 1, Step = 1 },
	Hurt = { Mine = 1, Step = 0, Quiet = { Left = true } },
	-- When a caravan sets out or comes home; others see them on the roads
	Trade = { Mine = 1, Theirs = 2, Step = 0, Quiet = { Left = true, Fill = true } },
	DigRate = { Mine = 2, Step = 0.05 },
	-- Which cell; between two sends clients count on with DigRate
	Digging = { Mine = 1, Theirs = 2, Step = 0.5, Quiet = { Share = true } },
	Inner = { Mine = 1, Theirs = 2, Step = 0 },
	-- Nobody else hears of plans, not even with the whole state (KingdomPatch.Outside)
	Plans = { Mine = 0, Step = 0 },
	PlansWait = { Mine = 0, Step = 0 },
	Army = { Mine = 1, Step = 0 },
	Open = { Mine = 1, Theirs = 1, Step = 0 },
	Tier = { Mine = 1, Theirs = 1, Step = 0 },
	Golem = { Mine = 1, Theirs = 1, Step = 0 },
	Links = { Mine = 1, Theirs = 1, Step = 0 },
	Mass = { Mine = 1, Theirs = 1, Step = 0 },
	Cliffs = { Mine = 1, Theirs = 1, Step = 0 },
	Festival = { Mine = 1, Theirs = 1, Step = 0 },
	Residents = { Mine = 1, Theirs = 1, Step = 0 },
	Helped = { Mine = 1, Step = 0 }, -- deeds done in each region: the hamlets grow by it
	Name = { Step = 0 },
	Version = { Step = 0 },
	TownId = { Step = 0 },
	NextId = { Step = 0 },
	Clock = { Step = 0 }, -- clients count on by themselves
	Totals = { Mine = 10, Step = 5 },
}

return table.freeze({
	MineSeconds = 1, -- least time between two patches to its own player, unless the player just did something
	TheirsSeconds = 1.5,
	WholeSeconds = 20,
	PaintSeconds = 0.2, -- a player who paints sees the true ground at least this far apart
	PaintMostCells = 40, -- in one Paint remote
	PaintNoticeSeconds = 3, -- the reason why painting fails is told at most this often
	Keys = table.freeze(Keys),
	-- How far a number of a building must move before the building is sent. Reaching 0 or 1 always counts, and so does
	-- breaking.
	Building = {
		Mine = { Work = 0.1, Health = 0.02, Progress = 0.1, Rise = 0.05 } :: { [string]: number },
		Theirs = { Work = 0.35, Health = 0.05, Progress = 0.25, Rise = 2 } :: { [string]: number },
	},
	-- Fields of a building that the others are never told about between two whole states
	OnlyMine = table.freeze({ Lacks = true, Rise = true }) :: { [string]: boolean },
})
