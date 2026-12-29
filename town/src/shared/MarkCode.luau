--!strict
-- Cells to be dug (KingdomState.Marks) as short text, for the network and for saves: two letters for each cell. A list of
-- numbers would take five times the room. Pure.
local LETTERS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_"

local values: { [number]: number } = {}
for index = 1, #LETTERS do
	values[string.byte(LETTERS, index)] = index - 1
end

local MarkCode = {}

-- The cells from the `first` on
function MarkCode.Write(cells: { number }, first: number?): string
	local parts: { string } = {}
	for index = first or 1, #cells do
		local high, low = cells[index] // 64, cells[index] % 64
		table.insert(parts, string.sub(LETTERS, high + 1, high + 1) .. string.sub(LETTERS, low + 1, low + 1))
	end
	return table.concat(parts)
end

-- Whatever comes back from a save may be damaged: what makes no sense is left out.
function MarkCode.Read(text: any): { number }
	local cells: { number } = {}
	if type(text) ~= "string" then
		return cells
	end
	for index = 1, #text - 1, 2 do
		local high, low = values[string.byte(text, index)], values[string.byte(text, index + 1)]
		if high and low then
			table.insert(cells, high * 64 + low)
		end
	end
	return cells
end

return table.freeze(MarkCode)
