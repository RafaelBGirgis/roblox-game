--!strict
-- The golem that waits outside while its player walks inside as a hero (HERO.md): a seated golem without a body in it.
-- Unseen anchored parts with the names of an R15 body hold the pose, Shared/Golem dresses them, and clients draw the
-- kingdom on it as on any other golem. Old Moss is made the same way (World/Moss).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Golem = require(Shared.Golem)
local GolemConfig = require(Shared.Config.GolemConfig)
local GolemShape = require(Shared.Config.GolemShape)
local InsideConfig = require(Shared.Config.InsideConfig)

local Sleeper = {}

local ROOT = Vector3.new(2, 2, 1) -- of an R15 body's root part

local function hold(model: Model, name: string, frame: CFrame, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = frame
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = model
	return part
end

-- `seat` is where the root of a golem is that sits there, `scale` its size, `kind` its stone, `seed` what makes it this
-- player's golem (their id), `name` what is written over it. Not in the world yet: the caller gives it its attributes
-- and a parent.
function Sleeper.Build(seat: CFrame, scale: number, kind: string, seed: number, name: string): Model
	local model = Instance.new("Model")
	model.Name = "SleepingGolem"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- clients draw towns on golems far away
	local root = hold(model, "HumanoidRootPart", seat, ROOT * scale)
	local frames = Golem.Frames(Golem.SitPose)
	for _, joint in GolemShape.Joints do
		local frame = frames[joint.Part]
		hold(model, joint.Part, seat * (frame.Rotation + frame.Position * scale), joint.Size * scale)
	end
	model.PrimaryPart = root
	local shell = Golem.Dress(model, scale, kind, seed)
	Golem.SetLids(shell, scale, InsideConfig.SleepLids, 0)
	model:SetAttribute("BodyScale", scale)
	model:SetAttribute("Sitting", true)
	model:SetAttribute("Sleeping", true)
	model:SetAttribute("ChestDoor", GolemConfig.DoorOpen)
	model:SetAttribute("Lids", InsideConfig.SleepLids)

	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local sign = Instance.new("BillboardGui")
		sign.Name = "Name"
		sign.Size = UDim2.fromOffset(260, 40)
		sign.StudsOffsetWorldSpace = Vector3.new(0, 1.4 * scale, 0)
		sign.MaxDistance = 520
		sign.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.GothamBold
		label.TextSize = 20
		label.TextColor3 = Color3.fromRGB(255, 252, 240)
		label.TextStrokeTransparency = 0.4
		label.Text = `{name} (inside)`
		label.Parent = sign
		sign.Parent = head
	end
	return model
end

return table.freeze(Sleeper)
