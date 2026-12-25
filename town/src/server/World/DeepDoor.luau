--!strict
-- The way down to the Deep, on the meadow: the head of a giant who sleeps up to his chin in the ground. His open mouth is the
-- mine: timber props, two dim lamps, a way that goes back into the dark, and rails that run out of it.
-- One model (WorldMarks/MineMouth); only the rock around the mouth is solid.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DeepConfig = require(ReplicatedStorage.Shared.Config.DeepConfig)
local Models = require(ReplicatedStorage.Shared.Models)
local Kit = require(script.Parent.Kit)

local rgb = Color3.fromRGB
local ROCK, LAMP = rgb(143, 136, 120), rgb(236, 168, 88)

local DeepDoor = {}

function DeepDoor.Build(parent: Instance)
	local folder = Kit.Folder(parent, "DeepDoor")
	local at = DeepConfig.Door.Position
	-- Its mouth looks at the middle of the meadow
	local base = CFrame.new(at) * CFrame.Angles(0, math.atan2(at.X, at.Z), 0)
	local function box(x: number, y: number, z: number, size: Vector3, color: Color3, props: Kit.Props?, turn: CFrame?)
		return Kit.Box(folder, base * CFrame.new(x, y, z) * (turn or CFrame.identity), size, color, props)
	end
	-- The model's mouth is 13 behind its foot, like the old horseshoe of rocks
	Models.Place(folder, "WorldMarks", "MineMouth", base * CFrame.new(0, 0, 1), 1, { Shadow = true, Name = "Mouth" })

	-- A horseshoe around the dark
	local solid: Kit.Props = { Collide = true, Transparency = 1 }
	box(-21, 16, 13, Vector3.new(15, 34, 28), ROCK, solid)
	box(21, 15, 13, Vector3.new(15, 32, 28), ROCK, solid)
	box(0, 40, 13, Vector3.new(52, 18, 28), ROCK, solid)
	box(0, 16, 27, Vector3.new(40, 34, 9), ROCK, solid)
	-- The two small lamps of the model, the second far in: they show the timber and leave the end of the way dark
	for _, place in { Vector3.new(-8.6, 21, -2.6), Vector3.new(6.4, 17.7, 11.5) } do
		local lamp = box(place.X, place.Y, place.Z, Vector3.one, LAMP, { Name = "Lamp", Transparency = 1 })
		local light = Instance.new("PointLight")
		light.Color = LAMP
		light.Range = 20
		light.Brightness = 0.8
		light.Parent = lamp
	end
end

return table.freeze(DeepDoor)
