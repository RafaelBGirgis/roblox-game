--!strict
-- CompanionService: a small Sprout that follows its owner around (cosmetic, everyone sees it).
-- Players pick any seed x variant they have discovered in the Sprout Index (ProfileData.Companion holds
-- the Index key, "" = none). The companion is a physics model pulled toward a point beside the player by
-- AlignPosition / AlignOrientation; its network owner is the player, so their client moves it smoothly.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SproutModel = require(Shared.SproutModel)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local Validate = require(Shared.Util.Validate)

local CompanionService = {}

local DataService: any

local COMPANION_SCALE = 0.42
local OFFSET = CFrame.new(2.6, 0.4, 1.8) -- beside and slightly behind the player

local function parseKey(key: string): (string?, string?)
	local seedId, variant = string.match(key, "^(%w+)|(%w+)$")
	if seedId == nil then
		return nil, nil
	end
	return seedId, if variant == "Normal" then nil else variant
end

local function removeCompanion(character: Model)
	local existing = character:FindFirstChild("Companion")
	if existing then
		existing:Destroy()
	end
end

local function spawnCompanion(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if character == nil or root == nil then
		return
	end
	removeCompanion(character)
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil or data.Companion == "" or not data.Index[data.Companion] then
		return
	end
	local seedId, mutation = parseKey(data.Companion)
	if seedId == nil then
		return
	end
	local ok, model = pcall(SproutModel.Build, seedId :: string, mutation)
	if not ok then
		return
	end
	model.Name = "Companion"
	model:ScaleTo(COMPANION_SCALE)
	model:PivotTo(root.CFrame * OFFSET)
	local body = model.PrimaryPart :: BasePart
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = part ~= body
			if part ~= body then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = body
				weld.Part1 = part
				weld.Parent = part
			end
		end
	end
	-- Follow: align the body to an attachment beside the player.
	local target = Instance.new("Attachment")
	target.Name = "CompanionTarget"
	target.CFrame = OFFSET
	target.Parent = root
	local own = Instance.new("Attachment")
	own.Name = "CompanionAttachment"
	own.Parent = body
	local align = Instance.new("AlignPosition")
	align.Attachment0 = own
	align.Attachment1 = target
	align.Responsiveness = 18
	align.MaxForce = 1e5
	align.Parent = body
	local orient = Instance.new("AlignOrientation")
	orient.Attachment0 = own
	orient.Attachment1 = target
	orient.Responsiveness = 12
	orient.MaxTorque = 1e5
	orient.Parent = body
	model.Parent = character
	-- Let the owner's client simulate it (no server-side jitter).
	pcall(function()
		body:SetNetworkOwner(player)
	end)
	target.Destroying:Connect(function()
		model:Destroy()
	end)
	model.Destroying:Connect(function()
		if target.Parent then
			target:Destroy()
		end
	end)
end

function CompanionService.Init(_self: any, services: any)
	DataService = services.DataService
	DataService.ProfileLoaded:Connect(function(player: Player)
		spawnCompanion(player)
	end)
	services.StateService:AddProvider(function(player: Player, state: { [string]: any })
		local data: Types.ProfileData? = DataService:GetData(player)
		if data then
			state.Companion = data.Companion
		end
	end)
end

function CompanionService.Start(_self: any)
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("HumanoidRootPart", 10)
			task.wait(0.5)
			spawnCompanion(player)
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end

	Remotes.OnServerEvent("SetCompanion", function(player: Player, key: unknown)
		local data: Types.ProfileData? = DataService:GetData(player)
		if data == nil or not Validate.String(key, 40) then
			return
		end
		local value = key :: string
		if value ~= "" and not data.Index[value] then
			return -- only Sprouts you have discovered
		end
		data.Companion = value
		spawnCompanion(player)
		DataService:MarkDirty(player)
	end)
end

return CompanionService
