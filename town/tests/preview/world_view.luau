-- A piece of the overworld as a scene for world_view.mjs, without Roblox Studio.
--     cd town && lune run tests/preview/world_view.luau /tmp/rest.json X Z RADIUS [Region ...]
-- X, Z, RADIUS: what part of the world. With regions named, only those are built (quicker); places are always there.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Roblox = require("@lune/roblox")
local Loader = require("../roblox_loader")
local Stage = require("../world_stage")
local Land = Loader.Require("src/shared/World/Land.luau")

local path = process.args[1]
local X, Z, RADIUS = tonumber(process.args[2]), tonumber(process.args[3]), tonumber(process.args[4])
local only
for index = 5, #process.args do
	only = only or {}
	only[process.args[index]] = true
end
local world = Stage.Build(only)

-- The little kingdoms
if world.Root:FindFirstChild("Realms") == nil then
	local realms = Roblox.Instance.new("Folder")
	realms.Name = "Realms"
	realms.Parent = world.Root
	Loader.Require("src/server/World/Realms.luau").Build(realms)
end

-- The hamlets, all grown up; HAMLETS=0..3 shows another stage
do
	local HamletKit = Loader.Require("src/client/HamletKit.luau")
	local stage = tonumber(process.env.HAMLETS) or 3
	for region in Loader.Require("src/shared/Config/HamletConfig.luau").Hamlets do
		if only == nil or only[region] then
			local folder = Roblox.Instance.new("Folder")
			folder.Name = `Hamlet{region}`
			folder.Parent = world.Root
			local hamlet = Loader.Require(`src/client/Hamlets/{region}.luau`)
			hamlet.Build(stage, folder, HamletKit.Base(region), HamletKit.DiceFor(region, stage))
		end
	end
end

-- The name of the thing directly under the root that a part belongs to
local function group(item)
	while item.Parent and item.Parent ~= world.Root do
		item = item.Parent
	end
	return item.Name
end

local parts, total = {}, 0
for _, part in world.Root:GetDescendants() do
	if part:IsA("BasePart") then
		total += 1
		local at = part.CFrame.Position
		if
			(part.Transparency < 1 or part:GetAttribute("Model"))
			and math.max(math.abs(at.X - X), math.abs(at.Z - Z)) < RADIUS + part.Size.Magnitude / 2
		then
			local color = if part:GetAttribute("Model")
				then part:GetAttribute("Tint") or Roblox.Color3.new(1, 1, 1)
				else part.Color
			local frame = { part.CFrame:GetComponents() }
			for index, value in frame do
				frame[index] = math.floor(value * 1000 + 0.5) / 1000
			end
			table.insert(parts, {
				s = if part.ClassName == "WedgePart" then "Wedge" else part.Shape.Name,
				z = { part.Size.X, part.Size.Y, part.Size.Z },
				f = frame,
				c = { color.R, color.G, color.B },
				t = if part:GetAttribute("Model") then 0 else part.Transparency,
				m = part:GetAttribute("Model"),
				n = part.Material.Name == "Neon",
				g = group(part), -- for picture.py --without
			})
		end
	end
end

local COLORS = {}
for cover, look in Loader.Require("src/server/World/Ground.luau").Looks do
	COLORS[cover] =
		{ math.round(look.Color.R * 255), math.round(look.Color.G * 255), math.round(look.Color.B * 255) }
end
local step = math.max(4, math.ceil(RADIUS * 2 / 320 / 4) * 4)
local side = math.floor(RADIUS * 2 / step) + 1
local heights, colors = {}, {}
for k = 0, side - 1 do
	for i = 0, side - 1 do
		local x, z = X - RADIUS + i * step, Z - RADIUS + k * step
		local height = Land.HeightAt(x, z)
		table.insert(heights, math.floor(height * 100) / 100)
		local _, cover = Land.GroundAt(x, z, height, Land.SlopeAt(x, z))
		for _, value in COLORS[cover] do
			table.insert(colors, value)
		end
	end
end
fs.writeFile(
	path,
	serde.encode("json", {
		parts = parts,
		x = X - RADIUS,
		z = Z - RADIUS,
		step = step,
		side = side,
		heights = heights,
		colors = colors,
	})
)
print(`{#parts} parts of {total} within {RADIUS} studs`)
for _, folder in world.Root:GetChildren() do
	local count = 0
	for _, item in folder:GetDescendants() do
		count += if item:IsA("BasePart") then 1 else 0
	end
	print(`  {folder.Name}: {count}`)
end
