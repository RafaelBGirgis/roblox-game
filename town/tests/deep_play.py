#!/usr/bin/env python3
"""Builds a place in which the Deep can be played before it is joined with the town.

    cd town && python3 tests/deep_play.py YouAreTheTown-deep.rbxl

Works on a copy in a temporary folder and adds the few lines that joining needs in files that belong to other parts:
the remotes, and hiding the island's screens while a player is below. PATCHES is therefore also the list of what to
do when joining. Each is skipped if the code already has it.
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

TOWN = Path(__file__).resolve().parent.parent

REMOTES = """
	-- The Deep. To this player: (state: DeepPlace.State, or {} back on the island), ({ DeepSim.Event }), and where the
	-- mobs are (DeepPlace.PackMoves), ten times a second
	DeepState = { Kind = "Event", Direction = "ToClient" },
	DeepEvents = { Kind = "Event", Direction = "ToClient" },
	DeepMoves = { Kind = "Event", Direction = "ToClient" },
	-- Go down to the camp (0) or, with a lift, to a level. (level: number)
	DeepEnter = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 4 },
	-- Go home to the island.
	DeepLeave = { Kind = "Event", Direction = "ToServer", MaxCalls = 3, WindowSeconds = 5 },
	-- (direction: Vector3, level, length 1)
	DeepHit = { Kind = "Event", Direction = "ToServer", MaxCalls = 8, WindowSeconds = 2 },
	DeepDash = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 2 },
	-- (id: string, a key of PowerConfig)
	BuyPower = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 2 },
"""

# file, a line that is there once, what goes after it, a word that tells that it is done
PATCHES = [
    ("src/shared/Config/RemoteConfig.luau", "	-- Client → server\n", REMOTES, "DeepEnter"),
    (
        "src/client/Controllers/TownStore.luau",
        "function TownStore.IsFighting(): boolean\n",
        "	if controllers.DeepController and controllers.DeepController.IsDeep() then\n"
        "		return true -- the same screens hide underground as in a fight\n"
        "	end\n",
        "DeepController",
    ),
]


def main() -> int:
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "YouAreTheTown-deep.rbxl").resolve()
    tools = Path.home() / "tools" / "rojo"
    rojo = shutil.which("rojo", path=os.pathsep.join([os.environ.get("PATH", ""), str(tools)]))
    if rojo is None:
        print("error: `rojo` not found", file=sys.stderr)
        return 2
    with tempfile.TemporaryDirectory(prefix="deep-play-") as temp:
        town = Path(temp) / "town"
        shutil.copytree(TOWN / "src", town / "src")
        shutil.copytree(TOWN.parent / "src" / "shared", Path(temp) / "src" / "shared")
        shutil.copyfile(TOWN / "default.project.json", town / "default.project.json")
        for name, anchor, lines, done in PATCHES:
            text = (town / name).read_text(encoding="utf-8")
            if done in text:
                continue
            if text.count(anchor) != 1:
                print(f"error: {name} changed; update PATCHES", file=sys.stderr)
                return 1
            (town / name).write_text(text.replace(anchor, anchor + lines), encoding="utf-8")
        return subprocess.run([rojo, "build", "-o", str(out)], cwd=town, check=False).returncode


if __name__ == "__main__":
    sys.exit(main())
