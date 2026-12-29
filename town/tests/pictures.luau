-- What Ui/Skin needs of Roblox to show its pictures: they are really unpacked, so that a broken file shows.
--   Pictures.Add(services, environment)   -- before the first module of the client is loaded
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Pictures = {}

local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local VALUES = table.create(256, 0)
for index = 1, 64 do
	VALUES[string.byte(LETTERS, index)] = index - 1
end
local function base64(text)
	local length = buffer.len(text)
	local out = buffer.create(length // 4 * 3)
	for index = 0, length // 4 - 1 do
		local bits = 0
		for offset = 0, 3 do
			bits = bits * 64 + VALUES[buffer.readu8(text, index * 4 + offset)]
		end
		buffer.writeu8(out, index * 3, bits // 65536)
		buffer.writeu8(out, index * 3 + 1, bits // 256 % 256)
		buffer.writeu8(out, index * 3 + 2, bits % 256)
	end
	return out
end

local ENUMS = { CompressionAlgorithm = { Zstd = "Zstd" }, CreateContentResult = { Success = "Success" } }

function Pictures.Add(services, environment)
	services.AssetService = {
		CreateEditableImage = function(_, options)
			return {
				WritePixelsBuffer = function(_, _, size, pixels)
					assert(
						size == options.Size and buffer.len(pixels) == size.X * size.Y * 4,
						"wrong size of a picture"
					)
				end,
				Destroy = function() end,
			}
		end,
		CreateDataModelContentAsync = function()
			error("not here")
		end,
	}
	services.EncodingService = {
		Base64Decode = function(_, text)
			return base64(text)
		end,
		DecompressBuffer = function(_, packed)
			return buffer.fromstring(serde.decompress("zstd", buffer.tostring(packed)))
		end,
	}
	environment.Content = {
		fromObject = function(object)
			return { Object = object }
		end,
	}
	local known = environment.Enum or roblox.Enum
	environment.Enum = setmetatable({}, {
		__index = function(_, name)
			return ENUMS[name] or known[name]
		end,
	})
end

return Pictures
