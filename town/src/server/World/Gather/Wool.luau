--!strict
-- Where wool can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local DownsThings = require(World.Places.DownsThings)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local rgb = Color3.fromRGB
local HOME = "WorldHome"
local GRASS = rgb(166, 206, 96)
local PALE = rgb(255, 244, 224)
local WOOL = rgb(255, 252, 240)

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local radius = WorldConfig.GatherRadius
	Models.Place(folder, "WorldRedSteps", "Patch", CFrame.new(at), Vector3.new(radius / 12, 0.6, radius / 12), {
		Name = "Floor",
		Tint = GRASS,
	})
	-- A fence around it, with a gap that is wide enough for a golem
	local count = 13
	local step = math.pi * 2 / 16
	local start = dice.Range(0, 6)
	local function post(index: number): Vector3
		local angle = start + index * step
		return at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 38.6
	end
	for index = 0, count - 1 do
		local from, to = post(index), post(index + 1)
		Models.Place(
			folder,
			HOME,
			"Fence",
			CFrame.lookAt(from, to),
			Vector3.new(1.4, 1.4, (to - from).Magnitude / 13),
			{ Tint = PALE }
		)
	end
	Models.Place(folder, HOME, "FencePost", CFrame.new(post(count)), 1.4, { Tint = PALE })
	for index = 1, 7 do
		local angle, out = index * 2.4, 5 + index * 3
		local foot = at + Vector3.new(math.cos(angle) * out, 0.3, math.sin(angle) * out)
		DownsThings.Sheep(folder, CFrame.new(foot) * CFrame.Angles(0, dice.Range(0, 6), 0), dice.Range(1.7, 2.5), dice)
	end
	-- Sacks full to bursting, a basket, and wool that did not fit in
	local heap = CFrame.new(at) * CFrame.Angles(0, dice.Range(0, 6), 0) * CFrame.new(0, 0.2, -28)
	for index, spot in { { -5, 0, 3.2 }, { 1.6, -1, 3.8 }, { 7.4, 1.4, 2.8 } } do
		local sack = heap * CFrame.new(spot[1], 0, spot[2]) * CFrame.Angles(0, index, (index - 2) * 0.08)
		Models.Place(folder, "WorldDowns", "WoolSack", sack, spot[3] / 3.1, { Shadow = true })
	end
	Models.Place(folder, HOME, "Basket", heap * CFrame.new(8, 0, 7), 1.5)
	for index, spot in { { -2, 1.6, -6, 0.62 }, { 8, 4.6, 7, 0.6 } } do
		local tuft = heap * CFrame.new(spot[1], spot[2], spot[3]) * CFrame.Angles(0, index * 2, 0)
		Models.Place(folder, "WorldFrostcrown", "Puff", tuft, spot[4], { Name = "Wool", Tint = WOOL })
	end
end
