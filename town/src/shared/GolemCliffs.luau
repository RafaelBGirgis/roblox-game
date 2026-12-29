--!strict
-- Shows the cliff villages in the rock that a player packed onto the golem (Shared/Cliffs): ledges, what stands on them, and
-- the stairs between them. Each hangs on the limb that carries the rock, so it swings along with it. The rock moves outwards
-- level by level and the ledges with it; they keep their size.
--
--     GolemCliffs.Show(model, scale, levels, settled)     after GolemMass.Show
--     GolemCliffs.Wear(shell, kind, light)                full or light meshes, on this screen only: with GolemMass.Wear
--     GolemCliffs.When(kind, callback)                    calls when meshes for this kind have arrived; Show asks for them
--     GolemCliffs.Pieces(kind, levels, settled)           what Show puts where, in body units
local Config = script.Parent.Config
local CliffMeshData = require(Config.CliffMeshData)
local Cliffs = require(script.Parent.Cliffs)
local Golem = require(script.Parent.Golem)
local GolemConfig = require(Config.GolemConfig)
local Meshes = require(script.Parent.Meshes)

type Levels = { [string]: number }
export type Piece = { Set: string, Shape: string, On: string, At: CFrame, Size: Vector3 }

local GolemCliffs = {}

local TOWN = "CliffTown"
local ROCK = 4 -- different ledges
local HOMES = 3 -- different rows of houses
local STAIRS_WIDE = 0.062 -- body units
local LADDER = Vector3.new(0.05, 0, 0.016)
local STEEP = 1.3 -- rise over run from which it takes a ladder
local END = 0.21 -- where stairs leave a ledge: from its middle to the side, outwards
local LIP = 0.17
local LONGEST = 1.1 -- no stairs further than this

