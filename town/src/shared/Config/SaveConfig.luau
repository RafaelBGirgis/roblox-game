--!strict
-- Saving, and what happens while the giant is away.
local SaveConfig = {
	DataStoreName = "YouAreTheTown_v1", -- never change once live: a new name is an empty save
	StudioStoreSuffix = "_Studio", -- play-tests in Studio never touch live saves
	AutosaveSeconds = 60,
	SessionLockSeconds = 180, -- a lock this old belongs to a crashed server
	LoadTimeoutSeconds = 60,
	LoadRetrySeconds = 3,
	SaveAttempts = 4,
	SaveBackoffMaxSeconds = 30,
	ShutdownWaitSeconds = 25, -- Roblox stops a closing server after 30

	-- Away: the giant slept. The town mends itself and puts a little aside; it never starves or shrinks.
	AwayFromSeconds = 300, -- shorter absences change nothing
	AwayFullSeconds = 8 * 3600, -- after this long there is no more to gain
	AwayStoreShare = 0.6, -- stores are filled up to this share of capacity at most
}

return table.freeze(SaveConfig)
