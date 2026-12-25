--!strict
-- What the player who does a deed of the Coral Shallows sees change: fish that flee into the nets, a ship that moves from
-- the sand to its mooring, shells that open, boats that come home. Only on their own screen; World/Deeds/Shallows built
-- the parts. Far parts may be missing, so everything is looked for each time.
local rgb = Color3.fromRGB

local RED, WHITE, CREAM, WOOD = rgb(236, 88, 78), rgb(252, 250, 244), rgb(255, 238, 206), rgb(150, 104, 70)
local BLUE, GOLD, DULL = rgb(72, 150, 226), rgb(255, 206, 84), rgb(150, 146, 132)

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
		if item:IsA("BasePart") then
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

local function piece(model: Model, frame: CFrame, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Anchored = false
	part.Massless = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Shape = shape or Enum.PartType.Block
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Parent = model
	local primary = model.PrimaryPart
	if primary then
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = primary
		weld.Part1 = part
		weld.Parent = part
	else
		model.PrimaryPart = part
	end
	return part
end

local Carries: { [string]: () -> Model } = {}

-- The little ship, lying across the hand: 4 studs long for a golem of scale 1.
Carries.Ship = function(): Model
	local model = Instance.new("Model")
	local side = CFrame.Angles(0, 0, math.pi / 2)
	piece(model, CFrame.new(0, 0, 0), Vector3.new(1.6, 0.9, 2.4), RED)
	piece(model, CFrame.new(0, 0, -1.2) * side, Vector3.new(0.9, 1.6, 1.6), RED, Enum.PartType.Cylinder)
	piece(model, CFrame.new(0, 0, 1.2) * side, Vector3.new(0.9, 1.6, 1.6), RED, Enum.PartType.Cylinder)
	piece(model, CFrame.new(0, 0.45, 0), Vector3.new(1.8, 0.2, 2.6), WHITE)
	piece(model, CFrame.new(0, 0.8, 0.8), Vector3.new(1, 0.6, 0.8), BLUE)
	piece(model, CFrame.new(0, 1.7, -0.3) * side, Vector3.new(2.5, 0.2, 0.2), WOOD, Enum.PartType.Cylinder)
	piece(model, CFrame.new(0, 1.9, -0.1), Vector3.new(0.14, 1.5, 2), CREAM)
	piece(model, CFrame.new(0, 3.05, -0.3), Vector3.new(0.4, 0.4, 0.4), GOLD, Enum.PartType.Ball)
	return model
end

local SHOWS: { [string]: Shows } = {}

-- Fish come out of the weeds (step 1), flee before the golem (2) and are in the net (3 and after).
SHOWS.ShallowsSplash = function(folder: Folder, step: number, share: number, done: boolean)
	local along = if done
		then 1
		elseif step == 1 then share * 0.12
		elseif step == 2 then 0.12 + share * 0.73
		elseif step == 3 then 0.85
		else 0
	local clock = os.clock()
	for index = 1, 6 do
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
		-- Each fish a little ahead of or behind the others, and all of them wriggle
		local own = math.clamp(along * (1 + (index % 3 - 1) * 0.08), 0, 1)
		local wriggle = if step > 0 then math.sin(clock * 7 + index * 1.9) else 0
		local hop = if step == 1 or step == 3 then math.abs(math.sin(clock * 9 + index)) * 2.5 else 0
		local at = from + way * own + sideways * wriggle * 2.2 + Vector3.new(0, hop, 0)
		fish:PivotTo(CFrame.lookAt(at, at + way + sideways * wriggle * 14))
	end
	setSeen(folder, "Catch", done)
end

-- The wreck is gone from the sand while it is carried; in the end the ship floats between its posts, with flags out.
SHOWS.ShallowsTow = function(folder: Folder, step: number, _share: number, done: boolean)
	setSeen(folder, "Wreck", not done and step < 2)
	setSeen(folder, "Moored", done or step == 3)
	setSeen(folder, "Bunting", done)
end

-- Each shell that was woken stands open, with a pearl that glows.
SHOWS.ShallowsShells = function(folder: Folder, step: number, _share: number, done: boolean)
	local awake = if done then 4 else math.max(0, step - 1)
	local clock = os.clock()
	for index = 1, 4 do
		local lid, pearl = folder:FindFirstChild(`Lid{index}`), folder:FindFirstChild(`Pearl{index}`)
		local open = index <= awake
		if lid and lid:IsA("BasePart") then
			local hinge, rest = frameOf(lid, "Hinge"), frameOf(lid, "Rest")
			if hinge and rest then
				-- The one that is next peeks; when all are awake they sing, each lid in its own time
				local angle = if not open
					then (if index == awake + 1 and step > 0 then 0.22 else 0.1)
					elseif done then 1.05 + math.sin(clock * 5 + index * 1.6) * 0.16
					else 1.05
				lid.CFrame = hinge * CFrame.Angles(angle, 0, 0) * rest
			end
		end
		if pearl and pearl:IsA("BasePart") then
			pearl.Transparency = if open then 0 else 1
			pearl.Material = if open then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
end

-- The ring glows under the golem, the lamps of the buoys light one after the other, the boats sail in and stay.
SHOWS.ShallowsBeacon = function(folder: Folder, step: number, share: number, done: boolean)
	local along = if done then 1 elseif step == 1 then share else 0
	local glow = folder:FindFirstChild("Glow")
	if glow and glow:IsA("BasePart") then
		glow.Transparency = if done then 0.35 elseif step == 1 then 0.75 - along * 0.4 else 1
	end
	for index = 1, 3 do
		local lamp, boat = folder:FindFirstChild(`Lamp{index}`), folder:FindFirstChild(`Boat{index}`)
		if lamp and lamp:IsA("BasePart") then
			local lit = along >= index * 0.2
			lamp.Color = if lit then GOLD else DULL
			lamp.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
		if boat and boat:IsA("Model") then
			local out, home = frameOf(boat, "Out"), vectorOf(boat, "In")
			if out and home then
				-- They set off one after the other, as each lamp shows them the way
				local own = math.clamp((along - index * 0.12) / 0.6, 0, 1)
				if own <= 0 then
					boat:PivotTo(out)
				else
					local at = out.Position:Lerp(home, own)
					local bob = Vector3.new(0, math.sin(os.clock() * 2 + index) * 0.4, 0)
					boat:PivotTo(
						CFrame.lookAt(at + bob, Vector3.new(home.X, at.Y + bob.Y, home.Z) + (home - out.Position).Unit)
					)
				end
			end
		end
	end
end

return { Carries = Carries, Shows = SHOWS }
