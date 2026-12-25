--!strict
-- What the player who does a deed of the Weeping Fen sees change, only on their own screen. The parts are built by
-- server/World/Deeds/Fen; far ones may be missing. Where a part rests is in its attribute "Home".
local rgb = Color3.fromRGB
local CLAY = rgb(196, 118, 84)
local HERB = rgb(96, 190, 96)
local HERB_PALE = rgb(150, 208, 150)
local EYE = rgb(255, 226, 96)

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

-- The bowl: soaked in the rain the herbs look up, standing at it the water rises; full, the boats are out.
local function bowl(folder: Folder, step: number, share: number, done: boolean)
	local full = if done then 1 elseif step == 3 then share else 0
	local water = part(folder, "Water")
	if water then
		water.Transparency = if full > 0 then 0.25 else 1
		water.Position = home(water) - Vector3.new(0, (1 - full) * 1.2, 0)
	end
	for index = 1, 3 do
		see(folder, `Boat{index}`, if done then 1 else 0)
		see(folder, `Sail{index}`, if done then 1 else 0)
	end
	local grown = if done then 1 elseif step == 3 then 0.3 + share * 0.4 elseif step == 2 then share * 0.3 else 0
	for index = 1, 8 do
		local herb = part(folder, `Herb{index}`)
		if herb then
			local radius = 1.6 + grown * 2.4
			herb.Size = Vector3.one * radius * 2
			herb.Position = home(herb) + Vector3.new(0, radius - 1.6, 0)
			herb.Color = HERB_PALE:Lerp(HERB, grown)
		end
	end
end

-- The brickyard: each stomp flattens one lump into bricks; when all are flat the kiln smokes.
local function bricks(folder: Folder, step: number, share: number, done: boolean)
	local flat = if done then 6 elseif step == 3 then math.floor(share * 6 + 0.5) else 0
	for index = 1, 6 do
		local pressed = index <= flat
		see(folder, `Lump{index}`, if pressed then 0 else 1)
		see(folder, `Brick{index}`, if pressed then 1 else 0)
		see(folder, `Brick{index}b`, if pressed then 1 else 0)
	end
	local mouth = part(folder, "Mouth")
	if mouth then
		mouth.Color = if done then rgb(255, 170, 70) else rgb(62, 58, 70)
		mouth.Material = if done then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	for index = 1, 3 do
		local puff = part(folder, `Smoke{index}`)
		if puff then
			puff.Transparency = if done then 0.15 else 1
			puff.Position = home(puff) + Vector3.new(0, math.sin(os.clock() * 0.8 + index) * 1.5, 0)
		end
	end
end

-- The frogs: the one that is being stomped awake blinks and swells its throat; awake ones keep their eyes open, lifted
-- a little; when all four are awake they sing, each with a flower on its head.
local function frogs(folder: Folder, step: number, share: number, done: boolean)
	for index = 1, 4 do
		local frog = folder:FindFirstChild(`Frog{index}`)
		if frog then
			local awake = if done or (step > index) then 1 elseif step == index then share else 0
			local size = 0.85 + index * 0.2
			for _, name in { "EyeL", "EyeR" } do
				local eye = part(frog, name)
				if eye then
					eye.Color = if awake >= 1 then EYE else (eye:GetAttribute("Lid") :: Color3?) or eye.Color
					eye.Material = if awake >= 1 then Enum.Material.Neon else Enum.Material.SmoothPlastic
				end
			end
			local throat = part(frog, "Throat")
			if throat then
				local swell = if done then 1 + 0.5 * math.abs(math.sin(os.clock() * 3 + index)) else 1 + awake * 0.9
				throat.Size = Vector3.one * 5.2 * size * swell
			end
			local head = part(frog, "Head")
			if head then
				head.Position = home(head) + Vector3.new(0, awake * 1.2 * size, 0)
			end
			see(frog, "Lily", if done then 1 else 0)
		end
	end
end

-- The pickers: while the golem sits they hop over, one after the other; afterwards their own planks lie there.
local function ford(folder: Folder, step: number, share: number, done: boolean)
	local across = if done then 1 elseif step == 2 then share else 0
	for index = 1, 5 do
		-- each has a fifth of the time for the way, the first ones start first
		local own = math.clamp(across * 5 - (index - 1), 0, 1)
		for _, name in { `Picker{index}`, `Hat{index}` } do
			local item = part(folder, name)
			local far = if item then item:GetAttribute("Far") else nil
			if item and typeof(far) == "Vector3" then
				local hop = math.abs(math.sin(own * math.pi * 4)) * 5 + math.sin(own * math.pi) * 14
				item.Position = home(item):Lerp(far, own) + Vector3.new(0, hop, 0)
			end
		end
	end
	for index = 1, 6 do
		see(folder, `Plank{index}`, if done then 1 else 0)
	end
end

-- A wet lump of clay with a smaller one on top, for a golem of scale 1.
local function clay(): Model
	local model = Instance.new("Model")
	model.Name = "FenClay"
	local function ball(offset: Vector3, radius: number, color: Color3): Part
		local item = Instance.new("Part")
		item.Shape = Enum.PartType.Ball
		item.Size = Vector3.one * radius * 2
		item.Position = offset
		item.Color = color
		item.Material = Enum.Material.SmoothPlastic
		item.Anchored = false
		item.Massless = true
		item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
		item.Parent = model
		return item
	end
	local middle = ball(Vector3.zero, 0.7, CLAY)
	for _, more in
		{
			ball(Vector3.new(0.4, 0.6, 0.1), 0.42, CLAY:Lerp(Color3.new(1, 1, 1), 0.12)),
			ball(Vector3.new(-0.5, 0.2, 0.3), 0.36, CLAY),
		}
	do
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = middle, more
		weld.Parent = more
	end
	model.PrimaryPart = middle
	return model
end

return {
	Carries = { FenClay = clay },
	Shows = { FenBowl = bowl, FenBricks = bricks, FenFrogs = frogs, FenFord = ford },
}
