--!strict
-- Saving, and what happens while the giant is away.
local SaveConfig = {
	DataStoreName = "YouAreTheTown_v1", -- never change once live: a new name is an empty save
	StudioStoreSuffix = "_Studio", -- play-tests in Studio never touch live saves
	AutosaveSeconds = 60,
	MostBytes = 1_000_000, -- of one town as JSON; a full kingdom takes about 30 thousand, Roblox stores 4 million
	SessionLockSeconds = 180, -- a lock this old belongs to a crashed server; keep well above AutosaveSeconds
	LoadTimeoutSeconds = 60, -- then the player gets a town that is not kept, while loading goes on behind it
	LoadRetrySeconds = 3,
	LoadNoticeSeconds = 6, -- a player who waits longer than this is told why
	SaveAttempts = 4, -- while the player is here; the final save retries for as long as the server lives
	SaveBackoffMaxSeconds = 30,
	ShutdownWaitSeconds = 25, -- Roblox stops a closing server after 30

	-- Away: the giant slept. The town mends itself and puts a little aside; it never starves or shrinks.
	AwayFromSeconds = 300, -- shorter absences change nothing
	AwayFullSeconds = 8 * 3600, -- after this long there is no more to gain
	AwayStoreShare = 0.6, -- stores are filled up to this share of capacity at most
}

return table.freeze(SaveConfig)
