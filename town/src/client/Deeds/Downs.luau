--!strict
-- What the one who does a deed of the Windy Downs sees change, on their screen only. The things are built by
-- server/World/Deeds/Downs as they are before anybody helped; here they are moved, grown and shown from how they were
-- first seen, so a deed that is dropped or done again starts from the beginning.
type First = { Frame: CFrame, Size: Vector3 }

local first: { [BasePart]: First } = setmetatable({}, { __mode = "k" }) :: any

local function firstOf(part: BasePart): First
	local known = first[part]
	if known == nil then
		known = { Frame = part.CFrame, Size = part.Size }
		first[part] = known
	end
	return known
end

local function partsOf(thing: Instance): { BasePart }
	local list = {}
	if thing:IsA("BasePart") then
		table.insert(list, thing)
	end
	for _, item in thing:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(list, item)
		end
	end
	return list
end

-- Everything of `thing`, moved by `offset` from where it was first seen.
local function shift(thing: Instance, offset: Vector3)
	for _, part in partsOf(thing) do
		part.CFrame = firstOf(part).Frame + offset
	end
end

-- Everything of `thing`, `factor` times as big as it was first seen, standing on `foot`.
local function grow(thing: Instance, foot: Vector3, factor: number)
	for _, part in partsOf(thing) do
		local was = firstOf(part)
		part.Size = was.Size * factor
		part.CFrame = was.Frame.Rotation + foot + (was.Frame.Position - foot) * factor
	end
end

local function see(thing: Instance, seen: boolean)
	for _, part in partsOf(thing) do
		part.Transparency = if seen then 0 else 1
	end
end

local function named(folder: Instance, name: string): { Instance }
	local list = {}
	for _, child in folder:GetChildren() do
		if child.Name == name then
			table.insert(list, child)
		end
	end
	return list
end

local function vector(thing: Instance, key: string): Vector3
	local value = thing:GetAttribute(key)
	return if typeof(value) == "Vector3" then value else Vector3.zero
end

local function order(thing: Instance): number
	local value = thing:GetAttribute("Order")
	return if type(value) == "number" then value else 1
end

-- 0..1 of a whole deed of `steps` steps.
local function whole(step: number, share: number, done: boolean, steps: number): number
	return if done then 1 elseif step < 1 then 0 else math.clamp((step - 1 + share) / steps, 0, 1)
end

local function smooth(value: number): number
	local t = math.clamp(value, 0, 1)
	return t * t * (3 - 2 * t)
end

local Shows: { [string]: (folder: Folder, step: number, share: number, done: boolean) -> () } = {}

