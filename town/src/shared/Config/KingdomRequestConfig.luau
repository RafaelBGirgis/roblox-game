--!strict
-- What the people of the kingdom ask their golem for (KINGDOM.md). It replaces RequestConfig. One request is open at a
-- time and is always the next clear goal: Sim/Kingdom/Requests takes the first of this list that is not done yet.
local GridConfig = require(script.Parent.GridConfig)

type GridId = GridConfig.GridId

export type Request = {
	Text: string, -- the people talking to you, under about 60 characters
	Done: string,
	-- How it is measured. Totals, which count what is already there: "Build:<kind>" finished ones; "People" the most ever;
	-- "Rank:<rank>" people of it; "Rose:<rank>" houses of that level or higher; "Join:<grid>" its way is reached by road or
	-- tunnel; "Have:<good>" in the stores; "Castle" its rank; "Walls" and "Moat" share of the ring; "Keep" its level;
	-- "Sent" expeditions that ever set out; "Deep" the deepest level of the Deep the golem stood on; "Mined" pieces taken
	-- from its veins; "Power" steps bought at the anvil; "Army" soldiers.
	-- From the moment they asked: "Dig", "Road", "Water" and "Wall" cells painted; "Gain:<good>"; "Feel:<sensor>", "Rest" and
	-- "Friend" seconds.
	Goal: string,
	Amount: number,
	Reward: { [string]: number },
	Coins: number,
	Order: number,
	Repeat: boolean, -- may come back when everything else is done
	Grid: GridId?, -- where building mode opens for it
	Place: ("Meadow" | "RainValley" | "Lake" | "Mountain" | "Grove" | "Outcrop" | "OldMoss" | "DeepStair")?, -- where the marker points
}

local KingdomRequestConfig: { [string]: Request } = {}
local order = 0

local function ask(
	id: string,
	goal: string,
	amount: number,
	text: string,
	done: string,
	coins: number,
	reward: { [string]: number },
	more: { Grid: GridId?, Place: any, Repeat: boolean? }?
)
	order += 1
	KingdomRequestConfig[id] = {
		Text = text,
		Done = done,
		Goal = goal,
		Amount = amount,
		Reward = reward,
		Coins = coins,
		Order = order,
		Repeat = if more then more.Repeat == true else false,
		Grid = if more then more.Grid else nil,
		Place = if more then more.Place else nil,
	}
end

-- The first quarter of an hour: rock, roofs, water, food, daylight, roads, planks, a market -------------------------
ask(
	"FirstDig",
	"Dig",
	9,
	"Hello, golem! Dig us a room, right beside your heart?",
	"Look at that! Room for a house.",
	5,
	{ Wood = 4 },
	{ Grid = "Chest" }
)
ask(
	"FirstHouse",
	"Build:House",
	1,
	"Perfect! Now put a house in the room you dug.",
	"A home! We can hear your heart from bed.",
	5,
	{ Wood = 6 },
	{ Grid = "Chest" }
)
ask(
	"FirstWell",
	"Build:DripWell",
	1,
	"We're thirsty. Dig a bit more and build a drip well?",
	"You drip. We mean that kindly.",
	5,
	{ Wood = 8 },
	{ Grid = "Chest" }
)
ask(
	"FirstCellar",
	"Build:MushroomCellar",
	1,
	"And our bellies rumble. Mushrooms love the dark!",
	"Mushrooms! They grew while we looked.",
	5,
	{ Wood = 10 },
	{ Grid = "Chest" }
)
ask(
	"MoreHouses",
	"Build:House",
	2,
	"Our cousins want to move in. A second house?",
	"The cousins brought cake.",
	10,
	{ Wood = 8 },
	{ Grid = "Chest" }
)
ask(
	"SeeTheSun",
	"Join:LeftShoulder",
	1,
	"Dig to the way out, up on the side. We miss the sun!",
	"Daylight! And what a view!",
	10,
	{ Wood = 10 },
	{ Grid = "Chest" }
)
ask(
	"FirstRoad",
	"Road",
	5,
	"Draw a road up here, so that nobody gets lost.",
	"A road! It goes all the way to there!",
	10,
	{ Wood = 8 },
	{ Grid = "LeftShoulder" }
)
ask(
	"FirstTrees",
	"Build:TreeNursery",
	1,
	"Wood runs out. Plant a tree nursery beside the road?",
	"Small trees! Well. Large trees, to us.",
	10,
	{ Wood = 10 },
	{ Grid = "LeftShoulder" }
)
ask(
	"GatherWood",
	"Gain:Wood",
	30,
	"Go and stand by the big trees. We'll climb down!",
	"Timber!",
	10,
	{ Mushrooms = 10 },
	{ Place = "Grove", Repeat = true }
)
ask(
	"ThirdHouse",
	"Build:House",
	3,
	"Word gets around. Room for one more family?",
	"They walked for a week. You are worth it.",
	10,
	{ Wood = 10 }
)
ask(
	"FirstLamp",
	"Build:CaveLamp",
	1,
	"It's cosy in here, but dark. Hang up a cave lamp?",
	"Ooh. So that's what your ribs look like.",
	10,
	{ Wood = 8 },
	{ Grid = "Chest" }
)
ask(
	"TenPeople",
	"People",
	10,
	"Ten of us would make it a proper town. Any free beds?",
	"Ten! We had to start a second page.",
	15,
	{ Wood = 14 }
)
ask(
	"FirstMarket",
	"Build:Market",
	1,
	"Let's have a market, near the houses, on the road.",
	"Three turnips for a button! What a day.",
	15,
	{ Wood = 14 }
)
ask(
	"FirstSawmill",
	"Build:Sawmill",
	1,
	"A sawmill! Wood in, planks out. Running turns the saw.",
	"Zzzzing! Mind your fingers.",
	15,
	{ Planks = 4 }
)
ask(
	"FirstQuarry",
	"Build:Quarry",
	1,
	"Stone lasts. May we cut a little out of you?",
	"Did that tickle? Sorry.",
	15,
	{ Stone = 8 },
	{ Grid = "Chest" }
)
ask(
	"FirstRise",
	"Rose:Crafters",
	1,
	"One house has all it needs. Its people want to rise!",
	"Look at us. We have a chimney now!",
	25,
	{ Planks = 6 }
)

