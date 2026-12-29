--!strict
-- Roblox's own list of players, open at the top right on computers. It lies over the game's keys and takes their clicks,
-- so every screen with a key there hides it. It comes back once none of them needs the corner any more.
local StarterGui = game:GetService("StarterGui")

local PlayerList = {}

local hiddenFor: { [string]: boolean } = {}

function PlayerList.Hide(screen: string, hide: boolean)
	local before = next(hiddenFor) ~= nil
	hiddenFor[screen] = if hide then true else nil
	local now = next(hiddenFor) ~= nil
	if now ~= before then
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not now)
		end)
	end
end

return PlayerList
