--!strict
-- What a new player's save looks like. Add the game's own fields here.
-- Missing fields are filled in when an older save loads. An empty table means "belongs to the player" and is never
-- refilled, so don't give such a table default entries.
export type Daily = { LastDay: number, Streak: number, Days: number }

export type ProfileData = {
	Best: number?, -- best score, nil = no finished run yet
	Runs: number, -- finished runs, lifetime
	Coins: number,
	Daily: Daily,
	Funnel: { [string]: boolean }, -- onboarding steps already logged
	PurchaseIds: { string }, -- receipts already granted, oldest first
}

local ProfileTemplate = {}

function ProfileTemplate.New(): ProfileData
	return {
		Best = nil,
		Runs = 0,
		Coins = 0,
		Daily = { LastDay = 0, Streak = 0, Days = 0 },
		Funnel = {},
		PurchaseIds = {},
	}
end

local function fill(data: any, template: any)
	for key, value in template do
		if data[key] == nil then
			data[key] = value
		elseif typeof(value) == "table" and typeof(data[key]) == "table" and next(value) ~= nil then
			fill(data[key], value)
		end
	end
end

-- Adds fields that were introduced after this save was written.
function ProfileTemplate.Reconcile(data: any): ProfileData
	fill(data, ProfileTemplate.New())
	return data
end

return table.freeze(ProfileTemplate)
