--!strict
-- Shows the rock that a player packed onto the golem: meshes of its kind of stone (Config/MassMeshData) on top of the
-- sculpted body, in the shell that Shared/Golem made. The body, its land and its caves stay as they are. A golem that is
-- still in plain stones shows none.
--
--     GolemMass.Show(model, scale, levels)     after Golem.Dress, and when a level changed
--     GolemMass.Wear(shell, kind, light)       full or light meshes, on this screen only: with Golem.Wear
--     GolemMass.When(kind, callback)           calls when the rock of a kind has arrived; Show asks for it
local Config = script.Parent.Config
local Golem = require(script.Parent.Golem)
local GolemConfig = require(Config.GolemConfig)
local MassConfig = require(Config.MassConfig)
local MassMeshData = require(Config.MassMeshData)
local Meshes = require(script.Parent.Meshes)

type Levels = { [string]: number }

local GolemMass = {}

-- "MassLeftArm2" belongs to LeftArm
local function partOf(mesh: string): string
	return string.match(mesh, "^Mass(%a+)%d+$") or ""
end

-- Size of a part's rock at a level, as a share of the full one
function GolemMass.Share(level: number): number
	local least = MassConfig.SizeAtNone
	return least + (1 - least) * math.clamp(level / MassConfig.MostLevel, 0, 1)
end

function GolemMass.When(kind: string, callback: () -> ())
	Meshes.When("Mass" .. kind .. "Light", function(_: Folder)
		callback()
	end)
end

local function place(
	part: BasePart,
	weld: Weld,
	holder: BasePart,
	data: MassMeshData.Mesh,
	level: number,
	scale: number
)
	local share = if data.Level then 1 else GolemMass.Share(level)
	local at = CFrame.new(data.From:Lerp(data.At, share) * scale)
	part.Size = data.Size * share * scale
	if weld.Part0 == nil then
		-- In place before it is joined: moving a joined part would move the whole giant
		part.CFrame = holder.CFrame * at
	end
	weld.C0 = at
end

function GolemMass.Show(model: Model, scale: number, levels: Levels)
	local shell = model:FindFirstChild(Golem.Folder)
	local kind = model:GetAttribute("GolemKind")
	local rock = if typeof(kind) == "string" then MassMeshData[kind] else nil
	if shell == nil or rock == nil or shell:GetAttribute(Golem.Sculpted) ~= true then
		return
	end
	local meshes: Instance? = nil
	if next(levels) ~= nil then
		local set = "Mass" .. kind :: string
		Meshes.Want(set .. "Light")
		Meshes.Want(set)
		meshes = Meshes.Find(set .. "Light") -- like the body (Shared/Golem)
	end
	local body = shell:FindFirstChild("LowerTorso")
	for name, data in rock do
		local level = levels[partOf(name)] or 0
		local worn = shell:FindFirstChild(name)
		if level < (data.Level or 1) then
			if worn then
				worn:Destroy()
			end
			continue
		end
		local holder = model:FindFirstChild(data.On)
		if holder == nil or not holder:IsA("BasePart") then
			continue
		end
		if worn and worn:IsA("BasePart") then
			place(worn, worn:FindFirstChild("Hold") :: Weld, holder, data, level, scale)
			continue
		end
		local template = if meshes then meshes:FindFirstChild(name) else nil
		if template == nil or not template:IsA("BasePart") then
			continue
		end
		local part = template:Clone()
		part.Name = name
		part.Color = if body and body:IsA("BasePart") then body.Color else part.Color -- as light or dark as this golem
		part.Material = GolemConfig.SculptedMaterial
		part.Anchored, part.Massless, part.RootPriority = false, true, -127
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		-- Lumps lie in the shadow of the body, or in their own: only shelves cast one worth drawing
		part.CastShadow = data.Level ~= nil
		part:SetAttribute(Golem.Sculpted, true)
		part:SetAttribute("Shadeless", data.Level == nil or nil)
		local weld = Instance.new("Weld")
		weld.Name = "Hold"
		place(part, weld, holder, data, level, scale)
		weld.Part0, weld.Part1 = holder, part
		weld.Parent = part
		part.Parent = shell
	end
end

-- Takes the shelves of a part that are above the one opening at `level` out of sight on this screen, so that one can plan
-- under them; without a part all are shown.
function GolemMass.Uncover(shell: Instance, kind: string, part: string?, level: number)
	for name, data in MassMeshData[kind] or {} do
		if data.Level == nil then
			continue
		end
		local rock = shell:FindFirstChild(name)
		if rock and rock:IsA("BasePart") then
			rock.LocalTransparencyModifier = if part == partOf(name) and data.Level < level then 1 else 0
		end
	end
end

-- Golem.Wear for the rock in a shell. True when nothing is left to do; false while the meshes are not there.
function GolemMass.Wear(shell: Instance, kind: string, light: boolean): boolean
	local meshes: Instance? = nil
	for name in MassMeshData[kind] or {} do
		local part = shell:FindFirstChild(name)
		if part == nil or not part:IsA("MeshPart") then
			continue
		end
		meshes = meshes or Meshes.Find("Mass" .. kind .. (if light then "Light" else ""))
		if meshes == nil then
			return false
		end
		local template = meshes:FindFirstChild(name)
		if template and template:IsA("MeshPart") then
			part:ApplyMesh(template)
		end
	end
	return true
end

return table.freeze(GolemMass)
