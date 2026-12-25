--!strict
-- What the one who does a deed on the Frostcrown sees change, on their screen only: fires that catch, snow that slides
-- off the gems, a hut that thaws, a snow golem that grows. The parts are built by server/World/Deeds/Frostcrown; far
-- ones may be missing, so everything here asks first.
local rgb = Color3.fromRGB
local FIRE = rgb(255, 150, 60)
local WARM = rgb(255, 214, 128)
local COLD = rgb(112, 118, 140)

type Show = (folder: Folder, step: number, share: number, done: boolean) -> ()

-- Every part of that name, since far ones are not there.
local function each(folder: Folder, name: string, with: (part: BasePart) -> ())
	for _, child in folder:GetChildren() do
		if child.Name == name and child:IsA("BasePart") then
			with(child)
		end
	end
end

-- Where and how big a part was built, kept on the part the first time it is asked.
local function builtAs(part: BasePart): (CFrame, Vector3)
	local frame, size = part:GetAttribute("BuiltFrame"), part:GetAttribute("BuiltSize")
	if typeof(frame) == "CFrame" and typeof(size) == "Vector3" then
		return frame, size
	end
	part:SetAttribute("BuiltFrame", part.CFrame)
	part:SetAttribute("BuiltSize", part.Size)
	return part.CFrame, part.Size
end

-- A flame of a bowl: 0 is out, 1 burns; it flickers a little while it burns.
local function burn(folder: Folder, name: string, much: number)
	local flicker = if much > 0 then 0.92 + 0.08 * math.sin(os.clock() * 9 + #name) else 1
	each(folder, name, function(part)
		local _, size = builtAs(part)
		part.Transparency = 1 - much * 0.85
		part.Size = size * math.max(0.05, much) * flicker
		local light = part:FindFirstChildWhichIsA("PointLight")
		if light then
			light.Brightness = much * 2.4
		end
	end)
	each(folder, name .. "Core", function(part)
		local _, size = builtAs(part)
		part.Transparency = 1 - much
		part.Size = size * math.max(0.05, much) * flicker
	end)
end

local shows: { [string]: Show } = {}

-- The bowl of a step burns once that step is done; the one ahead smoulders while the golem runs to it.
function shows.FrostcrownBeacons(folder: Folder, step: number, share: number, done: boolean)
	for number = 1, 4 do
		local much = if done or (step > number) then 1 elseif step == number and number > 1 then share * 0.3 else 0
		burn(folder, `Flame{number}`, much)
		each(folder, `Ash{number}`, function(part)
			part.Color = if much >= 1 then FIRE else rgb(70, 62, 66)
			part.Material = if much >= 1 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end)
	end
end

-- Snow slides down and off with every stomp; the gems under it shine when it is gone.
function shows.FrostcrownShake(folder: Folder, step: number, share: number, done: boolean)
	for number = 1, 2 do
		local off = if done or step > number then 1 elseif step == number then share else 0
		each(folder, `Snow{number}`, function(part)
			local frame, size = builtAs(part)
			part.CFrame = frame * CFrame.new(off * 7, -off * size.Y * 0.55, off * 5)
			part.Size = Vector3.new(size.X * (1 + off * 0.25), size.Y * (1 - off * 0.8), size.Z * (1 + off * 0.25))
			part.Transparency = if off >= 1 then 1 else 0
		end)
		each(folder, `Gem{number}`, function(part)
			part.Material = if off >= 1 then Enum.Material.Neon else Enum.Material.Glass
			part.Transparency = if off >= 1 then 0 else 0.15
		end)
	end
end

-- The ember leaves the pit with the golem; held to the hut, the ice melts, the windows go warm and the chimney smokes.
function shows.FrostcrownEmber(folder: Folder, step: number, share: number, done: boolean)
	local thaw = if done then 1 elseif step == 3 then share else 0
	each(folder, "PitEmber", function(part)
		part.Transparency = if step >= 2 then 1 else 0
	end)
	each(folder, "Ice", function(part)
		local frame, size = builtAs(part)
		part.Size = size * (1 - thaw * 0.6)
		part.CFrame = frame * CFrame.new(0, -thaw * size.Y * 0.3, 0)
		part.Transparency = if thaw >= 1 then 1 else 0.35 + thaw * 0.5
	end)
	each(folder, "Window", function(part)
		part.Color = COLD:Lerp(WARM, thaw)
	end)
	each(folder, "Smoke", function(part)
		local frame = builtAs(part)
		part.Transparency = if done then 0.25 else 1
		part.CFrame = frame * CFrame.new(0, if done then math.sin(os.clock() * 0.8) * 1.5 else 0, 0)
	end)
	for _, item in folder:GetDescendants() do
		if item:IsA("PointLight") and item.Name == "Warm" then
			item.Brightness = thaw * 1.6
		end
	end
end

-- The snow golem grows from the feet up while the model sits: legs, belly and arms, head, then scarf, hat and nose.
function shows.FrostcrownSnowman(folder: Folder, step: number, share: number, done: boolean)
	local grown = if done then 4 elseif step == 1 then share * 4 else 0
	for _, child in folder:GetChildren() do
		local order = tonumber(string.match(child.Name, "^Snowman(%d)"))
		if order and child:IsA("BasePart") then
			local _, size = builtAs(child)
			local much = math.clamp(grown - (order - 1), 0, 1)
			child.Transparency = if much > 0 then 0 else 1
			child.Size = size * math.max(0.05, much)
		end
	end
end

-- A glowing coal for the hand of a golem of scale 1. 4 parts.
local function ember(): Model
	local model = Instance.new("Model")
	model.Name = "Ember"
	local function ball(size: number, at: Vector3, color: Color3, material: Enum.Material): Part
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.one * size
		part.CFrame = CFrame.new(at)
		part.Color = color
		part.Material = material
		part.Anchored = false
		part.Massless = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = false
		part.Parent = model
		return part
	end
	local core = ball(0.9, Vector3.zero, FIRE, Enum.Material.Neon)
	local others = {
		ball(0.55, Vector3.new(0.3, -0.25, 0.1), rgb(70, 62, 66), Enum.Material.Slate),
		ball(0.5, Vector3.new(-0.3, -0.2, -0.15), rgb(92, 70, 66), Enum.Material.Slate),
		ball(0.45, Vector3.new(0, 0.5, 0), WARM, Enum.Material.Neon),
	}
	for _, part in others do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = core
		weld.Part1 = part
		weld.Parent = part
	end
	local light = Instance.new("PointLight")
	light.Color = FIRE
	light.Range = 14
	light.Brightness = 1.5
	light.Parent = core
	model.PrimaryPart = core
	return model
end

return {
	Carries = { Ember = ember },
	Shows = shows,
}
