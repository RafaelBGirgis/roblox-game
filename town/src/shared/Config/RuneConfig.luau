--!strict
-- Runes: what the deeds of Giants' Rest give, once, for good. A rune is kept like a found place, in state.Discoveries
-- under its Discovery id, so saving and the book need nothing new.
--
-- Only the Runner does something yet: DeedService hands its Share to BodyService as walking speed. Digger, Gatherer
-- and Rain are meant to change what the simulation yields; that is for the thread that owns the simulation
-- (Shared/Sim/Kingdom). Until then they are Ready = false: the golem gets the glowing mark, and no text that players
-- see may promise more. Set Ready and write the true Text when the effect is in.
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
		Text = "A new mark glows on your golem's chest.",
		Color = rgb(196, 150, 255),
		Share = 0.1, -- meant: more from the mine and the Deep
		Discovery = "RuneDigger",
		Ready = false,
		Order = 2,
	},
	Gatherer = {
		Name = "Rune of the Gatherer",
		Text = "A new mark glows on your golem's chest.",
		Color = rgb(140, 226, 120),
		Share = 0.1, -- meant: more from gather places
		Discovery = "RuneGatherer",
		Ready = false,
		Order = 3,
	},
	Rain = {
		Name = "Rune of the Rain",
		Text = "A new mark glows on your golem's chest.",
		Color = rgb(110, 200, 255),
		Share = 0.1, -- meant: more water from rain
		Discovery = "RuneRain",
		Ready = false,
		Order = 4,
	},
}

for _, rune in RuneConfig do
	table.freeze(rune)
end

return table.freeze(RuneConfig)
