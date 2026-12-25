--!strict
-- What the player who does a deed of the Waking Meadow sees change. The parts are the server's (World/Deeds/Home);
-- far ones may be missing.
local Carries: { [string]: () -> Model } = {}
local Shows: { [string]: (folder: Folder, step: number, share: number, done: boolean) -> () } = {}

local GLOW = Color3.fromRGB(255, 214, 128)
local STONE = Color3.fromRGB(186, 182, 176)
local SKIN = Color3.fromRGB(250, 232, 180)

-- Shows the parts named "After": all when it is done, else those whose Order the share has reached.
local function after(folder: Folder, share: number, done: boolean)
	for _, child in folder:GetChildren() do
		if child.Name == "After" and child:IsA("BasePart") then
			local order = child:GetAttribute("Order")
			local seen = done or (share > 0 and type(order) == "number" and order > 0 and share >= order)
			child.Transparency = if seen then 0 else 1
		end
	end
end

-- Each thump pales the skin a little more towards gold and a flower shoots up.
Shows.HomeDrum = function(folder: Folder, step: number, share: number, done: boolean): ()
	after(folder, if step == 1 then share else 0, done)
	local skin = folder:FindFirstChild("Skin")
	if skin and skin:IsA("BasePart") then
		skin.Color = SKIN:Lerp(GLOW, if done then 1 else if step == 1 then share * 0.8 else 0)
	end
end

Shows.HomeWash = function(folder: Folder, step: number, share: number, done: boolean): ()
	after(folder, if step == 1 then share else 0, done)
end

-- The blades turn faster the longer the run lasts; when it is done they stand as crosses and the pennants are up.
Shows.HomeWhirl = function(folder: Folder, step: number, share: number, done: boolean): ()
	after(folder, 0, done)
	local angle = if step == 1 then share * share * 40 else 0
	for _, child in folder:GetChildren() do
		if child.Name == "Blade" and child:IsA("BasePart") then
			local hub, turn = child:GetAttribute("Hub"), child:GetAttribute("Turn")
			if typeof(hub) == "CFrame" and type(turn) == "number" then
				child.CFrame = hub * CFrame.Angles(0, 0, turn + angle + (if done then math.pi / 4 else 0))
			end
		end
	end
end

-- The top log of the pile is gone while it is carried; the beam and the bell hang when it has come.
Shows.HomeBell = function(folder: Folder, step: number, _share: number, done: boolean): ()
	after(folder, 0, done)
	local log = folder:FindFirstChild("Log3")
	if log and log:IsA("BasePart") then
		log.Transparency = if step == 2 then 1 else 0
	end
end

-- The hours light one by one.
Shows.HomeSundial = function(folder: Folder, step: number, share: number, done: boolean): ()
	after(folder, 0, done)
	for _, child in folder:GetChildren() do
		if child.Name == "Hour" and child:IsA("BasePart") then
			local order = child:GetAttribute("Order")
			local lit = done or (step == 1 and type(order) == "number" and share >= order)
			child.Color = if lit then GLOW else STONE
			child.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
end

-- A log on the shoulder, for a golem 5 studs tall.
Carries.Log = function(): Model
	local model = Instance.new("Model")
	model.Name = "Log"
	local function part(size: Vector3, offset: number, color: Color3, material: Enum.Material): Part
		local piece = Instance.new("Part")
		piece.Shape = Enum.PartType.Cylinder
		piece.Size = size
		piece.CFrame = CFrame.new(offset, 0, 0)
		piece.Color = color
		piece.Material = material
		piece.Anchored = false
		piece.Massless = true
		piece.CanCollide = false
		piece.CanQuery = false
		piece.CanTouch = false
		piece.TopSurface = Enum.SurfaceType.Smooth
		piece.BottomSurface = Enum.SurfaceType.Smooth
		piece.Parent = model
		return piece
	end
	local trunk = part(Vector3.new(4.4, 1, 1), 0, Color3.fromRGB(128, 88, 60), Enum.Material.Wood)
	for _, side in { -1, 1 } do
		local face =
			part(Vector3.new(0.12, 0.8, 0.8), side * 2.2, Color3.fromRGB(250, 232, 180), Enum.Material.SmoothPlastic)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = trunk
		weld.Part1 = face
		weld.Parent = face
	end
	model.PrimaryPart = trunk
	return model
end

return { Carries = Carries, Shows = Shows }
