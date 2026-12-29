-- Smoke test of the moments: every src/client/Moments/<Region> that exists runs as MomentController runs it: Start, 300
-- Steps over share 0..1 with a golem that walks about, Stop; twice, the second time in a new folder. No error, no NaN
-- in anything it built, at most 60 parts and 4 emitters, nothing solid, sounds only by keys of SoundConfig or
-- LifeConfig.Sounds. Also what the controller itself reads: MomentRules. Run from the town folder: lune run tests/moments_run.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Loader = require("./roblox_loader")

local Vector3 = roblox.Vector3
local STEPS = 300
local FOLDER = process.args[1] or "src/client/Moments" -- another folder, to try the test itself
local MAX_PARTS, MAX_EMITTERS = 60, 4

local attributes = { IsNight = false, WeatherClock = 0, DayTime = 0.3 }
local environment = Loader.Environment
environment.workspace = environment.workspace
	or {
		GetAttribute = function(_, name)
			return attributes[name]
		end,
		Terrain = roblox.Instance.new("Folder"),
		CurrentCamera = { CFrame = roblox.CFrame.new(0, 60, 0), ViewportSize = roblox.Vector2.new(1280, 720) },
	}

-- What lune's stand-in for Roblox lacks
local shared = environment.game
environment.game = {
	GetService = function(_, name)
		if name == "TweenService" then
			return {
				Create = function()
					return { Play = function() end, Cancel = function() end }
				end,
			}
		end
		return shared:GetService(name)
	end,
}
environment.TweenInfo = environment.TweenInfo or {
	new = function()
		return {}
	end,
}
roblox.implementMethod("Model", "PivotTo", function(model, at)
	assert(typeof(at) == "CFrame" and at.Position == at.Position, "PivotTo needs a CFrame of real numbers")
	return model
end)
roblox.implementMethod("Model", "GetPivot", function(model)
	return if model.PrimaryPart then model.PrimaryPart.CFrame else roblox.CFrame.new()
end)
local emitted = 0
roblox.implementMethod("ParticleEmitter", "Emit", function(_, amount)
	assert(amount == nil or (type(amount) == "number" and amount == amount), "Emit needs a number")
	emitted += amount or 16
end)
roblox.implementMethod("ParticleEmitter", "Clear", function() end)

local MomentConfig = Loader.Require("src/shared/Config/MomentConfig.luau")
local MomentRules = Loader.Require("src/shared/MomentRules.luau")
local LifeConfig = Loader.Require("src/shared/Config/LifeConfig.luau")
local SoundConfig = Loader.Require("src/shared/Config/SoundConfig.luau")
local RegionConfig = Loader.Require("src/shared/Config/RegionConfig.luau")
local Land = Loader.Require("src/shared/World/Land.luau")

local failures, ran, missing = {}, 0, {}
local function fail(text: string)
	table.insert(failures, text)
end

local function real(value: number): boolean
	return value == value and math.abs(value) ~= math.huge
end

-- NaN or endless numbers in what stands in the folder
local function badNumber(folder: any): string?
	for _, thing in folder:GetDescendants() do
		if thing:IsA("BasePart") then
			for _, value in { thing.CFrame:GetComponents() } do
				if not real(value) then
					return `{thing:GetFullName()}: CFrame {tostring(thing.CFrame)}`
				end
			end
			local size = thing.Size
			if not (real(size.X) and real(size.Y) and real(size.Z)) then
				return `{thing:GetFullName()}: Size {tostring(size)}`
			elseif not real(thing.Transparency) then
				return `{thing:GetFullName()}: Transparency`
			end
		elseif thing:IsA("Light") then
			if not (real(thing.Brightness) and (thing:IsA("SurfaceLight") or real(thing.Range))) then
				return `{thing:GetFullName()}: Brightness or Range`
			end
		end
	end
	return nil
end

local function counts(folder: any): (number, number)
	local parts, emitters = 0, 0
	for _, thing in folder:GetDescendants() do
		if thing:IsA("BasePart") then
			parts += 1
		elseif thing:IsA("ParticleEmitter") then
			emitters += 1
		end
	end
	return parts, emitters
end

