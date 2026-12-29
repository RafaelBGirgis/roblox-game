--!strict
-- Where the Ember sits, for the server that builds him (World/Places/RedEmber) and for what each player sees of his fire
-- (client/Moments/RedSteps).
local Place, Looks = Vector3.new(-1040, 42, 2345), Vector3.new(0.454, 0, 0.891)

return table.freeze({
	Place = Place, -- between his soles
	Looks = Looks,
	Size = 0.84, -- of his models
	Asleep = Color3.fromRGB(80, 46, 36), -- of a rune on him that sleeps: a groove a little darker than his red stone
	Frame = CFrame.lookAt(Place, Place + Looks),
})
