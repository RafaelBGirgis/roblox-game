--!strict
-- The ground under a hero (HERO.md, "The client"): unseen parts that a body can't pass, from Shared/Inside. Solid blocks
-- for rock, floors, houses and walls, trusses to climb where the ladders are, and a sign at every door between the
-- districts. Only the grid the hero is in and those behind its open doors are solid. When the kingdom changes, only
-- what is new is made and only what is gone is removed (Shared/InsideGround tells which): nothing is ever built anew
-- as a whole.
--
-- All of it is made on the player's own machine, which owns the hero's body. Nobody else has these parts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GridConfig = require(Shared.Config.GridConfig)
local Inside = require(Shared.Inside)
local InsideGround = require(Shared.InsideGround)
local KingdomTypes = require(Shared.KingdomTypes)

type GridId = GridConfig.GridId
type State = KingdomTypes.KingdomState

local Ground = {
	Shown = "ShowInsideGround", -- attribute of workspace: true shows the unseen parts, for whoever looks for a fault
}

type Built = {
	Solids: { [string]: BasePart },
	Climbs: { [string]: { BasePart } },
	Doors: { [string]: BasePart },
	Wanted: { [string]: Inside.Door }, -- the doors as they are now, by name
}

local origin = Vector3.zero
local folder: Folder? = nil
local built: { [GridId]: Built } = {}
local waiting: { GridId } = {} -- grids whose ground is still to be brought up to date
local latest: State? = nil

local function shown(): boolean
	return workspace:GetAttribute(Ground.Shown) == true
end

local function block(name: string, center: Vector3, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = CFrame.new(origin + center)
	part.Anchored = true
	part.Transparency = if shown() then 0.6 else 1
	part.CanCollide = true
	part.CanQuery = false -- pointers and the camera look through it at what is drawn
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function ladder(name: string, climb: Inside.Climb, parent: Instance): { BasePart }
	local parts: { BasePart } = {}
	for _, truss in InsideGround.Trusses(climb) do
		local part = Instance.new("TrussPart")
		part.Name = name
		part.Size = truss.Size
		part.CFrame = CFrame.new(origin + truss.Center)
		part.Anchored = true
		part.Transparency = if shown() then 0.4 else 1
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Parent = parent
		table.insert(parts, part)
	end
	return parts
end

-- No block to walk into: InsideController asks where the hero stands. Only a sign that says where the door leads.
local function doorSign(name: string, door: Inside.Door, parent: Instance): BasePart
	local part = block(name, door.Center, Vector3.one, parent)
	part.CanCollide = false
	part.Transparency = 1
	local sign = Instance.new("BillboardGui")
	sign.Name = "Sign"
	sign.Size = UDim2.fromOffset(220, 44)
	sign.StudsOffsetWorldSpace = Vector3.new(0, door.Size.Y / 2 + 1.5, 0)
	sign.MaxDistance = 90
	sign.LightInfluence = 0
	sign.AlwaysOnTop = false
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 0.25
	label.BackgroundColor3 = if door.Open then Color3.fromRGB(58, 48, 46) else Color3.fromRGB(110, 50, 44)
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 16
	label.TextWrapped = true
	label.TextColor3 = Color3.fromRGB(255, 252, 240)
	label.Text = if door.Open then `To {door.Name}` else `{door.Name}: opens with {door.People} people`
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label
	label.Parent = sign
	sign.Parent = part
	return part
end

local function removeGrid(grid: GridId)
	local old = built[grid]
	built[grid] = nil
	if old == nil then
		return
	end
	for _, part in old.Solids do
		part:Destroy()
	end
	for _, parts in old.Climbs do
		for _, part in parts do
			part:Destroy()
		end
	end
	for _, part in old.Doors do
		part:Destroy()
	end
end

-- Brings one grid up to date
local function apply(state: State, grid: GridId)
	local parent = folder
	if parent == nil then
		return
	end
	local have = built[grid]
	if have == nil then
		local new: Built = { Solids = {}, Climbs = {}, Doors = {}, Wanted = {} }
		built[grid] = new
		have = new
	end
	local want = InsideGround.Wanted(state, grid)

	local add, drop = InsideGround.Diff(have.Solids, want.Solids)
	for _, name in drop do
		have.Solids[name]:Destroy()
		have.Solids[name] = nil
	end
	for _, name in add do
		local box = want.Solids[name]
		local part = block(name, box.Center, box.Size, parent)
		if box.Right and box.Up then
			part.CFrame = CFrame.fromMatrix(origin + box.Center, box.Right, box.Up) -- a plate on a slope
		elseif box.Turn then
			part.CFrame *= CFrame.Angles(0, box.Turn, 0)
		end
		have.Solids[name] = part
	end

	add, drop = InsideGround.Diff(have.Climbs, want.Climbs)
	for _, name in drop do
		for _, part in have.Climbs[name] do
			part:Destroy()
		end
		have.Climbs[name] = nil
	end
	for _, name in add do
		have.Climbs[name] = ladder(name, want.Climbs[name], parent)
	end

	add, drop = InsideGround.Diff(have.Doors, want.Doors)
	for _, name in drop do
		have.Doors[name]:Destroy()
		have.Doors[name] = nil
	end
	for _, name in add do
		have.Doors[name] = doorSign(name, want.Doors[name], parent)
	end
	have.Wanted = want.Doors
end

-- Begins on a stage whose origin is `at` (Inside.Origin of the player's slot). Nothing is solid yet.
function Ground.Start(at: Vector3)
	Ground.Clear()
	origin = at
	local new = Instance.new("Folder")
	new.Name = "InsideGround"
	new.Parent = workspace
	folder = new
end

-- The kingdom as it is now and the grid the hero is in: that grid's ground is right when this returns, the grids behind
-- its open doors follow one with each Step, and all others are let go.
function Ground.Set(state: State, grid: GridId)
	if folder == nil then
		return
	end
	latest = state
	local wanted = InsideGround.Grids(state, grid)
	for id in built do
		if not table.find(wanted, id) then
			removeGrid(id)
		end
	end
	apply(state, grid)
	table.clear(waiting)
	for index = 2, #wanted do
		table.insert(waiting, wanted[index])
	end
end

-- One more grid, if any is waiting. True while there is more to do.
function Ground.Step(): boolean
	local state, grid = latest, table.remove(waiting, 1)
	if state and grid and folder then
		apply(state, grid)
	end
	return #waiting > 0
end

-- The doors of a grid as they are now, by name, for InsideGround.DoorAt
function Ground.Doors(grid: GridId): { [string]: Inside.Door }
	local have = built[grid]
	return if have then have.Wanted else {}
end

-- Is a grid's ground there?
function Ground.Has(grid: GridId): boolean
	return built[grid] ~= nil
end

-- Parts that are solid now, for whoever counts
function Ground.Count(): number
	local count = 0
	for _, have in built do
		for _ in have.Solids do
			count += 1
		end
		for _, parts in have.Climbs do
			count += #parts
		end
	end
	return count
end

function Ground.Clear()
	for id in built do
		removeGrid(id)
	end
	table.clear(waiting)
	latest = nil
	if folder then
		folder:Destroy()
		folder = nil
	end
end

return Ground
