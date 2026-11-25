# Sky Orchard — launch checklist

## Ready (verified in Studio)
- [x] All gameplay systems built and play-tested (see DEVLOG.md for each test).
- [x] Multiplayer regression tests: stealing 13/13, trading 16/16 (`tests/`, StudioTestService).
- [x] Full-server load test: 8 clients, steady 60 fps server, ~1.4 KB/s per player.
- [x] Server size: one island per `Players.MaxPlayers` slot (8-16), ring auto-sized; extra players get a
      "server full" message instead of a broken island.
- [x] Code review: 9 findings fixed (save/shutdown safety, stale locks, exploits, transfer saves).
- [x] Lint: Selene 0 errors / 0 warnings; StyLua formatted; `rojo build` succeeds.
- [x] Devices: low-end Android, iPhone, iPad and Xbox checked in the Device Simulator (44 px+ tap targets,
      no clipping, console safe zone).
- [x] Every client remote is declared, rate limited and validated; economy is server-authoritative.
- [x] All sound IDs load; all visuals are built from parts (no third-party models).

## Needs you (one-time, in Studio / Creator Dashboard)
1. **Publish:** File → Publish to Roblox (start private). This creates the experience and its DataStores.
2. **Game Settings → Security:** turn on *Enable Studio Access to API Services* (lets Studio test saving).
3. **Experience questionnaire / maturity:** fill in on the Creator Dashboard (no violence, no chat changes;
   has trading and stealing of virtual items between players).
4. **Icon + thumbnails:** upload on the Creator Dashboard (screenshots can be taken in Studio).
5. **Server size:** Places → Server Fill → max players (8 recommended; up to 16 supported).

## After publishing (can be done for you through Open Cloud once you approve)
- Create the 2 game passes (Double Income, Extra Pedestal Row) and 2 developer products (Personal Restock,
  Instant Shield), then put their ids in `src/shared/Config/MonetizationConfig.luau` (0 = hidden in store).
- Verify saving end to end in Studio: join, earn, leave, rejoin → coins/Sprouts restored; check
  session locking by rejoining quickly.
- Verify the global leaderboard (OrderedDataStore) fills in.
- Watch the Creator Dashboard: Error Report (script errors are collected automatically), funnel
  (Joined → First Plant → First Harvest → First Steal) and economy events.

## Optional before a public launch
- Type-check with luau-lsp (`luau-lsp analyze` with Roblox definitions + the Rojo sourcemap); Selene and
  StyLua already pass. The luau-lsp binary download needs your go-ahead (see DEVLOG).
- Run `tests/LoadTest.server.luau` again on the published place with the final server size.
- Consider ConfigService for live tuning (prices, event timers) without republishing.
