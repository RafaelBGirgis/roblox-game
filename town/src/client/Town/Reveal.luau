--!strict
-- Shows shapes from Blender for the first time where it does not hurt. The first look at a shape holds the picture up on
-- Windows (RevealConfig), so what everybody sees at the start is shown once behind the cover, and the pictures on the cards
-- are filled one shape after the other, only on cards that can be seen.
--
--     Reveal.Arrive(set, folder)        for Meshes.Listen: shows a set that arrives, together with others, and then opens it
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
local known: { [string]: boolean } = {} -- shapes that have been shown
local usual = RevealConfig.Usual -- seconds of a frame on this device

-- What the camera sees behind the cover: straight up from where it is
function Reveal.Sky(view: CFrame): CFrame
	return CFrame.new(view.Position) * CFrame.Angles(math.pi / 2, 0, 0)
end

-- Everything in the world, and in these sets, whose shape has not been shown yet: one part for each shape, the sets and
-- what is near first
local function unseen(sets: { string }): { MeshPart }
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

local covered = true
local buildings: () -> number = function()
	return 0
end

local holder: Folder? = nil

-- The cover is gone: from now on nothing may be shown in front of the camera, and what still hangs there goes under ground
function Reveal.Uncover()
	covered = false
	local folder = holder
	for _, part in if folder then folder:GetChildren() else {} do
		if part:IsA("BasePart") then
			part.Position = Vector3.new(part.Position.X, RevealConfig.Under, part.Position.Z)
		end
	end
end

-- Who knows how many buildings this player's town has
function Reveal.CountWith(count: () -> number)
	buildings = count
end

-- Brings shapes into the world, a block in each frame: before the camera behind the cover, else under the ground
local function show(parts: { MeshPart }, till: number)
	local folder = holder
	if folder == nil then
		local new = Instance.new("Folder")
		new.Name = "Warming"
		new.Parent = workspace
		holder, folder = new, new
	end
	local wide = math.ceil(math.sqrt(RevealConfig.Block))
	for from = 1, #parts, RevealConfig.Block do
		if os.clock() > till then
			return
		end
		local view = workspace.CurrentCamera.CFrame
		local middle = if covered
			then Reveal.Sky(view) * CFrame.new(0, 0, -RevealConfig.Ahead)
			else CFrame.new(view.X, RevealConfig.Under, view.Z)
		local copies: { MeshPart } = {}
		for index = from, math.min(from + RevealConfig.Block - 1, #parts) do
			local part = parts[index]:Clone()
			part:ClearAllChildren()
			local size = part.Size
			local place = index - from
			part.Size = size * RevealConfig.Size / math.max(size.X, size.Y, size.Z)
			part.Anchored, part.CastShadow, part.Transparency = true, false, 0
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part.CFrame = middle * CFrame.new(place % wide - wide / 2, place // wide - wide / 2, 0)
			part.Parent = folder
			table.insert(copies, part)
		end
		local over = settle(RevealConfig.RestMost, 3)
		shown += #copies
		if RunService:IsStudio() then
			print(string.format("[Pace] first look, %d together: %.0f ms", #copies, over * 1000))
		end
		task.delay(RevealConfig.Keep, function()
			for _, part in copies do
				part:Destroy()
			end
		end)
	end
end

-- Yields until every shape that stands in the world or belongs to the sets has been shown, or until os.clock() says `till`.
-- The camera has to look at Reveal.Sky meanwhile (LoadingController).
function Reveal.Warm(till: number, sets: { string })
	measure()
	local since = os.clock()
	while os.clock() < till and os.clock() - since < RevealConfig.Look do
		local parts = unseen(sets)
		if #parts > 0 then
			toShow += #parts
			show(parts, till)
			since = os.clock()
		end
		task.wait(0.1)
	end
end

-- Sets on their way in -------------------------------------------------------------------------------------------------

type Coming = { Set: string, Folder: Folder }
local coming: { Coming } = {}
local last = 0 -- when the newest came
local taking = false

-- Whether it is worth a stutter to show all of a set before anybody needs it
local function ahead(set: string): boolean
	if string.match(set, "^Golem") then
		return false -- the server puts them on, all at once
	elseif string.match(set, "^City") and set ~= "CityPeople" then
		return buildings() >= RevealConfig.TownFrom
	end
	return true
end

local function take()
	while #coming > 0 do
		local shapes = 0
		for _, one in coming do
			shapes += #one.Folder:GetChildren()
		end
		if shapes < RevealConfig.Block and os.clock() - last < RevealConfig.Gather then
			task.wait()
			continue
		end
		local now = coming
		coming = {}
		local parts: { MeshPart } = {}
		for _, one in now do
			for _, part in one.Folder:GetChildren() do
				if part:IsA("MeshPart") then
					local shape = `{one.Set}/{tostring(part.MeshSize)}`
					if not known[shape] then
						known[shape] = true
						table.insert(parts, part)
					end
				end
			end
		end
		toShow += #parts
		local ok, problem = pcall(show, parts, math.huge)
		if not ok then
			warn(`[Reveal] {problem}`) -- they stutter when they are first seen, but they are there
		end
		for _, one in now do
			Meshes.Open(one.Set)
		end
	end
end

function Reveal.Arrive(set: string, folder: Folder)
	if not ahead(set) then
		Meshes.Open(set)
		return
	end
	table.insert(coming, { Set = set, Folder = folder })
	last = os.clock()
	if not taking then
		taking = true
		task.spawn(function()
			take()
			taking = false
		end)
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
	local filled = models[one.Key]
	if filled then
		local copy = filled:Clone()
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
