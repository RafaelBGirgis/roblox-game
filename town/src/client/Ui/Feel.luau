--!strict
-- Rumble in the hands. Off together with screen shake.
local GuiService = game:GetService("GuiService")

local Settings = require(script.Parent.Settings)

local effects: { [string]: HapticEffect } = {}

local TYPES: { [string]: Enum.HapticEffectType } = {
	Dig = Enum.HapticEffectType.UIHover,
	Tap = Enum.HapticEffectType.UIClick,
	Place = Enum.HapticEffectType.UINotification,
	Quake = Enum.HapticEffectType.GameplayCollision,
}

local Feel = {}

-- "Dig", "Tap", "Place" or "Quake". Phones without a motor simply do nothing.
function Feel.Buzz(name: string)
	if not Settings.Get("Shake") or GuiService.ReducedMotionEnabled then
		return
	end
	local effect = effects[name]
	if effect == nil then
		local kind = TYPES[name]
		if kind == nil then
			return
		end
		effect = Instance.new("HapticEffect")
		effect.Name = "Town" .. name
		effect.Type = kind
		effect.Parent = workspace
		effects[name] = effect
	end
	effect:Play()
end

return Feel
