--!strict
-- Fighting mode. Giants who choose to enter Battle Isle fight with the town on their body. Nobody can be attacked
-- anywhere else.
--
-- A fight uses a copy of the town. When it ends, the real town is as it was: see KeepDamageShare.
local Types = require(script.Parent.Parent.Types)

-- What a building does in a fight. Strength is multiplied by the building's health.
export type Weapon = {
	Name: string, -- of the effect, for the battle card
	Text: string, -- under about 50 characters
	-- "Shot": joins every volley. "Shield": lowers damage to its district. "Heart": adds to the town's courage.
	-- "Shove", "Stomp", "Dash": strengthens that move. "Reload": faster volleys. "Mend": repairs during the fight.
	Role: "Shot" | "Shield" | "Heart" | "Shove" | "Stomp" | "Dash" | "Reload" | "Mend",
	Amount: number,
	Shot: {
		Look: "Pumpkin" | "Water" | "Ice" | "Firework" | "Fish" | "Crate" | "Star" | "Kite",
		Speed: number,
		Arc: number,
		Splash: number,
		Slow: number?,
		Push: number?,
	}?,
}

local BattleConfig = {
	-- Choices about how the mode works. Safe to change.
	KeepDamageShare = 0, -- 0 = the town is whole again after a fight, 1 = all damage stays
	SpoilsWood = 15, -- for everyone who fought a whole round
	SpoilsWinner = { Wood = 40, Ore = 25 },
	MinBuildings = 3, -- a town needs this many finished buildings to enter
	FillWithRivals = true, -- stone giants join while there are fewer than MinFighters
	MinFighters = 3,
	MaxFighters = 8,

	Isle = { Center = Vector3.new(0, 60, -1500), Radius = 170, FallBelow = 0 }, -- far from the peaceful island
	RoundSeconds = 150,
	BreakSeconds = 15,
	SpawnSafeSeconds = 3,
	DownSeconds = 5, -- out for this long after losing all courage or falling off
	LeaveSeconds = 3, -- leaving takes this long, so it is no escape

	-- Courage is the health of a fighter: people and homes make it, damage to buildings and body spends it
	BaseCourage = 100,
	CouragePerPerson = 1.2,
	MaxCourage = 260,
	BodyShare = 0.6, -- of a hit's damage goes to courage; the building nearest the hit takes it as health
	BuildingHealth = 60, -- damage that breaks a Fragile = 1 building

	Shove = { Damage = 14, Range = 3.2, Angle = 70, Push = 95, Cooldown = 0.8 }, -- Range in body units
	Stomp = { Damage = 18, Range = 6, Push = 45, Lift = 45, Cooldown = 5, WindUp = 0.45 },
	Volley = { Range = 170, Cooldown = 4, Spread = 0.05, BaseShot = { Damage = 5, Speed = 150 } }, -- pebbles, if no building shoots
	Brace = { DamageShare = 0.35, PushShare = 0.2, SpeedShare = 0.35, MaxSeconds = 3, Cooldown = 2 },
	Dash = { Speed = 150, Seconds = 0.25, Cooldown = 3 },
	-- A hit lands on the district that faces it; from behind that is the Back
	SizeShare = 0.5, -- how much of the extra size of a bigger giant counts as strength (0 = none): keeps small towns in it

	Points = { Knockout = 3, Broken = 1, Fall = 2 }, -- Fall: knocked off the isle by you
}

local Weapons: { [string]: Weapon } = {
	Hut = { Name = "Brave Hearts", Text = "More courage.", Role = "Heart", Amount = 6 },
	Cottage = { Name = "Brave Hearts", Text = "A lot more courage.", Role = "Heart", Amount = 14 },
	RainBarrel = {
		Name = "Water Cannon",
		Text = "Splashes that push giants back.",
		Role = "Shot",
		Amount = 4,
		Shot = { Look = "Water", Speed = 170, Arc = 0.2, Splash = 6, Push = 30 },
	},
	Farm = {
		Name = "Pumpkin Catapult",
		Text = "Slow, heavy pumpkins.",
		Role = "Shot",
		Amount = 9,
		Shot = { Look = "Pumpkin", Speed = 115, Arc = 0.6, Splash = 9 },
	},
	Storehouse = { Name = "Ammo Store", Text = "Volleys come faster.", Role = "Reload", Amount = 0.12 },
	Windmill = { Name = "Tailwind", Text = "Dash further, shove harder.", Role = "Shove", Amount = 0.2 },
	Springs = { Name = "Spring Armour", Text = "Protects this part of town.", Role = "Shield", Amount = 0.3 },
	Dock = {
		Name = "Fish Slinger",
		Text = "Quick slippery fish.",
		Role = "Shot",
		Amount = 5,
		Shot = { Look = "Fish", Speed = 210, Arc = 0.15, Splash = 4 },
	},
	Square = { Name = "War Drums", Text = "Stomps hit harder.", Role = "Stomp", Amount = 0.35 },
	IceMine = {
		Name = "Ice Hurler",
		Text = "Slows whoever it hits.",
		Role = "Shot",
		Amount = 5,
		Shot = { Look = "Ice", Speed = 150, Arc = 0.3, Splash = 5, Slow = 1.5 },
	},
	Lantern = {
		Name = "Fireworks",
		Text = "Rockets with a big bang.",
		Role = "Shot",
		Amount = 8,
		Shot = { Look = "Firework", Speed = 190, Arc = 0.05, Splash = 12 },
	},
	BridgeHouse = { Name = "Repair Crew", Text = "Mends buildings mid-fight.", Role = "Mend", Amount = 0.02 },
	SunTemple = {
		Name = "Sun Flare",
		Text = "A blazing shot.",
		Role = "Shot",
		Amount = 18,
		Shot = { Look = "Star", Speed = 200, Arc = 0, Splash = 12 },
	},
	RainOrgan = {
		Name = "Storm Chord",
		Text = "A wave that shoves everyone.",
		Role = "Shot",
		Amount = 12,
		Shot = { Look = "Water", Speed = 180, Arc = 0.1, Splash = 18, Push = 60 },
	},
	CoralPalace = {
		Name = "Whale Toss",
		Text = "It is what it sounds like.",
		Role = "Shot",
		Amount = 20,
		Shot = { Look = "Fish", Speed = 120, Arc = 0.6, Splash = 14 },
	},
	StarDome = {
		Name = "Falling Star",
		Text = "Drops ice from the sky.",
		Role = "Shot",
		Amount = 16,
		Shot = { Look = "Star", Speed = 140, Arc = 0.9, Splash = 12, Slow = 2 },
	},
	KiteTower = { Name = "Kite Wings", Text = "Dash again much sooner.", Role = "Dash", Amount = 0.45 },
	DreamGarden = { Name = "Lullaby Shield", Text = "Protects this part of town well.", Role = "Shield", Amount = 0.5 },
}

for _, weapon in Weapons do
	table.freeze(weapon)
end

return table.freeze({ Rules = table.freeze(BattleConfig), Weapons = table.freeze(Weapons) })
