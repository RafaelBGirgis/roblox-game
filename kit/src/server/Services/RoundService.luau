--!strict
-- RoundService: one player's run from start to score. Several players can be on a server, each in their own run.
--
-- The game calls Begin when a run starts, then either
--   * AddPoints as the server sees points being scored, and Finish(player) at the end (preferred), or
--   * FinishClaimed(player, score) with a score the client reported, which must pass KitConfig.RunRules.
-- Finished fires for every run that counts; best scores, boards and analytics follow from it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local KitConfig = require(Shared.Config.KitConfig)
local ProfileTemplate = require(Shared.ProfileTemplate)
local RunCheck = require(Shared.RunCheck)
local Signal = require(Shared.Util.Signal)
local Validate = require(Shared.Util.Validate)

type Run = { StartedAt: number, Points: number }

export type RunResult = {
	Score: number,
	Seconds: number,
	Best: number,
	PreviousBest: number?, -- nil on the first finished run
	IsNewBest: boolean,
	RunNumber: number, -- lifetime
}

local RoundService = {
	Started = Signal.new(), -- (player: Player, runNumber: number) runNumber this run will have if it finishes
	Finished = Signal.new(), -- (player: Player, result: RunResult)
	Rejected = Signal.new(), -- (player: Player, reason: string)
	Priority = 10,
}

local ProfileService: any
local runs: { [Player]: Run } = {}

-- Starts a run; one that is still open is dropped. False while the player's save is loading.
function RoundService.Begin(_self: any, player: Player): boolean
	local data = ProfileService:GetData(player)
	if data == nil then
		return false
	end
	local run: Run = { StartedAt = os.clock(), Points = 0 }
	runs[player] = run
	task.delay(KitConfig.MaxRunSeconds, function()
		if runs[player] == run then
			runs[player] = nil
			RoundService.Rejected:Fire(player, "ran out of time")
		end
	end)
	RoundService.Started:Fire(player, data.Runs + 1)
	return true
end

-- Adds points (whole numbers) the server itself saw being scored; a total never drops below 0. Returns the run's total, or nil when no run is open.
function RoundService.AddPoints(_self: any, player: Player, points: number): number?
	assert(Validate.Integer(points), "points must be a whole number")
	local run = runs[player]
	if run == nil then
		return nil
	end
	run.Points = math.max(0, run.Points + points)
	return run.Points
end

function RoundService.Cancel(_self: any, player: Player)
	runs[player] = nil
end

local function complete(player: Player, data: ProfileTemplate.ProfileData, score: number, seconds: number): RunResult
	local previousBest: number? = data.Best
	local isNewBest = RunCheck.IsBetter(score, previousBest, KitConfig.LowerIsBetter)
	local best = if isNewBest then score else previousBest :: number
	data.Best = best
	data.Runs += 1
	local result: RunResult = {
		Score = score,
		Seconds = seconds,
		Best = best,
		PreviousBest = previousBest,
		IsNewBest = isNewBest,
		RunNumber = data.Runs,
	}
	RoundService.Finished:Fire(player, result)
	return result
end

-- Ends the run with the points the server counted. Nil when no run is open.
function RoundService.Finish(_self: any, player: Player): RunResult?
	local run = runs[player]
	local data = ProfileService:GetData(player)
	if run == nil or data == nil then
		return nil
	end
	runs[player] = nil
	return complete(player, data, run.Points, os.clock() - run.StartedAt)
end

-- Ends the run with a score from the client. Nil when no run is open or the score isn't believable.
-- Pass the remote's argument straight in: whatever arrives, even nothing, is checked.
function RoundService.FinishClaimed(_self: any, player: Player, claimedScore: unknown): RunResult?
	local run = runs[player]
	local data = ProfileService:GetData(player)
	if run == nil or data == nil then
		return nil
	end
	runs[player] = nil
	local seconds = os.clock() - run.StartedAt
	local ok, reason = RunCheck.Claimed(claimedScore, seconds, KitConfig.RunRules)
	if not ok then
		warn(`[RoundService] score from {player.Name} refused: {reason}`)
		RoundService.Rejected:Fire(player, reason)
		return nil
	end
	return complete(player, data, claimedScore :: number, seconds)
end

function RoundService.Init(_self: any, services: any)
	ProfileService = services.ProfileService
end

function RoundService.Start(_self: any)
	Players.PlayerRemoving:Connect(function(player: Player)
		runs[player] = nil
	end)
end

return RoundService