-- Crafters: wool, clay, grain, coal and herbs, a tavern and a school -------------------------------------------------
ask(
	"FirstStore",
	"Build:Storehouse",
	1,
	"Barrels in the bath, planks in the bed. A storehouse?",
	"So THAT is what the floor looks like.",
	15,
	{ Wood = 20 }
)
ask(
	"Eighteen",
	"People",
	18,
	"More beds, more hands. Can we be eighteen?",
	"Eighteen, and one is learning the tuba. Sorry.",
	20,
	{ Wood = 20 }
)
ask(
	"FirstSheep",
	"Build:Sheepfold",
	1,
	"The nights are cold up here. A sheepfold for wool?",
	"One sheep. Two sheep. Three... zzz.",
	15,
	{ Wood = 16 }
)
ask(
	"FirstWeaver",
	"Build:Weaver",
	1,
	"Wool itches. A weaver would make it cloth!",
	"Trousers! For everybody!",
	20,
	{ Planks = 8 }
)
ask(
	"FindRain",
	"Feel:Rain",
	10,
	"A cloud hangs in the west. Stand under it a while?",
	"Rain! Glorious rain!",
	15,
	{ Wood = 10 },
	{ Place = "RainValley", Repeat = true }
)
ask(
	"FirstHall",
	"Build:WayfarersHall",
	1,
	"Some of us want to see the world. A Wayfarers' Hall?",
	"Boots on! Sandwiches packed!",
	25,
	{ Planks = 8 }
)
ask(
	"FirstExpedition",
	"Sent",
	1,
	"Send a few of us out to gather. We'll be careful!",
	"Bye! We'll bring you something nice!",
	25,
	{ Wood = 20 }
)
ask(
	"MoreCrafters",
	"Rose:Crafters",
	3,
	"Bakers and builders are Crafters. Raise three houses?",
	"Three chimneys. We waved from all of them.",
	25,
	{ Planks = 8 }
)
ask(
	"TwentySix",
	"People",
	26,
	"Can we be twenty-six? There's bread in it for you.",
	"Twenty-six! The tuba has company now.",
	25,
	{ Planks = 10 }
)
ask(
	"FirstFarm",
	"Build:GrainFarm",
	1,
	"We dream of bread. It starts with a field in the sun.",
	"The soil on you is wonderful.",
	20,
	{ Wood = 20 }
)
ask(
	"FirstWindmill",
	"Build:Windmill",
	1,
	"A windmill, for flour! It loves the wind you make.",
	"Now run, giant, run!",
	20,
	{ Stone = 10 }
)
ask(
	"FirstBakery",
	"Build:Bakery",
	1,
	"Flour, water, fire: a bakery! It needs Crafters.",
	"The first loaf is for you. It's a crumb. Sorry.",
	30,
	{ Planks = 8 }
)
ask(
	"MeetMoss",
	"Friend",
	8,
	"Someone else has a town! Stand still beside Old Moss.",
	"We made friends!",
	25,
	{ Stone = 15 },
	{ Place = "OldMoss" }
)
ask(
	"FirstDeep",
	"Deep",
	1,
	"A stair in the meadow goes down, down, down. Shall we look?",
	"It's dark, it glitters, and something growled. Brilliant!",
	30,
	{ Mushrooms = 15 },
	{ Place = "DeepStair" }
)
ask(
	"FirstHaul",
	"Mined",
	20,
	"There's coal and ore down there! Break some off for us?",
	"A bag full! Bring it to a lift, and it's ours.",
	30,
	{ Coal = 6 },
	{ Place = "DeepStair" }
)
ask(
	"FirstPower",
	"Power",
	1,
	"There's an anvil in the camp below. Make yourself stronger!",
	"Feel that! No, not so hard. Ow.",
	30,
	{ Ore = 6 },
	{ Place = "DeepStair" }
)
ask(
	"FirstClay",
	"Build:ClayPit",
	1,
	"Bricks begin as mud. Dig us a clay pit?",
	"Everyone is brown up to the ears.",
	20,
	{ Wood = 20 }
)
ask(
	"ThirtyTwo",
	"People",
	32,
	"The other shoulder looks nice too. Can we be thirty-two?",
	"We put flags on it. It's ours. Yours. Ours.",
	25,
	{ Planks = 10 }
)
ask(
	"FirstTavern",
	"Build:Tavern",
	1,
	"Crafters work hard and sing badly. A tavern?",
	"La la LAAA! You hummed along!",
	25,
	{ Planks = 8 }
)
ask(
	"FirstCoal",
	"Build:CoalPit",
	1,
	"Ovens want coal. There is some in your deep rock.",
	"Black gold! Black socks, too.",
	25,
	{ Stone = 10 }
)
ask(
	"FirstBricks",
	"Build:Brickworks",
	1,
	"Clay and coal, and the fire goes whoosh. A brickworks?",
	"The first brick! We gave it a name.",
	30,
	{ Clay = 15 }
)
ask(
	"FirstHerbs",
	"Build:HerbGarden",
	1,
	"Somebody smells. We won't say who. A herb garden?",
	"Mint! Thyme! And one very happy snail.",
	20,
	{ Wood = 20 }
)
ask(
	"FirstSoap",
	"Build:SoapMaker",
	1,
	"Herbs and water make soap. Please. It's the tuba man.",
	"Bubbles! He's a new man. He's a lovely man.",
	30,
	{ Planks = 8 }
)
ask(
	"FirstCrafters",
	"Rank:Crafters",
	24,
	"Twenty-four Crafters, and we could run a forge!",
	"So many aprons on the washing line.",
	35,
	{ Bricks = 6 }
)
ask(
	"Fifty",
	"People",
	50,
	"Can we be fifty? We promise to wipe our feet.",
	"Fifty! We didn't all wipe our feet.",
	40,
	{ Bricks = 8 }
)
ask(
	"FirstSchool",
	"Build:School",
	1,
	"Our children count on their toes. Build a school?",
	"Lesson one: the ground is alive. Be polite.",
	40,
	{ Planks = 10 }
)
ask(
	"HoldStill",
	"Rest",
	12,
	"Festival tonight. Please hold very still.",
	"Best festival ever.",
	30,
	{ Mushrooms = 20 },
	{ Repeat = true }
)

