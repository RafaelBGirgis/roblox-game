# Sky Orchard (Roblox)

Grow living creature-fruits on your floating sky island, protect them, and raid your rivals.

## Play it in Studio
1. Install [Rokit](https://github.com/rojo-rbx/rokit), then run `rokit install` in this folder.
2. Install the Rojo Studio plugin (`rojo plugin install`).
3. Run `rojo serve`, open a new Baseplate in Roblox Studio, click **Connect** in the Rojo plugin.
4. Press Play.

Or build a place file: `rojo build -o SkyOrchard.rbxl` and open it.

The world (hub + 8 islands) is built by server scripts at runtime, so an empty Workspace in Edit mode is
expected. Before publishing, set real game pass / product Ids in `src/shared/Config/MonetizationConfig.luau`.

See `GAME_DESIGN.md`, `ROADMAP.md`, and `DEVLOG.md`.
