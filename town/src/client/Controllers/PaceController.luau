--!strict
-- Writes to the output, and so to the log file, how smoothly the game runs: in Studio, and in the Roblox app for the owner of the
-- game, because Studio is server and player in one and says little about the real thing. Nothing is shown to the player.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local Settings = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("Settings"))
local PaceConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.PaceConfig)

local PaceController = {}

-- How many shapes came into the world or onto a card for the first time since the last line, by set: on Windows that is
-- what costs (client/Town/Reveal). A golem that changes between its full and its light meshes is not seen here.
local known: { [string]: boolean } = {}
local fresh: { [string]: number } = {}

local function see(item: Instance)
	if item:IsA("MeshPart") then
		local set = item:GetAttribute("MeshSet")
		if typeof(set) == "string" then
			local shape = `{set}/{tostring(item.MeshSize)}` -- parts are renamed, their mesh is not
			if not known[shape] then
				known[shape] = true
				fresh[set] = (fresh[set] or 0) + 1
			end
		end
	end
end

local function newShapes(): string
	local list: { string } = {}
	for set, number in fresh do
		table.insert(list, `{number} {set}`)
	end
	table.clear(fresh)
	table.sort(list)
	return if #list == 0 then "" else ", new shapes: " .. table.concat(list, ", ")
end

local function count(name: string): number
	local ok, value = pcall(function(): any
		return (Stats :: any)[name]
	end)
	return if ok and type(value) == "number" then value else -1
end

-- Other players never get this far
local function mayWatch(): boolean
	local player = Players.LocalPlayer :: Player
	return RunService:IsStudio() or (game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId)
end

function PaceController:Start()
	if not mayWatch() then
		return
	end
	local frames, seconds, worst, slow, render = 0, 0, 0, 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		frames += 1
		seconds += dt
		render += math.max(0, count("RenderCPUFrameTime"))
		worst = math.max(worst, dt)
		if dt > PaceConfig.Slow then
			slow += 1
		end
	end)
	for _, root in { workspace :: Instance, (Players.LocalPlayer :: Player):WaitForChild("PlayerGui") } do
		root.DescendantAdded:Connect(see)
		for _, item in root:GetDescendants() do
			see(item)
		end
	end
	local began = os.clock()
	while true do
		task.wait(if os.clock() - began < PaceConfig.Start then PaceConfig.Often else PaceConfig.Seldom)
		if seconds > 0 then
			print(
				string.format(
					"[Pace] %d s: %.0f fps, worst %.0f ms, %d slow, render %.1f ms, gpu %.1f ms, %s, %.0f k triangles, %.0f k shadow, %.0f draws, %.0f MB%s",
					os.clock() - began,
					frames / seconds,
					worst * 1000,
					slow,
					render / frames * 1000,
					count("RenderGPUFrameTime") * 1000,
					Settings.Level(),
					count("SceneTriangleCount") / 1000,
					count("ShadowsTriangleCount") / 1000,
					count("SceneDrawcallCount"),
					Stats:GetTotalMemoryUsageMb(),
					newShapes()
				)
			)
		end
		frames, seconds, worst, slow, render = 0, 0, 0, 0, 0
	end
end

return PaceController