-- Ore, iron, tools: the way to Guildfolk -----------------------------------------------------------------------------
ask(
	"ReachArm",
	"Join:LeftArm",
	1,
	"Your arm glitters inside. Road to it, across the shoulder?",
	"It swings! We're holding on!",
	40,
	{ Stone = 20 },
	{ Grid = "LeftShoulder" }
)
ask(
	"FirstOre",
	"Build:OreMine",
	1,
	"Ore! An ore mine works best in your arms.",
	"Clonk. Clonk. Clonk. Ooh, shiny.",
	40,
	{ Ore = 8 },
	{ Grid = "LeftArm" }
)
ask(
	"Sixty",
	"People",
	64,
	"Can we be sixty-four? A forge wants a lot of helpers.",
	"Sixty-four! The queue for the bath is a landmark.",
	45,
	{ Bricks = 8 }
)
ask(
	"FirstForge",
	"Build:HeartForge",
	1,
	"Your heart could melt rock. A forge beside it?",
	"Clang! Clang! In time with you.",
	50,
	{ Iron = 6 },
	{ Grid = "Chest" }
)
ask(
	"GoClimb",
	"Feel:Cold",
	8,
	"We've never seen snow. Climb the mountain?",
	"It's cold! It's perfect!",
	30,
	{ Stone = 20 },
	{ Place = "Mountain", Repeat = true }
)
ask(
	"Eighty",
	"People",
	88,
	"Eighty-eight of us would need a proper toolsmith.",
	"Eighty-eight! Somebody brought a second tuba.",
	50,
	{ Bricks = 10 }
)
ask(
	"FirstTools",
	"Build:Toolsmith",
	1,
	"We broke the hammer. A toolsmith, with iron?",
	"Now we have a hammer for every nail.",
	50,
	{ Tools = 3 }
)
ask(
	"FirstGuild",
	"Rose:Guildfolk",
	1,
	"A happy Crafter house wants to rise. Bricks and tools!",
	"We have a guild! It has a secret handshake.",
	80,
	{ Bricks = 10 }
)
ask(
	"SecondLevel",
	"Deep",
	2,
	"The Deep has a second floor. Find the shaft down?",
	"Even darker! Who puts a mushroom there?",
	60,
	{ Coal = 20 },
	{ Place = "DeepStair" }
)

