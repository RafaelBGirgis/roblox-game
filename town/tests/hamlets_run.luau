-- Builds every hamlet there is (src/client/Hamlets/<Region>) at stages 0 to 3 as HamletController does, and checks what
-- OVERWORLD.md asks: no error, at most HamletConfig.MostParts parts, all anchored and without collisions, within 60 studs
-- of its middle and no taller than 70, each stage with more parts than the one before, a name sign, Lines for each stage.
-- Also HamletKit itself. Run from the town folder: lune run tests/hamlets_run.luau [Region]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Loader = require("./roblox_loader")

local environment = Loader.Environment
environment.task = environment.task or require("@lune/task")
environment.workspace = environment.workspace or {
	GetAttribute = function()
		return nil
	end,
}
pcall(roblox.implementMethod, "Model", "PivotTo", function(model, _at)
	return model
end)
pcall(roblox.implementMethod, "Model", "GetPivot", function(model)
	return if model.PrimaryPart then model.PrimaryPart.CFrame else roblox.CFrame.new()
end)

local HamletConfig = Loader.Require("src/shared/Config/HamletConfig.luau")
local HamletKit = Loader.Require("src/client/HamletKit.luau")
local Land = Loader.Require("src/shared/World/Land.luau")

local REACH, TALLEST, DEEPEST = 60, 70, 6
local LETTERS = 70
local only = process.args[1]
local failures = {}
local function fail(text)
	table.insert(failures, text)
end

local function parts(root)
	local list = {}
	for _, item in root:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(list, item)
		end
	end
	return list
end

