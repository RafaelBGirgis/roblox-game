-- Runs what players see of every deed, on what World/Deeds built: src/client/Deeds/<Region> Shows through all steps, twice, then with
-- nothing loaded, and builds each Carries model. Also that nothing solid stands on a step. Run from the town folder: lune run tests/deeds_run.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Loader = require("./roblox_loader")
local Stage = require("./world_stage")

local environment = Loader.Environment
environment.workspace = environment.workspace or {
	GetAttribute = function()
		return nil
	end,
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

local DeedConfig = Loader.Require("src/shared/Config/DeedConfig.luau")
local Land = Loader.Require("src/shared/World/Land.luau")
local WorldConfig = Loader.Require("src/shared/Config/WorldConfig.luau")
local failures = {}
local function fail(text)
	table.insert(failures, text)
end

local world = Stage.Build()
local solids = {}
for _, part in world.Root:GetDescendants() do
	if part:IsA("BasePart") and part.CanCollide and not string.find(part:GetFullName(), "%.Deeds%.") then
		table.insert(solids, part)
	end
end

local modules = {}
for _, region in DeedConfig.Regions do
	local ok, module = pcall(Loader.Require, `src/client/Deeds/{region}.luau`)
	if ok then
		modules[region] = module
		for name, build in module.Carries or {} do
			local built, model = pcall(build)
			if not built then
				fail(`{region} carries {name}: {model}`)
			elseif model.PrimaryPart == nil then
				fail(`{region} carries {name}: no PrimaryPart`)
			else
				local parts = 0
				for _, part in model:GetDescendants() do
					parts += if part:IsA("BasePart") then 1 else 0
					if part:IsA("BasePart") and part.Anchored then
						fail(`{region} carries {name}: anchored`)
					end
				end
				if parts > 8 then
					fail(`{region} carries {name}: {parts} parts`)
				end
			end
		end
	else
		fail(`client/Deeds/{region}: {module}`)
	end
end

for _, deed in DeedConfig.List do
	local module = modules[DeedConfig.RegionOf[deed.Id]]
	local show = module and module.Shows[deed.Id]
	if show == nil then
		fail(`{deed.Id}: nothing shown`)
		continue
	end
	local function play(folder, name)
		for index = 1, #deed.Steps do
			for share = 0, 1, 0.1 do
				local ok, problem = pcall(show, folder, index, share, false)
				if not ok then
					return fail(`{deed.Id} {name}, step {index}, {share}: {problem}`)
				end
			end
		end
		for _, done in { true, false } do
			local ok, problem = pcall(show, folder, 0, 0, done)
			if not ok then
				return fail(`{deed.Id} {name}, end: {problem}`)
			end
		end
	end
	play(world.Root.Deeds:FindFirstChild(deed.Id), "built")
	play(world.Root.Deeds:FindFirstChild(deed.Id), "again")
	play(roblox.Instance.new("Folder"), "nothing loaded")

	for index, step in deed.Steps do
		if step.Carry and not (module.Carries and module.Carries[step.Carry]) then
			fail(`{deed.Id}: step {index} carries an unknown {step.Carry}`)
		end
		if step.Kind == "Rain" then
			continue
		end
		if Land.SlopeAt(step.X, step.Z) > 0.4 then
			fail(`{deed.Id}: step {index} on a slope of {Land.SlopeAt(step.X, step.Z)}`)
		end
		local ground = Land.HeightAt(step.X, step.Z)
		if ground < WorldConfig.WaterLevel - 16 then
			fail(`{deed.Id}: step {index} is {WorldConfig.WaterLevel - ground} deep under water`)
		end
		for _, part in solids do
			local at = part.CFrame.Position
			local wide = math.max(part.Size.X, part.Size.Z) / 2
			local gap = math.sqrt((at.X - step.X) ^ 2 + (at.Z - step.Z) ^ 2) - wide
			if
				gap < 0
				and at.Y + part.Size.Y / 2 > ground + 6
				and at.Y - part.Size.Y / 2 < ground + 60
				and wide < 60
			then
				fail(`{deed.Id}: step {index} has {part:GetFullName()} on it`)
			end
		end
	end
end

for _, text in failures do
	print(`FAIL  {text}`)
end
print(`deeds: {#DeedConfig.List} run through, {#failures} failures`)
process.exit(if #failures > 0 then 1 else 0)
