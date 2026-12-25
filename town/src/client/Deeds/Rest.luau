--!strict
-- Giants' Rest on the screen of whoever does a deed there: lamps on the waymarks, the lid breaking, the hand filling and
-- closing, the dry garden in bloom, and at the end of each the rune on its stone lighting up.
-- Only looks: the parts are those of server/World/Deeds/Rest, found by name, and any of them may be missing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RuneConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.RuneConfig)

local DULL = Color3.fromRGB(96, 94, 90)
local SOIL = Color3.fromRGB(150, 122, 86)
local WET = Color3.fromRGB(96, 76, 58)
local LEAF = Color3.fromRGB(112, 176, 84)

local function part(folder: Folder, name: string): BasePart?
	local found = folder:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

local function home(found: BasePart): CFrame
	local frame = found:GetAttribute("Home")
	return if typeof(frame) == "CFrame" then frame else found.CFrame
end

local function glow(found: BasePart?, on: boolean, color: Color3)
	if found then
		found.Color = if on then color else DULL
		found.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

-- The rune on the stone: dark until the deed is done.
local function rune(folder: Folder, id: string, done: boolean)
	local color = RuneConfig[id].Color
	glow(part(folder, "Rune"), done, color:Lerp(Color3.new(1, 1, 1), 0.25))
	glow(part(folder, "RuneGlow"), done, color)
end

-- How much of the deed is behind: whole steps and the share of the one going on.
local function past(step: number, share: number, index: number): number
	return if step > index then 1 elseif step == index then share else 0
end

local function runner(folder: Folder, step: number, _share: number, done: boolean)
	for index = 1, 3 do
		-- The next one burns pale, those behind burn gold
		local mark = part(folder, `Mark{index}`)
		local reached = done or step > index + 1
		glow(
			mark,
			reached or step == index + 1,
			if reached then RuneConfig.Runner.Color else Color3.fromRGB(255, 244, 214)
		)
	end
	rune(folder, "Runner", done)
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
	rune(folder, "Digger", done)
end

local function gatherer(folder: Folder, step: number, share: number, done: boolean)
	for index = 1, 3 do
		-- Found at steps 2, 4, 6; in the hand after steps 3, 5, 7
		local lost, held = part(folder, `Lost{index}`), part(folder, `Held{index}`)
		if lost then
			lost.Transparency = if done or step > index * 2 then 1 else 0
		end
		if held then
			held.Transparency = if done or step > index * 2 + 1 then 0 else 1
		end
	end
	local closed = if done then 1 else past(step, share, 8)
	for index = 1, 4 do
		local finger = part(folder, `Finger{index}`)
		local knuckle = if finger then finger:GetAttribute("Knuckle") else nil
		if finger and typeof(knuckle) == "CFrame" then
			-- Turns about its knuckle, over the stones
			finger.CFrame = knuckle * CFrame.Angles(0, 0, 0.9 * closed) * knuckle:ToObjectSpace(home(finger))
		end
	end
	rune(folder, "Gatherer", done)
end

local function rain(folder: Folder, step: number, share: number, done: boolean)
	local poured = if done then 1 else past(step, share, 4)
	local water, bed = part(folder, "Water"), part(folder, "Bed")
	if water then
		water.Transparency = 1 - 0.55 * math.min(1, poured * 2)
	end
	if bed then
		bed.Color = SOIL:Lerp(WET, poured)
	end
	for index = 1, 7 do
		-- One after the other they stand up; the bloom opens last
		local grown = math.clamp(poured * 7 - (index - 1) * 0.8, 0, 1)
		local stalk, bloom = part(folder, `Stalk{index}`), part(folder, `Bloom{index}`)
		if stalk then
			local base = home(stalk)
			local tall = 1.4 + 3 * grown
			stalk.Size = Vector3.new(0.5, tall, 0.5)
			stalk.CFrame = base + Vector3.new(0, (tall - 1.4) / 2, 0)
			stalk.Color = SOIL:Lerp(LEAF, grown)
		end
		if bloom then
			bloom.Transparency = if grown >= 0.95 then 0 else 1
		end
	end
	rune(folder, "Rain", done)
end

local function piece(model: Model, size: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?): Part
	local made = Instance.new("Part")
	made.Anchored = false
	made.Massless = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	made.Size = size
	made.CFrame = offset
	made.Color = color
	made.Shape = shape or Enum.PartType.Block
	made.Material = Enum.Material.Slate
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.Parent = model
	local main = model.PrimaryPart
	if main == nil then
		model.PrimaryPart = made
	else
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = main, made
		weld.Parent = made
	end
	return made
end

-- For a golem of scale 1: the framework scales it.
local function stone(): Model
	local model = Instance.new("Model")
	model.Name = "RestStone"
	piece(model, Vector3.one * 1.3, CFrame.new(), Color3.fromRGB(226, 170, 110), Enum.PartType.Ball)
	piece(model, Vector3.one * 0.7, CFrame.new(0.4, 0.3, 0.2), Color3.fromRGB(206, 150, 96), Enum.PartType.Ball)
	piece(model, Vector3.new(0.5, 0.12, 0.5), CFrame.new(-0.2, 0.62, 0), LEAF)
	return model
end

local function bowl(full: boolean): Model
	local model = Instance.new("Model")
	model.Name = if full then "RestBowlFull" else "RestBowl"
	local clay = Color3.fromRGB(206, 132, 92)
	piece(model, Vector3.new(1.3, 0.3, 1.3), CFrame.new(), clay)
	for index = 1, 4 do
		local turn = CFrame.Angles(0, index * math.pi / 2, 0)
		piece(model, Vector3.new(1.5, 0.6, 0.22), turn * CFrame.new(0, 0.35, 0.68), Color3.fromRGB(222, 150, 104))
	end
	if full then
		local water = piece(model, Vector3.new(1.2, 0.2, 1.2), CFrame.new(0, 0.42, 0), Color3.fromRGB(110, 200, 255))
		water.Material = Enum.Material.Neon
		water.Transparency = 0.25
	end
	return model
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
