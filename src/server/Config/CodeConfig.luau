--!strict
-- Promo codes (server-only so players can't read them from ReplicatedStorage). Codes are matched
-- case-insensitively. Expires is a Unix time (0 = never). Each code works once per player.
export type Code = { Coins: number?, Seeds: { [string]: number }?, Expires: number }

local CodeConfig: { [string]: Code } = {
	SKYORCHARD = { Coins = 500, Seeds = { Mossling = 2 }, Expires = 0 },
	GLIDEON = { Seeds = { Cloudberry = 1 }, Expires = 0 },
	MERCHANT = { Coins = 1_000, Expires = 0 },
}

for _, code in CodeConfig do
	table.freeze(code)
end

return table.freeze(CodeConfig)
