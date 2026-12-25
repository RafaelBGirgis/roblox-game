--!strict
-- In Studio only: writes to the output, and so to Studio's log file, how smoothly the game runs. Nothing is shown to the player.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local Settings = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("Settings"))
local PaceConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.PaceConfig)

local PaceController = {}

local function count(name: string): number
	local ok, value = pcall(function(): any
		return (Stats :: any)[name]
	end)
	return if ok and type(value) == "number" then value else -1
end

function PaceController:Start()
	if not RunService:IsStudio() then
		return
	end
	local frames, seconds, worst, slow = 0, 0, 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		frames += 1
		seconds += dt
		worst = math.max(worst, dt)
		if dt > PaceConfig.Slow then
			slow += 1
		end
	end)
	local began = os.clock()
	while true do
		task.wait(if os.clock() - began < PaceConfig.Start then PaceConfig.Often else PaceConfig.Seldom)
		if seconds > 0 then
			print(
				string.format(
					"[Pace] %d s: %.0f fps, worst %.0f ms, %d slow, render %.1f ms, gpu %.1f ms, %s, %.0f k triangles, %.0f k shadow, %.0f draws, %.0f MB",
					os.clock() - began,
					frames / seconds,
					worst * 1000,
					slow,
					count("RenderCPUFrameTime") * 1000,
					count("RenderGPUFrameTime") * 1000,
					Settings.Level(),
					count("SceneTriangleCount") / 1000,
					count("ShadowsTriangleCount") / 1000,
					count("SceneDrawcallCount"),
					Stats:GetTotalMemoryUsageMb()
				)
			)
		end
		frames, seconds, worst, slow = 0, 0, 0, 0
	end
end

return PaceController
