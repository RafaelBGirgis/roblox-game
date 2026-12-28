--!strict
-- Plays the colossus: whom it minds, and what it does about them. It minds who shouted, who hammers on it and who stands close.
local Shared = script.Parent.Parent.Parent
local Colossus = require(Shared.Colossus)
local CONFIG = require(Shared.Config.Modes.Siege)
local SiegeSim = require(script.Parent.SiegeSim)

local SiegeMind = {}

local ACROSS = CONFIG.Scale * Colossus.ReachMost + CONFIG.SlamRadius * 0.8 -- as far as a fist hurts somebody

type Aim = { Weight: number, X: number, Z: number, Sieger: SiegeSim.Sieger? }

local function aims(siege: SiegeSim.Siege): { Aim }
	local giant = siege.Giant
	local list: { Aim } = {}
	for _, sieger in siege.Siegers do
		if sieger.State == "Climb" and sieger.Spot then
			local weight = if SiegeSim.Height(sieger.Spot) < 0.6 then 0.5 else 1.1
			if siege.Clock - sieger.Swung < 4 then
				weight += 0.9
			end
			table.insert(list, { Weight = weight, X = sieger.X, Z = sieger.Z, Sieger = sieger })
		elseif sieger.State == "Ground" and siege.Clock > sieger.Safe then
			local away = math.sqrt((sieger.X - giant.X) ^ 2 + (sieger.Z - giant.Z) ^ 2)
			local weight = if away < ACROSS then 1.2 else 0.35
			if siege.Clock - sieger.Shouted < CONFIG.ShoutFor then
				weight += 4
			end
			table.insert(list, { Weight = weight, X = sieger.X, Z = sieger.Z, Sieger = sieger })
		end
	end
	for _, squad in siege.Squads do
		table.insert(list, { Weight = CONFIG.Bot.MindSquads, X = squad.X, Z = squad.Z })
	end
	return list
end

local function choose(siege: SiegeSim.Siege, list: { Aim }): Aim?
	local whole = 0
	for _, aim in list do
		whole += aim.Weight
	end
	local at = siege.Random() * whole
	for _, aim in list do
		at -= aim.Weight
		if at <= 0 then
			return aim
		end
	end
	return list[#list]
end

local function loudest(list: { Aim }): Aim?
	local best: Aim? = nil
	for _, aim in list do
		if not (aim.Sieger and aim.Sieger.State == "Climb") and (best == nil or aim.Weight > best.Weight) then
			best = aim
		end
	end
	return best
end

function SiegeMind.Think(siege: SiegeSim.Siege)
	local giant = siege.Giant
	if giant.Act or giant.Fell or giant.Player then
		return
	end
	local list = aims(siege)
	local ground = loudest(list)
	if ground then
		SiegeSim.Face(siege, ground.X, ground.Z)
	end
	if not SiegeSim.Free(siege) then
		return
	end
	local aim = choose(siege, list)
	if not aim then
		return
	end
	local sieger = aim.Sieger
	if sieger and sieger.State == "Climb" and sieger.Spot then
		if SiegeSim.SwatHand(siege, sieger.Spot) and siege.Random() < 0.55 and SiegeSim.Swat(siege, sieger.Id) then
			return
		end
		if siege.Clock - (giant.Shook or -math.huge) >= CONFIG.ShakeEvery then
			SiegeSim.Shake(siege)
			return
		end
		-- It has only just shaken itself: a chance to climb. Meanwhile it goes for somebody on the ground
		if ground == nil then
			return
		end
		aim = ground
	end
	local bx, bz = SiegeSim.ToBody(giant, aim.X, aim.Z)
	local away = math.sqrt(bx * bx + bz * bz) * CONFIG.Scale
	if away < CONFIG.StompWithin and SiegeSim.Stomp(siege, aim.X, aim.Z) then
		return
	end
	-- Only where the fist gets: otherwise it goes on turning and walking there
	if
		away < ACROSS
		and math.abs(math.atan2(-bx, -bz)) < Colossus.SlamAside
		and not SiegeSim.Slam(siege, aim.X, aim.Z)
	then
		SiegeSim.Roar(siege)
	end
end

return SiegeMind
