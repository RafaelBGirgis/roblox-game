--!strict
-- The pictures the screens are made of: icons, and pieces of oak, cloth, parchment and stone. They are modelled in Blender
-- (art/ui) and lie in Pictures as text, so nothing has to be uploaded; here they become two images. Where that fails (no
-- memory, no permission), Has says no and Kit and Icons draw plain shapes instead.
local AssetService = game:GetService("AssetService")

local Map = require(script.Parent.Pictures.Map)

export type Kind = "Icon" | "Piece" | "World"
type Place = { X: number, Y: number, W: number, H: number, Slice: Rect? }
-- `Shown`: the labels that wait for the exchange, held for real: a weak table forgets labels that are still on the screen
type Sheet = { Content: Content?, Shown: { [ImageLabel]: boolean }? }

local HALF = 0.5 -- the pieces are drawn twice as large as they stand on screen

local Skin = {}

local places: { [string]: { [string]: Place } } = { Icon = {}, Piece = {}, World = {} }
local sheets: { [string]: Sheet } = {}

local function read(kind: Kind, list: { { any } })
	for _, line in list do
		local x, y, w, h = line[2], line[3], line[4], line[5]
		places[kind][line[1]] = {
			X = x,
			Y = y,
			W = w,
			H = h,
			Slice = if line[6] then Rect.new(line[6], line[7], w - line[8], h - line[9]) else nil,
		}
	end
end

-- The pixels of one sheet, four bytes each. Every picture brings 256 colours of its own, then a byte for each pixel.
local function unpack(folder: string, size: { Width: number, Height: number, Parts: number }, list: { { any } }): buffer
	local text: { string } = {}
	for index = 1, size.Parts do
		text[index] = (require :: any)((script.Parent :: any).Pictures[`{folder}_{index}`]) :: string
	end
	local EncodingService = game:GetService("EncodingService")
	local packed = EncodingService:Base64Decode(buffer.fromstring(table.concat(text)))
	local raw = EncodingService:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	local pixels = buffer.create(size.Width * size.Height * 4)
	local at = 0
	for _, line in list do
		local x, y, w, h = line[2], line[3], line[4], line[5]
		local palette = at
		at += 1024
		for row = y, y + h - 1 do
			local to = (row * size.Width + x) * 4
			for _ = 1, w do
				buffer.writeu32(pixels, to, buffer.readu32(raw, palette + buffer.readu8(raw, at) * 4))
				at += 1
				to += 4
			end
		end
	end
	return pixels
end

local function make(
	kind: Kind,
	folder: string,
	size: { Width: number, Height: number, Parts: number },
	list: { { any } }
)
	local sheet: Sheet = { Content = nil, Shown = {} }
	sheets[kind] = sheet
	local ok, problem = pcall(function()
		local whole = Vector2.new(size.Width, size.Height)
		local pixels = unpack(folder, size, list)
		local image = AssetService:CreateEditableImage({ Size = whole })
		if image == nil then
			error("no memory left for pictures")
		end
		image:WritePixelsBuffer(Vector2.zero, whole, pixels)
		-- selene: allow(undefined_variable)
		sheet.Content = Content.fromObject(image)
		-- An image that can still be changed counts against the memory the meshes need too, so it is exchanged for one
		-- that can't
		task.spawn(function()
			local fine, result, content = pcall(function(): (any, any)
				-- selene: allow(undefined_variable)
				return AssetService:CreateDataModelContentAsync(Content.fromObject(image))
			end)
			if fine and result == Enum.CreateContentResult.Success and content then
				sheet.Content = content
				for label in sheet.Shown :: { [ImageLabel]: boolean } do
					label.ImageContent = content
				end
				image:Destroy()
			end
			sheet.Shown = nil
		end)
	end)
	if not ok then
		warn(`[Skin] {folder}: {problem}`)
	end
end

read("Icon", Map.Icon)
read("Piece", Map.Piece)
read("World", Map.World)
make("Icon", "Icons", Map.Icons, Map.Icon)
make("Piece", "Pieces", Map.Pieces, Map.Piece)

function Skin.Has(kind: Kind, name: string): boolean
	return places[kind][name] ~= nil and sheets[kind] ~= nil and sheets[kind].Content ~= nil
end

-- The painted map of the world is only unpacked once somebody opens it.
function Skin.HasWorld(): boolean
	if sheets.World == nil then
		make("World", "World", Map.Worlds, Map.World)
	end
	return Skin.Has("World", "World")
end

-- Shows a picture on a label. Ask Has first.
function Skin.Show(label: ImageLabel, kind: Kind, name: string)
	local place, sheet = places[kind][name], sheets[kind]
	if sheet.Shown then
		sheet.Shown[label] = true
	end
	label.ImageContent = sheet.Content :: Content
	label.ImageRectOffset = Vector2.new(place.X, place.Y)
	label.ImageRectSize = Vector2.new(place.W, place.H)
	label:SetAttribute("Picture", `{kind} {name}`)
	if place.Slice then
		label.ScaleType = Enum.ScaleType.Slice
		label.SliceCenter = place.Slice
		label.SliceScale = HALF
	else
		label.ScaleType = Enum.ScaleType.Fit
	end
end

-- A label that fills `parent`, `out` pixels beyond its edges, behind everything else in it.
function Skin.Back(parent: Instance, name: string, out: number, color: Color3?): ImageLabel
	local label = Instance.new("ImageLabel")
	label.Name = "Skin"
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Position = UDim2.fromOffset(-out, -out)
	label.Size = UDim2.new(1, out * 2, 1, out * 2)
	label.ZIndex = 0
	label.ImageColor3 = color or Color3.new(1, 1, 1)
	Skin.Show(label, "Piece", name)
	label.Parent = parent
	return label
end

return Skin
