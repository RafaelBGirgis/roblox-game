--!strict
-- Leaves scenery out of the picture that looks tiny from where the camera is, on this screen only: phones drew over
-- 5,000 parts on the meadow. LocalTransparencyModifier = 1 is not drawn by the engine, is never sent by the server and
-- leaves Transparency alone (deeds and fireflies use that). Far regions so become a few big shapes by themselves.
-- On Low and on touch devices every other tuft of grass is left out everywhere.
-- The decisions are Shared/DetailRules; the numbers Config/DetailConfig.
--
-- Looked at: BaseParts under workspace.Island's region folders, Gathers, Discoveries and Deeds, as streaming brings and
-- takes them. Never: Terrain, the ground, Battle Isle, Old Moss and everything else in a Persistent model, waystones,
-- solid parts wider than DetailConfig.SolidStuds, the folder of the deed that is going on, and parts Ui/ClearView fades
-- (see there). Characters, small life and deed markers are not under those folders.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DetailConfig = require(Shared.Config.DetailConfig)
local DetailRules = require(Shared.DetailRules)
local DiscoveryConfig = require(Shared.Config.DiscoveryConfig)
local RegionConfig = require(Shared.Config.RegionConfig)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local ClearView = require(Ui.ClearView)
local Settings = require(Ui.Settings)

local DetailController = { Priority = 95 }

-- One square of the map. The lists go together: part i has longest side Longest[i], stands at At[i], ...
type Cell = {
	Key: number,
	X: number, -- its middle
	Z: number,
	Parts: { BasePart },
	Longest: { number },
	At: { Vector3 },
	Hidden: { boolean }, -- what this controller wants, and has written unless ClearView holds the part
	Deed: { string | boolean }, -- id of the deed whose folder it is in, or false
	HiddenCount: number,
	Least: number, -- longest side of its smallest part (never grows back when parts leave: only costs a look)
	Most: number,
	Low: number, -- heights of its parts
	High: number,
	Away: number, -- squared, from the camera, when the round began
	Fresh: boolean, -- has parts that were not looked at yet
}
type Place = { Cell: Cell, Slot: number }
-- What was found out about a folder or model, for all parts right in it
type Verdict = { Fine: boolean, Deed: string | boolean }

local controllers: { [string]: any } = {}
local cells: { [number]: Cell } = {}
local places: { [BasePart]: Place } = {}
local verdicts: { [Instance]: Verdict } = setmetatable({}, { __mode = "k" }) :: any
local folders: { [string]: boolean } = {}
local island: Instance? = nil
local connections: { RBXScriptConnection } = {}

local queue: { Cell } = {} -- squares still to look at in this round
local queued = 0 -- how many of `queue` are done
local fresh: { Cell } = {} -- squares with new parts, looked at before the rest
local lookedFrom: Vector3? = nil
local lookedAhead: Vector3? = nil
local lastEye: Vector3? = nil
local speed = Vector3.zero -- of the camera, smoothed
local thinned = false -- half of the grass is left out
local level = "" -- what shadows are cast at
local shaded: { [BasePart]: boolean } = {} -- parts whose shadow was taken away here, solid ones too
local lookedFactor = -1
local lookedDeed: string? = nil
local touch = false
local warned = false
local shown, left = 0, 0 -- for Counts

---------------------------------------------------------------------------------------------------------------------
-- Which parts

