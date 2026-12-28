--!strict
-- A forest as high as the giant himself: the crowns between the camera and him, or between the camera and this player's
-- golem, are see-through on this player's screen. Trunks stay, and the server's trees are left as they are.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GiantsConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.Modes.Giants)

export type Trees = {
	Step: (dt: number, him: Vector3, mine: Vector3?) -> (),
	Destroy: () -> (),
}

local VEIL = GiantsConfig.Show.Veil

local Trees = {}

-- Whether a ball there is in the way from `eye` to `goal`
local function isBetween(eye: Vector3, goal: Vector3, at: Vector3, radius: number): boolean
	local way = goal - eye
	local far = way:Dot(way)
	local along = if far > 0 then math.clamp((at - eye):Dot(way) / far, 0, 1) else 0
	return (eye + way * along - at).Magnitude < radius
end

-- The crowns that are there now: they stream in and out, and meshes take the place of plain shapes
local function crownsOf(giant: GiantsConfig.Giant): { BasePart }
	local found: { BasePart } = {}
	local island = workspace:FindFirstChild("Island")
	local region = island and island:FindFirstChild(giant.Region)
	local woods = region and region:FindFirstChild("Woods")
	if woods then
		for _, part in woods:GetDescendants() do
			if part:IsA("BasePart") and string.sub(part.Name, 1, 5) == "Crown" then
				table.insert(found, part)
			end
		end
	end
	return found
end

function Trees.new(giant: GiantsConfig.Giant): Trees
	local faded: { [BasePart]: number } = {} -- how far, 0 to 1
	local since = math.huge

	return {
		Step = function(dt: number, him: Vector3, mine: Vector3?)
			since += dt
			local camera = workspace.CurrentCamera
			if not giant.Forest or camera == nil or since < VEIL.Every then
				return
			end
			since = 0
			local eye = camera.CFrame.Position
			for _, crown in crownsOf(giant) do
				local radius = math.max(crown.Size.X, crown.Size.Z) / 2 + VEIL.Room
				local at = crown.Position
				local isInWay = isBetween(eye, him, at, radius) or (mine ~= nil and isBetween(eye, mine, at, radius))
				local was = faded[crown] or 0
				local share = math.clamp(was + (if isInWay then VEIL.Step else -VEIL.Step), 0, 1)
				if share ~= was then
					crown.LocalTransparencyModifier = share * VEIL.Clear
					if share > 0 then
						faded[crown] = share
					else
						faded[crown] = nil
					end
				end
			end
			for crown in faded do
				if crown.Parent == nil then
					faded[crown] = nil
				end
			end
		end,
		Destroy = function()
			for crown in faded do
				crown.LocalTransparencyModifier = 0
			end
			table.clear(faded)
		end,
	}
end

return Trees
