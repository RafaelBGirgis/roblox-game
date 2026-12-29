--!strict
-- What shows how far a hero has come (the attribute HeroRank, see Gear.Rank): runes that glow on the ground around them,
-- then shards that circle them and light of their own, and for a legend blades of light behind the shoulders.
-- For every player's hero, on this screen only. Decides nothing.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Feel = require(ReplicatedStorage:WaitForChild("Shared").Config.Deep.Feel)

type Glow = {
	Rank: number,
	Kind: string,
	Folder: Folder,
	Signs: { BasePart },
	Shards: { BasePart },
	Blades: { BasePart },
	Light: PointLight?,
	Age: number,
}

local DeepLegend = {}

local SIGNS, SIGN_RADIUS = 6, 7.5
local SHARDS, SHARD_RADIUS = 3, 6.5
-- Of each blade, from the outside to the middle: how far it leans out, in degrees, and how long it is
local BLADES = { { 88, 7 }, { 62, 10 }, { 36, 12 } }
local FEET = 6 -- from the middle of the hero's body down to the ground, when it can't be measured
local GROW_SECONDS = 0.6

local glows: { [Model]: Glow } = {}
local parts: { BasePart } = {}
local frames: { CFrame } = {}

local function newPart(home: Instance, name: string, size: Vector3, color: Color3, clear: number): BasePart
	local part = Instance.new("Part")
	part.Name, part.Size, part.Color, part.Transparency = name, size, color, clear
	part.Material = Enum.Material.Neon
	part.Anchored, part.CastShadow = true, false
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Parent = home
	return part
end

-- A blade that comes to a point at both ends
local function newFeather(home: Instance, long: number, color: Color3): BasePart
	local part = newPart(home, "Blade", Vector3.new(2, long, 0.5), color, 0.05)
	local round = Instance.new("SpecialMesh")
	round.MeshType = Enum.MeshType.Sphere
	round.Parent = part
	return part
end

local function build(kind: string, rank: number): Glow
	local folder = Instance.new("Folder")
	folder.Name = "HeroGlow"
	local color = Feel.Legend[kind] or Feel.Legend.Fieldstone
	local glow: Glow =
		{ Rank = rank, Kind = kind, Folder = folder, Signs = {}, Shards = {}, Blades = {}, Light = nil, Age = 0 }
	for _ = 1, SIGNS do
		table.insert(glow.Signs, newPart(folder, "Sign", Vector3.new(1.9, 0.15, 1.9), color, 0.15))
	end
	if rank >= 2 then
		for _ = 1, SHARDS do
			table.insert(glow.Shards, newPart(folder, "Shard", Vector3.new(0.7, 2, 0.7), color, 0))
		end
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = color, 26, 1.1, false
		light.Parent = glow.Shards[1]
		glow.Light = light
	end
	if rank >= 3 then
		for _, blade in BLADES do
			for _ = 1, 2 do
				table.insert(glow.Blades, newFeather(folder, blade[2], color))
			end
		end
	end
	folder.Parent = workspace
	return glow
end

local function drop(character: Model)
	local glow = glows[character]
	if glow then
		glows[character] = nil
		glow.Folder:Destroy()
	end
end

local function put(part: BasePart, frame: CFrame)
	table.insert(parts, part)
	table.insert(frames, frame)
end

local function move(glow: Glow, root: BasePart, torso: BasePart, feet: number)
	local calm = if GuiService.ReducedMotionEnabled then 0 else 1
	local time = glow.Age * calm
	local grown = math.min(1, glow.Age / GROW_SECONDS)
	local ground = root.CFrame.Position - Vector3.yAxis * (feet - 0.8)
	for index, sign in glow.Signs do
		local angle = index / SIGNS * math.pi * 2 + time * 0.5
		local out = CFrame.new(ground) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -SIGN_RADIUS * grown)
		put(sign, out * CFrame.Angles(0, math.pi / 4, 0)) -- a diamond
	end
	for index, shard in glow.Shards do
		local angle = index / SHARDS * math.pi * 2 - time * 1.4
		local up = 1.5 + math.sin(time * 2 + index * 2) * 0.8
		put(
			shard,
			CFrame.new(root.CFrame.Position + Vector3.yAxis * up)
				* CFrame.Angles(0, angle, 0)
				* CFrame.new(0, 0, -SHARD_RADIUS * grown)
				* CFrame.Angles(0.3, time * 2, 0)
		)
	end
	local back = torso.CFrame * CFrame.new(0, torso.Size.Y * 0.25, torso.Size.Z * 0.5 + 1.2)
	for index, blade in glow.Blades do
		local one = BLADES[math.ceil(index / 2)]
		local side = if index % 2 == 0 then 1 else -1
		local lean = one[1] + math.sin(time * 1.6 + one[1]) * 3
		put(blade, back * CFrame.Angles(0, 0, math.rad(-side * lean * grown)) * CFrame.new(0, 2 + one[2] / 2, 0))
	end
end

function DeepLegend.Step(dt: number)
	table.clear(parts)
	table.clear(frames)
	for character in glows do
		if character.Parent == nil then
			drop(character)
		end
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if character and root and root:IsA("BasePart") then
			local rank, kind = character:GetAttribute("HeroRank"), character:GetAttribute("HeroKind")
			local wanted = if type(rank) == "number" then rank else 0
			local glow = glows[character] :: Glow?
			if glow and (glow.Rank ~= wanted or glow.Kind ~= kind) then
				drop(character)
				glow = nil
			end
			if wanted > 0 and type(kind) == "string" then
				local now = glow or build(kind, wanted)
				glows[character] = now
				now.Age += dt
				local humanoid = character:FindFirstChildOfClass("Humanoid")
				local torso = character:FindFirstChild("UpperTorso")
				local feet = if humanoid then humanoid.HipHeight + root.Size.Y / 2 else FEET
				move(now, root, if torso and torso:IsA("BasePart") then torso else root, feet)
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function DeepLegend.Clear()
	for character in glows do
		drop(character)
	end
end

return DeepLegend
