--!strict
-- Puts the models of art/kit (Blender) into the world, on the server or on a client.
--
--     Models.Place(folder, "WorldNature", "Oak", CFrame.new(foot), 1.2)
--
-- The frame is at the model's foot, its front looks along the frame's -Z. While the meshes are still being made (Shared/Meshes)
-- an invisible part keeps the place on the server and is exchanged later; its name, attributes and children move over. If they
-- don't come at all, and on a client that is too early, a plain shape in the model's mean colour stands there.
-- A model never collides by itself: put plain invisible parts where something has to be solid.
local RunService = game:GetService("RunService")

local LoadingConfig = require(script.Parent.Config.LoadingConfig)
local DetailRules = require(script.Parent.DetailRules)
local Meshes = require(script.Parent.Meshes)

export type Data = {
	Size: Vector3,
	At: Vector3,
	Tris: number,
	Color: Color3,
	Neon: boolean?,
	Stone: boolean?,
	Sheet: boolean?, -- thin leaves, cloth or boards that are seen from both sides (art/kit/facing.py)
}

export type Options = {
	Name: string?,
	Tint: Color3?, -- multiplied into the model's colours
	Shadow: boolean?, -- default false
	Transparency: number?,
}

local PATIENCE = 180 -- seconds until the plain shapes show
local REBUILT = 3 -- seconds in which a client's builders exchange their plain shapes once the meshes are there
local BATCH = 150 -- parts exchanged in one frame

type Waiting = { Holder: Part, Set: string, Name: string, Color: Color3, Options: Options }

local Models = {}

local folder: any = script.Parent.Config.ModelData
local isClient = RunService.IsClient ~= nil and RunService:IsClient()
local queues: { [string]: { Waiting } } = {}

function Models.Data(set: string, name: string): Data
	local data: Data? = (require :: any)(folder[set])[name]
	assert(data, `no model {name} in {set}`)
	return data
end

local function middle(data: Data, frame: CFrame, scale: Vector3): CFrame
	return frame * CFrame.new(data.At * scale)
end

local function dress(part: BasePart, data: Data, options: Options)
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = options.Shadow == true
	part.Material = if data.Neon then Enum.Material.Neon else Enum.Material.Plaster -- like the golem; SmoothPlastic shines like porcelain
	part.Transparency = options.Transparency or 0
	part:SetAttribute("Sheer", if part.Transparency > 0.5 then true else nil) -- hides nothing: Shared/ArrivalView
end

local function fromMesh(mesh: MeshPart, data: Data, frame: CFrame, scale: Vector3, options: Options): BasePart
	local part = mesh:Clone()
	part.Size = data.Size * scale
	part.CFrame = frame
	dress(part, data, options)
	part.DoubleSided = data.Sheet == true
	part.Color = options.Tint or Color3.new(1, 1, 1)
	return part
end

local function showPlain(holder: Part, data: Data, options: Options)
	holder.Transparency = options.Transparency or 0
	holder.Color = data.Color
end

-- The mesh takes the holder's place
local function exchange(one: Waiting)
	local holder = one.Holder
	local mesh = Meshes.Get(one.Set, one.Name)
	if holder.Parent == nil or mesh == nil then
		return
	end
	-- Whoever built it may have made the holder bigger or given it another colour since
	local part = fromMesh(mesh, Models.Data(one.Set, one.Name), holder.CFrame, Vector3.one, one.Options)
	part.Size = holder.Size
	if holder.Color ~= one.Color then
		part.Color = holder.Color :: Color3
	end
	part.Name = holder.Name
	part.Transparency = one.Options.Transparency or 0
	part.Material = holder.Material -- a rune that sleeps is no neon
	for key, value in holder:GetAttributes() do
		part:SetAttribute(key, value)
	end
	for _, child in holder:GetChildren() do
		child.Parent = part
	end
	part.Parent = holder.Parent
	holder:Destroy()
end

