# Sky Orchard — agent instructions

Roblox game written in Luau, synced with Rojo. Roblox Studio is available through the Studio MCP
(`Roblox_Studio` tools): sync the scripts into the open place, play-test, read the console and take
screenshots to verify changes. When Studio isn't available, code must be correct by construction.

## Tooling
- `selene`, `stylua`, `rojo` and `luau` are installed via Homebrew. Run `selene generate-roblox-std` once
  (creates the git-ignored `roblox.yml`), then `selene src` and `stylua src tests` before committing.
- Multiplayer regression tests live in `tests/` (see README); run them after touching stealing, trading,
  pedestals or data.

## Layout
- `src/server/Services/*.luau` → ServerScriptService.Server.Services (ModuleScripts with `Init(services)` / `Start()`).
  Init runs in `Priority` order (lower first, default 100) — declare one if your Init needs another service's Init.
- `src/client/Controllers/*.luau` → StarterPlayerScripts.Client.Controllers (same pattern)
- `src/shared/` → ReplicatedStorage.Shared (config, types, remotes, utilities)

## Rules
- `--!strict` at the top of every file; use type annotations.
- Server-authoritative: never trust client values. Validate every remote arg (type, range, ownership) and rate limit.
- All tuning numbers in `src/shared/Config/`.
- Build world geometry procedurally from Parts — no asset IDs except Roblox library sounds.
- Use modern APIs: `task.*` not `wait/spawn/delay`; `GetAttribute/SetAttribute`; `Players.PlayerAdded` plus handling already-present players.
- Original content only — don't copy names, art, or UI from existing Roblox games.
- Format with StyLua and lint with Selene when available; fix all lint errors before committing.

## Networking
- Declare every remote in `src/shared/Config/RemoteConfig.luau`; client-sendable remotes need `MaxCalls` + `WindowSeconds`.
- Use `Shared.Remotes` (never create RemoteEvents by hand). Validate args with `Shared.Util.Validate`.

## Type checking
- `rojo sourcemap default.project.json -o sourcemap.json`, then
  `luau-lsp analyze --definitions=globalTypes.d.luau --sourcemap=sourcemap.json src`
  (definitions: https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau).
