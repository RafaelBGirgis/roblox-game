--!strict
-- Written by art/kit/export.py from art/world/nature.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	BigRock = { Size = v(12.46, 7.564, 7.345), At = v(0.42, 2.589, -0.004), Tris = 420, Color = c(146, 135, 108) },
	Birch = { Size = v(9.06, 23.563, 6.764), At = v(0.119, 11.194, 0.021), Tris = 640, Color = c(137, 152, 87) },
	Bush = { Size = v(5.769, 3.957, 4.324), At = v(0.47, 1.501, -0.051), Tris = 230, Color = c(105, 144, 59) },
	Flowers = { Size = v(4.604, 2.006, 4.55), At = v(0.136, 0.898, 0.421), Tris = 420, Color = c(176, 189, 171) },
	Oak = { Size = v(17.042, 22.657, 15.207), At = v(0.008, 10.724, -0.009), Tris = 940, Color = c(98, 106, 49) },
	Pine = { Size = v(10.787, 24.555, 10.56), At = v(0.116, 11.755, -0.084), Tris = 760, Color = c(66, 88, 53) },
	Rock = { Size = v(3.2, 2.184, 2.587), At = v(0, 0.709, -0.002), Tris = 130, Color = c(160, 146, 119) },
	Tuft = { Size = v(1.328, 2.69, 1.637), At = v(0.298, 1.345, -0.313), Tris = 54, Color = c(121, 160, 63) },
})
