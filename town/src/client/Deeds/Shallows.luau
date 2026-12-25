--!strict
-- What the player who does a deed of the Coral Shallows sees change: herring that flee into the nets, a boat that goes from
-- the sand to her place at the quay, stones that rise and glow, boats that come home to a fire. Only on their own screen;
-- World/Deeds/Shallows built the parts. Far parts may be missing, so everything is looked for each time.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Models = require(ReplicatedStorage.Shared.Models)
local rgb = Color3.fromRGB

local RUNE, DULL_RUNE = rgb(127, 230, 242), rgb(96, 84, 64)
local HERRING = 9

type Shows = (folder: Folder, step: number, share: number, done: boolean) -> ()

-- Shows or hides every part of this name.
local function setSeen(folder: Instance, name: string, seen: boolean)
	for _, item in folder:GetChildren() do
		if item.Name == name and item:IsA("BasePart") then
			item.Transparency = if seen then 0 else 1
		end
	end
end

local function setModelSeen(model: Model, seen: boolean)
	for _, item in model:GetChildren() do
		if item:IsA("BasePart") and item.Name ~= "Core" then
			item.Transparency = if seen then 0 else 1
		end
	end
end

local function vectorOf(item: Instance, name: string): Vector3?
	local value = item:GetAttribute(name)
	return if typeof(value) == "Vector3" then value else nil
end

local function frameOf(item: Instance, name: string): CFrame?
	local value = item:GetAttribute(name)
	return if typeof(value) == "CFrame" then value else nil
end

local Carries: { [string]: () -> Model } = {}

-- The boat, lying across the hand: 4 studs long for a golem of scale 1.
Carries.Boat = function(): Model
	local model = Instance.new("Model")
	local hold = Instance.new("Part")
	hold.Size = Vector3.one * 0.5
	hold.Transparency = 1
	hold.Parent = model
	model.PrimaryPart = hold
	local parts: { BasePart } = { hold }
	for _, name in { "Boat", "Mast" } do
		local piece = Models.Place(model, "WorldShallowsFolk", name, CFrame.new(0, -0.5, 0), 4 / 15, { Shadow = true })
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = hold, piece
		weld.Parent = piece
		table.insert(parts, piece)
	end
	for _, part in parts do
		part.Anchored = false
		part.Massless = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	end
	return model
end

local SHOWS: { [string]: Shows } = {}

-- The shoal starts up (step 1), flees before the golem (2) and is in the net (3 and after).
SHOWS.ShallowsSplash = function(folder: Folder, step: number, share: number, done: boolean)
	local along = if done
		then 1
		elseif step == 1 then share * 0.12
		elseif step == 2 then 0.12 + share * 0.73
		elseif step == 3 then 0.85
		else 0
	local clock = os.clock()
	for index = 1, HERRING do
		local fish = folder:FindFirstChild(`Fish{index}`)
		if fish == nil or not fish:IsA("Model") then
			continue
		end
		local from, to = vectorOf(fish, "From"), vectorOf(fish, "To")
		if from == nil or to == nil then
			continue
		end
		setModelSeen(fish, not done)
		local way = to - from
		local sideways = Vector3.new(-way.Z, 0, way.X).Unit
		-- Each a little ahead of or behind the others, and all of them wriggle
		local own = math.clamp(along * (1 + (index % 3 - 1) * 0.08), 0, 1)
		local wriggle = if step > 0 then math.sin(clock * 7 + index * 1.9) else 0
		local hop = if step == 1 or step == 3 then math.max(0, math.sin(clock * 5 + index * 2.3)) * 2 else 0
		local at = from + way * own + sideways * wriggle * 1.4 + Vector3.new(0, hop, 0)
		fish:PivotTo(CFrame.lookAt(at, at + way + sideways * wriggle * 14))
	end
	setSeen(folder, "Catch", done)
end

-- She is gone from the sand while she is carried; in the end she floats at the quay.
SHOWS.ShallowsTow = function(folder: Folder, step: number, _share: number, done: boolean)
	setSeen(folder, "Wreck", not done and step < 2)
	setSeen(folder, "Moored", done or step == 3)
end

-- Each stone that was woken comes up out of the sand, and its runes glow.
SHOWS.ShallowsShells = function(folder: Folder, step: number, _share: number, done: boolean)
	local awake = if done then 4 else math.max(0, step - 1)
	for index = 1, 4 do
		local up = index <= awake
		for _, name in { "Stone", "Rune" } do
			local part = folder:FindFirstChild(`{name}{index}`)
			if not part or not part:IsA("BasePart") then
				continue
			end
			local foot, low = frameOf(part, "Foot"), part:GetAttribute("Low")
			if foot and type(low) == "number" then
				-- A little higher with each call, so that one sees it rise; Lift is kept on the part
				local kept = part:GetAttribute("Lift")
				local lift = if type(kept) == "number" then kept else 0
				lift = if up then math.min(1, lift + 0.12) else 0
				part:SetAttribute("Lift", lift)
				Models.Move(part, foot * CFrame.new(0, -low * (1 - lift), 0))
			end
			if name == "Rune" then
				part.Color = if up then RUNE else DULL_RUNE
				part.Material = if up then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
		end
	end
end

-- The fire catches while the golem stands, and one after the other the boats turn to it.
SHOWS.ShallowsBeacon = function(folder: Folder, step: number, share: number, done: boolean)
	local along = if done then 1 elseif step == 1 then share else 0
	local fire = folder:FindFirstChild("Fire")
	if fire and fire:IsA("BasePart") then
		fire.Transparency = if along > 0.03 then 0 else 1
		local light = fire:FindFirstChildOfClass("PointLight")
		if light then
			light.Brightness = if along > 0.03 then 0.8 + along * 1.4 else 0
		end
	end
	for index = 1, 3 do
		local boat = folder:FindFirstChild(`Boat{index}`)
		if not boat or not boat:IsA("Model") then
			continue
		end
		local out, home = frameOf(boat, "Out"), vectorOf(boat, "In")
		if out and home then
			local own = math.clamp((along - index * 0.12) / 0.6, 0, 1)
			if own <= 0 then
				boat:PivotTo(out)
			else
				local at = out.Position:Lerp(home, own) + Vector3.new(0, math.sin(os.clock() * 2 + index) * 0.3, 0)
				local ahead = (home - out.Position).Unit
				boat:PivotTo(
					CFrame.lookAt(at, at + ahead) * CFrame.Angles(0, 0, math.sin(os.clock() * 1.3 + index) * 0.05)
				)
			end
		end
	end
end

return { Carries = Carries, Shows = SHOWS }
