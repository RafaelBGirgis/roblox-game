--!strict
-- CameraController: after a teleport, turns the camera the way the character faces. The default camera keeps looking in
-- its old direction, so without this players arrive with their back to the thing they were sent to.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Remotes)

local CameraController = {}

function CameraController.Start(_self: any)
	Remotes.OnClientEvent("Facing", function(direction: Vector3)
		-- Slightly downwards, so the ground in front of the player is in view.
		local look = Vector3.new(direction.X, -0.35, direction.Z).Unit
		-- The default camera reads its own direction back each frame; hold ours for a few frames so it takes over.
		for _ = 1, 4 do
			local camera = workspace.CurrentCamera
			if camera and camera.CameraType == Enum.CameraType.Custom then
				camera.CFrame = CFrame.lookAlong(camera.CFrame.Position, look)
			end
			RunService.RenderStepped:Wait()
		end
	end)
end

return CameraController
