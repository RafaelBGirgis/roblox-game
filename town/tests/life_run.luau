-- Smoke test of the small life: loads every src/client/Life/<Region>, checks the shape of its kinds and sounds,
-- builds each kind once (a Model of at most LifeConfig.MaxParts parts) and calls Move 200 times: no error, a CFrame
-- without NaN each time, and never far from home. Run from the town folder: lune run tests/life_run.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Loader = require("./roblox_loader")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local MOVES = 200
local FAR = 400 -- studs from home: beyond it the framework would drop the creature while it is in sight

local environment = Loader.Environment
environment.workspace = environment.workspace or {
	GetAttribute = function()
		return nil
	end,
}

local LifeConfig = Loader.Require("src/shared/Config/LifeConfig.luau")
local SoundConfig = Loader.Require("src/shared/Config/SoundConfig.luau")
local RegionConfig = Loader.Require("src/shared/Config/RegionConfig.luau")

local failures, kinds, regions = {}, 0, 0
local function fail(text: string)
	table.insert(failures, text)
end

-- How far it is seen: further for a big golem and a camera far away, up to a limit; never more of it alive.
do
	local Rules = Loader.Require("src/shared/LifeRules.luau")
	local reach, away = LifeConfig.SpawnDistance, LifeConfig.DropDistance
	for what, holds in
		{
			["a small golem, the camera close"] = Rules.Stretch(1, 0) == 1,
			["a bigger golem"] = Rules.Stretch(10, 50) > Rules.Stretch(5, 50),
			["a camera further away"] = Rules.Stretch(5, 200) > Rules.Stretch(5, 50),
			["the limit"] = Rules.Stretch(1000, 1e6) == LifeConfig.StretchMost,
			["no number"] = Rules.Stretch(0 / 0, 10) == 1,
			["near stays"] = Rules.Keeps(reach, reach, away, false),
			["in view stays longer"] = Rules.Keeps(away - 1, reach, away, true)
				and not Rules.Keeps(away - 1, reach, away, false),
			["beyond both goes"] = not Rules.Keeps(away + 1, reach, away, true),
			["at most 40 alive"] = LifeConfig.Creatures <= 40,
		}
	do
		if not holds then
			fail(`LifeRules: {what}`)
		end
	end
end

-- The extra sounds use only the recordings SoundConfig has.
local known = {}
for _, def in SoundConfig do
	for _, layer in def.Layers do
		known[layer.Id] = true
	end
end
for key, def in LifeConfig.Sounds do
	if SoundConfig[key] then
		fail(`LifeConfig.Sounds.{key} is a key of SoundConfig too`)
	end
	for _, layer in def.Layers do
		if not known[layer.Id] then
			fail(`LifeConfig.Sounds.{key}: audio id {layer.Id} is not in SoundConfig`)
		end
	end
	if def.Looped and #def.Layers ~= 1 then
		fail(`LifeConfig.Sounds.{key}: a loop has one layer`)
	end
end

local function fine(at: any): boolean
	if typeof(at) ~= "CFrame" then
		return false
	end
	for _, value in { at:GetComponents() } do
		if value ~= value or math.abs(value) == math.huge then
			return false
		end
	end
	return true
end

