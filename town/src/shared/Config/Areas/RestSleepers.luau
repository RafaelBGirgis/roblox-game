--!strict
-- Giants' Rest: where the four sleepers lie and which stones of the avenue wake at what stage of the village. The server
-- puts them there (World/Places/RestSleepers), the village and the hum light their runes on each player's screen.
export type Sleeper = {
	Id: string,
	X: number, -- the crown of his head
	Y: number, -- what lies at the height of his back
	Z: number,
	Turn: number, -- degrees: 0 he lies from west to east, his front to the north
	Scale: number, -- 1 is 285 studs from his crown to his feet
	Roll: number?, -- degrees, over to his front
	Tint: Color3?,
}

local Sleepers: { Sleeper } = {
	-- The eldest, whom the valley belongs to. His back leans on the slope below the road.
	{ Id = "Eldest", X = 252, Y = 22.5, Z = 1322, Turn = 9, Scale = 1.13 },
	-- The Digger on the height behind him, the Runner in the river meadow, the Rain Caller in the low south
	{ Id = "Digger", X = 338, Y = 73, Z = 1600, Turn = 5, Scale = 0.52, Tint = Color3.fromRGB(255, 246, 228) },
	{ Id = "Runner", X = -46, Y = 0, Z = 1030, Turn = 86, Scale = 0.5, Tint = Color3.fromRGB(238, 240, 236) },
	{ Id = "Rain", X = 44, Y = -3, Z = 1672, Turn = -7, Scale = 0.55, Tint = Color3.fromRGB(226, 236, 240) },
}

return table.freeze({
	List = Sleepers,
	-- The frame of a sleeper: at his crown, X runs down to his feet, his front looks along -Z
	Frame = function(one: Sleeper): CFrame
		return CFrame.new(one.X, one.Y, one.Z)
			* CFrame.Angles(0, -math.rad(one.Turn), 0)
			* CFrame.Angles(-math.rad(one.Roll or 0), 0, 0)
	end,
	Circle = Vector3.new(397, 26, 1194), -- its middle, as in DiscoveryConfig
	Runes = Color3.fromRGB(127, 230, 242), -- a rune that a golem has woken
	Asleep = Color3.fromRGB(106, 99, 85), -- one that nobody has
	-- An attribute of every rune part: the stage of the village from which it glows
	Wakes = "Wakes",
})
