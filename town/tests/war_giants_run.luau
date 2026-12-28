-- The giants wake (WAR.md, mode Giants), whole: the real server mode with a pretend run and player, and the real client mode on what
-- it sends. One player who strikes him wins and is paid; one who looks on loses; both ends leave everything as it was.
--   lune run tests/war_giants_run.luau
local roblox = require("@lune/roblox")
local Loader = require("./roblox_loader")

local environment = Loader.Environment
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local function check(value, text)
	if not value then
		error(text, 2)
	end
end

-- Lune 0.10 does not have this one
local frames = environment.CFrame
environment.CFrame = setmetatable({
	lookAlong = function(at, way)
		return frames.lookAt(at, at + way)
	end,
}, { __index = frames })

-- Pretend instances: parents and children, and whatever else is set
local BASE = {}
function BASE:IsA(name)
	return name == "BasePart" and self.Size ~= nil
end
function BASE:FindFirstChild(name, deep)
	for _, child in self.Children do
		if child.Name == name then
			return child
		end
		local found = if deep then child:FindFirstChild(name, true) else nil
		if found then
			return found
		end
	end
	return nil
end
BASE.WaitForChild = BASE.FindFirstChild
function BASE:GetChildren()
	return table.clone(self.Children)
end
function BASE:GetDescendants()
	local list = {}
	for _, child in self.Children do
		table.insert(list, child)
		for _, one in child:GetDescendants() do
			table.insert(list, one)
		end
	end
	return list
end
function BASE:Destroy()
	self.Parent = nil
end
function BASE:Emit() end
local function new(kind, name, parent)
	local own = { Children = {} }
	local made = setmetatable({}, {
		__index = function(_, key)
			local value = own[key]
			return if value ~= nil then value else BASE[key]
		end,
		__newindex = function(self, key, value)
			if key == "Parent" then
				local before = own.Parent
				if before then
					table.remove(before.Children, table.find(before.Children, self))
				end
				if value then
					table.insert(value.Children, self)
				end
			end
			own[key] = value
		end,
	})
	made.ClassName, made.Name = kind, name or kind
	made.Parent = parent
	return made
end
environment.Instance = { new = new }

environment.Random = {
	new = function()
		return {
			NextNumber = function(_, from, to)
				return (from or 0) + ((to or 1) - (from or 0)) * math.random()
			end,
		}
	end,
}

local serverTime, attributes = 5000, {}
local world = new("Workspace", "Workspace")
world.CurrentCamera = { CFrame = CFrame.new(0, 100, 0) }
function BASE:GetServerTimeNow()
	return serverTime
end
function BASE:GetAttribute(name)
	return attributes[name]
end
function BASE:GetPartBoundsInBox()
	return {}
end
environment.workspace = world
environment.OverlapParams = {
	new = function()
		return {}
	end,
}
environment.os = {
	clock = function()
		return serverTime
	end,
}
local service = environment.game.GetService
environment.game = setmetatable({
	GetService = function(self, name)
		if name == "RunService" then
			return {
				IsStudio = function()
					return true
				end,
			}
		elseif name == "CollectionService" then
			return {
				GetTagged = function()
					return {}
				end,
			}
		end
		return service(self, name)
	end,
}, { __index = environment.game })
environment.task = {
	spawn = function(fn)
		fn()
	end,
}

local wanted = {}
Loader.Replace("src/shared/Meshes.luau", {
	Want = function(set)
		wanted[set] = true
	end,
})
Loader.Replace("src/server/Services/ModeService.luau", {})
local rigs, poses, taken, most = 0, 0, 0, 0
Loader.Replace("src/client/Colossus/Rig.luau", {
	new = function(_, _, scale)
		rigs += 1
		local parts = setmetatable({}, {
			__index = function()
				return new("Part")
			end,
		})
		return {
			Scale = scale,
			Model = new("Model"),
			Parts = parts,
			Wear = function() end,
			Eyes = function(lids)
				check(lids >= 0 and lids <= 1, "eyelids")
			end,
			Set = function(frames)
				poses += 1
				for name, frame in frames do
					check(frame.X == frame.X and frame.Y == frame.Y, `{name} is nowhere`)
				end
			end,
			Destroy = function()
				rigs -= 1
			end,
		}
	end,
})
Loader.Replace("src/client/Battle/PartPool.luau", {
	Take = function()
		taken += 1
		most = math.max(most, taken)
		return {}
	end,
	Give = function()
		taken -= 1
	end,
	Move = function(_, frame)
		check(frame.X == frame.X, "a part is nowhere")
	end,
	Flush = function() end,
})
Loader.Replace("src/client/Juice/Puffs.luau", { Burst = function() end })
Loader.Replace("src/client/Ui/Settings.luau", {
	Level = function()
		return "Low"
	end,
	Particles = function()
		return 0.5
	end,
})
Loader.Replace("src/client/Controllers/CameraController.luau", { Shake = function() end, SetFight = function() end })
local SoundConfig = Loader.Require("src/shared/Config/SoundConfig.luau")
Loader.Replace("src/client/Controllers/SoundController.luau", {
	Play = function(name)
		check(SoundConfig[name], `no sound {name}`)
	end,
})

local GiantsConfig = Loader.Require("src/shared/Config/Modes/Giants.luau")
local WarConfig = Loader.Require("src/shared/Config/WarConfig.luau")
local WarSim = Loader.Require("src/shared/Sim/WarSim.luau")
local WarView = Loader.Require("src/shared/WarView.luau")
local Server = Loader.Require("src/server/Modes/Giants.luau")
local Client = Loader.Require("src/client/Modes/Giants/init.luau")

