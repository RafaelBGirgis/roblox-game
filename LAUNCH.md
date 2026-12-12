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
- Private experience **Sky Orchard**: universe `10779279585`, start place `113042514065386`. Name and
  description set through Experience Settings and confirmed with `GET /cloud/v2/universes/...`.
- Studio now has the cloud place open; `save_place` saves a cloud version, File -> Publish publishes it.
- **Enable Studio Access to API Services is ON** (step 2 below is done). Saving verified end to end in a
  Studio playtest on 2026-11-27: 50 -> 1,150 coins (promo code + daily reward), leave, rejoin -> 1,150
  restored and the code refused as already redeemed. That test profile is the owner's own save.
- Settings changed along the way: voice chat is now **off** (was on by default). HTTP requests were
  switched on and back off; they are off.
- **Store items created 2026-11-27** on the Creator Dashboard, all on sale, managed pricing off, IDs in
  `MonetizationConfig.luau`: game passes Double Income `2100342944` (R$ 199) and Extra Pedestal Row
  `2099137047` (R$ 149); developer products Personal Restock `3736818439` (R$ 25) and Instant Shield
  `3736818674` (R$ 15). Verified with the Open Cloud list endpoints and `MarketplaceService:GetProductInfo`
  in a playtest; the Store panel lists all four. Each has its own icon from `assets/store/`
  (uploaded on the item's dashboard page; shown to others once Roblox's image moderation passes).
  No test purchase was made (the click on a purchase button is blocked for the agent), so the purchase
  and grant path is still untested: buy Instant Shield once in a Studio playtest, where it is free.
- **VR switched off** on the dashboard's Advanced settings page (desktop, mobile and tablet on; console
  off). Age and audience settings were not touched.
