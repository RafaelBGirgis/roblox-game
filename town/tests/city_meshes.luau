-- The city's models from Blender (art/city): what build.py wrote, and what client/City/Models/Meshed makes of it.
--
--   1. Every module in src/shared/Config/CityMeshes: keys, kinds against CityConfig, mesh files in
--      src/server/Sculpture/City<Group>, sizes against Fit, colours, moving pieces, level 1 variant 1 for every kind.
--   2. Models.Build / Wall / WallRun / Bridge and Meshed.Prop / Figure with plain MeshParts standing in for the meshes:
--      the model keeps what the renderer relies on (Ctx), falls back to parts whenever a mesh is missing, and says when
--      a set has arrived.
--   At the end: the kinds of CityConfig that nobody has modelled yet.
-- Run from the town folder: lune run tests/city_meshes.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Loader = require("./roblox_loader")

local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance

local MANIFESTS = "src/shared/Config/CityMeshes"
local SHAPES = "src/server/Sculpture"
local OVER = 0.15 -- cells a model may hang over its footprint: eaves, a sign, a crooked chimney
local REACH = 0.47 -- an arm of the wall comes at least this near the edge of its cell
local CELL = 0.4
local EPSILON = 1e-4

local failed, passed = 0, 0
local function check(ok: any, what: string)
	if ok then
		passed += 1
	else
		failed += 1
		print(`FAIL  {what}`)
	end
end

-- A stand-in for Shared/Meshes: sets arrive when the test says so
local holder: { [string]: any } = {}
local arrivedSets: { [string]: boolean } = {}
local waiting: { [string]: { (any) -> () } } = {}
local FakeMeshes = {}
function FakeMeshes.Find(set: string)
	return if arrivedSets[set] then holder[set] else nil
end
function FakeMeshes.Get(set: string, name: string)
	local folder = FakeMeshes.Find(set)
	return if folder then folder:FindFirstChild(name) else nil
end
function FakeMeshes.When(set: string, callback: (any) -> ())
	if arrivedSets[set] then
		callback(holder[set])
		return
	end
	waiting[set] = waiting[set] or {}
	table.insert(waiting[set], callback)
end
local function arrive(set: string)
	arrivedSets[set] = true
	local list = waiting[set] or {}
	waiting[set] = nil
	for _, callback in list do
		callback(holder[set])
	end
end
Loader.Replace("src/shared/Meshes.luau", FakeMeshes)

-- The client's modules ask with WaitForChild (as tests/preview/golem_rig.luau does)
local shared = Loader.Environment.game:GetService("ReplicatedStorage").Shared
Loader.Environment.game = {
	GetService = function(_, name)
		return if name == "ReplicatedStorage"
			then {
				Shared = shared,
				WaitForChild = function()
					return shared
				end,
			}
			else {}
	end,
}
Loader.Environment.typeof = typeof

local CityConfig = Loader.Require("src/shared/Config/CityConfig.luau")
local CityStyle = Loader.Require("src/shared/Config/CityStyle.luau")
local MeshConfig = Loader.Require("src/shared/Config/MeshConfig.luau")
local Types = Loader.Require(`{MANIFESTS}/Types.luau`)

local BUILDINGS: { [string]: boolean } = {}
for _, group in Types.Buildings do
	BUILDINGS[group] = true
end
local KNOWN: { [string]: boolean } = { Walls = true, Props = true, People = true, Hero = true }
-- As Meshed counts them: 1 = behind (+Z), 2 = +X, 4 = in front (-Z), 8 = -X
local WALLS: { [string]: number } =
	{ WallPost = 0, WallEnd = 8, WallStraight = 10, WallCorner = 9, WallTee = 11, WallCross = 15 }

-- 1. What build.py wrote ---------------------------------------------------------------------------------------------

local manifests: { [string]: any } = {}
local groups: { string } = {}
for _, file in fs.readDir(MANIFESTS) do
	local group = string.match(file, "^(.+)%.luau$")
	if group and group ~= "Types" then
		table.insert(groups, group)
	end
end
table.sort(groups)

