--!strict
-- BotPlayer: a stand-in for a Player object, so the services that work on players (islands, farming,
-- pedestals, stealing) can drive a bot through the same code paths. It answers the handful of Player
-- members the server actually uses; anything else reads as nil. Roblox APIs that need a real Player
-- (remotes, analytics, DataStores) are guarded where they are called - see Remotes.FireClient.
-- Also builds the bot's character: a blocky gardener with a straw hat, made from Parts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage:WaitForChild("Shared").Util.Signal)

local BotPlayer = {}

export type Bot = any

-- True for a bot stand-in (real players are Instances).
function BotPlayer.Is(player: any): boolean
	return type(player) == "table" and player.IsBot == true
end

function BotPlayer.new(userId: number, name: string): Bot
	local attributes: { [string]: any } = {}
	local attributeSignals: { [string]: any } = {}
	local bot = {
		IsBot = true,
		Name = `Bot_{name}`,
		DisplayName = `Bot {name}`,
		BotName = name,
		UserId = userId,
		Parent = Players :: Instance?, -- nil once the bot has left
		Character = nil :: Model?,
		CharacterAdded = Signal.new(),
	}
	function bot.GetAttribute(_self: any, key: string): any
		return attributes[key]
	end
	function bot.SetAttribute(_self: any, key: string, value: any)
		if attributes[key] ~= value then
			attributes[key] = value
			local signal = attributeSignals[key]
			if signal then
				signal:Fire()
			end
		end
	end
	function bot.GetAttributeChangedSignal(_self: any, key: string): any
		local signal = attributeSignals[key]
		if signal == nil then
			signal = Signal.new()
			attributeSignals[key] = signal
		end
		return signal
	end
	function bot.IsA(_self: any, className: string): boolean
		return className == "Player"
	end
	function bot.IsDescendantOf(_self: any, _ancestor: Instance): boolean
		return false
	end
	function bot.FindFirstChild(_self: any, _name: string): Instance?
		return nil
	end
	function bot.Kick(_self: any, _message: string?) end
	function bot.LoadCharacter(_self: any) end
	return bot
end

local SKIN = Color3.fromRGB(245, 205, 160)
local STRAW = Color3.fromRGB(232, 200, 110)
local TROUSERS = Color3.fromRGB(86, 96, 130)

local function part(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.Parent = parent
	return p
end

local function motor(name: string, part0: BasePart, part1: BasePart, c0: CFrame, c1: CFrame): Motor6D
	local joint = Instance.new("Motor6D")
	joint.Name = name
	joint.Part0 = part0
	joint.Part1 = part1
	joint.C0 = c0
	joint.C1 = c1
	joint.Parent = part0
	return joint
end

local function weldTo(base: BasePart, extra: BasePart, offset: CFrame)
	extra.CFrame = base.CFrame * offset
	extra.Massless = true
	extra.CanCollide = false
	extra.CanQuery = false
	extra.CanTouch = false
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = base
	weld.Part1 = extra
	weld.Parent = extra
	extra.Parent = base.Parent
end

-- Builds an R6-proportioned character at `cframe`. The model has attributes BotName and IsBot.
function BotPlayer.BuildCharacter(bot: Bot, shirt: Color3, cframe: CFrame, walkSpeed: number): Model
	local model = Instance.new("Model")
	model.Name = bot.Name
	model:SetAttribute("IsBot", true)
	model:SetAttribute("BotName", bot.DisplayName)

	local root = part("HumanoidRootPart", Vector3.new(2, 2, 1), shirt, model)
	root.Transparency = 1
	root.CFrame = cframe
	local torso = part("Torso", Vector3.new(2, 2, 1), shirt, model)
	torso.CanCollide = true
	local head = part("Head", Vector3.new(1.2, 1.2, 1.2), SKIN, model)
	head.CanCollide = true
	local leftArm = part("Left Arm", Vector3.new(1, 2, 1), shirt, model)
	local rightArm = part("Right Arm", Vector3.new(1, 2, 1), shirt, model)
	local leftLeg = part("Left Leg", Vector3.new(1, 2, 1), TROUSERS, model)
	local rightLeg = part("Right Leg", Vector3.new(1, 2, 1), TROUSERS, model)
	for _, limb in { torso, head, leftArm, rightArm, leftLeg, rightLeg } do
		limb.CFrame = cframe
	end

	motor("RootJoint", root, torso, CFrame.new(), CFrame.new())
	motor("Neck", torso, head, CFrame.new(0, 1, 0), CFrame.new(0, -0.6, 0))
	motor("Left Shoulder", torso, leftArm, CFrame.new(-1, 0.5, 0), CFrame.new(0.5, 0.5, 0))
	motor("Right Shoulder", torso, rightArm, CFrame.new(1, 0.5, 0), CFrame.new(-0.5, 0.5, 0))
	motor("Left Hip", torso, leftLeg, CFrame.new(-1, -1, 0), CFrame.new(-0.5, 1, 0))
	motor("Right Hip", torso, rightLeg, CFrame.new(1, -1, 0), CFrame.new(0.5, 1, 0))

	-- Position the limbs from the joints before adding welded extras.
	torso.CFrame = cframe
	head.CFrame = cframe * CFrame.new(0, 1.6, 0)

	-- Straw hat and a simple face (front is -Z).
	local brim = part("HatBrim", Vector3.new(0.2, 2.6, 2.6), STRAW, model)
	brim.Shape = Enum.PartType.Cylinder
	weldTo(head, brim, CFrame.new(0, 0.62, 0) * CFrame.Angles(0, 0, math.rad(90)))
	local crown = part("HatCrown", Vector3.new(0.7, 1.5, 1.5), STRAW, model)
	crown.Shape = Enum.PartType.Cylinder
	weldTo(head, crown, CFrame.new(0, 1, 0) * CFrame.Angles(0, 0, math.rad(90)))
	local band = part("HatBand", Vector3.new(0.18, 1.56, 1.56), shirt, model)
	band.Shape = Enum.PartType.Cylinder
	weldTo(head, band, CFrame.new(0, 0.78, 0) * CFrame.Angles(0, 0, math.rad(90)))
	for _, x in { -0.28, 0.28 } do
		local eye = part("Eye", Vector3.new(0.2, 0.26, 0.1), Color3.fromRGB(40, 36, 52), model)
		weldTo(head, eye, CFrame.new(x, 0.08, -0.6))
	end
	local smile = part("Smile", Vector3.new(0.5, 0.1, 0.1), Color3.fromRGB(150, 70, 70), model)
	weldTo(head, smile, CFrame.new(0, -0.28, -0.6))

	-- The game's own name tag, so it is always clear this gardener is a bot.
	local tag = Instance.new("BillboardGui")
	tag.Name = "NameTag"
	tag.Size = UDim2.fromScale(7, 1.2)
	tag.StudsOffset = Vector3.new(0, 2.7, 0)
	tag.MaxDistance = 140
	tag.Adornee = head
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = bot.DisplayName
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeColor3 = Color3.fromRGB(58, 48, 82)
	label.TextStrokeTransparency = 0
	label.Parent = tag
	tag.Parent = head

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- replaced by NameTag
	humanoid.DisplayName = bot.DisplayName
	humanoid.WalkSpeed = walkSpeed
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.Parent = model
	model.PrimaryPart = root
	return model
end

return BotPlayer