-- Whether parts right in `parent` are scenery this controller may leave out, and of which deed.
local function verdictOf(parent: Instance, root: Instance): Verdict
	local known = verdicts[parent]
	if known then
		return known
	end
	local verdict: Verdict = { Fine = false, Deed = false }
	if parent == root then
		verdict.Fine = false
	elseif parent.Parent == root then
		verdict.Fine = folders[parent.Name] == true and parent:IsA("Folder")
	elseif parent.Parent == nil then
		return verdict -- not remembered: it is on its way out
	else
		local above = verdictOf(parent.Parent :: Instance, root)
		local fine, deed = above.Fine, above.Deed
		if fine and parent:IsA("Model") and parent.ModelStreamingMode == Enum.ModelStreamingMode.Persistent then
			fine = false -- a landmark: always there, always drawn
		end
		local over = parent.Parent :: Instance
		if fine and over.Parent == root then
			if over.Name == DetailConfig.DeedsFolder then
				deed = parent.Name
			elseif over.Name == "Discoveries" then
				local discovery = DiscoveryConfig[parent.Name]
				fine = not (discovery and discovery.Waystone)
			end
		end
		verdict.Fine = fine
		verdict.Deed = deed
	end
	verdicts[parent] = verdict
	return verdict
end

local function cellAt(position: Vector3): Cell
	local ix, iz = DetailRules.Cell(position.X, position.Z)
	local key = DetailRules.CellKey(ix, iz)
	local cell = cells[key]
	if cell == nil then
		local size = DetailConfig.CellStuds
		local made: Cell = {
			Key = key,
			X = (ix + 0.5) * size,
			Z = (iz + 0.5) * size,
			Parts = {},
			Longest = {},
			At = {},
			Hidden = {},
			Deed = {},
			HiddenCount = 0,
			Least = math.huge,
			Most = 0,
			Low = math.huge,
			High = -math.huge,
			Away = 0,
			Fresh = false,
		}
		cells[key] = made
		cell = made
	end
	return cell
end

local function add(instance: Instance)
	local root = island
	if root == nil or not instance:IsA("BasePart") or instance:IsA("Terrain") or places[instance] then
		return
	end
	local parent = instance.Parent
	if parent == nil then
		return
	end
	local verdict = verdictOf(parent, root)
	if not verdict.Fine then
		return
	end
	local size = instance.Size
	local longest = DetailRules.Longest(size.X, size.Y, size.Z)
	if instance.CastShadow and not DetailRules.Casts(level, longest) then
		instance.CastShadow = false
		shaded[instance] = true
	end
	if DetailRules.Keeps(longest, instance.CanCollide) then
		return
	end
	local at = instance.Position
	if thinned and not verdict.Deed and DetailRules.IsSpare(instance:GetAttribute("Model"), at.X, at.Z) then
		longest = 0 -- too small to be seen from anywhere
	end
	local cell = cellAt(at)
	local slot = #cell.Parts + 1
	cell.Parts[slot] = instance
	cell.Longest[slot] = longest
	cell.At[slot] = at
	cell.Hidden[slot] = false
	cell.Deed[slot] = verdict.Deed
	cell.Least = math.min(cell.Least, longest)
	cell.Most = math.max(cell.Most, longest)
	cell.Low = math.min(cell.Low, at.Y)
	cell.High = math.max(cell.High, at.Y)
	places[instance] = { Cell = cell, Slot = slot }
	shown += 1
	if not cell.Fresh then
		cell.Fresh = true
		table.insert(fresh, cell)
	end
end

local function remove(instance: Instance)
	if shaded[instance :: any] then
		shaded[instance :: any] = nil;
		(instance :: BasePart).CastShadow = true -- it may only move to another folder
	end
	local place = places[instance :: any]
	if place == nil then
		return
	end
	local part = instance :: BasePart
	places[part] = nil
	local cell, slot = place.Cell, place.Slot
	if cell.Hidden[slot] then
		cell.HiddenCount -= 1
		left -= 1
		if not ClearView.Holds(part) then
			part.LocalTransparencyModifier = 0 -- it may only move to another folder
		end
	else
		shown -= 1
	end
	local last = #cell.Parts
	if slot ~= last then
		local moved = cell.Parts[last]
		cell.Parts[slot] = moved
		cell.Longest[slot] = cell.Longest[last]
		cell.At[slot] = cell.At[last]
		cell.Hidden[slot] = cell.Hidden[last]
		cell.Deed[slot] = cell.Deed[last]
		places[moved].Slot = slot
	end
	cell.Parts[last] = nil
	cell.Longest[last] = nil
	cell.At[last] = nil
	cell.Hidden[last] = nil
	cell.Deed[last] = nil
	if last == 1 then
		cells[cell.Key] = nil -- one still in `queue` or `fresh` is empty and costs nothing
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Looking

