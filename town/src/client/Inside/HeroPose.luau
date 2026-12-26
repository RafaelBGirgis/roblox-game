--!strict
-- Keeps the limbs of the player's own hero where its figure has room for them (HeroLook.Turn), whatever Roblox's animations
-- ask for, and swings the heroes' tools in the mine: for a blow the arm goes further than that, and the whole body with it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Feel = require(Shared.Config.Deep.Feel)
local HeroLook = require(Shared.HeroLook)

local HeroPose = {}

local LIMBS: { [string]: string } = {
	LeftHip = "LeftUpperLeg",
	RightHip = "RightUpperLeg",
	LeftShoulder = "LeftUpperArm",
	RightShoulder = "RightUpperArm",
}
local WAIST, WAIST_PART = "Waist", "UpperTorso"
local LETS_GO = 0.14 -- seconds at the end in which the walk takes over again
local written: { [string]: CFrame } = {} -- the turn this script last wrote, by joint

type Strike = { Blow: Feel.Blow, Age: number, Length: number, StopUntil: number, Trace: Trail? }
local strikes: { [Model]: Strike } = {}

local function jointOf(character: Model, name: string, part: string): any
	local limb = character:FindFirstChild(part)
	local joint = (limb and limb:FindFirstChild(name)) :: any
	return if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then joint else nil
end

-- Blows ------------------------------------------------------------------------------------------------------------------

-- How a hero stands `age` seconds into a blow: the right arm, the left one, the body; and how much of it shows, 0..1.
function HeroPose.At(blow: Feel.Blow, age: number, length: number): (CFrame, CFrame, CFrame, number)
	local back = blow.Lands * 0.7
	local raised = math.clamp(age / back, 0, 1)
	raised = 1 - (1 - raised) ^ 2
	local swung = math.clamp((age - back) / (blow.Lands * 0.75), 0, 1)
	swung = 1 - (1 - swung) ^ 3
	local function at(pair: { number }): number
		return pair[1] + (pair[2] - pair[1]) * swung
	end
	local right = CFrame.Angles(0, math.rad(-at(blow.Aside)), 0) * CFrame.Angles(math.rad(at(blow.Arm)), 0, 0)
	local left = CFrame.Angles(math.rad(blow.Left * (1 - 1.6 * swung)), 0, math.rad(-16))
	local body = CFrame.Angles(0, math.rad(at(blow.Turn)), 0) * CFrame.Angles(math.rad(at(blow.Lean)), 0, 0)
	return right, left, body, math.min(raised, math.clamp((length - age) / LETS_GO, 0, 1))
end

-- The bright trace of the tool. It stays on the tool and is only switched on for a blow.
local function traceOf(character: Model, color: Color3): Trail?
	local kit = character:FindFirstChild(HeroLook.Folder)
	local tool = if kit then kit:FindFirstChild("Tool") else nil
	if tool == nil or not tool:IsA("BasePart") then
		return nil
	end
	local old = tool:FindFirstChild("Trace")
	if old and old:IsA("Trail") then
		return old
	end
	local half = tool.Size.Y / 2
	local trail = Instance.new("Trail")
	trail.Name = "Trace"
	for index, high in { half, -half * 0.4 } do
		local point = Instance.new("Attachment")
		point.Position = Vector3.new(0, high, 0)
		point.Parent = tool
		if index == 1 then
			trail.Attachment0 = point
		else
			trail.Attachment1 = point
		end
	end
	trail.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.7), color)
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Lifetime = 0.16
	trail.Enabled = false
	trail.Parent = tool
	return trail
end

-- The blow with this number of a row (Feel.Blows). `slower`: so many times longer.
function HeroPose.Strike(character: Model, number: number, color: Color3, slower: number?)
	local blow = Feel.Blows[(number - 1) % #Feel.Blows + 1]
	strikes[character] = {
		Blow = blow,
		Age = 0,
		Length = blow.Seconds * (slower or 1),
		StopUntil = 0,
		Trace = traceOf(character, color),
	}
end

-- Whoever strikes stands still for a moment, because the blow has met something.
function HeroPose.Stop(character: Model, seconds: number)
	local strike = strikes[character]
	if strike then
		strike.StopUntil = math.max(strike.StopUntil, os.clock() + seconds)
	end
end

local function swing(character: Model, strike: Strike)
	local right, left, body, share = HeroPose.At(strike.Blow, strike.Age, strike.Length)
	local arms: { [string]: CFrame } = { RightShoulder = right, LeftShoulder = left }
	for name, goal in arms do
		local joint = jointOf(character, name, LIMBS[name])
		if joint then
			joint.Transform = joint.Transform:Lerp(goal, share)
			written[name] = joint.Transform
		end
	end
	local waist = jointOf(character, WAIST, WAIST_PART)
	if waist then
		waist.Transform = waist.Transform:Lerp(body, share)
	end
end

-- Every frame ------------------------------------------------------------------------------------------------------------

local function hold(character: Model?)
	local kit = if character then character:FindFirstChild(HeroLook.Folder) else nil
	local kind = if kit and kit:GetAttribute("Meshed") == true then kit:GetAttribute("Kind") else nil
	if character == nil or type(kind) ~= "string" then
		return
	end
	for name, part in LIMBS do
		local joint = jointOf(character, name, part)
		if joint then
			local turn = joint.Transform :: CFrame
			-- A turn that is still ours was not animated anew this frame
			if turn ~= written[name] then
				joint.Transform = HeroLook.Turn(kind, name, turn)
				written[name] = joint.Transform
			end
		end
	end
end

-- After the animations and before their poses are used. `dt`: only where heroes strike.
function HeroPose.Step(character: Model?, dt: number?)
	hold(character)
	if dt == nil then
		return
	end
	local now = os.clock()
	for one, strike in strikes do
		if now >= strike.StopUntil then
			strike.Age += dt
		end
		local over = strike.Age >= strike.Length or one.Parent == nil
		if strike.Trace then
			strike.Trace.Enabled = not over and strike.Age < strike.Blow.Lands * 1.9
		end
		if over then
			strikes[one] = nil
		else
			swing(one, strike)
		end
	end
end

function HeroPose.Clear()
	for _, strike in strikes do
		if strike.Trace then
			strike.Trace.Enabled = false
		end
	end
	table.clear(strikes)
end

return table.freeze(HeroPose)
