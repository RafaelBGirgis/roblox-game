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
	Storm = {
		On = true,
		Name = "Battle for Harrowmead",
		Text = "Your soldiers march out of your golem. Break the castle's gate and beat the warlord behind it.",
		Icon = "Swords",
		Order = 0,
		People = 36,
		Open = true,
		Most = 4,
	},
	Kingdoms = {
		On = true,
		Name = "War of the Seven Kingdoms",
		Text = "Two sides, seven kingdoms. March on the war map, fight on battlefields, and hold four of them.",
		Icon = "Castle",
		Order = 1,
		People = 36,
		Open = true,
		Most = 4,
	},
	Hordes = {
		On = true,
		Name = "Night hordes",
		Text = "Creatures climb out of the mine and up your golem. Keep your gemstone until dawn.",
		Icon = "Deep",
		Order = 5,
		People = 36,
		Open = true,
		Most = 3,
	},
	Warlord = {
		On = true,
		Name = "Rival warlord",
		Text = "He holds three kingdoms, and he grows. Take them from him, alone or together, and bring him down.",
		Icon = "Golem",
		Order = 2,
		People = 36,
		Open = true,
		Most = 4,
	},
	Siege = {
		On = true,
		Name = "Golem siege",
		Text = "Bring down a golem as tall as a mountain. One climbs it while the others draw its fists.",
		Icon = "Wonder",
		Order = 3,
		People = 36,
		Open = true,
		Most = 4,
	},
	Giants = {
		On = true,
		Name = "The giants wake",
		Text = "A stone giant walks in his sleep, straight at a castle. Tire him out before its walls fall.",
		Icon = "Golem",
		Order = 4,
		People = 36,
		Open = true,
		Most = 8,
	},
	Caravans = {
		On = true,
		Name = "Caravan war",
		Text = "Send wagons for gold and guard them on the road. Rob the others, and be first to a thousand.",
		Icon = "Caravan",
		Order = 6,
		People = 36,
		Open = true,
		Most = 4,
	},
}

for _, mode in Modes do
	table.freeze(mode)
end

return table.freeze(Modes)