local function exchangeAll(list: { Waiting })
	for index, one in list do
		exchange(one)
		if index % BATCH == 0 then
			task.wait()
		end
	end
end

-- On Windows a shape that is new to the picture waits in a queue of about ten a second, and the game stutters as long as many
-- are waiting (DESIGN.md, "First look"). So the land is dressed only where players can see it: big things from far away, small
-- ones near by, and new shapes come a few at a time, the nearest first. What is dressed stays so. Until then its invisible
-- holders stand there. It begins when all of the land's meshes are made, because the queue holds up the making as well.
local land: { [string]: boolean } = {}
local bare: { Waiting } = {} -- whose meshes are made
local released = isClient
local eyes: () -> { Vector3 } = function()
	return {}
end

local function longestOf(size: Vector3): number
	return math.max(size.X, size.Y, size.Z)
end

-- All holders that wait for the same shape
type Kind = { Key: string, Away: number, List: { Waiting } }

local given: { [string]: boolean } = {} -- shapes that stand somewhere: more of them cost next to nothing
local owed = 0 -- new shapes that came all at once, and that the next ones wait for

local function awayFrom(places: { Vector3 }, at: Vector3): number
	local least = math.huge
	for _, place in places do
		local x, z = at.X - place.X, at.Z - place.Z
		least = math.min(least, math.sqrt(x * x + z * z))
	end
	return least
end

-- Takes out of `bare` what `wanted` says, by shape, the nearest first
local function pick(places: { Vector3 }, wanted: (away: number, longest: number) -> boolean): { Kind }
	local rest: { Waiting }, kinds: { Kind }, byKey: { [string]: Kind } = {}, {}, {}
	for _, one in bare do
		local away = awayFrom(places, one.Holder.CFrame.Position)
		if wanted(away, longestOf(one.Holder.Size)) then
			local key = `{one.Set}/{one.Name}`
			local kind = byKey[key]
			if kind == nil then
				kind = { Key = key, Away = away, List = {} }
				byKey[key] = kind
				table.insert(kinds, kind)
			end
			kind.Away = math.min(kind.Away, away)
			table.insert(kind.List, one)
		else
			table.insert(rest, one)
		end
	end
	bare = rest
	table.sort(kinds, function(a: Kind, b: Kind): boolean
		return if a.Away == b.Away then a.Key < b.Key else a.Away < b.Away
	end)
	return kinds
end

