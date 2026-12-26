--!strict
-- Runes glow on the chest of a golem that has them: a few small neon stones, read from the body's attribute "Runes"
-- (ids of RuneConfig, comma separated). Drawn on every machine by itself; the server only sets the attribute.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RuneConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.RuneConfig)

local RuneMarks = {}

local FOLDER = "RuneMarks"
-- On the torso at scale 1: x across, y up, in front of the chest. One place for each rune, by its Order.
local PLACES =
	{ Vector3.new(-0.62, 0.5, 0), Vector3.new(0.62, 0.5, 0), Vector3.new(-0.62, 0.12, 0), Vector3.new(0.62, 0.12, 0) }
local FRONT = 0.74 -- in front of the torso's middle, outside the stone
-- Each mark is a few strokes: offset and size on the chest, at scale 1
local STROKES = {
	{ Vector3.new(0, 0, 0), Vector3.new(0.07, 0.3, 0.05) },
	{ Vector3.new(0.07, 0.08, 0), Vector3.new(0.16, 0.06, 0.05) },
	{ Vector3.new(-0.07, -0.08, 0), Vector3.new(0.16, 0.06, 0.05) },
}

local holder: Folder? = nil
local drawn: { [Model]: Folder } = {}

local function clear(host: Model)
	local old = drawn[host]
	drawn[host] = nil
	if old then
		old:Destroy()
	end
end

local function draw(host: Model)
	clear(host)
	local torso = host:FindFirstChild("UpperTorso")
	local text = host:GetAttribute("Runes")
	local parent = holder
	if not (torso and torso:IsA("BasePart")) or type(text) ~= "string" or text == "" or parent == nil then
		return
	end
	local scale = host:GetAttribute("BodyScale")
	local size: number = if type(scale) == "number" then scale else 1
	local folder = Instance.new("Folder")
	folder.Name = host.Name
	for _, id in string.split(text, ",") do
		local rune = RuneConfig[id]
		local place = if rune then PLACES[rune.Order] else nil
		if rune == nil or place == nil then
			continue
		end
		for index, stroke in STROKES do
			local part = Instance.new("Part")
			part.Name = `{id}{index}`
			part.Material = Enum.Material.Neon
			part.Color = rune.Color
			part.Size = stroke[2] * size
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part.Massless = true
			part.CastShadow = false
			local offset = CFrame.new((place + stroke[1]) * size + Vector3.new(0, 0, -FRONT * size))
			part.CFrame = torso.CFrame * offset
			local weld = Instance.new("Weld")
			weld.Part0 = torso
			weld.Part1 = part
			weld.C0 = offset
			weld.Parent = part
			part.Parent = folder
		end
	end
	folder.Parent = parent
	drawn[host] = folder
end

local function watch(host: Instance)
	if not host:IsA("Model") then
		return
	end
	host:GetAttributeChangedSignal("Runes"):Connect(function()
		draw(host)
	end)
	host:GetAttributeChangedSignal("BodyScale"):Connect(function()
		draw(host)
	end)
	draw(host)
end

-- Once, from DeedController.
function RuneMarks.Start()
	if holder then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Parent = workspace
	holder = folder
	CollectionService:GetInstanceAddedSignal("TownHost"):Connect(watch)
	CollectionService:GetInstanceRemovedSignal("TownHost"):Connect(function(host: Instance)
		if host:IsA("Model") then
			clear(host)
		end
	end)
	for _, host in CollectionService:GetTagged("TownHost") do
		watch(host)
	end
end

return RuneMarks
