--!strict
-- Parts of the mode Hordes, used again and again and moved in one bulk call per frame: plain shapes, and sculptures of the
-- mine once they are there. Nothing bumps into them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Hordes = require(Shared.Config.Modes.Hordes)
local MeshKit = require(Shared.MeshKit)

local GLOW = Hordes.Look.Glow

export type Shape = "Block" | "Cylinder" | "Ball" | "Ellipsoid"

-- Unused parts wait up here. (Not below: the world destroys whatever falls under it.)
local PARK = CFrame.new(0, 9300, 0)

local Pool = {}

local home: Instance? = nil
local lit: Model? = nil -- those on a golem: outlined, also through its stone
local free: { [string]: { BasePart } } = {}
local keys: { [BasePart]: string } = {} -- parts in use
local parts: { BasePart }, frames: { CFrame } = {}, {}

local function make(key: string): BasePart?
	if MeshKit.Info(key) then
		return MeshKit.Part(key)
	end
	local part = Instance.new("Part")
	if key == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
	elseif key == "Ball" then
		part.Shape = Enum.PartType.Ball
	elseif key == "Ellipsoid" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	return part
end

function Pool.Start(parent: Instance)
	home = parent
	local model = Instance.new("Model")
	model.Name = "OnGolems"
	local light = Instance.new("Highlight")
	light.FillColor, light.OutlineColor = GLOW.Fill, GLOW.Line
	light.FillTransparency, light.OutlineTransparency = GLOW.Clear, 0
	light.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	light.Parent = model
	model.Parent = parent
	lit = model
end

function Pool.Light(part: BasePart, on: boolean)
	part.Parent = if on then lit else home
end

-- `key`: a Shape, or the name of a sculpture (nil while that is not there).
function Pool.Take(key: string, size: Vector3, color: Color3, neon: boolean): BasePart?
	local list = free[key]
	local part = if list then table.remove(list) else nil
	if part == nil then
		local fresh = make(key)
		if fresh == nil then
			return nil
		end
		fresh.Name = key
		fresh.Anchored = true
		fresh.CanCollide, fresh.CanQuery, fresh.CanTouch, fresh.CastShadow = false, false, false, false
		fresh.CFrame = PARK
		fresh.Parent = home
		part = fresh
	end
	local ready = part :: BasePart
	ready.Size = size
	ready.Color = color
	ready.Transparency = 0
	ready.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	keys[ready] = key
	return ready
end

function Pool.Give(part: BasePart)
	local key = keys[part]
	if key == nil then
		return
	end
	keys[part] = nil
	if part.Parent ~= home then
		part.Parent = home
	end
	part.CFrame = PARK -- at once: a queued move could overtake that of its next user
	local list = free[key] or {}
	free[key] = list
	table.insert(list, part)
end

-- Queued; Flush moves them all.
function Pool.Move(part: BasePart, frame: CFrame)
	if keys[part] then
		table.insert(parts, part)
		table.insert(frames, frame)
	end
end

function Pool.Flush()
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(parts)
		table.clear(frames)
	end
end

-- The folder they were in is destroyed by the core.
function Pool.Stop()
	for part in keys do
		part:Destroy()
	end
	for _, list in free do
		for _, part in list do
			part:Destroy()
		end
	end
	table.clear(keys)
	table.clear(free)
	table.clear(parts)
	table.clear(frames)
	home, lit = nil, nil
end

return Pool