-- The kit: what each builder makes, and that all of it is only to look at
do
	local folder = roblox.Instance.new("Folder")
	local at = roblox.CFrame.new(0, 10, 0)
	local red = roblox.Color3.fromRGB(200, 60, 60)
	local function made(what, most, least, build)
		local before = #parts(folder)
		local ok, problem = pcall(build)
		local count = #parts(folder) - before
		if not ok then
			fail(`HamletKit.{what}: {problem}`)
		elseif count > most or count < least then
			fail(`HamletKit.{what}: {count} parts, not {least} to {most}`)
		end
	end
	made("Box", 1, 1, function()
		HamletKit.Box(folder, at, roblox.Vector3.new(1, 2, 3), red, { Name = "Spin" })
	end)
	made("Ball", 1, 1, function()
		HamletKit.Ball(folder, at, 2, red)
	end)
	made("Drum", 1, 1, function()
		HamletKit.Drum(folder, at, 3, 1, red)
	end)
	made("Beam", 1, 1, function()
		HamletKit.Beam(folder, roblox.Vector3.new(0, 0, 0), roblox.Vector3.new(4, 3, 0), 0.3, red)
		HamletKit.Beam(folder, roblox.Vector3.zero, roblox.Vector3.zero, 0.3, red):Destroy()
	end)
	for _, roof in { "Gable", "Flat", "Cone", "Dome", "Lean" } do
		made(`House {roof}`, 6, 2, function()
			HamletKit.House(folder, at, roblox.Vector3.new(5, 4, 6), red, red, {
				Roof = roof,
				Door = red,
				Window = red,
				Chimney = red,
			})
		end)
		made(`round House {roof}`, 4, 2, function()
			HamletKit.House(
				folder,
				at,
				roblox.Vector3.new(5, 4, 5),
				red,
				red,
				{ Roof = roof, Round = true, Door = red }
			)
		end)
	end
	made("House", 3, 2, function()
		HamletKit.House(folder, at, roblox.Vector3.new(5, 4, 6), red, red)
	end)
	made("Lamp", 2, 2, function()
		local head = HamletKit.Lamp(folder, at, 4)
		assert(head.Name == "Light" and head:FindFirstChildOfClass("PointLight"), "the head is no Light")
	end)
	made("Fence", 9, 3, function()
		HamletKit.Fence(folder, roblox.Vector3.new(0, 0, 0), roblox.Vector3.new(60, 0, 0), 1.2, red)
		HamletKit.Fence(folder, roblox.Vector3.new(0, 0, 0), roblox.Vector3.new(60, 0, 0), 1.2, red, 2)
		for _, part in parts(folder) do
			if part.Name == "Rail" or part.Name == "Post" then
				part:Destroy()
			end
		end
		HamletKit.Fence(folder, roblox.Vector3.new(0, 0, 0), roblox.Vector3.new(9, 0, 3), 1.2, red)
	end)
	made("Flag", 2, 2, function()
		HamletKit.Flag(folder, at, 8, red)
	end)
	made("Sign", 2, 2, function()
		local board = HamletKit.Sign(folder, at, "Little Test")
		local label = board:FindFirstChildWhichIsA("TextLabel", true)
		assert(label and label.Text == "Little Test", "the sign does not say its name")
	end)
	made("Folk", 3, 2, function()
		local who = HamletKit.Folk(folder, at, red)
		assert(who:IsA("Model") and who.PrimaryPart and #parts(who) == 2, "a figure is 2 parts")
		local hatted = HamletKit.Folk(folder, at, red, { Hat = red, Name = "Bob" })
		assert(hatted.Name == "Bob" and #parts(hatted) == 3, "a figure with a hat is 3 parts")
		hatted:Destroy()
	end)
	for _, part in parts(folder) do
		if not part.Anchored or part.CanCollide or part.CanQuery or part.CanTouch or part.CastShadow then
			fail(`HamletKit: {part:GetFullName()} is not only to look at`)
			break
		end
	end
	if HamletKit.Count(folder) ~= #parts(folder) then
		fail("HamletKit.Count counts wrong")
	end
	local one, two = HamletKit.DiceFor("Fen", 1), HamletKit.DiceFor("Fen", 1)
	local other = HamletKit.DiceFor("Fen", 2)
	local same, differs = true, false
	for _ = 1, 8 do
		local value = one.Range(0, 1)
		same = same and value == two.Range(0, 1)
		differs = differs or value ~= other.Range(0, 1)
		if value < 0 or value >= 1 then
			fail(`HamletKit.Dice: {value}`)
		end
	end
	if not same or not differs then
		fail("HamletKit.DiceFor: the same stage must throw the same, another stage not")
	end
end

local built, missing = 0, {}
local regions = {}
for region in HamletConfig.Hamlets do
	table.insert(regions, region)
end
table.sort(regions)
for _, region in regions do
	if only and only ~= region then
		continue
	end
	local hamlet = HamletConfig.Hamlets[region]
	local base = HamletKit.Base(region)
	if base == nil or math.abs(base.Position.Y - Land.HeightAt(hamlet.X, hamlet.Z)) > 0.01 then
		fail(`{region}: no base on the ground`)
		continue
	end
	local look = base.LookVector
	if math.abs(look.Y) > 0.01 or look ~= look then
		fail(`{region}: the base is not upright`)
	end
	if not fs.isFile(`src/client/Hamlets/{region}.luau`) then
		table.insert(missing, region)
		continue
	end
	local ok, module = pcall(Loader.Require, `src/client/Hamlets/{region}.luau`)
	if not ok or type(module) ~= "table" or type(module.Build) ~= "function" then
		fail(`client/Hamlets/{region}: {if ok then "no Build" else module}`)
		continue
	end
	built += 1
	local counts = {}
	local before = 0
	for stage = 0, 3 do
		local name = `{region} stage {stage}`
		local folder = roblox.Instance.new("Folder")
		local did, problem = pcall(module.Build, stage, folder, base, HamletKit.DiceFor(region, stage))
		if not did then
			fail(`{name}: {problem}`)
			break
		end
		local list = parts(folder)
		counts[stage + 1] = #list
		if #list > HamletConfig.MostParts then
			fail(`{name}: {#list} parts, more than {HamletConfig.MostParts}`)
		end
		if stage > 0 and #list <= before then
			fail(`{name}: {#list} parts, no more than the {before} of the stage before`)
		end
		if #list == 0 then
			fail(`{name}: nothing built`)
		end
		before = #list
		local said = {}
		local function once(text)
			if not said[text] then
				said[text] = true
				fail(`{name}: {text}`)
			end
		end
		local signed = false
		for _, item in folder:GetDescendants() do
			if item:IsA("TextLabel") and string.find(item.Text, hamlet.Name, 1, true) then
				signed = true
			end
			if item:IsA("Sound") or item:IsA("Decal") or item:IsA("SpecialMesh") then
				once(`a {item.ClassName}: no asset ids in a hamlet`)
			end
			if item:IsA("MeshPart") or item:IsA("UnionOperation") then
				once(`a {item.ClassName}: Parts only`)
			end
		end
		if not signed then
			once(`no sign with the name {hamlet.Name}`)
		end
		for _, part in list do
			local at, size = part.CFrame.Position, part.Size
			if at ~= at or size ~= size then
				once(`{part.Name} is nowhere (not a number)`)
				continue
			end
			if not part.Anchored then
				once(`{part.Name} is not anchored`)
			end
			if part.CanCollide then
				once(`{part.Name} collides`)
			end
			local away = math.sqrt((at.X - hamlet.X) ^ 2 + (at.Z - hamlet.Z) ^ 2)
			if away > REACH then
				once(`{part.Name} stands {math.floor(away)} studs from the middle, more than {REACH}`)
			end
			local ground = Land.HeightAt(at.X, at.Z)
			local half = math.max(size.X, size.Y, size.Z) / 2
			if at.Y - half > base.Position.Y + TALLEST then
				once(`{part.Name} is {math.floor(at.Y - base.Position.Y)} studs up, more than {TALLEST}`)
			end
			if at.Y + half < math.min(ground, base.Position.Y) - DEEPEST then
				once(`{part.Name} lies {math.floor(ground - at.Y)} studs under the ground`)
			end
		end
		-- Building again must give the same: the dice, not the clock
		local again = roblox.Instance.new("Folder")
		local redid = pcall(module.Build, stage, again, base, HamletKit.DiceFor(region, stage))
		if not redid or #parts(again) ~= #list then
			once(`built a second time it has {#parts(again)} parts, not {#list}`)
		end
	end
	local lines = module.Lines
	if type(lines) ~= "table" then
		fail(`{region}: no Lines`)
	else
		for stage = 0, 3 do
			local list = lines[stage]
			if type(list) ~= "table" or #list < 3 or #list > 5 then
				fail(`{region}: Lines[{stage}] must be 3 to 5 lines`)
				continue
			end
			local seen = {}
			for index, line in list do
				if type(line) ~= "string" or #line == 0 then
					fail(`{region}: Lines[{stage}][{index}] is no text`)
				elseif utf8.len(line) == nil or utf8.len(line) > LETTERS then
					fail(
						`{region}: Lines[{stage}][{index}] has {utf8.len(line) or "broken"} letters, more than {LETTERS}`
					)
				elseif seen[line] then
					fail(`{region}: Lines[{stage}] says "{line}" twice`)
				end
				seen[line] = true
			end
		end
	end
	print(`{region}: {table.concat(counts, ", ")} parts`)
end

for _, text in failures do
	print(`FAIL  {text}`)
end
if #missing > 0 then
	print(`not there yet: {table.concat(missing, ", ")}`)
end
print(`hamlets: {built} built through stages 0 to 3, {#failures} failures`)
process.exit(if #failures > 0 then 1 else 0)
