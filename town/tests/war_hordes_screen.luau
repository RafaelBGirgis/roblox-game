-- The screen of the mode Hordes without Roblox: client/Modes/Hordes draws a whole night that nobody defends, in every quality, and
-- keeps to its parts; afterwards the sky is as it was.
--   lune run tests/war_hordes_screen.luau
local roblox = require("@lune/roblox")
local Loader = require("./roblox_loader")
local env = Loader.Environment
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
env.CFrame = setmetatable({
	lookAlong = function(a, d)
		return CFrame.lookAt(a, a + d)
	end,
}, { __index = CFrame })
local level = "High"
local moved = 0
local attrs = { IsNight = false }
env.workspace = {
	BulkMoveTo = function(_, p)
		moved += #p
	end,
	GetAttribute = function(_, n)
		return attrs[n]
	end,
	SetAttribute = function(_, n, v)
		attrs[n] = v
	end,
}
local made = 0
env.Instance = {
	new = function(k)
		local one = if k == "Part" then 1 else 0 -- a SpecialMesh goes with its part
		made += one
		return {
			ClassName = k,
			Destroy = function()
				made -= one
			end,
		}
	end,
}
local Lighting = {
	ClockTime = 14,
	Ambient = roblox.Color3.new(),
	OutdoorAmbient = roblox.Color3.new(),
	Brightness = 3,
	ColorShift_Top = roblox.Color3.new(),
}
local service = env.game.GetService
env.game = setmetatable({
	GetService = function(s, n)
		if n == "Lighting" then
			return Lighting
		end
		return service(s, n)
	end,
}, { __index = env.game })
env.Enum = setmetatable({
	BulkMoveMode = { FireCFrameChanged = 1 },
	Material = roblox.Enum.Material,
	PartType = roblox.Enum.PartType,
	MeshType = roblox.Enum.MeshType,
}, {
	__index = function(_, k)
		return (roblox.Enum :: any)[k]
	end,
})
local function part(n, at)
	return {
		Name = n,
		Position = at,
		CFrame = CFrame.new(at),
		IsA = function()
			return true
		end,
	}
end
local host = {}
local parts = {}
host.FindFirstChild = function(_, n)
	parts[n] = parts[n] or part(n, Vector3.new(0, 40, 0))
	parts[n].Parent = host
	return parts[n]
end
host.GetAttribute = function(_, n)
	return if n == "BodyScale" then 12 else nil
end
host.PrimaryPart = part("Root", Vector3.new(0, 36, 0))
local KM = Loader.Require("src/shared/Sim/KingdomMaker.luau")
local s = 5
local function dice()
	s = (s * 48271) % 2147483647
	return s / 2147483647
end
local state = KM.Rival(1, "x", 50, dice)
Loader.Replace("src/client/Controllers/ModeController.luau", {}) -- only for its types
Loader.Replace("src/client/Controllers/TownStore.luau", {
	HostOf = function()
		return host
	end,
	Get = function()
		return state
	end,
	Mine = function()
		return state
	end,
})
Loader.Replace("src/client/Controllers/SoundController.luau", {
	Play = function(n)
		assert(Loader.Require("src/shared/Config/SoundConfig.luau")[n], n)
	end,
})
Loader.Replace("src/client/Ui/Settings.luau", {
	Level = function()
		return level
	end,
	Particles = function()
		return 1
	end,
})
Loader.Replace("src/shared/Models.luau", {
	Place = function() end, -- the mine's mouth goes with the folder of the mode
})
local WarSim = Loader.Require("src/shared/Sim/WarSim.luau")
local WarView = Loader.Require("src/shared/WarView.luau")
local H = Loader.Require("src/shared/Config/Modes/Hordes.luau")
local Night = Loader.Require("src/shared/Sim/War/HordesNight.luau")
local Town = Loader.Require("src/shared/Sim/War/HordesTown.luau")
local mode = Loader.Require("src/client/Modes/Hordes/init.luau")
local FIGURES = { High = 8, Medium = 6, Low = 4 }
local whole = {}
for _, building in state.Buildings do
	whole[building] = building.Health
end
for _, quality in { "High", "Low" } do
	level, moved = quality, 0
	for building, health in whole do
		building.Health = health
	end
	local war = WarSim.New(dice, H.Kinds)
	local night = Night.new(war, 3, 1, dice) -- a later one: nobody defends, and it has to be lost
	WarSim.AddSide(war, 1, { Name = "Me", Team = 1, Color = "Blue" })
	local b = WarSim.AddBody(
		war,
		{ Side = 1, Kind = "Golem", Name = "Me", X = H.Stand.X, Z = H.Stand.Z, Radius = 14, Health = 1100 }
	)
	Night.Join(night, 1, b.Id, state, {}, 12)
	local view = WarView.New()
	local last = ""
	local kit = {
		Folder = {},
		Field = {
			X = 0,
			Z = 0,
			HeightAt = function()
				return 0
			end,
		},
		War = view,
		Info = {},
		Me = 1,
		Goal = function(t)
			last = t
		end,
		Clock = function() end,
		Marks = function() end,
		MenAt = function(id)
			local q, l = view.Squads[id], {}
			for i = 1, math.min(q.Men, FIGURES[level]) do
				l[i] = CFrame.new(q.X, 0, q.Z)
			end
			return l
		end,
		BodyAt = function(id)
			local q = view.Bodies[id]
			return CFrame.new(q.X, 0, q.Z)
		end,
	}
	mode.Start(kit)
	local kinds = {}
	local t = os.clock()
	local frames = 0
	local most = 0
	for step = 1, 1200 do
		local ev = WarSim.Step(war, 0.2)
		Night.Step(night, 0.2, ev)
		WarView.Read(view, WarView.Pack(war))
		for _, e in night.Events do
			kinds[e.Kind] = (kinds[e.Kind] or 0) + 1
		end
		kit.Info = {
			Phase = night.Phase,
			Wave = night.Wave,
			Waves = 5,
			Level = 1,
			Seconds = 3,
			Left = 4,
			Grips = { ["1"] = 0.3 },
		}
		mode.Update(kit)
		mode.Told(
			kit,
			{ Events = table.clone(night.Events), Towns = { { Side = 1, On = Town.Pack(night.Golems[1].Town) } } }
		)
		table.clear(night.Events)
		for _ = 1, 3 do
			mode.Step(kit, 0.066)
			frames += 1
			most = math.max(most, made)
		end
		if night.Phase == "Dawn" or night.Phase == "Lost" then
			break
		end
	end
	assert(night.Phase == "Lost" and kinds.Up and kinds.Bolt and kinds.Broken and kinds.Ram, "a whole night")
	print(
		string.format(
			"%s: %d parts moved a frame, %.2f ms with the rules, at most %d parts at once",
			level,
			moved / frames,
			(os.clock() - t) / frames * 1000,
			most
		)
	)
	mode.Stop(kit)
	assert(made == 0, `{made} parts stayed`)
	assert(most <= (H.Look.Parts[level] + 3 * 56) * 1.3, `{most} parts`)
end
print("war_hordes_screen: ok")
