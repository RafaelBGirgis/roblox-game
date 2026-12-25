--!strict
-- What the player who does a deed of the Waking Meadow sees change. The parts are the server's (World/Deeds/Home);
-- far ones may be missing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Models = require(ReplicatedStorage.Shared.Models)

local Carries: { [string]: () -> Model } = {}
local Shows: { [string]: (folder: Folder, step: number, share: number, done: boolean) -> () } = {}

local RUNE, DULL_RUNE = Color3.fromRGB(127, 230, 242), Color3.fromRGB(96, 84, 64)
local GREEN, DULL_WHEAT = Color3.fromRGB(150, 212, 88), Color3.fromRGB(196, 200, 112)
local FLAT = math.rad(-74) -- how far the wheat lies over
local STEP = TweenInfo.new(0.25, Enum.EasingStyle.Linear) -- a little longer than from one call to the next
local MILLING = TweenInfo.new(2.4, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1)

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

-- With each stomp the water stands higher in the footprint, and what drinks from it comes up.
Shows.HomeDrum = function(folder: Folder, step: number, share: number, done: boolean): ()
	local full = if done then 1 elseif step == 1 then share else 0
	after(folder, full, done)
	local water = folder:FindFirstChild("Water")
	if water and water:IsA("BasePart") then
		local foot, low = water:GetAttribute("Foot"), water:GetAttribute("Low")
		if typeof(foot) == "CFrame" and type(low) == "number" then
			-- The first stomp already wets the bed: the water lies just below it
			local lift = if full > 0 then 0.35 + 0.65 * full else 0
			Models.Move(water, foot * CFrame.new(0, -low * (1 - lift), 0))
		end
	end
end

-- Row after row gets up behind the golem's back, greener and taller.
Shows.HomeWash = function(folder: Folder, step: number, share: number, done: boolean): ()
	local size = Models.Data("WorldHome", "YoungWheat").Size
	local way = if done then 1 elseif step == 1 then share else 0
	for _, child in folder:GetChildren() do
		if child.Name == "Wheat" and child:IsA("BasePart") then
			local foot, order = child:GetAttribute("Foot"), child:GetAttribute("Order")
			if typeof(foot) == "CFrame" and type(order) == "number" then
				local up = math.clamp((way - order) / (1 - order), 0, 1)
				up = up * up * (3 - 2 * up)
				child.Size = size * Vector3.new(1, 0.8 + 0.6 * up, 1)
				child.Color = DULL_WHEAT:Lerp(GREEN, up)
				Models.Move(child, foot * CFrame.Angles(FLAT * (1 - up), 0, 0))
			end
		end
	end
end

local milling: Tween? = nil

-- The sails turn faster the longer the run lasts. When it is done they go on by themselves, at a miller's pace.
Shows.HomeWhirl = function(folder: Folder, step: number, share: number, done: boolean): ()
	after(folder, 0, done)
	local sails = folder:FindFirstChild("Blade")
	if not (sails and sails:IsA("BasePart")) then
		return
	end
	local hub, turn = sails:GetAttribute("Hub"), sails:GetAttribute("Turn")
	if typeof(hub) ~= "CFrame" or type(turn) ~= "number" then
		return
	end
	if done and milling then
		return -- it is said twice that a deed is done
	elseif milling then
		milling:Cancel()
		milling = nil
	end
	if done then
		-- All four sails are alike: a quarter turn, again and again, has no seam
		Models.Move(sails, hub * CFrame.Angles(0, 0, turn))
		local onward = TweenService:Create(sails, MILLING, { CFrame = sails.CFrame * CFrame.Angles(0, 0, math.pi / 2) })
		milling = onward
		onward:Play()
	else
		local angle = if step == 1 then share * share * 40 else 0
		TweenService:Create(sails, STEP, { CFrame = hub * CFrame.Angles(0, 0, turn + angle) }):Play()
	end
end

-- The top beam of the stack is gone from when it is picked up; the hoist has its wheel up when it has come.
Shows.HomeBell = function(folder: Folder, step: number, _share: number, done: boolean): ()
	after(folder, 0, done)
	local taken = folder:FindFirstChild("Log3")
	if taken and taken:IsA("BasePart") then
		taken.Transparency = if step == 2 or done then 1 else 0
	end
	local waiting = folder:FindFirstChild("Waiting")
	if waiting and waiting:IsA("BasePart") then
		waiting.Transparency = if done then 1 else 0
	end
end

-- The runes wake one by one.
Shows.HomeSundial = function(folder: Folder, step: number, share: number, done: boolean): ()
	for _, child in folder:GetChildren() do
		if child.Name == "Rune" and child:IsA("BasePart") then
			local order = child:GetAttribute("Order")
			local lit = done or (step == 1 and type(order) == "number" and share >= order)
			child.Color = if lit then RUNE else DULL_RUNE
			child.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
end

-- The beam on the shoulder, for a golem 5 studs tall.
Carries.Log = function(): Model
	local model = Instance.new("Model")
	model.Name = "Log"
	local beam = Models.Place(model, "WorldHome", "Beam", CFrame.new(0, -0.6, 0), 0.31, { Name = "Log" })
	beam.Anchored = false
	beam.Massless = true
	model.PrimaryPart = beam
	return model
end

return { Carries = Carries, Shows = Shows }
