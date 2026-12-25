# The city, modelled in Blender

Rafael (2026-12-25): "use blender to make the world and the assets", "make them really nice and work faster".
He likes Anno 1800 for the city, and an organic, hand-made look: nothing dead straight, houses that lean a little, roofs
that sag, moss, flower boxes, crooked chimneys. The picked look is the storybook kingdom on the standing giant
(`/mnt/project-files/you-are-the-town/kingdom/concepts/directions/1-standing-giant.png`): warm plaster, honey timber, roofs
like berries, soft stone.

## How it works

- `kit.py` is the modelling kit (read its docstrings: `asset`, `at`, `box`, `lathe`, `cyl`, `rod`, `sweep`, `gable`, `spire`,
  `dome`, `blob`, `plate`, `walls`, `frame`, `window`, `door`, `chimney`, `stones`, `tree`, `smoke`, `mark`, `spin`, `sway`).
  It runs on the `bpy` package (Blender as a Python module, already installed here). `homes.py` is the example.
- One module per group: `homes.py`, `raw.py`, `workshops.py`, `services.py`, `kingdom.py` (also Defence and Walls), `props.py` (also Small), `people.py` (also Hero).
  Each starts with `from kit import *` and `group("<Group>")`, and builds its assets when imported.
- From `town/`: `python3 art/city/build.py sheet <module>[:<KeyPrefix>] /tmp/city/<name>.png` renders a picture (look at it
  with the Read tool, every time: the picture is the test). `SAMPLES=16 PCT=60` for quick drafts, `MIX=1` for mixed roof and
  plaster colours, `NIGHT=1` for lit windows, `TURN=<degrees>` to look from another side, `COLS=<n>`.
  The machine has 4 cores and other agents render too: draft small, render one group of keys at a time (`module:House_2`).
- `python3 art/city/build.py export <module>` writes the game's files: the mesh set `src/server/Sculpture/City<Group>/`
  (through `art/pack.py`; DESIGN.md "Meshes") and `src/shared/Config/CityMeshes/<Group>.luau`. Never edit those by hand.

## Rules

- Units are cells. The asset must stay inside its `Fit` from `src/shared/Config/CityConfig.luau` (W wide along X, D deep
  along Y, centred; the height H is a guide, about what today's model has). The front (door) looks to -Y. It stands on z = 0.
- Keep what a kind *is*: read today's model of the kind in `src/client/City/Models/<Group>.luau` first (sizes, what stands
  where, what moves, where the smoke comes out), then make that much nicer. Same footprint, about the same height.
- Asset key: `<Kind>_<level>_<variant>`. The game picks by kind and level, and among variants by the building's id; a missing
  level falls back to the nearest lower one, so level 1 variant 1 must exist for every kind.
- Pieces: `Wall` and `Roof` are tinted by the game (give shades, 1.0 = the tint itself) so one shape serves many colours;
  `Trim` is everything with fixed colours; `Glass` is every window pane (lit at night), and with the colour Glow, GlowHot or GlowTeal a lamp or fire that always burns; a moving thing is a piece of its
  own with `spin` or `sway`. Use at most 4 pieces plus the moving ones. A kind with one fixed look may put everything in Trim.
- Colours are names from `src/shared/Config/CityStyle.luau` (or "#rrggbb" when really nothing fits).
- Budget (`kit.BUDGET`, checked by `build.py count`): triangles of a whole asset. Stay under it; a home is copied hundreds
  of times. Spend triangles on the silhouette (roof shape, jetties, dormers, chimneys, towers), not on things nobody sees
  from above at city-builder distance. Hidden undersides are fine to leave out.
- Do not edit `kit.py` or `build.py` except to fix a real bug (say so in your report); put helpers of your own in your module.
- No git commands; the thread's main session commits. Write only your module, your pictures and the exported files of your group.
- Pictures for Rafael go to `/mnt/project-files/you-are-the-town/city-blender/` (always with the trailing slash on
  `/mnt/project-files/`, never search that whole folder): one full-quality sheet per group, `<group>.png`, and
  `<group>-night.png` if it has windows.

## Report

When done: what you made (keys), triangles in total, which pictures, anything that looks wrong or that the game side must
know (moving pieces, marks, smoke).
