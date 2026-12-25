--!strict
-- What the people of a home miss, in a bubble over its roof: a dot in the good's colour and its name.
-- A bubble hangs from an Attachment in the golem's body, so it needs no parts and follows without lag.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityPeopleConfig = require(Shared.Config.CityPeopleConfig)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local KingdomTypes = require(Shared.KingdomTypes)
local PeopleConfig = require(Shared.Config.PeopleConfig)

type KingdomState = KingdomTypes.KingdomState
export type Bubble = { Hook: Attachment, Gui: BillboardGui, Dot: Frame, Label: TextLabel, Need: string }

local ThoughtBubbles = {}

local PAPER = Color3.fromRGB(255, 252, 244)
local INK = Color3.fromRGB(74, 58, 60)
local SERVICE = Color3.fromRGB(214, 120, 150)
local FOOD = Color3.fromRGB(226, 132, 88)

-- The most missed need of each rank; nil for a rank that has all it wants or nobody in it.
function ThoughtBubbles.Missing(state: KingdomState, rank: string): string?
	if (state.People[rank :: any] or 0) < 1 then
		return nil
	end
	local worst: string? = nil
	local least = CityPeopleConfig.NeedBelow
	for need, met in state.Needs[rank :: any] or {} do
		if met < least or (met == least and worst and need < worst) then
			worst, least = need, met
		end
	end
	return worst
end

function ThoughtBubbles.RankOf(level: number): string
	return PeopleConfig.Order[math.clamp(level, 1, #PeopleConfig.Order)]
end

function ThoughtBubbles.Name(need: string): (string, Color3)
	local good = GoodsConfig[need]
	if good then
		return good.Name, good.Color
	elseif need == "Food" then
		return "Food", FOOD
	end
	return CityPeopleConfig.Services[need] or need, SERVICE
end

local function round(parent: Instance, corner: number)
	local shape = Instance.new("UICorner")
	shape.CornerRadius = UDim.new(corner, 0)
	shape.Parent = parent
end

local function newBubble(): Bubble
	local hook = Instance.new("Attachment")
	hook.Name = "Thought"
	local gui = Instance.new("BillboardGui")
	gui.Name = "Thought"
	gui.AlwaysOnTop = true -- a cave's ceiling would cut it off
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.StudsOffsetWorldSpace = Vector3.zero
	gui.SizeOffset = Vector2.new(0, 0.5) -- its foot is over the roof
	local cloud = Instance.new("Frame")
	cloud.Name = "Cloud"
	cloud.BackgroundColor3 = PAPER
	cloud.BorderSizePixel = 0
	cloud.Size = UDim2.new(1, 0, 0, 26)
	cloud.Parent = gui
	round(cloud, 0.5)
	-- Two little ones lead down to who is thinking
	for i, size in { 8, 5 } do
		local puff = Instance.new("Frame")
		puff.BackgroundColor3 = PAPER
		puff.BorderSizePixel = 0
		puff.AnchorPoint = Vector2.new(0.5, 0)
		puff.Position = UDim2.new(0.5, -4 + i * 3, 0, 18 + i * 10)
		puff.Size = UDim2.fromOffset(size, size)
		puff.Parent = gui
		round(puff, 0.5)
	end
	local dot = Instance.new("Frame")
	dot.Name = "Good"
	dot.BorderSizePixel = 0
	dot.Position = UDim2.fromOffset(6, 5)
	dot.Size = UDim2.fromOffset(16, 16)
	dot.Parent = cloud
	round(dot, 0.5)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(26, 0)
	label.Size = UDim2.new(1, -34, 1, 0)
	label.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Heavy)
	label.TextSize = 15
	label.TextColor3 = INK
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = cloud
	gui.Parent = hook
	return { Hook = hook, Gui = gui, Dot = dot, Label = label, Need = "" }
end

-- Makes `bubble` (or a new one) show a need at a place in studs from the middle of a body part.
function ThoughtBubbles.Show(bubble: Bubble?, need: string, body: BasePart, at: Vector3, within: number): Bubble
	local shown = bubble or newBubble()
	if shown.Need ~= need then
		shown.Need = need
		local name, color = ThoughtBubbles.Name(need)
		shown.Label.Text = name
		shown.Dot.BackgroundColor3 = color
		shown.Gui.Size = UDim2.fromOffset(38 + #name * 9, 46)
	end
	shown.Gui.MaxDistance = within
	shown.Hook.Position = at
	shown.Hook.Parent = body
	return shown
end

function ThoughtBubbles.Hide(bubble: Bubble)
	bubble.Hook.Parent = nil
end

function ThoughtBubbles.Destroy(bubble: Bubble)
	bubble.Hook:Destroy()
end

return table.freeze(ThoughtBubbles)
