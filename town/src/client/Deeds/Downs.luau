--!strict
-- What the one who does a deed of the Windy Downs sees change, on their screen only. The things are built by
-- server/World/Deeds/Downs as they are before anybody helped; here they are moved and shown from how they were first
-- seen, so a deed that is dropped or done again starts from the beginning. Far ones may be missing.
local Models = require(game:GetService("ReplicatedStorage").Shared.Models)

type First = { Frame: CFrame, Size: Vector3 }

local WHITE = Color3.new(1, 1, 1)
local DULL_RUNE = Color3.fromRGB(221, 112, 88) -- over the blue of the sign: a groove a little darker than its stone
local FLAT = math.rad(-78)

local first: { [BasePart]: First } = setmetatable({}, { __mode = "k" }) :: any

local function firstOf(part: BasePart): First
	local known = first[part]
	if known == nil then
		known = { Frame = part.CFrame, Size = part.Size }
		first[part] = known
	end
	return known
end

local function named(folder: Instance, name: string): { BasePart }
	local list: { BasePart } = {}
	for _, child in folder:GetChildren() do
		if child.Name == name and child:IsA("BasePart") then
			table.insert(list, child)
		end
	end
	return list
end

local function see(folder: Instance, name: string, seen: boolean)
	for _, part in named(folder, name) do
		part.Transparency = if seen then 0 else 1
	end
end

local function order(part: BasePart): number
	local value = part:GetAttribute("Order")
	return if type(value) == "number" then value else 1
end

local function smooth(value: number): number
	local t = math.clamp(value, 0, 1)
	return t * t * (3 - 2 * t)
end

-- The signs on the old stones: `awake` of them, 0..1, one after the other
local function wake(folder: Folder, awake: number)
	local marks = named(folder, "Mark")
	for _, stone in marks do
		local glow = stone:FindFirstChild("Glow")
		if glow and glow:IsA("BasePart") then
			local lit = awake * #marks >= order(stone) - 0.01
			glow.Color = if lit then WHITE else DULL_RUNE
			glow.Material = if lit then Enum.Material.Neon else Enum.Material.Plaster
		end
	end
end

local Shows: { [string]: (folder: Folder, step: number, share: number, done: boolean) -> () } = {}

-- Out of the wind they set up one stook after the other
function Shows.DownsWindbreak(folder: Folder, step: number, share: number, done: boolean)
	wake(folder, if done then 1 else 0)
	for number = 1, 2 do
		local strip = folder:FindFirstChild(`Yard{number}`)
		if strip == nil then
			continue
		end
		local built = if done or step > number then 1 elseif step == number then share else 0
		local stooks = named(strip, "Stook")
		for _, stook in stooks do
			local foot = stook:GetAttribute("Foot")
			if typeof(foot) == "CFrame" then
				local up = smooth(built * #stooks - (order(stook) - 1))
				Models.Move(stook, foot * CFrame.new(0, 0.9 * (1 - up), 0) * CFrame.Angles(FLAT * (1 - up), 0, 0))
			end
		end
	end
end

-- Each stomp flattens sheaves; the heap of grain grows, and in the end it is in sacks
function Shows.DownsThresh(folder: Folder, step: number, share: number, done: boolean)
	wake(folder, if done then 1 else 0)
	local stomped = if done or step > 1 then 1 elseif step == 1 then share else 0
	local sheaves = named(folder, "Sheaf")
	for _, sheaf in sheaves do
		local was = firstOf(sheaf)
		local flat = stomped * #sheaves >= order(sheaf) - 0.01
		local height = if flat then 0.7 else was.Size.Y
		local wide = if flat then 1.7 else 1
		sheaf.Size = Vector3.new(was.Size.X * wide, height, was.Size.Z * wide)
		sheaf.CFrame = was.Frame * CFrame.new(0, -(was.Size.Y - height) / 2, 0)
	end
	for _, heap in named(folder, "Heap") do
		local was = firstOf(heap)
		local left = if done then 0.3 elseif step == 2 then 1 - 0.7 * share else 1
		local size = 1 + 3 * stomped * left
		heap.Size = was.Size * size
		heap.CFrame = was.Frame + Vector3.new(0, was.Size.Y * (size - 1) / 2, 0)
	end
	for index, sack in named(folder, "Sack") do
		sack.Transparency = if done or (step == 2 and share * 4 >= index) then 0 else 1
	end
end

-- The sheep go into the fold one by one as the golem comes round; then the gate is shut
function Shows.DownsRoundUp(folder: Folder, step: number, share: number, done: boolean)
	wake(folder, if done then 1 else 0)
	local round = if done or step > 3 then 1 elseif step < 1 then 0 else (step - 1 + share) / 3
	local flock = named(folder, "Sheep")
	for _, sheep in flock do
		local was = firstOf(sheep).Frame
		local way = sheep:GetAttribute("Way")
		if typeof(way) == "Vector3" then
			local own = smooth(round * (#flock + 1) - order(sheep))
			local hop = math.abs(math.sin(own * math.pi * 7)) * 0.7
			local at = was.Position + way * own + Vector3.new(0, hop, 0)
			local ahead = Vector3.new(way.X, 0, way.Z)
			sheep.CFrame = if own > 0 and own < 1 then CFrame.lookAt(at, at + ahead) else was.Rotation + at
		end
	end
	see(folder, "Gate", done or (step == 4 and share > 0.6))
end

-- The cloth leaves its trestle with the golem; at the mill the bare arms get their sails, and client/Life/Downs turns them
function Shows.DownsKite(folder: Folder, step: number, share: number, done: boolean)
	wake(folder, if done then 1 else 0)
	see(folder, "Cloth", not done and step < 2)
	local set = if done then 1 elseif step == 3 then smooth(share) else 0
	see(folder, "Arms", set < 1)
	for _, sails in named(folder, "Sails") do
		sails.Transparency = if set >= 1 then 0 else 1
	end
	for _, arms in named(folder, "Arms") do
		local was = firstOf(arms)
		-- They try how it turns before the cloth is on
		arms.CFrame = was.Frame * CFrame.Angles(0, 0, set * 1.2)
	end
end

-- The three stones wake with his breath, one after the other
function Shows.DownsShade(folder: Folder, step: number, share: number, done: boolean)
	wake(folder, if done then 1 elseif step == 1 then share else 0)
end

-- The sailcloth over the shoulder of a golem 5 studs tall
local function cloth(): Model
	local model = Instance.new("Model")
	model.Name = "Cloth"
	local roll = Models.Place(model, "WorldDowns", "SailCloth", CFrame.new(), 0.45, { Name = "Cloth" })
	roll.Anchored = false
	roll.Massless = true
	model.PrimaryPart = roll
	return model
end

return {
	Carries = { DownsKite = cloth },
	Shows = Shows,
}
