-- A screen as ui.mjs draws it: every visible object of the stand-in for Roblox (tests/ui_stub.luau), written down.
return function(Stub)
	local function color(c)
		return `rgb({math.round(c.R * 255)},{math.round(c.G * 255)},{math.round(c.B * 255)})`
	end

	local function dump(object)
		local own = Stub.Data[object]
		local size, position, anchor = object.Size, object.Position, object.AnchorPoint
		local node = {
			n = object.Name,
			c = object.ClassName,
			s = { size.X.Scale, size.X.Offset, size.Y.Scale, size.Y.Offset },
			p = { position.X.Scale, position.X.Offset, position.Y.Scale, position.Y.Offset },
			a = { anchor.X, anchor.Y },
			z = object.ZIndex,
			r = object.Rotation,
			b = color(object.BackgroundColor3),
			o = 1 - object.BackgroundTransparency,
			kids = {},
		}
		if object:IsA("TextLabel") and object.Text ~= "" then
			node.t = object.Text
			node.ts = object.TextSize
			node.tc = color(object.TextColor3)
			node.to = 1 - object.TextTransparency
			node.f = if string.find(object.FontFace.Family, "Merriweather")
				then "h"
				elseif string.find(object.FontFace.Family, "Grenze") then "g"
				else "b"
			node.x = object.TextXAlignment.Name
			node.y = object.TextYAlignment.Name
			node.w = object.TextWrapped
			node.l = object.LineHeight
		end
		if object:IsA("ImageLabel") and object:GetAttribute("Picture") then
			local at, part, cut = object.ImageRectOffset, object.ImageRectSize, object.SliceCenter
			node.i = {
				sheet = string.split(object:GetAttribute("Picture"), " ")[1],
				at = { at.X, at.Y, part.X, part.Y },
				cut = if object.ScaleType.Name == "Slice" then { cut.Min.X, cut.Min.Y, cut.Max.X, cut.Max.Y } else nil,
				scale = object.SliceScale,
				tint = color(object.ImageColor3),
			}
		end
		if object:IsA("ScrollingFrame") then
			node.clip = true
			node.scroll = { object.CanvasPosition.X, object.CanvasPosition.Y }
		end
		if object.ClipsDescendants then
			node.clip = true
		end
		for _, child in own.Children do
			if child:IsA("GuiObject") then
				if child.Visible then
					table.insert(node.kids, dump(child))
				end
			elseif child.ClassName == "UICorner" then
				node.k = { child.CornerRadius.Scale, child.CornerRadius.Offset }
			elseif child.ClassName == "UIGradient" then
				node.g = true
			elseif child.ClassName == "UIStroke" and child.ApplyStrokeMode.Name == "Contextual" then
				node.ol = { child.Thickness, color(child.Color) }
			elseif child.ClassName == "UIStroke" and child.Enabled ~= false then
				node.st = { child.Thickness, color(child.Color) }
			end
		end
		return node
	end

	return dump
end
