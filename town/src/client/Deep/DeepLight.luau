--!strict
-- Light underground. The server keeps writing the island's sky into Lighting, for everybody; while this player is
-- below, every value is replaced on this screen again and again, and what the server wrote last is put back afterwards.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)

local BLACK = Color3.new(0, 0, 0)
local LANTERN = "DeepLantern"

local DeepLight = {}

local lighting = Lighting :: any
local wanted: { [string]: any }? = nil
local wrote: { [string]: any } = {} -- as Lighting gave it back: it keeps fewer digits
local before: { [string]: any } = {}
local air: Atmosphere? = nil

function DeepLight.Enter(level: number)
	local look: any = if level > 0 then DeepConfig.Levels[level] else DeepConfig.Camp
	wanted = {
		Ambient = look.Ambient,
		OutdoorAmbient = look.Ambient,
		-- A little light from above without shadows: under Ambient alone a boulder is one flat colour
		Brightness = 0.6,
		ClockTime = 14,
		GlobalShadows = false,
		ColorShift_Top = BLACK,
		EnvironmentDiffuseScale = 0,
		EnvironmentSpecularScale = 0,
		ExposureCompensation = 0,
		FogColor = look.Fog,
		FogStart = look.Sight * 0.2,
		FogEnd = look.Sight,
	}
	table.clear(wrote)
end

function DeepLight.Leave()
	if wanted == nil then
		return
	end
	wanted = nil
	for name, value in before do
		lighting[name] = value
	end
	table.clear(before)
	table.clear(wrote)
	if air then
		air.Parent = Lighting
		air = nil
	end
end

local function carryLantern(host: Model?)
	local root = if host then host:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local holder = root:FindFirstChild(LANTERN)
	if wanted == nil then
		if holder then
			holder:Destroy()
		end
	elseif holder == nil then
		local point = Instance.new("Attachment")
		point.Name = LANTERN
		point.Position = Vector3.new(0, root.Size.Y * 1.1, -root.Size.Z * 2)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 224, 176)
		-- Weak: the stones of a golem are pale, and lamps wash them out long before they light a wall
		light.Range = 70
		light.Brightness = 0.6
		light.Shadows = false
		light.Parent = point
		point.Parent = root
	end
end

-- Every frame, also for a moment after leaving: it takes the lantern away.
function DeepLight.Step(host: Model?)
	carryLantern(host)
	if wanted == nil then
		return
	end
	for name, value in wanted do
		local now = lighting[name]
		if now ~= wrote[name] then
			-- Not ours, so it is the server's newest
			if before[name] == nil or wrote[name] ~= nil then
				before[name] = now
			end
			lighting[name] = value
			wrote[name] = lighting[name]
		end
	end
	-- Fog does not show while there is an Atmosphere
	local sky = Lighting:FindFirstChildOfClass("Atmosphere")
	if sky then
		air = sky
		sky.Parent = nil
	end
end

return table.freeze(DeepLight)