-- In the axes of a ledge: the origin where it leaves the rock, looking out to -Z
local function frameOf(ledge: CliffMeshData.Ledge, level: number, opens: number): CFrame
	local at = ledge.At[math.clamp(level - opens + 1, 1, #ledge.At)]
	return CFrame.new(at) * CFrame.Angles(0, -math.rad(ledge.Out), 0)
end

-- The shortest way from one ledge to another
local function between(a: CFrame, b: CFrame): (Vector3, Vector3)
	local from, to, least = a.Position, b.Position, math.huge
	for _, x in { -END, END } do
		for _, z in { -END, END } do
			local p, q = a * Vector3.new(x, 0, -LIP), b * Vector3.new(z, 0, -LIP)
			local far = (p - q).Magnitude
			if far < least then
				from, to, least = p, q, far
			end
		end
	end
	return from, to
end

local function stairs(a: CFrame, b: CFrame, on: string): Piece?
	local from, to = between(a, b)
	if from.Y > to.Y then
		from, to = to, from
	end
	local way = to - from
	local rise, flat = way.Y, Vector3.new(way.X, 0, way.Z)
	local run = flat.Magnitude
	if way.Magnitude > LONGEST or way.Magnitude < 0.03 then
		return nil
	end
	local middle = (from + to) / 2
	if rise > run * STEEP then
		-- A ladder leans on the upper ledge, its steps looking out
		local out = (a.LookVector + b.LookVector).Unit
		local up = way.Unit
		local right = up:Cross(-out).Unit
		return {
			Set = TOWN,
			Shape = "Ladder",
			On = on,
			At = CFrame.fromMatrix(middle, right, up),
			Size = Vector3.new(LADDER.X, way.Magnitude + 0.04, LADDER.Z),
		}
	end
	local shape = CliffMeshData.Town.Stairs
	local right = flat.Unit
	-- Level ones are a plank bridge: some height is left, or it would be paper
	local size = Vector3.new(run + 0.02, math.max(rise, 0.05), STAIRS_WIDE)
	return {
		Set = TOWN,
		Shape = "Stairs",
		On = on,
		At = CFrame.fromMatrix(middle, right, Vector3.yAxis) * CFrame.new(shape.At * size),
		Size = shape.Size * size,
	}
end

-- By the name of the part
function GolemCliffs.Pieces(kind: string, levels: Levels, settled: Cliffs.Settled): { [string]: Piece }
	local pieces: { [string]: Piece } = {}
	local data = CliffMeshData.Kinds[kind]
	if data == nil then
		return pieces
	end
	for part, limb in data.Limbs do
		local level = levels[part] or 0
		local frames: { CFrame } = {}
		for index = 1, Cliffs.Open(part, level) do
			local ledge = limb.Ledges[index]
			local opens = level
			while Cliffs.Open(part, opens - 1) >= index do
				opens -= 1
			end
			local frame = frameOf(ledge, level, opens)
			frames[index] = frame
			local name = `Cliff{part}{index}`
			local rock = `Ledge{(index + #part) % ROCK + 1}`
			local shape = data.Shapes[rock]
			pieces[name] = {
				Set = "Cliff" .. kind,
				Shape = rock,
				On = limb.On,
				At = frame * CFrame.new(shape.At),
				Size = shape.Size,
			}
			local held = (settled[part] or {})[index]
			if held then
				local thing = `{held}{if held == "Homes" then (index + #part) % HOMES + 1 else 1}`
				local town = CliffMeshData.Town[thing]
				pieces[name .. "Town"] =
					{ Set = TOWN, Shape = thing, On = limb.On, At = frame * CFrame.new(town.At), Size = town.Size }
			end
			local from = frames[ledge.From]
			if from then
				pieces[name .. "Stairs"] = stairs(from, frame, limb.On)
			end
		end
	end
	return pieces
end

function GolemCliffs.When(kind: string, callback: () -> ())
	for _, set in { TOWN, "Cliff" .. kind } do
		Meshes.When(set .. "Light", function(_: Folder)
			callback()
		end)
	end
end

function GolemCliffs.Show(model: Model, scale: number, levels: Levels, settled: Cliffs.Settled)
	local shell = model:FindFirstChild(Golem.Folder)
	local kind = model:GetAttribute("GolemKind")
	if shell == nil or typeof(kind) ~= "string" or shell:GetAttribute(Golem.Sculpted) ~= true then
		return
	end
	local pieces = GolemCliffs.Pieces(kind, levels, settled)
	for _, part in shell:GetChildren() do
		local shape = part:GetAttribute("CliffShape")
		if shape and (pieces[part.Name] == nil or pieces[part.Name].Shape ~= shape) then
			part:Destroy()
		end
	end
	if next(pieces) == nil then
		return
	end
	for _, set in { TOWN, "Cliff" .. kind } do
		Meshes.Want(set .. "Light")
		Meshes.Want(set)
	end
	local body = shell:FindFirstChild("LowerTorso")
	for name, piece in pieces do
		local holder = model:FindFirstChild(piece.On)
		if holder == nil or not holder:IsA("BasePart") then
			continue
		end
		local at = piece.At.Rotation + piece.At.Position * scale
		local worn = shell:FindFirstChild(name)
		if worn and worn:IsA("BasePart") then
			worn.Size = piece.Size * scale;
			(worn:FindFirstChild("Hold") :: Weld).C0 = at
			continue
		end
		local meshes = Meshes.Find(piece.Set .. "Light") -- like the body (Shared/Golem)
		local template = if meshes then meshes:FindFirstChild(piece.Shape) else nil
		if template == nil or not template:IsA("BasePart") then
			continue
		end
		local part = template:Clone()
		part.Name = name
		if piece.Set ~= TOWN and body and body:IsA("BasePart") then
			part.Color = body.Color -- as light or dark as this golem
		end
		part.Material = GolemConfig.SculptedMaterial
		part.Anchored, part.Massless, part.RootPriority = false, true, -127
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = true
		part:SetAttribute(Golem.Sculpted, true)
		part:SetAttribute("CliffShape", piece.Shape)
		part.Size = piece.Size * scale
		part.CFrame = holder.CFrame * at -- before it is joined, or the whole giant would move
		local weld = Instance.new("Weld")
		weld.Name = "Hold"
		weld.C0 = at
		weld.Part0, weld.Part1 = holder, part
		weld.Parent = part
		part.Parent = shell
	end
end

-- Golem.Wear for the villages in a shell. True when nothing is left to do; false while the meshes are not there.
function GolemCliffs.Wear(shell: Instance, kind: string, light: boolean): boolean
	local more = if light then "Light" else ""
	for _, part in shell:GetChildren() do
		local shape = part:GetAttribute("CliffShape")
		if typeof(shape) ~= "string" or not part:IsA("MeshPart") then
			continue
		end
		local meshes = Meshes.Find((if CliffMeshData.Town[shape] then TOWN else "Cliff" .. kind) .. more)
		if meshes == nil then
			return false
		end
		local template = meshes:FindFirstChild(shape)
		if template and template:IsA("MeshPart") then
			part:ApplyMesh(template)
		end
	end
	return true
end

return table.freeze(GolemCliffs)
