--!strict
-- One ScreenGui per part of the UI, inside the safe area, with a root frame measured in layout pixels: phones and
-- small windows are 1:1, big monitors are scaled up so nothing turns tiny.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Kit = require(script.Parent.Kit)

export type Input = "Touch" | "Gamepad" | "Keys"

export type Mount = {
	Gui: ScreenGui,
	Root: Frame,
	Scale: number,
	-- From InputObject.Position / Camera:WorldToScreenPoint to layout pixels, and back.
	ToLayout: (point: Vector2) -> Vector2,
	ToScreen: (point: Vector2) -> Vector2,
}

local Screen = {}

function Screen.Input(): Input
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Touch then
		return "Touch"
	elseif preferred == Enum.PreferredInput.Gamepad then
		return "Gamepad"
	end
	return "Keys"
end

function Screen.ScaleFor(width: number, height: number): number
	return math.clamp(math.min(width / 1400, height / 820), 1, 2.6)
end

-- `onLayout` runs at once and whenever the size, the scale or the way of playing changes.
function Screen.Mount(
	name: string,
	order: number,
	onLayout: (width: number, height: number, input: Input, mount: Mount) -> ()
): Mount
	local gui: ScreenGui = Kit.new("ScreenGui", {
		Name = name,
		DisplayOrder = order,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local root = Kit.Box({ Name = "Root", Size = UDim2.fromScale(1, 1), Parent = gui })
	local scaler = Kit.new("UIScale", { Parent = root })
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")

	local mount: Mount = {} :: any
	mount.Gui = gui
	mount.Root = root
	mount.Scale = 1
	mount.ToLayout = function(point: Vector2): Vector2
		return (point - root.AbsolutePosition) / mount.Scale
	end
	mount.ToScreen = function(point: Vector2): Vector2
		return point * mount.Scale + root.AbsolutePosition
	end

	local function update()
		local size = gui.AbsoluteSize
		if size.X < 1 or size.Y < 1 then
			return
		end
		local scale = Screen.ScaleFor(size.X, size.Y)
		mount.Scale = scale
		scaler.Scale = scale
		root.Size = UDim2.fromScale(1 / scale, 1 / scale)
		onLayout(size.X / scale, size.Y / scale, Screen.Input(), mount)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(update)
	task.defer(update)
	return mount
end

return Screen