-- Out of the wind the tiny people build each stack up again, and when it is whole it gets a flag.
function Shows.DownsWindbreak(folder: Folder, step: number, share: number, done: boolean)
	for number = 1, 2 do
		local yard = folder:FindFirstChild(`Yard{number}`)
		if yard == nil then
			continue
		end
		local built = if done or step > number then 1 elseif step == number then share else 0
		local stacks = named(yard, "Stack")
		for index, stack in stacks do
			local own = math.clamp(built * #stacks - (index - 1), 0, 1) -- one stack after the other
			grow(stack, vector(stack, "Foot"), 1 + 1.5 * smooth(own))
			local flag = stack:FindFirstChild("Flag")
			if flag then
				see(flag, own >= 1)
			end
		end
		for _, straw in named(yard, "Straw") do
			see(straw, built <= 0)
		end
	end
end

-- Each stomp flattens sheaves; the grain heap grows, and in the end it is sacked.
function Shows.DownsThresh(folder: Folder, step: number, share: number, done: boolean)
	local stomped = if done or step > 1 then 1 elseif step == 1 then share else 0
	local sheaves = named(folder, "Sheaf")
	for _, sheaf in sheaves do
		if sheaf:IsA("BasePart") then
			local was = firstOf(sheaf)
			local flat = stomped * #sheaves >= order(sheaf) - 0.01
			local height = if flat then 0.7 else was.Size.X
			sheaf.Size =
				Vector3.new(height, was.Size.Y * (if flat then 1.5 else 1), was.Size.Z * (if flat then 1.5 else 1))
			sheaf.CFrame = was.Frame * CFrame.new(-(was.Size.X - height) / 2, 0, 0) -- the drum's X is up
		end
	end
	local heap = folder:FindFirstChild("Heap")
	if heap then
		local swept = if done then 0.45 elseif step == 2 then 1 - 0.55 * share else 1
		grow(heap, firstOf(heap :: BasePart).Frame.Position - Vector3.new(0, 1.6, 0), 1 + 3.2 * stomped * swept)
	end
	for index, sack in named(folder, "Sack") do
		see(sack, done or (step == 2 and share * 6 >= index))
	end
end

-- The sheep go into the pen one by one as the golem comes round; the gate goes on at the end.
function Shows.DownsRoundUp(folder: Folder, step: number, share: number, done: boolean)
	local round = if done or step > 3 then 1 else whole(step, share, false, 3)
	local flock = named(folder, "Sheep")
	for _, sheep in flock do
		local own = smooth(round * (#flock + 1) - order(sheep))
		local hop = math.abs(math.sin(own * math.pi * 5)) * 2.2 * (if own < 1 then 1 else 0)
		shift(sheep, vector(sheep, "Way") * own + Vector3.new(0, hop, 0))
	end
	local gate = folder:FindFirstChild("Gate")
	if gate then
		see(gate, done or (step == 4 and share > 0.6))
	end
end

-- The kite leaves its stand with the golem, and climbs from the mast while the golem keeps running.
function Shows.DownsKite(folder: Folder, step: number, share: number, done: boolean)
	local rest = folder:FindFirstChild("RestKite")
	if rest then
		see(rest, not done and step < 2)
	end
	local sky = folder:FindFirstChild("SkyKite")
	if sky then
		local up = if done then 1 elseif step == 3 then smooth(share) else 0
		see(sky, done)
		for _, part in partsOf(sky) do
			if part.Name ~= "String" then
				part.Transparency = if done or step == 3 then 0 else 1
				part.CFrame = firstOf(part).Frame + Vector3.new(26, -44, 26) * (1 - up)
			end
		end
	end
end

-- The shepherds come over, spread their blanket in the shade, and leave a parasol for next time.
function Shows.DownsShade(folder: Folder, step: number, share: number, done: boolean)
	local come = if done then 1 elseif step == 1 then smooth(share * 2.5) else 0
	for _, shepherd in named(folder, "Shepherd") do
		shift(shepherd, vector(shepherd, "Way") * come)
	end
	for _, blanket in named(folder, "Blanket") do
		see(blanket, done or (step == 1 and share > 0.3))
	end
	for _, parasol in named(folder, "Parasol") do
		see(parasol, done)
	end
end

-- A kite for a hand of a golem of scale 1: a diamond on a stick, with a tail.
local function carriedKite(): Model
	local model = Instance.new("Model")
	local function piece(size: Vector3, frame: CFrame, color: Color3): Part
		local part = Instance.new("Part")
		part.Size = size
		part.CFrame = frame
		part.Color = color
		part.Material = Enum.Material.Fabric
		part.Anchored = false
		part.Massless = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = false
		part.Parent = model
		return part
	end
	local stick = piece(Vector3.new(0.12, 1.6, 0.12), CFrame.new(0, 0, 0), Color3.fromRGB(142, 98, 66))
	local flat = CFrame.new(0, 1.7, 0) * CFrame.Angles(0, 0, math.pi / 4)
	piece(Vector3.new(1.5, 1.5, 0.08), flat, Color3.fromRGB(236, 88, 82))
	piece(Vector3.new(0.75, 0.75, 0.12), flat * CFrame.new(0.375, 0.375, 0), Color3.fromRGB(255, 196, 64))
	piece(Vector3.new(0.75, 0.75, 0.12), flat * CFrame.new(-0.375, -0.375, 0), Color3.fromRGB(255, 196, 64))
	piece(
		Vector3.new(0.14, 0.14, 0.9),
		CFrame.new(0, 0.75, 0.5) * CFrame.Angles(0.5, 0, 0),
		Color3.fromRGB(72, 158, 214)
	)
	piece(
		Vector3.new(0.14, 0.14, 0.8),
		CFrame.new(0, 0.42, 1.2) * CFrame.Angles(0.3, 0, 0),
		Color3.fromRGB(122, 192, 96)
	)
	model.PrimaryPart = stick
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part ~= stick then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = stick
			weld.Part1 = part
			weld.Parent = part
		end
	end
	return model
end

return {
	Carries = { DownsKite = carriedKite },
	Shows = Shows,
}