-- Dresses everything close to these places at once, for a moment when nobody sees the picture. Yields.
function Models.Dress(places: { Vector3 })
	local due: { Waiting } = {}
	for _, kind in
		pick(places, function(away)
			return away <= LoadingConfig.DressAtOnce
		end)
	do
		if not given[kind.Key] then
			given[kind.Key] = true
			owed += 1
		end
		table.move(kind.List, 1, #kind.List, #due + 1, due)
	end
	exchangeAll(due)
end

-- Dresses what can be seen from these places, with only a few shapes that are new. Yields.
local function dressSome(places: { Vector3 })
	local room = LoadingConfig.DressNew
	local paid = math.min(owed, room)
	owed -= paid
	room -= paid
	local due: { Waiting } = {}
	for _, kind in pick(places, DetailRules.Dresses) do
		if not given[kind.Key] and room > 0 then
			given[kind.Key] = true
			room -= 1
		end
		local list = if given[kind.Key] then due else bare
		table.move(kind.List, 1, #kind.List, #list + 1, list)
	end
	exchangeAll(due)
end

local function undress(set: string)
	for _, one in queues[set] or {} do
		table.insert(bare, one)
	end
	queues[set] = nil
end

local function release()
	if released then
		return
	end
	released = true
	for set in land do
		if Meshes.Find(set) then
			undress(set)
		end
	end
	Models.Dress(eyes())
	Meshes.SetPlaced()
	while true do
		task.wait(LoadingConfig.DressEvery)
		if #bare > 0 then
			dressSome(eyes())
		end
	end
end

local function landMade()
	for set in land do
		if Meshes.Find(set) == nil then
			return
		end
	end
	task.spawn(release)
end

-- For SculptService, when it starts to make them. `from`: where players see the land from.
function Models.HoldLand(from: () -> { Vector3 })
	eyes = from
	for _, sets in { LoadingConfig.Sets, LoadingConfig.Far } do
		for _, set in sets do
			land[set] = true
		end
	end
	for set in table.clone(land) do
		Meshes.When(set, landMade)
	end
	task.delay(LoadingConfig.HoldMost, release)
end

local function wait(one: Waiting)
	local queue = queues[one.Set]
	if queue then
		table.insert(queue, one)
		return
	end
	queues[one.Set] = { one }
	Meshes.When(one.Set, function()
		if not land[one.Set] then
			local list = queues[one.Set] or {}
			queues[one.Set] = nil
			exchangeAll(list)
		elseif released then
			undress(one.Set)
		end
	end)
	task.delay(PATIENCE, function()
		if Meshes.Find(one.Set) then
			return
		end
		for _, late in queues[one.Set] or {} do
			showPlain(late.Holder, Models.Data(late.Set, late.Name), late.Options)
			late.Color = late.Holder.Color -- not a colour somebody gave it: the mesh must not be tinted with it
		end
	end)
end

local function put(
	parent: Instance,
	set: string,
	name: string,
	frame: CFrame,
	scale: Vector3,
	options: Options
): BasePart
	local data = Models.Data(set, name)
	local at = middle(data, frame, scale)
	local mesh = Meshes.Get(set, name)
	local part: BasePart
	if mesh then
		part = fromMesh(mesh, data, at, scale, options)
		part.Parent = parent
	else
		local holder = Instance.new("Part")
		holder.Size = data.Size * scale
		holder.CFrame = at
		dress(holder, data, options)
		holder.TopSurface, holder.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if isClient then
			-- Hamlets are built again when the meshes are there. The plain shape shows for what is not, or if none come.
			holder.Transparency = 1
			local shown = false
			local function show()
				if not shown and holder.Parent then
					shown = true
					showPlain(holder, data, options)
				end
			end
			Meshes.When(set, function()
				task.delay(REBUILT, show)
			end)
			task.delay(PATIENCE, show)
		else
			holder.Transparency = 1
			holder:SetAttribute("Tint", options.Tint)
			wait({ Holder = holder, Set = set, Name = name, Color = holder.Color, Options = options })
		end
		holder.Parent = parent
		part = holder
	end
	part.Name = options.Name or name
	part:SetAttribute("Model", `{set}/{name}`)
	return part
end

-- scale: one number, or a Vector3 for a model that is stretched. What glows is a child of the part that comes back.
function Models.Place(
	parent: Instance,
	set: string,
	name: string,
	frame: CFrame,
	scale: (number | Vector3)?,
	options: Options?
): BasePart
	local size = if typeof(scale) == "Vector3" then scale else Vector3.one * ((scale :: number?) or 1)
	local given: Options = options or {}
	local part = put(parent, set, name, frame, size, given)
	local glow = `{name}_glow`
	if (require :: any)(folder[set])[glow] then
		put(part, set, glow, frame, size, { Transparency = given.Transparency, Name = "Glow" })
	end
	return part
end

-- Moves a placed model and what glows on it to a new frame at its foot
function Models.Move(part: BasePart, frame: CFrame)
	local path = part:GetAttribute("Model") :: string
	local set, name = string.match(path, "^(.-)/(.+)$")
	local data = Models.Data(set :: string, name :: string)
	local scale = part.Size / data.Size
	part.CFrame = middle(data, frame, scale)
	local glow = part:FindFirstChild("Glow")
	if glow and glow:IsA("BasePart") then
		glow.CFrame = middle(Models.Data(set :: string, `{name}_glow`), frame, scale)
	end
end

return table.freeze(Models)
