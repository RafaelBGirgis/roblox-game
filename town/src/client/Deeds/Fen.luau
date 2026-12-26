--!strict
-- What the player who does a deed of the Weeping Fen sees change, only on their own screen. The parts are built by
-- server/World/Deeds/Fen; far ones may be missing. Where a part rests is in its attribute "Home".
local Models = require(game:GetService("ReplicatedStorage").Shared.Models)

local rgb = Color3.fromRGB
local AWAKE, ASLEEP = rgb(127, 230, 242), rgb(105, 98, 82) -- of a rune
local HERB, HERB_DRY = Color3.new(1, 1, 1), rgb(226, 204, 140)

local function part(folder: Instance, name: string): BasePart?
	local found = folder:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

local function home(item: BasePart): Vector3
	local at = item:GetAttribute("Home")
	return if typeof(at) == "Vector3" then at else item.Position
end

local function see(folder: Instance, name: string, share: number)
	local item = part(folder, name)
	if item then
		item.Transparency = 1 - math.clamp(share, 0, 1)
	end
end

local function light(folder: Instance, name: string, share: number)
	local rune = part(folder, name)
	if rune then
		rune.Color = ASLEEP:Lerp(AWAKE, math.clamp(share, 0, 1))
		rune.Material = if share > 0.05 then Enum.Material.Neon else Enum.Material.Plaster
	end
end

-- The bowl: while the golem stands there dripping the water rises and the herbs look up.
local function bowl(folder: Folder, step: number, share: number, done: boolean)
	local full = if done then 1 elseif step == 3 then share else 0
	local water = part(folder, "Water")
	if water then
		water.Transparency = if full > 0 then 0.25 else 1
		water.Position = home(water) + Vector3.new(0, full * 1.3, 0)
	end
	for index = 1, 8 do
		local herb = part(folder, `Herb{index}`)
		local small = if herb then herb:GetAttribute("Small") else nil
		if herb and typeof(small) == "Vector3" then
			herb.Size = small * (1 + full * 0.6)
			herb.Position = home(herb) + Vector3.new(0, small.Y * 0.3 * full, 0)
			herb.Color = HERB_DRY:Lerp(HERB, full)
		end
	end
	light(folder, "Rune", full)
end

-- The yard: each landing presses one lump into bricks.
local function bricks(folder: Folder, step: number, share: number, done: boolean)
	local pressed = if done then 6 elseif step == 3 then math.floor(share * 6 + 0.5) else 0
	for index = 1, 6 do
		see(folder, `Lump{index}`, if index <= pressed then 0 else 1)
		see(folder, `Brick{index}`, if index <= pressed then 1 else 0)
	end
	light(folder, "PitRune", if done or step >= 2 then 1 else 0)
	light(folder, "Rune", pressed / 6)
end

-- The stones: a rune grows bright with the steps it feels, and those that are awake breathe slowly together.
local function listeners(folder: Folder, step: number, share: number, done: boolean)
	local breath = 0.8 + 0.2 * math.sin(os.clock() * 1.4)
	for index = 1, 4 do
		local stone = folder:FindFirstChild(`Stone{index}`)
		if stone then
			light(stone, "Rune", if done or step > index then breath elseif step == index then share * 0.8 else 0)
		end
	end
end

-- The pickers: while the golem sits they climb over it, one after the other; afterwards their own planks lie there.
local function ford(folder: Folder, step: number, share: number, done: boolean)
	local across = if done then 1 elseif step == 2 then share else 0
	for index = 1, 5 do
		-- each has a part of the time for the way, the first ones start first
		local own = math.clamp(across * 5 - (index - 1), 0, 1)
		local up = math.sin(own * math.pi) * 14 + math.abs(math.sin(own * math.pi * 10)) * 0.5
		for _, name in { `Picker{index}`, `Hood{index}` } do
			local item = part(folder, name)
			local far = if item then item:GetAttribute("Far") else nil
			if item and typeof(far) == "Vector3" then
				item.Position = home(item):Lerp(far, own) + Vector3.new(0, up, 0)
			end
		end
	end
	for index = 1, 6 do
		see(folder, `Plank{index}`, if done then 1 else 0)
	end
	light(folder, "Rune", across)
end

-- A wet lump of clay on a hurdle, for a golem of scale 1.
local function clay(): Model
	local model = Instance.new("Model")
	model.Name = "FenClay"
	local function lump(offset: Vector3, size: number): BasePart
		local frame = CFrame.new(offset) * CFrame.Angles(0, offset.X * 7, 0)
		local item = Models.Place(model, "WorldFen", "ClayLump", frame, size)
		item.Anchored = false
		item.Massless = true
		return item
	end
	local middle = lump(Vector3.new(0, -0.4, 0), 0.75)
	for _, more in { lump(Vector3.new(0.45, 0.15, 0.1), 0.45), lump(Vector3.new(-0.5, 0, 0.25), 0.4) } do
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = middle, more
		weld.Parent = more
	end
	model.PrimaryPart = middle
	return model
end

return {
	Carries = { FenClay = clay },
	Shows = { FenBowl = bowl, FenBricks = bricks, FenFrogs = listeners, FenFord = ford },
}