local function set(cell: Cell, slot: number, hide: boolean)
	if cell.Hidden[slot] == hide then
		return
	end
	cell.Hidden[slot] = hide
	local change = if hide then 1 else -1
	cell.HiddenCount += change
	left += change
	shown -= change
	local part = cell.Parts[slot]
	if not ClearView.Holds(part) then
		part.LocalTransparencyModifier = if hide then 1 else 0
	end
end

local function verdictFrom(cell: Cell, eye: Vector3, factor: number): DetailRules.Verdict
	local dx, dz = cell.X - eye.X, cell.Z - eye.Z
	return DetailRules.CellVerdict(
		math.sqrt(dx * dx + dz * dz),
		eye.Y - cell.Low,
		eye.Y - cell.High,
		cell.Least,
		cell.Most,
		factor
	)
end

-- Looks at one square, from where the camera is and from where it will be soon; returns how many parts that took.
-- `factor` 0 shows everything.
local function look(cell: Cell, eye: Vector3, ahead: Vector3, factor: number, deed: string?): number
	cell.Fresh = false
	local count = #cell.Parts
	if count == 0 then
		return 0
	end
	if factor <= 0 then
		if cell.HiddenCount == 0 then
			return 0
		end
		for slot = 1, count do
			set(cell, slot, false)
		end
		return count
	end
	local verdict = DetailRules.Either(verdictFrom(cell, eye, factor), verdictFrom(cell, ahead, factor))
	local deeds = cell.Deed
	if verdict == "Shown" and cell.HiddenCount == 0 then
		return 0
	elseif verdict == "Hidden" and cell.HiddenCount == count and deed == nil then
		return 0
	end
	local hidden, longest, at = cell.Hidden, cell.Longest, cell.At
	for slot = 1, count do
		local hide = false
		if deeds[slot] ~= deed or deed == nil then -- false ~= nil: what is in no deed's folder is always looked at
			if verdict == "Mixed" then
				local distance = math.min((at[slot] - eye).Magnitude, (at[slot] - ahead).Magnitude)
				hide = DetailRules.Hides(hidden[slot], distance, longest[slot], factor)
			else
				hide = verdict == "Hidden"
			end
		end
		set(cell, slot, hide)
	end
	return count
end

local function levelNow(): string
	return DetailRules.Level(Settings.GetQuality(), Settings.Level(), touch)
end

local function factorNow(): number
	local store = controllers.TownStore
	local war = controllers.ModeController
	if store ~= nil and store.IsFighting() == true and not (war ~= nil and war.IsOn()) then
		return 0 -- on Battle Isle or in the Deep it rests: everything is as the server made it
	end
	return DetailRules.Factor(levelNow(), false)
end

local function unwatch()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for part in places do
		part.LocalTransparencyModifier = 0
	end
	for part in shaded do
		part.CastShadow = true
	end
	table.clear(shaded)
	table.clear(places)
	table.clear(cells)
	table.clear(queue)
	table.clear(fresh)
	queued, shown, left = 0, 0, 0
	lookedFrom, lookedAhead, lastEye = nil, nil, nil
	island = nil
end

local function watch(root: Instance)
	unwatch()
	island = root
	table.insert(connections, root.DescendantAdded:Connect(add))
	table.insert(connections, root.DescendantRemoving:Connect(remove))
	for _, instance in root:GetDescendants() do
		add(instance)
	end
end