local modelled: { [string]: { [string]: boolean } } = {} -- kind -> keys
local assets, triangles = 0, 0
for _, group in groups do
	check(BUILDINGS[group] or KNOWN[group], `{group}.luau is a group that Meshed reads (CityMeshes/Types)`)
	local set = Types.SetPrefix .. group
	check(MeshConfig.Sets[set] ~= nil, `{set} is in MeshConfig`)
	check(fs.isDir(`{SHAPES}/{set}`), `{set} has its shapes in {SHAPES}`)
	local manifest = Loader.Require(`{MANIFESTS}/{group}.luau`)
	manifests[group] = manifest
	local used: { [string]: boolean } = {}
	for key, asset in manifest do
		assets += 1
		triangles += asset.Triangles
		check(
			key == `{asset.Kind}_{asset.Level}_{asset.Variant}`,
			`{group}.{key} is named after its kind, level and variant`
		)
		local entry = CityConfig[asset.Kind]
		local fit: { W: number, D: number, H: number }? = nil
		if BUILDINGS[group] then
			check(entry ~= nil, `{group}.{key}: {asset.Kind} is a kind of CityConfig`)
			if entry then
				check(entry.Group == group, `{group}.{key}: CityConfig has {asset.Kind} in {entry.Group}`)
				check(
					asset.Level >= 1 and asset.Level <= (entry.MaxLevel or 1),
					`{group}.{key}: {asset.Kind} has no level {asset.Level}, its last is {entry.MaxLevel or 1}`
				)
				fit = entry.Fit
			end
		elseif group == "Walls" then
			check(
				WALLS[asset.Kind] ~= nil or asset.Kind == "Bridge",
				`{group}.{key}: {asset.Kind} is a shape of the wall`
			)
			fit = { W = 1, D = 1, H = 3 }
		end
		modelled[asset.Kind] = modelled[asset.Kind] or {}
		modelled[asset.Kind][key] = true

		for name, color in asset.Tints do
			check(name == "Wall" or name == "Roof", `{group}.{key}: tint {name} is Wall or Roof`)
			check(CityStyle.Colors[color] ~= nil, `{group}.{key}: tint {color} is a colour of CityStyle`)
		end
		check(#asset.Pieces >= 1, `{group}.{key} has pieces`)
		local fixed = 0
		local low, high = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
		local names: { [string]: boolean } = {}
		for _, piece in asset.Pieces do
			local what = `{group}.{key}.{piece.Name}`
			check(not names[piece.Name], `{what} is the only piece of that name`)
			names[piece.Name] = true
			check(not used[piece.Mesh], `{what}: the mesh {piece.Mesh} belongs to one piece`)
			used[piece.Mesh] = true
			check(
				fs.isFile(`{SHAPES}/{set}/{piece.Mesh}_1.luau`),
				`{what}: {SHAPES}/{set}/{piece.Mesh}_1.luau is there`
			)
			check(piece.Size.X > 0 and piece.Size.Y > 0 and piece.Size.Z > 0, `{what} has a size`)
			check(piece.Tint == nil or piece.Tint == "Wall" or piece.Tint == "Roof", `{what}: Tint is Wall or Roof`)
			local axis = piece.Spin or piece.Sway
			check(not (piece.Spin and piece.Sway), `{what} spins or sways, not both`)
			if axis then
				check(
					axis.Magnitude > 0.5 and piece.Amount ~= nil and piece.Pivot ~= nil,
					`{what} moves round an axis through a pivot`
				)
				check(not piece.Glass and piece.Tint == nil, `{what} moves, so it is neither glass nor tinted`)
			else
				fixed += 1
			end
			low, high = low:Min(piece.At - piece.Size / 2), high:Max(piece.At + piece.Size / 2)
		end
		check(fixed >= 1, `{group}.{key} has a piece that stands still, to carry the others`)
		if fit then
			local wide, deep = math.max(-low.X, high.X), math.max(-low.Z, high.Z)
			check(wide <= fit.W / 2 + OVER, `{group}.{key} is {wide * 2} wide, Fit.W is {fit.W}`)
			check(deep <= fit.D / 2 + OVER, `{group}.{key} is {deep * 2} deep, Fit.D is {fit.D}`)
			check(low.Y >= -1, `{group}.{key} stands on the ground (lowest {low.Y})`)
			if low.Y < -OVER then
				print(`note  {group}.{key} reaches {-low.Y} below the ground: the land hides that`)
			end
			if entry and entry.Place == "Cave" then
				check(high.Y <= fit.H + OVER, `{group}.{key} is {high.Y} high under a ceiling at {fit.H}`)
			elseif entry and high.Y > fit.H + OVER then
				print(`note  {group}.{key} is {high.Y} high, Fit.H is {fit.H}: in a cave it is pressed lower`)
			end
		end
		local joins = WALLS[asset.Kind]
		if group == "Walls" and joins then
			local sides = { { 1, high.Z }, { 2, high.X }, { 4, -low.Z }, { 8, -low.X } }
			for _, side in sides do
				if bit32.btest(joins, side[1]) then
					check(
						side[2] >= REACH,
						`{group}.{key} reaches its neighbour {side[1]} (see WALLS in Meshed): {side[2]}`
					)
				end
			end
		end
		for _, at in asset.Smoke do
			check(at.Y > 0, `{group}.{key}: smoke leaves above the ground`)
		end
	end
	for kind, keys in modelled do
		local own = false
		for key in keys do
			own = own or manifest[key] ~= nil
		end
		if own then
			check(manifest[`{kind}_1_1`] ~= nil, `{group}: {kind}_1_1 is there (the game falls back to it)`)
		end
	end
end
if modelled.WallStraight or modelled.WallPost then
	for kind in WALLS do
		check(modelled[kind] ~= nil, `the wall has a {kind}: Meshed uses all six shapes or none`)
	end
end

-- 2. What Meshed makes of it -----------------------------------------------------------------------------------------

-- Plain MeshParts of the right size stand in for the meshes
for _, group in groups do
	local folder = Instance.new("Folder")
	folder.Name = Types.SetPrefix .. group
	for _, asset in manifests[group] do
		for _, piece in asset.Pieces do
			local part = Instance.new("MeshPart")
			part.Name = piece.Mesh
			part.Size = piece.Size
			part.Anchored = true
			part.Parent = folder
		end
	end
	holder[folder.Name] = folder
end

local Models = Loader.Require("src/client/City/Models/init.luau")
local Meshed = Loader.Require("src/client/City/Models/Meshed.luau")

local function partsOf(model: any): ({ any }, number)
	local list, meshes = {}, 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(list, part)
			meshes += if part:IsA("MeshPart") then 1 else 0
		end
	end
	return list, meshes
end

local function near(a: any, b: any): boolean
	return (a - b).Magnitude < EPSILON * 10
end

local function same(a: any, b: any): boolean
	return near(a.Position, b.Position) and near(a.LookVector, b.LookVector) and near(a.UpVector, b.UpVector)
end

-- What the renderer and Ctx's contract ask of a model, whatever it is made of
local function sound(model: any, what: string, joint: string)
	local root = model.PrimaryPart
	check(root ~= nil, `{what} has a PrimaryPart`)
	if root == nil then
		return
	end
	check(same(root.CFrame * root.PivotOffset, CFrame.identity), `{what}: the pivot is the middle of the footprint`)
	check(root:GetAttribute("Spin") == nil and root:GetAttribute("Sway") == nil, `{what}: the first part does not move`)
	local shadows = 0
	for _, part in partsOf(model) do
		check(
			not part.Anchored and not part.CanCollide and not part.CanQuery and part.Massless,
			`{what}.{part.Name} rides along`
		)
		shadows += if part.CastShadow then 1 else 0
		if part ~= root then
			local found = nil
			for _, child in (if joint == "Motor6D" then root else part):GetChildren() do
				if child.ClassName == joint and child.Part1 == part then
					check(found == nil, `{what}.{part.Name} hangs on one joint`)
					found = child
				end
			end
			check(
				found ~= nil and (found.Part0 == root or (joint == "Motor6D" and found.Part0.Parent == model)),
				`{what}.{part.Name} hangs on the first part by a {joint}`
			)
			if found then
				check(
					same(found.Part0.CFrame * found.C0, part.CFrame * found.C1),
					`{what}.{part.Name} is where its joint holds it`
				)
				check(joint == "Weld" or found.Name == part.Name, `{what}.{part.Name}: the joint has its name`)
			end
		end
	end
	check(shadows <= 2, `{what}: at most two parts cast a shadow`)
end

local function count(model: any, name: string): number
	local found = 0
	for _, part in partsOf(model) do
		found += if part:GetAttribute(name) ~= nil then 1 else 0
	end
	return found
end

-- Before the meshes are there, everything is made of parts
local kinds: { string } = {}
for kind in modelled do
	table.insert(kinds, kind)
end
table.sort(kinds)
local calls = 0
Models.Arrived(function()
	calls += 1
end)
for _, kind in kinds do
	if CityConfig[kind] then
		local _, meshes = partsOf(Models.Build(kind, 1, "Full", 1, CELL, "Deck"))
		check(
			meshes == 0 and Models.Stamp(kind, "Full") == 0,
			`{kind} is made of parts while its meshes are on their way`
		)
	end
end
for _, group in groups do
	arrive(Types.SetPrefix .. group)
end
check(calls == #groups, `Models.Arrived tells of every set ({calls} of {#groups})`)

local built = 0
for _, group in groups do
	if not BUILDINGS[group] then
		continue
	end
	local set = holder[Types.SetPrefix .. group]
	for key, asset in manifests[group] do
		local kind, level = asset.Kind, asset.Level
		local entry = CityConfig[kind]
		if entry == nil then
			continue
		end
		check(
			Models.Stamp(kind, "Full") == 1 and Models.Stamp(kind, "Block") == 0 and Models.Stamp(kind, "Speck") == 0,
			`{kind}: Stamp`
		)
		-- A seed that picks this variant
		local model, seed = nil, 0
		for try = 1, 200 do
			local candidate = Models.Build(kind, level, "Full", try, CELL, "Deck")
			local mine = true
			for _, piece in asset.Pieces do
				local here = false
				for _, part in partsOf(candidate) do
					here = here
						or (
							part:IsA("MeshPart")
							and near(part.Size, piece.Size * CELL)
							and near(part.CFrame.Position, piece.At * CELL)
						)
				end
				mine = mine and here
			end
			if mine then
				model, seed = candidate, try
				break
			end
		end
		check(model ~= nil, `{key} is picked by some seed at level {level}`)
		if model == nil then
			continue
		end
		built += 1
		local parts, meshes = partsOf(model)
		local lamps = 0
		for _, piece in asset.Pieces do
			lamps += if piece.Glow then 1 else 0
		end
		local neon = 0
		for _, part in parts do
			neon += if part.Material.Name == "Neon" and not part:GetAttribute("Window") then 1 else 0
		end
		check(neon == lamps, `{key}: Neon for its lamps and fires, and nowhere else`)
		check(
			meshes == #asset.Pieces and #parts == meshes,
			`{key} Full: one MeshPart for each piece ({meshes} of {#asset.Pieces})`
		)
		check(model.Name == kind, `{key}: the model has the kind's name`)
		sound(model, `{key} Full`, "Weld")
		local glass, moving = 0, 0
		for _, piece in asset.Pieces do
			glass += if piece.Glass then 1 else 0
			moving += if piece.Spin or piece.Sway then 1 else 0
			local found = false
			for _, part in parts do
				if near(part.Size, piece.Size * CELL) and near(part.CFrame.Position, piece.At * CELL) then
					found = true
					local tinted = piece.Glass or piece.Glow or piece.Tint ~= nil
					check(
						tinted or near(Vector3.new(part.Color.R, part.Color.G, part.Color.B), Vector3.one),
						`{key}.{piece.Name} is white`
					)
					check(
						(part:GetAttribute("Window") == true) == (piece.Glass == true),
						`{key}.{piece.Name}: only glass is a window`
					)
					check((part:GetAttribute("Spin") ~= nil) == (piece.Spin ~= nil), `{key}.{piece.Name}: Spin`)
					check((part:GetAttribute("Sway") ~= nil) == (piece.Sway ~= nil), `{key}.{piece.Name}: Sway`)
					if piece.Pivot then
						local weld = part:FindFirstChildOfClass("Weld")
						check(
							weld ~= nil and near((model.PrimaryPart.CFrame * weld.C0).Position, piece.Pivot * CELL),
							`{key}.{piece.Name}: its weld sits in its pivot`
						)
					end
				end
			end
			check(found, `{key}.{piece.Name} is in its place and of its size`)
		end
		local smoke = 0
		for _, child in model.PrimaryPart:GetChildren() do
			if child.ClassName == "Attachment" and child.Name == "Smoke" then
				smoke += 1
				local at = (model.PrimaryPart.CFrame * child.CFrame).Position
				local known = false
				for _, point in asset.Smoke do
					known = known or near(at, point * CELL)
				end
				check(known, `{key}: smoke leaves where the asset says`)
			end
		end
		check(smoke == #asset.Smoke, `{key}: {#asset.Smoke} smoke points`)

		-- The same seed gives the same model
		local again = Models.Build(kind, level, "Full", seed, CELL, "Deck")
		local colors, colorsAgain = {}, {}
		for _, part in parts do
			table.insert(colors, `{part.Name}{part.Color}`)
		end
		for _, part in partsOf(again) do
			table.insert(colorsAgain, `{part.Name}{part.Color}`)
		end
		table.sort(colors)
		table.sort(colorsAgain)
		check(table.concat(colors) == table.concat(colorsAgain), `{key}: the same seed gives the same colours`)

		-- Simple: no panes, nothing moves
		local simple = Models.Build(kind, level, "Simple", seed, CELL, "Deck")
		local simpleParts, simpleMeshes = partsOf(simple)
		check(
			simpleMeshes == #asset.Pieces - glass and #simpleParts == simpleMeshes,
			`{key} Simple: the pieces without the glass`
		)
		check(
			count(simple, "Window") == 0 and count(simple, "Spin") + count(simple, "Sway") == 0,
			`{key} Simple: nothing shines or moves`
		)
		sound(simple, `{key} Simple`, "Weld")
		check(count(model, "Spin") + count(model, "Sway") == moving, `{key} Full: {moving} pieces move`)

		-- Far away it is parts as before
		local _, far = partsOf(Models.Build(kind, level, "Block", seed, CELL, "Deck"))
		check(far == 0, `{key} Block is made of parts`)

		-- In a cave it is pressed into the room, as high as Fit.H and as deep as CaveDepth, and still stands on the floor
		local caved = Models.Build(kind, level, "Full", seed, CELL, "Cave")
		local inside, inCave = partsOf(caved)
		check(inCave == #asset.Pieces, `{key} in a cave: every piece is a mesh`)
		local high, deep, low, ground = 0, 0, math.huge, math.huge
		for _, part in inside do
			local at = part.CFrame.Position
			high = math.max(high, at.Y + part.Size.Y / 2)
			low = math.min(low, at.Y - part.Size.Y / 2)
			deep = math.max(deep, math.abs(at.Z) + part.Size.Z / 2)
		end
		for _, piece in asset.Pieces do
			ground = math.min(ground, piece.At.Y - piece.Size.Y / 2)
		end
		check(
			high <= (entry.Fit.H + OVER) * CELL + EPSILON and deep <= (CityStyle.CaveDepth / 2 + OVER) * CELL + EPSILON,
			string.format("%s in a cave fits the room: %.2f high, %.2f deep", key, high / CELL, deep / CELL)
		)
		check(
			low >= math.min(ground, 0) * CELL - EPSILON and low <= math.max(ground, 0) * CELL + EPSILON,
			`{key} in a cave stands on the floor`
		)
		sound(caved, `{key} in a cave`, "Weld")

		-- One mesh missing: the whole model is parts
		local gone = set:FindFirstChild(asset.Pieces[#asset.Pieces].Mesh)
		gone.Parent = nil
		local _, left = partsOf(Models.Build(kind, level, "Full", seed, CELL, "Deck"))
		check(left == 0, `{key} without one of its meshes is made of parts, all of it`)
		local lone = Meshed.Prop(key, CELL)
		check(lone == nil, `{key} without one of its meshes is no prop`)
		gone.Parent = set

		-- Anything can stand as a prop, in its own colours
		local prop = Meshed.Prop(key, CELL)
		check(prop ~= nil, `{key} as a prop`)
		if prop then
			sound(prop, `{key} as a prop`, "Weld")
			for _, part in partsOf(prop) do
				local tint = part:GetAttribute("Tint")
				local name = if tint then asset.Tints[tint] else nil
				if name then
					local color = CityStyle.Colors[name]
					check(
						near(
							Vector3.new(part.Color.R, part.Color.G, part.Color.B),
							Vector3.new(color.R, color.G, color.B)
						),
						`{key} as a prop: {tint} is {name}`
					)
				end
			end
		end
	end
end

-- Levels: the nearest one below; nothing below, so parts
for _, kind in kinds do
	local entry = CityConfig[kind]
	if entry == nil then
		continue
	end
	local levels: { [number]: boolean } = {}
	local lowest, highest = math.huge, 0
	for key in modelled[kind] do
		local level = tonumber(string.match(key, "_(%d+)_%d+$")) :: number
		levels[level] = true
		lowest, highest = math.min(lowest, level), math.max(highest, level)
	end
	local _, above = partsOf(Models.Build(kind, highest + 3, "Full", 5, CELL, "Deck"))
	check(above > 0, `{kind} at level {highest + 3} wears the meshes of level {highest}`)
	if lowest > 1 then
		local _, below = partsOf(Models.Build(kind, lowest - 1, "Full", 5, CELL, "Deck"))
		check(below == 0, `{kind} at level {lowest - 1}, below its first asset, is made of parts`)
	end
end

-- The wall: every way a cell can join its neighbours
if manifests.Walls then
	local whole = true
	for kind in WALLS do
		whole = whole and manifests.Walls[`{kind}_1_1`] ~= nil
	end
	for mask = 0, 15 do
		local model = Models.Wall(mask, "Full", 1)
		local parts, meshes = partsOf(model)
		check(
			(meshes > 0) == whole and (meshes == 0 or meshes == #parts),
			`wall {mask} is {if whole then "meshes" else "parts"}`
		)
		if meshes > 0 then
			sound(model, `wall {mask}`, "Weld")
			-- Its box, with the turn it was given
			local low, high =
				Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
			for _, part in parts do
				local half = part.Size / 2
				for _, x in { -1, 1 } do
					for _, z in { -1, 1 } do
						local corner = part.CFrame * Vector3.new(half.X * x, 0, half.Z * z)
						low, high = low:Min(corner), high:Max(corner)
					end
				end
			end
			for _, side in { { 1, high.Z }, { 2, high.X }, { 4, -low.Z }, { 8, -low.X } } do
				if bit32.btest(mask, side[1]) then
					check(side[2] >= REACH, `wall {mask} reaches its neighbour {side[1]}: {side[2]}`)
				end
			end
		end
	end
	if whole then
		local run = Models.WallRun(5, "Full", 1)
		local _, meshes = partsOf(run)
		check(meshes >= 5, `a run of five cells of wall is meshes`)
		sound(run, "a run of wall", "Weld")
	end
	if manifests.Walls.Bridge_1_1 then
		local bridge = Models.Bridge(1, "Full")
		local _, meshes = partsOf(bridge)
		check(meshes > 0, `the bridge is meshes`)
		sound(bridge, "the bridge", "Weld")
	end
end

-- Things and people by their key
for _, group in { "Props", "People", "Hero" } do
	for key, asset in manifests[group] or {} do
		local figure = group ~= "Props"
		local model = if figure then Meshed.Figure(key, CELL) else Meshed.Prop(key, CELL)
		check(model ~= nil, `{group}.{key} can be made`)
		if model then
			local parts, meshes = partsOf(model)
			check(meshes == #asset.Pieces and #parts == meshes, `{group}.{key}: one MeshPart for each piece`)
			sound(model, `{group}.{key}`, if figure then "Motor6D" else "Weld")
			if figure and asset.Pieces[1] then
				local body = false
				for _, piece in asset.Pieces do
					body = body or piece.Name == "Body"
				end
				check(not body or model.PrimaryPart.Name == "Body", `{group}.{key}: the piece Body carries the others`)
			end
			built += 1
		end
	end
end
check(Meshed.Prop("Nobody_1_1", CELL) == nil and Meshed.Figure("Nobody_1_1", CELL) == nil, "an unknown key is nil")

-- The ball of few triangles that small far models are made with (Ctx.Ball). Templates are anchored; an anchored part on a body
-- would hold the whole golem where it is
do
	local folder = Instance.new("Folder")
	local ball = Instance.new("MeshPart")
	ball.Name, ball.Anchored, ball.Parent = "Ball", true, folder
	holder.CityRound = folder
	arrive("CityRound")
	local round = 0
	for _, part in Models.Build("Tree", 1, "Block", 1, CELL, "Deck"):GetDescendants() do
		if part:IsA("BasePart") then
			check(not part.Anchored, `{part.Name} of a far tree is not anchored`)
			round += if part:IsA("MeshPart") then 1 else 0
		end
	end
	check(round == 1, "a far tree has the simple ball for its top")
end

-- What is left to model ----------------------------------------------------------------------------------------------

local missing: { [string]: { string } } = {}
local left = 0
for kind, entry in CityConfig do
	if modelled[kind] == nil then
		missing[entry.Group] = missing[entry.Group] or {}
		table.insert(missing[entry.Group], kind)
		left += 1
	end
end
print(`{assets} assets in {#groups} groups, {triangles} triangles; {built} put together from stand-in meshes`)
print(`{left} kinds of CityConfig have no asset yet and stay parts:`)
for _, group in Types.Buildings do
	local list = missing[group]
	if list then
		table.sort(list)
		print(`  {group}: {table.concat(list, ", ")}`)
	end
end
print(`{passed} checks passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
