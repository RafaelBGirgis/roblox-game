# Dev Log

Newest entries at the top. Each session adds: date (UTC), what was built, files touched, how to test
in Studio, known issues, and what's next.

## 2026-11-22 — Remotes module
- Built the shared networking layer. Every remote is declared in `src/shared/Config/RemoteConfig.luau`
  (kind, direction, rate limit). On the server, requiring `Shared.Remotes` creates `ReplicatedStorage.Remotes`
  with one RemoteEvent/RemoteFunction per declaration; clients look them up from that folder.
- `Remotes` API: server `OnServerEvent` / `OnServerInvoke` (rate limited per player, excess calls dropped,
  invoke errors caught so they don't leak to the client), `FireClient` / `FireAllClients`; client `FireServer` /
  `InvokeServer` / `OnClientEvent`. Using an undeclared remote or the wrong direction errors immediately.
- `Util/RateLimiter.luau`: per-player token bucket, auto-cleared on PlayerRemoving.
- `Util/Validate.luau`: checks for client args (Number rejects NaN/inf, Integer, String length, Boolean,
  Instance, Key-in-table).
- Server bootstrap now requires `Remotes` before loading services, so the folder always exists.
- Only remote declared so far: `Notify` (server → client message string).
- Files: `src/shared/Remotes.luau`, `src/shared/Config/RemoteConfig.luau`, `src/shared/Util/RateLimiter.luau`,
  `src/shared/Util/Validate.luau`, `src/server/init.server.luau`.
- Checks: StyLua formatted; Selene 0 errors / 0 warnings; `luau-lsp analyze` with Roblox definitions + Rojo
  sourcemap shows no type errors.
- Test in Studio: Play, confirm `ReplicatedStorage.Remotes.Notify` exists. In the server command bar:
  `require(game.ReplicatedStorage.Shared.Remotes).FireAllClients("Notify", "hello")` should run without error.
- Known issues: none. Nothing listens to `Notify` on the client yet (HUD item will).
- Next: DataService.

## 2026-11-22 — Project scaffold
- Created Rojo project (`default.project.json`), server/client bootstrap loaders, `GameConfig`.
- Wrote GAME_DESIGN.md and ROADMAP.md.
- Next: Milestone 1, first item (Remotes module).
