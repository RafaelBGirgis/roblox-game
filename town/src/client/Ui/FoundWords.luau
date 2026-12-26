--!strict
-- What the card says when something of the town book is found: a hidden place, a waystone, or a rune that a deed of
-- Giants' Rest wakes (RuneConfig, kept as a found place). Pure, so it is tested outside Roblox.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DiscoveryConfig = require(Shared.Config.DiscoveryConfig)
local Icons = require(script.Parent.Icons)
local RuneConfig = require(Shared.Config.RuneConfig)
local Theme = require(script.Parent.Theme)

export type Found = { Over: string, Title: string, Sub: string, Icon: string, Color: Color3 }

local FoundWords = {}

local runes: { [string]: RuneConfig.Rune } = {}
for _, rune in RuneConfig do
	runes[rune.Discovery] = rune
end

-- "6%", from the rune's Share
function FoundWords.Percent(rune: RuneConfig.Rune): string
	return `{math.floor(rune.Share * 100 + 0.5)}%`
end

-- What a rune gives, with its number taken from its Share whatever its text says. A rune that is not ready gives only
-- its glowing mark, and nothing more is promised.
function FoundWords.Gives(rune: RuneConfig.Rune): string?
	if not rune.Ready then
		return nil
	end
	local percent = FoundWords.Percent(rune)
	local text = string.gsub(rune.Text, "%d+%.?%d*%%", (string.gsub(percent, "%%", "%%%%")))
	return text
end

-- The rune that is kept under this id of DiscoveryConfig, if it is one.
function FoundWords.Rune(id: string): RuneConfig.Rune?
	return runes[id]
end

-- The card for a found place. nil for an id this client does not know.
function FoundWords.Discovery(id: string): Found?
	local place = DiscoveryConfig[id]
	if place == nil then
		return nil
	end
	local icon = if Icons.Exists(id) then id else "Places"
	local rune = runes[id]
	if rune then
		return {
			Over = "A rune wakes!",
			Title = rune.Name,
			Sub = FoundWords.Gives(rune) or place.Story,
			Icon = icon,
			Color = rune.Color:Lerp(Theme.Shade, 0.6),
		}
	end
	return {
		Over = "New place on your map!",
		Title = place.Name,
		Sub = place.Story,
		Icon = icon,
		Color = Theme.Sky:Lerp(Theme.Shade, 0.25),
	}
end

return FoundWords
