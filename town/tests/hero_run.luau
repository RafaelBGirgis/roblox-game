-- The hero's figure from Blender on a player's own R15 body (HERO.md, "The hero"), with real data types:
--   1. HeroRig on bodies of many proportions: feet on the ground, every piece where it was modelled, joints on the pivots,
--      what collides clear of the ground and lower than a cell.
--   2. HeroLook: begun and ended, in any order with the meshes, the body is what it was.
--   3. The real BodyService with stand-ins for players and engine: into the golem and back, meshes that come before, during,
--      after or never, a hero who is lost, one who leaves at once.
--   4. The two switches of the hero's game: only both together turn it on.
--   lune run tests/hero_run.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Body = require("./hero_body")
local Loader = require("./roblox_loader")

local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance
local passed, failed = 0, 0
local function check(ok, what)
	if ok then
		passed += 1
	else
		failed += 1
		print(`FAIL  {what}`)
	end
end

-- A stand-in for Shared/Meshes: the set arrives when the test says so
local folder, shapes = Body.Meshes(Loader, "CityHero")
local there, waiting, wanted = false, {}, 0
Loader.Replace("src/shared/Meshes.luau", {
	Want = function(set)
		wanted += if set == "CityHero" then 1 else 0
	end,
	Find = function(set)
		return if there and set == "CityHero" then folder else nil
	end,
	Get = function()
		return nil
	end,
	When = function(set, callback)
		if set == "CityHero" then
			if there then
				callback(folder)
			else
				table.insert(waiting, callback)
			end
		end
	end,
})
local function arrive()
	there = true
	for _, callback in waiting do -- in the game once; here they arrive again for everybody
		callback(folder)
	end
end

local GolemShape = Loader.Require("src/shared/Config/GolemShape.luau")
local HeroLook = Loader.Require("src/shared/HeroLook.luau")
local HeroRig = Loader.Require("src/shared/HeroRig.luau")
local InsideConfig = Loader.Require("src/shared/Config/InsideConfig.luau")
local Figures = Loader.Require("src/shared/Config/CityMeshes/Hero.luau")
local CELL = InsideConfig.Cell
local NEAR = 2e-3

local BODIES = {
	plain = {},
	tall = { Size = Vector3.new(0.9, 1.3, 0.9) },
	small = { Size = Vector3.new(0.7, 0.7, 0.7) },
	wide = { Size = Vector3.new(1.3, 0.95, 1.4), Limbs = 0.9 },
	["long limbs"] = { Limbs = 1.4 },
	["short limbs"] = { Limbs = 0.55 },
	turned = { Bent = true },
	["turned and tall"] = { Bent = true, Size = Vector3.new(1, 1.2, 1), Limbs = 1.2 },
	modern = { Modern = true },
	["modern and small"] = { Modern = true, Bent = true, Size = Vector3.new(0.8, 0.8, 0.8) },
}
local PIVOTS = { LeftHip = "LegL", RightHip = "LegR", LeftShoulder = "ArmL", RightShoulder = "ArmR" }

local function pieceOf(figure, name)
	for _, piece in figure.Pieces do
		if piece.Name == name then
			return piece
		end
	end
	error(name)
end

local function hips(model)
	return model:FindFirstChildOfClass("Humanoid").HipHeight
end

-- 1. The figure stands as it was modelled ------------------------------------------------------------------------------

there = true
local kinds = {}
for kind in InsideConfig.Heroes do
	table.insert(kinds, kind)
