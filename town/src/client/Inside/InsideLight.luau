--!strict
-- The light under the stone (HERO.md, CAVERNS.md, "Light"), while the player walks through a cave or cavern on the stage: no
-- sun, no sky and no haze of the island, only the heart, the lamps and a dim cool light, with the dark closing over it.
-- As in the Deep (Deep/DeepLight) the server keeps writing the island's time of day into Lighting for everybody. Here every
-- value is replaced on this screen only, and what the server wrote last is put back when the hero comes out or steps onto
-- a deck, which has the island's sky.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InsideConfig = require(Shared.Config.InsideConfig)

local LOOK = InsideConfig.Light
local BLACK = Color3.new(0, 0, 0)

local InsideLight = {}

local lighting = Lighting :: any
local on = false
local wanted: { [string]: any } = {}
local wrote: { [string]: any } = {} -- as Lighting gave it back: it keeps fewer digits
local before: { [string]: any } = {} -- the server's newest
local away: { Instance } = {} -- the island's Atmosphere and Sky, while they are out of Lighting
local dark: Sky? = nil
local vault: Folder? = nil
local vaultAt = Vector3.zero

local function enter(above: boolean)
	on = true
	local fog = if above then LOOK.Above else LOOK.Foot
	wanted = {
		Ambient = LOOK.Ambient,
		OutdoorAmbient = LOOK.Ambient,
		Brightness = 0,
		ClockTime = 0,
		ColorShift_Top = BLACK,
		EnvironmentDiffuseScale = 0,
		EnvironmentSpecularScale = 0,
		ExposureCompensation = LOOK.Exposure,
		FogColor = LOOK.Dark,
		FogStart = fog.Start,
		FogEnd = fog.End,
	}
	table.clear(wrote)
	table.clear(before)
end

-- A dark box round the cavern, in the colour the fog ends in: there is no sky to see over the rock
local function holdVault(middle: Vector3)
	local folder = vault
	if folder and vaultAt == middle then
		return
	elseif folder then
		folder:Destroy()
	end
	local fresh = Instance.new("Folder")
	fresh.Name = "InsideVault"
	local far, thick = LOOK.Vault, 4
	for _, way in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
		for _, side in { -1, 1 } do
			local part = Instance.new("Part")
			part.Name = "Dark"
			part.Size = (Vector3.one - way) * far * 2 + way * thick
			part.CFrame = CFrame.new(middle + way * side * far)
			part.Color = LOOK.Dark
			part.Material = Enum.Material.SmoothPlastic
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
			part.Parent = fresh
		end
	end
	fresh.Parent = workspace
	vault, vaultAt = fresh, middle
end

function InsideLight.Leave()
	if not on then
		return
	end
	on = false
	for name, value in before do
		lighting[name] = value
	end
	table.clear(before)
	table.clear(wrote)
	if dark then
		dark:Destroy()
		dark = nil
	end
	for _, thing in away do
		thing.Parent = Lighting
	end
	table.clear(away)
	if vault then
		vault:Destroy()
		vault = nil
	end
end

-- Every frame in a cave or cavern: `middle` is that of its floor in the world, `above` whether it is seen from above.
function InsideLight.Step(dt: number, middle: Vector3, above: boolean)
	if not on then
		enter(above)
	end
	local fog = if above then LOOK.Above else LOOK.Foot
	local share = 1 - math.exp(-dt * LOOK.Glide)
	for name, goal in { FogStart = fog.Start, FogEnd = fog.End } :: { [string]: number } do
		local now: number = wanted[name]
		if now ~= goal then
			local nearer = now + (goal - now) * share
			wanted[name] = if math.abs(goal - nearer) < 1 then goal else nearer
			if wrote[name] ~= nil then
				lighting[name] = wanted[name]
				wrote[name] = lighting[name]
			end
		end
	end
	for name, value in wanted do
		local now = lighting[name]
		if now ~= wrote[name] then
			before[name] = now -- not ours, so it is the server's newest
			lighting[name] = value
			wrote[name] = lighting[name]
		end
	end
	-- Fog does not show while there is an Atmosphere, and the sky would show over the rock
	for _, thing in Lighting:GetChildren() do
		if (thing:IsA("Atmosphere") or thing:IsA("Sky")) and thing ~= dark then
			table.insert(away, thing)
			thing.Parent = nil
		end
	end
	if dark == nil then
		local sky = Instance.new("Sky")
		sky.Name = "InsideDark"
		sky.StarCount = 0
		sky.CelestialBodiesShown = false
		sky.Parent = Lighting
		dark = sky
	end
	holdVault(middle)
end

function InsideLight.IsOn(): boolean
	return on
end

return table.freeze(InsideLight)
