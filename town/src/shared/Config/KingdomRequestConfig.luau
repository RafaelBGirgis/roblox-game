--!strict
-- What the people of the kingdom ask their golem for (KINGDOM.md). It replaces RequestConfig. One request is open at a
-- time and is always the next clear goal: Sim/Kingdom/Requests takes the first of this list that is not done yet.
local GridConfig = require(script.Parent.GridConfig)

type GridId = GridConfig.GridId

export type Request = {
	Text: string, -- the people talking to you, under about 60 characters
	Done: string,
	-- How it is measured. Totals, which count what is already there: "Build:<kind>" finished ones; "People" the most ever;
	-- "Rank:<rank>" people of it; "Rose:<rank>" houses of that level or higher; "Raised:<kind>" the highest level of one; "Join:<grid>" its way is reached by road or
	-- tunnel; "Have:<good>" in the stores; "Castle" its rank; "Walls" and "Moat" share of the ring; "Keep" its level;
	-- "Sent" expeditions that ever set out; "Storey:<grid>" its stairs stand; "Deep" the deepest level of the Deep the golem stood on; "Mined" pieces taken
	-- from its veins; "Power" steps bought at the anvil; "Army" soldiers; "Wonder" wonders that stand; "Traded" caravans that ever set
	-- out; "Fought" whole rounds on Battle Isle; "Packed" levels of rock on the golem; "Depth" the deepest floor of the endless depths.
	-- From the moment they asked: "Mark" cells marked to be dug; "Dig" cells dug; "Floor", "Road", "Water" and "Wall" cells painted; "Gain:<good>"; "Feel:<sensor>", "Rest" and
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

-- The first quarter of an hour. It leads both ways: they dig what is marked while the golem builds outside -------------
ask(
	"FirstDig",
	"Mark",
	12,
	"Hello, golem! Mark us a room to dig, beside your heart?",
	"Picks out! Dig, dig, dig. You go on, we've got this.",
	5,
	{ Wood = 4 },
	{ Grid = "Chest" }
)
ask(
	"FirstHouse",
	"Build:House",
	1,
	"Now a house in the sun, by the road out there?",
	"A home with a view! We waved at your ear.",
	5,
	{ Wood = 6 },
	{ Grid = "LeftShoulder" }
)
ask(
	"FirstWell",
	"Build:DripWell",
	1,
	"Thirsty work! Put a drip well in the room we dug.",
	"You drip. We mean that kindly.",
	5,
	{ Wood = 8 },
	{ Grid = "Chest" }
)
ask(
	"FirstRoad",
	"Road",
	5,
	"Make the road out on your shoulder a bit longer?",
	"A road! It goes all the way to there!",
	10,
	{ Wood = 8 },
	{ Grid = "LeftShoulder" }
)
ask(
	"FirstCellar",
	"Build:MushroomCellar",
	1,
	"Our bellies rumble. Build us a mushroom cellar in here!",
	"Mushrooms! They grew while we looked.",
	5,
	{ Wood = 10 },
	{ Grid = "Chest" }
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
	"MoreHouses",
	"Build:House",
	2,
	"Our cousins want to move in. A second house?",
	"The cousins brought cake.",
	10,
	{ Wood = 8 },
	{ Grid = "LeftShoulder" }
)
ask(
	"BigDig",
	"Mark",
	40,
	"Mark a whole hall for us. We'll dig while you see the world.",
	"That will take a while. We packed sandwiches.",
	10,
	{ Wood = 8 },
	{ Grid = "Chest" }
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
	{ Wood = 10 },
	{ Grid = "LeftShoulder" }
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
	"FirstFloor",
	"Floor",
	5,
	"One room above the other! Lay a floor across a tall cave?",
	"Upstairs! We have an UPSTAIRS!",
	10,
	{ Wood = 10 },
	{ Grid = "Chest" }
)
ask(
	"SecondFloor",
	"Storey:Chest2",
	1,
	"It gets tight in here. Stairs to a floor above our heads?",
	"Upstairs! We have an UPSTAIRS!",
	20,
	{ Wood = 30 },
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
	{ Wood = 14 },
	{ Grid = "LeftShoulder" }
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
	"Lead a hero and a few of us down the stair in the meadow?",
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
	"Take the lift up to the camp. Its anvil makes you stronger!",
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
	"There's talk of your other shoulder. Can we be thirty-two?",
	"Thirty-two! The tuba is now a brass band.",
	25,
	{ Planks = 10 }
)
ask(
	"OtherShoulder",
	"Join:RightShoulder",
	1,
	"Mark a tunnel to your other shoulder? We'll do the rest.",
	"Two shoulders! Twice the sheep!",
	25,
	{ Wood = 25 },
	{ Grid = "Chest" }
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
	"FirstCaravan",
	"Traded",
	1,
	"Harrowmead buys wood and stone. Send them a caravan?",
	"The wagons are off! Wave! No, gently!",
	25,
	{ Wood = 15 }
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
	"FirstFight",
	"Fought",
	1,
	"Giants wrestle on Battle Isle. Shall we try one round?",
	"What a round! We found your left ear in a tree.",
	40,
	{ Stone = 20 }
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
	"FirstRock",
	"Packed",
	1,
	"You could be bigger! Pack some rock onto your shape?",
	"Look at you! We had to move the ladder.",
	30,
	{ Stone = 15 }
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
	"Soup night, giant. Please hold very still.",
	"Not one bowl was dropped.",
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
	"DeepRoom",
	"Dig",
	60,
	"A forge wants a hall of its own. Sixty cells, deep down?",
	"Our arms are longer than this morning.",
	45,
	{ Stone = 20 },
	{ Grid = "Chest" }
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
	"The Deep has a second level. Lead us to the shaft down?",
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
	"ReachBack",
	"Join:Back",
	1,
	"Three gardens on your back! Is there a way through?",
	"We found a scarf back there. It's enormous.",
	60,
	{ Bricks = 14 },
	{ Grid = "Chest" }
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
	"ReachSkull",
	"Join:Skull",
	1,
	"What goes on in your head? We'd like to dig up and see.",
	"It's roomy! In a good way.",
	90,
	{ Gems = 2 },
	{ Grid = "Chest" }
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
	"ReachCrown",
	"Join:Crown",
	1,
	"Up through your head to the top! What a place for a castle.",
	"We can see the sea. We can see TWO seas!",
	100,
	{ Bricks = 20 },
	{ Grid = "Skull" }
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

-- A kingdom that fills the whole golem ---------------------------------------------------------------------------------
ask(
	"BusyBarracks",
	"Army",
	8,
	"Eight soldiers could guard the heart in turns.",
	"They guard it so well that nobody finds it. Even them.",
	250,
	{ Weapons = 8 }
)
ask(
	"ThreeHundred",
	"People",
	300,
	"Three hundred! We'd have a queue for the queue.",
	"It has a very good atmosphere, that queue.",
	300,
	{ Bricks = 40 }
)
ask(
	"ReachLeg",
	"Join:LeftLeg",
	1,
	"All the way down to your knees! There's coal, they say.",
	"Deep, dark and a bit ticklish. For you.",
	300,
	{ Coal = 40 },
	{ Grid = "Chest" }
)
ask(
	"GreatStores",
	"Build:Storehouse",
	5,
	"Five storehouses, and nothing stands in the rain.",
	"We lost Uncle Bo in the third one. Found him!",
	300,
	{ Planks = 40 }
)
ask(
	"ThirdLevel",
	"Deep",
	3,
	"Further down it glows, they say. Shall we look?",
	"Mushrooms as big as houses! Can we live there? No?",
	300,
	{ Gems = 3 },
	{ Place = "DeepStair" }
)
ask(
	"GuildTown",
	"Rank:Guildfolk",
	200,
	"Two hundred Guildfolk! Imagine the handshakes.",
	"It took all day. Nobody was left out.",
	400,
	{ Tools = 15 }
)
ask(
	"FinerStore",
	"Raised:Storehouse",
	2,
	"The storehouse creaks. A second floor for it?",
	"Now we can lose things on two floors.",
	200,
	{ Planks = 40 }
)
ask(
	"FourHundred",
	"People",
	400,
	"Four hundred of us, and every one has a favourite toe.",
	"It's the left big one. It wasn't close.",
	400,
	{ Bricks = 50 }
)
ask(
	"Wonder",
	"Wonder",
	1,
	"We dream of a wonder. Live your way, and we'll build it!",
	"People come from far away just to stand and point.",
	600,
	{ Jewels = 4 }
)
ask(
	"GreatHall",
	"Dig",
	250,
	"The biggest cave there ever was! Take your time. We will.",
	"We shouted in it. It's still coming back.",
	400,
	{ Gems = 4 }
)
ask(
	"KeepGrandest",
	"Keep",
	4,
	"One more floor for the Keep. The hats need a room, too.",
	"The hats are very happy.",
	800,
	{ Jewels = 8 }
)
ask(
	"StrongGolem",
	"Power",
	20,
	"Twenty steps at the anvil, and nothing can shake us.",
	"You flexed! We all fell over. Worth it.",
	500,
	{ Iron = 30 },
	{ Place = "DeepStair" }
)
ask(
	"ReachOtherLeg",
	"Join:RightLeg",
	1,
	"The other knee is jealous. A tunnel down there too?",
	"Now you're the same on both sides. How elegant.",
	400,
	{ Coal = 40 },
	{ Grid = "Chest" }
)
ask(
	"SixtyHouses",
	"Build:House",
	60,
	"Sixty houses! Somebody will have to number them.",
	"He started at the wrong end. Don't tell him.",
	600,
	{ Bricks = 60 }
)
ask(
	"FinerMarket",
	"Raised:Market",
	3,
	"Our market could be the finest on any golem. Raise it twice?",
	"Seven kinds of turnip! SEVEN!",
	300,
	{ Cloth = 30 }
)
ask(
	"SixHundred",
	"People",
	600,
	"Six hundred! We need a bigger group picture.",
	"Half of us blinked.",
	600,
	{ Tools = 20 }
)
ask(
	"GrandArmy",
	"Army",
	20,
	"Twenty soldiers, and a parade every Tuesday?",
	"It's Tuesday every day now.",
	600,
	{ Weapons = 15 }
)
ask(
	"GrandCourt",
	"Rank:Courtiers",
	150,
	"A hundred and fifty Courtiers. Think of the wigs!",
	"A bird has moved into one. It pays rent.",
	1000,
	{ Gems = 10 }
)
ask(
	"FinerTowers",
	"Raised:Watchtower",
	3,
	"Taller watchtowers! As tall as they go.",
	"We can see the day after tomorrow!",
	400,
	{ Iron = 30 }
)
ask(
	"EightHundred",
	"People",
	800,
	"Eight hundred. You must feel us walking by now.",
	"Sorry. We'll wear socks.",
	800,
	{ Bricks = 80 }
)
ask(
	"LastLevel",
	"Deep",
	5,
	"Nobody has ever seen the bottom of the Deep. Nobody yet.",
	"It's warm down there. Like a heart.",
	1000,
	{ Gems = 10 },
	{ Place = "DeepStair" }
)
ask(
	"EndlessStart",
	"Depth",
	6,
	"There's a shaft under the bottom! Where does THAT go?",
	"There is no bottom. There never was. Let's go again!",
	1000,
	{ Gems = 10 },
	{ Place = "DeepStair" }
)
ask(
	"KeepPalace",
	"Keep",
	5,
	"The Keep could be a palace. Our purse is heavy enough.",
	"There's a room for the tuba, with a very thick door.",
	1000,
	{ Jewels = 10 }
)
ask(
	"Thousand",
	"People",
	1000,
	"A thousand people on one golem. Shall we be a legend?",
	"A thousand! They'll sing about you. We'll start.",
	3000,
	{ Jewels = 20 }
)
ask(
	"ThreeWonders",
	"Wonder",
	3,
	"One wonder is lonely. Three would be a view!",
	"Pilgrims! They want to know where the shop is.",
	3000,
	{ Jewels = 10 }
)
ask(
	"GreatCourt",
	"Rank:Courtiers",
	400,
	"Four hundred Courtiers, and not one spare chair. Try?",
	"They sit in turns. It's all very graceful.",
	4000,
	{ Gems = 15 }
)
ask(
	"KeepCrown",
	"Keep",
	6,
	"The last floor of the palace, right under the clouds?",
	"A cloud came in. We gave it a chair.",
	3000,
	{ Jewels = 20 }
)
ask(
	"FifteenHundred",
	"People",
	1500,
	"Fifteen hundred! There has never been a golem like you.",
	"We asked the oldest giant. He said: never. Ever.",
	6000,
	{ Jewels = 30 }
)
ask(
	"DigMore",
	"Dig",
	120,
	"There's always room for one more cave. Dig with us?",
	"And another one! We should write down where they are.",
	80,
	{ Stone = 30 },
	{ Repeat = true }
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