end
table.sort(kinds)
check(#kinds == 5, "five heroes")

for name, options in BODIES do
	for _, kind in kinds do
		local what = `{name} body, {kind}`
		local model = Body.New(GolemShape, options)
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local before = Body.Dump(model)
		local worn = HeroLook.Begin(model, humanoid)
		HeroLook.Wear(worn, kind)
		check(worn.Meshed, `{what}: wears the figure`)
		local figure = Figures[InsideConfig.Heroes[kind].Figure]
		local ground = Vector3.new(0, humanoid.HipHeight + model.HumanoidRootPart.Size.Y / 2, 0)
		local kit = Body.Kit(model, HeroLook.Folder)
		check(#kit == #figure.Pieces, `{what}: {#kit} pieces`)
		local lowest = math.huge
		for _, one in kit do
			local piece = pieceOf(figure, one.Part.Name)
			if piece.Name == "Tool" and InsideConfig.Heroes[kind].Hold then
				-- Turned in the hand, which still holds it
				local grip = figure.Marks.HandR * CELL
				local held = one.At * CFrame.new(piece.At * CELL):ToObjectSpace(CFrame.new(grip)) + ground
				check((held.Position - grip).Magnitude < NEAR, `{what}: the tool is turned out of the hand`)
				continue
			end
			local off = (one.At.Position + ground - piece.At * CELL).Magnitude
			check(off < NEAR, string.format("%s: %s is %.3f studs off", what, one.Part.Name, off))
			check(
				(one.At.UpVector - Vector3.yAxis).Magnitude < NEAR
					and (one.At.LookVector + Vector3.zAxis).Magnitude < NEAR,
				`{what}: {one.Part.Name} stands crooked`
			)
			check((one.Part.Size - piece.Size * CELL).Magnitude < NEAR, `{what}: size of {one.Part.Name}`)
			check(
				not one.Part.CanCollide and one.Part.Massless and not one.Part.Anchored and one.Part.Transparency == 0,
				`{what}: {one.Part.Name} is seen and nothing else`
			)
			lowest = math.min(lowest, (one.At.Position + ground).Y - one.Part.Size.Y / 2)
		end
		check(math.abs(lowest) < 0.02, string.format("%s: the soles are %.3f over the ground", what, lowest))

		-- The joints turn round the pivots: a limb that swings keeps its pivot where it is
		for joint, limb in PIVOTS do
			local pivot = pieceOf(figure, limb).Pivot * CELL
			local swung = Body.Kit(model, HeroLook.Folder, { [joint] = CFrame.Angles(0.8, 0.1, 0) })
			for _, one in swung do
				if one.Part.Name == limb then
					local held = one.At * (pivot - pieceOf(figure, limb).At * CELL) + ground
					check((held - pivot).Magnitude < NEAR, `{what}: {limb} does not turn at its joint`)
				end
			end
		end
		do
			local neck = figure.Marks.Neck * CELL
			for _, one in Body.Kit(model, HeroLook.Folder, { Neck = CFrame.Angles(0.4, 0.3, 0) }) do
				if one.Part.Name == "Head" then
					local held = one.At * (neck - pieceOf(figure, "Head").At * CELL) + ground
					check((held - neck).Magnitude < NEAR, `{what}: the head does not turn at the neck`)
				end
			end
		end
		-- The tool stays in the hand
		do
			local hand = figure.Marks.HandR * CELL
			local places = {}
			for _, one in Body.Kit(model, HeroLook.Folder, { RightShoulder = CFrame.Angles(1, 0, 0.1) }) do
				if one.Part.Name == "ArmR" then
					places.Hand = one.At * (hand - pieceOf(figure, "ArmR").At * CELL)
				elseif one.Part.Name == "Tool" then
					places.Tool = one.At * (hand - pieceOf(figure, "Tool").At * CELL)
				end
			end
			check((places.Tool - places.Hand).Magnitude < NEAR, `{what}: the tool leaves the hand`)
		end

		-- What collides: the body's own middle, clear of the ground and lower than a cell
		local places = Body.Solve(model)
		local solid, low, high, out = 0, math.huge, -math.huge, 0
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") then
				check(part.Transparency == 1, `{what}: {part.Name} of the avatar is seen`)
				if part.CanCollide then
					solid += 1
					local at, half = places[part.Name], part.Size / 2
					local reach = Vector3.new(
						math.abs(at.RightVector.X) * half.X
							+ math.abs(at.UpVector.X) * half.Y
							+ math.abs(at.LookVector.X) * half.Z,
						math.abs(at.RightVector.Y) * half.X
							+ math.abs(at.UpVector.Y) * half.Y
							+ math.abs(at.LookVector.Y) * half.Z,
						math.abs(at.RightVector.Z) * half.X
							+ math.abs(at.UpVector.Z) * half.Y
							+ math.abs(at.LookVector.Z) * half.Z
					)
					low = math.min(low, at.Position.Y + ground.Y - reach.Y)
					high = math.max(high, at.Position.Y + ground.Y + reach.Y)
					out = math.max(out, math.abs(at.Position.X) + reach.X, math.abs(at.Position.Z) + reach.Z)
				end
			end
		end
		check(solid == 4, `{what}: {solid} parts collide`)
		check(low > 0.3, string.format("%s: a part that collides is %.2f over the ground", what, low))
		check(
			high < CELL - 0.5 and out * 2 < CELL - 0.5,
			string.format("%s: %.2f high, %.2f wide", what, high, out * 2)
		)
		check(model.Head.face.Transparency == 1, `{what}: the avatar's face is seen`)
		check(not humanoid.AutomaticScalingEnabled, `{what}: the engine may set the hips back`)
		check(model:FindFirstChildOfClass("BodyColors") == nil, `{what}: BodyColors would paint`)
		HeroLook.End(worn)
		check(Body.Dump(model) == before, `{what}: not the same body afterwards`)
	end
end

-- Whatever an animation asks for: what the hand holds goes neither through the head nor through the body, and the legs of
-- those who wear a skirt or a coat stay under it. Real triangles.
local function hits(from, way, triangles, most)
	local fx, fy, fz, dx, dy, dz = from.X, from.Y, from.Z, way.X, way.Y, way.Z
	for _, t in triangles do
		local ax, ay, az, bx, by, bz, cx, cy, cz = t[1], t[2], t[3], t[4], t[5], t[6], t[7], t[8], t[9]
		local hx, hy, hz = dy * cz - dz * cy, dz * cx - dx * cz, dx * cy - dy * cx
		local det = bx * hx + by * hy + bz * hz
		if math.abs(det) > 1e-9 then
			local sx, sy, sz = fx - ax, fy - ay, fz - az
			local u = (sx * hx + sy * hy + sz * hz) / det
			if u >= 0 and u <= 1 then
				local qx, qy, qz = sy * bz - sz * by, sz * bx - sx * bz, sx * by - sy * bx
				local v = (dx * qx + dy * qy + dz * qz) / det
				local at = (cx * qx + cy * qy + cz * qz) / det
				if v >= 0 and u + v <= 1 and at > 1e-6 and at < most then
					return true
				end
			end
		end
	end
	return false
end

-- How far a leg may come through, studs over the hem. Linnea's boots are modelled into the hem of her robe.
local SKIRTS = { Clay = 0.06, Slate = 0.06, Crystal = 0.3 }
for _, kind in kinds do
	local figure = InsideConfig.Heroes[kind].Figure
	local model = Body.New(GolemShape)
	HeroLook.Wear(HeroLook.Begin(model, model:FindFirstChildOfClass("Humanoid")), kind)
	local function put(name, pose) -- the corners of a piece in this pose
		for _, one in Body.Kit(model, HeroLook.Folder, pose) do
			if one.Part.Name == name then
				local points = {}
				for index, point in shapes[`{figure}_{name}`].Points do
					points[index] = one.At * point
				end
				return points
			end
		end
		error(name)
	end
	local function solid(name, pose)
		local points, list = put(name, pose), {}
		for index, face in shapes[`{figure}_{name}`].Triangles do
			local a, b, c = points[face[1]], points[face[2]], points[face[3]]
			local ab, ac = b - a, c - a
			list[index] = { a.X, a.Y, a.Z, ab.X, ab.Y, ab.Z, ac.X, ac.Y, ac.Z }
		end
		return list, points
	end
	local head, body = solid("Head"), solid("Body")
	-- One who runs leans forward and turns, and the skirt goes back
	local skirt, corners = solid("Body", { Waist = CFrame.Angles(math.rad(-8), math.rad(8), 0) })
	local hem = math.huge
	for _, point in corners do
		hem = math.min(hem, point.Y)
	end
	for _, asked in { -80, -45, -20, 0, 20, 40, 70, 160 } do
		local wide = CFrame.Angles(math.rad(asked), 0, 0) * CFrame.Angles(0, 0.4, 0)
		local turn = HeroLook.Turn(kind, "RightShoulder", wide)
		local points, through = put("Tool", { RightShoulder = turn }), 0
		for _, face in shapes[`{figure}_Tool`].Triangles do
			for edge = 1, 3 do
				local a, b = points[face[edge]], points[face[edge % 3 + 1]]
				if hits(a, b - a, head, 1) or hits(a, b - a, body, 1) then
					through += 1
				end
			end
		end
		check(through == 0, `{kind}: an arm asked to swing {asked}: {through} edges of the tool in head or body`)
		if SKIRTS[kind] then
			local leg = HeroLook.Turn(kind, "LeftHip", wide)
			local ahead = Vector3.new(0, 0, if asked < 0 then 1 else -1)
			local highest = 0
			local points = put("LegL", { LeftHip = leg })
			for _, face in shapes[`{figure}_LegL`].Triangles do
				local a, b, c = points[face[1]], points[face[2]], points[face[3]]
				for _, point in { a, a:Lerp(b, 0.5), b:Lerp(c, 0.5), c:Lerp(a, 0.5), (a + b + c) / 3 } do
					if point.Y > hem + highest and not hits(point, ahead, skirt, math.huge) then
						highest = point.Y - hem
					end
				end
			end
			check(
				highest < SKIRTS[kind],
				string.format("%s: a leg asked to swing %d is %.2f through the skirt", kind, asked, highest)
			)
		end
	end
end
do
	-- The limit bends softly: small steps stay, more asked is more shown, and nothing twists
	local last = -math.huge
	for asked = -95, 170, 5 do
		local turn = HeroRig.Limit(CFrame.Angles(math.rad(asked), 0, 0), 1, 30, 20, 10)
		local down = turn:VectorToWorldSpace(Vector3.new(0, -1, 0))
		local shown = math.deg(math.atan2(-down.Z, -down.Y))
		check(shown > last and shown < 30 and shown > -20, `asked {asked}, shown {shown}`)
		check(math.abs(asked) > 5 or math.abs(shown - asked) < 0.2, `a small swing of {asked} is {shown}`)
		last = shown
	end
	for _, side in { -1, 1 } do
		local out = HeroRig.Limit(CFrame.Angles(0, 0, 0.1 * side), side, 30, 20, 10)
		local away = out:VectorToWorldSpace(Vector3.new(0, -1, 0)).X
		check(math.abs(away - math.sin(0.1) * side) < 1e-3, "a limb may go out a little")
		local inward = HeroRig.Limit(CFrame.Angles(0, 0, -0.3 * side), side, 30, 20, 10)
		check(math.abs(inward:VectorToWorldSpace(Vector3.new(0, -1, 0)).X) < 1e-6, "but not into the body")
	end
	local lifted = CFrame.new(0, 0.2, 0) * CFrame.Angles(0.1, 0, 0)
	check(HeroLook.Turn("Clay", "Neck", lifted) == lifted, "other joints turn as they are told")
end

do
	-- A body without a joint, and a figure without a piece: nothing is done by halves
	local model = Body.New(GolemShape)
	model.LeftUpperLeg.LeftHip:Destroy()
	local before = Body.Dump(model)
	local worn = HeroLook.Begin(model, model:FindFirstChildOfClass("Humanoid"))
	HeroLook.Wear(worn, "Clay")
	check(not worn.Meshed and #model.Hero:GetChildren() > 0, "a body without a hip wears the sketch")
	HeroLook.End(worn)
	check(Body.Dump(model) == before, "and is given back")
	local rig = HeroLook.Rig(Body.New(GolemShape))
	local figure = table.clone(Figures.HeroBram_1_1)
	figure.Pieces = table.clone(figure.Pieces)
	table.remove(figure.Pieces, 1)
	check(HeroRig.Fit(rig, figure, CELL, 0.5) == nil, "a figure without a leg fits nobody")
	local tool = folder:FindFirstChild("HeroOdile_1_1_Tool")
	tool.Parent = nil
	local other = Body.New(GolemShape)
	local wears = HeroLook.Begin(other, other:FindFirstChildOfClass("Humanoid"))
	HeroLook.Wear(wears, "Clay")
	check(not wears.Meshed, "one mesh that is missing: the whole hero stays a sketch")
	tool.Parent = folder
	HeroLook.Wear(wears, "Clay")
	check(wears.Meshed, "and changes when it is there")
end

-- 2. Any order ----------------------------------------------------------------------------------------------------------

for name, options in BODIES do
	local model = Body.New(GolemShape, options)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local before, hip = Body.Dump(model), humanoid.HipHeight
	there = false
	local worn = HeroLook.Begin(model, humanoid)
	HeroLook.Wear(worn, "Ember")
	check(not worn.Meshed and humanoid.HipHeight == hip, `{name}: the sketch leaves the legs alone`)
	check(model.Head.Transparency == 0 and model.Hero:FindFirstChild("Hammer") ~= nil, `{name}: the sketch is seen`)
	check(model.Head.Color == InsideConfig.Heroes.Ember.Skin, `{name}: in its colours`)
	there = true
	HeroLook.Wear(worn, "Ember")
	local once = Body.Dump(model)
	check(worn.Meshed and model.Hero:FindFirstChild("Hammer") == nil, `{name}: then the figure, without the sketch`)
	HeroLook.Wear(worn, "Slate")
	HeroLook.Wear(worn, "Ember")
	check(Body.Dump(model) == once, `{name}: dressed again and again is dressed once`)
	there = false
	HeroLook.Wear(worn, "Crystal")
	HeroLook.End(worn)
	check(Body.Dump(model) == before, `{name}: not the same body after many changes`)
end

-- 3. The real service ----------------------------------------------------------------------------------------------------

local signals = {}
local function signal(key)
	signals[key] = signals[key] or {}
	local list = signals[key]
	return {
		Connect = function(_, handler)
			table.insert(list, handler)
		end,
		Once = function(_, handler)
			table.insert(list, handler)
		end,
	}
end
roblox.implementProperty("Humanoid", "Died", function()
	return signal("Died")
end)
roblox.implementProperty("Instance", "DescendantAdded", function()
	return signal("DescendantAdded")
end)
roblox.implementMethod("Humanoid", "SetStateEnabled", function() end)
roblox.implementMethod("Humanoid", "ApplyDescriptionAsync", function() end)
roblox.implementMethod("Instance", "WaitForChild", function(item, name)
	return item:FindFirstChild(name)
end)
local still = {}
for _, name in { "TestLinearVelocity", "TestAngularVelocity" } do
	roblox.implementProperty("BasePart", name, function()
		return still[name] or Vector3.zero
	end, function(_, value)
		still[name] = value
	end)
end
roblox.implementMethod("Model", "PivotTo", function(model, to)
	model.PrimaryPart.CFrame = to
end)
local size = {}
roblox.implementMethod("Model", "GetScale", function(model)
	return size[model:GetAttribute("Test")] or 1
end)
roblox.implementMethod("Model", "ScaleTo", function(model, scale)
	local by = scale / (size[model:GetAttribute("Test")] or 1)
	size[model:GetAttribute("Test")] = scale
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Size *= by
		elseif item:IsA("Motor6D") or item:IsA("Weld") then
			item.C0 = item.C0.Rotation + item.C0.Position * by
			item.C1 = item.C1.Rotation + item.C1.Position * by
		elseif item:IsA("Humanoid") then
			item.HipHeight *= by
		end
	end
end)

local world = Instance.new("DataModel"):GetService("Workspace")
local ground = 5
roblox.implementMethod("Workspace", "Raycast", function(_, from, way)
	return if from.Y >= ground and from.Y + way.Y <= ground
		then { Position = Vector3.new(from.X, ground, from.Z) }
		else nil
end)
roblox.implementProperty("Workspace", "Gravity", function()
	return 196.2
end)

local tags = {}
local function idle()
	return { Connect = function() end }
end
local everybody = {}
local join = nil -- what the service does with a player who arrives, or needs a new body
local Players = { PlayerRemoving = idle() }
Players.PlayerAdded = {
	Connect = function(_, handler)
		join = handler
	end,
}
function Players:GetPlayers()
	return everybody
end
local heartbeat = {}
local services = {
	Players = Players,
	RunService = {
		Heartbeat = {
			Connect = function(_, handler)
				table.insert(heartbeat, handler)
			end,
		},
	},
	CollectionService = {
		GetTagged = function()
			return {}
		end,
		AddTag = function(_, item, tag)
			table.insert(tags, `+{item.Name} {tag}`)
		end,
		RemoveTag = function(_, item, tag)
			table.insert(tags, `-{item.Name} {tag}`)
		end,
	},
	PhysicsService = { RegisterCollisionGroup = function() end, CollisionGroupSetCollidable = function() end },
	ReplicatedStorage = { Shared = Loader.Shared },
}
local environment = Loader.Environment
environment.game = {
	GetService = function(_, name)
		return services[name] or {}
	end,
}
environment.workspace = world
environment.RaycastParams = {
	new = function()
		return {}
	end,
}
Loader.Replace("src/shared/Remotes.luau", { OnServerEvent = function() end, FireClient = function() end })
-- Both switches on, whatever the repository says
local bothOn = setmetatable({
	On = function()
		return true
	end,
}, { __index = Loader.Require("src/shared/Inside.luau") })
Loader.Replace("src/shared/Inside.luau", bothOn)

local made = 0
local options = {}
local function newPlayer(id)
	local player = { UserId = id, Name = `Player{id}`, DisplayName = `Player{id}`, Parent = Players }
	function player:HasAppearanceLoaded()
		return true
	end
	function player:LoadCharacterWithHumanoidDescriptionAsync()
		if player.Character then
			player.Character:Destroy()
		end
		local model = Body.New(GolemShape, options)
		model:FindFirstChildOfClass("Humanoid").Health = 100
		made += 1
		model:SetAttribute("Test", made)
		model.HumanoidRootPart.CFrame = CFrame.new(0, ground + 3, 0)
		model.Parent = world
		player.Character = model
	end
	function player:RequestStreamAroundAsync() end
	return player
end

local BodyService
do
	-- Lune knows these properties, but has no value for them
	local path = "src/server/Services/BodyService.luau"
	local source = fs.readFile(path)
		:gsub("%.Assembly(%a+)Velocity", ".Test%1Velocity")
		:gsub("([Rr]oot)%.Position", "%1.CFrame.Position")
		:gsub("torso%.Position", "torso.CFrame.Position")
	local own = table.clone(environment)
	own.script = Loader.Shared.Parent.server.Services.BodyService
	own.require = function(target)
		return Loader.Require(target.__path)
	end
	BodyService = luau.load(source, { debugName = path, environment = own, injectGlobals = true })()
end
local WorldService = {
	WaterSurfaceAt = function()
		return nil
	end,
}
BodyService:Init({ WorldService = WorldService })
there = false
local first = newPlayer(7)
table.insert(everybody, first)
BodyService:Start()
check(BodyService:GetHost(first) ~= nil, "the body is ready")
check(#waiting == 1, "the service waits for the hero's meshes")

local STAGE = CFrame.new(-6000, 2640, -6000)
-- Without the stone: Golem.Dress makes that anew
local GOLEM = { Golem = true }
local function become(player)
	local ok, why = BodyService:BecomeHero(player, STAGE)
	check(ok, `into the golem: {why}`)
end
-- The feet of what is seen, over the ground the hero was put on
local function floats(player)
	local model = player.Character
	local root, low = model.HumanoidRootPart, math.huge
	for _, one in Body.Kit(model, HeroLook.Folder) do
		low = math.min(low, (root.CFrame * one.At).Position.Y - one.Part.Size.Y / 2)
	end
	return low - STAGE.Y
end
local function golemAgain(player, before, what)
	local model = player.Character
	check(BodyService:BecomeGolem(player), `{what}: out again`)
	check(Body.Dump(model, GOLEM) == before, `{what}: the golem's body is not what it was`)
	check(model:FindFirstChild(HeroLook.Folder) == nil and model:GetAttribute("Hero") == nil, `{what}: still dressed`)
	local stand = hips(model) + model.HumanoidRootPart.Size.Y / 2
	check(
		math.abs(model.HumanoidRootPart.CFrame.Position.Y - stand - ground - 0.3) < 0.01,
		`{what}: stands on the ground`
	)
	check(model:FindFirstChild("Golem") ~= nil, `{what}: in stone`)
end

-- The mine moves its hero and shuts the town as for a fight (DeepService): that doesn't end the hero. A fight does.
do
	options = {}
	local player = newPlayer(90)
	join(player)
	local errand = { Kind = "Clay", Size = 2, Speed = 30 }
	local down = CFrame.new(1500, 1200, 4300)
	local function lead(what)
		local ok, why = BodyService:BecomeHero(player, down, errand)
		check(ok, `{what}: into the mine: {why}`)
		BodyService:SetFighting(player, true, true)
		BodyService:Teleport(player, down * CFrame.new(20, 0, 0), true)
		check(BodyService:IsHero(player), `{what}: still the hero`)
		local at = BodyService:HeroPosition(player)
		check(at ~= nil and math.abs(at.X - 1520) < 0.1, `{what}: where the mine put them`)
	end
	lead("a visit")
	BodyService:SetFighting(player, false)
	check(BodyService:BecomeGolem(player), "a visit: the golem again")
	lead("a fight")
	BodyService:SetFighting(player, true)
	check(not BodyService:IsHero(player), "a fight takes the golem")
	BodyService:SetFighting(player, false)
	-- Who is inside the golem has no errand, and is not kept
	become(player)
	BodyService:Teleport(player, down, true)
	check(not BodyService:IsHero(player), "a hero at home comes out")
end

for name, shape in { plain = {}, tall = BODIES.tall, modernless = BODIES.turned } do
	for _, kind in { "Fieldstone", "Clay" } do
		options = shape
		local player = newPlayer(100 + made)
		there = false
		BodyService:SetGolem(player, kind)
		join(player)
		local model = player.Character
		local before = Body.Dump(model, GOLEM)
		local what = `{name}, {kind}`

		become(player)
		check(not model.Hero:GetAttribute("Meshed"), `{what}: a sketch without the meshes`)
		check(wanted > 0, "the meshes are asked for")
		golemAgain(player, before, `{what}, never meshes`)

		become(player)
		arrive()
		check(model.Hero:GetAttribute("Meshed") == true, `{what}: changes when the meshes come`)
		check(math.abs(floats(player) - 0.3) < 0.05, `{what}: the feet stay where they were, {floats(player)}`)
		golemAgain(player, before, `{what}, meshes in between`)

		become(player)
		check(model.Hero:GetAttribute("Meshed") == true, `{what}: at once when they are there`)
		check(math.abs(floats(player) - 0.3) < 0.05, `{what}: put on its feet, {floats(player)}`)
		BodyService:SetTier(player, 3)
		BodyService:SetGolem(player, "Ember")
		check(model.Hero:GetAttribute("Kind") == "Ember", `{what}: another stone, another hero`)
		check(math.abs(floats(player) - 0.3) < 0.05, `{what}: still on its feet`)
		BodyService:SetTier(player, 1)
		golemAgain(player, before, `{what}, with meshes`)

		-- Leaves before the meshes are there: they change nobody
		there = false
		BodyService:SetGolem(player, kind)
		become(player)
		golemAgain(player, before, `{what}, left at once`)
		arrive()
		check(Body.Dump(model, GOLEM) == before, `{what}: meshes that come too late change the golem`)

		-- Lost as a hero: the next body is a plain golem's again
		become(player)
		player.Character = nil
		model:Destroy()
		join(player)
		local again = player.Character
		check(again ~= nil and again ~= model and not BodyService:IsHero(player), `{what}: wakes as the golem`)
		check(Body.Dump(again, GOLEM) == before, `{what}: with a body like the first`)
		become(player)
		golemAgain(player, before, `{what}, after a new body`)
	end
end

do
	-- The player's own machine, every frame: only a turn that was animated anew is bent, and only on a figure
	local joint = { Transform = CFrame.Angles(1, 0, 0) }
	function joint:IsA(class)
		return class == "AnimationConstraint"
	end
	local function holder(name, child)
		return {
			FindFirstChild = function(_, asked)
				return if asked == name then child else nil
			end,
		}
	end
	local meshed = true
	local kit = {
		GetAttribute = function(_, name)
			return if name == "Kind" then "Slate" else meshed
		end,
	}
	local leg = holder("RightHip", joint)
	local character = {
		FindFirstChild = function(_, name)
			return if name == "RightUpperLeg" then leg elseif name == HeroLook.Folder then kit else nil
		end,
	}
	local HeroPose = Loader.Require("src/client/Inside/HeroPose.luau")
	HeroPose.Step(character)
	local bent = joint.Transform
	check(bent == HeroLook.Turn("Slate", "RightHip", CFrame.Angles(1, 0, 0)), "the leg is held under the coat")
	HeroPose.Step(character)
	check(joint.Transform == bent, "a pose that nobody animated anew is bent once")
	meshed = false
	joint.Transform = CFrame.Angles(1, 0, 0)
	HeroPose.Step(character)
	HeroPose.Step(nil)
	check(joint.Transform == CFrame.Angles(1, 0, 0), "the sketch walks as Roblox walks")
end

-- 4. The switches ----------------------------------------------------------------------------------------------------------

for _, hero in { false, true } do
	for _, caverns in { false, true } do
		local inside = table.clone(InsideConfig)
		inside.Enabled = hero
		local grid = table.clone(Loader.Require("src/shared/Config/GridConfig.luau"))
		grid.Caverns = caverns
		local source = "src/shared/Inside.luau"
		local own = table.clone(environment)
		own.script = Loader.Shared.Inside
		own.require = function(target)
			local path = target.__path
			return if string.find(path, "/InsideConfig")
				then inside
				elseif string.find(path, "/GridConfig") then grid
				else Loader.Require(path)
		end
		-- With caverns the module lays them out: it needs their grids, which only the real switch gives
		if caverns and grid.Grids.Chest.Kind ~= "Cavern" then
			own.require = function(target)
				local path = target.__path
				if string.find(path, "/InsideConfig") then
					return inside
				elseif string.find(path, "/GridConfig") then
					local text = fs.readFile(path):gsub("local CAVERNS = false\n", "local CAVERNS = true\n")
					local there2 = table.clone(environment)
					there2.script = target
					there2.require = function(other)
						return Loader.Require(other.__path)
					end
					return luau.load(text, { debugName = path, environment = there2, injectGlobals = true })()
				end
				return Loader.Require(path)
			end
		end
		local Inside = luau.load(fs.readFile(source), { debugName = source, environment = own, injectGlobals = true })()
		check(Inside.On() == (hero and caverns), `hero {hero}, caverns {caverns}: {Inside.On()}`)
	end
end
-- Nobody asks one switch alone
local function scan(path)
	for _, name in fs.readDir(path) do
		local file = `{path}/{name}`
		if fs.isDir(file) then
			if name ~= "Sculpture" then
				scan(file)
			end
		elseif file ~= "src/shared/Inside.luau" then
			check(not string.find(fs.readFile(file), "InsideConfig.Enabled", 1, true), `{file} reads one switch alone`)
		end
	end
end
scan("src")

print(`hero_run: {passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