local function runOnce(region: string, scene: any, pass: string): boolean
	local name = `{region} ({pass})`
	local middle = RegionConfig.Regions[region]
	local ground = Land.HeightAt(middle.X, middle.Z)
	local folder = roblox.Instance.new("Folder")
	folder.Name = "Moment"
	local played = 0
	local function play(key: any, at: any)
		played += 1
		if type(key) ~= "string" or not (LifeConfig.Sounds[key] or SoundConfig[key]) then
			fail(`{name}: play("{tostring(key)}") is neither in LifeConfig.Sounds nor in SoundConfig`)
		elseif typeof(at) ~= "Vector3" or not (real(at.X) and real(at.Y) and real(at.Z)) then
			fail(`{name}: play("{key}", {tostring(at)}) needs a place`)
		end
	end
	local ok, problem = pcall(scene.Start, folder, play)
	if not ok then
		fail(`{name}: Start: {problem}`)
		return false
	end
	local index = 0
	for position, moment in MomentConfig.Moments do
		if moment.Region == region then
			index = position
		end
	end
	local begun = MomentConfig.First + (index - 1) * MomentConfig.Every
	local most, mostEmitters = counts(folder)
	for step = 0, STEPS do
		local share = step / STEPS
		-- Walks in from the edge of the reach, through the middle, and out on the other side
		local away = (1 - 2 * share) * MomentRules.Reach
		local x, z = middle.X + away * 0.8, middle.Z + math.sin(share * 9) * 220
		local golem = Vector3.new(x, Land.HeightAt(x, z) + 9 + 30 * share, z)
		attributes.IsNight = step > STEPS / 2
		local clock = begun + share * MomentConfig.Long
		attributes.WeatherClock = clock
		local stepped, why = pcall(scene.Step, folder, share, clock, golem)
		if not stepped then
			fail(`{name}: Step {step} (share {share}): {why}`)
			return false
		end
		if step % 10 == 0 or step == STEPS then
			local bad = badNumber(folder)
			if bad then
				fail(`{name}: after Step {step}: {bad}`)
				return false
			end
			local parts, emitters = counts(folder)
			most, mostEmitters = math.max(most, parts), math.max(mostEmitters, emitters)
		end
	end
	if most > MAX_PARTS then
		fail(`{name}: {most} parts, at most {MAX_PARTS}`)
	end
	if mostEmitters > MAX_EMITTERS then
		fail(`{name}: {mostEmitters} emitters, at most {MAX_EMITTERS}`)
	end
	if most == 0 and mostEmitters == 0 and played == 0 then
		fail(`{name}: nothing to see or hear`)
	end
	for _, thing in folder:GetDescendants() do
		if thing:IsA("BasePart") then
			local at = thing.CFrame.Position
			local far = math.sqrt((at.X - middle.X) ^ 2 + (at.Z - middle.Z) ^ 2)
			if far > MomentRules.Reach + 2400 and at.Y > -1500 then -- parked far below is fine
				fail(`{name}: {thing:GetFullName()} is {math.floor(far)} studs from the region's middle`)
				break
			elseif at.Y > ground + 2500 then
				fail(`{name}: {thing:GetFullName()} is {math.floor(at.Y - ground)} studs up`)
				break
			end
		elseif thing:IsA("Sound") then
			fail(`{name}: a Sound of its own ({thing:GetFullName()}); use play`)
			break
		end
	end
	if scene.Stop then
		local stopped, why = pcall(scene.Stop, folder)
		if not stopped then
			fail(`{name}: Stop: {why}`)
			return false
		end
	end
	folder:Destroy()
	return true
end

for _, moment in MomentConfig.Moments do
	local region = moment.Region
	local path = `{FOLDER}/{region}.luau`
	if not fs.isFile(path) then
		table.insert(missing, region)
		continue
	end
	local ok, scene = pcall(Loader.Require, path)
	if not ok then
		fail(`client/Moments/{region}: {scene}`)
		continue
	end
	if
		type(scene) ~= "table"
		or type(scene.Start) ~= "function"
		or type(scene.Step) ~= "function"
		or (scene.Stop ~= nil and type(scene.Stop) ~= "function")
	then
		fail(`client/Moments/{region}: not \{ Start, Step, Stop? \}`)
		continue
	end
	ran += 1
	-- Twice: what one run leaves behind in the module must not break the next
	if runOnce(region, scene, "first") then
		runOnce(region, scene, "again")
	end
end
if fs.isDir(FOLDER) then
	for _, file in fs.readDir(FOLDER) do
		local region = file:match("^(.*)%.luau$")
		local known = false
		for _, moment in MomentConfig.Moments do
			known = known or moment.Region == region
		end
		if not known then
			fail(`client/Moments/{file}: no moment of MomentConfig is in a region of that name`)
		end
	end
end

for _, text in failures do
	print(`FAIL  {text}`)
end
local none = if #missing > 0 then `, not there yet: {table.concat(missing, ", ")}` else ""
print(`moments: {ran} of {#MomentConfig.Moments} run through{none}, {#failures} failures`)
process.exit(if #failures > 0 then 1 else 0)
