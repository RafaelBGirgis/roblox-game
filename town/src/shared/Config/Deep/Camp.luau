--!strict
-- The camp of the Deep (level 0): who lives there, what they say, and where the shelf of finds stands.
-- Places are studs from the middle, like DeepConfig.Camp.
local rgb = Color3.fromRGB

export type Folk = {
	Key: string, -- also the place one stands at to talk
	Name: string,
	Job: string,
	X: number,
	Z: number,
	Coat: Color3,
	Hat: Color3,
	Ways: boolean?, -- begins with a word about the deepest level one may go to
	Lines: { string },
}

local Camp = {
	TalkRadius = 15,
	ShelfRadius = 26,
	Skin = rgb(206, 190, 164),
	Spark = rgb(255, 226, 140),
	-- Against the wall (it stands about 90 from the middle there), right of the board
	Shelf = { X = 66, Z = -57, Wide = 8, Row = 6, Foot = 3 }, -- three to a row, a row for each level
	-- More to look at, by quality
	Parts = { High = 90, Medium = 40, Low = 20 } :: { [string]: number },

	-- By State.Deepest; %s is the name of that level
	Ways = {
		"%s is as deep as you may go. Its guardian bars the shaft: the red mark on your compass.",
		"%s is open to you. They hit harder there. Forge your fists first.",
		"%s already! Its rock is tough. A better pick breaks what yours cannot.",
		"%s is far down. Ride a lift often, a full bag is no use if you fall.",
		"%s is the last level with a name. Beat its guardian, and the shaft goes on down. Nobody has seen the end of it.",
	},

	Folk = {
		{
			Key = "Smith",
			Name = "Tonk",
			Job = "the smith",
			X = 36,
			Z = 30,
			Coat = rgb(150, 84, 60),
			Hat = rgb(78, 80, 92),
			Lines = {
				"Every third blow in a row is a big one. Keep the beat!",
				"Dash through a blow. For a moment nothing can hurt you.",
				"Bring stone, coal and ore to my anvil. I make you stronger.",
				"A guardian shows where it will strike. See the mark, step out.",
				"Too hard to dig? Then your pick needs my hammer.",
			},
		},
		{
			Key = "Keeper",
			Name = "Reel",
			Job = "the lift keeper",
			X = -30,
			Z = -44,
			Coat = rgb(72, 122, 140),
			Hat = rgb(232, 180, 76),
			Ways = true,
			Lines = {
				"Every lift sends your bag home. Use them often.",
				"No monster enters the light of a lift. You heal fast in it.",
				"The longer you stay in the dark, the more of them come.",
				"If you fall, part of your bag waits where you fell. Be quick.",
			},
		},
		{
			Key = "Cook",
			Name = "Simmer",
			Job = "the cook",
			X = -16,
			Z = -2,
			Coat = rgb(118, 142, 84),
			Hat = rgb(244, 238, 224),
			Lines = {
				"Cracked walls hide rooms. Hit them until they break.",
				"Stay out of fights for a while and you heal by yourself.",
				"Every level hides three finds. Look at the shelf over there.",
				"A guardian bars each shaft. Beat it, or come back much stronger.",
				"All three finds of a level make you stronger for good.",
				"Lure monsters onto the dangerous ground. It hurts them too.",
				"Stew is ready when it is ready. Mind the pot.",
			},
		},
	} :: { Folk },
}

return table.freeze(Camp)
