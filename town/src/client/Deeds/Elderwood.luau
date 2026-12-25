--!strict
-- What the player who does one of Elderwood's deeds sees change, on this screen only. The server built the parts
-- (server/World/Deeds/Elderwood); folders named "Hid..." are unseen until they are shown here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Models = require(ReplicatedStorage.Shared.Models)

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

-- The dark signs on the root stones are the server's; the lit ones shine
local function shine(folder: Folder, name: string)
	local own = folder:FindFirstChild(name)
	for _, item in if own then own:GetChildren() else {} do
		if item:IsA("BasePart") then
			item.Material = Enum.Material.Neon
		end
	end
end

local Carries = {}

-- A trunk for a golem 5 studs tall.
function Carries.Log(): Model
	local model = Instance.new("Model")
	model.Name = "Log"
	-- Its middle is the model's middle, so that the golem holds it there, and it lies across his arms
	local scale = 0.26
	local middle = Models.Data("WorldElderwood", "SawLog").At * scale
	local frame = CFrame.Angles(0, math.pi / 2, 0) * CFrame.new(-middle)
	local bark = Models.Place(model, "WorldElderwood", "SawLog", frame, scale, { Name = "Bark" })
	bark.Anchored, bark.Massless = false, true
	model.PrimaryPart = bark
	return model
end

local Shows: { [string]: Show } = {}

Shows.ElderwoodSawmill = function(folder: Folder, step: number, share: number, done: boolean)
	see(folder, "Log", step < 2 and not done)
	see(folder, "HidLog", step == 3)
	-- One stack after the other while they saw
	for index = 1, 3 do
		see(folder, `HidBoards{index}`, done or (step == 3 and share >= index / 3 - 0.05))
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
	see(folder, "HidYoung", done)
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
		shine(folder, `HidLit{index}`)
	end
	see(folder, "HidRing", done)
end

return { Carries = Carries, Shows = Shows }
