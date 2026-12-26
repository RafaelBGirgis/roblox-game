--!strict
-- The small things that fly about in the mine: pooled parts with a step of their own, stones, dust, streaks and numbers.
-- DeepFx and DeepRunes say when and where. Decides nothing.
local GuiService = game:GetService("GuiService")

local Client = script.Parent.Parent
local PartPool = require(Client:WaitForChild("Battle").PartPool)
local Theme = require(Client:WaitForChild("Ui").Theme)

export type Thing = {
	Parts: { BasePart },
	Age: number,
	Mark: number?,
	Step: (thing: Thing, age: number, dt: number) -> boolean,
}
type Popup = { Part: Part, Gui: BillboardGui, Label: TextLabel, Until: number, From: Vector3, Size: number }

local DeepBits = {}

local MOST = 260 -- parts at once
local GRAVITY = 90
local POPUPS, POPUP_SECONDS = 12, 0.8
local UP = Vector3.yAxis

local things: { Thing } = {}
local popups: { Popup } = {}
local random = Random.new()
DeepBits.Random = random

local function few(count: number): number
	return if GuiService.ReducedMotionEnabled then math.ceil(count * 0.4) else count
end

local function add(parts: { BasePart }, step: (Thing, number, number) -> boolean, mark: number?): Thing
	local thing: Thing = { Parts = parts, Age = 0, Mark = mark, Step = step }
	table.insert(things, thing)
	return thing
end

local function take(list: { BasePart }, shape: PartPool.Shape, size: Vector3, color: Color3, clear: number): BasePart?
	local part = PartPool.Take(shape, size, color, clear, MOST)
	if part then
		table.insert(list, part)
	end
	return part
end

-- Bits ---------------------------------------------------------------------------------------------------------------

-- Stones that jump out and fall down.
local function burst(at: Vector3, color: Color3, count: number, size: number, speed: number)
	for _ = 1, few(count) do
		local parts: { BasePart } = {}
		local part = take(parts, "Block", Vector3.one * size * random:NextNumber(0.5, 1.2), color, 0)
		if part == nil then
			return
		end
		local way = random:NextUnitVector()
		local velocity = Vector3.new(way.X, math.abs(way.Y) + 0.5, way.Z) * speed * random:NextNumber(0.6, 1.2)
		local turn = random:NextUnitVector() * 9
		local seconds = random:NextNumber(0.45, 0.75)
		add(parts, function(_, age)
			local place = at + velocity * age - UP * (GRAVITY * age * age / 2)
			PartPool.Move(part, CFrame.new(place) * CFrame.Angles(turn.X * age, turn.Y * age, turn.Z * age))
			return age < seconds
		end)
	end
end

local function puff(at: Vector3, radius: number, color: Color3)
	for index = 1, few(7) do
		local parts: { BasePart } = {}
		local part = take(parts, "Ball", Vector3.one, color, 0.35)
		if part == nil then
			return
		end
		local angle = index / 7 * math.pi * 2 + random:NextNumber(0, 0.6)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
		local size = random:NextNumber(0.16, 0.3) * radius + 1.5
		add(parts, function(_, age)
			local share = age / 0.55
			part.Size = Vector3.one * size * (0.6 + share)
			part.Transparency = 0.35 + 0.65 * share
			PartPool.Move(part, CFrame.new(at + out * (0.5 + 0.6 * share) + UP * (2 + 5 * share)))
			return share < 1
		end)
	end
end

-- Bright splinters that shoot out along `way` and are gone at once.
local function streaks(at: Vector3, way: Vector3, color: Color3, count: number, far: number)
	for _ = 1, few(count) do
		local parts: { BasePart } = {}
		local part = take(parts, "Block", Vector3.new(0.5, 0.5, 4), color, 0)
		if part == nil then
			return
		end
		part.Material = Enum.Material.Neon
		local out = (way * 1.3 + random:NextUnitVector() + UP * 0.25).Unit
		local long, reach = random:NextNumber(3, 6), far * random:NextNumber(0.6, 1.1)
		add(parts, function(_, age)
			local share = math.min(1, age / 0.2)
			part.Size = Vector3.new(0.6, 0.6, 1) * (1 - share * 0.8) + Vector3.new(0, 0, long * (1 - share))
			local place = at + out * reach * (1 - (1 - share) ^ 3)
			PartPool.Move(part, CFrame.lookAt(place, place + out))
			return share < 1
		end)
	end
end