-- Guildfolk: stew, ale, baths and music, then a Keep -----------------------------------------------------------------
ask(
	"FirstPond",
	"Water",
	6,
	"Paint some water on you. A pond, a river, you choose!",
	"There's a duck already. Where did it come from?",
	30,
	{ Fish = 10 }
)
ask(
	"FirstDock",
	"Build:FishingDock",
	1,
	"Fish! Put a dock beside the water you painted.",
	"He caught a boot. He is keeping it.",
	30,
	{ Fish = 15 }
)
ask(
	"StewPeople",
	"People",
	95,
	"Room for ninety-five? Somebody's aunt is on her way.",
	"Auntie is here. Stand up straight.",
	60,
	{ Bricks = 14 }
)
ask(
	"FirstStew",
	"Build:Cookhouse",
	1,
	"Guildfolk want stew: mushrooms, fish, one big pot.",
	"Second helpings! Third helpings!",
	60,
	{ Planks = 14 }
)
ask(
	"GoSwim",
	"Feel:Submerged",
	6,
	"Teach us to swim! Wade into the lake.",
	"Splash! Again, again!",
	40,
	{ Fish = 20 },
	{ Place = "Lake", Repeat = true }
)
ask(
	"BathFull",
	"People",
	115,
	"A hundred and fifteen could fill a bathhouse. Shall we?",
	"A hundred and fifteen! Nobody knows everybody any more.",
	60,
	{ Bricks = 14 }
)
ask(
	"FirstAle",
	"Build:Brewery",
	1,
	"Grain, herbs and patience. A brewery?",
	"To the giant! To the giant's knees!",
	60,
	{ Grain = 20 }
)
ask(
	"FirstBath",
	"Build:Bathhouse",
	1,
	"A bathhouse, with real soap! Guildfolk insist.",
	"We are wrinkled and very, very happy.",
	70,
	{ Soap = 10 }
)
ask(
	"MoreGuild",
	"Rank:Guildfolk",
	20,
	"Twenty Guildfolk could plan a castle. Raise more houses?",
	"They have a plan. It has a lot of towers.",
	90,
	{ Tools = 6 }
)
ask(
	"FirstArmory",
	"Build:Armory",
	1,
	"Some giants throw ropes at us. An armory, just in case?",
	"The first spear is a spoon. The second is better.",
	80,
	{ Weapons = 4 }
)
ask(
	"FirstBarracks",
	"Build:Barracks",
	1,
	"Barracks! For brave people, and for Uncle Bo.",
	"Left, right, left! Other left, Bo!",
	90,
	{ Weapons = 4, Bread = 12 }
)
ask(
	"FirstSoldiers",
	"Army",
	3,
	"Beds, boots, bread: train three soldiers in the barracks.",
	"Three heroes! They already polished your toe.",
	120,
	{ Weapons = 4 }
)
ask(
	"Hundred",
	"People",
	130,
	"A hundred and thirty of us! Then we'd need music.",
	"We counted twice. It took all day.",
	90,
	{ Bricks = 20 }
)
ask(
	"FirstEcho",
	"Build:EchoHall",
	1,
	"We want to sing where it echoes. Build an Echo Hall?",
	"We sang, and all of you sang back.",
	90,
	{ Planks = 20 }
)
ask(
	"KeepPeople",
	"People",
	200,
	"Two hundred of us, and we could dare to build a Keep.",
	"There's a flag. It needs something to fly from.",
	120,
	{ Bricks = 30 }
)
ask(
	"FirstKeep",
	"Build:Keep",
	1,
	"It's time. Stone and bricks for a Keep, on open ground!",
	"A castle! Well, the middle bit of one.",
	200,
	{ Stone = 60 }
)

