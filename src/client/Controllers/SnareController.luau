--!strict
-- SnareController: draws thorny vines around your own pedestals that have a Thornvine Snare armed
-- (column attribute "Snared"). Local-only, so raiders can't see where the snares are.
local Players = game:GetService("Players")

local SnareController = {}

local player = Players.LocalPlayer
local visuals: { [BasePart]: Model } = {}

local VINE = Color3.fromRGB(70, 120, 55)
local THORN = Color3.fromRGB(150, 60, 70)

local function build(column: BasePart): Model
	local model = Instance.new("Model")
	model.Name = "SnareVines"
	local radius = column.Size.X / 2 + 0.35
	local base = CFrame.new(column.Position) * CFrame.new(0, -column.Size.Y / 2 + 0.4, 0)
	for i = 1, 10 do
		local angle = i / 10 * math.pi * 2
		local spot = base * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -radius)
		local vine = Instance.new("Part")
		vine.Size = Vector3.new(0.35, 0.35, 1.4)
		vine.CFrame = spot * CFrame.Angles(0, math.pi / 2, 0.35 * (if i % 2 == 0 then 1 else -1))
		vine.Color = VINE
		local thorn = Instance.new("WedgePart")
		thorn.Size = Vector3.new(0.15, 0.6, 0.3)
		thorn.CFrame = spot * CFrame.new(0, 0.45, -0.15)
		thorn.Color = THORN
		for _, part in { vine, thorn } :: { BasePart } do
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Material = Enum.Material.Grass
			part.Parent = model
		end
	end
	model.Parent = workspace
	return model
end

local function update(column: BasePart)
	local island: any = column:FindFirstAncestorWhichIsA("Model")
	while island and island.Parent and island.Parent.Name ~= "Islands" do
		island = island.Parent:FindFirstAncestorWhichIsA("Model")
	end
	local mine = island ~= nil and island:GetAttribute("OwnerUserId") == player.UserId
	local wanted = mine and column:GetAttribute("Snared") == true
	local existing = visuals[column]
	if wanted and existing == nil then
		visuals[column] = build(column)
	elseif not wanted and existing then
		existing:Destroy()
		visuals[column] = nil
	end
end

local function watch(column: Instance)
	if not column:IsA("BasePart") or column:GetAttribute("PedestalIndex") == nil then
		return
	end
	column:GetAttributeChangedSignal("Snared"):Connect(function()
		update(column)
	end)
	update(column)
end

function SnareController.Init(_self: any) end

function SnareController.Start(_self: any)
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		local islands = world and world:WaitForChild("Islands", 60)
		if islands == nil then
			return
		end
		for _, descendant in islands:GetDescendants() do
			watch(descendant)
		end
		islands.DescendantAdded:Connect(watch)
		-- Re-check everything when islands change hands.
		for _, island in islands:GetChildren() do
			island:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
				for column in visuals do
					update(column)
				end
				for _, descendant in island:GetDescendants() do
					if descendant:IsA("BasePart") and descendant:GetAttribute("PedestalIndex") then
						update(descendant)
					end
				end
			end)
		end
	end)
end

return SnareController
