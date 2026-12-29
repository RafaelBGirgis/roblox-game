--!strict
-- Fighting mode. Giants who choose to enter Battle Isle fight with the town on their body. Nobody can be attacked
-- anywhere else.
--
-- A fight uses a copy of the town. When it ends, the real town is as it was: see KeepDamageShare.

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

	-- Far from the peaceful island. Its shape is in IslandConfig.Isle, in lengths for bodies of scale 4 to 7, and is built
	-- Grow times as big for the bodies of Size. A falling giant drops into clouds at the height CloudsAt.
	Isle = { Center = Vector3.new(0, 120, -1900), Radius = 340, FallBelow = 44, Grow = 2, CloudsAt = -60 },
	RoundSeconds = 150,
	BreakSeconds = 15,
	SpawnSafeSeconds = 3,
	DownSeconds = 5, -- out for this long after losing all courage or falling off
	LeaveSeconds = 3, -- leaving takes this long, so it is no escape

	-- Everybody grows for a fight: the smallest golem of all to From, a full-grown one stays To. So a camp can stand up
	-- to a kingdom, and still looks up to it. Speeds and distances of a fight, in studs, are made for these sizes.
	Size = { From = 8, To = 14 },
	WalkShare = 1.41, -- of the usual speed for a body of that size: the isle is wide

	-- Courage is the health of a fighter: people and homes make it, damage to buildings and body spends it
	BaseCourage = 100,
	PeopleCourage = 180, -- the most that people add; most of it comes from the first hundred
	PeopleHalf = 55, -- this many people give half of it
	HouseLevelCourage = 0.25, -- added to a house's share by each level above the first
	MaxCourage = 300, -- before the golem's own power
	BodyShare = 0.68, -- of a hit's damage goes to courage; the building nearest the hit takes it as health
	BareShare = 0.85, -- the same where no building stands to take the hit
	DoorShare = 0.7, -- of a hit on the front gets through the chest's stone doors
	BuildingHealth = 35, -- damage that breaks a Fragile = 1 building
	LeastFragile = 0.6, -- even springs give in at last
	ShieldFloor = 0.45, -- share of a hit that gets through any number of shields

	-- Range and Girth in body units: arm's length of the one who shoves, plus part of the other's body. Angle: to
	-- either side of the aim.
	Shove = { Damage = 16, Range = 3.2, Girth = 0.5, Angle = 70, Push = 250, Lift = 45, Cooldown = 0.8 },
	-- WindUp: warning before it lands. EdgeShare: damage left at full range. JumpOver: feet this far up are missed.
	Stomp = {
		Damage = 22,
		Range = 6,
		Push = 90,
		Lift = 64,
		Cooldown = 5,
		WindUp = 0.45,
		EdgeShare = 0.5,
		JumpOver = 10,
	},
	-- FullShots strike with full force; more shots than that add less and less (CrowdPower 0 = no loss, 1 = no gain).
	-- AssistAngle: a volley flies as far as the fighter nearest to the aim, within this many degrees.
	Volley = {
		Range = 340,
		Cooldown = 4,
		Spread = 0.05,
		BaseShot = { Damage = 5, Speed = 300 }, -- pebbles, if no building shoots
		MostShots = 10, -- in one volley; the strongest go first, and the next in line when one breaks
		FullShots = 5,
		CrowdPower = 0.5,
		AssistAngle = 14,
		SplashShare = 0.5, -- of the damage, for whoever stands beside the bang
	},
	-- "Big hit coming!": shown when a blow is announced against a player that would knock them out (its damage, at
	-- BareShare, takes all the courage they have left) or send them flying (a push of FlyPush or more).
	BraceHint = {
		FlyPush = 200,
		Braces = 3, -- no more hints in a round after this many blows were taken braced; a knockout starts the count again
		ShowSeconds = 2.5,
		Keys = "Big hit coming! Hold %s to brace.", -- %s: the key or gamepad button
		Touch = "Big hit coming! Hold the Brace button.",
	},
	Brace = { DamageShare = 0.35, PushShare = 0.2, SpeedShare = 0.35, MaxSeconds = 3, Cooldown = 2 },
	Dash = { Speed = 300, Seconds = 0.25, Cooldown = 3 },
	SlowShare = 0.55, -- walking speed while slowed
	WindUpShare = 0.3, -- and while winding up a stomp
	-- A hit lands on the grid that faces it: from behind the Back, from straight ahead the Chest, else a shoulder. Head,
	-- arms and legs are only hit when something works there.
	BackFrom = 0.5, -- how far behind counts: cosine of the angle from straight behind
	FrontFrom = 0.8, -- the same from straight ahead, for the Chest
	HeadFrom = 0.7, -- and how steeply from above counts as the top of the head
	SkullFrom = 0.35, -- from behind and this far above: the back of the head
	LegsFrom = 0.5, -- how steeply from below counts as a leg
	ArmBelow = 0.12, -- from the side and no higher than this: an arm, not a shoulder
	SizeShare = 0.5, -- how much of the extra size of a bigger giant counts as strength (0 = none): keeps small towns in it
	-- Hits between towns of different size: ((their buildings + Head) / (mine + Head)) ^ Power,
	-- within limits. Small towns are brave.
	Underdog = { Power = 0.45, Head = 8, Least = 0.65, Most = 1.6 },
	StackShare = 0.6, -- each further building that strengthens the same move adds this share of the one before
	WindmillDash = 0.5, -- of a windmill's strength goes to the dash too

	Points = { Knockout = 5, Broken = 1, Fall = 4 }, -- Fall: knocked off the isle by you
	CreditSeconds = 8, -- a fall counts for whoever hit last, this long

	MendCountSeconds = 0.25, -- how often mended buildings are counted again
	-- Two fighters this near to each other (reach of a shove, times this) are close: soldiers can cross then
	CloseRange = 1.6,
	CloseEndRange = 2.4, -- and stay close until they are further apart than this

	-- The body as a target, in body units from the middle of the upper torso
	Torso = { Feet = 3.2, Crown = 2, Radius = 1.4 },
	SettleSeconds = 1, -- after being put somewhere, before falling counts again
	EarlySeconds = 0.06, -- a move this much before its time still counts: clocks and lines differ
	StrayDistance = 1000, -- a fighter further than this from the isle is brought back

	-- Server
	StepRate = 30,
	StateSeconds = 0.25, -- how often BattleState is sent while there are fighters
	StateLeastSeconds = 0.1, -- at most this often, when something changed
	IdleStateSeconds = 3, -- and while there are none

	-- Stone giants
	Rivals = {
		FirstTownId = -10,
		Names = { "Gravel Greta", "Slate Sam", "Boulder Bo", "Mossy Maude", "Pebble Pete", "Cliff Clara", "Rubble Rue" },
		TownShare = 0.9, -- buildings, compared to the average player here
		MinBuildings = 5,
		MaxBuildings = 60,
		-- Each pair is { against a town of MinBuildings, against one of MaxBuildings }
		Power = { 0.55, 0.95 }, -- of the damage
		Pause = { 1.5, 0.6 }, -- seconds between moves
		Warning = { 0.6, 0.35 }, -- glowing eyes before a shove or volley
		-- Fair to players. Only one stone giant goes for a player at a time: for at most Seconds, then nobody does for
		-- Pause, then whoever likes. The others fight each other meanwhile.
		PlayerClaim = { Seconds = 20, Pause = 6 },
		PlayerWarning = 1.2, -- glowing eyes before a big blow (BattleSim.BigBlow) at a player: time to read and brace
		PlayerVolleySeconds = 15, -- between two volleys of stone giants at the same player
		PlayerShots = 3, -- the most shots in a volley at a player
		-- Share of the damage and push of a stone giant's rock or shove for a player it is not going for: the giants' own
		-- fight must not hurt whoever stands near to send soldiers over
		StrayShare = 0,
		AimError = { 9, 3 }, -- degrees
		BraceChance = { 0.15, 0.4 }, -- when a stomp or volley is coming
		SpeedShare = { 0.7, 0.9 }, -- of a player's walk
		TurnSpeed = 4, -- radians per second
		ThinkSeconds = 0.25,
		RetargetSeconds = 5,
		FarUnits = 11, -- how far away the ones who love volleys stay, in body units
		EdgeShare = 0.8, -- of the isle's radius: further out they walk inwards
		LookAhead = 0.55, -- seconds: no step onto a place that is not on the isle
		Grip = 3.2, -- how fast a push wears off
		StayAfterHit = 3, -- seconds before a rival who was just hit makes room for a player
		RenewSteps = 6, -- buildings: rivals further off the players' size than this are replaced in the break
		RenewAfter = 7, -- seconds into the break, so that the winner can enjoy it
		Accelerate = 180, -- studs per second, per second
		KnockLimit = 340, -- the fastest a push can make them
	},
}