-- The castle and the Courtiers ---------------------------------------------------------------------------------------
ask(
	"TheWalls",
	"Walls",
	1,
	"A Keep wants walls all round. A gate goes over the road.",
	"Closed! Who's there? Nobody! Marvellous!",
	200,
	{ Bricks = 30 }
)
ask(
	"TheMoat",
	"Moat",
	1,
	"And water around the walls! A road may cross it.",
	"The duck has moved in. It pays no rent.",
	200,
	{ Fish = 30 }
)
ask(
	"TheTowers",
	"Build:Watchtower",
	2,
	"Two watchtowers, please. One is just lonely.",
	"We can see tomorrow from up here!",
	150,
	{ Planks = 30 }
)
ask(
	"TheGate",
	"Build:Gatehouse",
	1,
	"And a gatehouse in the wall, over the road.",
	"Knock knock! ...Now you say who's there.",
	150,
	{ Iron = 10 }
)
ask(
	"Audience",
	"People",
	225,
	"Two hundred and twenty-five! A court needs an audience.",
	"The queue for the bath has its own shop.",
	200,
	{ Tools = 10 }
)
ask(
	"FirstJewels",
	"Build:Jeweller",
	1,
	"Courtiers sparkle. A jeweller, for gems and iron?",
	"Tiny crowns! Slightly too tiny crowns!",
	200,
	{ Gems = 3 }
)
ask(
	"FirstCourt",
	"Rose:Courtiers",
	1,
	"A Guildfolk house has everything. Almost. One jewel?",
	"My lords, my ladies, my goodness!",
	300,
	{ Jewels = 3 }
)
ask(
	"KeepRises",
	"Keep",
	2,
	"The court is squeezed in like socks. A bigger Keep?",
	"There's a room just for hats!",
	300,
	{ Tools = 10 }
)
ask(
	"TheCourt",
	"Rank:Courtiers",
	40,
	"Forty Courtiers would make a proper ball. Shall we?",
	"They danced until your ribs shook.",
	400,
	{ Gems = 5 }
)
ask(
	"TheCastle",
	"Castle",
	5,
	"The finest castle on any giant: a third floor for the Keep!",
	"We are a kingdom. You are our kingdom.",
	1000,
	{ Jewels = 10 }
)

-- For the fun of it, again and again ---------------------------------------------------------------------------------
ask(
	"RunFast",
	"Feel:Speed",
	12,
	"Faster, giant! We want wind in our hair!",
	"Wheee! My hat! Never mind my hat!",
	40,
	{ Flour = 15 },
	{ Repeat = true }
)
ask(
	"GatherOre",
	"Gain:Stone",
	25,
	"Those grey rocks look useful. Stand beside them?",
	"Heave! Ho! Ow! Heave!",
	40,
	{ Ore = 10 },
	{ Place = "Outcrop", Repeat = true }
)
ask(
	"SeeMoss",
	"Friend",
	15,
	"Old Moss has news. He says it slowly. Visit him?",
	"It was about soup. All of it.",
	50,
	{ Wood = 30 },
	{ Place = "OldMoss", Repeat = true }
)

for _, request in KingdomRequestConfig do
	table.freeze(request)
end

return table.freeze(KingdomRequestConfig)
