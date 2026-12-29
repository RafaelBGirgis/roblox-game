--!strict
-- The sky over a battlefield (WAR.md): always a good hour for a fight, or a night with stars that is bright enough, whatever time it
-- is in the overworld. The server goes on writing the hour into Lighting for everybody; on this screen every value is replaced while
-- one is there, and what the server wrote last is put back afterwards. MoodController steps it.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Battlefield = require(Shared.World.Battlefield)
local FieldConfig = require(Shared.Config.FieldConfig)

local DAWN = 6 -- seconds from night to day

local FieldSky = {}

local lighting = Lighting :: any
local inside = false
local day = 1 -- 0 at night
local wrote: { [string]: any } = {} -- as Lighting gave it back: it keeps fewer digits
local before: { [string]: any } = {}
local ground: { [Enum.Material]: Color3 } = {} -- as the overworld has it, while a battle seen from above has brighter land

-- Whose air it is, while this player is on a battlefield
function FieldSky.Region(): string?
	local region = workspace:GetAttribute("BattleRegion")
	local character = (Players.LocalPlayer :: Player).Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if type(region) == "string" and root and root:IsA("BasePart") and root.Position.Y < 900 then
		return if Battlefield.IsThere(root.Position.X, root.Position.Z) then region else nil
	end
	return nil
end

-- Whether it is one that is seen from above
function FieldSky.IsAbove(): boolean
	return workspace:GetAttribute("BattleAbove") == true and FieldSky.Region() ~= nil
end

-- Whether it is night where this player is
function FieldSky.IsNight(): boolean
	return workspace:GetAttribute(if FieldSky.Region() then "BattleNight" else "IsNight") == true
end

-- Every player's own terrain has colours of its own
local function paint(on: boolean)
	local terrain = workspace.Terrain
	if on and next(ground) == nil then
		for name, color in FieldConfig.Above.Ground :: { [string]: Color3 } do
			local material = (Enum.Material :: any)[name]
			ground[material] = terrain:GetMaterialColor(material)
			terrain:SetMaterialColor(material, color)
		end
	elseif not on and next(ground) ~= nil then
		for material, color in ground do
			terrain:SetMaterialColor(material, color)
		end
		table.clear(ground)
	end
end

local function leave()
	for name, value in before do
		lighting[name] = value
	end
	table.clear(before)
	table.clear(wrote)
end

function FieldSky.Step(dt: number)
	local there = FieldSky.Region() ~= nil
	paint(FieldSky.IsAbove())
	if not there then
		if inside then
			inside = false
			leave()
		end
		return
	end
	local goal = if workspace:GetAttribute("BattleNight") == true then 0 else 1
	if not inside then
		inside, day = true, goal
	end
	day = if day < goal then math.min(goal, day + dt / DAWN) else math.max(goal, day - dt / DAWN)
	local sky = FieldConfig.Sky
	for name, bright in sky.Day :: { [string]: any } do
		local dark = (sky.Night :: { [string]: any })[name]
		local value = if type(bright) == "number" then dark + (bright - dark) * day else dark:Lerp(bright, day)
		local now = lighting[name]
		if now ~= wrote[name] then
			before[name] = now -- the server's newest
		end
		lighting[name] = value
		wrote[name] = lighting[name]
	end
end

return table.freeze(FieldSky)
