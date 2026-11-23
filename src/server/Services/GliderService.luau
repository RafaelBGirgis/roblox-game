--!strict
-- GliderService: the glider itself is flown by the client (it owns its character's physics); the server
-- only shows the glider wings to everyone when the client says it opened/closed it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Validate = require(Shared.Util.Validate)

local GliderService = {}

local WING_COLOR = Color3.fromRGB(255, 245, 225)
local STRIPE_COLOR = Color3.fromRGB(120, 200, 190)

local function newPart(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Fabric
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

local function addGlider(character: Model)
	removeGlider(character)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Glider"
	local wing = newPart("Wing", Vector3.new(11, 0.25, 3.2), WING_COLOR, model)
	wing.CFrame = root.CFrame * CFrame.new(0, 3.4, 0.4) * CFrame.Angles(math.rad(-8), 0, 0)
	for _, x in { -3.6, 0, 3.6 } do
		local stripe = newPart("Stripe", Vector3.new(1.2, 0.27, 3.22), STRIPE_COLOR, model)
		stripe.CFrame = wing.CFrame * CFrame.new(x, 0, 0)
	end
	for _, x in { -1, 1 } do
		local strut = newPart("Strut", Vector3.new(0.15, 3, 0.15), Color3.fromRGB(90, 70, 60), model)
		strut.CFrame = root.CFrame * CFrame.new(x, 1.9, 0.3)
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
			addGlider(character)
		else
			removeGlider(character)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		if player.Character then
			removeGlider(player.Character)
		end
	end)
end

return GliderService
