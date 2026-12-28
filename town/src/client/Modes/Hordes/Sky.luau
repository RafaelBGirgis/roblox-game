--!strict
-- Night for those who defend, whatever the hour is for everybody else. The server goes on writing its own hour into Lighting, so
-- whatever arrives is noted and written over, and is there again when the night is over.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hordes = require(ReplicatedStorage:WaitForChild("Shared").Config.Modes.Hordes)

local LOOK = Hordes.Look.Sky
local GOAL: { [string]: any } = {
	Ambient = LOOK.Ambient,
	OutdoorAmbient = LOOK.OutdoorAmbient,
	Brightness = LOOK.Brightness,
	ColorShift_Top = Color3.new(),
}

local Sky = {}

local real: { [string]: any } = {} -- what the server says
local set: { [string]: any } = {} -- what we wrote
local share, dark = 0, false
local running = false
local grade: ColorCorrectionEffect? = nil

local function write(name: string, value: any)
	(Lighting :: any)[name] = value
	set[name] = (Lighting :: any)[name] -- as it is kept, rounded
end

local function note(name: string)
	local now = (Lighting :: any)[name]
	if set[name] == nil or now ~= set[name] then
		real[name] = now
	end
end

-- As WorldService has it
local function isNight(clock: number): boolean
	return clock >= 18 or clock < 6
end

function Sky.Start()
	running, dark, share = true, true, 0
	table.clear(real)
	table.clear(set)
	local effect = Instance.new("ColorCorrectionEffect")
	effect.Name = "HordeNight"
	effect.Parent = Lighting
	grade = effect
end

-- Dawn: the sun comes back.
function Sky.Dawn()
	dark = false
end

-- From one hour to another, the shorter way round.
local function hour(from: number, to: number, at: number): number
	return (from + ((to - from + 12) % 24 - 12) * at) % 24
end

function Sky.Step(dt: number)
	if not running then
		return
	end
	share = math.clamp(share + (if dark then dt else -dt) / LOOK.FadeSeconds, 0, 1)
	local eased = share * share * (3 - 2 * share)
	note("ClockTime")
	write("ClockTime", hour(real.ClockTime, LOOK.Clock, eased))
	for name, goal in GOAL do
		note(name)
		local from = real[name]
		write(name, if type(goal) == "number" then from + (goal - from) * eased else from:Lerp(goal, eased))
	end
	if grade then
		grade.TintColor = Color3.new(1, 1, 1):Lerp(LOOK.Tint, eased)
	end
	-- Lamps, music and beasts go by this
	local want = eased > 0.5 or isNight(real.ClockTime)
	if workspace:GetAttribute("IsNight") ~= want then
		workspace:SetAttribute("IsNight", want)
	end
end

function Sky.Stop()
	if not running then
		return
	end
	running = false
	for name, value in real do
		(Lighting :: any)[name] = value
	end
	if type(real.ClockTime) == "number" then
		workspace:SetAttribute("IsNight", isNight(real.ClockTime))
	end
	if grade then
		grade:Destroy()
		grade = nil
	end
end

return Sky
