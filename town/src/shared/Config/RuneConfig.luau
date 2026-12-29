--!strict
-- Runes: what the deeds of Giants' Rest give, once, for good. A rune is kept like a found place, in state.Discoveries
-- under its Discovery id, so saving and the book need nothing new.
--
-- The Runner: DeedService hands its Share to BodyService as walking speed. Digger, Gatherer and Rain change what the
-- simulation yields (Shared/Sim/Kingdom: Digging.rateAt, Economy's gathering and rain), which reads them from
-- state.Discoveries and so needs nothing from the server. None of them counts on Battle Isle: the town is not stepped
-- during a fight, and BattleSim knows no runes (tests/rune_test).
-- A rune that is not Ready gives only its glowing mark, and no text that players see may promise more.
export type Rune = {
	Name: string,
	Text: string, -- shown to players: only what is true today
	Color: Color3,
	Share: number, -- how much: 0.06 is 6%
	Discovery: string, -- key of DiscoveryConfig
	Ready: boolean,
	Order: number,
}

local rgb = Color3.fromRGB

local RuneConfig: { [string]: Rune } = {
	Runner = {
		Name = "Rune of the Runner",
		Text = "Your golem walks 6% faster.",
		Color = rgb(255, 196, 84),
		Share = 0.06,
		Discovery = "RuneRunner",
		Ready = true,
		Order = 1,
	},
	Digger = {
		Name = "Rune of the Digger",
		Text = "Your people dig marked rock 8% faster.",
		Color = rgb(196, 150, 255),
		Share = 0.08, -- of the digging rate, before its least and most
		Discovery = "RuneDigger",
		Ready = true,
		Order = 2,
	},
	Gatherer = {
		Name = "Rune of the Gatherer",
		Text = "Gather places give 15% more.",
		Color = rgb(140, 226, 120),
		Share = 0.15, -- of what standing at a gather place brings
		Discovery = "RuneGatherer",
		Ready = true,
		Order = 3,
	},
	Rain = {
		Name = "Rune of the Rain",
		Text = "Rain counts 15% stronger for what works by rain.",
		Color = rgb(110, 200, 255),
		Share = 0.15, -- of the rain's strength at buildings that work by rain; full rain stays full
		Discovery = "RuneRain",
		Ready = true,
		Order = 4,
	},
}

for _, rune in RuneConfig do
	table.freeze(rune)
end

return table.freeze(RuneConfig)
