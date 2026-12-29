--!strict
-- Picks how much is drawn from the measured frame rate: down soon when the picture stutters, up only after a long
-- smooth stretch, and more slowly each time a raise did not last. Knows nothing about Roblox, so it can be tested.
local StyleConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.StyleConfig)

export type Name = "High" | "Medium" | "Low"

local ORDER: { Name } = { "Low", "Medium", "High" }
local AUTO = StyleConfig.AutoQuality

export type Picker = {
	Index: number, -- into ORDER
	Most: number,
	Frames: number, -- in the second being measured
	Seconds: number,
	Slow: number, -- seconds in a row under LowerBelow
	Smooth: number, -- and over RaiseAbove
	Settle: number,
	Patience: number, -- RaiseSeconds times this
	Raised: boolean, -- the last change was a raise
	Before: number, -- frame rate when it was last lowered
	Capped: boolean, -- the device holds the rate at 30 on purpose; drawing less does not help
}

local Quality = {}

function Quality.new(start: Name, most: Name): Picker
	return {
		Index = table.find(ORDER, start) or 2,
		Most = table.find(ORDER, most) or 3,
		Frames = 0,
		Seconds = 0,
		Slow = 0,
		Smooth = 0,
		Settle = AUTO.SettleSeconds * 2, -- everything loads at first
		Patience = 1,
		Raised = false,
		Before = 0,
		Capped = false,
	}
end

function Quality.Name(picker: Picker): Name
	return ORDER[picker.Index]
end

local function change(picker: Picker, by: number)
	picker.Index += by
	picker.Raised = by > 0
	picker.Slow, picker.Smooth = 0, 0
	picker.Settle = AUTO.SettleSeconds
end

local function near30(rate: number): boolean
	return math.abs(rate - 30) < 2
end

-- Call instead of Step while something else than the picture takes the time
function Quality.Hold(picker: Picker)
	picker.Frames, picker.Seconds, picker.Slow = 0, 0, 0
	picker.Settle = math.max(picker.Settle, AUTO.SettleSeconds)
end

-- Call once per frame. Returns true when the quality has changed.
function Quality.Step(picker: Picker, dt: number): boolean
	if dt > 0.5 then
		-- A loading screen or a phone in a pocket says nothing about the picture
		picker.Frames, picker.Seconds, picker.Slow, picker.Smooth = 0, 0, 0, 0
		return false
	end
	if picker.Settle > 0 then
		picker.Settle -= dt
		return false
	end
	picker.Frames += 1
	picker.Seconds += dt
	if picker.Seconds < 1 then
		return false
	end
	local rate = picker.Frames / picker.Seconds
	local span = picker.Seconds
	picker.Frames, picker.Seconds = 0, 0

	-- Exactly 30 before and after drawing less: battery saver. Give the picture back and judge against 30.
	if picker.Before > 0 then
		local before = picker.Before
		picker.Before = 0
		if near30(before) and near30(rate) then
			picker.Capped = true
			change(picker, 1)
			return true
		end
	end
	local lowerBelow = if picker.Capped then 25 else AUTO.LowerBelow
	picker.Slow = if rate < lowerBelow then picker.Slow + span else 0
	picker.Smooth = if rate > AUTO.RaiseAbove then picker.Smooth + span else 0

	if picker.Slow >= AUTO.LowerSeconds and picker.Index > 1 then
		if picker.Raised then
			picker.Patience *= AUTO.RaisePatience
		end
		change(picker, -1)
		picker.Before = if picker.Capped then 0 else rate
		return true
	elseif picker.Smooth >= AUTO.RaiseSeconds * picker.Patience and picker.Index < picker.Most then
		change(picker, 1)
		return true
	end
	return false
end

return table.freeze(Quality)
