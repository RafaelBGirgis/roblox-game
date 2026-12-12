--!strict
-- FestivalController: hub decorations while the Bloom Festival runs (workspace attribute "Festival").
-- Client-only cosmetics: a ring of bunting flags over the hub and drifting petal sparkles.

local FestivalController = {}

local FLAG_COLORS = {
	Color3.fromRGB(255, 130, 170),
	Color3.fromRGB(255, 210, 110),
	Color3.fromRGB(140, 220, 150),
	Color3.fromRGB(150, 190, 255),
	Color3.fromRGB(210, 160, 255),
}
local RADIUS = 34
local HEIGHT = 16
local FLAGS = 40

local folder: Folder? = nil

local function hubCenter(): Vector3?
	-- The hub model's pivot isn't meaningful on the client; its spawn pad is the hub's center.
	local world = workspace:FindFirstChild("World")
	local hub = world and world:FindFirstChild("Hub")
	local spawn = hub and hub:FindFirstChild("HubSpawn")
	return if spawn and spawn:IsA("BasePart") then spawn.Position else nil
end

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		(p :: any)[key] = value
	end
	return p
end

local function build()
	local center = hubCenter()
	if center == nil or folder then
		return
	end
	local root = Instance.new("Folder")
	root.Name = "FestivalDecor"
	local top = center + Vector3.new(0, HEIGHT, 0)
	for i = 1, FLAGS do
		local a0 = (i - 1) / FLAGS * math.pi * 2
		local a1 = i / FLAGS * math.pi * 2
		local p0 = top + Vector3.new(math.cos(a0) * RADIUS, 0, math.sin(a0) * RADIUS)
		local p1 = top + Vector3.new(math.cos(a1) * RADIUS, 0, math.sin(a1) * RADIUS)
		-- String sags a little between flags
		local mid = (p0 + p1) / 2 - Vector3.new(0, 0.4, 0)
		part({
			Name = "String",
			Size = Vector3.new(0.12, 0.12, (p1 - p0).Magnitude),
			CFrame = CFrame.lookAt(mid, mid + (p1 - p0)),
			Color = Color3.fromRGB(250, 245, 235),
			Parent = root,
		})
		local flag = Instance.new("WedgePart")
		flag.Anchored = true
		flag.CanCollide = false
		flag.CanQuery = false
		flag.CanTouch = false
		flag.CastShadow = false
		flag.Material = Enum.Material.SmoothPlastic
		flag.Size = Vector3.new(0.1, 1.6, 1.4)
		local tangent = (p1 - p0).Unit
		flag.CFrame = CFrame.lookAt(mid - Vector3.new(0, 0.9, 0), mid - Vector3.new(0, 0.9, 0) + tangent)
			* CFrame.Angles(math.pi, 0, 0)
		flag.Color = FLAG_COLORS[(i - 1) % #FLAG_COLORS + 1]
		flag.Parent = root
	end
	-- Petal sparkles drifting down over the hub
	local emitterPart = part({
		Name = "Petals",
		Size = Vector3.new(RADIUS * 2, 1, RADIUS * 2),
		CFrame = CFrame.new(top + Vector3.new(0, 6, 0)),
		Transparency = 1,
		Parent = root,
	})
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 170, 200), Color3.fromRGB(255, 230, 150))
	emitter.LightEmission = 0.4
	emitter.Size = NumberSequence.new(0.5)
	emitter.Lifetime = NumberRange.new(6, 9)
	emitter.Rate = 18
	emitter.Speed = NumberRange.new(2, 4)
	emitter.SpreadAngle = Vector2.new(30, 30)
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-60, 60)
	emitter.Parent = emitterPart
	root.Parent = workspace
	folder = root
end

local function clear()
	if folder then
		folder:Destroy()
		folder = nil
	end
end

local function update()
	if workspace:GetAttribute("Festival") == true then
		build()
	else
		clear()
	end
end

function FestivalController.Init(_self: any) end

function FestivalController.Start(_self: any)
	workspace:GetAttributeChangedSignal("Festival"):Connect(update)
	-- The world is built by the server; wait for the hub to replicate before decorating.
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		local hub = world and world:WaitForChild("Hub", 60)
		if hub and hub:WaitForChild("HubSpawn", 60) then
			update()
		end
	end)
end

return FestivalController