local function checkKind(region: string, kind: any, index: number)
	local name = `{region}.{if type(kind) == "table" and type(kind.Name) == "string" then kind.Name else index}`
	if
		type(kind) ~= "table"
		or type(kind.Name) ~= "string"
		or type(kind.Most) ~= "number"
		or type(kind.Apart) ~= "number"
		or not (kind.Where == "Ground" or kind.Where == "Water" or kind.Where == "Air")
		or (kind.Night ~= nil and type(kind.Night) ~= "boolean")
		or type(kind.Build) ~= "function"
		or type(kind.Move) ~= "function"
	then
		return fail(`{name}: not a Kind (Name, Most, Apart, Where, Night, Build, Move)`)
	end
	kinds += 1
	if kind.Most < 1 or kind.Most > LifeConfig.Creatures or kind.Apart <= 0 then
		fail(`{name}: Most {kind.Most}, Apart {kind.Apart}`)
	end

	local ok, model = pcall(kind.Build)
	if not ok or typeof(model) ~= "Instance" or not model:IsA("Model") then
		return fail(`{name}: Build: {if ok then "no Model" else model}`)
	end
	local parts = 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			parts += 1
		end
	end
	if parts < 1 or parts > LifeConfig.MaxParts then
		fail(`{name}: {parts} parts, 1 to {LifeConfig.MaxParts} allowed`)
	end
	if model.PrimaryPart == nil then
		fail(`{name}: no PrimaryPart`)
	end

	-- A golem that stands far off, walks up, stands on the home, and walks off again
	local region_ = RegionConfig.Regions and RegionConfig.Regions[region]
	local home = Vector3.new(region_ and region_.X or 0, 30, region_ and region_.Z or 0)
	for _, seed in { 0.13, 0.87 } do
		local state = { Home = home, At = CFrame.new(home), Clock = 0, Seed = seed, Memory = {} }
		for move = 1, MOVES do
			local dt = if move % 50 == 0 then 0.4 else 1 / 60 -- far ones get long steps
			local share = move / MOVES
			local golem = home + Vector3.new(300 * math.cos(share * 6.3) * (1 - share), 9, 300 * (1 - 2 * share))
			state.Clock += dt
			local moved, at = pcall(kind.Move, state, dt, golem)
			if not moved then
				return fail(`{name}: Move {move}: {at}`)
			elseif not fine(at) then
				return fail(`{name}: Move {move} gives {typeof(at)} {tostring(at)}`)
			elseif (at.Position - home).Magnitude > FAR then
				return fail(`{name}: Move {move} is {math.floor((at.Position - home).Magnitude)} studs from home`)
			end
			state.At = at
		end
	end
end

local function checkSound(region: string, sound: any, index: number)
	local name = `{region} sound {index}`
	if type(sound) ~= "table" or type(sound.Key) ~= "string" then
		return fail(`{name}: no Key`)
	end
	local def = LifeConfig.Sounds[sound.Key] or SoundConfig[sound.Key]
	if def == nil then
		return fail(`{name}: {sound.Key} is neither in LifeConfig.Sounds nor in SoundConfig`)
	end
	if type(sound.Volume) ~= "number" or type(sound.Speed) ~= "number" or sound.Volume <= 0 or sound.Speed <= 0 then
		fail(`{name}: Volume and Speed are numbers above 0`)
	end
	if sound.Night ~= nil and type(sound.Night) ~= "boolean" then
		fail(`{name}: Night is true, false or nil`)
	end
	local every = sound.Every
	if every ~= nil then
		if
			type(every) ~= "table"
			or type(every[1]) ~= "number"
			or type(every[2]) ~= "number"
			or every[1] > every[2]
		then
			fail(`{name}: Every is \{ least, most \}`)
		end
	end
end

local folder = "src/client/Life"
local names = if fs.isDir(folder) then fs.readDir(folder) else {}
table.sort(names)
for _, file in names do
	local region = file:match("^(.+)%.luau$")
	if region == nil then
		continue
	end
	regions += 1
	local ok, life = pcall(Loader.Require, `{folder}/{file}`)
	if not ok or type(life) ~= "table" then
		fail(`{region} does not load: {life}`)
		continue
	end
	if type(life.Kinds) ~= "table" or type(life.Sounds) ~= "table" then
		fail(`{region}: returns \{ Kinds, Sounds \}`)
		continue
	end
	local most, loops = 0, 0
	for index, kind in life.Kinds do
		checkKind(region, kind, index)
		most += if type(kind) == "table" and type(kind.Most) == "number" then kind.Most else 0
	end
	for index, sound in life.Sounds do
		checkSound(region, sound, index)
		loops += if type(sound) == "table" and sound.Every == nil then 1 else 0
	end
	if loops > LifeConfig.MaxLoops then
		fail(`{region}: {loops} loops, at most {LifeConfig.MaxLoops}`)
	end
	print(`  {region}: {#life.Kinds} kinds (Most {most} in all), {#life.Sounds} sounds`)
end

if #failures > 0 then
	for _, text in failures do
		print("FAIL " .. text)
	end
	process.exit(1)
end
print(`life_run: {regions} regions, {kinds} kinds built and moved {MOVES * 2} times: ok`)
