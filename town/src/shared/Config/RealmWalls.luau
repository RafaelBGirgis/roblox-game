--!strict
-- The ring walls of the seven kingdoms, from the right side of the gate round to its left side: x, z from the yard's middle, +X to
-- the right of somebody who looks out of the gate, -Z to the gate, which stands 44 out. World/Realms builds them, and squads on a
-- battlefield walk round them (World/Battlefield).
local Walls: { [string]: { { number } } } = {
	Harrowmead = { { 27, -44 }, { 50, 2 }, { 29, 43 }, { -29, 43 }, { -50, 2 }, { -27, -44 } },
	Sallowmere = {
		{ 26, -43 },
		{ 45, -12 },
		{ 42, 20 },
		{ 17, 43 },
		{ -17, 43 },
		{ -42, 20 },
		{ -45, -12 },
		{ -26, -43 },
	},
	Hoarhold = { { 25, -44 }, { 37, -4 }, { 37, 38 }, { 0, 48 }, { -37, 38 }, { -37, -4 }, { -25, -44 } },
	Larkmoor = {
		{ 28, -43 },
		{ 49, -16 },
		{ 49, 16 },
		{ 26, 42 },
		{ -26, 42 },
		{ -49, 16 },
		{ -49, -16 },
		{ -28, -43 },
	},
	Thornhallow = { { 28, -43 }, { 47, -4 }, { 30, 38 }, { -8, 47 }, { -43, 24 }, { -46, -14 }, { -28, -43 } },
	Rustgate = { { 32, -42 }, { 37, 37 }, { -37, 37 }, { -32, -42 } },
	Saltmere = { { 28, -43 }, { 49, -8 }, { 36, 36 }, { 0, 46 }, { -36, 36 }, { -49, -8 }, { -28, -43 } },
}

return table.freeze(Walls)
