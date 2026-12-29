--!strict
-- Parts that are used again and again: a fight makes hundreds of short-lived things a minute, and creating and
-- destroying that many instances makes phones stutter. Everything is anchored and moved in one bulk call per frame.
local PartPool = {}

export type Shape = "Block" | "Wedge" | "Cylinder" | "Ball" | "Ellipsoid"

-- Unused parts wait up here. (Not below: the world destroys whatever falls under it.)
local PARK = CFrame.new(0, 9000, 0)

local folder: Folder? = nil
local free: { [Shape]: { BasePart } } = {}
local shapeOf: { [BasePart]: Shape } = {} -- parts in use
local count = 0
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}
local late: { BasePart } = {} -- given back while a move of theirs was still waiting

local function make(shape: Shape): BasePart
	local part: BasePart
	if shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local plain = Instance.new("Part")
		if shape == "Cylinder" then
			plain.Shape = Enum.PartType.Cylinder
		elseif shape == "Ball" then
			plain.Shape = Enum.PartType.Ball
		elseif shape == "Ellipsoid" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = plain
		end
		part = plain
	end
	part.Name = shape
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

function PartPool.Count(): number
	return count
end

-- A part, or nil when `limit` are already in use.
function PartPool.Take(shape: Shape, size: Vector3, color: Color3, transparency: number, limit: number): BasePart?
	if count >= limit then
		return nil
	end
	local home = folder
	if home == nil then
		local fresh = Instance.new("Folder")
		fresh.Name = "BattleFx"
		fresh.Parent = workspace
		home, folder = fresh, fresh
	end
	local list = free[shape]
	local part = if list then table.remove(list) else nil
	local ready = part or make(shape)
	ready.Size = size
	ready.Color = color
	ready.Transparency = transparency
	ready.Material = Enum.Material.SmoothPlastic
	if part == nil then
		ready.CFrame = PARK
		ready.Parent = home
	end
	shapeOf[ready] = shape
	count += 1
	return ready
end

function PartPool.Give(part: BasePart)
	local shape = shapeOf[part]
	if shape == nil then
		return -- given back already
	end
	shapeOf[part] = nil
	count -= 1
	part.CFrame = PARK -- at once: a queued move could overtake that of its next user
	if #moveParts > 0 then
		table.insert(late, part)
	end
	local list = free[shape]
	if list == nil then
		list = {}
		free[shape] = list
	end
	table.insert(list, part)
end

-- Queued; Flush moves them all.
function PartPool.Move(part: BasePart, frame: CFrame)
	table.insert(moveParts, part)
	table.insert(moveFrames, frame)
end

function PartPool.Flush()
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moveParts)
		table.clear(moveFrames)
	end
	-- Its own waiting move would bring a part that was given back out of the park again, to lie about where it was
	for _, part in late do
		if shapeOf[part] == nil then
			part.CFrame = PARK
		end
	end
	table.clear(late)
end

return PartPool
