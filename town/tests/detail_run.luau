-- How much scenery DetailController leaves in the picture: builds the overworld, and counts at eleven places, for each quality,
-- the parts within streaming distance (plus those always loaded) that stay drawn from a camera 60 studs up, by the same rules
-- (Shared/DetailRules). The worst case: parts that were drawn before. Run from the town folder: lune run tests/detail_run.luau
local process = require("@lune/process")
local Loader = require("./roblox_loader")
local Stage = require("./world_stage")

local STREAM = 1024
local EYE = 60
local LIMITS = { Low = 1600, High = 3000 }
local PLACES = {
	{ Name = "Waking Meadow", X = 0, Z = 0 },
	{ Name = "Elderwood", X = 1500, Z = 1600 },
	{ Name = "Giants' Rest", X = 250, Z = 1300 },
}
-- Triangles of the models in the picture at most, in the worst direction; a phone's picture is about this wide
local TRIANGLES = { Low = 500_000 }
-- And of those that cast a shadow near by, each drawn once for every one of the sun's four pictures
local SHADOWS = { Medium = 320_000, Low = 60_000 }
local SHADOW_STUDS, PICTURES = 600, 4
local WIDE = math.rad(100)
local HEADINGS = 16

local Rules = Loader.Require("src/shared/DetailRules.luau")
local Config = Loader.Require("src/shared/Config/DetailConfig.luau")
local DiscoveryConfig = Loader.Require("src/shared/Config/DiscoveryConfig.luau")
local RegionConfig = Loader.Require("src/shared/Config/RegionConfig.luau")
local Land = Loader.Require("src/shared/World/Land.luau")

local HamletRules = Loader.Require("src/shared/HamletRules.luau")
local HamletConfig = Loader.Require("src/shared/Config/HamletConfig.luau")

for _, hamlet in HamletConfig.Hamlets do
	table.insert(PLACES, { Name = hamlet.Name, X = hamlet.X, Z = hamlet.Z })
end

local data = {}
local function trianglesOf(model): number
	if model == nil then
		return 12
	end
	local set, name = string.match(model, "^(%w+)/([%w_]+)$")
	data[set] = data[set] or Loader.Require(`src/shared/Config/ModelData/{set}.luau`)
	return data[set][name].Tris
end

local world = Stage.Build()
local root = world.Root

local folders = {}
for id in RegionConfig.Regions do
	folders[id] = true
end
for _, name in Config.Folders do
	folders[name] = true
end

local function persistent(instance): boolean
	local ok, mode = pcall(function()
		return instance.ModelStreamingMode
	end)
	return ok and tostring(mode) == "Enum.ModelStreamingMode.Persistent"
end

-- As DetailController's verdictOf: { Fine = may be left out, Always = always loaded }
local function verdict(parent)
	local path = {}
	local at = parent
	while at ~= nil and at ~= root do
		table.insert(path, 1, at)
		at = at.Parent
	end
	local top = path[1]
	local found = { Fine = top ~= nil and folders[top.Name] == true and top.ClassName == "Folder", Always = false }
	for index, instance in path do
		if instance.ClassName == "Model" and persistent(instance) then
			found.Fine, found.Always = false, true
		end
		if index == 2 and top.Name == "Discoveries" then
			local discovery = DiscoveryConfig[instance.Name]
			if discovery and discovery.Waystone then
				found.Fine = false
			end
		end
	end
	return found
end

local parts = {}
local known = {}
local kept = { Always = 0, Solid = 0, Other = 0 }
for _, instance in root:GetDescendants() do
	if not instance:IsA("BasePart") then
		continue
	end
	local parent = instance.Parent
	local found = known[parent]
	if found == nil then
		found = verdict(parent)
		known[parent] = found
	end
	local size, at = instance.Size, instance.CFrame.Position
	local longest = Rules.Longest(size.X, size.Y, size.Z)
	local fine = found.Fine
	if found.Always then
		kept.Always += 1
	elseif not fine then
		kept.Other += 1
	elseif Rules.Keeps(longest, instance.CanCollide) then
		fine = false
		kept.Solid += 1
	end
	table.insert(parts, {
		At = at,
		Longest = longest,
		Fine = fine,
		Always = found.Always,
		Triangles = trianglesOf(instance:GetAttribute("Model")),
		Casts = instance.CastShadow,
		Shades = found.Fine, -- DetailController may take its shadow away
		Spare = Rules.IsSpare(instance:GetAttribute("Model"), at.X, at.Z),
	})
