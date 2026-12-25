--!strict
-- Shows shapes from Blender for the first time where it does not hurt. The first look at a shape holds the picture up on
-- Windows (RevealConfig), so what everybody sees at the start is shown once behind the cover, and the pictures on the cards
-- are filled one shape after the other, only on cards that can be seen.
--
--     Reveal.Warm(till, sets)           behind the cover; yields until all shapes in the world and in the sets have been shown
--     Reveal.Warmed()                   how many of them are done, and of how many
--     Reveal.Settle(most)               yields until the picture runs smoothly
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

local shown, toShow = 0, 0
local usual = RevealConfig.Usual -- seconds of a frame on this device

-- What the camera sees behind the cover: straight up from where it is
function Reveal.Sky(view: CFrame): CFrame
	return CFrame.new(view.Position) * CFrame.Angles(math.pi / 2, 0, 0)
end

-- Everything in the world, and in these sets, whose shape has not been shown yet: one part for each shape, the sets and
-- what is near first
local function unseen(sets: { string }, known: { [string]: boolean }): { MeshPart }
	local from = workspace.CurrentCamera.CFrame.Position
	local nearest: { [string]: { Part: MeshPart, Far: number } } = {}
	local function look(item: Instance, near: boolean)
		local set = item:GetAttribute("MeshSet")
		if item:IsA("MeshPart") and typeof(set) == "string" then
			local shape = `{set}/{tostring(item.MeshSize)}` -- parts are renamed, their mesh is not
			local far = if near then 0 else (item.Position - from).Magnitude
			if not known[shape] and (nearest[shape] == nil or far < nearest[shape].Far) then
				nearest[shape] = { Part = item, Far = far }
			end
		end
	end
	for _, item in workspace:GetDescendants() do
		look(item, false)
	end
	for _, set in sets do
		local folder = Meshes.Find(set)
		for _, item in if folder then folder:GetChildren() else {} do
			look(item, true)
		end
	end
	local list: { { Part: MeshPart, Far: number } } = {}
	for shape, one in nearest do
		known[shape] = true
		table.insert(list, one)
	end
	table.sort(list, function(one: { Part: MeshPart, Far: number }, other: { Part: MeshPart, Far: number }): boolean
		return one.Far < other.Far
	end)
	local parts: { MeshPart } = {}
	for index, one in list do
		parts[index] = one.Part
	end
	return parts
end

-- Frames as quick as usual again, or `most` seconds gone. Returns the seconds this took longer than usual.
local function settle(most: number, frames: number): number
	local began, quick, over = os.clock(), 0, 0
	while quick < frames and os.clock() - began < most do
		local dt = RunService.RenderStepped:Wait()
		over += math.max(0, dt - usual)
		quick = if dt < usual * RevealConfig.Quick then quick + 1 else 0
	end
	return over
end

-- What a frame takes here while there is nothing to see: 33 ms on many phones
local function measure()
	local frames: { number } = {}
	for index = 1, RevealConfig.Sample do
		frames[index] = RunService.RenderStepped:Wait()
	end
	table.sort(frames)
	usual = math.clamp(frames[math.ceil(#frames / 2)], RevealConfig.Usual, 1 / 20)
end

-- Shows a few shapes in front of the camera, and waits until that is digested
local function showBlock(holder: Folder, parts: { MeshPart }, from: number, number: number): number
	local sky = Reveal.Sky(workspace.CurrentCamera.CFrame)
	local wide = math.ceil(math.sqrt(number))
	local copies: { MeshPart } = {}
	for index = from, math.min(from + number - 1, #parts) do
		local part = parts[index]:Clone()
		part:ClearAllChildren()
		local size = part.Size
		local place = index - from
		part.Size = size * RevealConfig.Size / math.max(size.X, size.Y, size.Z)
		part.Anchored, part.CastShadow, part.Transparency = true, false, 0
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CFrame = sky * CFrame.new(place % wide - wide / 2, place // wide - wide / 2, -RevealConfig.Ahead)
		part.Parent = holder
		table.insert(copies, part)
	end
	local over = settle(RevealConfig.RestMost, 3)
	for _, part in copies do
		part:Destroy()
	end
	return over
end

-- Yields until every shape that stands in the world or belongs to the sets has been shown, or until os.clock() says `till`. The camera has to
-- look at Reveal.Sky meanwhile (LoadingController).
function Reveal.Warm(till: number, sets: { string })
	measure()
	local holder = Instance.new("Folder")
	holder.Name = "Warming"
	holder.Parent = workspace
	local known: { [string]: boolean } = {}
	local count: { [number]: number } = {}
	local cost: { [number]: number } = {}
	local turn = 0
	local since = os.clock()
	while os.clock() < till and os.clock() - since < RevealConfig.Look do
		local parts = unseen(sets, known)
		toShow += #parts
		local from = 1
		while from <= #parts and os.clock() < till do
			local number = RevealConfig.Blocks[turn % #RevealConfig.Blocks + 1]
			turn += 1
			cost[number] = (cost[number] or 0) + showBlock(holder, parts, from, number)
			local done = math.min(number, #parts - from + 1)
			count[number] = (count[number] or 0) + done
			shown += done
			from += number
		end
		if #parts > 0 then
			since = os.clock()
		end
		task.wait(0.1)
	end
	holder:Destroy()
	if RunService:IsStudio() then
		for number, shapes in count do
			print(
				string.format(
					"[Pace] first look, %d at a time: %d shapes, %.0f ms each",
					number,
					shapes,
					cost[number] / shapes * 1000
				)
			)
		end
	end
end

-- How many shapes have been shown behind the cover, and how many are known
function Reveal.Warmed(): (number, number)
	return shown, toShow
end

-- Yields until the picture runs smoothly, at most this many seconds
function Reveal.Settle(most: number)
	settle(most, 10)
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
