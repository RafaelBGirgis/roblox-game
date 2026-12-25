# Trade with the little kingdoms

Rafael, 2026-12-25: "add little kingdoms in the overworld also, and then you can have trade caravans that go from the golem to
those kingdoms to, I guess, get a sort of income also."

## One trip

1. A finished **Market** with a road sends caravans, from 33 people on (`UnlockConfig.Steps.Trade`).
2. The player picks a kingdom, one of the three goods it wants, and what to bring home: coins, or one of its two goods.
3. The goods leave the stores and the price is agreed at once. Wagons walk along `Land.Roads` from where the golem stands to
   the gate, stay half a minute, and walk back to wherever the golem is by then.
4. Coins or goods come in by themselves. What has no room in the stores is paid in coins.

The nearest trip takes 2.5 minutes, the farthest about 16. "Again and again" sends them out anew as long as a quarter of what
the stores can hold stays at home.

## Rules (`Config/TradeConfig`, `Sim/Trade`)

- **Kingdoms** (`Config/RealmConfig`; "Realm" in code, because KingdomState is the player's own town): one in each region but
  Giants' Rest. Harrowmead is known from the start. To the others the golem has to walk once, when their region is open.
- **Price** = worth of the good, times how far it was carried (0.7 to 1.6), friendship (up to +25%), one good they are eager for
  (+35%, another every 15 minutes), and how full they are (down to half; hungry again after 25 minutes).
- **Friends**: after 3, 10 and 25 trips to a kingdom, each time with a gift.
- **Size**: one caravan, a second at 70 people, a third at 180; one to four wagons (120, 250, 500 people).
- **Away**: who is on the road comes home. Caravans that go again and again earn on for as long as the homes do
  (`AwayCoinMinutes`), at the price of a full market, for goods the town makes itself.
- **Balance**, played by `tests/kingdom_bot.luau` with `trade = true`, which never lets a caravan rest: 3,550 coins in 150
  minutes, about 24 a minute, while homes pay 13 a minute at 60 people and 280 at 420. The Keep came at 73 minutes, not 92.

## Who does what

| File | |
| --- | --- |
| `World/TradeRoute` | the way along the roads, the same on server and client |
| `Services/TradeService` | where each golem stands; the first visit to a gate |
| `Services/TownService` | the remotes `SendCaravan` and `CaravanAgain` |
| `Controllers/CaravanController` | draws the wagons: `TradeConfig.Look.Most` at once, 11 parts each |
| `Controllers/RealmController` | draws a kingdom when the camera is within 1,000 studs: 89 parts, fewer on Low |
| `Controllers/TradeController`, `Ui/TradeView`, `Ui/TradeLayout` | the sheet. It shares the HUD's "Trips" key with the expeditions |
| `art/world/trade.py`, `art/world/realm.py` | the models |

The overworld's makers own the places and looks: change `RealmConfig` and `RealmController` freely. The wagons only need `Gate`,
`Road` (where the lane leaves a road of `RegionConfig.Roads`) and an open gate 12 studs wide.

## Open

- The overworld thread builds the real castles (`server/World/Realms.luau`), bridges, a flat yard for each kingdom and a better place
  for Rustgate (now on a slope, its walls climb 34 studs). When they are joined, `RealmController` and `art/world/realm.py` go.
- Until the bridges stand, a raft carries wagons over water at five places (x, z): 448,2395 to 334,2211; -16,919 to -26,880;
  63,479 to 68,431; -1267,616 to -1168,406; -1071,334 to -782,283.
- Not yet seen in Roblox, nor measured on a phone.

Tests: `trade_test` (rules, roads, saves), `trade_ui` (the sheet on ten screens), `trade_run` (wagons and kingdoms).
