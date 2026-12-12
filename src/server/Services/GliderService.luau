--!strict
-- GliderService: the glider itself is flown by the client (it owns its character's physics); the server
-- shows the glider wings to everyone when the client says it opened/closed it, in the player's chosen
-- skin. It also sells / equips glider skins (SetGlider remote): coin skins are bought once, achievement
-- skins unlock with their achievement.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GliderConfig = require(Shared.Config.GliderConfig)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local Validate = require(Shared.Util.Validate)

local GliderService = {}

local DataService: any
local FunnelService: any

local function newPart(name: string, size: Vector3, color: Color3, material: Enum.Material, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function removeGlider(character: Model)
	local existing = character:FindFirstChild("Glider")
	if existing then
		existing:Destroy()
	end
end

local function skinFor(player: Player): GliderConfig.Skin
	local data: Types.ProfileData? = DataService:GetData(player)
	return (data and GliderConfig.ById[data.GliderSkin]) or GliderConfig.ById[GliderConfig.Default]
end

local function addGlider(player: Player, character: Model)
	removeGlider(character)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then
		return
	end
	local skin = skinFor(player)
	local model = Instance.new("Model")
	model.Name = "Glider"
	local wing = newPart("Wing", Vector3.new(11, 0.25, 3.2), skin.Wing, skin.WingMaterial, model)
	wing.CFrame = root.CFrame * CFrame.new(0, 3.4, 0.4) * CFrame.Angles(math.rad(-8), 0, 0)
	for _, x in { -3.6, 0, 3.6 } do
		local stripe = newPart("Stripe", Vector3.new(1.2, 0.27, 3.22), skin.Stripe, skin.StripeMaterial, model)
		stripe.CFrame = wing.CFrame * CFrame.new(x, 0, 0)
	end
	for _, x in { -1, 1 } do
		local strut =
			newPart("Strut", Vector3.new(0.15, 3, 0.15), Color3.fromRGB(90, 70, 60), Enum.Material.Wood, model)
		strut.CFrame = root.CFrame * CFrame.new(x, 1.9, 0.3)
	end
	if skin.Trail then
		-- Contrail from both wing tips.
		local left = Instance.new("Attachment")
		left.Position = Vector3.new(-5.4, 0, 1.4)
		left.Parent = wing
		local right = Instance.new("Attachment")
		right.Position = Vector3.new(5.4, 0, 1.4)
		right.Parent = wing
		for _, tip in { left, right } do
			local tail = Instance.new("Attachment")
			tail.Position = tip.Position + Vector3.new(0, 0.3, 0)
			tail.Parent = wing
			local trail = Instance.new("Trail")
			trail.Attachment0 = tip
			trail.Attachment1 = tail
			trail.Lifetime = 0.8
			trail.Color = ColorSequence.new(skin.Trail)
			trail.Transparency = NumberSequence.new(0.2, 1)
			trail.LightEmission = 0.8
			trail.WidthScale = NumberSequence.new(1, 0)
			trail.Parent = wing
		end
	end
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = part
			weld.Parent = part
		end
	end
	model.Parent = character
end

local function setSkin(player: Player, skinId: string)
	local data: Types.ProfileData? = DataService:GetData(player)
	local skin = GliderConfig.ById[skinId]
	if data == nil or skin == nil then
		return
	end
	if not data.GlidersOwned[skinId] then
		if skin.Achievement then
			if not data.Achievements[skin.Achievement] then
				Remotes.FireClient("Notify", player, `Earn the achievement to unlock {skin.Name}.`, "Bad")
				return
			end
		elseif skin.Price > 0 then
			if not DataService:SpendCoins(player, skin.Price) then
				Remotes.FireClient(
					"Notify",
					player,
					`You need {Format.Number(skin.Price)} coins for {skin.Name}.`,
					"Bad"
				)
				return
			end
			if FunnelService then
				FunnelService:Economy(player, "Sink", skin.Price, "Shop", `Glider_{skinId}`)
			end
		end
		data.GlidersOwned[skinId] = true
		Remotes.FireClient("Notify", player, `Unlocked the {skin.Name} glider!`, "Good")
		Remotes.FireClient("Effect", player, "LevelUp")
	end
	data.GliderSkin = skinId
	DataService:MarkDirty(player)
end

function GliderService.Init(_self: any, services: any)
	DataService = services.DataService
	FunnelService = services.FunnelService
	services.StateService:AddProvider(function(player: Player, state: { [string]: any })
		local data: Types.ProfileData? = DataService:GetData(player)
		if data then
			state.GliderSkin = data.GliderSkin
			state.GlidersOwned = data.GlidersOwned
		end
	end)
end

function GliderService.Start(_self: any)
	Remotes.OnServerEvent("GliderState", function(player: Player, gliding: unknown)
		if not Validate.Boolean(gliding) then
			return
		end
		local character = player.Character
		if character == nil then
			return
		end
		if gliding then
			addGlider(player, character)
		else
			removeGlider(character)
		end
	end)
	Remotes.OnServerEvent("SetGlider", function(player: Player, skinId: unknown)
		if Validate.Key(skinId, GliderConfig.ById) then
			setSkin(player, skinId :: string)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		if player.Character then
			removeGlider(player.Character)
		end
	end)
end

return GliderService
