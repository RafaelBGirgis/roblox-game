--!strict
-- What the air is like at a place: the moods of Config/MoodConfig, mixed by how much each area has to say there. Pure.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Land = require(script.Parent.Land)
local MoodConfig = require(Shared.Config.MoodConfig)

type Values = { [string]: any }

local Mood = {}

-- From one towards the other, share 0..1; the answer is a new table.
function Mood.Between(from: MoodConfig.Mood, to: MoodConfig.Mood, share: number): MoodConfig.Mood
	local mixed: Values = {}
	for name, value in from :: any do
		local goal = (to :: any)[name]
		mixed[name] = if type(value) == "number" then value + (goal - value) * share else value:Lerp(goal, share)
	end
	return mixed :: any
end

-- The mood of a place. Neutral out at sea past the unseen wall (Battle Isle) and high above the land (the mine).
function Mood.At(position: Vector3, isNight: boolean): MoodConfig.Mood
	if position.Y > MoodConfig.Above or not Land.IsInside(position.X, position.Z) then
		return MoodConfig.Neutral
	end
	local mixed: MoodConfig.Mood = MoodConfig.Neutral
	local sum = 0
	for id, share in Land.SharesAt(position.X, position.Z) do
		-- One after the other, each by its part of what has been mixed so far
		sum += share
		if sum > 0 then
			mixed = Mood.Between(mixed, MoodConfig.Moods[id], share / sum)
		end
	end
	return if isNight then Mood.Between(MoodConfig.NightAir, mixed, MoodConfig.Night) else mixed
end

return table.freeze(Mood)