- **Server size set to 8** (was Roblox's default 50; the game builds at most 16 islands). Place version 3
  published with the store IDs.
- Top Growers verified 2026-11-27 (an entry written to and read back from its OrderedDataStore after the
  60 s refresh); Fastest Racers verified the same day: a scripted run
  through all 14 rings at 55 studs/s finished in 18.22 s and appeared on the board after its refresh.
  That time is now the owner's saved best.
  Don't run `LoadTest`/multiplayer tests on the published place: simulated players would write junk
  profiles to the live DataStores.
- The Creator Dashboard can be driven without screen access: open the page in Safari with `open <url>`,
  read and press its controls through System Events accessibility (web pages expose named fields and
  buttons, unlike Studio's plugin windows). Pages used: `.../experiences/<universe>/passes/create`,
  `.../passes/<id>/sales`, `.../developer-products/create`, `.../places/<place>/access`.
- How the settings were reached without screen access: `osascript` (System Events) for menus, a
  CoreGraphics click helper for positions, and read-back checks after every Save. Experience Settings
  layout in this Studio build (offsets from the window's top-left; window 960x632): tabs at x=96,
  y=49 Basic Info / 91 Communication / 133 Security; switches at x=450; Save at (876, 600). Security
  page with HTTP off: HTTP switch y=113, Studio API access y=309.

## Store page (2026-11-27)
- **Icon** `assets/store/game_icon.png` (source `game_icon.svg`) uploaded on the place's Icon page;
  Roblox reported it Pending moderation.
- **Thumbnail** `assets/store/game_thumbnail.png` (source `.svg`, 1920x1080) uploaded and saved on the
  Thumbnails page; shown once moderation passes. Both are original vector art, not screenshots.
  Render with `sips -s format png <file>.svg --out <file>.png`.
- **Genre** Simulation / Tycoon.
- The icon cleared moderation and is live (checked 2026-11-27).

## Content rating (2026-11-27)
- Questionnaire submitted on the owner's instruction, answered from the game's actual content.
  Result: **Roblox content maturity rating: Mild**, descriptor **Violence (Repeated/Mild)**; IARC
  regional ratings pending on Roblox's side.
- Answers given. Violence: yes, against human-like characters (the Gust knockback; void falls as a
  hazard), fantastical world, animated style, unrealistic reactions, shown, often and far away, no blood,
  not a real-war setting, no bystanders hurt, nothing frightening. Fear: no. Swear words: no. Crude
  humour: no. Digital purchases: yes; paid random items: no; trading of paid items: no. Community
  Standards confirmation: yes. Roblox questions (social hangout, free-form creation, sensitive issues,
  cross-experience content, AI interaction, media sharing, autoplay video): all no.
  Edit and resubmit on the Content rating page if any answer should differ.

## Public (2026-11-27)
- **Sky Orchard is PUBLIC**, available to players 16+ until Roblox's review of engaged-player data (or
  the optional steps below) opens it to younger players:
  https://www.roblox.com/games/113042514065386/Sky-Orchard
  Confirmed with `GET /cloud/v2/universes/10779279585` (`visibility: PUBLIC`) and the public games feed
  (max players 8, genre Simulation / Tycoon). The owner completed Roblox's facial age estimation, which
  released it.

## Reaching all ages (Roblox Kids and Select)
Source: https://create.roblox.com/docs/production/publishing/kids-and-select (read 2026-11-27).
The owner wants the game open to all ages. Roblox requires all of:
1. Content maturity rating Minimal, Mild or Moderate - **done** (Mild; Kids accounts, ages 5-8, may
   play Minimal or Mild, so no content change is needed).
2. Verified creator account - government ID for creators 18+ (**owner**; Manage audience -> Verify identity).
3. 2-step verification on the creator account (**owner**).
4. One of: the one-time refundable 1,000 Robux publishing fee (refunded 90 days after the game becomes
   eligible), or an active Roblox Plus/Premium subscription that is 2+ months old (**owner**; a payment).
5. Evaluation: 100 unique plays by "highly engaged" age-checked 16+ players within 60 days, plus a
   safety review. This cannot be skipped except with a 50,000 Robux expedited review. Progress shows on
   Manage audience; it was 0 on 2026-11-27.
Until then the game stays at "Ages 16+ and trusted friends".
Status on the Manage audience page, 2026-11-27 (later): content rating, Verify identity, 2-step
verification and the **Kids & Select publishing fee** are all **Complete** (fee refund date shown:
Feb 25, 2027). Outstanding: **100 highly engaged players** (0 so far; Roblox rechecks hourly) and
Improve game details (a custom thumbnail is set and Active; likely awaiting image moderation).
The owner chose to unlock access only: no kid-specific game changes.

## Left for the owner
- **"Improve game details"** on Manage audience still reads Incomplete. Everything in that dialog is
  filled in and saved (longer description saved 2026-11-27); the thumbnail was uploaded, then switched
  to Active on the Thumbnails page, but is not in the public thumbnail feed yet, so it is probably still
  in image moderation. Recheck later; if it was rejected, re-upload from `assets/store/`.
- The Manage audience page lists optional steps for reaching players under 16 and more regions: verify identity
  with a government ID, turn on 2-step verification, and a refundable 1,000 Robux Kids & Select fee.
  None of these were done; no Robux was spent.
- **Roblox's purchase prompt** has not been seen (purchase clicks are blocked for the agent); the code
  behind it passes `tests/ReceiptTest.server.luau` 9/9.

## Needs you (one-time; step 1 is done, in Studio / Creator Dashboard)
1. **Publish:** File → Publish to Roblox (start private). This creates the experience and its DataStores.
2. (done) **Game Settings → Security:** turn on *Enable Studio Access to API Services* (lets Studio test saving).
3. **Experience questionnaire / maturity:** fill in on the Creator Dashboard (no violence, no chat changes;
   has trading and stealing of virtual items between players).
4. **Icon + thumbnails:** upload on the Creator Dashboard (screenshots can be taken in Studio).
5. (done, set to 8) **Server size:** Places → Server Fill → max players (8 recommended; up to 16 supported).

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
