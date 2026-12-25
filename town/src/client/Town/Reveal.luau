--!strict
-- Shows shapes from Blender for the first time where it does not hurt. The first look at a shape holds the picture up on
-- Windows (RevealConfig), so what everybody sees at the start is shown once behind the cover, and the pictures on the cards
-- are filled one shape after the other, only on cards that can be seen.
--
--     Reveal.Warm(sets)                 behind the cover; yields until all shapes of the sets have been shown
--     Reveal.Warmed()                   how many of its sets are done, and of how many
--     Reveal.Picture(viewport, key, build)   puts a model into a card's viewport, as soon as it can be seen
--     Reveal.Busy()                     true while pictures are being filled
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Meshes = require(Shared.Meshes)
local RevealConfig = require(Shared.Config.RevealConfig)

type Pending = { Viewport: ViewportFrame, Key: string, Build: () -> Model? }

local Reveal = {}

-- Behind the cover ----------------------------------------------------------------------------------------------------

local warmed, toWarm = 0, 0

local function byFidelity(folder: Folder): { [Enum.RenderFidelity]: { MeshPart } }
	local groups: { [Enum.RenderFidelity]: { MeshPart } } = {}
	for _, item in folder:GetChildren() do
		if item:IsA("MeshPart") then
			local group = groups[item.RenderFidelity] or {}
			groups[item.RenderFidelity] = group
			table.insert(group, item)
		end
	end
	return groups
end

-- Shows a few shapes in front of the camera; returns the seconds this took longer than the frames themselves
local function showBlock(holder: Folder, templates: { MeshPart }, from: number): number
	local camera = workspace.CurrentCamera
	local shown: { BasePart } = {}
	for index = from, math.min(from + RevealConfig.Block - 1, #templates) do
		local part = templates[index]:Clone()
		local size = part.Size
		part.Size = size * RevealConfig.Size / math.max(size.X, size.Y, size.Z)
		part.CFrame = camera.CFrame * CFrame.new((index - from) - RevealConfig.Block / 2, 0, -RevealConfig.Ahead)
		part.CastShadow = false
		part.Parent = holder
		table.insert(shown, part)
	end
	local over = 0
	for _ = 1, RevealConfig.Rest do
		over += math.max(0, RunService.RenderStepped:Wait() - 1 / 60)
		for index, part in shown do
			part.CFrame = camera.CFrame * CFrame.new(index - RevealConfig.Block / 2, 0, -RevealConfig.Ahead)
		end
	end
	for _, part in shown do
		part:Destroy()
	end
	return over
end

function Reveal.Warm(sets: { string })
	toWarm += #sets
	local holder = Instance.new("Folder")
	holder.Name = "Warming"
	holder.Parent = workspace
	local count: { [string]: number } = {}
	local cost: { [string]: number } = {}
	for _, set in sets do
		local folder = Meshes.Find(set)
		while folder == nil do
			task.wait()
			folder = Meshes.Find(set)
		end
		for fidelity, templates in byFidelity(folder :: Folder) do
			for from = 1, #templates, RevealConfig.Block do
				cost[fidelity.Name] = (cost[fidelity.Name] or 0) + showBlock(holder, templates, from)
			end
			count[fidelity.Name] = (count[fidelity.Name] or 0) + #templates
		end
		warmed += 1
	end
	holder:Destroy()
	if RunService:IsStudio() then
		for name, shapes in count do
			print(
				string.format(
					"[Pace] first look at %d shapes (%s): %.0f ms each",
					shapes,
					name,
					cost[name] / shapes * 1000
				)
			)
		end
	end
end

function Reveal.Warmed(): (number, number)
	return warmed, toWarm
end

-- Pictures on cards ---------------------------------------------------------------------------------------------------

local pending: { Pending } = {}
local models: { [string]: Model } = {} -- all of whose shapes have been shown: a copy costs nothing
local filling = false

local function canBeSeen(viewport: ViewportFrame): boolean
	local at, size = viewport.AbsolutePosition, viewport.AbsoluteSize
	local above: Instance? = viewport
	while above and not above:IsA("LayerCollector") do
		if above:IsA("GuiObject") then
			if not above.Visible then
				return false
			end
			if above.ClipsDescendants then
				local corner, room = above.AbsolutePosition, above.AbsoluteSize
				if
					at.X >= corner.X + room.X
					or at.Y >= corner.Y + room.Y
					or at.X + size.X <= corner.X
					or at.Y + size.Y <= corner.Y
				then
					return false
				end
			end
		end
		above = above.Parent
	end
	return above ~= nil and (above :: any).Enabled ~= false
end

-- Seen from its front corner
local function aim(viewport: ViewportFrame, model: Model)
	local box, size = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local distance = size.Magnitude / 2 / math.sin(math.rad(15)) * 0.92
	camera.CFrame = CFrame.lookAt(box.Position + Vector3.new(0.56, 0.55, -0.83).Unit * distance, box.Position)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

local function rest()
	local dt = RunService.RenderStepped:Wait()
	if dt > RevealConfig.Slow then
		task.wait(dt * RevealConfig.Pause)
	end
end

local function fill(one: Pending)
	local known = models[one.Key]
	if known then
		local copy = known:Clone()
		aim(one.Viewport, copy)
		copy.Parent = one.Viewport
		return
	end
	local model = one.Build()
	if model == nil then
		return
	end
	aim(one.Viewport, model)
	local shapes: { { Part: MeshPart, Parent: Instance } } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("MeshPart") and item.Parent then
			table.insert(shapes, { Part = item, Parent = item.Parent })
		end
	end
	local whole = if #shapes > 0 then model:Clone() else nil -- of plain parts: its shapes have not arrived yet
	for _, shape in shapes do
		shape.Part.Parent = nil
	end
	model.Parent = one.Viewport
	for _, shape in shapes do
		shape.Part.Parent = shape.Parent
		rest()
		if not one.Viewport:IsDescendantOf(game) then
			return -- the cards were made anew; the new one is waiting too
		end
	end
	if whole then
		models[one.Key] = whole
	end
end

local function nextSeen(): Pending?
	for index = #pending, 1, -1 do
		if not pending[index].Viewport:IsDescendantOf(game) then
			table.remove(pending, index)
		end
	end
	for index, one in pending do
		if canBeSeen(one.Viewport) then
			table.remove(pending, index)
			return one
		end
	end
	return nil
end

local function work()
	while true do
		RunService.RenderStepped:Wait() -- cards made in this frame are in their place now
		local one = nextSeen()
		filling = one ~= nil
		if one then
			local ok, problem = pcall(fill, one)
			if not ok then
				warn(`[Reveal] No picture of {one.Key}: {problem}`)
			end
		elseif #pending == 0 then
			break
		else
			task.wait(0.1)
		end
	end
end

local working = false

function Reveal.Picture(viewport: ViewportFrame, key: string, build: () -> Model?)
	table.insert(pending, { Viewport = viewport, Key = key, Build = build })
	if not working then
		working = true
		task.spawn(function()
			work()
			working = false
		end)
	end
end

function Reveal.Busy(): boolean
	return filling
end

return table.freeze(Reveal)
