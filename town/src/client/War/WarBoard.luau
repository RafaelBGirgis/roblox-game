--!strict
-- The war map of a mode with a map and many fights (WAR.md): it fills the screen, under the goal and the mode's own keys. Armies,
-- wagons and kingdoms are signs on the painted land; a tap on one, or on the land, goes to the mode.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local War = script.Parent
local Client = War.Parent
local Kit = require(Client:WaitForChild("Ui").Kit)
local MapLayout = require(Client.Ui.MapLayout)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Client.Ui.Theme)
local WarConfig = require(Shared.Config.WarConfig)
local WarCover = require(War.WarCover)
local WarLayout = require(War.WarLayout)
local WarMap = require(War.WarMap)

-- As ModeService.Token
export type Token = {
	X: number,
	Z: number,
	Icon: string,
	Color: string,
	Name: string,
	Men: number?,
	Realm: boolean?,
	Share: number?,
	ToX: number?,
	ToZ: number?,
}
export type Note = { Text: string, Color: Color3 } -- a word under a sign, for this player only

local HINT = table.freeze({ Wide = 340, High = 52, Low = 10 }) -- pixels: a hint at the foot of the map
local THUMB = 30 -- pixels round a sign that are still about it

local WarBoard = {}

function WarBoard.new(root: Frame, onTap: (id: string?, x: number, z: number) -> ())
	local board = {}
	local tokens: { [string]: Token } = {}
	local notes: { [string]: Note } = {}
	local sheet: TextButton = Kit.new("TextButton", {
		Name = "Board",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = root,
	})
	WarCover.Shade(sheet)
	local map: TextButton = Kit.new("TextButton", {
		Name = "Land",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		ClipsDescendants = true,
		BackgroundColor3 = Theme.Sky,
		Parent = sheet,
	})
	Kit.Corner(map)
	local face = WarMap.Face(map)
	-- What to do first, until it is done. Taps go through it
	local hint = Kit.Panel({ Name = "Hint", Visible = false, ZIndex = 6, Parent = sheet })
	local hintText = Kit.Label({
		Name = "Text",
		Heading = true,
		TextSize = 16,
		TextColor3 = Theme.OnColor,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(10, 2),
		Size = UDim2.new(1, -20, 1, -4),
		Parent = hint,
	})

	map.Activated:Connect(function(input: InputObject)
		local size = map.AbsoluteSize
		if not input or size.X <= 0 or size.Y <= 0 then
			return
		end
		local at = Vector2.new(input.Position.X, input.Position.Y) - map.AbsolutePosition
		local best: string?, least = nil, THUMB
		for id, token in tokens do
			local x, y = MapLayout.At(token.X, token.Z)
			-- An army before the castle it stands at
			local far = math.sqrt((x * size.X - at.X) ^ 2 + (y * size.Y - at.Y) ^ 2) + (if token.Realm then 6 else 0)
			if far < least then
				best, least = id, far
			end
		end
		local x, z = MapLayout.World(at.X / size.X, at.Y / size.Y)
		onTap(best, x, z)
	end)

	local function draw()
		local signs: { WarMap.Sign }, lines: { WarMap.Line } = {}, {}
		for id, token in tokens do
			local note = notes[id]
			local color: Color3 = (WarConfig.Look.Colors :: any)[token.Color] or WarConfig.Look.Colors.Grey
			table.insert(signs, {
				Key = id,
				X = token.X,
				Z = token.Z,
				Color = color,
				Icon = token.Icon,
				Text = if token.Realm or token.Men == nil then token.Name else tostring(token.Men),
				Share = token.Share,
				Over = not token.Realm,
				Note = if note then note.Text else nil,
				NoteColor = if note then note.Color else nil,
			})
			if token.ToX and token.ToZ then
				table.insert(lines, { AX = token.X, AZ = token.Z, BX = token.ToX, BZ = token.ToZ, Color = color })
			end
		end
		face.SetSigns(signs)
		face.SetLines(lines)
	end

	function board.Set(new: { [string]: Token })
		tokens = new
		draw()
	end

	-- By the ids of the signs
	function board.SetNotes(new: { [string]: Note })
		notes = new
		draw()
	end

	function board.SetHint(text: string?)
		hint.Visible = text ~= nil
		hintText.Text = text or ""
	end

	function board.SetOpen(open: boolean)
		if open and not sheet.Visible then
			face.Paint()
		end
		sheet.Visible = open
	end

	function board.Apply(w: number, h: number, touch: boolean)
		if w <= 0 then
			return
		end
		local at = WarLayout.Board(w, h, touch, MapLayout.Ratio)
		map.Position, map.Size = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(at.W, at.H)
		face.SetSize(at.W, at.H)
		local wide = math.min(HINT.Wide, at.W - 16)
		hint.Position = UDim2.fromOffset(at.X + (at.W - wide) / 2, at.Y + at.H - HINT.High - HINT.Low)
		hint.Size = UDim2.fromOffset(wide, HINT.High)
	end
	return board
end

return WarBoard
