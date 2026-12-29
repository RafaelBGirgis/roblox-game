--!strict
-- The small round map of a battle seen from above: the field turned like the picture, everybody as a dot, the castle's walls, and a
-- frame round what one sees. A press looks there.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local War = script.Parent
local Client = War.Parent
local Kit = require(Client:WaitForChild("Ui").Kit)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AboveMath = require(Shared.AboveMath)
local Battlefield = require(Shared.World.Battlefield)
local RealmWalls = require(Shared.Config.RealmWalls)
local FieldConfig = require(Shared.Config.FieldConfig)
local Theme = require(Client.Ui.Theme)

export type Dot = { X: number, Z: number, Size: number, Color: Color3, Ring: boolean? }

local GROUND: { [string]: Color3 } = {
	Home = Color3.fromRGB(116, 156, 72),
	Fen = Color3.fromRGB(104, 122, 78),
	Frostcrown = Color3.fromRGB(216, 226, 234),
	Downs = Color3.fromRGB(140, 164, 86),
	Rest = Color3.fromRGB(128, 148, 96),
	Elderwood = Color3.fromRGB(76, 118, 62),
	RedSteps = Color3.fromRGB(184, 120, 78),
	Shallows = Color3.fromRGB(206, 190, 138),
}

local AboveMap = {}

function AboveMap.new(parent: Instance, onLook: (x: number, z: number) -> ())
	local map = {}
	local field: Battlefield.Field? = nil
	local root = Instance.new("TextButton")
	root.Name = "SmallMap"
	root.Text = ""
	root.AutoButtonColor = false
	root.ClipsDescendants = true
	root.BackgroundColor3 = GROUND.Home
	root.Visible = false
	root.Parent = parent
	Kit.Corner(root, 999)
	local rim = Kit.Stroke(root, Theme.Shade, 4)
	rim.Name = "Rim"
	local walls = Kit.Box({ Name = "Walls", Size = UDim2.fromScale(1, 1), Parent = root })
	local dots = Kit.Box({ Name = "Dots", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = root })
	local seen: Frame = Kit.new("Frame", {
		Name = "Seen",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 3,
		Parent = root,
	})
	Kit.Stroke(seen, Color3.new(1, 1, 1), 1.5)
	local made: { any } = {}

	local function at(x: number, z: number): UDim2
		local now = field :: Battlefield.Field
		local right, down = AboveMath.OnMap(x - now.X, z - now.Z, now.Radius)
		return UDim2.fromScale(0.5 + right / 2, 0.5 + down / 2)
	end

	-- A finger or the mouse on it looks there, and goes on looking while it is held
	local function look(input: InputObject)
		local now = field
		if now == nil then
			return
		end
		local size, corner = root.AbsoluteSize, root.AbsolutePosition
		local right = ((input.Position.X - corner.X) / math.max(1, size.X) - 0.5) * 2
		local down = ((input.Position.Y - corner.Y) / math.max(1, size.Y) - 0.5) * 2
		local x, z = AboveMath.FromMap(right, down, now.Radius)
		onLook(now.X + x, now.Z + z)
	end
	local held = false
	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	root.InputBegan:Connect(function(input: InputObject)
		if isPress(input) then
			held = true
			look(input)
		end
	end)
	root.InputChanged:Connect(function(input: InputObject)
		if held then
			look(input)
		end
	end)
	root.InputEnded:Connect(function(input: InputObject)
		if isPress(input) or input.UserInputType == Enum.UserInputType.MouseMovement then
			held = false
		end
	end)

	function map.SetField(new: Battlefield.Field?)
		field = new
		root.Visible = new ~= nil
		walls:ClearAllChildren()
		if new == nil then
			return
		end
		root.BackgroundColor3 = GROUND[new.Region] or GROUND.Home
		local castle = new.Castle
		local plan: { { number } }? = if castle then RealmWalls[castle.Id] else nil
		if castle == nil or plan == nil then
			return
		end
		-- As Battlefield places them
		local function corner(index: number): (number, number)
			local point = plan[(index - 1) % #plan + 1]
			return AboveMath.OnMap(
				castle.X + point[2] * FieldConfig.Zoom - new.X,
				castle.Z - point[1] * FieldConfig.Zoom - new.Z,
				new.Radius
			)
		end
		for index = 1, #plan do
			local ax, ay = corner(index)
			local bx, by = corner(index + 1)
			Kit.new("Frame", {
				Name = "Wall",
				BorderSizePixel = 0,
				BackgroundColor3 = Theme.Shade,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5 + (ax + bx) / 4, 0.5 + (ay + by) / 4),
				Size = UDim2.new(math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) / 2, 1, 0, 3),
				Rotation = math.deg(math.atan2(by - ay, bx - ax)),
				Parent = walls,
			})
		end
	end

	function map.Set(list: { Dot })
		if field == nil then
			return
		end
		for index, dot in list do
			if made[index] == nil then
				local new: Frame = Kit.new("Frame", {
					Name = "Dot",
					BorderSizePixel = 0,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Parent = dots,
				})
				Kit.Corner(new, 999)
				Kit.Stroke(new, Theme.Shade, 1)
				made[index] = new
			end
			local frame: Frame = made[index]
			frame.Visible = true
			frame.Position = at(dot.X, dot.Z)
			frame.Size = UDim2.fromOffset(dot.Size, dot.Size)
			frame.BackgroundColor3 = if dot.Ring then Color3.new(1, 1, 1) else dot.Color
		end
		for index = #list + 1, #made do
			made[index].Visible = false
		end
	end

	function map.SetAim(aim: AboveMath.Aim, view: Vector2)
		local now = field
		if now then
			local wide, high = AboveMath.Seen(aim.Far, view.X, view.Y, now.Radius)
			seen.Position = at(aim.X, aim.Z)
			seen.Size = UDim2.fromScale(wide, high)
		end
	end

	function map.Apply(rect: { X: number, Y: number, W: number, H: number })
		root.Position = UDim2.fromOffset(rect.X, rect.Y)
		root.Size = UDim2.fromOffset(rect.W, rect.H)
	end
	return map
end

return table.freeze(AboveMap)
