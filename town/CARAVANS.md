# Caravan war (mode `Caravans`)

One of the six modes Rafael wanted to try (WAR.md). Every side has a depot on the meadow and sends war wagons along the roads to a
little kingdom and back. What comes home is yours. So is what you take from a broken wagon of somebody else.

These are wagons of the war's own. The town's trade caravans (TRADE.md) go on as always, and nobody can touch them.

## One war

1. You get a depot, three squads and a key for each market. A tap sends three wagons there; two convoys can be on the road at once.
2. The far market pays a little more a second than the near one, but the road is longer and there is more to lose.
3. On the way there a wagon carries 40 % of its gold in goods, on the way home all of it. At the market nobody can touch it.
4. A foe within 26 studs stops a convoy. Its guards fight back a little; squads told to defend a wagon walk along with it.
   Beside your own golem your wagons walk a quarter faster.
5. A broken wagon leaves its gold on the road for 45 seconds. Whoever stands there alone for a moment has it, its owner too.
6. Gold also pays for new squads (`SuppliesPerGold`). The first with 1,000 gold wins, or whoever has the most after ten minutes.

Alone you play against **the Tollmaster**, whose wagons go from Sallowmere across the meadow. His captain guards his own convoys, cuts
yours off where he can, and waits beside your road where he can't. With two to four players everybody is against everybody, and he stays away.

## Files

| | |
| --- | --- |
| `Config/Modes/Caravans` | every number |
| `Sim/War/Caravans` | the rules of roads and gold, and the captain. Pure |
| `server/Modes/Caravans` | wagons as bodies of WarSim, orders to the captain's squads, words, the result |
| `client/Modes/Caravans` | wagons with their oxen (`Wagons`), the keys and the gold (`Panel`) |
| `tests/war_caravans_test`, `_run`, `_ui` | the rules; whole wars on the real server with pretend players; its keys on 10 screens |

To remove it: delete these and its entry in `Config/ModeConfig`.
