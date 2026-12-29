--!strict
-- Cliff villages: small ledges in the rock that players pack onto their golem (MassConfig), and what they may put on them. Arms and
-- back have shelves with land instead (GridConfig, `Pack`). The rules behind it: Shared/Cliffs. The look: Shared/GolemCliffs, art/golem/cliffs.py.
export type Kind = {
	Name: string,
	Text: string,
	Cost: { [string]: number },
	Beds: number?, -- for Settlers
	Makes: { Good: string, PerMinute: number }?, -- nobody has to work there
	Order: number,
}

local CliffConfig = {
	-- A new ledge opens each time this many levels are packed onto the part; the others have none
	LevelsPerLedge = {
		LeftLeg = 2,
		RightLeg = 2,
		Belly = 2,
	} :: { [string]: number },
	GiveBack = 0.5, -- of the price, when a ledge is cleared
	Kinds = {
		Homes = {
			Name = "Homes",
			Text = "Beds for 10 settlers",
			Cost = { Wood = 36 },
			Beds = 10,
			Order = 1,
		},
		Garden = {
			Name = "Garden",
			Text = "Grows 5 mushrooms a minute",
			Cost = { Wood = 24 },
			Makes = { Good = "Mushrooms", PerMinute = 5 },
			Order = 2,
		},
		Quarry = {
			Name = "Quarry",
			Text = "Cuts 4 stone a minute",
			Cost = { Wood = 30 },
			Makes = { Good = "Stone", PerMinute = 4 },
			Order = 3,
		},
	} :: { [string]: Kind },
}

return table.freeze(CliffConfig)
