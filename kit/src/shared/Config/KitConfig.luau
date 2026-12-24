--!strict
-- Every number and name the kit uses. A new game copies this file and changes it; the services stay as they are.
local KitConfig = {}

export type BoardPeriod = "AllTime" | "Weekly" | "Daily"

export type BoardDefinition = {
	StoreName: string,
	Period: BoardPeriod,
}

export type RunRules = {
	MinScore: number, -- no honest run can score less; what stops a claimed 0 when LowerIsBetter
	MaxScore: number, -- no honest run can score more
	MaxPointsPerSecond: number, -- fastest honest scoring, averaged over the run
	StartAllowance: number, -- points allowed on top of the rate, for a big first hit
	MinSeconds: number, -- a finished run can't be shorter
}

-- Saving -----------------------------------------------------------------------------------------
KitConfig.DataStoreName = "ScoreGame_Profiles_v1" -- change per game, then never again: a new name is an empty save
KitConfig.StudioStoreSuffix = "_Studio" -- play-tests in Studio never touch live saves
KitConfig.AutosaveSeconds = 60
KitConfig.SessionLockSeconds = 180 -- a lock this old belongs to a crashed server; keep well above AutosaveSeconds
KitConfig.LoadTimeoutSeconds = 60 -- then the player is asked to rejoin; keep above SaveBackoffMaxSeconds + 10
KitConfig.LoadRetrySeconds = 3
KitConfig.SaveAttempts = 4 -- while the player is here; the final save retries for as long as the server lives
KitConfig.SaveBackoffMaxSeconds = 30
KitConfig.ShutdownWaitSeconds = 25 -- Roblox stops a closing server after 30

-- Runs -------------------------------------------------------------------------------------------
-- Scores are whole numbers, because global boards store nothing else. Score a time in milliseconds.
KitConfig.LowerIsBetter = false -- true for games scored by time or number of tries
KitConfig.MaxRunSeconds = 600 -- a run still open after this is closed
-- Limits for scores a client reports. nil = client-reported scores are refused. Measure real play before setting it.
KitConfig.RunRules = nil :: RunRules?

-- Leaderboards -----------------------------------------------------------------------------------
KitConfig.Boards = {
	Best = { StoreName = "ScoreGame_Best_v1", Period = "AllTime" },
	Week = { StoreName = "ScoreGame_Week_v1", Period = "Weekly" },
	Today = { StoreName = "ScoreGame_Today_v1", Period = "Daily" },
} :: { [string]: BoardDefinition }
KitConfig.BoardSize = 10
KitConfig.BoardRefreshSeconds = 60
KitConfig.BoardShutdownSeconds = 25 -- how long a closing server keeps trying to store waiting scores

-- Purchases --------------------------------------------------------------------------------------
KitConfig.ReceiptWaitSeconds = 60 -- how long a receipt waits for the buyer's save to load
KitConfig.MaxStoredPurchaseIds = 100

return KitConfig
