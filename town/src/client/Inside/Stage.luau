--!strict
-- The stage a hero walks on (HERO.md, "The idea in one line"): a model with the body parts of a golem that stands upright,
-- unseen and anchored, Inside.Scale times as big as a body. City/CityRenderer and City/CityPeople draw the player's own
-- kingdom on it as on any golem, only big. Made on the player's own machine; nobody else has it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GolemShape = require(Shared.Config.GolemShape)
local Inside = require(Shared.Inside)

local Stage = {
	Attribute = "Stage", -- true on the host: the camera stands in its grids, not before them
}

local function hold(model: Model, name: string, at: Vector3, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = CFrame.new(at)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = model
	return part
end

-- `origin` is Inside.Origin of the player's slot
function Stage.Build(origin: Vector3, townId: number): Model
	local model = Instance.new("Model")
	model.Name = "InsideStage"
	local frames = Inside.PartFrames()
	for _, joint in GolemShape.Joints do
		local at = frames[joint.Part]
		if at then
			-- Small: nothing reads their size, and nothing should meet them
			hold(model, joint.Part, origin + at, Vector3.one * 4)
		end
	end
	model.PrimaryPart = hold(model, "HumanoidRootPart", origin, Vector3.one * 4)
	model:SetAttribute("BodyScale", Inside.Scale)
	model:SetAttribute(Stage.Attribute, true)
	model:SetAttribute("StageOf", townId)
	model.Parent = workspace
	return model
end

return table.freeze(Stage)
