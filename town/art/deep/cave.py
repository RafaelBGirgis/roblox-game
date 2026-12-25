"""The rock of the Deep, shared by every level and tinted by each: wall panels, a column for corners, a heap of boulders,
stones that hang from the roof and slabs in the floor.

    python3 art/deep/cave.py            (from the town folder; writes src/shared/Meshes/Cave*.luau)

A wall panel stands on the ground with its back at z = 0 and looks towards -Z, into the cave. It is 48 wide and 86 high;
the game stretches it sideways to the length of its wall. They are painted pale, so that the level's rock colour tints them.
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import numpy as np
from sculpt import Sculpt, export, look, mix, rgb, sm, stone

os.environ["SCULPT_SOURCE"] = "art/deep/cave.py"
PALE = rgb(236, 232, 224)
WIDE, HIGH = 48, 86


def rock(c, top=None):
    """Pale stone with dark joints. Darker near the ground, and towards the roof, where the dark begins."""
    C = stone(PALE, dark=0.6, vary=0.14)(c)
    y = c.P[:, 1]
    C = C * (0.8 + 0.2 * sm(0, 14, y))[:, None]
    if top:
        C = C * (1 - 0.6 * sm(top[0], top[1], y))[:, None]
    # What looks up catches the light of the lamps
    return C * (0.9 + 0.14 * np.clip(c.up, 0, 1))[:, None]


def wall(seed):
    s = Sculpt((-WIDE / 2 - 1, -1, -15), (WIDE / 2 + 1, HIGH, 4), vox=0.7, seed=seed)
    r = s.rnd
    s.box((0, HIGH / 2, 3), (WIDE / 2 + 6, HIGH / 2 + 6, 5), r=1)
    # A foot that stands out, ledges, and an overhang where the roof begins
    for _ in range(5):
        s.ell((r.uniform(-24, 24), r.uniform(0, 12), -1), (r.uniform(7, 12), r.uniform(8, 16), r.uniform(4, 7)), k=3)
    for _ in range(4):
        s.ell((r.uniform(-24, 24), r.uniform(26, 58), -1), (r.uniform(8, 14), r.uniform(6, 10), r.uniform(3, 5.5)), k=4)
    for _ in range(4):
        s.ell((r.uniform(-24, 24), r.uniform(72, 84), -3), (r.uniform(10, 16), r.uniform(8, 13), r.uniform(6, 10)), k=5)
    s.rocks(size=18, amp=1, joint=0.9, flat=(1.3, 1, 1))
    return s.mesh(tris=1000, paint=lambda c: rock(c, (58, 84)))


def column(seed):
    """Boulders piled to the roof, for corners and narrow walls: 20 wide"""
    s = Sculpt((-11, -1, -13), (11, HIGH, 6), vox=0.7, seed=seed)
    r = s.rnd
    y = 0
    while y < HIGH:
        size = r.uniform(9, 13) * (1.15 - 0.3 * abs(y / HIGH - 0.45))
        s.ell((r.uniform(-2, 2), y + size * 0.5, r.uniform(-3, 0)), (size, size * 0.75, size * 0.85), k=2.5)
        y += size * 0.95
    s.rocks(size=14, amp=0.8, joint=0.9)
    return s.mesh(tris=520, paint=lambda c: rock(c, (58, 84)))


def heap(seed):
    """Boulders fallen at the foot of a wall: about 26 wide and 12 high"""
    s = Sculpt((-15, -1, -12), (15, 14, 4), vox=0.5, seed=seed)
    r = s.rnd
    for x, size in ((-7, 6.5), (2, 8), (9, 5), (-1, 4.5)):
        s.ell((x, size * 0.55, r.uniform(-5, -1)), (size * r.uniform(1, 1.4), size * 0.8, size), k=0.6, rot=(r.uniform(-15, 15), r.uniform(0, 90), r.uniform(-15, 15)))
    s.cut_below(0)
    s.lumps(0.5, 3)
    return s.mesh(tris=260, paint=rock)


def spikes(seed):
    """Stone teeth that hang from the roof: the pivot is on the roof, they hang down about 30"""
    s = Sculpt((-14, -34, -14), (14, 3, 14), vox=0.6, seed=seed)
    r = s.rnd
    s.ell((0, 3, 0), (13, 4, 13), k=2)
    for _ in range(7):
        x, z = r.uniform(-9, 9), r.uniform(-9, 9)
        long = r.uniform(10, 30) * (1 - (abs(x) + abs(z)) / 30)
        s.cap((x, 2, z), (x + r.uniform(-1, 1), -long, z + r.uniform(-1, 1)), r.uniform(2.6, 4), 0.25, k=2.5)
    s.lumps(0.35, 2.5)
    return s.mesh(tris=320, paint=lambda c: rock(c) * (0.55 + 0.45 * sm(-4, -26, c.P[:, 1]))[:, None])


def slabs(seed):
    """Worn slabs lying in the floor, 40 across and nearly flat: the pivot is on the ground"""
    s = Sculpt((-21, -2, -21), (21, 1.4, 21), vox=0.45, seed=seed)
    q, (X, Y, Z) = s._part(s.lo, s.lo + s.n * s.vox, 0)
    rim = np.sqrt(X * X + Z * Z) + 0 * Y
    s.d = (Y - 0.75 + 1.2 * np.clip((rim - 13) / 7, 0, 3) ** 2 + 0 * X).astype(np.float32)
    s.rocks(size=7.5, amp=0.55, joint=0.5, flat=(1, 0.3, 1))
    return s.mesh(tris=380, paint=lambda c: stone(PALE, dark=0.55, vary=0.16)(c), ao=0.4)


if __name__ == "__main__":
    made = {}
    for index, seed in enumerate((3, 8, 21), 1):
        made[f"CaveWall{index}"] = wall(seed)
    made["CaveColumn"] = column(5)
    made["CaveHeap1"], made["CaveHeap2"] = heap(2), heap(9)
    made["CaveSpikes"] = spikes(4)
    made["CaveSlabs"] = slabs(6)
    for name, mesh in made.items():
        export(name, mesh)
    if len(sys.argv) > 1:
        row = [made["CaveWall1"].moved((-50, 0, 0)), made["CaveWall2"], made["CaveWall3"].moved((50, 0, 0)), made["CaveColumn"].moved((88, 0, 0))]
        look(sys.argv[1] + "/walls.png", *row, eye=(0.35, 0.2, -1), size=900)
        look(sys.argv[1] + "/small.png", made["CaveHeap1"].moved((-30, 0, 0)), made["CaveHeap2"], made["CaveSpikes"].moved((34, 30, 0)), made["CaveSlabs"].moved((80, 0, 0)), eye=(0.4, 0.5, -1), size=900)
