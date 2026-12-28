--!strict
-- The war modes (WAR.md), one entry each. A mode's code and numbers are in files of its own: server/Modes/<Id>, client/Modes/<Id>
-- and Config/Modes/<Id>. With On = false none of these is even required; to remove a mode, delete its files and its entry.
export type Mode = {
	On: boolean,
	Name: string,
	Text: string, -- what one does there, one or two short sentences
	Icon: string, -- of Ui/Icons
	Order: number, -- in the sheet
	People: number, -- opens when so many people have lived on the golem
	Open: boolean, -- others may join while it runs
	Most: number, -- players
}

local Modes: { [string]: Mode } = {
	Kingdoms = {
		On = true,
		Name = "War of the Seven Kingdoms",
		Text = "Lead your squads against a rival golem. Hold four kingdoms, or take the gemstone out of his chest.",
		Icon = "Castle",
		Order = 1,
		People = 36,
		Open = true,
		Most = 4,
	},
	Caravans = {
		On = true,
		Name = "Caravan war",
		Text = "Send wagons for gold and guard them on the road. Rob the others, and be first to a thousand.",
		Icon = "Caravan",
		Order = 2,
		People = 36,
		Open = true,
		Most = 4,
	},
}

for _, mode in Modes do
	table.freeze(mode)
end

return table.freeze(Modes)
