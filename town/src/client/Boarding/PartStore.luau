--!strict
-- Parts for boarding, used again and again and moved in one bulk call per frame. Like Battle/PartPool, but with a count of
-- its own: soldiers stay for minutes, and must not take the parts that shots and dust need.
local PartStore = {}

export type Shape = "Block" | "Cylinder" | "Ball" | "Ellipsoid"

-- Unused parts wait up here. (Not below: the world destroys whatever falls under it.)
local PARK = CFrame.new(0, 9200, 0)

local folder: Folder? = nil
local free: { [Shape]: { BasePart } } = {}
local shapeOf: { [BasePart]: Shape } = {} -- parts in use
local count = 0
local parts: { BasePart } = {}
local frames: { CFrame } = {}

local function make(shape: Shape): BasePart
	local part = Instance.new("Part")
	if shape == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
	elseif shape == "Ball" then
		part.Shape = Enum.PartType.Ball
	elseif shape == "Ellipsoid" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part.Name = shape
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

function PartStore.Count(): number
	return count
end

-- A part, or nil when `limit` are already in use.
function PartStore.Take(shape: Shape, size: Vector3, color: Color3, neon: boolean, limit: number): BasePart?
	if count >= limit then
		return nil
	end
	local home = folder
	if home == nil then
		local fresh = Instance.new("Folder")
		fresh.Name = "Boarding"
		fresh.Parent = workspace
		home, folder = fresh, fresh
	end
	local list = free[shape]
	local waiting = if list then table.remove(list) else nil
	local part = waiting or make(shape)
	part.Size = size
	part.Color = color
	part.Transparency = 0
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	if waiting == nil then
		part.CFrame = PARK
		part.Parent = home
	end
	shapeOf[part] = shape
	count += 1
	return part
end

function PartStore.Give(part: BasePart)
	local shape = shapeOf[part]
	if shape == nil then
		return -- given back already
	end
	shapeOf[part] = nil
	count -= 1
	part.CFrame = PARK -- at once: a queued move could overtake that of its next user
	local list = free[shape]
	if list == nil then
		list = {}
		free[shape] = list
	end
	table.insert(list, part)
end

-- Queued; Flush moves them all.
function PartStore.Move(part: BasePart, frame: CFrame)
	if shapeOf[part] then
		table.insert(parts, part)
		table.insert(frames, frame)
	end
end

function PartStore.Flush()
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(parts)
		table.clear(frames)
	end
end

return PartStore
