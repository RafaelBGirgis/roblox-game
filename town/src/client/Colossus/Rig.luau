--!strict
-- A golem of any size that is drawn on this client only, moved by the frames of Shared/Colossus. No Humanoid, no physics, no
-- collision, and no TownHost tag, so nothing else in the game takes it for a player's golem.
--
--     local rig = Rig.new(parent, "Slate", 40, 7)
--     rig.Set(Colossus.Place(frames, CFrame.new(ground) * turn, rig.Scale))      every frame
--     rig.Wear("UpperTorso", part, CFrame.new(0, 1.4, 0))    an extra on a body part, offset in body units
--     rig.Parts.LeftHand                                     the invisible parts, to hang effects on
--     rig.Destroy()
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Colossus = require(Shared.Colossus)
local Golem = require(Shared.Golem)
local GolemConfig = require(Shared.Config.GolemConfig)
local GolemShape = require(Shared.Config.GolemShape)

local Settings = require(script.Parent.Parent:WaitForChild("Ui").Settings)

export type Rig = {
	Model: Model,
	Scale: number,
	Parts: { [string]: BasePart },
	Set: (frames: Colossus.Frames) -> (),
	Wear: (part: string, thing: BasePart, offset: CFrame) -> (),
	Eyes: (lids: number, frown: number, color: Color3?) -> (), -- lids 0 open .. 1 shut; frown in degrees
	Destroy: () -> (),
}

local Rig = {}

-- `kind`: a key of GolemConfig.Kinds. Its meshes must have been asked for on the server (Rig.Sets), until they are there
-- it is made of plain stones.
function Rig.new(parent: Instance, kind: string, scale: number, seed: number): Rig
	local model = Instance.new("Model")
	model.Name = "Colossus"
	local parts: { [string]: BasePart } = {}
	local order: { string } = {}
	local list: { BasePart } = {}
	local frames = Golem.Frames()
	for _, joint in GolemShape.Joints do
		local part = Instance.new("Part")
		part.Name = joint.Part
		part.Size = joint.Size * scale
		part.CFrame = frames[joint.Part].Rotation + frames[joint.Part].Position * scale
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = false
		part.Parent = model
		parts[joint.Part] = part
		table.insert(order, joint.Part)
		table.insert(list, part)
	end
	model.PrimaryPart = parts.UpperTorso
	model:SetAttribute("BodyScale", scale)
	model:SetAttribute("ChestDoor", GolemConfig.DoorShut)
	model.Parent = parent

	local alive = true
	local shell: Instance? = nil
	local lids, frown, eyeColor = 0, 0, nil :: Color3?
	local light: boolean? = nil

	local function showEyes()
		local on = shell
		if on == nil then
			return
		end
		Golem.SetLids(on, scale, lids, frown)
		local color = eyeColor
		if color == nil then
			return
		end
		for _, name in { "EyeLeft", "EyeRight" } do
			local eye = on:FindFirstChild(name)
			if eye and eye:IsA("BasePart") then
				eye.Color = color
			end
		end
	end

	local function dress(): boolean
		local folder = Golem.Dress(model, scale, kind, seed)
		shell, light = folder, nil
		Golem.SetDoors(Golem.Doors(folder), scale, 0)
		showEyes()
		return folder:GetAttribute(Golem.Sculpted) == true
	end
	if not dress() then
		Golem.WhenSculpted(kind, function()
			if alive then
				dress()
			end
		end)
	end

	local places: { CFrame } = {}
	local rig: Rig = {
		Model = model,
		Scale = scale,
		Parts = parts,
		Set = function(new: Colossus.Frames)
			for index, name in order do
				places[index] = new[name]
			end
			workspace:BulkMoveTo(list, places, Enum.BulkMoveMode.FireCFrameChanged)
			-- The full shape only where the picture's quality allows it, see GolemController
			local camera = workspace.CurrentCamera
			local on = shell
			if camera and on and on:GetAttribute(Golem.Sculpted) == true then
				local far = (camera.CFrame.Position - new.UpperTorso.Position).Magnitude
				local wants, shade = Golem.Wears(Settings.Level(), far, scale, light ~= false, true)
				if wants ~= light and Golem.Wear(on, kind, wants) then
					light = wants
					Golem.Shade(on, shade)
				end
			end
		end,
		Wear = function(name: string, thing: BasePart, offset: CFrame)
			local holder = parts[name]
			local at = offset.Rotation + offset.Position * scale
			thing.Anchored = false
			thing.Massless = true
			thing.CanCollide, thing.CanQuery, thing.CanTouch = false, false, false
			thing.CFrame = holder.CFrame * at
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0 = holder, thing, at
			weld.Parent = thing
			thing.Parent = model
		end,
		Eyes = function(newLids: number, newFrown: number, color: Color3?)
			if newLids == lids and newFrown == frown and color == eyeColor then
				return
			end
			lids, frown, eyeColor = newLids, newFrown, color
			showEyes()
		end,
		Destroy = function()
			alive = false
			model:Destroy()
		end,
	}
	return rig
end

-- The mesh sets of a kind: the server asks for them with Meshes.Want before anybody needs the golem
function Rig.Sets(kind: string): { string }
	local set = GolemConfig.Sculpted[kind]
	return if set then { set .. "Light", set } else {}
end

return Rig
