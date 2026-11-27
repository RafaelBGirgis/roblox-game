# Sky Orchard — launch checklist

## Ready (verified in Studio)
- [x] All gameplay systems built and play-tested (see DEVLOG.md for each test).
- [x] Multiplayer regression tests (`tests/`, StudioTestService): stealing + snares 18/18, trading 16/16,
      likes + visitor alerts 8/8.
- [x] Full-server load test: 8 clients, ~61 fps server, ~3.3 KB/s per player (companions, themes, race on).
- [x] Sky Race course checked with a server-side glide simulation; teleport runs are cancelled.
- [x] Seasonal events resolve correctly for every date window (including Frostfall across New Year).
- [x] Server size: one island per `Players.MaxPlayers` slot (8-16), ring auto-sized; extra players get a
      "server full" message instead of a broken island.
- [x] Code review: 9 findings fixed (save/shutdown safety, stale locks, exploits, transfer saves).
- [x] Lint: Selene 0 errors / 0 warnings; StyLua formatted; `rojo build` succeeds.
- [x] Devices: low-end Android, iPhone, iPad and Xbox checked in the Device Simulator (44 px+ tap targets,
      no clipping, console safe zone).
- [x] Every client remote is declared, rate limited and validated; economy is server-authoritative.
- [x] All sound IDs load; all visuals are built from parts (no third-party models).

## Published (2026-11-26)
- Private experience created: universe `10779279585`, start place `113042514065386`, still named
  "Untitled Experience" (rename on the Creator Dashboard, or grant `universe:write`).
- Studio now has the cloud place open; `save_place` saves a cloud version, File -> Publish publishes it.
- Blocked so far: saving from Studio ("Studio access to APIs is not allowed" - step 2 below), and
  MCP scopes `universe:write`, `game-pass:write`, `developer-product:write` are not granted.

## Needs you (one-time; step 1 is done, in Studio / Creator Dashboard)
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
- Verify both boards fill in from their OrderedDataStores: *Top Growers* (hub) and *Fastest Racers*
  (by the Sky Race post).
- Check the *Invite friends* button in Settings opens Roblox's invite dialog (it does nothing in Studio).
- Review the promo codes in `src/server/Config/CodeConfig.luau` (server-only; add an `Expires` time to
  limited codes) and announce the ones you keep.
- Watch the Creator Dashboard: Error Report (script errors are collected automatically), funnel
  (Joined → First Plant → First Harvest → First Steal) and economy events.

## Optional before a public launch
- Type-check with luau-lsp (`luau-lsp analyze` with Roblox definitions + the Rojo sourcemap); Selene and
  StyLua already pass. The luau-lsp binary download needs your go-ahead (see DEVLOG).
- Run `tests/LoadTest.server.luau` again on the published place with the final server size.
- Consider ConfigService for live tuning (prices, event timers) without republishing.
