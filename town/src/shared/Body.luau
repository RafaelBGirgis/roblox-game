--!strict
-- Turns districts and plots (body units, see DistrictConfig) into places on a real body.
local DistrictConfig = require(script.Parent.Config.DistrictConfig)
local Types = require(script.Parent.Types)

type DistrictId = Types.DistrictId

local Body = {}

-- Studs per body unit. BodyService and NpcService set the attribute.
function Body.Scale(host: Instance): number
	local scale = host:GetAttribute("BodyScale")
	if typeof(scale) == "number" and scale > 0 then
		return scale
	end
	return 1
end

-- The body part that carries a district, once it has loaded.
function Body.Part(host: Instance, districtId: DistrictId): BasePart?
	local part = host:FindFirstChild(DistrictConfig[districtId].BodyPart)
	return if part and part:IsA("BasePart") then part else nil
end

-- Which way a plot's front door looks, in the district's space. Doors always open onto the district's street.
function Body.Facing(districtId: DistrictId, plot: number): Vector3
	local at = DistrictConfig[districtId].Plots[plot]
	if at == nil or districtId == "Back" then
		return Vector3.new(0, 0, 1)
	elseif districtId == "Chest" then
		return Vector3.new(0, 0, -1) -- out of the open chest
	elseif districtId == "Head" then
		return Vector3.new(at.X, 0, at.Z).Unit
	elseif math.abs(at.Z) > 0.2 then
		return Vector3.new(0, 0, math.sign(at.Z))
	end
	-- Middle row of a shoulder: the outer column looks away from the head, the inner one onto the lane by the neck
	return Vector3.new(math.sign(at.X), 0, 0)
end

-- From the centre of the body part to the centre of the district's ground.
function Body.DeckOffset(districtId: DistrictId, scale: number): CFrame
	return CFrame.new(DistrictConfig[districtId].Deck * scale)
end

-- From the centre of the body part to a plot's ground. The LookVector points out of the front door.
function Body.PlotOffset(districtId: DistrictId, plot: number, scale: number): CFrame
	local at = DistrictConfig[districtId].Plots[plot] or Vector3.zero
	local facing = Body.Facing(districtId, plot)
	return CFrame.new((DistrictConfig[districtId].Deck + at) * scale)
		* CFrame.Angles(0, math.atan2(-facing.X, -facing.Z), 0)
end

-- Where a plot is in the world right now; nil while the body part is missing or for a plot that does not exist.
function Body.PlotCFrame(host: Instance, districtId: DistrictId, plot: number): CFrame?
	local part = Body.Part(host, districtId)
	if part == nil or DistrictConfig[districtId].Plots[plot] == nil then
		return nil
	end
	return part.CFrame * Body.PlotOffset(districtId, plot, Body.Scale(host))
end

function Body.DeckCFrame(host: Instance, districtId: DistrictId): CFrame?
	local part = Body.Part(host, districtId)
	return if part then part.CFrame * Body.DeckOffset(districtId, Body.Scale(host)) else nil
end

return table.freeze(Body)
