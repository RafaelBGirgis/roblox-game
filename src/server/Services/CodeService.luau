--!strict
-- CodeService: redeem promo codes (RedeemCode remote). Codes live in ServerScriptService only.
-- Tightly rate limited (see RemoteConfig) so codes can't be brute-forced.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SeedConfig = require(Shared.Config.SeedConfig)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local Validate = require(Shared.Util.Validate)
local CodeConfig = require(script.Parent.Parent.Config.CodeConfig)

local CodeService = {}

local DataService: any
local FunnelService: any

local function redeem(player: Player, raw: string)
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil then
		return
	end
	local code = string.upper((string.gsub(raw, "%s", "")))
	local def = CodeConfig[code]
	if def == nil or (def.Expires > 0 and os.time() > def.Expires) then
		Remotes.FireClient("Notify", player, "That code isn't valid.", "Bad")
		return
	end
	if data.RedeemedCodes[code] then
		Remotes.FireClient("Notify", player, "You already used that code.", "Bad")
		return
	end
	data.RedeemedCodes[code] = true
	local parts = {}
	if def.Coins then
		DataService:AddCoins(player, def.Coins)
		table.insert(parts, `{Format.Number(def.Coins)} coins`)
		if FunnelService then
			FunnelService:Economy(player, "Source", def.Coins, "Gameplay", `Code_{code}`)
		end
	end
	if def.Seeds then
		for seedId, count in def.Seeds do
			if SeedConfig.ById[seedId] then
				data.Seeds[seedId] = (data.Seeds[seedId] or 0) + count
				table.insert(
					parts,
					`{count} {SeedConfig.ById[seedId].DisplayName} seed{if count == 1 then "" else "s"}`
				)
			end
		end
	end
	DataService:MarkDirty(player)
	Remotes.FireClient("Notify", player, `Code redeemed: {table.concat(parts, " + ")}!`, "Good")
	Remotes.FireClient("Effect", player, "LevelUp")
end

function CodeService.Init(_self: any, services: any)
	DataService = services.DataService
	FunnelService = services.FunnelService
end

function CodeService.Start(_self: any)
	Remotes.OnServerEvent("RedeemCode", function(player: Player, code: unknown)
		if Validate.String(code, 24) then
			redeem(player, code :: string)
		end
	end)
end

return CodeService
