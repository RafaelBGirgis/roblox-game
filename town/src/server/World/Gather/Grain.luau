--!strict
-- Where grain can be picked up by hand (WorldConfig.GatherRadius): a round field on the Windy Downs that is being reaped.
-- The wheat still stands along its rim, in the middle the sheaves are set up to dry.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local DownsThings = require(World.Places.DownsThings)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	-- Rows across the wind; the middle of the lee side is cut
	local side = Vector3.new(-DownsThings.Breath.Z, 0, DownsThings.Breath.X)
	local count = 0
	for along = -2, 2 do
		for across = -1, 1 do
			local out = side * across * DownsThings.Wheat.X + DownsThings.Breath * along * DownsThings.Wheat.Y
			local cut = across == 0 and along > -2 or across == 1 and along >= 1
			if not cut and out.Magnitude < 37 then
				count += 1
				DownsThings.WheatAt(folder, at.X + out.X, at.Z + out.Z, count)
			end
		end
	end
	for index = 1, 9 do
		local angle, out = index * 2.4, 4.6 * math.sqrt(index)
		local foot = at + DownsThings.Breath * 9 + Vector3.new(math.cos(angle) * out, 0, math.sin(angle) * out * 1.5)
		Models.Place(
			folder,
			DownsThings.Set,
			"Stook",
			CFrame.new(foot) * CFrame.Angles(0, dice.Range(0, 3), 0),
			dice.Range(1.2, 1.45),
			{ Shadow = true }
		)
	end
	local cart = at + DownsThings.Breath * 31 - side * -9
	Models.Place(folder, DownsThings.Set, "Cart", CFrame.lookAt(cart, cart + side), 1.2, { Shadow = true })
	DownsThings.Stand(folder, "Reaper", at.X + 3, at.Z - 9, 0.5)
	DownsThings.Stand(folder, "Reaper", at.X + 12, at.Z - 4, 0.9)
	DownsThings.Stand(folder, "Weaver", at.X - 6, at.Z + 24, 2.6)
end