end
print(
	`detail: {#parts} parts of scenery; never left out: {kept.Always} always loaded, {kept.Solid} solid and wide, {kept.Other} others (waystones, Old Moss, the door)`
)

local failures = {}

-- Nothing that grows hides a hamlet: no plant of the server reaches onto its ground, and the terrain there has no blades
local PLANTS = { "Grass", "Tuft", "Flowers", "Daisy", "Poppy", "Lavender", "Carpet", "Fern" }
for _, instance in root:GetDescendants() do
	local model = if instance:IsA("BasePart") then instance:GetAttribute("Model") else nil
	if model == nil then
		continue
	end
	local at, reach = instance.CFrame.Position, math.min(instance.Size.X, instance.Size.Z) / 2
	for _, plant in PLANTS do
		if string.find(model, plant, 1, true) and HamletRules.OnGround(at.X, at.Z, reach) then
			table.insert(failures, `{model} on a hamlet's ground at {at}`)
			break
		end
	end
end
for id, hamlet in HamletConfig.Hamlets do
	for dx = -HamletConfig.Room, HamletConfig.Room, 6 do
		for dz = -HamletConfig.Room, HamletConfig.Room, 6 do
			local x, z = hamlet.X + dx, hamlet.Z + dz
			if HamletRules.OnGround(x, z) then
				local _, cover = Land.GroundAt(x, z, Land.HeightAt(x, z), Land.SlopeAt(x, z))
				if cover == "Grass" then
					table.insert(failures, `{id}: the terrain grows blades at {x}, {z}`)
				end
			end
		end
	end
end

for _, place in PLACES do
	local eye = { X = place.X, Y = Land.HeightAt(place.X, place.Z) + EYE, Z = place.Z }
	local loaded = {}
	for _, part in parts do
		local dx, dy, dz = part.At.X - eye.X, part.At.Y - eye.Y, part.At.Z - eye.Z
		local flat = math.sqrt(dx * dx + dz * dz)
		if part.Always or flat <= STREAM then
			table.insert(loaded, { Part = part, Distance = math.sqrt(dx * dx + dy * dy + dz * dz) })
		end
	end
	local line = `{place.Name} ({place.X}, {place.Z}): {#loaded} loaded;`
	for _, quality in { "High", "Medium", "Low" } do
		local factor = Rules.Factor(quality, false)
		local drawn, arriving = 0, 0
		local ahead = table.create(HEADINGS, 0)
		local shadows = 0
		for _, entry in loaded do
			local part = entry.Part
			if part.Fine and part.Spare and Rules.ThinsGrass(quality, false) then
				continue
			end
			if not part.Fine or not Rules.Hides(false, entry.Distance, part.Longest, factor) then
				drawn += 1
				if
					part.Casts
					and entry.Distance < SHADOW_STUDS
					and (not part.Shades or Rules.Casts(quality, part.Longest))
				then
					shadows += part.Triangles * PICTURES
				end
				local heading = math.atan2(part.At.Z - eye.Z, part.At.X - eye.X)
				for index = 1, HEADINGS do
					local off = (heading - index / HEADINGS * 2 * math.pi + math.pi) % (2 * math.pi) - math.pi
					if math.abs(off) <= WIDE / 2 or entry.Distance < 60 then
						ahead[index] += part.Triangles
					end
				end
			end
			if not part.Fine or not Rules.Hides(true, entry.Distance, part.Longest, factor) then
				arriving += 1
			end
		end
		local triangles = math.max(table.unpack(ahead))
		line ..= ` {quality} {drawn} (coming nearer {arriving}), {math.round(triangles / 1000)}k triangles in view and {math.round(
			shadows / 1000
		)}k for shadows;`
		if SHADOWS[quality] and shadows > SHADOWS[quality] then
			table.insert(
				failures,
				`{place.Name}: {quality} has {shadows} triangles for shadows, at most {SHADOWS[quality]}`
			)
		end
		if TRIANGLES[quality] and triangles > TRIANGLES[quality] then
			table.insert(failures, `{place.Name}: {quality} shows {triangles} triangles, at most {TRIANGLES[quality]}`)
		end
		local limit = LIMITS[quality]
		if limit and drawn > limit then
			table.insert(failures, `{place.Name}: {quality} draws {drawn} parts, at most {limit}`)
		end
	end
	print(line)
end

for _, text in failures do
	print(`FAIL  {text}`)
end
print(`detail: {#PLACES} places, {#failures} failures`)
process.exit(if #failures > 0 then 1 else 0)
