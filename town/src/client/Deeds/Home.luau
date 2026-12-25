--!strict
-- What the player who does a deed of the Waking Meadow sees change. The parts are the server's (World/Deeds/Home);
-- far ones may be missing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Models = require(ReplicatedStorage.Shared.Models)

local Carries: { [string]: () -> Model } = {}
local Shows: { [string]: (folder: Folder, step: number, share: number, done: boolean) -> () } = {}

local GLOW = Color3.fromRGB(255, 214, 128)
local STONE = Color3.new(1, 1, 1) -- the model has its own colours
local SKIN = Color3.fromRGB(250, 232, 180)

-- Shows the parts named "After": all when it is done, else those whose Order the share has reached.
local function after(folder: Folder, share: number, done: boolean)
	for _, child in folder:GetChildren() do
		if child.Name == "After" and child:IsA("BasePart") then
			local order = child:GetAttribute("Order")
			local seen = done or (share > 0 and type(order) == "number" and order > 0 and share >= order)
			child.Transparency = if seen then 0 else 1
			local glow = child:FindFirstChild("Glow")
			if glow and glow:IsA("BasePart") then
				glow.Transparency = child.Transparency
			end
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

-- The sails turn faster the longer the run lasts; when it is done they stand still and the pennants are up.
Shows.HomeWhirl = function(folder: Folder, step: number, share: number, done: boolean): ()
	after(folder, 0, done)
	local angle = if step == 1 then share * share * 40 else 0
	for _, child in folder:GetChildren() do
		if child.Name == "Blade" and child:IsA("BasePart") then
			local hub, turn = child:GetAttribute("Hub"), child:GetAttribute("Turn")
			if typeof(hub) == "CFrame" and type(turn) == "number" then
				Models.Move(child, hub * CFrame.Angles(0, 0, turn + angle + (if done then math.pi / 4 else 0)))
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
	local log = Models.Place(model, "WorldNature", "Log", CFrame.new(0, -0.6, 0), 0.49, { Name = "Log" })
	log.Anchored = false
	log.Massless = true
	model.PrimaryPart = log
	return model
end

return { Carries = Carries, Shows = Shows }