local function play(id, fights)
	local giant = GiantsConfig.Giants[id]
	attributes.TryGiant = id
	world.Children = {}
	local island = new("Folder", "Island", world)
	local region = new("Folder", giant.Region, island)
	local landmark = new("Model", giant.Landmark, region)
	for _, name in giant.Only or { "Body" } do
		for away = 0, 400, 400 do
			local part = new("Part", name, landmark)
			part.Size, part.CanCollide = Vector3.one, true
			part.Position = Vector3.new(giant.Wake[1] + away, 0, giant.Wake[2])
		end
	end
	local solid = new("Part", "Solid", if giant.Only then region else landmark)
	solid.Size, solid.CanCollide, solid.Position = Vector3.one, true, Vector3.new(giant.Wake[1], 5, giant.Wake[2])
	-- A crown between the camera and him, and one far away
	local crowns, woods = {}, new("Folder", "Woods", region)
	for index, share in { 0.9, -9 } do
		local crown = new("Part", "CrownWide", woods)
		crown.Size = Vector3.new(60, 40, 60)
		crown.Position = Vector3.new(giant.Wake[1] * share, 40, giant.Wake[2] * share)
		crowns[index] = crown
	end
	local realm = new("Folder", giant.Path[1].Realm, new("Folder", "Realms", island))
	local tower = new("Part", "Tower", realm)
	tower.Size, tower.CFrame = Vector3.new(10, 30, 10), CFrame.new(10, 15, 10)

	local seed, player, at = 7, { UserId = 1, Name = "Ann" }, nil
	function player:RequestStreamAroundAsync() end
	local war = WarSim.New(function()
		seed = (seed * 48271) % 2147483647
		return seed / 2147483647
	end)
	local kit, golem, ended = nil, nil, nil
	local run = { War = war, Players = { [player] = true }, Info = {}, Clock = 0 }
	run.Services = {
		BodyService = {
			GetHost = function()
				return new("Model"), 0
			end,
			Teleport = function(_, _, frame)
				at = frame.Position
			end,
		},
	}
	run.AddPlayer = function(_, team, squads)
		check(at, "the player is brought there first")
		WarSim.AddSide(war, 1, { Name = "Ann", Team = team, Color = "Blue", Supplies = 0 })
		golem = WarSim.AddBody(
			war,
			{ Side = 1, Kind = "Golem", Name = "Ann", X = at.X, Z = at.Z, Radius = 12, Health = 1100 }
		)
		for _, kind in squads do
			WarSim.AddSquad(war, 1, kind, at.X, at.Z)
		end
	end
	run.Say = function(text)
		check(not string.find(text, "nil"), text)
	end
	run.Tell = function(view)
		if kit then
			Client.Told(kit, view)
		end
	end
	run.Finish = function(finish)
		ended = finish
	end

	Server.Start(run)
	Server.Join(run, player)
	check(not solid.CanCollide, "his bed is open")
	kit = {
		War = WarView.New(),
		Info = run.Info,
		Folder = new("Folder"),
		Me = 1,
		Goal = function(text)
			check(#text > 5 and #text < 80, text)
		end,
		Clock = function() end,
		Marks = function() end,
		BodyAt = function(body)
			local one = kit.War.Bodies[body]
			return if one then CFrame.new(one.X, 0, one.Z) else nil
		end,
	}
	WarView.Read(kit.War, WarView.Pack(war))
	Client.Start(kit)
	local seconds, wasGone, clearest = 0, false, 0
	while not ended and seconds < 900 do
		local dt = WarConfig.StepSeconds
		serverTime += dt
		seconds += dt
		local events = WarSim.Step(war, dt)
		if fights and seconds > 20 then
			WarSim.HurtBody(war, run.Info.Body, 60 * dt, 1)
		end
		Server.Step(run, dt, events)
		WarView.Read(kit.War, WarView.Pack(war))
		kit.Info = run.Info
		Client.Update(kit)
		Client.Step(kit, dt)
		clearest = math.max(clearest, crowns[1].LocalTransparencyModifier or 0)
		check((crowns[2].LocalTransparencyModifier or 0) == 0, `{id}: a tree out of the way fades`)
		wasGone = wasGone or landmark.Parent == nil or #landmark.Children < (if giant.Only then 2 * #giant.Only else 0)
	end
	check(ended, `{id}: it never ends`)
	check(ended.Won[player] == fights, `{id}: won {ended.Won[player]}, wanted {fights}`)
	check(ended.Coins[player] > 0, "coins")
	check(wasGone, `{id}: he got up and still lay there`)
	check(fights or tower.CFrame.Y < 10, `{id}: the walls stand`)
	Client.Stop(kit)
	Server.Stop(run)
	check(landmark.Parent == region and #landmark.Children >= 2, `{id}: he is not back in his bed`)
	check(solid.CanCollide and tower.CFrame.Y == 15, `{id}: the land is not as it was`)
	check((clearest > 0.8) == (giant.Forest == true), `{id}: the tree before him is {clearest} clear`)
	check((crowns[1].LocalTransparencyModifier or 0) == 0, `{id}: the tree stays clear`)
	check(rigs == 0 and taken == 0, `{id}: {rigs} giants and {taken} parts are left`)
	return seconds
end

for id in GiantsConfig.Giants do
	local won, lost = play(id, true), play(id, false)
	print(`{id}: won after {won // 1} s, lost after {lost // 1} s`)
end
check(poses > 1000, "he was drawn")
check(most <= GiantsConfig.Show.Parts.Low, `{most} parts on Low`)
check(next(wanted), "his meshes")
print("war_giants_run: ok")
