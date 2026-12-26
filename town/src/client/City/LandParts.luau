--!strict
-- Turns the picture of a grid's land into parts bit by bit, so that no frame has to do it all. It works on the things
-- that Town/Kit builds and does what Kit.Redraw does: shapes with the same key keep their part, a part that is no longer needed
-- becomes one that is missing. The first shape is the root; it never changes, and there are no joints.
--
--     local change = LandParts.Plan(handle, sketch)       what has to be done; nothing has happened yet
--     LandParts.Apply(handle, change, 80, 200)            does up to 80 steps and makes at most 200 parts; true when done
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LandStyle = require(ReplicatedStorage:WaitForChild("Shared").Config.LandStyle)

local Kit = require(script.Parent.Parent.Town.Kit)

-- Item and Spec: change it. Only Item: take it away. Only Spec: make it.
type Step = { Item: Kit.Item?, Spec: Kit.Spec? }
export type Change = { Steps: { Step }, Next: number }

local LandParts = {}

local function scaled(at: CFrame, scale: number): CFrame
	return at.Rotation + at.Position * scale
end

local function paint(part: BasePart, spec: Kit.Spec)
	local size = spec.Size
	local clear = spec.Transparency or 0
	part.Name = spec.Tag or spec.Shape
	part.Color = spec.Color
	part.Material = if spec.Tag == "Lit" then Enum.Material.Neon else spec.Material or Enum.Material.SmoothPlastic
	part.Transparency = clear
	part.CastShadow = clear == 0 and spec.Tag ~= "Lit" and size.X * size.Y * size.Z > LandStyle.ShadowFrom
end

local SHAPES: { [string]: Enum.PartType } =
	{ Block = Enum.PartType.Block, Cylinder = Enum.PartType.Cylinder, Ball = Enum.PartType.Ball }

local function make(handle: Kit.Handle, spec: Kit.Spec): Kit.Item
	local part: BasePart
	local shaped = Kit.Mesh(spec.Shape)
	if shaped then
		part = shaped
	elseif spec.Shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local plain = Instance.new("Part")
		local shape = SHAPES[spec.Shape]
		if shape == nil then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = plain
		elseif spec.Shape ~= "Block" then
			plain.Shape = shape
		end
		part = plain
	end
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.RootPriority = -127 -- never become the root of the body it rides on
	paint(part, spec)
	local root, scale = handle.Root, handle.Scale
	part.Size = spec.Size * scale
	local item: Kit.Item = { Spec = spec, Part = part }
	-- In place before the weld takes hold, or it would drag the body along
	local place = scaled(root.Spec.At:Inverse() * spec.At, scale)
	part.CFrame = root.Part.CFrame * place
	if handle.BodyPart then
		local weld = Instance.new("Weld")
		weld.C0 = place
		weld.Part0 = root.Part
		weld.Part1 = part
		weld.Parent = part
		item.Weld = weld
	else
		part.Anchored = true
	end
	part.Parent = handle.Model
	return item
end

local function alter(handle: Kit.Handle, item: Kit.Item, spec: Kit.Spec)
	local before, part, weld = item.Spec, item.Part, item.Weld
	local scale = handle.Scale
	item.Spec = spec
	if before.Size ~= spec.Size then
		part.Size = spec.Size * scale
	end
	if before.At ~= spec.At then
		local place = scaled(handle.Root.Spec.At:Inverse() * spec.At, scale)
		if weld then
			weld.C0 = place
		else
			part.CFrame = handle.Root.Part.CFrame * place
		end
	end
	paint(part, spec)
end

local function same(a: Kit.Spec, b: Kit.Spec): boolean
	return a == b
		or a.Size == b.Size
			and a.At == b.At
			and a.Color == b.Color
			and a.Tag == b.Tag
			and a.Transparency == b.Transparency
end

function LandParts.Plan(handle: Kit.Handle, sketch: Kit.Sketch): Change
	local root = handle.Root
	local old: { [string]: Kit.Item } = {}
	local spare: { [string]: { Kit.Item } } = {}
	local function free(item: Kit.Item)
		local list = spare[item.Spec.Shape] or {}
		spare[item.Spec.Shape] = list
		table.insert(list, item)
	end
	for _, item in handle.Items do
		local key = item.Spec.Key or ""
		if old[key] and item ~= root then
			free(item) -- the last change was given up halfway: this one was to become something else
		else
			if old[key] then
				free(old[key])
			end
			old[key] = item
		end
	end
	local items: { Kit.Item } = { root }
	local new: { Kit.Spec } = {}
	local changed: { Step } = {}
	for _, spec in sketch.Specs do
		local key = spec.Key or ""
		local item = old[key]
		if item == nil or item.Spec.Shape ~= spec.Shape then
			table.insert(new, spec)
			continue
		end
		old[key] = nil
		if item ~= root then
			if not same(item.Spec, spec) then
				table.insert(changed, { Item = item, Spec = spec })
			end
			table.insert(items, item)
		end
	end
	old[root.Spec.Key or ""] = nil
	for _, item in old do
		free(item)
	end
	local made: { Step } = {}
	for _, spec in new do
		local list = spare[spec.Shape]
		local item = if list then table.remove(list) else nil
		if item then
			table.insert(items, item)
			table.insert(changed, { Item = item, Spec = spec })
		else
			table.insert(made, { Spec = spec })
		end
	end
	-- First what goes, so that there is room. It lies at the end of the list of parts.
	local steps: { Step } = {}
	for _, list in spare do
		for _, item in list do
			table.insert(steps, { Item = item })
		end
	end
	for index = #steps, 1, -1 do
		table.insert(items, steps[index].Item :: Kit.Item)
	end
	table.move(changed, 1, #changed, #steps + 1, steps)
	table.move(made, 1, #made, #steps + 1, steps)
	handle.Items = items
	return { Steps = steps, Next = 1 }
end

-- How many parts it will have in the end
function LandParts.Due(handle: Kit.Handle, change: Change?): number
	local count = #handle.Items
	if change then
		for index = change.Next, #change.Steps do
			local step = change.Steps[index]
			if step.Spec == nil then
				count -= 1
			elseif step.Item == nil then
				count += 1
			end
		end
	end
	return count
end

-- Does up to `most` steps and makes no more than `room` parts. True when all is done, and how many steps it took.
function LandParts.Apply(handle: Kit.Handle, change: Change, most: number, room: number): (boolean, number)
	local taken = 0
	while taken < most do
		local step = change.Steps[change.Next]
		if step == nil then
			break
		end
		local item, spec = step.Item, step.Spec
		if item == nil then
			if room <= 0 then
				break
			end
			room -= 1
			table.insert(handle.Items, make(handle, spec :: Kit.Spec))
		elseif spec == nil then
			table.remove(handle.Items) -- they lie at the end, the last one first
			item.Part:Destroy()
		else
			alter(handle, item, spec)
		end
		change.Next += 1
		taken += 1
	end
	return change.Steps[change.Next] == nil, taken
end

return table.freeze(LandParts)
