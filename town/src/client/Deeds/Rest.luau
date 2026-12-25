--!strict
-- Giants' Rest on the screen of whoever does a deed there: runes on the marks of the round, the lid breaking, the new
-- stones standing up, the bowl filling, and at the end of each the rune on the sleeper's stone waking.
-- Only looks: the parts are those of server/World/Deeds/Rest, found by name, and any of them may be missing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Models = require(Shared.Models)
local Sleepers = require(Shared.Config.Areas.RestSleepers)

local RUNES, ASLEEP = Sleepers.Runes, Sleepers.Asleep
local DRY, WET = Color3.new(1, 1, 1), Color3.fromRGB(196, 200, 200) -- of the bowl
local STRAW = Color3.fromRGB(196, 176, 140) -- over the green of a withered stalk

local function part(folder: Folder, name: string): BasePart?
	local found = folder:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

local function home(found: BasePart): CFrame
	local frame = found:GetAttribute("Home")
	return if typeof(frame) == "CFrame" then frame else found.CFrame
end

local function glow(found: Instance?, on: boolean, color: Color3?)
	if found and found:IsA("BasePart") then
		found.Color = if on then color or RUNES else ASLEEP
		found.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

-- The rune on the stone: dark until the deed is done.
local function rune(folder: Folder, done: boolean)
	glow(part(folder, "RuneGlow"), done)
end

-- How much of the deed is behind: whole steps and the share of the one going on.
local function past(step: number, share: number, index: number): number
	return if step > index then 1 elseif step == index then share else 0
end

local function runner(folder: Folder, step: number, _share: number, done: boolean)
	for index = 1, 3 do
		-- The next one burns warm, those behind have woken
		local mark = part(folder, `Mark{index}`)
		local reached = done or step > index + 1
		glow(
			if mark then mark:FindFirstChild("Glow") else nil,
			reached or step == index + 1,
			if reached then RUNES else Color3.fromRGB(255, 214, 140)
		)
	end
	rune(folder, done)
end

local function digger(folder: Folder, step: number, share: number, done: boolean)
	for index = 1, 2 do
		local wedge = part(folder, `Wedge{index}`)
		if wedge then
			local sunk = if done then 1 else past(step, share, index + 1)
			wedge.CFrame = home(wedge) + Vector3.new(0, -2.4 * sunk, 0)
		end
	end
	-- The lid cracks with every jump, then its halves slide apart and tip into the ground
	local broken = if done then 1 else past(step, share, 4)
	for index = 1, 2 do
		local half = part(folder, `Lid{index}`)
		if half then
			local side = half:GetAttribute("Side")
			local way = if typeof(side) == "number" then side else 1
			half.CFrame = (home(half) + Vector3.new(way * 9 * broken, -1.2 * broken, 0))
				* CFrame.Angles(0, 0, -way * 0.32 * broken)
		end
	end
	local deep = part(folder, "Deep")
	if deep then
		local open = done or step >= 5
		deep.Transparency = if open then 0.15 else 1
		deep.Material = Enum.Material.Neon
	end
	rune(folder, done)
end

local function gatherer(folder: Folder, step: number, _share: number, done: boolean)
	for index = 1, 3 do
		-- Taken from the yard when steps 1, 3, 5 are done; standing after steps 2, 4, 6
		local lost, held = part(folder, `Lost{index}`), part(folder, `Held{index}`)
		if lost then
			lost.Transparency = if done or step >= index * 2 then 1 else 0
		end
		if held then
			local stands = done or step > index * 2
			held.Transparency = if stands then 0 else 1
			local runes = held:FindFirstChild("Glow")
			if runes and runes:IsA("BasePart") then
				runes.Transparency = held.Transparency
				glow(runes, done)
			end
		end
	end
	rune(folder, done)
end

local function rain(folder: Folder, step: number, share: number, done: boolean)
	local poured = if done then 1 else past(step, share, 4)
	local water, bed = part(folder, "Water"), part(folder, "Bed")
	if water then
		water.Transparency = 1 - 0.75 * math.min(1, poured * 2)
	end
	if bed then
		bed.Color = DRY:Lerp(WET, poured)
	end
	for index = 1, 7 do
		-- One after the other they stand up; the bloom opens last
		local grown = math.clamp(poured * 7 - (index - 1) * 0.8, 0, 1)
		local stalk, bloom = part(folder, `Stalk{index}`), part(folder, `Bloom{index}`)
		if stalk then
			local base = home(stalk)
			local tall = 1.4 + 3 * grown
			stalk.Size = Vector3.new(stalk.Size.X, tall, stalk.Size.Z)
			stalk.CFrame = base + Vector3.new(0, (tall - 1.4) / 2, 0)
			stalk.Color = STRAW:Lerp(Color3.new(1, 1, 1), grown)
		end
		if bloom then
			bloom.Transparency = if grown >= 0.95 then 0 else 1
		end
	end
	rune(folder, done)
end

-- Things for the hand of a golem of scale 1: the framework scales them. The first part is the one that is held.
local function held(name: string, add: (model: Model) -> ()): Model
	local model = Instance.new("Model")
	model.Name = name
	add(model)
	for _, item in model:GetChildren() do
		local made = item :: BasePart
		made.Anchored, made.Massless = false, true
		local main = model.PrimaryPart
		if main then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = main, made
			weld.Parent = made
		else
			model.PrimaryPart = made
		end
	end
	return model
end

local function stone(): Model
	return held("RestStone", function(model)
		Models.Place(model, "WorldRest", "Block", CFrame.Angles(math.pi / 2, 0, 0), 0.24)
	end)
end

local function bowl(full: boolean): Model
	return held(if full then "RestBowlFull" else "RestBowl", function(model)
		Models.Place(model, "WorldRest", "Bowl", CFrame.new(), 1)
		if full then
			local water = Instance.new("Part")
			water.Name = "Water"
			water.Shape = Enum.PartType.Cylinder
			water.Size = Vector3.new(0.1, 1.24, 1.24)
			water.CFrame = CFrame.new(0, 0.42, 0) * CFrame.Angles(0, 0, math.pi / 2)
			water.Color = Color3.fromRGB(104, 170, 190)
			water.Material = Enum.Material.Glass
			water.Transparency = 0.2
			water.CanCollide, water.CanQuery, water.CanTouch, water.CastShadow = false, false, false, false
			water.Parent = model
		end
	end)
end

return {
	Carries = {
		RestStone = stone,
		RestBowl = function(): Model
			return bowl(false)
		end,
		RestBowlFull = function(): Model
			return bowl(true)
		end,
	},
	Shows = {
		RestRunner = runner,
		RestDigger = digger,
		RestGatherer = gatherer,
		RestRain = rain,
	},
}