-- By kind of CityConfig; small things are no weapons.
local Weapons: { [string]: Weapon } = {
	House = { Name = "Brave Hearts", Text = "More courage. Higher houses give more.", Role = "Heart", Amount = 9 },
	RainBarrel = {
		Name = "Water Cannon",
		Text = "Splashes that push giants back.",
		Role = "Shot",
		Amount = 7,
		Shot = { Look = "Water", Speed = 340, Arc = 0.2, Splash = 12, Push = 60 },
	},
	DripWell = { Name = "Cool Head", Text = "Volleys come faster.", Role = "Reload", Amount = 0.12 },
	MushroomCellar = {
		Name = "Spore Puff",
		Text = "Clouds that slow giants down.",
		Role = "Shot",
		Amount = 4,
		Shot = { Look = "Pumpkin", Speed = 240, Arc = 0.4, Splash = 20, Slow = 1.2 },
	},
	TreeNursery = {
		Name = "Leafy Cover",
		Text = "Protects this part of town a little.",
		Role = "Shield",
		Amount = 0.15,
	},
	Quarry = {
		Name = "Boulder Sling",
		Text = "Heavy rocks from your own rock.",
		Role = "Shot",
		Amount = 9,
		Shot = { Look = "Crate", Speed = 250, Arc = 0.5, Splash = 12 },
	},
	FishingDock = {
		Name = "Fish Slinger",
		Text = "Quick slippery fish.",
		Role = "Shot",
		Amount = 8,
		Shot = { Look = "Fish", Speed = 420, Arc = 0.15, Splash = 8 },
	},
	Sheepfold = { Name = "Woolly Padding", Text = "Protects this part of town.", Role = "Shield", Amount = 0.2 },
	ClayPit = {
		Name = "Mud Balls",
		Text = "Slows whoever they hit.",
		Role = "Shot",
		Amount = 6,
		Shot = { Look = "Crate", Speed = 300, Arc = 0.3, Splash = 10, Slow = 1.5 },
	},
	GrainFarm = {
		Name = "Pumpkin Catapult",
		Text = "Slow, heavy pumpkins.",
		Role = "Shot",
		Amount = 11,
		Shot = { Look = "Pumpkin", Speed = 230, Arc = 0.6, Splash = 18 },
	},
	HerbGarden = { Name = "First Aid", Text = "Mends buildings mid-fight.", Role = "Mend", Amount = 0.03 },
	CoalPit = {
		Name = "Coal Rockets",
		Text = "They pop when they land.",
		Role = "Shot",
		Amount = 8,
		Shot = { Look = "Firework", Speed = 360, Arc = 0.1, Splash = 16 },
	},
	OreMine = { Name = "Iron Knuckles", Text = "Shoves hit harder.", Role = "Shove", Amount = 0.15 },
	Sawmill = { Name = "Quick Hands", Text = "Volleys come faster.", Role = "Reload", Amount = 0.15 },
	Weaver = { Name = "Soft Walls", Text = "Protects this part of town.", Role = "Shield", Amount = 0.2 },
	Windmill = { Name = "Tailwind", Text = "Dash further, shove harder.", Role = "Shove", Amount = 0.2 },
	Bakery = { Name = "Warm Bread", Text = "More courage.", Role = "Heart", Amount = 12 },
	Brickworks = { Name = "Thick Walls", Text = "Protects this part of town.", Role = "Shield", Amount = 0.25 },
	SoapMaker = {
		Name = "Slippery Suds",
		Text = "Soap that sends giants sliding.",
		Role = "Shot",
		Amount = 6,
		Shot = { Look = "Water", Speed = 320, Arc = 0.3, Splash = 16, Push = 90 },
	},
	HeartForge = { Name = "Molten Fists", Text = "Shoves hit harder.", Role = "Shove", Amount = 0.2 },
	Toolsmith = { Name = "Handy People", Text = "Mends buildings mid-fight.", Role = "Mend", Amount = 0.06 },
	Cookhouse = { Name = "Hot Stew", Text = "More courage.", Role = "Heart", Amount = 14 },
	Brewery = { Name = "Stomping Songs", Text = "Stomps hit harder.", Role = "Stomp", Amount = 0.3 },
	Armory = { Name = "Sharp Edges", Text = "Shoves hit harder.", Role = "Shove", Amount = 0.25 },
	Jeweller = {
		Name = "Glitter Shot",
		Text = "A bright, quick shot.",
		Role = "Shot",
		Amount = 11,
		Shot = { Look = "Star", Speed = 460, Arc = 0, Splash = 12 },
	},
	Storehouse = { Name = "Ammo Store", Text = "Volleys come faster.", Role = "Reload", Amount = 0.25 },
	Market = { Name = "War Drums", Text = "Stomps hit harder.", Role = "Stomp", Amount = 0.5 },
	Lantern = {
		Name = "Fireworks",
		Text = "Rockets with a big bang.",
		Role = "Shot",
		Amount = 9,
		Shot = { Look = "Firework", Speed = 380, Arc = 0.05, Splash = 24 },
	},
	WayfarersHall = { Name = "Light Feet", Text = "Dash again sooner.", Role = "Dash", Amount = 0.25 },
	Tavern = { Name = "Big Talk", Text = "More courage.", Role = "Heart", Amount = 12 },
	BridgeHouse = { Name = "Repair Crew", Text = "Mends buildings mid-fight.", Role = "Mend", Amount = 0.1 },
	School = { Name = "Good Aim", Text = "Volleys come faster.", Role = "Reload", Amount = 0.2 },
	Springs = { Name = "Spring Armour", Text = "Protects this part of town.", Role = "Shield", Amount = 0.25 },
	Bathhouse = {
		Name = "Steam Clouds",
		Text = "Hot steam that slows giants.",
		Role = "Shot",
		Amount = 9,
		Shot = { Look = "Water", Speed = 280, Arc = 0.2, Splash = 24, Slow = 1.2 },
	},
	EchoHall = { Name = "War Song", Text = "Stomps hit harder.", Role = "Stomp", Amount = 0.4 },
	Watchtower = {
		Name = "Lookouts",
		Text = "Quick, well-aimed shots.",
		Role = "Shot",
		Amount = 10,
		Shot = { Look = "Firework", Speed = 460, Arc = 0.05, Splash = 6 },
	},
	Gatehouse = { Name = "Shut Gates", Text = "Protects this part of town well.", Role = "Shield", Amount = 0.3 },
	Barracks = { Name = "Brave Soldiers", Text = "A lot more courage.", Role = "Heart", Amount = 18 },
	Keep = { Name = "The Banner", Text = "So much courage.", Role = "Heart", Amount = 30 },
	SunTemple = {
		Name = "Sun Flare",
		Text = "A blazing shot.",
		Role = "Shot",
		Amount = 18,
		Shot = { Look = "Star", Speed = 400, Arc = 0, Splash = 24 },
	},
	RainOrgan = {
		Name = "Storm Chord",
		Text = "A wave that shoves everyone.",
		Role = "Shot",
		Amount = 12,
		Shot = { Look = "Water", Speed = 360, Arc = 0.1, Splash = 36, Push = 120 },
	},
	CoralPalace = {
		Name = "Whale Toss",
		Text = "It is what it sounds like.",
		Role = "Shot",
		Amount = 20,
		Shot = { Look = "Fish", Speed = 240, Arc = 0.6, Splash = 28 },
	},
	StarDome = {
		Name = "Falling Star",
		Text = "Drops ice from the sky.",
		Role = "Shot",
		Amount = 16,
		Shot = { Look = "Star", Speed = 280, Arc = 0.9, Splash = 24, Slow = 2 },
	},
	KiteTower = { Name = "Kite Wings", Text = "Dash again much sooner.", Role = "Dash", Amount = 0.5 },
	DreamGarden = { Name = "Lullaby Shield", Text = "Protects this part of town well.", Role = "Shield", Amount = 0.4 },
}

for _, weapon in Weapons do
	if weapon.Shot then
		table.freeze(weapon.Shot)
	end
	table.freeze(weapon)
end

return table.freeze({ Rules = table.freeze(BattleConfig), Weapons = table.freeze(Weapons) })
