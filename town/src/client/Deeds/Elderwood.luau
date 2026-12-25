--!strict
-- What the player who does one of Elderwood's deeds sees change, on this screen only. The server built the parts
-- (server/World/Deeds/Elderwood); folders named "Hid..." are unseen until they are shown here.
local TweenService = game:GetService("TweenService")

type Show = (folder: Folder, step: number, share: number, done: boolean) -> ()

local function see(folder: Folder, name: string, seen: boolean)
	local own = folder:FindFirstChild(name)
	if own == nil then
		return
	end
	for _, item in own:GetDescendants() do
		if item:IsA("BasePart") then
			item.Transparency = if seen then 0 else 1
		end
	end
end

local function part(size: Vector3, color: Color3, shape: Enum.PartType): Part
	local made = Instance.new("Part")
	made.Shape = shape
	made.Size = size
	made.Color = color
	made.Material = Enum.Material.Wood
	made.Anchored = false
	made.Massless = true
	made.CanCollide, made.CanQuery, made.CanTouch = false, false, false
	made.TopSurface, made.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return made
end

local function weld(model: Model, root: BasePart, other: BasePart, offset: CFrame)
	other.CFrame = root.CFrame * offset
	local joint = Instance.new("WeldConstraint")
	joint.Part0, joint.Part1 = root, other
	joint.Parent = other
	other.Parent = model
end

local Carries = {}

-- A log for a golem 5 studs tall.
function Carries.Log(): Model
	local model = Instance.new("Model")
	model.Name = "Log"
	local bark = part(Vector3.new(4.4, 1.1, 1.1), Color3.fromRGB(138, 92, 62), Enum.PartType.Cylinder)
	bark.Parent = model
	model.PrimaryPart = bark
	local ends = part(Vector3.new(4.5, 0.86, 0.86), Color3.fromRGB(240, 208, 150), Enum.PartType.Cylinder)
	weld(model, bark, ends, CFrame.new())
	local twig = part(Vector3.new(0.9, 0.3, 0.3), Color3.fromRGB(138, 92, 62), Enum.PartType.Cylinder)
	weld(model, bark, twig, CFrame.new(1, 0.6, 0) * CFrame.Angles(0, 0, math.rad(60)))
	local leaf = part(Vector3.new(0.6, 0.6, 0.6), Color3.fromRGB(108, 182, 78), Enum.PartType.Ball)
	weld(model, bark, leaf, CFrame.new(1.3, 1.05, 0))
	return model
end

local Shows: { [string]: Show } = {}

Shows.ElderwoodSawmill = function(folder: Folder, step: number, share: number, done: boolean)
	see(folder, "Log", step < 2 and not done)
	see(folder, "HidLog", step == 3)
	see(folder, "HidPlanks", done)
	local blade = folder:FindFirstChild("Blade")
	local home = if blade then blade:GetAttribute("Home") else nil
	if blade and blade:IsA("BasePart") and typeof(home) == "CFrame" then
		-- The saw turns while the log lies on the bench
		blade.CFrame = home * CFrame.Angles(if step == 3 then share * 40 else 0, 0, 0)
	end
end

local fallen: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any

Shows.ElderwoodCones = function(folder: Folder, step: number, share: number, done: boolean)
	local down = if done then 4 elseif step == 1 then math.floor(share * 4 + 0.01) else 0
	for bunch = 1, 4 do
		local own = folder:FindFirstChild(`Cones{bunch}`)
		for index, cone in if own then own:GetChildren() else {} do
			local home, fall = cone:GetAttribute("Home"), cone:GetAttribute("Fall")
			if not cone:IsA("BasePart") or typeof(home) ~= "CFrame" or type(fall) ~= "number" then
				continue
			end
			local shaken = bunch <= down
			if shaken and not fallen[cone] then
				fallen[cone] = true
				local lying = CFrame.new(home.Position - Vector3.new(0, fall, 0)) * CFrame.Angles(1.4, index, 0)
				local info = TweenInfo.new(0.5 + index * 0.12, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out)
				TweenService:Create(cone, info, { CFrame = lying }):Play()
			elseif not shaken and fallen[cone] then
				fallen[cone] = nil
				cone.CFrame = home
			end
		end
	end
	see(folder, "HidBasket", done)
end

Shows.ElderwoodShy = function(folder: Folder, step: number, share: number, done: boolean)
	-- One more comes out for every fifth of the waiting; they all stay for the gifts
	for index = 1, 5 do
		see(folder, `HidShy{index}`, done or (step == 1 and share >= index / 5 - 0.1))
	end
	see(folder, "HidGifts", done)
end

Shows.ElderwoodCaps = function(folder: Folder, step: number, _share: number, done: boolean)
	for index = 1, 3 do
		see(folder, `HidLit{index}`, done or step > index)
	end
	see(folder, "HidRing", done)
end

return { Carries = Carries, Shows = Shows }