-- A ball of light that is there and gone
local function flash(at: Vector3, color: Color3, radius: number)
	local parts: { BasePart } = {}
	local part = take(parts, "Ball", Vector3.one, color:Lerp(Color3.new(1, 1, 1), 0.6), 0.1)
	if part then
		part.Material = Enum.Material.Neon
		add(parts, function(_, age)
			local share = math.min(1, age / 0.13)
			part.Size = Vector3.one * radius * 2 * (0.45 + 0.55 * share)
			part.Transparency = 0.1 + 0.9 * share
			PartPool.Move(part, CFrame.new(at))
			return share < 1
		end)
	end
end

-- A band of light that runs out over the ground: `count` pieces, so that its middle stays free.
local function ring(at: Vector3, color: Color3, from: number, to: number, seconds: number, high: number, count: number)
	local parts: { BasePart } = {}
	count = few(count)
	for _ = 1, count do
		local part = take(parts, "Block", Vector3.one, color, 0.1)
		if part then
			part.Material = Enum.Material.Neon
		end
	end
	add(parts, function(_, age)
		local share = math.min(1, age / seconds)
		local far = from + (to - from) * (1 - (1 - share) ^ 2.2)
		for index, part in parts do
			local angle = index / count * math.pi * 2
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			part.Size = Vector3.new(
				far * math.pi * 2 / count * 1.02,
				math.max(0.2, high * (1 - share)),
				1.4 + 1.6 * (1 - share)
			)
			part.Transparency = 0.1 + 0.9 * share * share
			local spot = at + out * far + UP * (high * (1 - share) / 2 + 0.3)
			PartPool.Move(part, CFrame.lookAt(spot, spot + out))
		end
		return share < 1
	end)
end

-- Numbers ------------------------------------------------------------------------------------------------------------

local function popup(at: Vector3, text: string, color: Color3, size: number)
	local now = os.clock()
	local free: Popup? = nil
	for _, item in popups do
		if free == nil or item.Until < free.Until then
			free = item
		end
	end
	if #popups < POPUPS and (free == nil or free.Until > now) then
		local part = Instance.new("Part")
		part.Name = "DeepNumber"
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.Transparency = 1
		part.Size = Vector3.one
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(120, 44)
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		gui.Parent = part
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.FontFace = Theme.Heading
		label.Parent = gui
		local edge = Instance.new("UIStroke")
		edge.Color = Theme.Shade
		edge.Thickness = 2.5
		edge.Parent = label
		part.Parent = workspace
		free = { Part = part, Gui = gui, Label = label, Until = 0, From = at, Size = size }
		table.insert(popups, free :: Popup)
	end
	if free then
		free.From = at + Vector3.new(random:NextNumber(-2, 2), 0, random:NextNumber(-2, 2))
		free.Until = now + POPUP_SECONDS
		free.Label.Text = text
		free.Label.TextColor3 = color
		free.Label.TextSize = size
		free.Size = size
		free.Gui.Enabled = true
		free.Part.Position = free.From
	end
end

local function stepPopups()
	local now = os.clock()
	for _, item in popups do
		if item.Gui.Enabled then
			local left = (item.Until - now) / POPUP_SECONDS
			if left <= 0 then
				item.Gui.Enabled = false
			else
				item.Part.Position = item.From + UP * (1 - left * left) * 7
				item.Label.TextTransparency = math.clamp(1 - left * 3, 0, 1)
				-- It jumps out big and settles
				item.Label.TextSize = item.Size * (1 + 0.7 * math.clamp((left - 0.82) / 0.18, 0, 1))
			end
		end
	end
end

local function cancel(mark: number?)
	for index = #things, 1, -1 do
		if mark and things[index].Mark == mark then
			for _, part in things[index].Parts do
				PartPool.Give(part)
			end
			table.remove(things, index)
		end
	end
end

function DeepBits.Clear()
	for _, thing in things do
		for _, part in thing.Parts do
			PartPool.Give(part)
		end
	end
	table.clear(things)
	for _, item in popups do
		item.Gui.Enabled = false
	end
end

function DeepBits.Step(dt: number)
	-- Backwards, because things leave the list, and what they add at the end must wait for the next frame
	for index = #things, 1, -1 do
		local thing = things[index]
		thing.Age += dt
		if not thing.Step(thing, thing.Age, dt) then
			for _, part in thing.Parts do
				PartPool.Give(part)
			end
			local at = table.find(things, thing)
			if at then
				table.remove(things, at)
			end
		end
	end
	PartPool.Flush()
	stepPopups()
end

DeepBits.Few, DeepBits.Add, DeepBits.Take = few, add, take
DeepBits.Burst, DeepBits.Puff, DeepBits.Popup = burst, puff, popup
DeepBits.Streaks, DeepBits.Flash, DeepBits.Ring, DeepBits.Cancel = streaks, flash, ring, cancel

return DeepBits
