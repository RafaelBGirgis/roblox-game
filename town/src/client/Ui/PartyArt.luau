--!strict
-- Portraits of the heroes and of who goes with them: the figures from Blender in a little window, or a drawn face until their
-- meshes are there.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InsideConfig = require(Shared.Config.InsideConfig)
local Meshes = require(Shared.Meshes)
local PartyConfig = require(Shared.Config.PartyConfig)
local Types = require(Shared.Config.CityMeshes.Types)
local Heroes: Types.Manifest = require(Shared.Config.CityMeshes.Hero) :: any
local People: Types.Manifest = require(Shared.Config.CityMeshes.People) :: any

local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)

local PartyArt = { Sets = { "CityHero", "CityPeople" } }

local SIZE = 10 -- studs to a cell
local WALL = Color3.fromRGB(92, 86, 82)
local COATS: { [string]: { Color3 | string } } = {
	Spears = { Color3.fromRGB(176, 62, 52), "Cap" },
	Archers = { Color3.fromRGB(94, 124, 78), "Hood" },
	Climbers = { Color3.fromRGB(86, 104, 140), "Cap" },
	Settlers = { Color3.fromRGB(196, 146, 84), "Wide" },
}

-- Head and shoulders of a figure. False when a mesh of it is missing.
local function show(holder: Frame, asset: Types.Asset, set: string): boolean
	local viewport: ViewportFrame = Kit.new("ViewportFrame", {
		Name = "Figure",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Ambient = Color3.fromRGB(176, 168, 160),
		LightColor = Color3.fromRGB(255, 236, 206),
		LightDirection = Vector3.new(-0.5, -0.8, 0.7),
	})
	local top = 0
	for _, piece in asset.Pieces do
		local template = Meshes.Get(set, piece.Mesh)
		if template == nil then
			viewport:Destroy()
			return false
		end
		local part = template:Clone()
		part.Size = piece.Size * SIZE
		part.CFrame = CFrame.new(piece.At * SIZE)
		part.Color = Color3.new(1, 1, 1)
		part.Anchored = true
		part.Parent = viewport
		-- A hero's head is a piece of its own, a settler's belongs to the body
		if piece.Name == "Body" or piece.Name == "Head" then
			top = math.max(top, (piece.At.Y + piece.Size.Y / 2) * SIZE)
		end
	end
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local look = Vector3.new(0, top - 2.6, 0)
	camera.CFrame = CFrame.lookAt(look + Vector3.new(3.4, 1.6, -11), look)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	viewport.Parent = holder
	return true
end

local function draw(holder: Frame, key: string, asset: Types.Asset?, set: string, coat: Color3, hat: string)
	local meshed = asset ~= nil and Meshes.Find(set) ~= nil
	local wanted = `{key} {meshed}`
	if holder:GetAttribute("Shows") == wanted then
		return
	end
	holder:SetAttribute("Shows", wanted)
	for _, name in { "Figure", "Face" } do
		local old = holder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	holder.BackgroundColor3 = WALL
	if asset and meshed and show(holder, asset, set) then
		return
	end
	local face = Kit.Box({
		Name = "Face",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromScale(0.86, 0.9),
		Parent = holder,
	})
	Icons.DrawPerson(face, coat, hat)
end

function PartyArt.Hero(holder: Frame, kind: string)
	local hero = InsideConfig.Heroes[kind]
	if hero then
		draw(
			holder,
			kind,
			Heroes[hero.Figure or ""],
			"CityHero",
			hero.Top,
			if kind == "Fieldstone" then "Wide" else "Hood"
		)
	end
end

function PartyArt.Kind(holder: Frame, kind: string)
	local coat = COATS[kind]
	draw(
		holder,
		kind,
		People[PartyConfig.Kinds[kind].Figures[1]],
		"CityPeople",
		(if coat then coat[1] else WALL) :: Color3,
		(if coat then coat[2] else "") :: string
	)
end

return PartyArt
