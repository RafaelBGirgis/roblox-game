# Score game kit

Server parts that any small solo score game needs: ready to build Knock Them In or Blow Out Your Candles on, and to fill
the gaps in the finished builds of Flatten Everything and The Bag Hits Back. Nothing here is part of Sky Orchard: its
project file doesn't include this folder. The kit does use Sky Orchard's `src/shared/Util`, unchanged.

| Service | What it does |
|---|---|
| `ProfileService` | One save per player, open on one server at a time. Survives outages, crashes, quick rejoins and shutdowns. |
| `RoundService` | A player's run: `Begin`, `AddPoints`, `Finish`. Keeps the best score and counts runs. |
| `BoardService` | All-time, weekly and daily global boards, plus "Best" in the player list. |
| `DailyService` | Days played and days in a row; `NewDay` fires once a day. |
| `PurchaseService` | Developer products, granted once and confirmed only when stored. |
| `AnalyticsEventService` | Funnel (joined, first run, second run, fifth run), run length and score, second day. |

It has no screens, sounds or board models: those belong to the game's own look.

## Using it

1. Copy `kit/src` into the game, and `src/shared/Util` into its `Shared` folder.
2. In `KitConfig.luau`, rename every data store. Pick the names once: a new name later means everyone starts over.
3. Add the game's own save fields to `ProfileTemplate.luau`.
4. Call the run service from the game's server script:

```lua
RoundService:Begin(player)
RoundService:AddPoints(player, 100) -- whenever the server sees something scored
local result = RoundService:Finish(player) -- Score, Best, PreviousBest, IsNewBest, RunNumber, Seconds
```

If only the client can know the score, use `RoundService:FinishClaimed(player, score)`. It refuses every score until
`KitConfig.RunRules` is set, and then only catches impossible scores, so prefer server scoring for anything on a global
board. Rate limit the remote (see `src/shared/Config/RemoteConfig.luau`).

Scores are whole numbers. For a timed game, set `LowerIsBetter` and score milliseconds.

Every run counts for every board. A game with a separate daily challenge needs its own board for it, which the kit
doesn't do yet.

## Adding it to a game that already saves

Flatten Everything and The Bag Hits Back have their own saving, boards and score checks. Keep those. What they lack is
purchases, analytics and a streak: `PurchaseService`, `AnalyticsEventService` and `DailyService`. Never run
`ProfileService` next to another save system. Instead, give the three a small `ProfileService` module that wraps the game's
own saving:

- `ProfileLoaded`: a signal with the player and their data.
- `GetData(player)`: the live data, or nil. It needs the `Daily`, `Funnel` and `PurchaseIds` fields from
  `ProfileTemplate.luau`.
- `WaitForData(player, timeout)`: the same, but waits for loading.
- `Save(player)`: returns true only when a write that started after the call is stored. Purchases depend on this.

They also listen to a `RoundService` with `Started(player, runNumber)` and `Finished(player, result)` signals.

## Checks

- `python3 kit/tests/run.py` runs the real scripts on simulated servers: outages, crashes, rejoins, server hops, full
  shutdowns, repeated receipts, impossible scores.
- `cd kit && rojo build -o kit.rbxl` builds a place with only the kit.

Not tested, because it needs Roblox itself: real data stores and their limits, real purchases, analytics arriving on the
dashboard, and how the player list looks. Check these in a private published place before launch.