-- Where the camera will be in a moment if it goes on like this
local function foresee(eye: Vector3, dt: number): Vector3
	local before = lastEye
	lastEye = eye
	if before == nil or dt <= 0 or (eye - before).Magnitude > DetailConfig.JumpStuds then
		speed = Vector3.zero
		return eye
	end
	speed = speed:Lerp((eye - before) / dt, 1 - math.exp(-dt * 12))
	return eye + speed * DetailRules.Lead(speed.Magnitude)
end

local function moved(from: Vector3?, to: Vector3): boolean
	return from == nil or DetailRules.Moved(to.X - from.X, to.Y - from.Y, to.Z - from.Z)
end

local function nearer(a: Cell, b: Cell): boolean
	return a.Away < b.Away
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	local root = island
	if not camera or not root then
		return
	end
	local thin = DetailRules.ThinsGrass(levelNow(), touch)
	if thin ~= thinned or levelNow() ~= level then
		thinned, level = thin, levelNow()
		watch(root) -- each part is told anew whether it is one of the spare ones, and whether it casts a shadow
	end
	local eye = camera.CFrame.Position
	local ahead = foresee(eye, dt)
	local factor = factorNow()
	local deedController: any = controllers.DeedController
	local deed: string? = if deedController then deedController.Current() else nil

	-- A new round over all squares when the camera has moved, or something else changed. Never before the round
	-- before is through: a golem that runs would otherwise keep the last squares waiting for ever.
	if
		#queue == 0
		and (
			factor ~= lookedFactor
			or deed ~= lookedDeed
			or lookedFrom == nil
			or (factor > 0 and (moved(lookedFrom, eye) or moved(lookedAhead, ahead)))
		)
	then
		lookedFrom, lookedAhead, lookedFactor, lookedDeed = eye, ahead, factor, deed
		queued = 0
		for _, cell in cells do
			local dx, dz = cell.X - ahead.X, cell.Z - ahead.Z
			cell.Away = dx * dx + dz * dz
			table.insert(queue, cell)
		end
		table.sort(queue, nearer) -- what is near is seen first
	end

	local haste = if speed.Magnitude > DetailConfig.FastStuds then 2 else 1
	local parts, squares = DetailConfig.PartsPerFrame * haste, DetailConfig.CellsPerFrame * haste
	while parts > 0 and #fresh > 0 do
		local cell = table.remove(fresh) :: Cell
		if cell.Fresh then
			parts -= look(cell, eye, ahead, factor, deed)
		end
	end
	while parts > 0 and squares > 0 and queued < #queue do
		queued += 1
		squares -= 1
		parts -= look(queue[queued], eye, ahead, factor, deed)
	end
	if queued >= #queue and #queue > 0 then
		table.clear(queue)
		queued = 0
	end
end

---------------------------------------------------------------------------------------------------------------------

-- For the console and for tests in Studio: parts this controller looks after that are drawn, and that are left out.
function DetailController.Counts(): (number, number)
	return shown, left
end

function DetailController:Init(all: { [string]: any })
	controllers = all
	touch = UserInputService.TouchEnabled
	level = levelNow()
	thinned = DetailRules.ThinsGrass(level, touch)
	for id in RegionConfig.Regions do
		folders[id] = true
	end
	for _, name in DetailConfig.Folders do
		folders[name] = true
	end
	-- What ClearView puts back when nothing is in the way any more
	ClearView.Rest = function(part: BasePart): number
		local place = places[part]
		return if place and place.Cell.Hidden[place.Slot] then 1 else 0
	end
end

function DetailController:Start()
	local function find()
		local root = workspace:FindFirstChild("Island")
		if root ~= island then
			if root then
				watch(root)
			else
				unwatch()
			end
		end
	end
	find()
	workspace.ChildAdded:Connect(function(child: Instance)
		if child.Name == "Island" then
			find()
		end
	end)
	workspace.ChildRemoved:Connect(function(child: Instance)
		if child == island then
			unwatch()
		end
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		local ok, problem = pcall(step, dt)
		if not ok and not warned then
			warned = true
			warn(`[Detail] {problem}`)
		end
	end)
end

return DetailController
