--!strict
-- The way down to the Deep, on the meadow: the head of a giant who sleeps up to his chin in the ground. His open mouth is the
-- mine, with timber props, lanterns that can be seen from where new golems wake up, and rails that run out of the dark.
-- One model (WorldMarks/MineMouth); only the rock around the mouth is solid.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DeepConfig = require(ReplicatedStorage.Shared.Config.DeepConfig)
local Meshes = require(ReplicatedStorage.Shared.Meshes)
local Models = require(ReplicatedStorage.Shared.Models)
local Kit = require(script.Parent.Kit)

local rgb = Color3.fromRGB
local ROCK, LAMP = rgb(184, 168, 138), rgb(255, 204, 112)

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
	-- Nothing to see behind the steps
	local dark = box(0, 14, 21.6, Vector3.new(27, 30, 2), rgb(14, 12, 20), { Transparency = 1 })
	-- Only once the rock stands around it: alone it is a black square in the meadow
	Meshes.When("WorldMarks", function()
		dark.Transparency = 0
	end)

	for _, side in { -1, 1 } do
		local lamp = box(side * 13.4, 22.7, -11.2, Vector3.one, LAMP, { Name = "Lamp", Transparency = 1 })
		local light = Instance.new("PointLight")
		light.Color = LAMP
		light.Range = 40
		light.Brightness = 1.4
		light.Parent = lamp
	end
end

return table.freeze(DeepDoor)
